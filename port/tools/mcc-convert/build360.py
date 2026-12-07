"""360 resources the converter makes: bitmap textures and render geometry, as (definition data, segment bytes,
fixups, interop locations, root address) for ResourceBuilder.add_resource."""
import struct, sys, zlib
sys.path.insert(0, '/home/claude/mcc/conv')
import texconv, geomconv, geomdef

ADDR_DEF, ADDR_REQ, ADDR_OPT = 1, 2, 3


def enc(part, off):
    return (part << 29) | off


def fixup(offset, part, target):
    return {'BlockOffset': offset, 'Address': (enc(part, target),)}


# ---------------------------------------------------------------- bitmaps
def bitmap_definition(w, h, depth, levels, typ, split, d3dformat, primary_size, secondary_size):
    """the 64-byte 360 bitmap_texture_interop_resource control data with its fixups"""
    dd = bytearray(64)
    struct.pack_into('>I', dd, 0, primary_size)
    struct.pack_into('>I', dd, 0x14, secondary_size)
    struct.pack_into('>hhBbBBI', dd, 0x28, w, h, depth, levels, typ, 1 if split else 0, d3dformat)
    struct.pack_into('>I', dd, 0x3c, 0xb0063001)
    fx = [fixup(12, ADDR_REQ, 0)]
    if secondary_size: fx.append(fixup(32, ADDR_OPT, 0))
    fx.append(fixup(0x34, ADDR_DEF, 0))
    return bytes(dd), fx, enc(ADDR_DEF, 0x34)


# the largest texture a converted map keeps: MCC's maps carry about three times the texture data a 360 map can hold
# in memory (Icebox: 386 MB against Avalanche's 128 MB), so larger MCC textures lose their top levels
MAX_TEXTURE_SIZE = 512
# textures the scenario's sky objects draw with: the sky is a few large textures seen across the whole screen, so they
# keep their resolution up to the largest retail Halo 3 uses (shrine copper_plate_bump, 1024x4096)
MAX_SKY_TEXTURE_SIZE = 4096


def drop_top_levels(fmt, typ, w, h, depth, levels, primary, secondary, max_size):
    """MCC texture data without the levels above max_size: (w, h, depth, levels, primary, secondary)"""
    layers = 6 if typ == 2 else (depth if typ == 3 else 1)
    while max(w, h) > max_size and levels > 1 and typ != 1:
        lv = texconv.dx11_levels(fmt, w, h, 1, levels, layers)
        if secondary:      # secondary: level 0 of every layer; primary: levels 1.. of each layer
            out = primary
        else:              # primary: every level of each layer, layer by layer
            out, o = bytearray(), 0
            for layer in range(layers):
                o += lv[0][3]
                n = sum(x[3] for x in lv[1:])
                out += primary[o:o + n]
                o += n
            out = bytes(out)
        w, h, levels, primary, secondary = max(1, w >> 1), max(1, h >> 1), levels - 1, out, b''
    return w, h, depth, levels, primary, secondary


