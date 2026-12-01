"""MCC render methods (rmsh, rmhg, rmtr, rmd, rmw, rmcs, ...) on 360 shader templates.

An MCC template name has the 360 categories' option indices followed by the categories MCC added (shader 10+3,
halogram 7+2). The 360 template is the one with the same options when MCC's additions are all 0 and the 360 maps
have it, else the nearest the 360 maps have (fewest differing categories; albedo, bump and alpha test weigh most).

A render method's constants follow its template's parameter name lists: the MCC values are re-ordered by name for
the 360 template; a parameter the MCC shader lacks takes its value from a 360 shader of that template.
"""
import collections, copy, json, sys
sys.path.insert(0, '/home/claude/mcc/conv')
import rmroutes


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
        if cands:
            ncat = len(cands[0][0])
            head, tail = v[:ncat], v[ncat:]
            for c, name in cands:
                if len(c) != ncat: continue
                d = sum((3 if i < 3 else 1) for i in range(ncat) if c[i] != head[i]) + sum(1 for x in tail if x)
                if best is None or d < best[0]: best = (d, name)
        if best is None:
            from convert import note
            note('shader template without a 360 equivalent', n)
            self.memo[n] = None
            return None
        self.choices['exact' if best[0] == 0 else 'near' if best[0] <= 2 else 'far'] += 1
        ref360 = ('rmt2', best[1])
        if ref360 not in self.conv.origin:
            self.conv.add(ref360, '360:' + self.conv.S.where[ref360])
        self.memo[n] = ref360
        return ref360

    def template_tree(self, ref, origin):
        if origin == 'mcc':
            if ref not in self.mcc_templates:
                c = self.conv.mcc
                self.mcc_templates[ref] = c.read_tag(c.index[ref])
            return self.mcc_templates[ref]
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
            if any(pp['Template'] == template for pp in t['ShaderProperties']):
                found = (t, path)
                break
        self.samples[key] = found
        return found

    def convert(self, ref, t):
        from convert import note
        for pp in t['ShaderProperties']:
            mt = pp['Template']
            if mt is None: continue
            ht = self.template_for(mt)
            if ht is None:
                note('render method left without template', ref)
                continue
            mtree = self.template_tree(mt, 'mcc')
            htree = self.template_tree(ht, '360')
            names = lambda tr, k: [x['Name'] for x in tr[k]]
            sample = self.sample(ref[0], ht)
            spp = None
            if sample is not None:
                spp = next(p for p in sample[0]['ShaderProperties'] if p['Template'] == ht)
            for block, key in (('TextureConstants', 'TextureParameterNames'), ('RealConstants', 'RealParameterNames'),
                               ('IntegerConstants', 'IntegerParameterNames')):
                mnames, hnames = names(mtree, key), names(htree, key)
                have = {n: pp[block][i] for i, n in enumerate(mnames) if i < len(pp[block])}
                fallback = {n: spp[block][i] for i, n in enumerate(hnames) if spp is not None and i < len(spp[block])}
                out = []
                for n in hnames:
                    if n in have: out.append(have[n])
                    elif n in fallback:
                        out.append(copy.deepcopy(fallback[n])); note('shader parameter from a 360 shader', (ref[1], n))
                    else:
                        out.append(self.empty(block)); note('shader parameter left empty', (ref[1], n))
                pp[block] = out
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

    def empty(self, block):
        if block == 'TextureConstants':
            return {'Bitmap': None, 'BitmapIndex': 0, 'SamplerAddressMode': {'SamplerAddressUV': 0}, 'FilterMode': 0,
                    'ExternTextureMode': 0, 'TextureTransformConstantIndex': 0,
                    'TextureTransformOverlayIndices': {'Integer': 0}}
        if block == 'RealConstants':
            return {'Values': [0.0, 0.0, 0.0, 0.0]}
        return {'Value': 0}
