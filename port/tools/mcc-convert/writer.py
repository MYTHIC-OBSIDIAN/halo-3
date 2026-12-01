"""Lay out neutral tag trees (caches.py) as Xbox 360 Halo 3 tag data (big-endian, cache version 11).

TagHeap holds every tag's data at addresses from `base`; a tag's root structure first, then its blocks and data
depth-first. Tag references are written through `ref_datum((group, name))`, string ids through `sid_value(str)`.
"""
import struct, sys
sys.path.insert(0, '/home/claude/mcc/conv'); sys.path.insert(0, '/home/claude/mcc/tt')
from caches import PRIMFMT, RAWFMT
from layout import layouts

E = '>'


class TagHeap:
    def __init__(self, base, ref_datum, sid_value, align=4):
        self.base = base
        self.buf = bytearray()
        self.L = layouts('Original')
        self.ref_datum = ref_datum
        self.sid_value = sid_value
        self.align = align
        self.missing_fields = set()

    def alloc(self, size, align=None):
        a = align or self.align
        pad = (-len(self.buf)) % a
        self.buf.extend(b'\0' * pad)
        off = len(self.buf)
        self.buf.extend(b'\0' * size)
        return off

    def addr(self, off):
        return self.base + off

    def write_tag(self, group, tree):
        key = self.L.group_map[group]
        size = self.L.structs[key]['size']
        off = self.alloc(size, 16)
        pending = []
        self.write_struct(key, tree, off, pending)
        self.flush(pending)
        return self.addr(off)

    def flush(self, pending):
        # blocks and data after their parent, depth-first
        while pending:
            todo = pending[:]
            del pending[:]
            for kind, slot, value, info in todo:
                if kind == 'block':
                    self.write_block(slot, value, info, pending)
                else:
                    self.write_data(slot, value)

    def write_data(self, slot, data):
        off = self.alloc(len(data), 16)
        self.buf[off:off + len(data)] = data
        struct.pack_into(E + 'IIIII', self.buf, slot, len(data), 0, 0, self.addr(off), 0)
        if hasattr(self, 'pointer_slots'): self.pointer_slots.append(slot + 12)

    def elem_size(self, info):
        if isinstance(info, tuple):
            ek, einfo = info
            return {'prim': lambda: struct.calcsize(PRIMFMT[einfo]), 'enum': lambda: struct.calcsize(PRIMFMT[einfo]),
                    'sid': lambda: 4, 'ref': lambda: 16, 'raw': lambda: struct.calcsize(RAWFMT[einfo])}[ek]()
        return self.L.structs[info]['size']

    def write_block(self, slot, items, info, pending):
        es = self.elem_size(info)
        off = self.alloc(es * len(items))
        struct.pack_into(E + 'III', self.buf, slot, len(items), self.addr(off), 0)
        if hasattr(self, 'pointer_slots'): self.pointer_slots.append(slot + 4)
        for k, it in enumerate(items):
            o = off + k * es
            if isinstance(info, tuple):
                self.write_value(info[0], info[1], es, it, o, pending)
            else:
                self.write_struct(info, it, o, pending)

    def write_struct(self, key, tree, off, pending):
        st = self.L.structs[key]
        for name, fo, sz, kind, info in st['fields']:
            if name not in tree:
                self.missing_fields.add((key, name))
                continue
            self.write_value(kind, info, sz, tree[name], off + fo, pending)

    def write_value(self, kind, info, sz, v, o, pending):
        b = self.buf
        if v is None and kind not in ('ref',): return
        if kind in ('prim', 'enum'):
            f = PRIMFMT[info]
            if f == '16s': b[o:o + 16] = v; return
            if f in 'fd': struct.pack_into(E + f, b, o, float(v))
            else:
                bits = struct.calcsize(f) * 8
                iv = int(v)
                if f.isupper(): iv &= (1 << bits) - 1
                else:
                    iv &= (1 << bits) - 1
                    if iv >= 1 << (bits - 1): iv -= 1 << bits
                struct.pack_into(E + f, b, o, iv)
        elif kind == 'sid':
            struct.pack_into(E + 'I', b, o, self.sid_value(v) if v else 0)
        elif kind == 'ref':
            if v is None:
                struct.pack_into(E + 'IIII', b, o, 0xffffffff, 0, 0, 0xffffffff)
            else:
                d = self.ref_datum(v)
                g = v[0].encode('latin-1')
                if d == 0xffffffff:
                    struct.pack_into(E + 'IIII', b, o, 0xffffffff, 0, 0, 0xffffffff)
                else:
                    b[o:o + 4] = g
                    struct.pack_into(E + 'III', b, o + 4, 0, 0, d)
        elif kind == 'raw':
            if v and v[0] == 'shaderobj':
                _, _, obj, phys = v
                oo = self.alloc(len(obj), 16)
                b[oo:oo + len(obj)] = obj
                po = self.alloc(len(phys), 256)
                b[po:po + len(phys)] = phys
                struct.pack_into(E + 'I', b, oo + 0x10, self.addr(po))
                struct.pack_into(E + 'I', b, o, self.addr(oo))
                if hasattr(self, 'pointer_slots'):
                    self.pointer_slots.append(oo + 0x10); self.pointer_slots.append(o)
                return
            struct.pack_into(E + RAWFMT[info], b, o, *v)
        elif kind == 'pad':
            if isinstance(v, (bytes, bytearray)): b[o:o + min(sz, len(v))] = v[:sz]
        elif kind == 'struct':
            self.write_struct(info, v, o, pending)
        elif kind == 'data':
            if v: pending.append(('data', o, v, None))
        elif kind == 'block':
            if v: pending.append(('block', o, v, info))
        elif kind == 'array':
            ek, einfo, es, n = info
            for k in range(min(n, len(v))):
                self.write_value(ek, einfo, es, v[k], o + k * es, pending)
        else:
            raise ValueError(kind)
