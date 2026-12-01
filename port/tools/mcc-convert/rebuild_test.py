"""Rebuild a 360 map with its zone/play made by ResourceBuilder; check every tag's resources (control data and page
bytes) are the same as the source's. usage: rebuild_test.py <in.map> <out.map>"""
import struct, sys, time, zlib, collections
sys.path.insert(0, '/home/claude/mcc/conv')
from caches import Cache
from mapfile import MapWriter
from resources import ResourceBuilder, Source


_pages = {}


def page_data(c, src, pi):
    key = (c.path, pi)
    if key not in _pages:
        p = src.play['Pages'][pi]
        a = src.res_off + p['BlockAddress']
        blob = bytes(c.m[a:a + p['CompressedBlockSize']])
        _pages[key] = blob if p['CompressionCodecIndex'] == -1 else zlib.decompress(blob, -15)
    return _pages[key]


def resource_bytes(c, src, d):
    """(definition data, required segment bytes) of resource datum d in a map"""
    e = src.zone['TagResources'][d & 0xffff]
    dd = src.zone['DefinitionData'][e['DefinitionDataOffset']:e['DefinitionDataOffset'] + e['DefinitionDataLength']]
    seg = b''
    if e['SegmentIndex'] >= 0:
        s = src.play['Sections'][e['SegmentIndex']]
        if s['RequiredPageIndex'] >= 0:
            p = src.play['Pages'][s['RequiredPageIndex']]
            if p['SharedCacheIndex'] == -1:
                raw = page_data(c, src, s['RequiredPageIndex'])
                seg = raw[s['RequiredSegmentOffset']:s['RequiredSegmentOffset'] + 64]
            else:
                seg = ('shared', src.shared_paths[p['SharedCacheIndex']], p['BlockAddress'], s['RequiredSegmentOffset'])
    return dd, seg, e['ResourceTypeIndex'] >= 0 and src.zone['ResourceDefinitions'][e['ResourceTypeIndex']]['Name']


def refs(tree):
    out, st = [], [tree]
    while st:
        v = st.pop()
        if isinstance(v, dict):
            if 'Gen3ResourceID' in v and isinstance(v['Gen3ResourceID'], tuple): out.append(v['Gen3ResourceID'][0]); continue
            st.extend(reversed(list(v.values())))
        elif isinstance(v, list): st.extend(reversed(v))
    return out


def main(inp, out):
    t0 = time.time()
    c = Cache(inp)
    src = Source(c)
    w = MapWriter(c)
    rb = ResourceBuilder(w, src)
    laddr = struct.unpack_from('>I', c.m, 0x47c + 24)[0]
    loff = (laddr + struct.unpack_from('>I', c.m, 0x46c + 12)[0]) & 0xffffffff
    lsize = struct.unpack_from('>I', c.m, 0x480 + 24)[0]
    zone_name = play_name = None
    for i, g, name in c.tags():
        if g in ('zone', 'play'):
            w.add_tag(g, name, None)
            continue
        t = c.read_tag(i)
        rb.remap_tree(src, t)
        if g == 'matg':
            for lp in t['LanguagePacks']:
                for k in ('LocaleIndexTableAddress', 'LocaleDataIndexAddress'):
                    if lp[k]: lp[k] = 0x30000000 + (lp[k] - laddr)
        w.add_tag(g, name, t)
    scn = [k for k in c.index if k[0] == 'scnr'][0]
    bsps = [k for k in c.index if k[0] == 'sbsp']
    z, p = rb.build_tags(len(w.tags), bsps, scn[1])
    for g, name, t in w.tags:
        pass
    for k in list(w.tag_index):
        if k[0] == 'zone': w.tags[w.tag_index[k]][2] = z
        if k[0] == 'play': w.tags[w.tag_index[k]][2] = p
    w.locale = bytes(c.m[loff:loff + lsize])
    info = w.write(out)
    print('wrote %s %d bytes in %.1fs; resources %d (source %d), pages %d (source %d)' % (
        out, info['size'], time.time() - t0, len(rb.entries), len(src.zone['TagResources']), len(rb.pages),
        len(src.play['Pages'])))
    o = Cache(out)
    osrc = Source(o)
    bad = checked = 0
    for i, g, name in c.tags():
        if g in ('zone', 'play'): continue
        a = refs(c.read_tag(i)); b = refs(o.read_tag(o.index[(g, name)]))
        for x, y in zip(a, b):
            if x == 0xffffffff: continue
            checked += 1
            if resource_bytes(c, src, x) != resource_bytes(o, osrc, y):
                bad += 1
                if bad < 5: print('  differs', g, name)
    print('resources checked %d, differing %d' % (checked, bad))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
