"""Round trip: every tag of a 360 map read into trees, laid out again by writer.TagHeap, read back and compared."""
import sys, time
sys.path.insert(0, '/home/claude/mcc/conv')
from caches import Cache
from writer import TagHeap


class HeapView(Cache):
    def __init__(self, src, heap):
        self.__dict__.update({k: v for k, v in src.__dict__.items() if k not in ('m',)})
        self.m = heap.buf
        self.hbase = heap.base
        self.src = src

    def ptr(self, a):
        return 0 if a == 0 else a - self.hbase

    def name(self, i):
        return self.src.name(i)

    def sid_str(self, v):
        return self.src.sid_str(v)


def main(path, limit=None):
    c = Cache(path)
    sid_rev = {}
    for idx, s in enumerate(c.all_sids()):
        sid_rev.setdefault(s, idx)
    from caches import index_to_sid
    sets, smin, ib, sb = c.sidp
    def sid_value(s):
        return index_to_sid(sid_rev[s], sets, smin, ib)
    def ref_datum(ref):
        i = c.index.get(ref)
        return 0xffffffff if i is None else (c.inst[i][1] << 16) | i
    heap = TagHeap(0x10000000, ref_datum, sid_value)
    v = HeapView(c, heap)
    t0 = time.time(); n = bad = 0
    for i, g, name in c.tags():
        if limit and n >= limit: break
        tree = c.read_tag(i)
        if tree is None: continue
        addr = heap.write_tag(g, tree)
        back = v.read_struct(c.L.group_map[g], addr - heap.base)
        n += 1
        if back != tree:
            bad += 1
            if bad <= 10:
                for k in tree:
                    if tree[k] != back.get(k): print('  differs', g, name, k, str(tree[k])[:80], '|', str(back.get(k))[:80]); break
    print('%d tags, %d differ, heap %.1f MB, %.1fs' % (n, bad, len(heap.buf) / 1e6, time.time() - t0))
    print('missing fields', list(heap.missing_fields)[:10])


if __name__ == '__main__':
    main(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else None)
