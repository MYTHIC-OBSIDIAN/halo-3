"""MCC render methods (rmsh, rmhg, rmtr, rmd, rmw, rmcs, ...) on 360 shader templates.

An MCC template name has the 360 categories' option indices followed by the categories MCC added (shader 10+3,
halogram 7+2). The 360 template is the one with the same options when MCC's additions are all 0 and the 360 maps
have it, else the nearest the 360 maps have (fewest differing categories; albedo, bump and alpha test weigh most).

A render method's constants follow its template's parameter name lists: the MCC values are re-ordered by name for
the 360 template; a parameter the MCC shader lacks takes its value from a 360 shader of that template.
"""
import os, collections, copy, json, sys
sys.path.insert(0, '/home/claude/mcc/conv')
import rmroutes


# How much a differing category costs when no 360 template has MCC's exact options. The blend mode decides what a
# surface looks like at all (alpha-blended sky cards and horizon panoramas drawn additive or opaque showed as boxes on
# Edge and Waterfall), then alpha test and self-illumination; the rest change shading detail.
WEIGHTS = {
    # albedo, bump, alpha_test, specular_mask, material_model, environment, self_illumination, blend_mode, parallax, misc
    'shader_templates': [3, 3, 5, 1, 2, 1, 6, 20, 1, 1],
    # albedo, self_illumination, blend_mode, misc, warp, overlay, edge_fade
    'halogram_templates': [3, 6, 20, 1, 1, 2, 4],
}
# albedo constant_color (2) draws one colour instead of the textures: from or to it costs much more (Burnout's lava
# falls became black slabs on a constant colour the MCC shader had no value for)
CONSTANT_ALBEDO_COST = 8
# MCC-only shader bump options and the 360 option each comes nearest: detail_masked (3, detail * mask) and
# detail_plus_detail_masked (4, detail + masked detail * mask) -> detail (the masked detail's strength scaled by its
# mask's mean for 3; for 4 the unmasked detail exactly, the masked one left out); detail_unorm (5) -> standard. Scored as
# they were, every one of them went to bump off: Sky Bridge's walls lost their bump maps and its windows the running
# rain (an animated bump detail).
SHADER_BUMP_NEAREST = {3: 2, 4: 2, 5: 1}
# losing a shader's environment reflection altogether costs more than changing its kind: Sky Bridge's windows (a cube
# map reflection at 15x, with a running-rain bump that only shows in it) went to a template with none
ENVIRONMENT_LOSS_COST = 3
ODST = os.environ.get('MCC_GAME') == 'odst'
# shaders drawn with a template of their own choosing, not the nearest by options. Sky Bridge's container decal: MCC's
# is alpha tested and double multiply (cook_torrance), a blend no 360 template has with an alpha test. MCC's double
# multiply entry points (static_per_pixel, static_sh, ...) read only the albedo maps, no lighting, so the letters
# show the container under them twice the decal's colour: a lighter tint of the red or blue. Drawn with the 360's
# double multiply template (_0_0_0_0_2_1_5_4_0_0, which reads only the albedo and self-illumination maps there too),
# its self-illumination off, from a copy of the decal bitmap with the alpha test baked in: outside the letters the
# texel is 0.25, linear (DOUBLE_MULTIPLY_DECALS in convert.py), which double multiply on the gamma 2 scene leaves as it is.
# (Without it the nearest double multiply template drew black boxes round every letter: the texels there are black;
# alpha tested and lit the letters came out near black, self-illuminated white; 2026-12-04.)
SHADER_TEMPLATE_OVERRIDE = {
    'levels\\multi\\s3d_sky_bridgenew\\shaders\\sbr_container_01_decal': 'shaders\\shader_templates\\_0_0_0_0_2_1_5_4_0_0',
}
# {shader: {texture parameter: the parameter whose texture it takes}} (none at present)
SHADER_TEXTURE_FROM = {}
# {shader: {texture parameter: the bitmap it takes}}
SHADER_TEXTURE_BITMAP = {
    'levels\\multi\\s3d_sky_bridgenew\\shaders\\sbr_container_01_decal': {
        'base_map': 'levels\\multi\\s3d_sky_bridgenew\\bitmaps\\sbr_container_01_decal_double_multiply'},
}
SHADER_REAL_OVERRIDE = {
    'levels\\multi\\s3d_sky_bridgenew\\shaders\\sbr_container_01_decal': {
        'albedo_color': [1.0, 1.0, 1.0, 1.0], 'self_illum_color': [0.0, 0.0, 0.0, 1.0], 'self_illum_intensity': [0.0] * 4},
}
# MCC-only terrain material options and the 360 option each comes nearest (self-illumination and height maps
# dropped): diffuse_only_plus_self_illum -> diffuse_only, diffuse_plus_specular_plus_self_illum / _heightmap /
# _up_vector_plus_heightmap -> diffuse_plus_specular, diffuse_plus_two_detail -> diffuse_only
TERRAIN_MATERIAL_NEAREST = {3: 0, 4: 1, 5: 1, 6: 0, 7: 1}


def neutral_texture(name):
    """the default bitmap that leaves a missing detail or bump layer without effect, or None"""
    if 'detail_bump' in name or name.startswith('bump_map') or '_bump_map' in name:
        return 'shaders\\default_bitmaps\\bitmaps\\default_vector'
    if 'detail_map' in name:
        return 'shaders\\default_bitmaps\\bitmaps\\default_detail'
    if name == 'specular_mask_texture':
        return 'shaders\\default_bitmaps\\bitmaps\\color_white'      # a full mask: the specular as if unmasked
    return None


def _note():
    """convert.py's note: run as the script, convert.py is __main__ (a fresh 'convert' import keeps its own log, and
    the notes made here never reached the report)"""
    main = sys.modules.get('__main__')
    if main is not None and hasattr(main, 'note'): return main.note
    from convert import note
    return note


def render_methods_in(tree):
    """every render method in a tag tree: the tag itself (rmsh, rmhg, ...) or the ones a particle, decal, beam, contrail
    or light volume carries inside it (a dict with BaseRenderMethod and ShaderProperties)"""
    out, todo = [], [tree]
    while todo:
        v = todo.pop()
        if isinstance(v, dict):
            if 'ShaderProperties' in v and 'BaseRenderMethod' in v: out.append(v)
            todo.extend(x for x in v.values() if isinstance(x, (dict, list)))
        elif isinstance(v, list):
            todo.extend(x for x in v if isinstance(x, (dict, list)))
    return out


