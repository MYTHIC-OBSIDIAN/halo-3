"""Table of the 360 D3DFORMAT each bitmap image format/curve/type gets, from the retail maps' bitmap resources."""
import sys, struct, collections, json, glob
sys.path.insert(0, '/home/claude/mcc/conv')
from caches import Cache
from resources import Source

table = collections.defaultdict(collections.Counter)
for p in ['/home/claude/h3maps/nf/sidewinder.map', '/home/claude/h3maps/nf/sandbox.map', '/home/claude/h3maps/req/snowbound.map',
          '/home/claude/h3maps/req/guardian.map', '/home/claude/h3maps/req/riverworld.map', '/home/claude/h3maps/req/030_outskirts.map']:
    c = Cache(p); s = Source(c)
    tnames = [t['Name'] for t in s.zone['ResourceDefinitions']]
    for i, g, n in c.tags():
        if g != 'bitm': continue
        t = c.read_tag(i)
        for img, hw in zip(t['Images'], t['HardwareTextures']):
            d = hw['Gen3ResourceID'][0]
            if d == 0xffffffff: continue
            e = s.zone['TagResources'][d & 0xffff]
            if tnames[e['ResourceTypeIndex']] != 'bitmap_texture_interop_resource': continue
            dd = s.zone['DefinitionData'][e['DefinitionDataOffset']:e['DefinitionDataOffset'] + e['DefinitionDataLength']]
            fmt = struct.unpack_from('>I', dd, 0x30)[0]
            key = (img['Format'], img['Curve'], img['Type'], img['Flags'] & 0x0008)
            table[key][fmt] += 1
out = {}
for k, v in sorted(table.items()):
    f, n = v.most_common(1)[0]
    out['%d,%d,%d,%d' % k] = f
    print(k, ['%08x:%d' % (a, b) for a, b in v.most_common(4)])
json.dump(out, open('/home/claude/mcc/out/d3dformats.json', 'w'), indent=0)
