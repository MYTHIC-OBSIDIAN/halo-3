"""Read Halo 3 tags from Xbox 360 (cache version 11, big-endian) and MCC (version 13, little-endian) map files into a
neutral tree, by the TagTool layouts of each platform (mcc/tt/layout.py).

Tree values:
  struct  -> dict field name -> value (insertion order = layout order)
  prim    -> int / float
  enum    -> int
  sid     -> str ('' for none)
  ref     -> (group, tag name) or None
  block   -> list of values
  data    -> bytes
  array   -> list
  raw     -> tuple of numbers
  pad     -> bytes (as stored)
"""
import os, mmap, struct, sys
sys.path.insert(0, '/home/claude/mcc/tt')
from layout import layouts

RAWFMT = {'Angle': 'f', 'ArgbColor': 'I', 'Point2d': 'hh', 'VertexShaderReference': 'I', 'PixelShaderReference': 'I',
          'StructureSurfaceToTriangleMapping': 'I', 'Rectangle2d': 'hhhh', 'RealEulerAngles2d': 'ff', 'RealPoint2d': 'ff',
          'RealVector2d': 'ff', 'RealRgbColor': 'fff', 'RealEulerAngles3d': 'fff', 'RealPoint3d': 'fff',
          'RealVector3d': 'fff', 'RealPlane2d': 'fff', 'RealArgbColor': 'ffff', 'RealRgbaColor': 'ffff',
          'RealQuaternion': 'ffff', 'RealPlane3d': 'ffff', 'RealBoundingBox': 'ffffff', 'RealRectangle3d': 'ffffff',
          'RealMatrix4x3': 'f' * 12, 'DatumHandle': 'I', 'Tag': 'I', 'CacheAddress': 'I', 'IndexBufferIndex': 'H'}
PRIMFMT = {'bool': 'B', 'sbyte': 'b', 'byte': 'B', 'char': 'H', 'short': 'h', 'ushort': 'H', 'int': 'i', 'uint': 'I',
           'float': 'f', 'long': 'q', 'ulong': 'Q', 'double': 'd', 'Int16': 'h', 'UInt16': 'H', 'Int32': 'i',
           'UInt32': 'I', 'Single': 'f', 'Byte': 'B', 'SByte': 'b', 'Int64': 'q', 'UInt64': 'Q', 'Boolean': 'B',
           'decimal': '16s'}

H3_SETS = [0xC11, 0x4B7, 0xA7D, 0xB0F, 0xBAF, 0xB63, 0xBBF, 0xBF0, 0xC04]
MCC_SETS = [0xD24, 0x499, 0xB13, 0xBA5, 0xBFB, 0xC0B, 0xC57, 0xC90, 0xCA4, 0xCB1]
# MCC_GAME=odst: Halo 3: ODST (TagTool StringIdResolverHalo3ODST / ...ODSTMCC)
ODST_SETS = [0xD4B, 0x519, 0xBA3, 0xC3E, 0xCE2, 0xC96, 0xCF7, 0xD26, 0xD3E]
# MCC ODST as the Digsite maps were built (mod tools, 2023): index bits 19, set bits 6 (as MCC Halo 3), set 0 at 0xF99
# and minimum 0x52A; sets 1-4 fitted against retail h100's strings (sidfit2.py); 5-9 no map here uses (left out, so a
# value in them shows as ?sid). TagTool's ODST MCC resolver (17 index bits, sets from 0xFBC) is another MCC build's.
ODST_MCC_SETS = [0xF99, 0x52A, 0xC22, 0xCBD, 0xD15]
GAME_ODST = os.environ.get('MCC_GAME') == 'odst'


def sid_to_index(v, sets, smin, ibits, sbits):
    if v == 0xffffffff: return 0
    s = (v >> ibits) & ((1 << sbits) - 1)
    i = v & ((1 << ibits) - 1)
    if s == 0 and i < smin: return i
    if s == 0: i -= smin
    if s >= len(sets): return 1 << 30  # an unknown set: shown as ?sid
    return i + sets[s]


def index_to_sid(index, sets, smin, ibits):
    if index < smin: return index
    best, bd = 0, 1 << 30
    for k, off in enumerate(sets):
        if index >= off and index - off < bd: best, bd = k, index - off
    i = index - sets[best]
    if best == 0: i += smin
    return (best << ibits) | i


def group_code(raw, le):
    b = bytes(raw)
    return (b[::-1] if le else b).decode('latin-1')


