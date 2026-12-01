"""Rebuild a 360 map through MapWriter (all tags, its own resource pages, its locale data) and check the result reads
back the same. usage: repack.py <in.map> <out.map>"""
import struct, sys, time
sys.path.insert(0, '/home/claude/mcc/conv')
from caches import Cache
from mapfile import MapWriter

ZONE_EMPTY = ('PredictionQuanta', 'PredictionAtoms', 'PredictionMoleculeAtoms', 'PredictionMolecules',
              'PredictionMoleculeKeys')


def section(c, k):
    u = lambda o: struct.unpack_from('>I', c.m, o)[0]
    addr, size = u(0x47c + 8 * k), u(0x480 + 8 * k)
    off = (addr + u(0x46c + 4 * k)) & 0xffffffff
    return addr, off, size


def fix_tree(g, t):
    if g == 'zone':
        for k in ZONE_EMPTY: t[k] = []
        t['Unused'] = b'\0' * 96
    return t


def main(src, out):
    t0 = time.time()
    c = Cache(src)
    w = MapWriter(c)
    raddr, roff, rsize = section(c, 1)
    laddr, loff, lsize = section(c, 3)
    for i, g, name in c.tags():
        t = fix_tree(g, c.read_tag(i))
        if g == 'play':
            for p in t['Pages']:
                if p['SharedCacheIndex'] == -1:
                    data = bytes(c.m[roff + p['BlockAddress']:roff + p['BlockAddress'] + p['CompressedBlockSize']])
                    p['BlockAddress'] = w.add_page(data)
        if g == 'matg':
            for lp in t['LanguagePacks']:
                for k in ('LocaleIndexTableAddress', 'LocaleDataIndexAddress'):
                    if lp[k]: lp[k] = 0x30000000 + (lp[k] - laddr)
        w.add_tag(g, name, t)
    w.locale = bytes(c.m[loff:loff + lsize])
    info = w.write(out)
    print('wrote %s: %d bytes, tags 0x%x at 0x%x, %.1fs' % (out, info['size'], info['tags'], info['base'], time.time() - t0))
    print('ranges', [(hex(a), hex(b)) for a, b in info['ranges']])
    # read back
    o = Cache(out)
    bad = 0
    for i, g, name in c.tags():
        a = fix_tree(g, c.read_tag(i))
        j = o.index.get((g, name))
        b = o.read_tag(j)
        if g in ('play', 'matg'): continue
        if a != b:
            bad += 1
            if bad < 6:
                k = next(k for k in a if a[k] != b.get(k)); print('  differs', g, name, k)
    # pages and locale
    oa, oo, osz = section(o, 1)
    ta = [t for t in (o.read_tag(o.index[k]) for k in o.index if k[0] == 'play')][0]
    sa = [t for t in (c.read_tag(c.index[k]) for k in c.index if k[0] == 'play')][0]
    pb = 0
    for p, q in zip(sa['Pages'], ta['Pages']):
        if p['SharedCacheIndex'] != -1: continue
        x = c.m[roff + p['BlockAddress']:roff + p['BlockAddress'] + p['CompressedBlockSize']]
        y = o.m[oo + q['BlockAddress']:oo + q['BlockAddress'] + q['CompressedBlockSize']]
        pb += x != y
    print('tags differing %d; local pages differing %d; strings %d -> %d' % (bad, pb, c.sid_count, o.sid_count))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
