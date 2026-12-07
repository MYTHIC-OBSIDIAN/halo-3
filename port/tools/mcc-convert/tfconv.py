"""Tags from MCC editing-kit tag files (tagfile.TagFiles) made into what a cache build makes of them: what Halo 3's
tool does when it builds a map, done here for the few groups whose tag files hold source data (Digsite's objects, which
no MCC map has built).

  bitmaps     the tag file's processed pixel data (the pixels MCC's resource holds, level 0 first) as the 360's
              texture resource
  models      the per-mesh raw vertices and strips (positions and texture coordinates already in the mesh's
              compression box) as the 360's vertex and index buffers: rigid / skinned / world vertices, and the
              ambient PRT or empty second stream retail's object meshes carry
  shaders     the render method's options and named parameters as the postprocess block (template, textures,
              constants, animated functions and their routing) of the nearest 360 template"""
import collections, copy, math, struct
import build360, geomconv, rmroutes, texconv

PRT_AMBIENT_UNOCCLUDED = 0.28209479177387814      # SH band 0 of an unoccluded vertex (1 / (2 sqrt(pi)))


class TagFileConverter:
    def __init__(self, conv, note):
        self.c = conv
        self.note = note

    # ------------------------------------------------------------------ bitmaps
    def bitm(self, ref, t):
        c = self.c
        pix = t.get('ProcessedPixelData') or b''
        hw = []
        o = 0
        for k, img in enumerate(t['Images']):
            fmt, w, h, d, typ = img['Format'], img['Width'], img['Height'], img['Depth'], img['Type']
            levels = img['MipmapCount'] + 1
            layers = 6 if typ == 2 else (d if typ == 3 else 1)
            d3 = d if typ == 1 else 1
            if fmt not in texconv.BLOCK:
                self.note('tag file bitmap format not converted (placeholder)', (ref[1], fmt)); data = None
            else:
                size = sum(x[3] for x in texconv.dx11_levels(fmt, w, h, d3, levels, layers)) * layers
                start = img['PixelDataOffset'] if 0 < img['PixelDataOffset'] < len(pix) else o
                data = pix[start:start + size]
                o = start + size
                if len(data) < size:
                    self.note('tag file bitmap short of pixel data (placeholder)', (ref[1], k, len(data), size))
                    data = None
            img['XboxFlags'] = 2 | 16
            img['RuntimeTagBaseAddress'] = 0
            if data is not None:
                if typ == 2: self.note('tag file cube map (faces taken in MCC order)', ref[1])
                mdd = bytearray(0x30)
                struct.pack_into('<I', mdd, 0, len(data))
                struct.pack_into('<hhBbBB', mdd, 0x28, w, h, d, levels, typ, 0)
                cap = c.texture_caps.get(ref[1], build360.MAX_TEXTURE_SIZE)
                if c.interface_bitmap(ref) and max(w, h) > cap:
                    cap = max(w, h); self.note('interface bitmap kept at its size', (ref[1], w, h))
                dd, fx, root, prim, sec, split = build360.convert_bitmap_image(
                    img, bytes(mdd), data, b'', max_size=cap, allow_split=tuple(ref) not in c.fp_bitmaps)
            else:
                dd, fx, root, prim, sec, split = build360.placeholder_bitmap(img)
            if split: img['XboxFlags'] |= 32
            interop = [{'Address': (root,), 'ResourceStructureTypeIndex': c.rb.interop_index('s_tag_d3d_texture')}]
            hw.append({'Gen3ResourceID': (c.add_converted(ref, 'bitmap_texture_interop_resource', dd, fx, interop,
                                                          root, prim, sec),), 'Unused': 0})
        t['HardwareTextures'] = hw
        t['InterleavedHardwareTextures'] = []
        t['ProcessedPixelData'] = b''
        t['SourceData'] = b''
        return t

    # ------------------------------------------------------------------ render models
    @staticmethod
    def vertices(vtype, raw):
        """MCC (D3D11) vertex bytes of a mesh's raw vertices: (format, bytes). Quantized as MCC's builds of the same
        tags are (Farm's masterchief_beta and vortex_equipment, compared): positions and texture coordinates truncated
        in single precision, normals, tangents and binormals as unsigned 16-bit rounded then shifted to signed, node
        weights rounded"""
        import numpy as np
        f32 = np.float32
        n = len(raw)
        vec = lambda k: np.array([v[k] for v in raw], dtype=f32).reshape(n, -1)
        def unit(x):
            q = np.floor((x.astype(np.float64) + 1.0) / 2.0 * 65535.0 + 0.5).astype(np.int64) - 32768
            return np.concatenate([np.clip(q, -32768, 32767), np.zeros((n, 1), np.int64)], 1).astype('<i2')
        frame = np.concatenate([unit(vec('Normal')), unit(vec('Tangent')), unit(vec('Binormal'))], 1)
        if vtype == 0:
            pos = vec('Position').astype('<f4'); uv = vec('Texcoord').astype('<f4')
            rows = [np.concatenate([pos.view(np.uint8), uv.view(np.uint8), frame.view(np.uint8)], 1)]
            return 1, rows[0].tobytes()
        q = lambda x: np.clip(np.trunc(x * f32(65535.0)), 0, 65535).astype('<u2')
        pos = np.concatenate([q(vec('Position')), np.zeros((n, 1), '<u2')], 1)
        uv = q(vec('Texcoord'))
        parts = [pos.view(np.uint8), uv.view(np.uint8), frame.view(np.uint8)]
        if vtype == 2:
            idx = np.array([v['NodeIndices'] for v in raw], dtype=np.int64)
            idx = np.where((idx == 255) | (idx < 0), 0, idx).astype(np.uint8)
            wts = np.clip(np.floor(vec('NodeWeights').astype(np.float64) * 255.0 + 0.5), 0, 255).astype(np.uint8)
            parts += [idx, wts]
        return (3 if vtype == 2 else 2), np.concatenate(parts, 1).tobytes()

    def geometry(self, ref, geo):
        c = self.c
        raws = geo.get('GeometryTagResources') or []
        vbs, ibs = [], []
        for mi, me in enumerate(geo['Meshes']):
            me['VertexBufferIndices'] = [-1] * 8
            me['IndexBufferIndices'] = [-1, -1]
            if mi >= len(raws) or not raws[mi]['RawVertices']:
                continue
            raw = raws[mi]
            vtype = me['Type']
            if vtype not in (0, 1, 2):
                self.note('tag file mesh vertex type not built (mesh left empty)', (ref[1], mi, vtype)); continue
            fmt, data = self.vertices(vtype, raw['RawVertices'])
            n = len(raw['RawVertices'])
            out, stride, _, count = geomconv.convert_vertices(fmt, n, data)
            me['VertexBufferIndices'][0] = len(vbs); vbs.append((count, fmt, stride, out))
            if vtype in (1, 2) and me['PrtType'] == 0:
                # retail's object meshes without PRT: an empty second stream (format 4), as MCC's builds have
                out4, stride4, _, c4 = geomconv.convert_vertices(4, n, bytes(4 * n))
                me['VertexBufferIndices'][1] = len(vbs); vbs.append((c4, 4, stride4, out4))
            elif vtype in (1, 2):
                # ambient PRT, unoccluded (the tag file has no PRT result: tool computes it when it builds the map)
                out9, stride9, _, c9 = geomconv.convert_vertices(9, n, struct.pack('<%df' % n, *[PRT_AMBIENT_UNOCCLUDED] * n))
                me['PrtType'] = 1
                me['VertexBufferIndices'][3] = len(vbs); vbs.append((c9, 9, stride9, out9))
            idx = struct.pack('<%dH' % len(raw['RawIndices']), *[x['Word'] & 0xffff for x in raw['RawIndices']])
            me['IndexBufferIndices'][0] = len(ibs)
            ibs.append((me['IndexBufferType'], geomconv.convert_indices(2, idx)))
        geo['GeometryTagResources'] = []
        if not vbs:
            geo['Resource']['Gen3ResourceID'] = (0xffffffff,)
            return
        dd, seg, fx, io, root = build360.geometry_definition(vbs, ibs, b'')
        geo['Resource']['Gen3ResourceID'] = (c.add_converted(ref, 'render_geometry_api_resource_definition', dd, fx,
                                                             io, root, seg),)
        self.note('tag file geometry built', (ref[1], len(vbs), len(ibs)))

    def ho_geometry(self, ref, geo, tagdata, resources):
        """a Halo Online render geometry whose resource is in `resources` (hores.ResourceCache: a mod package's):
        (hores.Sources: the mod package's, or Halo Online's own copied out); its vertex buffers (MS23: world, rigid and skinned vertices of floats, positions and texture coordinates in the
        compressed space, node indices and weights as bytes) read into raw vertices and built as a tag file's are.
        Returns False when the resource is not there (base Halo Online resources are not read)"""
        import hores
        ptr = (geo.get('Resource') or {}).get('HaloOnlinePageableResource')
        if not ptr: return False
        page, data = hores.pageable(tagdata, ptr)
        if resources is None or not resources.has(page): return False
        pd = resources.get(page)
        if pd is None: return False
        vbs, ibs = hores.geometry_buffers(pd, data)
        raws = []
        for me in geo['Meshes']:
            vi = me['VertexBufferIndices'][0] if me.get('VertexBufferIndices') else -1
            ii = me['IndexBufferIndices'][0] if me.get('IndexBufferIndices') else -1
            if vi < 0 or vi >= len(vbs) or ii < 0 or ii >= len(ibs):
                raws.append({'RawVertices': [], 'RawIndices': []}); continue
            count, fmt, size, b = vbs[vi]
            vs = []
            for j in range(count):
                o = j * size
                p, uv, n, tg, bn = (struct.unpack_from('<3f', b, o), struct.unpack_from('<2f', b, o + 12),
                                    struct.unpack_from('<3f', b, o + 20), struct.unpack_from('<3f', b, o + 32),
                                    struct.unpack_from('<3f', b, o + 44))
                v = {'Position': p, 'Texcoord': uv, 'Normal': n, 'Tangent': tg, 'Binormal': bn}
                if fmt == 3:
                    v['NodeIndices'] = tuple(b[o + 56:o + 60])
                    v['NodeWeights'] = tuple(x / 255.0 for x in b[o + 60:o + 64])
                vs.append(v)
            _, ib = ibs[ii]
            raws.append({'RawVertices': vs,
                         'RawIndices': [{'Word': w} for w in struct.unpack('<%dH' % (len(ib) // 2), ib)]})
        geo['GeometryTagResources'] = raws
        self.geometry(ref, geo)
        self.note('Halo Online geometry from the mod package', (ref[1], len(vbs), len(ibs)))
        return True

    def mode(self, ref, t):
        self.geometry(ref, t['Geometry'])
        t['Geometry']['RuntimeFlags'] = t['Geometry'].get('RuntimeFlags', 0) | 1     # as MCC's builds (4 -> 5)
        if not t.get('RuntimeNodeOrientations') and t.get('Nodes'):
            t['RuntimeNodeOrientations'] = [{'Rotation': tuple(n['DefaultRotation']),
                                              'Translation': tuple(n['DefaultTranslation']), 'Scale': 1.0}
                                             for n in t['Nodes']]
        return t

    # ------------------------------------------------------------------ shaders
    # animated parameter types (render method animated parameter: value, color, scale uniform, scale x, scale y,
    # translation x, translation y, frame index, alpha)
    VALUE, COLOR, SCALE_UNIFORM, SCALE_X, SCALE_Y, TRANSLATION_X, TRANSLATION_Y, FRAME_INDEX, ALPHA = range(9)

    @staticmethod
    def static_value(data):
        """what a function gives a parameter that does not change, as tool stores it: a colour function's first colour
        (r, g, b, a), otherwise its first value (Farm's built shaders: metal_grey roughness 0.17 from a function of
        0.17 and 1.0, rubber_tire height_scale 0.075 from 0.075 and 1.0; the second, taken before, set the med kit's
        inside's parallax height scale 1.0 for 0.1 and drew it dark)"""
        if len(data) < 12: return None
        if data[2]:
            argb = struct.unpack_from('>I', data, 4)[0]
            return tuple(((argb >> s) & 0xff) / 255.0 for s in (16, 8, 0, 24))
        return struct.unpack_from('>f', data, 4)[0]

    def shader(self, ref, t):
        c = self.c
        base = t.get('BaseRenderMethod')
        if not base:
            self.note('tag file render method without a definition (left as it is)', ref); return t
        opts = [o['OptionIndex'] for o in t.get('Options', [])]
        if base[1] == 'shaders\\shader' and len(opts) > 8 and opts[8]:
            # parallax off: the 360's parallax drew Digsite's med kit's inside black (its MCC look is the plain base map:
            # the syringes and foam of med_kit_diffuse)
            self.note('tag file shader drawn without parallax', ref[1])
            opts[8] = 0; t['Options'][8]['OptionIndex'] = 0
        mt = ('rmt2', base[1] + '_templates\\_' + '_'.join(str(x) for x in opts + [0] * (16 - len(opts))))
        ht = c.shaders.template_for(mt)
        if ht is None:
            self.note('tag file render method without a 360 template (left without)', (ref[1], mt[1])); return t
        htree = c.shaders.template_tree(ht, '360')
        hn = {k: [x['Name'] for x in htree[k]] for k in ('TextureParameterNames', 'RealParameterNames',
                                                           'IntegerParameterNames', 'BooleanParameterNames')}
        sample = c.shaders.sample(ref[0], ht)
        spp = next((p for p in sample[0]['ShaderProperties'] if p['Template'] == ht), None) if sample else None
        tex, reals, bools = [], [], []
        texv, realv, bits = [], [], 0
        functions, animated_of = [], collections.defaultdict(list)     # parameter name -> [(type, function index)]
        # a name the tag lists twice (Digsite's med_kit_inside: env_tint_color as an argb colour with no value, then as
        # a colour with its function): the one with a value, a colour before an argb colour; read once, where the first
        # stood. Read both, the empty one came first and gave the template white: the dark inside reflected the room
        # at full strength
        chosen = {}
        for p in t.get('Parameters', []):
            q = chosen.get(p['Name'])
            rank = lambda x: (bool(x.get('AnimatedParameters')) or bool(x.get('Bitmap')), x['ParameterType'] == 1)
            if q is None or rank(p) > rank(q): chosen[p['Name']] = p
        if len(chosen) < len(t.get('Parameters', [])):
            self.note('tag file shader parameter listed twice (the one with a value read)', ref[1])
        seen = set()
        for p in t.get('Parameters', []):
            if p['Name'] in seen: continue
            seen.add(p['Name'])
            p = chosen[p['Name']]
            name, ptype = p['Name'], p['ParameterType']
            xform = [1.0, 1.0, 0.0, 0.0]
            value = p.get('RealValue', 0.0)
            colour = None
            for a in p.get('AnimatedParameters', []):
                data = a['Function']['Data']
                v = self.static_value(data)
                animated = bool(a.get('InputName') or a.get('RangeName') or a.get('TimePeriod'))
                if animated:
                    animated_of[name].append((a['Type'], len(functions)))
                    functions.append(copy.deepcopy(a))
                if v is None: continue
                at = a['Type']
                if at == self.VALUE and not isinstance(v, tuple): value = v
                elif at == self.COLOR and isinstance(v, tuple): colour = list(v[:3]) + [1.0]
                elif at == self.ALPHA and not isinstance(v, tuple):
                    colour = (colour or [1.0, 1.0, 1.0, 1.0])[:3] + [v]
                elif at in (self.SCALE_UNIFORM, self.SCALE_X, self.SCALE_Y) and not isinstance(v, tuple):
                    if at in (self.SCALE_UNIFORM, self.SCALE_X): xform[0] = v
                    if at in (self.SCALE_UNIFORM, self.SCALE_Y): xform[1] = v
                elif at in (self.TRANSLATION_X, self.TRANSLATION_Y) and not isinstance(v, tuple) and not animated:
                    xform[2 if at == self.TRANSLATION_X else 3] = v
            if ptype == 0:          # bitmap
                if p.get('Bitmap'):
                    tex.append(name)
                    texv.append({'Bitmap': p['Bitmap'], 'BitmapIndex': 0,
                                 'SamplerAddressMode': {'SamplerAddressUV': p.get('BitmapAddressMode', 0)},
                                 'FilterMode': p.get('BitmapFilterMode', 0),
                                 'ExternTextureMode': p.get('BitmapExternRTTMode', 0),
                                 'TextureTransformConstantIndex': -1, 'TextureTransformOverlayIndices': {'Integer': 0}})
                reals.append(name); realv.append({'Values': xform})
            elif ptype in (1, 5):   # colour, argb colour
                reals.append(name); realv.append({'Values': colour or [1.0, 1.0, 1.0, 1.0]})
            elif ptype == 2:        # real
                reals.append(name); realv.append({'Values': [value] * 4})
            elif ptype == 4:        # boolean
                bools.append(name)
                if p.get('IntBoolValue'): bits |= 1 << (len(bools) - 1)
            elif ptype == 3:
                self.note('tag file shader integer parameter left at the template default', (ref[1], name))
        c.shaders.tagfile_template = {
            'TextureParameterNames': [{'Name': n} for n in tex], 'RealParameterNames': [{'Name': n} for n in reals],
            'IntegerParameterNames': [], 'BooleanParameterNames': [{'Name': n} for n in bools]}
        pp = copy.deepcopy(spp) if spp is not None else {}
        pp.update({'Template': mt, 'TextureConstants': texv, 'RealConstants': realv, 'IntegerConstants': [],
                   'BooleanConstants': bits, 'EntryPoints': [], 'Passes': [], 'RoutingInfo': [], 'Functions': []})
        t['ShaderProperties'] = [pp]
        c.shaders.convert(ref, t, origin='tagfile')
        pp = t['ShaderProperties'][0]
        if pp.get('Template') != ht: return t
        # the textures' transform constants, and the animated parameters' functions and routing
        animated = {}
        for i, tc in enumerate(pp['TextureConstants']):
            if i >= len(hn['TextureParameterNames']): break
            name = hn['TextureParameterNames'][i]
            tc['TextureTransformConstantIndex'] = hn['RealParameterNames'].index(name) \
                if name in hn['RealParameterNames'] else -1
            xf = sorted(f for at, f in animated_of.get(name, ()) if at in (2, 3, 4, 5, 6))
            tc['TextureTransformOverlayIndices'] = {'Integer': (len(xf) << 10 | xf[0]) if xf else 0}
            fr = [f for at, f in animated_of.get(name, ()) if at == self.FRAME_INDEX]
            if fr: animated[('Texture', i)] = fr
        for name, fs in animated_of.items():
            if name not in hn['RealParameterNames']: 
                self.note('tag file animated parameter not in the 360 template', (ref[1], name)); continue
            ri = hn['RealParameterNames'].index(name)
            real_fs = sorted(f for at, f in fs if at != self.FRAME_INDEX)
            if real_fs:
                animated[('RealVertex', ri)] = real_fs
                animated[('RealPixel', ri)] = real_fs
        pp['Functions'] = [{'Type': f['Type'], 'InputName': f.get('InputName', ''), 'RangeName': f.get('RangeName', ''),
                            'TimePeriod': f.get('TimePeriod', 0.0), 'Function': copy.deepcopy(f['Function'])}
                           for f in functions]
        pp['EntryPoints'], pp['Passes'], pp['RoutingInfo'] = rmroutes.rebuild(htree, animated)
        if functions: self.note('tag file shader animated', (ref[1], len(functions)))
        return t

    # ------------------------------------------------------------------ animation graphs
    def jmad(self, ref, t):
        """the tag resource groups' animation data (a tag file holds it whole, in MCC's layout): converted as an MCC
        map's (animconv), into the 360's model_animation_tag_resource"""
        import animconv, tagfile
        from layout import layouts
        from resview import ResourceWriter, struct_key
        c = self.c
        key_mcc = struct_key(layouts('MCC'), 'TagTool.Tags.Resources.ModelAnimationTagResource')
        key_360 = struct_key(layouts('Original'), 'TagTool.Tags.Resources.ModelAnimationTagResource')
        for rg in t.get('ResourceGroups', []):
            holder = rg['ResourceReference']
            d = holder['Gen3ResourceID'][0]
            if d == 0xffffffff or (d & 0xff000000) != tagfile.RESOURCE_BASE:
                holder['Gen3ResourceID'] = (0xffffffff,); continue
            tr = c.tf.resource_tree(d, key_mcc)
            members = tr['GroupMembers'][2]
            for m in members:
                kind, part, data = m['AnimationData']
                # a tag keeps the uncompressed animated data (codec 2) after the rest, for recompressing; a map
                # holds none (tool drops it, and the 360's sizes say 0)
                un = m['PackedDataSizes']['UncompressedDataSize']
                if un and data and len(data) >= un and data[len(data) - un] == 2:
                    data = data[:len(data) - un]; m['PackedDataSizes']['UncompressedDataSize'] = 0
                    self.note('tag file uncompressed animation data dropped (tool drops it)', (ref[1], m['Name']))
                if data: m['AnimationData'] = (kind, part, animconv.to_360(m, data))
            from convert import map_refs
            map_refs(tr, lambda r: c.want(r, 'tagfile'))
            w = ResourceWriter(c.w.sids.value, c.w.ref_datum)
            dd, req, opt, fx, root = w.write_root(key_360, tr)
            holder['Gen3ResourceID'] = (c.add_converted(ref, 'model_animation_tag_resource', dd, fx, [], root, req,
                                                        opt),)
            self.note('tag file animations converted', (ref[1], len(members)))
        return t

    # ------------------------------------------------------------------ what tool fills in when it builds a map
    def read_any(self, ref):
        """a tag as its source has it (tag file, MCC map or 360 map), unconverted: for the values tool derives"""
        c = self.c
        if ref is None: return None
        if c.tf.exists(ref): return c.tf.read_tag(c.tf.index[ref])
        if ref in c.mcc.index: return c.mcc.read_tag(c.mcc.index[ref])
        p = c.S.where.get(ref)
        if p is not None:
            cc = c.S.cache(p)
            return cc.read_tag(cc.index[ref])
        return None

    def global_material(self, name):
        if not hasattr(self, '_gmat'):
            k = next(k for k in self.c.donor.index if k[0] == 'matg')
            self._gmat = {m['Name']: i for i, m in enumerate(self.c.donor.read_tag(self.c.donor.index[k])['Materials'])}
        return self._gmat.get(name, -1) if name else -1

    def hlmt(self, ref, t):
        import os
        if os.environ.get('MCC_TF_NO_PHYSICS') and t.get('PhysicsModel') and self.c.tf.exists(t['PhysicsModel']):
            self.note('TEST tag file physics model left out', ref[1]); t['PhysicsModel'] = None
        rm, cm, pm = self.read_any(t.get('RenderModel')), self.read_any(t.get('CollisionModel')), \
            self.read_any(t.get('PhysicsModel'))
        if rm is not None and not t.get('Nodes'):
            t['Nodes'] = [{'Name': n['Name'], 'ParentNode': n['ParentNode'], 'FirstChildNode': n['FirstChildNode'],
                           'NextSiblingNode': n['NextSiblingNode'], 'ImportNodeIndex': 0,
                           'DefaultTranslation': tuple(n['DefaultTranslation']),
                           'DefaultRotation': tuple(n['DefaultRotation']),
                           'DefaultScale': n['DefaultScale'] or 1.0,
                           'Inverse': tuple(n['InverseForward']) + tuple(n['InverseLeft']) + tuple(n['InverseUp'])
                                      + tuple(n['InversePosition'])} for n in rm['Nodes']]
        if not t.get('CollisionRegions'):
            # every region and permutation of the render, collision and physics models, in the order first met
            # the game indexes the render model's regions by the model's region index
            # (visibility_render_objects_geometry_in_cache), so the model has the render model's regions only, in its
            # order (a collision-only region, masterchief_first's arms, read past the render regions and crashed)
            regions = collections.OrderedDict()
            for tree in (rm, cm, pm):
                for r in (tree or {}).get('Regions', []):
                    if rm is not None and tree is not rm and r['Name'] not in regions: continue
                    perms = regions.setdefault(r['Name'], [])
                    perms += [p['Name'] for p in r['Permutations'] if p['Name'] not in perms]
            def index(tree, name):
                rs = [r['Name'] for r in (tree or {}).get('Regions', [])]
                return rs.index(name) if name in rs else -1
            out = []
            for name in regions:
                ci, pi = index(cm, name), index(pm, name)
                cperms = [p['Name'] for p in cm['Regions'][ci]['Permutations']] if ci >= 0 else []
                pperms = [p['Name'] for p in pm['Regions'][pi]['Permutations']] if pi >= 0 else []
                out.append({'Name': name, 'CollisionRegionIndex': ci, 'PhysicsRegionIndex': pi, 'Permutations': [
                    {'Name': p, 'Flags': 0,
                     'CollisionPermutationIndex': cperms.index(p) if p in cperms else (0 if cperms else -1),
                     'PhysicsPermutationIndex': pperms.index(p) if p in pperms else (0 if pperms else -1)}
                    for p in regions[name]]})
            t['CollisionRegions'] = out
        # variants: their regions and permutations found in the render model by name
        # a variant's region and permutation indices are the model's (model_find_permutation_possibilities)
        rregions = [(r['Name'], [p['Name'] for p in r['Permutations']]) for r in t.get('CollisionRegions', [])]
        rnames = [n for n, _ in rregions]
        mnames = [r['Name'] for r in t.get('CollisionRegions', [])]      # the model's regions (the game's region index)
        for v in t.get('Variants', []):
            mri = [-1] * 16
            for vi, vr in enumerate(v.get('Regions', [])):
                ri = rnames.index(vr['Name']) if vr['Name'] in rnames else -1
                vr['RenderModelRegionIndex'] = ri
                mi = mnames.index(vr['Name']) if vr['Name'] in mnames else -1
                if 0 <= mi < 16: mri[mi] = vi
                perms = rregions[ri][1] if ri >= 0 else []
                for p in vr.get('Permutations', []):
                    p['RenderModelPermutationIndex'] = perms.index(p['Name']) if p['Name'] in perms else -1
            if 'ModelRegionIndices' in v: v['ModelRegionIndices'] = mri[:len(v['ModelRegionIndices'])]
        cmats = [m['Name'] for m in (cm or {}).get('Materials', [])]
        for m in t.get('Materials', []):
            m['GlobalMaterialIndex'] = self.global_material(m.get('GlobalMaterialName') or m.get('MaterialName'))
            m['RuntimeCollisionMaterialIndex'] = cmats.index(m['MaterialName']) if m.get('MaterialName') in cmats else -1
            m['RuntimeDamagerMaterialIndex'] = -1
        # damage: global materials, recharge rates, the regions responses name, a damage part per node
        cregions = [r['Name'] for r in t.get('CollisionRegions', [])]
        ridx = lambda n: cregions.index(n) if n and n in cregions else -1
        inv = lambda x: 1.0 / max(x or 0.0, 0.001)
        for di in t.get('NewDamageInfo', []):
            di['GlobalIndirectMaterialIndex'] = self.global_material(di.get('GlobalIndirectMaterialName'))
            di['GlobalShieldMaterialIndex'] = self.global_material(di.get('GlobalShieldMaterialName'))
            di['RuntimeShieldRechargeVelocity'] = inv(di.get('ShieldRechargeTime'))
            di['RuntimeHealthRechargeVelocity'] = inv(di.get('RechargeTime'))
            if not di.get('RechargeFraction'): di['RechargeFraction'] = 1.0
            for ds in di.get('DamageSections', []):
                ds['RuntimeRechargeVelocity'] = 1.0 / ds['RechargeTime'] if ds.get('RechargeTime') else 0.0
                ds['ResurrectionRegionRuntimeIndex'] = ridx(ds.get('ResurrectionRestoredRegionName'))
                for ir in ds.get('InstantResponses', []):
                    ir['RuntimeRegionIndex'] = ridx(ir.get('Region'))
                    ir['SecondaryRuntimeRegionIndex'] = ridx(ir.get('SecondaryRegion'))
            if not di.get('Nodes'):
                di['Nodes'] = [{'RuntimeDamagePart': p} for p in self.body_parts(t.get('Nodes', []))]
        for v in t.get('Variants', []):
            for vr in v.get('Regions', []):
                ri = vr.get('RenderModelRegionIndex', -1)
                perms = rregions[ri][1] if ri >= 0 else []
                for p in vr.get('Permutations', []):
                    for stt in p.get('States', []):
                        if 'ModelPermutationIndex' in stt:
                            nm = stt.get('PermutationName') or stt.get('Name')
                            stt['ModelPermutationIndex'] = perms.index(nm) if nm in perms else -1
        if not t.get('DisappearDistance') and t.get('ModelObjectData'):
            r = max(o['Radius'] for o in t['ModelObjectData'])
            t['DisappearDistance'], t['BeginFadeDistance'] = 80.0 * r, 60.0 * r
        return t

    # a character's nodes' body parts, as tool gives them (Farm's built masterchief_beta and elite_delta): by the node's
    # name, a node of no part taking its parent's; models without a pelvis (vehicles) have none
    BODY_PARTS = {'pelvis': 0, 'spine': 0, 'spine1': 1, 'neck': 2, 'head': 2, 'l_clavicle': 3, 'l_upperarm': 3,
                  'l_forearm': 4, 'l_hand': 4, 'l_thigh': 6, 'r_clavicle': 7, 'r_upperarm': 7, 'r_forearm': 8,
                  'r_hand': 8, 'r_thigh': 10}

    def body_parts(self, nodes):
        if not any(n['Name'] == 'pelvis' for n in nodes): return [-1] * len(nodes)
        out = []
        for n in nodes:
            p = self.BODY_PARTS.get(n['Name'])
            if p is None: p = out[n['ParentNode']] if 0 <= n['ParentNode'] < len(out) else 0
            out.append(p)
        return out

    def bipd(self, ref, t):
        t['CosineStationaryTurningThreshold'] = math.cos(t['StationaryTurningThreshold'][0])
        if t.get('CrouchTransitionTime'): t['CrouchTransitionVelocity'] = 1.0 / t['CrouchTransitionTime']
        g = t['BipedGroundPhysics']
        g['RuntimeMinimumNormalK'] = math.cos(g['MaximumSlopeAngle'][0])
        g['RuntimeDownhillK0'] = -math.sin(g['DownhillFalloffAngle'][0])
        g['RuntimeDownhillK1'] = -math.sin(g['DownhillCutoffAngle'][0])
        g['RuntimeUphillK0'] = math.sin(g['UphillFalloffAngle'][0])
        g['RuntimeUphillK1'] = math.sin(g['UphillCutoffAngle'][0])
        t['LivingGlobalMaterialIndex'] = self.global_material(t.get('LivingMaterialName'))
        t['DeadGlobalMaterialIndex'] = self.global_material(t.get('DeadMaterialName'))
        hm = self.read_any(t.get('Model'))
        rm = self.read_any(hm.get('RenderModel')) if hm else None
        names = [n['Name'] for n in (rm or {}).get('Nodes', [])]
        t['HeadNodeIndex'] = names.index('head') if 'head' in names else -1
        t['PhysicsControlNodeIndex'] = names.index('physics_control') if 'physics_control' in names else -1
        if not t.get('PillShapes'):
            # the character's standing and crouching pills and its three dead spheres, as tool builds them (Farm's
            # elite_delta and masterchief_beta, compared): copied from a built biped and sized to this one
            tmpl = self.built_biped_shapes()
            if tmpl is not None:
                pills, spheres = copy.deepcopy(tmpl)
                r = t['Radius']
                for p, h in zip(pills, (t['HeightStanding'], t['HeightCrouching'])):
                    p['ShapeBase']['Radius'] = p['BottomRadius'] = p['TopRadius'] = r
                    p['Bottom'], p['Top'] = (0.0, 0.0, h - r), (0.0, 0.0, r)
                for s, k in zip(spheres, (1.0, 1.35, 1.7)):
                    s['ShapeBase']['Radius'] = s['ConvexBase']['Radius'] = r * k
                    s['Translation'] = (0.0, 0.0, r * k)
                t['PillShapes'], t['DeadSphereShapes'] = pills, spheres
        return t

    def built_biped_shapes(self):
        if not hasattr(self, '_shapes'):
            self._shapes = None
            c = self.c
            for k in [k for k in c.mcc.index if k[0] == 'bipd']:
                b = c.mcc.read_tag(c.mcc.index[k])
                if len(b.get('PillShapes', [])) == 2 and len(b.get('DeadSphereShapes', [])) == 3:
                    self._shapes = (b['PillShapes'], b['DeadSphereShapes']); break
        return self._shapes

    # what a weapon, equipment or vehicle with no multiplayer object properties gets, so a map variant places it (the
    # map's own placements of it appear in multiplayer): retail's (spike rifle, ghost) and Farm's vortex_equipment's
    MP_DEFAULTS = {'weap': (1, 1, 30, 60), 'vehi': (6, 0, 30, 60), 'eqip': (0, 0, 60, 60)}

    def object(self, ref, t):
        # as every built object in Farm: runtime flag 2, change colour permutations weighted 1, items' grounded damping
        t['RuntimeFlags'] = t.get('RuntimeFlags', 0) | 2
        for cc in t.get('ChangeColors', []):
            for p in cc.get('InitialPermutations', []):
                if not p.get('Weight'): p['Weight'] = 1.0
        gd = t.get('GroundedDamping')
        if isinstance(gd, dict) and not gd.get('Angular') and not gd.get('Linear'):
            gd['Angular'], gd['Linear'] = 5.0, 2.0
        if ref[0] in self.MP_DEFAULTS and not t.get('MultiplayerObject') and 'MultiplayerObject' in t:
            typ, timer, spawn, abandon = self.MP_DEFAULTS[ref[0]]
            t['MultiplayerObject'] = [{'EngineFlags': 0, 'Type': typ, 'TeleporterPassability': 0, 'Flags': 0,
                                       'BoundaryShape': 0, 'SpawnTimerType': timer, 'DefaultSpawnTime': spawn,
                                       'DefaultAbandonTime': abandon, 'BoundaryWidthRadius': 0.0,
                                       'BoundaryBoxLength': 0.0, 'BoundaryPositiveHeight': 0.0,
                                       'BoundaryNegativeHeight': 0.0, 'StandardRespawnZoneWeight': 0.0,
                                       'FlagAwayRespawnZoneWeight': 0.0, 'FlagAtHomeRespawnZoneWeight': 0.0,
                                       'BoundaryCenterMarker': '', 'SpawnedObjectMarkerName': '', 'SpawnedObject': None,
                                       'NyiBoundaryMaterial': '',
                                       'BoundaryShaders': [{'StandardShader': None, 'OpaqueShader': None}] * 4}]
            self.note('tag file object given multiplayer object properties', (ref[1], typ))
        """every object: an unset bounding sphere is its model's (as tool sets it: Digsite's built blam_mountain and
        pump_haus objects, compared)"""
        if not t.get('BoundingRadius'):
            hm = self.read_any(t.get('Model'))
            mod = (hm or {}).get('ModelObjectData') or []
            if mod:
                o = max(mod, key=lambda x: x['Radius'])
                t['BoundingRadius'] = o['Radius']
                t['BoundingOffset'] = tuple(a + b for a, b in zip(o['Offset'], t.get('BoundingOffset') or (0, 0, 0)))
                self.note('tag file object bounding sphere from its model', (ref[1], o['Radius']))
        return t

    # ------------------------------------------------------------------ physics models: what tool's Havok build adds
    # (Farm's built vortex, vortex_equipment and wolverine against their tag files; the shape layout of every built
    # physics model in Farm): shape headers (reference count 128, user data = the shape's offset in its block), the
    # global material's friction, restitution and density, masses and inertia from the mass distributions, phantoms
    SHAPE_BLOCKS = (('Spheres', 0, 160, 3, 12, 0), ('Pills', 1, 112, 7, None, 0), ('Boxes', 2, 224, 6, 13, 0),
                    ('Polyhedra', 4, 160, 8, None, 32))

    def gmat(self, index):
        if not hasattr(self, '_gmats'):
            k = next(k for k in self.c.donor.index if k[0] == 'matg')
            self._gmats = self.c.donor.read_tag(self.c.donor.index[k])['Materials']
        return self._gmats[index] if 0 <= index < len(self._gmats) else None

    @staticmethod
    def size_class(radius):
        for limit, size in ((0.25, 1), (0.5, 2), (0.7, 3), (1.3, 4), (2.0, 5)):
            if radius < limit: return size
        return 6

    def phmo(self, ref, t):
        t['Flags'] = t.get('Flags', 0) | 4
        for k in ('LowFrequencyDeactivationScale', 'HighFrequencyDeactivationScale'):
            if not t.get(k): t[k] = 1.0
        mats = t.get('Materials', [])
        gidx = []
        for m in mats:
            m['RuntimeCollisionGroup'] = 255
            gidx.append(self.global_material(m.get('MaterialName') or m.get('Name')))
        for pt in t.get('PhantomTypes', []):
            if not pt.get('MaximumSize'): pt['MaximumSize'] = 6
        dists = t.get('MassDistributions', [])
        phantoms = []
        shape_mass = {}
        for block, btype, esize, base_type, convex_type, extra in self.SHAPE_BLOCKS:
            for i, s in enumerate(t.get(block, [])):
                sb = s['ShapeBase']
                sb.update(FieldPointerSkip=0, Size=0, Count=128, Userdata=i * esize + extra, ShapeType=base_type)
                if convex_type is not None and 'ConvexBase' in s:
                    s['ConvexBase'].update(FieldPointerSkip=0, Size=0, Count=128, Userdata=i * esize + 32,
                                           ShapeType=convex_type)
                for k in ('FieldPointerSkip', 'AnotherFieldPointerSkip'):
                    if k in s: s[k] = 0
                if 'ShapeReference' in s:
                    s['ShapeReference'] = {k: 0 for k in s['ShapeReference']}
                if not s.get('RelativeMassScale'): s['RelativeMassScale'] = 1.0
                s['ProxyCollisionGroup'] = -1
                mi = s.get('MaterialIndex', -1)
                g = gidx[mi] if 0 <= mi < len(gidx) else -1
                gm = self.gmat(g)
                s['RuntimeMaterialType'] = g if g >= 0 else 0
                # a material no global material names (phantoms): tool's defaults (friction 0.9, restitution 0.2,
                # density 2500, as Farm's built vortex phantoms have)
                fr, rs, dn = (gm['Friction'], gm['Restitution'], gm['Density']) if gm is not None else (0.9, 0.2, 2500.0)
                s['Friction'], s['Restitution'] = fr, rs
                s['Mass'] = s.get('Volume', 0.0) * dn * s['RelativeMassScale']
                phantom = 0 <= mi < len(mats) and mats[mi].get('PhantomType', -1) >= 0
                if phantom:
                    s['PhantomIndex'] = len(phantoms)
                    phantoms.append({'ShapeBase': {'FieldPointerSkip': 0, 'Size': 0, 'Count': 128, 'Userdata': 0,
                                                   'Type': 25, 'Padding1': b''},
                                     'ShapeType': btype, 'ShapeIndex': i, 'RuntimeShapePointerPad': 0, 'Unknown4': 0,
                                     'Unknown5': 0,
                                     'PhantomShape': {'FieldPointerSkip': 0, 'Size': 0, 'Count': 128,
                                                      'Userdata': len(phantoms) + 1, 'Type': 29, 'Padding1': b''}})
                else:
                    s['PhantomIndex'] = -1
                di = s.get('MassDistributionIndex', -1)
                shape_mass[(btype, i)] = (0.0 if phantom else s.get('Mass', 0.0),
                                          dists[di] if 0 <= di < len(dists) else None, s.get('PhantomIndex', -1))
        if phantoms: t['Phantoms'] = phantoms
        # the MOPP codes of its mopp shapes (MCC's 64-bit little-endian hkpMoppCode headers: the game read garbage sizes
        # and offsets, and nothing collided with the shapes under them, Sky Bridge's containers among them)
        md = t.get('MoppData')
        if md:
            new = build360.convert_mopp_code_sequence(bytes(md), size_and_flags=0)
            if new != bytes(md):
                t['MoppData'] = new
                self.note('physics model MOPP code headers in the 360 layout', ref[1])
        for lst in t.get('Lists', []):
            for k in ('FieldPointerSkip', 'FieldPointerSkip0', 'FieldPointerSkip1'):
                if k in lst: lst[k] = 0
            lst['Count'] = 128
        # list children that are phantoms are the phantom shapes (type 6)
        ls = t.get('ListShapes', [])
        for e in ls:
            sh = e['Shape']
            info = shape_mass.get((sh['Type'], sh['Index']))
            if info is not None and info[2] >= 0:
                sh['Type'], sh['Index'] = 6, info[2]
        def children(stype, sindex):
            if stype == 14 and 0 <= sindex < len(t.get('Lists', [])):
                first = sum(l['ChildShapesSize'] for l in t['Lists'][:sindex])
                out = []
                for e in ls[first:first + t['Lists'][sindex]['ChildShapesSize']]:
                    out += children(e['Shape']['Type'], e['Shape']['Index'])
                return out
            return [(stype, sindex)]
        total = 0.0
        for rb in t.get('RigidBodies', []):
            parts = []
            has_phantom = False
            for key in children(rb.get('ShapeType', -1), rb.get('ShapeIndex', -1)):
                if key[0] == 6: has_phantom = True; continue
                info = shape_mass.get(key)
                if info is None: continue
                if info[2] >= 0: has_phantom = True; continue
                parts.append(info)
            mass = sum(p[0] for p in parts)
            if mass > 0:
                com = [sum(p[0] * p[1]['CenterOfMass'][k] for p in parts if p[1]) / mass for k in range(3)]
                inertia = [[0.0] * 3 for _ in range(3)]
                for m, d, _ in parts:
                    if d is None: continue
                    rows = (d['InertiaTensorI'], d['InertiaTensorJ'], d['InertiaTensorK'])
                    off = [d['CenterOfMass'][k] - com[k] for k in range(3)]
                    dd = sum(x * x for x in off)
                    for a in range(3):
                        for b in range(3):
                            inertia[a][b] += m * (rows[a][b] + (dd if a == b else 0.0) - off[a] * off[b])
                k = rb.get('InertiaTensorScale') or 1.0
                inertia = [[x * k for x in r] for r in inertia]
                rb['Mass'] = mass
                rb['CenterOfMass'] = tuple(com)
                rb['InertiaTensorX'], rb['InertiaTensorY'], rb['InertiaTensorZ'] = (tuple(r) for r in inertia)
            total += rb.get('Mass', 0.0)
            rb['Size'] = rb.get('Size') or self.size_class(rb.get('BoundingSphereRadius', 0.0))
            if not rb.get('InertiaTensorScale'): rb['InertiaTensorScale'] = 1.0
            if not rb.get('AngularDampening'): rb['AngularDampening'] = 0.05
            rb['RuntimeFlags'] = 1 if has_phantom else 0
        t['Mass'] = total
        t['MassDistributions'] = []
        return t

    def chdt(self, ref, t):
        """a HUD definition: an unset widget placement scale is 1 (as Farm's built e_vortex and MCC's built HUDs: their
        bitmap and text widgets' too). A bitmap widget drawing a bitmap the map takes from the 360 is scaled by MCC's
        bitmap's size over the 360's: MCC's HUD bitmaps are twice the 360's, and its HUDs draw them at half scale
        (MCC's ui\\chud\\assault_rifle: ammo meter 0.5, the 360's 1.0), which drew the 360's half as large"""
        def unset(p):
            if tuple(p.get('Scale') or (0.0, 0.0)) == (0.0, 0.0): p['Scale'] = (1.0, 1.0)
        self.chdt_runtime(ref, t)
        for w in t.get('HudWidgets', []):
            for p in w.get('PlacementData', []): unset(p)
            for g in ('BitmapWidgets', 'TextWidgets'):
                for b in w.get(g, []):
                    for p in b.get('PlacementData', []): unset(p)
                    if g == 'BitmapWidgets': self.hud_sequence_in_range(ref, w, b)
                    r = self.hud_bitmap_ratio(b.get('Bitmap')) if g == 'BitmapWidgets' else 1.0
                    if r != 1.0:
                        for p in b.get('PlacementData', []): p['Scale'] = tuple(x * r for x in p['Scale'])
                        self.note('HUD bitmap widget scaled to the 360 bitmap', (ref[1], b.get('Bitmap')[1], r))
        return t

    def chdt_runtime(self, ref, t):
        """what tool fills in and what MCC's layout numbers differently:
        - each bitmap and text widget's runtime index, counted through the collections (bitmaps, then texts: retail's
          spartan HUD frag_grenade 32 33 and its texts 34 35); a tag file has 0 throughout, and the game keeps one flag a
          runtime index for whether a widget exists, so a HUD showed one widget and, with a second weapon, none (the
          crosshairs went with every weapon picked up);
        - MCC's render external and range inputs, two past the 360's (Farm's built spartan HUD against the 360's: 4 6,
          24 26, 28 30; range 5 7, 11 13), its text flags from bit 7 one bit up (133 261), its text font as the 360's;
          the state flags MCC adds (editor, hindsight) dropped"""
        src = self.c.tf.read_tag(self.c.tf.index[ref])
        def inputs(dst, sr):
            for d, s_ in zip(dst.get('RenderData', []), sr.get('RenderData', [])):
                for k in ('ExternalInput', 'RangeInput'):
                    v = s_.get(k + '_H3MCC', 0) or 0
                    d[k + '_H3'] = v - 2 if v >= 2 else 0
            for d, s_ in zip(dst.get('StateData', []), sr.get('StateData', [])):
                if 'GameStateH3' in d: d['GameStateH3'] = s_.get('GameStateH3MCC', 0) or 0
                for k in ('EditorFlags', 'HindsightState'):
                    if k in d: d[k] = 0
        n = 0
        for w, sw in zip(t.get('HudWidgets', []), src.get('HudWidgets', [])):
            inputs(w, sw)
            for b, sb in zip(w.get('BitmapWidgets', []), sw.get('BitmapWidgets', [])):
                b['RuntimeWidgetIndex'] = n; n += 1
                inputs(b, sb)
            for x, sx in zip(w.get('TextWidgets', []), sw.get('TextWidgets', [])):
                x['WidgetIndex'] = n; n += 1
                inputs(x, sx)
                f = sx.get('TextFlags_H3MCC', 0) or 0
                x['TextFlags_H3Original'] = (f & 0x7f) | ((f >> 1) & ~0x7f)
                x['Font_H3'] = sx.get('Font_H3MCC', 0) or 0
        self.note('tag file HUD runtime widget indices and MCC numbering', (ref[1], n))

    def hud_sequence_in_range(self, ref, w, b):
        """a bitmap widget drawing a sequence the 360's bitmap lacks (MCC's hud_reticles has 34, the 360's 33: the alpha
        silenced SMG's crosshair, sequence 33, drew nothing): the sequence the HUD it varies (smg for smg_silenced) draws
        in that widget, else the first"""
        c, bref = self.c, b.get('Bitmap')
        if not bref or bref not in c.S.where: return
        cc = c.S.cache(c.S.where[bref])
        n = len(cc.read_tag(cc.index[bref]).get('Sequences', []))
        i = b.get('BitmapSequenceIndex', 0)
        if n == 0 or i < n: return
        new, name = 0, ref[1]
        while '_' in name.rpartition('\\')[2]:
            name = name.rpartition('_')[0]
            base = ('chdt', name)
            if not c.tf.exists(base): continue
            for bw in c.tf.read_tag(c.tf.index[base]).get('HudWidgets', []):
                if bw['Name'] != w['Name']: continue
                for bb in bw.get('BitmapWidgets', []):
                    if bb['Name'] == b['Name'] and bb.get('Bitmap') == bref and bb.get('BitmapSequenceIndex', 0) < n:
                        new = bb['BitmapSequenceIndex']
            break
        b['BitmapSequenceIndex'] = new
        self.note('HUD bitmap sequence the 360 bitmap lacks (replaced)', (ref[1], w['Name'], bref[1], i, new))

    def hud_bitmap_ratio(self, bref):
        """MCC's bitmap's width over the 360's, for a bitmap both have and the map takes from the 360 (else 1)"""
        c = self.c
        if not bref or bref not in c.S.where or bref not in c.mcc.index: return 1.0
        cache = getattr(self, '_hud_ratio', None)
        if cache is None: cache = self._hud_ratio = {}
        if bref not in cache:
            try:
                m = c.mcc.read_tag(c.mcc.index[bref])
                cc = c.S.cache(c.S.where[bref]); x = cc.read_tag(cc.index[bref])
                wm, wx = m['Images'][0]['Width'], x['Images'][0]['Width']
                cache[bref] = (wm / wx) if wm and wx else 1.0
            except Exception:
                cache[bref] = 1.0
        return cache[bref]

    def coll(self, ref, t):
        """collision surfaces with no breakable surface: -1 (the tag file holds 255 / -256 there; Farm's built
        vortex and vortex_equipment have -1)"""
        for r in t.get('Regions', []):
            for p in r.get('Permutations', []):
                for b in p.get('Bsps', []):
                    for s in b.get('Geometry', {}).get('Surfaces', []):
                        if s.get('BreakableSurfaceIndex') == 255: s['BreakableSurfaceIndex'] = -1
                        if s.get('BreakableSurfaceSet') == -256: s['BreakableSurfaceSet'] = -1
        return t

    def chgd(self, ref, t):
        """HUD globals: the multiplayer medals are retail's (Digsite's alpha HUD lists MCC's 114 against the 56 retail's
        medal bitmaps have: a medal past them read beyond the bitmap and crashed)"""
        d, k = self.c.donor, ('chgd', 'ui\\chud\\globals')
        retail = d.read_tag(d.index[k]) if k in d.index else None
        if retail:
            for mine, theirs in zip(t.get('HudGlobals', []), retail.get('HudGlobals', [])):
                if len(mine.get('MultiplayerMedals', [])) != len(theirs.get('MultiplayerMedals', [])):
                    self.note('HUD globals medals taken from retail', (ref[1], len(mine['MultiplayerMedals']),
                                                                       len(theirs['MultiplayerMedals'])))
                    mine['MultiplayerMedals'] = copy.deepcopy(theirs['MultiplayerMedals'])
        return t

    def vehi(self, ref, t):
        """vehicles: a walker (MCC's Mantis physics, which Halo 3 on the 360 has no code for) stands as a turret, as
        retail's Shade does, with the Shade's vehicle Havok values where the tag leaves them to tool"""
        pt = t.get('PhysicsTypes') or {}
        if pt.get('Mantis') and not any(v for k, v in pt.items() if k != 'Mantis' and v):
            shade = self.read_any(('vehi', 'objects\\vehicles\\shade\\shade'))
            t['PhysicsTypes'] = {k: ([{'Unused': b'\0' * 4}] if k == 'Turret' else []) for k in pt}
            hv, sv = t.get('HavokVehiclePhysics', {}), (shade or {}).get('HavokVehiclePhysics', {})
            for k in ('GravityScale', 'MaximumNormalForceContribution'):
                if not hv.get(k) and sv.get(k): hv[k] = sv[k]
            if not hv.get('PhantomShapes') and sv.get('PhantomShapes'): hv['PhantomShapes'] = copy.deepcopy(sv['PhantomShapes'])
            if not hv.get('Radius'):
                pm = self.read_any((self.read_any(t.get('Model')) or {}).get('PhysicsModel'))
                rbs = (pm or {}).get('RigidBodies', [])
                hv['Radius'] = max((r['BoundingSphereRadius'] for r in rbs), default=sv.get('Radius', 1.0))
            self.note('walker vehicle stands as a turret (no walker physics on the 360)', ref[1])
        hv = t.get('HavokVehiclePhysics', {})
        if not hv.get('GravityScale'): hv['GravityScale'] = 1.0
        for s in t.get('Seats', []):
            if s.get('RuntimeInvisibleSeatRegionIndex') == 0: s['RuntimeInvisibleSeatRegionIndex'] = -1
        return t
