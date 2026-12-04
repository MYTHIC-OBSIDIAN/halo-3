"""Halo Online's self-illuminated terrain materials on the 360.

Halo Online's terrain (MCC's copy of it) has two material types the 360's terrain lacks: diffuse_only_plus_self_illum and
diffuse_plus_specular_plus_self_illum (options 3 and 4 of materials 0..2). Such a material adds

    blend weight * self_illum_map * (self_illum_detail_map * DETAIL_MULTIPLIER) * self_illum_color * self_illum_intensity

to the terrain's colour (the blend weight being the material's blend map channel over the active channels' sum). Lockup's
lava is this: the glowing cracks (material 1, intensity 1.5) and the lava floor (material 2, intensity 5). The 360's
terrain draws such a material without its glow (shaders.py takes the material as diffuse_plus_specular).

The glow comes back as a second draw of the same triangles: each self-illuminated material of a terrain shader gets a
retail additive halogram (GLOW_TEMPLATE: default albedo, illum_detail self-illumination, additive), which computes
self_illum_map * (self_illum_detail_map * DETAIL_MULTIPLIER) * colour * intensity, as Halo Online's terrain does. Its
self_illum_map is a mask baked here, at the blend map's size and in its texture space: the material's blend weight times
whichever of the material's two glow textures repeats less often across the blend map (the cloud noise on Lockup); its
self_illum_detail_map is the other texture, with its own transform. The BSP gets the halogram as a material and every
mesh part drawn with the terrain shader a twin part with it (same indices), typed as retail types its additive halogram
parts (cluster meshes 2, instanced ones 3).
"""
import copy, struct
import numpy as np

GLOW_TEMPLATE = ('rmt2', 'shaders\\halogram_templates\\_0_5_1_0_0_0_0')
SELF_ILLUM_TYPES = (3, 4)          # materials 0..2: diffuse_only_plus_self_illum, diffuse_plus_specular_plus_self_illum
INACTIVE_0_2 = (2, 5, 6, 7)        # materials 0..2: off, and the types Halo Online's terrain leaves out of the blend sum
LINEAR_CURVE = 3


# ---------------------------------------------------------------------------------------------------- pixel decoding
def _rgb565(c):
    r = ((c >> 11) & 31).astype(np.float32) / 31.0
    g = ((c >> 5) & 63).astype(np.float32) / 63.0
    b = (c & 31).astype(np.float32) / 31.0
    return np.stack([r, g, b], -1)


def _colour_blocks(blk, punch_through):
    """(n, 16, 4) texels of n 8-byte DXT colour blocks"""
    c0 = blk[:, 0].astype(np.uint32) | (blk[:, 1].astype(np.uint32) << 8)
    c1 = blk[:, 2].astype(np.uint32) | (blk[:, 3].astype(np.uint32) << 8)
    p0, p1 = _rgb565(c0), _rgb565(c1)
    four = (c0 > c1) | (not punch_through)
    p2 = np.where(four[:, None], (2 * p0 + p1) / 3, (p0 + p1) / 2)
    p3 = np.where(four[:, None], (p0 + 2 * p1) / 3, 0.0)
    pal = np.stack([p0, p1, p2, p3], 1)                                    # (n, 4, 3)
    a = np.ones((len(blk), 4), np.float32)
    if punch_through:
        a[:, 3] = np.where(four, 1.0, 0.0)
    bits = blk[:, 4].astype(np.uint32) | (blk[:, 5].astype(np.uint32) << 8) | \
        (blk[:, 6].astype(np.uint32) << 16) | (blk[:, 7].astype(np.uint32) << 24)
    idx = (bits[:, None] >> (2 * np.arange(16, dtype=np.uint32))) & 3      # (n, 16)
    rgb = np.take_along_axis(pal, idx[..., None].astype(np.int64).repeat(3, -1), 1)
    alpha = np.take_along_axis(a, idx.astype(np.int64), 1)
    return np.concatenate([rgb, alpha[..., None]], -1)


