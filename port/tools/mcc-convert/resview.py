"""Structured resource control data (a TagTool resource definition: StructureBspTagResources,
StructureBspCacheFileTagResources, ModelAnimationTagResource, SoundResourceDefinition ...) as trees, read from a
resource's definition data and segments (360 or MCC), and written back as 360 definition data + segment data +
fixups.

Pointers (after the fixups are applied) are encoded: top 3 bits 1 = definition data, 2 = required segment,
3 = optional segment; the low 29 bits the offset.
"""
import struct, sys
sys.path.insert(0, '/home/claude/mcc/conv'); sys.path.insert(0, '/home/claude/mcc/tt')
from caches import PRIMFMT, RAWFMT, Cache
from layout import layouts, TYPES


def struct_key(L, name):
    t = TYPES.get(name) or next(t for k, t in TYPES.items() if k.endswith('.' + name) and '.Gen4.' not in k)
    return L.build(t)


class ResourceReader:
    """reads trees out of one resource (definition data with fixups applied, segments)"""
    def __init__(self, plat, definition, entry, required=b'', optional=b'', sid_str=None, tag_by_datum=None):
        self.L = layouts(plat)
        self.E = '<' if plat == 'MCC' else '>'
        dd = bytearray(definition)
        for f in entry['FixupLocations']:
            struct.pack_into(self.E + 'I', dd, f['BlockOffset'], f['Address'][0])
        self.parts = {1: bytes(dd), 2: required, 3: optional}
        self.root = entry['DefinitionAddress'][0]
        self.sid_str = sid_str or (lambda v: v)
        self.tag_by_datum = tag_by_datum or (lambda d: d)
        self.where = {}        # (block key) -> which part the data came from

    def at(self, a):
        return self.parts[a >> 29], a & 0x1fffffff

    def read_root(self, key):
        buf, o = self.at(self.root)
        return self.read_struct(key, buf, o)

    def read_struct(self, key, buf, o):
        out = {}
        for name, fo, sz, kind, info in self.L.structs[key]['fields']:
            out[name] = self.read_value(kind, info, sz, buf, o + fo)
        return out

    def read_value(self, kind, info, sz, buf, o):
        E = self.E
        if kind in ('prim', 'enum'):
            return struct.unpack_from(E + PRIMFMT[info], buf, o)[0]
        if kind == 'sid':
            return self.sid_str(struct.unpack_from(E + 'I', buf, o)[0])
        if kind == 'ref':
            return self.tag_by_datum(struct.unpack_from(E + 'IIII', buf, o)[3])
        if kind == 'raw':
            return struct.unpack_from(E + RAWFMT[info], buf, o)
        if kind == 'pad':
            return b''
        if kind == 'struct':
            return self.read_struct(info, buf, o)
        if kind == 'data':
            size, flags, soff, addr, _ = struct.unpack_from(E + 'IIIII', buf, o)
            if not size or not addr: return ('data', 0, b'')
            b2, o2 = self.at(addr)
            return ('data', addr >> 29, bytes(b2[o2:o2 + size]))
        if kind == 'block':
            cnt, addr, _ = struct.unpack_from(E + 'III', buf, o)
            if not cnt or not addr: return ('block', 1, [])
            b2, o2 = self.at(addr)
            if isinstance(info, tuple):
                ek, einfo = info
                es = elem_size(self.L, info)
                return ('block', addr >> 29, [self.read_value(ek, einfo, es, b2, o2 + k * es) for k in range(cnt)])
            es = self.L.structs[info]['size']
            return ('block', addr >> 29, [self.read_struct(info, b2, o2 + k * es) for k in range(cnt)])
        if kind == 'array':
            ek, einfo, es, n = info
            return [self.read_value(ek, einfo, es, buf, o + k * es) for k in range(n)]
        raise ValueError(kind)


def elem_size(L, info):
    if isinstance(info, tuple):
        ek, einfo = info
        return {'prim': lambda: struct.calcsize(PRIMFMT[einfo]), 'enum': lambda: struct.calcsize(PRIMFMT[einfo]),
                'sid': lambda: 4, 'ref': lambda: 16, 'raw': lambda: struct.calcsize(RAWFMT[einfo])}[ek]()
    return L.structs[info]['size']