class ShaderMapper:
    def __init__(self, conv):
        self.conv = conv
        where = conv.S.where
        self.h3 = collections.defaultdict(list)         # template directory -> [(options tuple, name)]
        for (g, n), p in where.items():
            if g == 'rmt2':
                base, _, opts = n.rpartition('\\')
                try: v = tuple(int(x) for x in opts.strip('_').split('_'))
                except ValueError: continue
                self.h3[base].append((v, n))
        self.memo = {}
        self.samples = {}
        self.mcc_templates = {}
        self.choices = collections.Counter()

    def template_for(self, ref):
        g, n = ref
        if g != 'rmt2':
            return None                    # MCC pixel/vertex shaders: the 360 template brings its own
        if n in self.memo: return self.memo[n]
        base, _, opts = n.rpartition('\\')
        v = tuple(int(x) for x in opts.strip('_').split('_'))
        cands = self.h3.get(base, [])
        best = None
        glow = self.overlay_glow_template(base, v)
        if glow is not None:
            self.memo[n] = glow
            if glow not in self.conv.origin:
                self.conv.add(glow, '360:' + self.conv.S.where[glow])
            return glow
        if cands:
            ncat = len(cands[0][0])
            head, tail = v[:ncat], v[ncat:]
            weights = WEIGHTS.get(base.rpartition('\\')[2])
            for c, name in cands:
                if len(c) != ncat: continue
                if weights:
                    want = head
                    if base.endswith('shader_templates') and head[1] in SHADER_BUMP_NEAREST:
                        want = (head[0], SHADER_BUMP_NEAREST[head[1]]) + tuple(head[2:])
                    d = sum(weights[i] for i in range(ncat) if c[i] != want[i]) + sum(1 for x in tail if x)
                    if base.endswith('shader_templates') and head[5] != 0 and c[5] == 0: d += ENVIRONMENT_LOSS_COST
                    if base.endswith('shader_templates') and head[5] == 0 and c[5] != 0 and ODST:
                        # ODST: a template that adds an environment map the MCC shader has not (its cubemap and tint
                        # then a 360 shader's): Digsite's concnew, Mombasa Streets' concrete walls, took a per-pixel
                        # one with retail's d_cubemap_glass_night and drew white (asked for, 2026-12-15: too bright)
                        d += ENVIRONMENT_LOSS_COST
                    if (c[0] == 2) != (head[0] == 2): d += CONSTANT_ALBEDO_COST
                elif base.endswith('terrain_templates'):
                    near = tuple(TERRAIN_MATERIAL_NEAREST.get(x, x) if 2 <= i <= 4 else x for i, x in enumerate(head))
                    d = sum((3 if i < 3 else 1) * (1 if c[i] != near[i] else 0) + (1 if c[i] == near[i] != head[i] else 0)
                            for i in range(ncat)) + sum(1 for x in tail if x)
                else:
                    d = sum((3 if i < 3 else 1) for i in range(ncat) if c[i] != head[i]) + sum(1 for x in tail if x)
                if best is None or d < best[0]: best = (d, name)
        if best is None:
            note = _note()
            note('shader template without a 360 equivalent', n)
            self.memo[n] = None
            return None
        self.choices['exact' if best[0] == 0 else 'near' if best[0] <= 2 else 'far'] += 1
        ref360 = ('rmt2', best[1])
        if ref360 not in self.conv.origin:
            self.conv.add(ref360, '360:' + self.conv.S.where[ref360])
        self.memo[n] = ref360
        return ref360

    def halogram_as_shader(self, template):
        """The 360 shader (rmsh) template drawing an MCC halogram template the same way, when no 360 halogram template
        has its options: halogram albedo, self-illumination, blend mode and misc are the shader's own categories (same
        option lists), so _a_s_b_m is shader _a_0_0_0_0_0_s_b_0_m. Edge's and Waterfall's skies are from_diffuse
        alpha-blended halograms (_0_4_3), which the 360 has only as shaders (sidewinder's _0_0_0_0_0_0_4_3_0_0).
        Soft fade, edge fade and distortion are left out of the match: the nearest 360 halogram for Sky Bridge's
        edge-faded cloud deck (_0_4_3_0_0_0_1) was _6_1_3_0_0_0_1, another albedo and self-illumination, and drew it as
        an opaque fog-coloured slab with a straight rim; Lockup's smoke sheet the same. Warp and overlay still need a
        halogram. Where the 360 has no shader of the halogram's albedo either, the default albedo is taken when the
        nearest halogram would change more (self-illumination or blend mode)."""
        if template is None or template[0] != 'rmt2' or 'halogram_templates' not in template[1]: return None
        v = tuple(int(x) for x in template[1].rpartition('\\')[2].strip('_').split('_'))
        if len(v) < 7 or any(v[4:6]): return None
        hal = [c for c, _ in self.h3.get('shaders\\halogram_templates', [])]
        if any(c == v[:7] for c in hal): return None
        w = WEIGHTS['halogram_templates']
        nearest = min((sum(w[i] for i in range(7) if c[i] != v[i]) for c in hal if len(c) == 7), default=99)
        for albedo in (v[0], 0):
            if albedo != v[0] and nearest < 7: break
            name = 'shaders\\shader_templates\\_%d_0_0_0_0_0_%d_%d_0_%d' % (albedo, v[1], v[2], v[3])
            if ('rmt2', name) in self.conv.S.where:
                note = _note()
                if any(v[6:8]): note('halogram edge fade / distortion left out (drawn with a 360 shader)', template[1])
                if albedo != v[0]: note('halogram albedo drawn as the default (no 360 shader has it)', template[1])
                return ('rmt2', name)
        return None

    def template_tree(self, ref, origin):
        if origin == 'mcc':
            if ref not in self.mcc_templates:
                c = self.conv.mcc
                self.mcc_templates[ref] = c.read_tag(c.index[ref])
            return self.mcc_templates[ref]
        if origin == 'tagfile':                  # a tag file's render method: its own parameter names (tfconv)
            return self.tagfile_template
        if origin == 'ho':                       # a Halo Online tag's template (ElDewrito's tags.dat)
            key = ('ho',) + tuple(ref)
            if key not in self.mcc_templates:
                c = self.conv.ho
                self.mcc_templates[key] = c.read_tag(c.index[ref])
            return self.mcc_templates[key]
        path = self.conv.S.where[ref]
        c = self.conv.S.cache(path)
        return c.read_tag(c.index[ref])

    def sample(self, group, template):
        """a 360 render method of this template (for the values the MCC shader lacks)"""
        key = (group, template)
        if key in self.samples: return self.samples[key]
        path = self.conv.S.where[template]
        c = self.conv.S.cache(path)
        found = None
        for i, g, n in c.tags():
            if g != group: continue
            t = c.read_tag(i)
            # a render method tag, or the render methods inside a particle, decal, beam, contrail or light volume
            hit = next((rm for rm in render_methods_in(t) if any(pp['Template'] == template
                                                                 for pp in rm['ShaderProperties'])), None)
            if hit is not None:
                found = (hit, path)
                break
        self.samples[key] = found
        return found

    def convert(self, ref, t, origin='mcc'):
        note = _note()
        # DIAGNOSTIC ONLY (MCC_DEBUG_TEXSWAP=leaf:full\\name,...): a render method's textures named leaf drawn with
        # another bitmap of the map instead
        for x in [x for x in os.environ.get('MCC_DEBUG_TEXSWAP', '').split(',') if x]:
            leaf, full = x.split(':', 1)
            for pp in t['ShaderProperties']:
                for tc in pp.get('TextureConstants', []):
                    if tc.get('Bitmap') and tc['Bitmap'][1].rpartition('\\')[2] == leaf:
                        tc['Bitmap'] = ('bitm', full); note('DEBUG texture swapped', (ref[1], leaf, full))
        for pp in t['ShaderProperties']:
            mt = pp['Template']
            if mt is None: continue
            ht = self.halogram_as_shader(mt) if ref[0] == 'rmsh' else None
            if ht is not None:
                ref360 = ht
                if ref360 not in self.conv.origin:
                    self.conv.add(ref360, '360:' + self.conv.S.where[ref360])
                t['BaseRenderMethod'] = ('rmdf', 'shaders\\shader')
                note('halogram drawn with a 360 shader template', (ref[1], mt[1].rpartition('\\')[2], ht[1].rpartition('\\')[2]))
            elif ref[1] in SHADER_TEMPLATE_OVERRIDE and ('rmt2', SHADER_TEMPLATE_OVERRIDE[ref[1]]) in self.conv.S.where:
                ht = ('rmt2', SHADER_TEMPLATE_OVERRIDE[ref[1]])
                if ht not in self.conv.origin:
                    self.conv.add(ht, '360:' + self.conv.S.where[ht])
                note('shader template chosen for this shader', (ref[1], ht[1].rpartition('\\')[2]))
            else:
                ht = self.template_for(mt)
            if ht is None:
                note('render method left without template', ref)
                continue
            mtree = self.template_tree(mt, origin)
            mtree = self.masked_detail_as_detail(ref, mt, ht, mtree, pp, note)
            htree = self.template_tree(ht, '360')
            names = lambda tr, k: [x['Name'] for x in tr[k]]
            sample = self.sample(ref[0], ht)
            spp = None
            if sample is not None:
                spp = next(p for p in sample[0]['ShaderProperties'] if p['Template'] == ht)
            mcc_reals = {n: pp['RealConstants'][i]['Values'] for i, n in enumerate(names(mtree, 'RealParameterNames'))
                         if i < len(pp['RealConstants'])}
            for block, key in (('TextureConstants', 'TextureParameterNames'), ('RealConstants', 'RealParameterNames'),
                               ('IntegerConstants', 'IntegerParameterNames')):
                mnames, hnames = names(mtree, key), names(htree, key)
                have = {n: pp[block][i] for i, n in enumerate(mnames) if i < len(pp[block])}
                fallback = {n: spp[block][i] for i, n in enumerate(hnames) if spp is not None and i < len(spp[block])}
                out = []
                for n in hnames:
                    if n in have: out.append(have[n])
                    elif block == 'TextureConstants' and n in fallback and neutral_texture(n):
                        # a detail or bump map the MCC shader lacks: the neutral default rather than another
                        # map's (Burnout's lava terrain took a 360 map's detail maps and turned green)
                        v = copy.deepcopy(fallback[n]); v['Bitmap'] = ('bitm', neutral_texture(n))
                        out.append(v); note('shader texture neutral default', (ref[1], n))
                    elif origin == 'tagfile' and block != 'TextureConstants' and \
                            self.option_default(ht, n, block) is not None:
                        # a tag file leaves out what its options default (tool fills those in from the render method
                        # options), not what some 360 shader of the template happened to set: Digsite's med_kit_inside
                        # has no albedo_color, a 360 shader's 0.03 drew the med kit's inside black, its default is white
                        out.append(self.option_default(ht, n, block))
                        note('tag file shader parameter from its option default', (ref[1], n))
                    elif n in fallback:
                        out.append(copy.deepcopy(fallback[n])); note('shader parameter from a 360 shader', (ref[1], n))
                    elif self.option_default(ht, n, block) is not None:
                        # no 360 shader of this template to take it from: its render method option's default (Digsite's
                        # medical_decals: u_tiles and v_tiles 1, where 0 drew one texel of the decal over the med kit)
                        out.append(self.option_default(ht, n, block))
                        note('shader parameter from its option default', (ref[1], n))
                    else:
                        out.append(self.empty(block)); note('shader parameter left empty', (ref[1], n))
                pp[block] = out
            self.bools_as_reals(ref, mtree, htree, pp, note)
            mcc_reals = self.masked_bump_detail(ref, mt, ht, mtree, pp, mcc_reals, note)
            self.bump_detail_strength(ref, htree, pp, mcc_reals, note)
            self.chameleon_as_colour(ref, mt, ht, htree, pp, mcc_reals, note)
            self.albedo_colour_for_other_albedo(ref, mt, ht, htree, pp, note)
            self.distortion_only(ref, mt, ht, htree, pp, note)
            self.soft_fade(ref, mt, ht, mtree, htree, pp, mcc_reals, note)
            self.overlay_glow(ref, mt, ht, htree, pp, mcc_reals, note)
            self.default_albedo_as_overlay(ref, mt, ht, htree, pp, mcc_reals, note)
            self.cook_torrance_as_phong(ref, mt, ht, htree, pp, mcc_reals, note)
            for nm, src in SHADER_TEXTURE_FROM.get(ref[1], {}).items():
                tn = names(htree, 'TextureParameterNames')
                if nm in tn and src in tn and max(tn.index(nm), tn.index(src)) < len(pp['TextureConstants']):
                    e = copy.deepcopy(pp['TextureConstants'][tn.index(src)])
                    e['TextureTransformConstantIndex'] = pp['TextureConstants'][tn.index(nm)].get(
                        'TextureTransformConstantIndex', e.get('TextureTransformConstantIndex'))
                    pp['TextureConstants'][tn.index(nm)] = e
                    note('shader texture taken from another of its parameters', (ref[1], nm, src))
            for nm, bitmap in SHADER_TEXTURE_BITMAP.get(ref[1], {}).items():
                tn = names(htree, 'TextureParameterNames')
                if nm in tn and tn.index(nm) < len(pp['TextureConstants']):
                    pp['TextureConstants'][tn.index(nm)]['Bitmap'] = ('bitm', bitmap)
                    note('shader texture chosen for this shader', (ref[1], nm, bitmap))
            for nm, values in SHADER_REAL_OVERRIDE.get(ref[1], {}).items():
                hn = names(htree, 'RealParameterNames')
                if nm in hn and hn.index(nm) < len(pp['RealConstants']):
                    pp['RealConstants'][hn.index(nm)]['Values'] = list(values)
                    note('shader value chosen for this shader', (ref[1], nm, values[0]))
            # TEST (MCC_SELF_ILLUM_SCALE=k): Halo Online's camera fx scale self-illumination (SelfIllumScale, default
            # 0.3), a field Halo 3's camera fx lack: every converted shader's self_illum_intensity times k
            k = os.environ.get('MCC_SELF_ILLUM_SCALE')
            if k:
                hn = names(htree, 'RealParameterNames')
                for nm in ('self_illum_intensity',):
                    if nm in hn and hn.index(nm) < len(pp['RealConstants']):
                        rc = pp['RealConstants'][hn.index(nm)]
                        rc['Values'] = [v * float(k) for v in rc['Values']]
                        note('TEST self-illumination scaled', (ref[1], float(k)))
            # DIAGNOSTIC ONLY (MCC_DEBUG_HIDE=name,name): an alpha-blended card drawn fully transparent, to find which
            # card forms something on screen
            hide = [x for x in os.environ.get('MCC_DEBUG_HIDE', '').split(',') if x]
            # MCC_DEBUG_HIDE_SOFT=path: every soft-faded card under that tag path hidden as well
            soft_path = os.environ.get('MCC_DEBUG_HIDE_SOFT')
            if soft_path and soft_path in ref[1]:
                mbn = names(mtree, 'BooleanParameterNames')
                if 'use_soft_z' in mbn and (pp['BooleanConstants'] >> mbn.index('use_soft_z')) & 1:
                    hide = hide + [ref[1].rpartition('\\')[2]]
            # DIAGNOSTIC ONLY (MCC_DEBUG_TINT=name,name): a card's self-illumination pure red, its alpha left alone
            # name:colour (red, green, blue, yellow, magenta, cyan; red when none)
            COL = {'red': [1, 0, 0], 'green': [0, 1, 0], 'blue': [0, 0, 1], 'yellow': [1, 1, 0], 'magenta': [1, 0, 1],
                   'cyan': [0, 1, 1]}
            tint = dict((x.split(':') + ['red'])[:2] for x in os.environ.get('MCC_DEBUG_TINT', '').split(',') if x)
            if ref[1].rpartition('\\')[2] in tint:
                hn = names(htree, 'RealParameterNames')
                nm = 'self_illum_color' if 'self_illum_color' in hn else 'albedo_color'
                if nm in hn and hn.index(nm) < len(pp['RealConstants']):
                    v = pp['RealConstants'][hn.index(nm)]['Values']
                    pp['RealConstants'][hn.index(nm)]['Values'] = [float(c) for c in COL[tint[ref[1].rpartition('\\')[2]]]] + [v[3]]
                    if nm == 'self_illum_color' and 'self_illum_intensity' in hn:
                        iv = pp['RealConstants'][hn.index('self_illum_intensity')]['Values']
                        pp['RealConstants'][hn.index('self_illum_intensity')]['Values'] = [max(x, 4.0) for x in iv]
                    note('DEBUG card tinted', (ref[1], nm, tint[ref[1].rpartition('\\')[2]]))
            # DIAGNOSTIC ONLY (MCC_DEBUG_NOENV=name,name): no environment-map reflection on these shaders
            noenv = [x for x in os.environ.get('MCC_DEBUG_NOENV', '').split(',') if x]
            if noenv and ref[1].rpartition('\\')[2] in noenv:
                hn = names(htree, 'RealParameterNames')
                if 'environment_map_specular_contribution' in hn and hn.index('environment_map_specular_contribution') < len(pp['RealConstants']):
                    pp['RealConstants'][hn.index('environment_map_specular_contribution')]['Values'] = [0.0, 0.0, 0.0, 0.0]
                    note('DEBUG environment reflection off', ref[1])
            if hide and ref[1].rpartition('\\')[2] in hide:
                # albedo colour 0 (alpha-blended: transparent; additive: black) and no self-illumination
                hn = names(htree, 'RealParameterNames')
                for nm in ('albedo_color', 'self_illum_intensity'):
                    if nm in hn and hn.index(nm) < len(pp['RealConstants']):
                        pp['RealConstants'][hn.index(nm)]['Values'] = [0.0, 0.0, 0.0, 0.0]
                note('DEBUG card hidden', ref[1])
            # booleans: a bit per name
            mb, hb = names(mtree, 'BooleanParameterNames'), names(htree, 'BooleanParameterNames')
            bits = 0
            for i, n in enumerate(hb):
                if n in mb:
                    if (pp['BooleanConstants'] >> mb.index(n)) & 1: bits |= 1 << i
                elif spp is not None and (spp['BooleanConstants'] >> i) & 1:
                    bits |= 1 << i
            pp['BooleanConstants'] = bits
            # routing: MCC's registers belong to MCC's template (and carry MCC flags in the high byte, e.g. 0x7101):
            # rebuilt from the 360 template for the same animated parameters, as retail lays it out
            pp['EntryPoints'], pp['Passes'], pp['RoutingInfo'] = rmroutes.rebuild(
                htree, rmroutes.animated_by_name(pp, mtree, htree, note))
            pp['Template'] = ht
            if spp is not None:
                pp['QueryableProperties'] = copy.deepcopy(spp['QueryableProperties'])
            # the 360 template's options
            opts = [int(x) for x in ht[1].rpartition('\\')[2].strip('_').split('_')]
            t['Options'] = [{'OptionIndex': o} for o in opts]
        return t

    @staticmethod
    def bools_as_reals(ref, mtree, htree, pp, note):
        """A switch MCC keeps as a boolean parameter and the 360 template as a real one (cook_torrance's
        use_material_texture): the real takes the boolean's value (1 or 0), not a 360 shader's. Unset, the 360 value
        came from whichever 360 shader of the template the converter sampled: MCC's metal and armour shaders lost
        their material texture (its specular and reflection masks) and reflected their cube maps at full strength."""
        mb = [x['Name'] for x in mtree['BooleanParameterNames']]
        mr = [x['Name'] for x in mtree['RealParameterNames']]
        hr = [x['Name'] for x in htree['RealParameterNames']]
        bits = pp['BooleanConstants']
        for i, n in enumerate(hr):
            if n in mr or n not in mb or i >= len(pp['RealConstants']): continue
            v = 1.0 if (bits >> mb.index(n)) & 1 else 0.0
            rc = pp['RealConstants'][i]
            rc['Values'] = [v, v, v, v] if isinstance(rc['Values'], list) else type(rc['Values'])((v, v, v, v))
            note('shader boolean taken as the 360 real', (ref[1], n, v))

    SWAP_MASKED = {'bump_detail_map': 'bump_detail_masked_map', 'bump_detail_masked_map': 'bump_detail_map',
                   'bump_detail_coefficient': 'bump_detail_masked_coefficient',
                   'bump_detail_masked_coefficient': 'bump_detail_coefficient'}

    def masked_detail_as_detail(self, ref, mt, ht, mtree, pp, note):
        """MCC's detail_plus_detail_masked bump drawn with the 360's detail bump, which has one detail layer: the masked
        layer is the one kept when its mask is a plain white (it applies everywhere) and it alone is animated. Sky
        Bridge's far towers run rain down their windows that way (an animated masked layer over a still puddle
        detail); keeping the unmasked layer, the rain was lost. Returns the MCC template tree with the two layers'
        names traded, or as it was."""
        if 'shader_templates' not in mt[1] or 'shader_templates' not in ht[1]: return mtree
        mv = [int(x) for x in mt[1].rpartition('\\')[2].strip('_').split('_')]
        hv = [int(x) for x in ht[1].rpartition('\\')[2].strip('_').split('_')]
        if len(mv) < 2 or mv[1] != 4 or hv[1] != 2: return mtree
        tn = [x['Name'] for x in mtree['TextureParameterNames']]
        tex = {n: pp['TextureConstants'][i] for i, n in enumerate(tn) if i < len(pp['TextureConstants'])}
        need = ('bump_detail_map', 'bump_detail_masked_map', 'bump_detail_mask_map')
        if any(n not in tex for n in need): return mtree
        mask = tex['bump_detail_mask_map'].get('Bitmap')
        animated = lambda n: bool(tex[n]['TextureTransformOverlayIndices']['Integer'])
        if not (mask and mask[1].endswith('\\color_white')) or not animated('bump_detail_masked_map') or \
                animated('bump_detail_map'):
            return mtree
        out = copy.deepcopy(mtree)
        for key in ('TextureParameterNames', 'RealParameterNames'):
            for x in out[key]:
                if x['Name'] in self.SWAP_MASKED: x['Name'] = self.SWAP_MASKED[x['Name']]
        note('bump detail: the masked layer kept (white mask, animated)', ref[1])
        return out

    def masked_bump_detail(self, ref, mt, ht, mtree, pp, mcc_reals, note):
        """MCC's detail_masked bump (bump + detail * coefficient * mask) drawn with the 360's detail bump, which has no
        mask: the coefficient times the mask's mean, so the detail keeps its average strength (Sky Bridge's dust walls'
        cmask, the envelope walls' rain mask). Returns mcc_reals with that coefficient."""
        if 'shader_templates' not in mt[1] or 'shader_templates' not in ht[1]: return mcc_reals
        mv = [int(x) for x in mt[1].rpartition('\\')[2].strip('_').split('_')]
        hv = [int(x) for x in ht[1].rpartition('\\')[2].strip('_').split('_')]
        if len(mv) < 2 or mv[1] != 3 or hv[1] != 2 or 'bump_detail_coefficient' not in mcc_reals: return mcc_reals
        tn = [x['Name'] for x in mtree['TextureParameterNames']]
        if 'bump_detail_mask_map' not in tn: return mcc_reals
        # (pp's texture constants are the 360 template's by now: the mask comes from the MCC shader tag)
        src = self.conv.mcc.read_tag(self.conv.mcc.index[ref]) if ref in self.conv.mcc.index else None
        mask = None
        if src is not None:
            spp = next((p for p in src['ShaderProperties'] if p['Template'] == mt), None)
            k = tn.index('bump_detail_mask_map')
            if spp is not None and k < len(spp['TextureConstants']) and spp['TextureConstants'][k].get('Bitmap'):
                mask = tuple(spp['TextureConstants'][k]['Bitmap'])
        top = self.conv.glow._top(mask) if mask else None
        if top is None:
            note('masked bump detail at full strength (mask not readable)', (ref[1], mask and mask[1])); return mcc_reals
        mean = float(top[1][..., :3].mean())
        k = float(mcc_reals['bump_detail_coefficient'][0]) * mean
        note('masked bump detail scaled by its mask mean', (ref[1], mask[1].rpartition('\\')[2], round(mean, 3)))
        out = dict(mcc_reals)
        out['bump_detail_coefficient'] = [k] * 4
        return out

    def bump_detail_strength(self, ref, htree, pp, mcc_reals, note):
        """MCC's bump_detail_coefficient (Halo Online's: bump.xy += detail.xy * coefficient) where the 360 template
        has none (the 360 adds detail.xy whole): the bump detail map becomes a copy scaled by the coefficient
        (convert.py scaled_bump_detail), one per bitmap and coefficient"""
        hreal = [x['Name'] for x in htree['RealParameterNames']]
        htex = [x['Name'] for x in htree['TextureParameterNames']]
        import os
        if os.environ.get('MCC_NO_BUMP_DETAIL_SCALE'): return  # testing: the 360's full-strength bump detail
        if 'bump_detail_coefficient' in hreal or 'bump_detail_coefficient' not in mcc_reals: return
        if 'bump_detail_map' not in htex: return
        k = float(mcc_reals['bump_detail_coefficient'][0])
        if abs(k - 1) < 1e-4: return
        tc = pp['TextureConstants'][htex.index('bump_detail_map')]
        b = tc.get('Bitmap')
        flat = 'shaders\\default_bitmaps\\bitmaps\\default_vector'
        if not b or b[1] == flat: return
        if abs(k) < 1e-4:
            tc['Bitmap'] = ('bitm', flat); note('bump detail map off (coefficient 0)', (ref[1], b[1])); return
        conv = self.conv
        if tuple(b) not in conv.mcc.index:
            note('bump detail map not scaled (not in the MCC map)', (ref[1], b[1])); return
        tag = ('%g' % k).replace('-', 'm').replace('.', 'p')
        v = ('bitm', '%s_detail_x%s' % (b[1], tag))
        conv.alias[v] = tuple(b)
        conv.bump_detail_scale[v] = k
        tc['Bitmap'] = v
        note('bump detail map scaled by bump_detail_coefficient', (ref[1], b[1], k))

    def chameleon_as_colour(self, ref, mt, ht, htree, pp, mcc_reals, note):
        """MCC's (Halo Online's) chameleon albedo: the colour comes from chameleon_color0..3 (blended by the view angle),
        the base map's colour does not show (Lockup's dust floors: a near-black noise texture, mid grey in ElDewrito).
        The 360 has no such albedo; drawn with the default albedo, the base map is a neutral 50% grey and albedo_color
        the four colours' mean, doubled (gray_50_percent at half). Opaque shaders only (an alpha-tested one's shape is
        its alpha_test_map)."""
        mopts = [int(x) for x in mt[1].rpartition('\\')[2].strip('_').split('_')]
        hopts = [int(x) for x in ht[1].rpartition('\\')[2].strip('_').split('_')]
        if ref[0] != 'rmsh' or not mopts or mopts[0] != 11 or hopts[0] != 0:
            return
        if len(mopts) > 7 and mopts[7] != 0:
            # blended (Waterfall's ice cracks): the base map's alpha is the pattern, kept as it is
            note('chameleon albedo of a blended shader left to its base map', ref[1])
            return
        colours = [mcc_reals.get('chameleon_color%d' % i) for i in range(4)]
        if any(c is None for c in colours):
            return
        tex = [x['Name'] for x in htree['TextureParameterNames']]
        real = [x['Name'] for x in htree['RealParameterNames']]
        if 'base_map' not in tex or 'albedo_color' not in real:
            return
        mean = [sum(c[i] for c in colours) / 4.0 for i in range(3)]
        v = pp['TextureConstants'][tex.index('base_map')]
        v['Bitmap'] = ('bitm', 'shaders\\default_bitmaps\\bitmaps\\gray_50_percent')
        pp['RealConstants'][real.index('albedo_color')]['Values'] = [2.0 * x for x in mean] + [1.0]
        note('chameleon albedo as its colours (50% grey base, albedo_color the mean)', (ref[1], tuple(round(x, 3) for x in mean)))

    def albedo_colour_for_other_albedo(self, ref, mt, ht, htree, pp, note):
        """albedo_color means another thing in another albedo option: colour_mask's first mask colour (Lockup's floors:
        0.067, a near-black tint where its mask is), a default albedo's tint of the whole texture. A shader drawn with
        the default albedo where MCC's had another (no 360 template has its other options) takes a neutral tint, not
        the other option's colour (lct_floor_flat_01 came out black)."""
        mopts = [int(x) for x in mt[1].rpartition('\\')[2].strip('_').split('_')]
        hopts = [int(x) for x in ht[1].rpartition('\\')[2].strip('_').split('_')]
        if ref[0] != 'rmsh' or not mopts or not hopts or hopts[0] != 0 or mopts[0] not in (8, 14):
            return                         # colour_mask and colour_mask_hard_light only: elsewhere a tint too
        real = [x['Name'] for x in htree['RealParameterNames']]
        if 'albedo_color' in real:
            pp['RealConstants'][real.index('albedo_color')]['Values'] = [1.0, 1.0, 1.0, 1.0]
            note('albedo_color neutral (MCC albedo option drawn as the default)', (ref[1], mopts[0]))

    def distortion_only(self, ref, mt, ht, htree, pp, note):
        """MCC's distortion option: the shader bends what is behind it (Lockup's heat haze over the lava), which the 360's
        shaders cannot. Drawn additive, it shows as a pale sheet; its colour terms are zeroed, so it adds nothing."""
        mopts = [int(x) for x in mt[1].rpartition('\\')[2].strip('_').split('_')]
        hopts = [int(x) for x in ht[1].rpartition('\\')[2].strip('_').split('_')]
        if ref[0] != 'rmsh' or len(mopts) < 11 or mopts[10] != 1:
            return
        if len(hopts) < 8 or hopts[7] != 1:
            note('distortion shader not additive on the 360 (left as it is)', ref[1])
            return
        real = [x['Name'] for x in htree['RealParameterNames']]
        zeroed = []
        for i, n in enumerate(real):
            if n == 'albedo_color' or n.endswith('_coefficient') or n.endswith('_contribution') or \
               n.endswith('_intensity') or n.endswith('_tint') or n.endswith('_color') and 'self_illum' in n:
                pp['RealConstants'][i]['Values'] = [0.0, 0.0, 0.0, 0.0]
                zeroed.append(n)
        note('distortion shader drawn as nothing (colour terms zeroed)', (ref[1], tuple(zeroed)))

    # the engine's render_method_submit_soft_z and the translator's soft_z (port/tools/xenos_spirv abi.odin SOFT_Z_*)
    SOFT_Z_ALPHA = 1048577.0
    SOFT_Z_RGB = 2097153.0

    OVERLAY_GLOW = ('rmt2', 'shaders\\shader_templates\\_6_0_0_0_0_0_7_1_0_0')
    OVERLAY_GLOW_MAP = ('bitm', 'shaders\\default_bitmaps\\bitmaps\\gray_50_percent_linear')
    OVERLAY_GLOW_MAP_VALUE = 128.0 / 255.0

    def overlay_glow_template(self, base, v):
        """the 360 template for an additive two_detail_overlay shader that glows with its albedo (self-illumination
        from_diffuse), which no 360 shader has: OVERLAY_GLOW (two_detail_overlay, diffuse only, self_illum_times_diffuse,
        additive), or None. See overlay_glow."""
        if not base.endswith('shader_templates') or len(v) < 8: return None
        if (v[0], v[6], v[7]) != (6, 4, 1): return None
        if any(c == v[:10] for c, _ in self.h3.get(base, [])): return None
        return self.OVERLAY_GLOW if self.OVERLAY_GLOW in self.conv.S.where else None

    def overlay_glow(self, ref, mt, ht, htree, pp, mcc_reals, note):
        """Sky Bridge's falling water (settlement_pipe_small_water): two_detail_overlay albedo (base * detail *
        detail2 * overlay, the overlay map carving the thin streams), drawn additive as its own glow (from_diffuse:
        albedo * self_illum_color * intensity, and no diffuse light). The nearest 360 template by options had the
        default albedo, so the streams lost their mask and detail and fell as broad bright sheets. OVERLAY_GLOW keeps
        the albedo; its self_illum_times_diffuse gives albedo * colour * intensity * self_illum_map (with the map's
        green at or below 0.9), so the map is a flat 50% grey with the intensity doubled. Left out: the specular and
        environment reflection; and the diffuse light is drawn on top (from_diffuse leaves none; the template has no
        diffuse coefficient to turn it off)."""
        if ht != self.OVERLAY_GLOW or ref[0] != 'rmsh' or 'shader_templates' not in mt[1]: return
        v = tuple(int(x) for x in mt[1].rpartition('\\')[2].strip('_').split('_'))
        if (v[0], v[6], v[7]) != (6, 4, 1): return      # (a halogram drawn with this template keeps its own maps)
        hn = [x['Name'] for x in htree['RealParameterNames']]
        tn = [x['Name'] for x in htree['TextureParameterNames']]
        def real(nm, values):
            if nm in hn and hn.index(nm) < len(pp['RealConstants']):
                pp['RealConstants'][hn.index(nm)]['Values'] = [float(x) for x in values]
        if 'self_illum_map' not in tn or tn.index('self_illum_map') >= len(pp['TextureConstants']):
            note('overlay glow without a self_illum_map (left as the 360 shader had it)', ref[1]); return
        e = copy.deepcopy(pp['TextureConstants'][tn.index('self_illum_map')])     # its own transform register
        e['Bitmap'] = self.OVERLAY_GLOW_MAP
        pp['TextureConstants'][tn.index('self_illum_map')] = e
        real('self_illum_map', [1.0, 1.0, 0.0, 0.0])
        k = float(mcc_reals.get('self_illum_intensity', [1.0])[0]) / self.OVERLAY_GLOW_MAP_VALUE
        real('self_illum_intensity', [k] * 4)
        if 'self_illum_color' in mcc_reals: real('self_illum_color', mcc_reals['self_illum_color'])
        note('additive two_detail_overlay glow drawn with self_illum_times_diffuse', (ref[1], round(k, 3)))

    def cook_torrance_as_phong(self, ref, mt, ht, htree, pp, mcc_reals, note):
        """An MCC cook_torrance shader drawn with a two_lobe_phong template (no 360 one has its other options with
        cook_torrance: Sky Bridge's colour-masked wall panels and container doors). The phong lobes' power, tints and
        steepness, which cook_torrance has none of, had come from another shader, and its reflection is not dimmed by a
        fresnel term: the crates shone like chrome where ElDewrito's are matte. The lobes now follow the roughness
        (power 2 / roughness^2 - 2) and the fresnel colour (the specular at normal incidence), as does the reflection."""
        if ref[0] != 'rmsh' or 'shader_templates' not in mt[1] or 'shader_templates' not in ht[1]: return
        mv = [int(x) for x in mt[1].rpartition('\\')[2].strip('_').split('_')]
        hv = [int(x) for x in ht[1].rpartition('\\')[2].strip('_').split('_')]
        if len(mv) < 5 or mv[4] != 1 or hv[4] != 2: return
        rn = [x['Name'] for x in htree['RealParameterNames']]
        def real(nm, values):
            if nm in rn and rn.index(nm) < len(pp['RealConstants']):
                pp['RealConstants'][rn.index(nm)]['Values'] = [float(x) for x in values]
        r = max(0.02, float(mcc_reals.get('roughness', [0.4])[0]))
        spec_scale = env_scale = 1.0
        mat = self.material_texture_means(ref, mt)
        if mat is not None:
            # use_material_texture: the texture's red scales the specular, blue the reflection, alpha is the roughness
            # (Sky Bridge's crates and wall panels: a rough, half-strength specular where the shader's own values are
            # glossy and full)
            spec_scale, env_scale, r = mat[0], mat[2], max(0.02, mat[3])
            note('cook_torrance material texture as constants (means)', (ref[1], [round(x, 3) for x in mat]))
        power = min(200.0, max(1.0, 2.0 / (r * r) - 2.0))
        f0 = [float(x) for x in mcc_reals.get('fresnel_color', [0.5, 0.5, 0.5, 1.0])[:3]]
        tint = [float(x) for x in mcc_reals.get('specular_tint', [1.0, 1.0, 1.0, 1.0])[:3]]
        lobe = [tint[i] * f0[i] for i in range(3)] + [1.0]
        real('normal_specular_power', [power] * 4)
        real('glancing_specular_power', [power] * 4)
        real('normal_specular_tint', lobe)
        real('glancing_specular_tint', [1.0, 1.0, 1.0, 1.0])
        real('fresnel_curve_steepness', [5.0] * 4)
        env = float(mcc_reals.get('environment_map_specular_contribution', [0.0])[0]) * (sum(f0) / 3.0) * env_scale
        if spec_scale != 1.0 and 'specular_coefficient' in mcc_reals:
            real('specular_coefficient', [float(mcc_reals['specular_coefficient'][0]) * spec_scale] * 4)
        real('environment_map_specular_contribution', [env] * 4)
        if 'albedo_blend' in mcc_reals: real('albedo_specular_tint_blend', mcc_reals['albedo_blend'])
        note('cook_torrance drawn as two_lobe_phong (lobes from roughness and fresnel colour)', (ref[1], round(power, 1)))

    def material_texture_means(self, ref, mt):
        """(r, g, b, a) means of MCC shader `ref`'s material texture when its use_material_texture switch is on, or None"""
        if ref not in self.conv.mcc.index: return None
        src = self.conv.mcc.read_tag(self.conv.mcc.index[ref])
        spp = next((p for p in src['ShaderProperties'] if p['Template'] == mt), None)
        if spp is None: return None
        mtree = self.template_tree(mt, 'mcc')
        bn = [x['Name'] for x in mtree['BooleanParameterNames']]
        if 'use_material_texture' not in bn or not (spp['BooleanConstants'] >> bn.index('use_material_texture')) & 1:
            return None
        tn = [x['Name'] for x in mtree['TextureParameterNames']]
        if 'material_texture' not in tn or tn.index('material_texture') >= len(spp['TextureConstants']): return None
        b = spp['TextureConstants'][tn.index('material_texture')].get('Bitmap')
        top = self.conv.glow._top(tuple(b)) if b else None
        if top is None: return None
        return [float(x) for x in top[1].reshape(-1, top[1].shape[-1]).mean(0)[:4]]

    NEUTRAL_DETAIL = ('bitm', 'shaders\\default_bitmaps\\bitmaps\\default_detail')

    def default_albedo_as_overlay(self, ref, mt, ht, htree, pp, mcc_reals, note):
        """A default-albedo MCC shader drawn with a two_detail_overlay template (the nearest 360 one with its self-
        illumination and blend: Diamondback's man cannon field f_field_04, Sky Bridge's and Waterfall's screens, Sky
        Bridge's decals). two_detail_overlay is base * 4.59^2 * lerp(detail, detail2, base.a) * overlay: with detail2
        the detail map again and the overlay the neutral default_detail (4.59 * it = 1), that is the default albedo
        without albedo_color. detail2 and the overlay had come from another shader (midship's thruster cards), and the
        tint was lost: f_field_04's blue field glowed white. The tint goes into self_illum_color for a glow from the
        albedo (from_diffuse, self_illum_times_diffuse); the diffuse light, if any, is drawn untinted."""
        if ref[0] != 'rmsh' or 'shader_templates' not in mt[1] or 'shader_templates' not in ht[1]: return
        mv = [int(x) for x in mt[1].rpartition('\\')[2].strip('_').split('_')]
        hv = [int(x) for x in ht[1].rpartition('\\')[2].strip('_').split('_')]
        if mv[0] != 0 or hv[0] != 6: return
        tn = [x['Name'] for x in htree['TextureParameterNames']]
        rn = [x['Name'] for x in htree['RealParameterNames']]
        def tex(nm, bitmap):
            if nm in tn and tn.index(nm) < len(pp['TextureConstants']):
                e = copy.deepcopy(pp['TextureConstants'][tn.index(nm)]); e['Bitmap'] = bitmap
                pp['TextureConstants'][tn.index(nm)] = e
        def real(nm, values):
            if nm in rn and rn.index(nm) < len(pp['RealConstants']):
                pp['RealConstants'][rn.index(nm)]['Values'] = [float(x) for x in values]
        if 'detail_map' not in tn or tn.index('detail_map') >= len(pp['TextureConstants']): return
        detail = pp['TextureConstants'][tn.index('detail_map')].get('Bitmap')
        tex('detail_map2', detail)
        real('detail_map2', mcc_reals.get('detail_map', [1.0, 1.0, 0.0, 0.0]))
        tex('detail_map_overlay', self.NEUTRAL_DETAIL)
        real('detail_map_overlay', [1.0, 1.0, 0.0, 0.0])
        tint = [float(x) for x in mcc_reals.get('albedo_color', [1.0, 1.0, 1.0, 1.0])[:3]]
        if hv[6] in (4, 7) and any(abs(x - 1.0) > 1e-3 for x in tint):
            c = [float(x) for x in mcc_reals.get('self_illum_color', [1.0, 1.0, 1.0, 1.0])]
            real('self_illum_color', [c[0] * tint[0], c[1] * tint[1], c[2] * tint[2], c[3] if len(c) > 3 else 1.0])
        note('default albedo drawn with two_detail_overlay (detail twice, neutral overlay)', (ref[1], [round(x, 2) for x in tint]))

    def soft_fade(self, ref, mt, ht, mtree, htree, pp, mcc_reals, note):
        """MCC's (Halo Online's) soft fade: with use_soft_z, a card fades out where the scene behind it comes within
        1 / soft_z_range world units (saturate((scene depth - card depth) * soft_z_range)), so a flat smoke or fog sheet
        shows no hard line where it crosses the terrain (Lockup's smoke and lava sheets, Sky Bridge's fog slab). No 360
        template has it: the card's real constants get one more entry, after every routed one, which the port's engine
        and shaders read: (soft_z_range, soft_fresnel_power or -1, 0, SOFT_Z_RGB for additive cards (their colour is
        what fades) or SOFT_Z_ALPHA for alpha-blended ones). Other blend modes are left as they are."""
        mb = [x['Name'] for x in mtree['BooleanParameterNames']]
        on = None
        if 'use_soft_z' in mb:
            on = bool((pp['BooleanConstants'] >> mb.index('use_soft_z')) & 1)
        elif 'use_soft_z' in mcc_reals:
            on = float(mcc_reals['use_soft_z'][0]) != 0.0
        if not on or 'soft_z_range' not in mcc_reals:
            return
        rng = float(mcc_reals['soft_z_range'][0])
        if not rng > 0.0:
            note('soft z without a range (left hard)', ref[1]); return
        hopts = [int(x) for x in ht[1].rpartition('\\')[2].strip('_').split('_')]
        if 'shader_templates' not in ht[1] and 'halogram_templates' not in ht[1]:
            note('soft z on a particle, decal or light volume (left hard)', ref[1]); return
        blend_at = 2 if ref[0] == 'rmhg' and 'halogram' in ht[1] else 7
        blend = hopts[blend_at] if len(hopts) > blend_at else 0
        if blend == 1: tag = self.SOFT_Z_RGB
        elif blend == 3: tag = self.SOFT_Z_ALPHA
        else:
            note('soft z on a card neither additive nor alpha blended (left hard)', (ref[1], blend)); return
        fresnel = -1.0
        if 'use_soft_fresnel' in mb and (pp['BooleanConstants'] >> mb.index('use_soft_fresnel')) & 1 and \
           'soft_fresnel_power' in mcc_reals:
            fresnel = float(mcc_reals['soft_fresnel_power'][0])
        pp['RealConstants'].append({'Values': [rng, fresnel, 0.0, tag]})
        note('soft z fade', (ref[1], rng, 'rgb' if tag == self.SOFT_Z_RGB else 'alpha'))

    def option_default(self, ht, name, block):
        """the default a 360 template's render method options give a parameter (rmop Parameters: DefaultFloatArgument,
        DefaultColor, DefaultSamplerBitmap), as a constant of `block`; None when none of its options has it"""
        key = (ht, name, block)
        memo = self.__dict__.setdefault('_option_defaults', {})
        if key in memo: return memo[key]
        result = None
        try:
            base, _, opts = ht[1].rpartition('\\')
            rmdf = ('rmdf', base[:-len('_templates')] if base.endswith('_templates') else base)
            S = self.conv.S
            p = S.where.get(rmdf)
            if p is not None:
                c = S.cache(p)
                d = c.read_tag(c.index[rmdf])
                idx = [int(x) for x in opts.strip('_').split('_')]
                for ci, cat in enumerate(d['Categories']):
                    oi = idx[ci] if ci < len(idx) else 0
                    if oi >= len(cat['ShaderOptions']): continue
                    op = cat['ShaderOptions'][oi].get('Option')
                    if not op or op not in c.index: continue
                    for prm in c.read_tag(c.index[op]).get('Parameters', []):
                        if prm.get('Name') != name: continue
                        if block == 'RealConstants':
                            if prm['Type'] in (1, 5):          # colour, argb colour
                                argb = (prm.get('DefaultColor') or (0,))[0]
                                result = {'Values': [((argb >> s) & 0xff) / 255.0 for s in (16, 8, 0)] +
                                          [((argb >> 24) & 0xff) / 255.0 if prm['Type'] == 5 else 1.0]}
                            elif prm['Type'] == 0:             # a bitmap's transform: its scale
                                v = prm.get('DefaultBitmapScale') or 1.0
                                result = {'Values': [v, v, 0.0, 0.0]}
                            else:
                                result = {'Values': [float(prm.get('DefaultFloatArgument') or 0.0)] * 4}
                        elif block == 'IntegerConstants':
                            result = {'Value': int(prm.get('DefaultIntBoolArgument') or 0)}
                        break
                    if result is not None: break
        except Exception:
            result = None
        memo[key] = result
        return result

    def empty(self, block):
        if block == 'TextureConstants':
            return {'Bitmap': None, 'BitmapIndex': 0, 'SamplerAddressMode': {'SamplerAddressUV': 0}, 'FilterMode': 0,
                    'ExternTextureMode': 0, 'TextureTransformConstantIndex': 0,
                    'TextureTransformOverlayIndices': {'Integer': 0}}
        if block == 'RealConstants':
            return {'Values': [0.0, 0.0, 0.0, 0.0]}
        return {'Value': 0}
