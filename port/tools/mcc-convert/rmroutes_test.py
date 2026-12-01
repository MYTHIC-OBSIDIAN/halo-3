import sys, collections; sys.path.insert(0,'/home/claude/mcc/conv')
from caches import Cache
from rmroutes import animated_from_routes, rebuild
res=collections.Counter(); bad=[]
for p in sys.argv[1:]:
    c=Cache(p); tcache={}
    for i,g,nm in c.tags():
        if not g.startswith('rm') or g in ('rmt2','rmdf','rmop'): continue
        t=c.read_tag(i)
        for pp in t['ShaderProperties']:
            if pp['Template'] is None or pp['Template'] not in c.index: continue
            T=tcache.get(pp['Template']) or tcache.setdefault(pp['Template'], c.read_tag(c.index[pp['Template']]))
            ep,ps,rs=rebuild(T, animated_from_routes(pp))
            ok = ([e['Integer'] for e in ep]==[e['Integer'] for e in pp['EntryPoints']]
                  and [[x[k]['Integer'] for k in ('Texture','RealVertex','RealPixel')] for x in ps]==[[x[k]['Integer'] for k in ('Texture','RealVertex','RealPixel')] for x in pp['Passes']]
                  and [(r['RegisterIndex'],r['FunctionIndex'],r['SourceIndex']) for r in rs]==[(r['RegisterIndex'],r['FunctionIndex'],r['SourceIndex']) for r in pp['RoutingInfo']])
            res[(ok, bool(pp['Functions']))]+=1
            if not ok and len(bad)<4: bad.append((p.split('/')[-1],g,nm))
print(res); print(bad)
