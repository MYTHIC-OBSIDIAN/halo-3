"""Check the 360 layouts from layout.py against the port's generated swap tables (port/data/cache_swap_tables.inc)."""
import re, sys
sys.path.insert(0, '/home/claude/mcc/tt')
from layout import layouts

import os
INC = '/home/claude/halo-3-odst/port/data/cache_swap_tables.inc' if os.environ.get('MCC_GAME') == 'odst' else '/home/claude/halo-3/port/data/cache_swap_tables.inc'


def load_tables():
    src = open(INC).read()
    def arr(name):
        m = re.search(r'%s\[\] = \{(.*?)\n\};' % name, src, re.S)
        return m.group(1)
    ops = [tuple(int(x.rstrip('u'), 0) for x in t) for t in re.findall(r'\{ (\d+), (\d+)u, (\d+)u \}', arr('k_tag_swap_ops'))]
    structs = [tuple(int(x.rstrip('u'), 0) for x in t) for t in re.findall(r'\{ (\w+), (\w+), (\w+) \}', arr('k_tag_swap_structs'))]
    groups = {}
    for fc, idx in re.findall(r'\{ (0x[0-9a-fA-F]+)u?, (\d+)u? \}', arr('k_tag_swap_groups')):
        v = int(fc, 16)
        groups[v.to_bytes(4, 'big').decode('latin-1')] = int(idx)
    names = re.findall(r'"([^"]*)"', arr('k_tag_swap_struct_names'))
    return ops, structs, groups, names


def table_map(ops, structs, idx):
    """offset -> (kind, arg) for refs, data, blocks, inline structs flattened."""
    size, first, count = structs[idx]
    out = {}
    off = 0
    for kind, cnt, arg in ops[first:first + count]:
        if kind == 1: off += cnt
        elif kind == 2: off += 2 * cnt
        elif kind == 3: off += 4 * cnt
        elif kind == 4: off += 8 * cnt
        elif kind == 5:
            for k in range(cnt): out[off] = ('ref', None); off += 16
        elif kind == 6: out[off] = ('data', arg); off += 20
        elif kind == 7: out[off] = ('block', arg); off += 12
        elif kind == 8: out[off] = ('interop', arg); off += 12
        elif kind == 9: off += 4
        elif kind == 10:
            sub = structs[arg][0]
            for k in range(cnt):
                for o, v in table_map(ops, structs, arg).items(): out[off + o] = v
                off += sub
        elif kind == 11: off += 4
    return out


def my_map(L, key, base=0, out=None):
    out = {} if out is None else out
    st = L.structs[key]
    for name, off, sz, kind, info in st['fields']:
        o = base + off
        if kind == 'ref': out[o] = ('ref', None)
        elif kind == 'data': out[o] = ('data', None)
        elif kind == 'block': out[o] = ('block', info)
        elif kind == 'struct': my_map(L, info, o, out)
        elif kind == 'array' and info[0] == 'struct':
            for k in range(info[3]): my_map(L, info[1], o + k * info[2], out)
        elif kind == 'array' and info[0] in ('ref',):
            for k in range(info[3]): out[o + 16 * k] = ('ref', None)
    return out


def main():
    ops, structs, groups, names = load_tables()
    L = layouts('Original')
    bad = 0; checked = set(); todo = []
    for g, idx in groups.items():
        key = L.group_map.get(g)
        if key is None:
            print('group %r: no TagTool definition' % g); bad += 1; continue
        todo.append((g, key, idx))
    while todo:
        path, key, idx = todo.pop()
        if (key, idx) in checked: continue
        checked.add((key, idx))
        if not isinstance(key, str): continue
        tsize = structs[idx][0]
        if L.structs[key]['size'] != tsize:
            print('%s: size 0x%x, table 0x%x (%s)' % (path, L.structs[key]['size'], tsize, names[idx])); bad += 1; continue
        tm, mm = table_map(ops, structs, idx), my_map(L, key)
        for o, (k, a) in sorted(tm.items()):
            if k == 'interop': continue
            mk = mm.get(o)
            if mk is None or mk[0] != k:
                print('%s +0x%x: table %s, mine %s' % (path, o, k, mk)); bad += 1; continue
            if k == 'block':
                todo.append((path + '>' + names[a], mk[1], a))
        for o, (k, a) in mm.items():
            if o not in tm: print('%s +0x%x: mine %s, table none' % (path, o, k)); bad += 1
    print('checked', len(checked), 'structures; mismatches', bad)


if __name__ == '__main__':
    main()
