"""which of Halo Online's own resources (not the mod package's) the Forge additions need: the Power Mauler's and the
Anvil Chopper's models with their textures, and every texture the variants' shaders use -> needs.json"""
import sys, json
sys.path.insert(0, '/home/claude/mcc/conv'); sys.path.insert(0, '/home/claude/mcc/tt')
import hocache, hores, convert
from convert import map_refs
h = hocache.HoCache('/mnt/user-data/uploads/tags_1.dat', '/home/claude/untrusted/ed_tags/names.json',
                    '/mnt/user-data/uploads/c4b752a3-string_ids.dat', overlay='/home/claude/untrusted/pak/tags_0.dat',
                    overlay_names='/home/claude/untrusted/pak/names_0.json')
C = [c for c in vars(convert).values() if isinstance(c, type) and hasattr(c, 'HO_WEAPON_VARIANTS')][0]
FOLLOW = {'weap', 'vehi', 'hlmt', 'mode', 'bitm', 'rmsh', 'rmtr', 'rmcs', 'rmhg', 'rmfl', 'rmd ', 'rmct', 'rmw ', 'rmgl',
          'rmss', 'rmfu'}
roots_models = [('weap', 'objects\\weapons\\pistol\\excavator_power\\excavator_power'),
                ('vehi', 'objects\\vehicles\\brute_chopper\\brute_chopper')]
roots_tex = [('weap', v[0]) for v in C.HO_WEAPON_VARIANTS]
need, seen = {}, set()
def walk(r, models):
    if r in seen or r not in h.index or r[0] not in FOLLOW: return
    seen.add(r)
    i = h.index[r]; t = h.read_tag(i)
    if t is None: return
    if r[0] in ('mode', 'bitm'):
        ptrs = ([t['Geometry'].get('Resource', {}).get('HaloOnlinePageableResource')] if r[0] == 'mode' else
                [x.get('HaloOnlinePageableResource') for x in t.get('HardwareTextures', [])])
        own = r[0] == 'bitm' or models
        for p in ptrs:
            if not p: continue
            page, _ = hores.pageable(h.data(i), p)
            loc = hores.location(page)
            if loc not in (None, 'mods') and own:
                need.setdefault(loc, set()).add(page['Index'])
        if r[0] == 'mode' and not models and not getattr(h.tags[i], 'overlaid', False): return
    out = []
    map_refs(t, lambda x: (out.append(x), x)[1])
    for x in out: walk(x, models)
for r in roots_models: walk(r, True)
seen.clear()
for r in roots_tex: walk(r, False)
json.dump({k: sorted(v) for k, v in need.items()}, open(sys.argv[1], 'w'))
print({k: len(v) for k, v in need.items()})