class Cache:
    """One map file's tags."""
    def __init__(self, path):
        self.path = path
        self.f = open(path, 'rb')
        self.m = mmap.mmap(self.f.fileno(), 0, access=mmap.ACCESS_READ)
        m = self.m
        self.le = m[:4] == b'daeh'
        self.E = '<' if self.le else '>'
        self.plat = 'MCC' if self.le else 'Original'
        self.L = layouts(self.plat)
        u = lambda o: struct.unpack_from(self.E + 'I', m, o)[0]
        if self.le:
            self.masks = struct.unpack_from('<4I', m, 0x4cc)
            secs = [struct.unpack_from('<II', m, 0x4dc + 8 * i) for i in range(4)]
            self.sec_file = [(secs[i][0] + self.masks[i]) & 0xffffffff for i in range(4)]
            self.base, thdr = struct.unpack_from('<QQ', m, 0x2e0)
            dbg = lambda a: (a + self.masks[0]) & 0xffffffff
            nc, nb, ns, ni = struct.unpack_from('<4I', m, 0x20)
            sc, sb, ss, si = struct.unpack_from('<4I', m, 0x30)
            self.name_count, self.name_buf, self.name_idx = nc, dbg(nb), dbg(ni)
            self.sid_count, self.sid_buf, self.sid_idx = sc, dbg(sb), dbg(si)
            self.tag_lo, self.tag_size = self.sec_file[2], secs[2][1]
            h = self.va(thdr)
            gc, _, gva, ic, _, iva = struct.unpack_from('<IIQIIQ', m, h)
            self.sidp = (ODST_MCC_SETS, 0x52A, 19, 6) if GAME_ODST else (MCC_SETS, 0x499, 19, 6)
        else:
            sec_off = [u(0x46c + 4 * i) for i in range(4)]
            dbg = lambda a: (a + sec_off[0]) & 0xffffffff
            self.sec_file = [(u(0x47c + 8 * i) + sec_off[i]) & 0xffffffff for i in range(4)]
            self.base = u(0x2e8)
            self.tag_lo, self.tag_size = self.sec_file[2], u(0x47c + 8 * 2 + 4)
            self.sid_count, self.sid_idx, self.sid_buf = u(0x158), dbg(u(0x160)), dbg(u(0x164))
            self.name_count, self.name_buf, self.name_idx = u(0x2b4), dbg(u(0x2b8)), dbg(u(0x2c0))
            th = self.va(u(0x10))
            gc, gva, ic, iva = struct.unpack_from('>IIII', m, th)
            self.sidp = (ODST_SETS, 0x519, 16, 8) if GAME_ODST else (H3_SETS, 0x4B7, 16, 8)
        go, io = self.va(gva), self.va(iva)
        self.groups = []
        for g in range(gc):
            raw = m[go + 16 * g:go + 16 * g + 16]
            codes = [group_code(raw[k:k + 4], self.le) for k in (0, 4, 8)]
            self.groups.append(codes)
        self.inst = []
        for i in range(ic):
            gi, salt, addr = struct.unpack_from(self.E + 'hHI', m, io + 8 * i)
            self.inst.append((gi, salt, addr))
        self.index = {}
        for i, (gi, salt, addr) in enumerate(self.inst):
            if gi < 0 or gi == -1 or not addr: continue
            self.index[(self.groups[gi][0], self.name(i))] = i
        self._sid_cache = {}

    # addresses
    def va(self, a):
        """file offset of an unshifted tag-memory address (the tags header and its tables)"""
        return self.tag_lo + (a - self.base)

    def ptr(self, a):
        """file offset of a block / data pointer value"""
        if a == 0: return 0
        return self.tag_lo + (((a << 2) - self.base) if self.le else (a - self.base))

    def inst_off(self, i):
        return self.ptr(self.inst[i][2])

    def cstr(self, o):
        e = self.m.find(b'\0', o)
        return self.m[o:e].decode('latin-1')

    def name(self, i):
        o = struct.unpack_from(self.E + 'i', self.m, self.name_idx + 4 * i)[0]
        return None if o < 0 else self.cstr(self.name_buf + o)

    def sid_str(self, v):
        if v == 0 or v == 0xffffffff: return ''
        s = self._sid_cache.get(v)
        if s is None:
            sets, smin, ib, sb = self.sidp
            idx = sid_to_index(v, sets, smin, ib, sb)
            if idx >= self.sid_count: s = '?sid%x' % v
            else:
                o = struct.unpack_from(self.E + 'i', self.m, self.sid_idx + 4 * idx)[0]
                s = '' if o < 0 else self.cstr(self.sid_buf + o)
            self._sid_cache[v] = s
        return s

    def all_sids(self):
        out = []
        for idx in range(self.sid_count):
            o = struct.unpack_from(self.E + 'i', self.m, self.sid_idx + 4 * idx)[0]
            out.append('' if o < 0 else self.cstr(self.sid_buf + o))
        return out

    def tag_by_datum(self, d):
        if d == 0xffffffff: return None
        i = d & 0xffff
        if i >= len(self.inst): return None
        gi = self.inst[i][0]
        if gi < 0: return None
        return (self.groups[gi][0], self.name(i))

    def tags(self):
        for i, (gi, salt, addr) in enumerate(self.inst):
            if gi < 0 or not addr: continue
            yield i, self.groups[gi][0], self.name(i)

    # reading
    def read_tag(self, i):
        g = self.groups[self.inst[i][0]][0]
        key = self.L.group_map.get(g)
        if key is None: return None
        return self.read_struct(key, self.inst_off(i))

    def read_value(self, kind, info, sz, o):
        m, E = self.m, self.E
        if kind == 'prim':
            f = PRIMFMT[info]
            return struct.unpack_from(E + f, m, o)[0]
        if kind == 'enum':
            return struct.unpack_from(E + PRIMFMT[info], m, o)[0]
        if kind == 'sid':
            return self.sid_str(struct.unpack_from(E + 'I', m, o)[0])
        if kind == 'ref':
            grp, _, _, d = struct.unpack_from(E + 'IIII', m, o)
            return self.tag_by_datum(d)
        if kind == 'raw':
            if info in ('PixelShaderReference', 'VertexShaderReference') and not self.le:
                return self.shader_object(info, struct.unpack_from('>I', m, o)[0])
            return struct.unpack_from(E + RAWFMT[info], m, o)
        if kind == 'pad':
            if self.le and info != 'string': return b''     # MCC padding: little-endian leftovers, not kept
            return bytes(m[o:o + sz])
        if kind == 'struct':
            return self.read_struct(info, o)
        if kind == 'data':
            size, flags, soff, addr, defn = struct.unpack_from(E + 'IIIII', m, o)
            if not size or not addr: return b''
            p = self.ptr(addr)
            return bytes(m[p:p + size])
        if kind == 'block':
            cnt, addr, _ = struct.unpack_from(E + 'III', m, o)
            if not cnt or not addr: return []
            p = self.ptr(addr)
            if isinstance(info, tuple):
                ek, einfo = info
                es = {'prim': lambda: struct.calcsize(PRIMFMT[einfo]), 'enum': lambda: struct.calcsize(PRIMFMT[einfo]),
                      'sid': lambda: 4, 'ref': lambda: 16, 'raw': lambda: struct.calcsize(RAWFMT[einfo])}[ek]()
                return [self.read_value(ek, einfo, es, p + k * es) for k in range(cnt)]
            es = self.L.structs[info]['size']
            return [self.read_struct(info, p + k * es) for k in range(cnt)]
        if kind == 'array':
            ek, einfo, es, n = info
            return [self.read_value(ek, einfo, es, o + k * es) for k in range(n)]
        raise ValueError(kind)

    def shader_object(self, info, addr):
        """a 360 D3D shader object in tag memory (outside every block): ('shaderobj', kind, object bytes, microcode
        bytes). The object's microcode container sits at +0x28 (pixel) / +0x368 (vertex); its Identifier (+0x10) holds
        the physical microcode's address."""
        if not addr: return (0,)
        m = self.m
        o = self.ptr(addr)
        ch = 0x28 if info == 'PixelShaderReference' else 0x368
        magic, vsize, psize = struct.unpack_from('>III', m, o + ch)
        if magic & 0xffffff00 != 0x102a1100: return (0,)
        obj = bytes(m[o:o + ch + vsize])
        po = self.ptr(struct.unpack_from('>I', m, o + 0x10)[0])
        return ('shaderobj', info, obj, bytes(m[po:po + psize]))

    def read_struct(self, key, o):
        st = self.L.structs[key]
        out = {}
        for name, fo, sz, kind, info in st['fields']:
            out[name] = self.read_value(kind, info, sz, o + fo)
        if self.le and key == 'TagTool.Tags.TagFunction' and out.get('Data'):
            # function data is bytes whose words MCC writes little endian: in the 360's order (functions.py)
            import functions
            out['Data'] = functions.le_to_be(out['Data'])
        return out
