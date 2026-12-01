"""Walk every tag of an MCC map with the MCC layouts and report structures whose blocks or references look wrong."""
import sys, struct, collections
sys.path.insert(0, '/home/claude/mcc/tt'); sys.path.insert(0, '/home/claude/mcc')
from layout import layouts
from mccmap import MccMap, tags


class Walker:
    def __init__(s, path):
        s.m = MccMap(path)
        s.groups, s.tl = tags(s.m)
        s.byidx = {i: (g, n) for i, g, n, o in s.tl}
        s.L = layouts('MCC')
        tag_lo = s.m.sec_file[2]
        s.lo, s.hi = tag_lo, tag_lo + s.m.secs[2][1]
        s.bad = collections.Counter(); s.good = collections.Counter(); s.examples = {}

    def addr(s, a):
        return s.m.va(a << 2) if a else 0

    def walk(s, key, off, depth=0, path=''):
        st = s.L.structs[key]
        mm = s.m.m
        for name, fo, sz, kind, info in st['fields']:
            o = off + fo
            if kind == 'block':
                cnt, a, _ = struct.unpack_from('<III', mm, o)
                if cnt == 0: continue
                if info is None or not isinstance(info, str):
                    if isinstance(info, tuple):  # block of primitives
                        p = s.addr(a)
                        ok = s.lo <= p < s.hi and cnt < 1000000
                        (s.good if ok else s.bad)[path + '.' + name] += 1
                    continue
                esz = s.L.structs[info]['size']
                p = s.addr(a)
                ok = cnt < 2000000 and s.lo <= p and p + cnt * esz <= s.hi
                k = path + '.' + name
                if not ok:
                    s.bad[k] += 1; s.examples.setdefault(k, (cnt, hex(a)))
                    continue
                s.good[k] += 1
                if depth < 12:
                    lim = cnt if cnt < 4000 else 4000
                    for e in range(lim): s.walk(info, p + e * esz, depth + 1, info.split('.')[-1])
            elif kind == 'ref':
                grp, _, _, datum = struct.unpack_from('<IIII', mm, o)
                if datum == 0xffffffff: continue
                g = s.byidx.get(datum & 0xffff)
                code = grp.to_bytes(4, 'little').decode('latin-1')[::-1] if grp else None
                k = path + '.' + name
                if g is None or (code and code != g[0] and grp != 0xffffffff):
                    s.bad[k] += 1; s.examples.setdefault(k, (hex(grp), hex(datum)))
                else: s.good[k] += 1
            elif kind == 'struct':
                s.walk(info, o, depth, path)
            elif kind == 'array' and info[0] == 'struct':
                for e in range(info[3]): s.walk(info[1], o + e * info[2], depth, path)


def main(path, only=None):
    w = Walker(path)
    seen = collections.Counter()
    for i, g, n, o in w.tl:
        if only and g not in only: continue
        key = w.L.group_map.get(g)
        if key is None: seen['(no layout) ' + g] += 1; continue
        w.walk(key, o, 0, g)
    for k, v in seen.items(): print(k, v)
    tot_b = sum(w.bad.values()); tot_g = sum(w.good.values())
    print('good', tot_g, 'bad', tot_b)
    for k, v in w.bad.most_common(60):
        print('  %-90s bad %6d good %6d  e.g. %s' % (k, v, w.good.get(k, 0), w.examples.get(k)))


if __name__ == '__main__':
    main(sys.argv[1], set(sys.argv[2].split(',')) if len(sys.argv) > 2 else None)