def _alpha_blocks(blk):
    """(n, 16) alphas of n 8-byte DXT5 alpha blocks"""
    a0 = blk[:, 0].astype(np.float32) / 255.0
    a1 = blk[:, 1].astype(np.float32) / 255.0
    eight = blk[:, 0] > blk[:, 1]
    pal = [a0, a1]
    for i in range(1, 7):
        pal.append(np.where(eight, ((7 - i) * a0 + i * a1) / 7, ((5 - i) * a0 + i * a1) / 5 if i < 5 else (0.0 if i == 5 else 1.0)))
    pal = np.stack([np.broadcast_to(p, a0.shape) for p in pal], 1)
    bits = np.zeros(len(blk), np.uint64)
    for k in range(6):
        bits |= blk[:, 2 + k].astype(np.uint64) << np.uint64(8 * k)
    idx = (bits[:, None] >> (np.uint64(3) * np.arange(16, dtype=np.uint64))) & np.uint64(7)
    return np.take_along_axis(pal, idx.astype(np.int64), 1)


def _untile(texels, w, h):
    """(blocks, 16, c) in row-major block order -> (h, w, c)"""
    bw, bh = max(1, (w + 3) // 4), max(1, (h + 3) // 4)
    t = texels.reshape(bh, bw, 4, 4, -1).transpose(0, 2, 1, 3, 4).reshape(bh * 4, bw * 4, -1)
    return t[:h, :w]


def decode(fmt, w, h, data):
    """the top level of an MCC (DX11 layout) image as (h, w, 4) floats in 0..1 (stored values, no curve), or None"""
    if fmt in (14, 15, 16):
        size = 8 if fmt == 14 else 16
        n = max(1, (w + 3) // 4) * max(1, (h + 3) // 4)
        blk = np.frombuffer(bytes(data[:n * size]), np.uint8).reshape(n, size)
        if fmt == 14:
            tex = _colour_blocks(blk, True)
        else:
            tex = _colour_blocks(blk[:, 8:], False)
            if fmt == 16:
                tex[..., 3] = _alpha_blocks(blk[:, :8])
            else:
                nib = np.unpackbits(blk[:, :8], bitorder='little').reshape(n, 16, 4)
                tex[..., 3] = (nib * (1 << np.arange(4))).sum(-1) / 15.0
        return _untile(tex, w, h)
    if fmt in (10, 11, 12):                      # stored B, G, R, A
        px = np.frombuffer(bytes(data[:w * h * 4]), np.uint8).reshape(h, w, 4)[..., [2, 1, 0, 3]] / 255.0
        if fmt == 10: px = px.copy(); px[..., 3] = 1.0
        return px.astype(np.float32)
    return None


def sample_wrap(img, u, v):
    """bilinear samples of (h, w, c) `img` at texture coordinates u, v (any shape), wrapping"""
    h, w = img.shape[:2]
    x = u * w - 0.5
    y = v * h - 0.5
    x0 = np.floor(x).astype(np.int64); y0 = np.floor(y).astype(np.int64)
    fx = (x - x0)[..., None]; fy = (y - y0)[..., None]
    x0 %= w; y0 %= h
    x1 = (x0 + 1) % w; y1 = (y0 + 1) % h
    top = img[y0, x0] * (1 - fx) + img[y0, x1] * fx
    bottom = img[y1, x0] * (1 - fx) + img[y1, x1] * fx
    return top * (1 - fy) + bottom * fy


# ---------------------------------------------------------------------------------------------------- pixel encoding
def encode_levels(rgba, fmt, mdd):
    """(primary, secondary) of float (h, w, 4) `rgba` (the image's top level) in the MCC layout `mdd` describes: DXT1,
    DXT3 or DXT5 levels from the top down, the top one secondary when the image keeps it there"""
    import io
    from PIL import Image
    psize = struct.unpack_from('<I', mdd, 0)[0]
    ssize = struct.unpack_from('<I', mdd, 0x14)[0]
    w, h = struct.unpack_from('<hh', mdd, 0x28)
    levels = struct.unpack_from('<b', mdd, 0x2d)[0]
    pixel = {14: 'DXT1', 15: 'DXT3', 16: 'DXT5'}[fmt]
    block = 8 if fmt == 14 else 16
    top = Image.fromarray((np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA')
    out = []
    for level in range(max(1, levels)):
        lw, lh = max(1, w >> level), max(1, h >> level)
        im = top.resize((lw, lh), Image.BOX) if level else top
        if lw < 4 or lh < 4:
            im = im.resize((max(4, lw), max(4, lh)), Image.NEAREST)
        b = io.BytesIO()
        im.save(b, 'DDS', pixel_format=pixel)
        size = max(1, (lw + 3) // 4) * max(1, (lh + 3) // 4) * block
        out.append(b.getvalue()[128:128 + size])
    if ssize:
        secondary, primary = out[0], b''.join(out[1:])
    else:
        secondary, primary = b'', b''.join(out)
    if len(primary) != psize or len(secondary) != ssize:
        raise ValueError('glow mask: %d + %d bytes, the bitmap has %d + %d' % (len(primary), len(secondary), psize, ssize))
    return primary, secondary


# ---------------------------------------------------------------------------------------------------- the converter's part
class TerrainGlow:
    def __init__(self, conv, note, map_refs):
        self.conv = conv
        self.note = note
        self.map_refs = map_refs
        self.masks = {}          # mask bitmap ref -> bake spec
        self.shaders = {}        # glow halogram ref -> shader spec
        self.by_terrain = {}     # (terrain ref, material) -> glow halogram ref
        self.decoded = {}

    def _top(self, bref):
        """(format, decoded top level) of MCC bitmap `bref`, or None"""
        if bref in self.decoded: return self.decoded[bref]
        conv = self.conv
        out = None
        if bref in conv.mcc.index:
            t = conv.mcc.read_tag(conv.mcc.index[bref])
            img, hw = t['Images'][0], t.get('HardwareTextures', [])
            d = hw[0]['Gen3ResourceID'][0] if hw else 0xffffffff
            if d != 0xffffffff and conv.mr.entry(d)['SegmentIndex'] >= 0:
                mdd = conv.mr.definition(d)
                prim, sec = conv.mr.segments(d)
                ssize = struct.unpack_from('<I', mdd, 0x14)[0]
                px = decode(img['Format'], img['Width'], img['Height'], sec if ssize else prim)
                if px is not None and img['Type'] == 0:
                    out = (img['Format'], px)
        self.decoded[bref] = out
        return out

    def twin_map(self, mats):
        """{material index: [(glow material index, glow halogram)]} for an MCC BSP's materials `mats`: the glow materials
        follow the BSP's own, in this order (add_bsp appends them)"""
        conv = self.conv
        twin, n = {}, len(mats)
        for k, mat in enumerate(mats):
            rm = mat.get('RenderMethod')
            if not rm or rm[0] != 'rmtr' or rm not in conv.mcc.index: continue
            for g in self.glows_of(rm):
                twin.setdefault(k, []).append((n, g))
                n += 1
        return twin

    def add_twins(self, geometry, twin):
        """each mesh part of `geometry` drawn with a glowing terrain shader gets a twin part per glow, after the mesh's
        own: the same indices and subparts (no subparts are added: the part tables of the mesh's visibility MOPP index
        by subpart count, and the port draws parts past them wherever their cluster is drawn), typed as retail types
        its additive halogram parts (cluster meshes 2, instanced ones 3). Returns the number of parts added."""
        parts = 0
        visibility = geometry.get('MeshClusterVisibility', [])
        for mi, me in enumerate(geometry['Meshes']):
            before = len(me['Parts'])
            for p in list(me['Parts']):
                for gm, _ in twin.get(p['MaterialIndex'], ()):
                    q = copy.deepcopy(p)
                    q['MaterialIndex'] = gm
                    q['TransparentSortingIndex'] = -1
                    q['TypeNew'] = 2 if me.get('Type') == 0 else 3
                    q['FlagsNew'] = 0
                    me['Parts'].append(q)
                    parts += 1
            # the visibility MOPP's part tables: 2 entries per subpart, the order (an entry per part: the twins' added
            # at its end, never reached), then the MOPP keys' (one per part it knows, read after the order)
            added = len(me['Parts']) - before
            if added and mi < len(visibility):
                key = next((k for k in visibility[mi] if k != 'MoppCode'), None)
                table = visibility[mi].get(key) if key else None
                at = 2 * len(me['SubParts']) + before
                if table is not None and len(table) == at + before:
                    visibility[mi][key] = list(table[:at]) + list(range(before, before + added)) + list(table[at:])
                elif table:
                    self.note('terrain glow twin parts: unexpected part table (left)', (mi, len(table), at + before))
        return parts

    def add_bsp(self, ref, t):
        """the glow materials and twin parts of BSP `ref` (an MCC sbsp tree, changed in place)"""
        mats = t.get('Materials', [])
        twin = self.twin_map(mats)
        if not twin: return
        base = len(mats)
        glow = sorted((gm, k, g) for k, gs in twin.items() for gm, g in gs)
        for gm, k, g in glow:
            mats.append(dict(copy.deepcopy(mats[k]), RenderMethod=g))
        parts = self.add_twins(t['Geometry'], twin)
        self.note('terrain self-illumination as twin glow parts', (ref[1], len(twin), parts, base))

    def add_lightmap(self, ref, geometry, sbsp_mats):
        """the twin parts in a BSP's lightmap geometry (what the game draws the BSP with), from the MCC BSP's
        materials"""
        twin = self.twin_map(sbsp_mats)
        if not twin: return
        parts = self.add_twins(geometry, twin)
        self.note('terrain glow twin parts in the lightmap geometry', (ref[1], parts))

    def glows_of(self, rm):
        """the glow halograms of MCC terrain shader `rm` (registered with the converter), one per self-illuminated
        material"""
        conv = self.conv
        t = conv.mcc.read_tag(conv.mcc.index[rm])
        pp = t['ShaderProperties'][0]
        mt = pp['Template']
        opts = [int(x) for x in mt[1].rpartition('\\')[2].strip('_').split('_')]
        if len(opts) < 6: return []
        mtypes = opts[2:6]
        tree = conv.shaders.template_tree(mt, 'mcc')
        names = lambda key: [x['Name'] for x in tree[key]]
        tn, rn = names('TextureParameterNames'), names('RealParameterNames')
        tex = {n: pp['TextureConstants'][i] for i, n in enumerate(tn) if i < len(pp['TextureConstants'])}
        real = {n: list(pp['RealConstants'][i]['Values']) for i, n in enumerate(rn) if i < len(pp['RealConstants'])}
        active = [m < 3 and mtypes[m] not in INACTIVE_0_2 for m in range(3)] + [mtypes[3] != 0]
        out = []
        for m in range(3):
            if mtypes[m] not in SELF_ILLUM_TYPES: continue
            key = (rm, m)
            if key in self.by_terrain:
                out.append(self.by_terrain[key]); continue
            g = self.register(rm, m, tex, real, active)
            if g is not None:
                self.by_terrain[key] = g
                out.append(g)
        return out

    def register(self, rm, m, tex, real, active):
        conv = self.conv
        sample = conv.shaders.sample('rmhg', GLOW_TEMPLATE) if GLOW_TEMPLATE in conv.S.where else None
        if sample is None:
            self.note('terrain glow left out (no retail glow halogram)', rm[1]); return None
        need = ('blend_map', 'self_illum_map_m_%d' % m, 'self_illum_detail_map_m_%d' % m)
        if any(n not in tex or not tex[n].get('Bitmap') for n in need):
            self.note('terrain glow left out (textures missing)', (rm[1], m)); return None
        blend = tuple(tex['blend_map']['Bitmap'])
        maps = [tuple(tex[n]['Bitmap']) for n in need[1:]]
        xforms = [real.get(n, [1.0, 1.0, 0.0, 0.0]) for n in need]
        tops = [self._top(b) for b in [blend] + maps]
        if any(x is None for x in tops) or tops[0][0] not in (14, 15, 16):
            self.note('terrain glow left out (texture not decodable)', (rm[1], m)); return None
        # bake the glow texture that repeats less often across the blend map (its pixels per blend map texel are fewest)
        bh, bw = tops[0][1].shape[:2]
        reach = [tops[i + 1][1].shape[1] * abs(xforms[i + 1][0]) for i in range(2)]
        low = 0 if reach[0] <= reach[1] else 1
        short = rm[1].rpartition('\\')[2]
        mask = ('bitm', '%s_glow_%s_m%d' % (blend[1], short, m))
        g = ('rmhg', '%s_glow_m%d' % (rm[1], m))
        self.masks[mask] = dict(blend=blend, channel=m, active=active, blend_xform=xforms[0],
                                low=maps[low], low_xform=xforms[low + 1])
        colour = real.get('self_illum_color_m_%d' % m, [1.0, 1.0, 1.0, 1.0])
        intensity = real.get('self_illum_intensity_m_%d' % m, [1.0] * 4)[0]
        self.shaders[g] = dict(sample=sample, mask=mask, mask_tex=tex['blend_map'], mask_xform=xforms[0],
                               detail=maps[1 - low], detail_tex=tex[need[2 - low]], detail_xform=xforms[2 - low],
                               colour=colour, intensity=intensity)
        conv.alias[mask] = blend
        conv.add(mask, 'mcc')
        conv.add(g, 'glow')
        self.note('terrain glow material', (rm[1], m, 'baked %s' % maps[low][1].rpartition('\\')[2], intensity))
        return g

    def mask_pixels(self, ref, img, mdd):
        """(primary, secondary) of mask bitmap `ref` (the blend map's size and format; its image's curve set linear)"""
        s = self.masks[ref]
        fmt, blend = self._top(s['blend'])
        _, low = self._top(s['low'])
        h, w = blend.shape[:2]
        ch = [c for c in range(4) if s['active'][c]]
        total = blend[..., ch].sum(-1)
        weight = np.where(total > 1e-6, blend[..., s['channel']] / np.maximum(total, 1e-6), 0.0)
        # mask texel centre (blend map texture space) -> the terrain's texture coordinate -> the glow texture's
        bx = s['blend_xform']; lx = s['low_xform']
        tu, tv = np.meshgrid((np.arange(w) + 0.5) / w, (np.arange(h) + 0.5) / h)
        uu = (tu - bx[2]) / (bx[0] or 1.0); vv = (tv - bx[3]) / (bx[1] or 1.0)
        glow = sample_wrap(low[..., :3], uu * lx[0] + lx[2], vv * lx[1] + lx[3])
        rgba = np.concatenate([glow * weight[..., None], np.ones((h, w, 1), np.float32)], -1)
        img['Curve'] = LINEAR_CURVE
        self.note('terrain glow mask baked', (ref[1], round(float(rgba[..., :3].mean()), 4)))
        return encode_levels(rgba, fmt, mdd)

    def shader(self, ref):
        """the glow halogram `ref`: a retail halogram of GLOW_TEMPLATE with the glow's maps and values"""
        conv = self.conv
        s = self.shaders[ref]
        tree0, path = s['sample']
        tree = copy.deepcopy(tree0)
        origin = '360:' + path
        self.map_refs(tree, lambda r: conv.want(r, origin))
        pp = next(p for p in tree['ShaderProperties'] if p['Template'] == GLOW_TEMPLATE)
        # none of the sample's animation: its functions (guardian's scroll its maps and pulse a colour) routed to the
        # glow's maps made the lava's glow race and flicker
        pp['Functions'] = []
        pp['RoutingInfo'] = []
        pp['Passes'] = []
        pp['EntryPoints'] = []                 # as a retail render method with no functions has them
        for prm in tree.get('Parameters', []):
            if 'AnimatedParameters' in prm: prm['AnimatedParameters'] = []
        htree = conv.shaders.template_tree(GLOW_TEMPLATE, '360')
        tn = [x['Name'] for x in htree['TextureParameterNames']]
        rn = [x['Name'] for x in htree['RealParameterNames']]

        def set_tex(name, entry, bitmap):
            if name not in tn: raise ValueError('glow template without %s' % name)
            e = copy.deepcopy(entry)
            e['Bitmap'] = conv.want(bitmap, 'mcc')
            pp['TextureConstants'][tn.index(name)] = e

        def set_real(name, values):
            if name in rn and rn.index(name) < len(pp['RealConstants']):
                pp['RealConstants'][rn.index(name)]['Values'] = [float(x) for x in values]

        set_tex('self_illum_map', s['mask_tex'], s['mask'])
        set_tex('self_illum_detail_map', s['detail_tex'], s['detail'])
        set_real('self_illum_map', s['mask_xform'])
        set_real('self_illum_detail_map', s['detail_xform'])
        set_real('self_illum_color', list(s['colour'][:3]) + [1.0])
        set_real('self_illum_intensity', [s['intensity']] * 4)
        set_real('albedo_color', [0.0, 0.0, 0.0, 1.0])       # the halogram's albedo * light term: nothing
        # DIAGNOSTIC ONLY (MCC_DEBUG_GLOW_TINT=1): each terrain shader's glow one pure colour, at least intensity 4
        import os
        if os.environ.get('MCC_DEBUG_GLOW_TINT'):
            leaf = ref[1].rpartition('\\')[2]
            col = next((c for k, c in (('distant_mountains', [1, 0, 0]), ('terrainmesh', [0, 1, 0]),
                                       ('island_rock', [0, 0, 1]), ('lct_rocks', [1, 1, 0]), ('lava_ground', [1, 0, 1]),
                                       ('main_wall', [0, 1, 1])) if k in leaf), [1, 1, 1])
            set_real('self_illum_color', col + [1.0])
            set_real('self_illum_intensity', [max(4.0, s['intensity'])] * 4)
            self.note('DEBUG terrain glow tinted', (leaf, col))
        return tree