class ResourceWriter:
    """lays a tree out as 360 control data: blocks/data stay in the part they came from (definition data or a
    segment); returns (definition, required, optional, fixups, root address)"""
    def __init__(self, sid_value=None, ref_datum=None, data_align=16):
        self.L = layouts('Original')
        self.parts = {1: bytearray(), 2: bytearray(), 3: bytearray()}
        self.fixups = []
        self.sid_value = sid_value or (lambda s: 0)
        self.ref_datum = ref_datum or (lambda r: 0xffffffff)
        self.data_align = data_align

    def alloc(self, part, size, align=4):
        b = self.parts[part]
        b.extend(b'\0' * ((-len(b)) % align))
        o = len(b)
        b.extend(b'\0' * size)
        return o

    def pointer(self, part_of_slot, slot, part, off):
        """a pointer stored at (part_of_slot, slot) to (part, off): only definition-data slots can be fixed up"""
        enc = (part << 29) | off
        if part_of_slot == 1:
            self.fixups.append({'BlockOffset': slot, 'Address': (enc,)})
        else:
            struct.pack_into('>I', self.parts[part_of_slot], slot, enc)

    def write_root(self, key, tree):
        o = self.alloc(1, self.L.structs[key]['size'], 16)
        pending = []
        self.write_struct(key, tree, 1, o, pending)
        while pending:
            todo, pending = pending, []
            for item in todo:
                self.flush(item, pending)
        return (bytes(self.parts[1]), bytes(self.parts[2]), bytes(self.parts[3]), self.fixups, (1 << 29) | o)

    def flush(self, item, pending):
        kind, part_slot, slot, value, info = item
        if kind == 'rawblock':
            _, part, count, data, definition = value
            o = self.alloc(part, len(data), 16 if part != 1 else 4)
            self.parts[part][o:o + len(data)] = data
            struct.pack_into('>I', self.parts[part_slot], slot, count)
            self.pointer(part_slot, slot + 4, part, o)
            struct.pack_into('>I', self.parts[part_slot], slot + 8, definition)
            return
        if kind == 'data':
            _, part, data = value
            o = self.alloc(part, len(data), self.data_align)
            self.parts[part][o:o + len(data)] = data
            struct.pack_into('>I', self.parts[part_slot], slot, len(data))
            self.pointer(part_slot, slot + 12, part, o)
        else:
            _, part, items = value
            es = elem_size(self.L, info)
            o = self.alloc(part, es * len(items), 16 if part != 1 else 4)
            struct.pack_into('>I', self.parts[part_slot], slot, len(items))
            self.pointer(part_slot, slot + 4, part, o)
            for k, it in enumerate(items):
                if isinstance(info, tuple):
                    self.write_value(info[0], info[1], es, it, part, o + k * es, pending)
                else:
                    self.write_struct(info, it, part, o + k * es, pending)

    def write_struct(self, key, tree, part, o, pending):
        for name, fo, sz, kind, info in self.L.structs[key]['fields']:
            if name in tree:
                self.write_value(kind, info, sz, tree[name], part, o + fo, pending)

    def write_value(self, kind, info, sz, v, part, o, pending):
        b = self.parts[part]
        if kind in ('prim', 'enum'):
            f = PRIMFMT[info]
            if f in 'fd': struct.pack_into('>' + f, b, o, float(v))
            else:
                bits = struct.calcsize(f) * 8
                iv = int(v) & ((1 << bits) - 1)
                if f.islower() and iv >= 1 << (bits - 1): iv -= 1 << bits
                struct.pack_into('>' + f, b, o, iv)
        elif kind == 'sid':
            struct.pack_into('>I', b, o, self.sid_value(v) if v else 0)
        elif kind == 'ref':
            if v is None: struct.pack_into('>IIII', b, o, 0xffffffff, 0, 0, 0xffffffff)
            else:
                b[o:o + 4] = v[0].encode('latin-1'); struct.pack_into('>III', b, o + 4, 0, 0, self.ref_datum(v))
        elif kind == 'raw':
            struct.pack_into('>' + RAWFMT[info], b, o, *v)
        elif kind == 'struct':
            self.write_struct(info, v, part, o, pending)
        elif kind == 'data':
            if v[2]: pending.append(('data', part, o, v, None))
        elif kind == 'block':
            if v[0] == 'rawblock':
                # elements already laid out (big-endian bytes): ('rawblock', part, count, data, definition word)
                if v[2]: pending.append(('rawblock', part, o, v, info))
                else: struct.pack_into('>I', b, o + 8, v[4])
            elif v[2]: pending.append(('block', part, o, v, info))
        elif kind == 'array':
            ek, einfo, es, n = info
            for k in range(min(n, len(v))):
                self.write_value(ek, einfo, es, v[k], part, o + k * es, pending)