def a16b16g16r16_to_a8r8g8b8(data):
    """MCC A16B16G16R16 texels (bitmap format 28: R, G, B, A little-endian 16-bit) -> A8R8G8B8 (format 11: B, G, R, A
    bytes), level for level. No retail map has format 28 and the port's Xenos 16_16_16_16 path lost its alpha: every
    card textured with Sky Bridge's sly_clouds_r_01 (a soft round blob whose alpha fades the card to its edges: Sky
    Bridge's fog sheet, Lockup's smoke sheets) drew as a flat slab with hard straight edges. 8 bits a channel keep the
    blob."""
    import numpy as np
    if not data: return data
    px = np.frombuffer(data[:len(data) // 8 * 8], '<u2').reshape(-1, 4).astype(np.uint32)
    px8 = ((px * 255 + 32767) // 65535).astype(np.uint8)
    return px8[:, [2, 1, 0, 3]].tobytes()


def convert_bitmap_image(img, mcc_definition, req, opt, max_size=MAX_TEXTURE_SIZE, allow_split=True):
    """MCC image + its resource -> (definition, fixups, root, primary bytes, secondary bytes); the image's size
    fields follow the levels kept"""
    psize = struct.unpack_from('<I', mcc_definition, 0)[0]
    ssize = struct.unpack_from('<I', mcc_definition, 0x14)[0]
    w, h = struct.unpack_from('<hh', mcc_definition, 0x28)
    depth, levels, typ, hires = struct.unpack_from('<BbBB', mcc_definition, 0x2c)
    primary, secondary = bytes(req[:psize]), bytes(opt[:ssize]) if ssize else b''
    if img['Format'] == 28:
        primary, secondary = a16b16g16r16_to_a8r8g8b8(primary), a16b16g16r16_to_a8r8g8b8(secondary)
        img['Format'] = 11
    if img['Format'] == 29:
        # V16U16 (MCC R16G16_SNORM), which no 360 map has (the H2 capital ship and battle cruiser bumps of Digsite's
        # E3 2006): V8U8 (R8G8_SNORM), the high byte of each channel
        primary, secondary = primary[1::2], secondary[1::2]
        img['Format'] = 22
    w0 = w
    w, h, depth, levels, primary, secondary = drop_top_levels(img['Format'], typ, w, h, depth, levels, primary,
                                                              secondary, max_size)
    if w != w0:
        img['Width'], img['Height'], img['MipmapCount'] = w, h, levels - 1
    prim, sec, fmtv, split = texconv.convert(img['Format'], img['Curve'], typ, w, h, depth, levels, primary, secondary,
                                             allow_split)
    layers = 6 if typ == 2 else (depth if typ == 3 else 1)
    img['PixelDataSize'] = 0
    img['HighResPixelsSize'] = texconv.dx11_levels(img['Format'], w, h, 1, 1, layers)[0][3] * layers if split else 0
    dd, fx, root = bitmap_definition(w, h, depth, levels, typ, split, fmtv, len(prim), len(sec))
    return dd, fx, root, prim, sec, split


def placeholder_bitmap(img):
    """a 4x4 one-level texture of the image's format (for MCC bitmaps whose data no source has): neutral"""
    fmt = img['Format']
    bw, bpb = texconv.BLOCK.get(fmt, (1, 4))
    w, h = 4, 4
    blocks = ((w + bw - 1) // bw) * ((h + bw - 1) // bw)
    # neutral, as Halo Online (ElDewrito) draws a shader's empty texture slot: the template's default, 50% grey for a
    # colour or mask map; a normal map's zero block is already flat
    grey = struct.pack('<HHI', 0x8410, 0x8410, 0)                     # DXT colour block, both ends 50% grey
    block = {14: grey, 15: b'\xff' * 8 + grey, 16: b'\xff\xff' + bytes(6) + grey,
             11: b'\x80\x80\x80\xff'}.get(fmt)
    data = block * blocks if block is not None and len(block) == bpb else bytes(blocks * bpb)
    prim, sec, fmtv, split = texconv.convert(fmt, img['Curve'], 0, w, h, 1, 1, data, b'')
    dd, fx, root = bitmap_definition(w, h, 1, 1, 0, False, fmtv, len(prim), 0)
    return dd, fx, root, prim, b'', False


# ---------------------------------------------------------------- render geometry
def geometry_definition(vertex_buffers, index_buffers, segment):
    """vertex_buffers: [(count, format, stride, data)], index_buffers: [(format, data)] ->
    (definition, segment, fixups, interops, root): laid out as the retail maps lay it out"""
    seg = bytearray(segment)
    dd = bytearray()
    fx, interops = [], []
    vb_defs, ib_defs = [], []
    for count, fmt, stride, data in vertex_buffers:
        off = len(seg); seg += data
        while len(seg) % 4: seg.append(0)
        o = len(dd); dd += struct.pack('>ihhIIIII', count, fmt, stride, len(data), 0, 0, 0, 0)
        fx.append(fixup(o + 20, ADDR_REQ, off)); vb_defs.append(o)
    vb_d3d = len(dd)
    for k, o in enumerate(vb_defs):
        d = len(dd); dd += struct.pack('>III', 0, 0, 0)
        fx.append(fixup(d, ADDR_DEF, o)); interops.append({'Address': (enc(ADDR_DEF, d),), 'ResourceStructureTypeIndex': 0})
    for fmt, data in index_buffers:
        off = len(seg); seg += data
        while len(seg) % 4: seg.append(0)
        o = len(dd); dd += struct.pack('>iIIIII', fmt, len(data), 0, 0, 0, 0)
        fx.append(fixup(o + 16, ADDR_REQ, off)); ib_defs.append(o)
    ib_d3d = len(dd)
    for o in ib_defs:
        d = len(dd); dd += struct.pack('>III', 0, 0, 0)
        fx.append(fixup(d, ADDR_DEF, o)); interops.append({'Address': (enc(ADDR_DEF, d),), 'ResourceStructureTypeIndex': 1})
    root = len(dd)
    dd += struct.pack('>12I', 0, 0, 0, 0, 0, 0, len(vb_defs), 0, 0, len(ib_defs), 0, 0)
    if vb_defs: fx.append(fixup(root + 28, ADDR_DEF, vb_d3d))
    if ib_defs: fx.append(fixup(root + 40, ADDR_DEF, ib_d3d))
    return bytes(dd), bytes(seg), fx, interops, enc(ADDR_DEF, root)


def halo3_water(p, req, w):
    """Halo 3's water buffers for a mesh that carries Halo Online's (PC) ones. Halo Online keeps, per triangle corner
    in index order, a pre-expanded world vertex in slot 6 (bitmap-era format 28 here, 0x34 bytes a corner) and its
    tessellation parameters in slot 7 (0x18 bytes a corner: local info, base texcoord, each three floats, packed at
    0x18 though the buffer is declared 0x24 a vertex). Halo 3's water renderer reads slot 6 as water triangle indices
    (format 26: per triangle, three (mesh vertex, water vertex) pairs; the tessellation pass and the shading pass fetch
    the mesh vertex from stream 0 and the water vertex from slot 7) and slot 7 as 0x24-byte parameters (local info,
    three unused floats, base texcoord). Read as they were, Reactor's pool tessellated garbage and never drew, though
    its collision and splashes worked. w: {'vb6', 'vb7', 'ib0', 'parts': [(first index, index count)]}, the water
    parts in mesh part order. Returns {vertex buffer index: (format, count, MCC-layout bytes)}."""
    ib = p['index'][w['ib0']]
    o = ib['addr'] & 0x1fffffff
    idx = struct.unpack_from('<%dH' % (ib['size'] // 2), req, o)
    v7 = p['vertex'][w['vb7']]
    corners = min(v7['count'], v7['size'] // 0x18)          # the rest is the declared 0x24 stride's zero padding
    o7 = v7['addr'] & 0x1fffffff
    tri = bytearray()
    for first, count in w['parts']:
        for t in range(count // 3):
            pairs = []
            for k in range(3):
                j = first + 3 * t + k
                if j >= corners: raise ValueError('water corner %d beyond the %d parameters' % (j, corners))
                pairs += [idx[j], j]
            tri += struct.pack('<6H', *pairs)
    par = bytearray()
    for j in range(corners):
        li0, li1, li2, bt0, bt1, bt2 = struct.unpack_from('<6f', req, o7 + 0x18 * j)
        par += struct.pack('<9f', li0, li1, li2, 0.0, 0.0, 0.0, bt0, bt1, bt2)
    return {w['vb6']: (26, len(tri) // 12, bytes(tri)), w['vb7']: (27, corners, bytes(par))}


def convert_geometry(mcc_definition, entry, req, vertex_order=None, water=None):
    """an MCC render_geometry_api_resource_definition -> 360 (definition, segment, fixups, interops, root).
    vertex_order: {vertex buffer index: [source vertex for each new vertex]} (a decorator mesh's strips rebuilt).
    water: [halo3_water spec] for meshes whose water buffers are Halo Online's"""
    p = geomdef.parse(mcc_definition, entry, '<')
    replaced = {}
    for w in water or ():
        if p['vertex'][w['vb6']]['format'] == 28:
            replaced.update(halo3_water(p, req, w))
    vbs, ibs = [], []
    for k, vb in enumerate(p['vertex']):
        o = vb['addr'] & 0x1fffffff
        data = bytes(req[o:o + vb['size']])
        fmt, n = vb['format'], vb['count']
        if k in replaced:
            fmt, n, data = replaced[k]
        out, stride, _, count = geomconv.convert_vertices(fmt, n, data)
        if vertex_order and k in vertex_order:
            if count != n:
                raise ValueError('vertex buffer %d: %d elements for %d vertices' % (k, count, vb['count']))
            out = b''.join(out[i * stride:(i + 1) * stride] for i in vertex_order[k])
            count = len(vertex_order[k])
        vbs.append((count, fmt, stride, out))
    for ib in p['index']:
        o = ib['addr'] & 0x1fffffff
        ibs.append((ib['format'], geomconv.convert_indices(2, bytes(req[o:o + ib['size']]))))
    return geometry_definition(vbs, ibs, b'')


def convert_mopp_code_sequence(blob, size_and_flags=0x30):
    """Per-mesh visibility MOPP data (render geometry MeshClusterVisibility MoppCode): serialized hkpMoppCodes back to
    back, each a header then its code bytes, the next at (size + 63) & ~15. MCC writes the 64-bit little-endian header
    (vtable u64, size/flags u16 0x30 + refcount u16 0x80 at +8, offset float4 at +0x10, array pointer u64 at +0x20,
    size at +0x28, capacity at +0x2c); the 360 game reads the 32-bit big-endian one (vtable u32, 0x0030 0x0080 at
    +4, offset float4 at +0x10, pointer at +0x20, size at +0x24, capacity at +0x28, build type byte at +0x2c). The code
    always starts at +0x30 and the step is the same in both, so each header is rewritten in place. Retail capacity
    equals the size; its build-type byte is uninitialised (0 is the most common value). Left unconverted, the game read
    a size of 0 and ran the next header as MOPP code, endlessly reporting 'Unknown command'.
    A physics model's MoppData is the same sequence (its Mopps' codes); retail's headers there have 0 in the size/flags
    word (size_and_flags=0)."""
    # MCC's header words other than the offset and size can hold the debug fill cbcbcbcb (Burnout, Diamondback): the
    # layout is recognised by the sizes chaining exactly to the end of the data, not by the 0x30/0x80 words
    if len(blob) < 0x30: return blob
    o = 0
    while o + 0x30 <= len(blob):
        size = struct.unpack_from('<I', blob, o + 0x28)[0]
        if size == 0 or size > len(blob): return blob
        o += (size + 63) & ~15
    if o != len(blob): return blob
    out = bytearray(blob)
    o = 0
    while o + 0x30 <= len(blob):
        offset = struct.unpack_from('<4f', blob, o + 0x10)
        size = struct.unpack_from('<I', blob, o + 0x28)[0]
        struct.pack_into('>IHHII4fIIIB3x', out, o, 0, size_and_flags, 0x80, 0, 0, *offset, 0, size, size, 0)
        step = (size + 63) & ~15
        if o + step > len(blob):
            raise ValueError('MOPP code runs past its data (%d at %#x of %d)' % (size, o, len(blob)))
        o += step
    if o != len(blob):
        raise ValueError('MOPP code sequence ends at %#x of %d' % (o, len(blob)))
    return bytes(out)
