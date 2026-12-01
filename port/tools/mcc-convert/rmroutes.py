"""Render-method postprocess routing (ShaderProperties EntryPoints / Passes / RoutingInfo) built from a template.

A route sends one animated parameter (Functions[f]) to one register: textures (bitmap frame), vertex reals and pixel
reals. Retail render methods follow their template exactly: EntryPoints equal the template's; there is a pass for each
template pass; a pass's routes are the template's routes of that kind (template pass Values[0] textures, [1] vertex
reals, [4] pixel reals; a value is count << 10 | first) whose parameter is animated, once for each function animating
it, in function order, as (template register, function, constant index); the ranges are laid out in the order the
entry points reach the passes, textures then vertex then pixel, none shared. rebuild() reproduces every retail render
method checked (rmroutes_test)."""

KINDS = (('Texture', 0), ('RealVertex', 1), ('RealPixel', 4))


def animated_from_routes(pp):
    """{(kind, constant index): [function indices]} from a render method's own routes"""
    out = {}
    routes = pp['RoutingInfo']
    for p in pp['Passes']:
        for kind, _ in KINDS:
            v = p[kind]['Integer']
            for i in range(v & 0x3ff, (v & 0x3ff) + (v >> 10)):
                if i >= len(routes): continue
                r = routes[i]
                fs = out.setdefault((kind, r['SourceIndex']), [])
                if r['FunctionIndex'] not in fs: fs.append(r['FunctionIndex'])
    for fs in out.values(): fs.sort()
    return out


def rebuild(template, animated):
    """(EntryPoints, Passes, RoutingInfo) for a render method of `template` animating `animated`
    ({(kind, constant index): [function indices]})"""
    if not animated:
        return [], [], []                 # retail: a render method without animated parameters has none of the three
    troutes = template['RoutingInfo']
    tpasses = template['Passes']
    passes = [{k: {'Integer': 0} for k, _ in KINDS} for _ in tpasses]
    routes = []
    done = set()
    for e in template['EntryPoints']:
        v = e['Integer']
        for pi in range(v & 0x3ff, (v & 0x3ff) + (v >> 10)):
            if pi in done or pi >= len(tpasses): continue
            done.add(pi)
            for kind, slot in KINDS:
                tv = tpasses[pi]['Values'][slot]['Integer']
                first = len(routes)
                for ti in range(tv & 0x3ff, (tv & 0x3ff) + (tv >> 10)):
                    tr = troutes[ti]
                    for f in animated.get((kind, tr['SourceIndex']), ()):
                        routes.append({'RegisterIndex': tr['DestinationIndex'], 'FunctionIndex': f,
                                       'SourceIndex': tr['SourceIndex']})
                n = len(routes) - first
                passes[pi][kind] = {'Integer': (n << 10 | first) if n else 0}
    entry_points = [{'Integer': e['Integer']} for e in template['EntryPoints']]
    return entry_points, passes, routes


def animated_by_name(pp, mcc_template, h3_template, note=None):
    """an MCC render method's animated parameters, re-indexed by name for the 360 template"""
    names = lambda tr, key: [x['Name'] for x in tr[key]]
    out = {}
    for (kind, ci), fs in animated_from_routes(pp).items():
        key = 'TextureParameterNames' if kind == 'Texture' else 'RealParameterNames'
        mn, hn = names(mcc_template, key), names(h3_template, key)
        name = mn[ci] if ci < len(mn) else None
        if name not in hn:
            if note: note('animated shader parameter not in the 360 template', (kind, name))
            continue
        out.setdefault((kind, hn.index(name)), [])
        for f in fs:
            if f not in out[(kind, hn.index(name))]: out[(kind, hn.index(name))].append(f)
    for fs in out.values(): fs.sort()
    return out
