"""Read Halo Online (ElDewrito) tags from tags.dat into the same neutral tree caches.py gives for 360 and MCC maps, by
TagTool's HaloOnlineED layouts (mcc/tt/layout.py, read as text). Halo Online's tags.dat keeps every map's tags; a tag's
data is its header, then its definition at defoff; block and data pointers are 0x40000000 + offset within the tag;
a tag reference holds the tag's index at +12. Names come from a tag name list (names.json: index -> name), string ids
from string_ids.dat (the MS23 set layout)."""
import json, os, pickle, struct, subprocess, sys

sys.path.insert(0, '/home/claude/mcc/tt')
from caches import PRIMFMT, RAWFMT
# ElDewrito's index buffer indices are 32-bit (TagTool: IndexBufferIndex is an int for HaloOnlineED, as for Reach on):
# read as 16-bit, a mesh part's first index and count came out 0 and every field after them one off
RAWFMT = dict(RAWFMT, IndexBufferIndex='I')

BASE = 0x40000000
HO_LAYOUT_CACHE = '/tmp/ho_layout_ed.pkl'


def ho_layouts():
    """TagTool's layouts for CacheVersion.HaloOnlineED (layout.py's TARGET is module-global: built in a subprocess)"""
    if not os.path.exists(HO_LAYOUT_CACHE):
        code = ("import sys, pickle; sys.path.insert(0, '/home/claude/mcc/tt'); import layout; "
                "layout.TARGET = layout.VIDX['HaloOnlineED']; layout.RAW['IndexBufferIndex'] = 4; "
                "pickle.dump(layout.layouts('Original'), open(%r, 'wb'))" % HO_LAYOUT_CACHE)
        subprocess.check_call([sys.executable, '-I', '-c', code])
    return pickle.load(open(HO_LAYOUT_CACHE, 'rb'))


class StringIds:
    """string_ids.dat: count, data size, offsets, strings; MS23 sets"""
    SETS = [0x90F, 0x1, 0x685, 0x720, 0x7C4, 0x778, 0x7D4, 0x8EA, 0x902]

    def __init__(self, path):
        d = open(path, 'rb').read()
        n, size = struct.unpack_from('<ii', d, 0)
        offs = struct.unpack_from('<%di' % n, d, 8)
        data = d[8 + 4 * n:]
        self.strings = []
        for o in offs:
            if o < 0 or o >= size:
                self.strings.append(None); continue
            e = data.index(b'\0', o)
            self.strings.append(data[o:e].decode('latin-1'))

    def get(self, sid):
        if sid in (0, 0xffffffff): return ''
        if sid >> 31: i = sid & 0x7fffffff
        else:
            st, ix = (sid >> 16) & 0xf, sid & 0xffff
            if st == 0 and (ix < 1 or ix > 0xF1E): i = ix
            elif st >= len(self.SETS): return '?sid%x' % sid
            else: i = (ix - 1 if st == 0 else ix) + self.SETS[st]
        return self.strings[i] if 0 <= i < len(self.strings) and self.strings[i] is not None else '?sid%x' % sid


class Tag:
    pass


class HoCache:
    def __init__(self, tags_path, names_path, string_ids_path, overlay=None, overlay_names=None):
        """overlay: a mod package's tag cache (hores / pakinfo: the package's tags.dat), its tags in place of the
        base's and past them (a package's new tags), with overlay_names its full name list"""
        self.path = tags_path
        self.f = open(tags_path, 'rb')
        names = {int(k): v for k, v in json.load(open(overlay_names or names_path)).items()}
        self.tags, self.index = [], {}
        for path in [tags_path] + ([overlay] if overlay else []):
            f = open(path, 'rb')
            _, tbl, count, _, _, _, _ = struct.unpack('<iIiiqii', f.read(0x20))
            f.seek(tbl)
            offs = struct.unpack('<%dI' % count, f.read(4 * count))
            while len(self.tags) < count: self.tags.append(None)
            for i, o in enumerate(offs):
                if not o: continue
                f.seek(o)
                _, total, nd, nf, nr, nt, defoff, g, _, _, _ = struct.unpack('<IIHHHHI4s4s4sI', f.read(0x24))
                if path is not tags_path and total <= 0x30: continue      # an overlay's unchanged tag
                t = Tag()
                t.offset, t.size, t.defoff, t.group, t.f = o, total, defoff, g[::-1].decode('latin-1'), f
                t.overlaid = path is not tags_path
                self.tags[i] = t
        for i, t in enumerate(self.tags):
            if t is not None and i in names and t.size > 0x30:
                self.index[(t.group, names[i])] = i
        self.names = names
        self.sids = StringIds(string_ids_path) if string_ids_path else None
        self.L = ho_layouts()
        self.plat, self.le, self.E = 'HaloOnline', True, '<'
        self._data = {}

    def name(self, i):
        return self.names.get(i)

    def sid_str(self, v):
        return self.sids.get(v) if self.sids else ('' if v in (0, 0xffffffff) else '?sid%x' % v)

    def tag_by_datum(self, d):
        i = d & 0xffff if d != 0xffffffff else -1
        if i < 0 or i >= len(self.tags) or self.tags[i] is None: return None
        n = self.names.get(i)
        return (self.tags[i].group, n) if n else None

    def data(self, i):
        if i not in self._data:
            t = self.tags[i]
            f = getattr(t, 'f', self.f)
            f.seek(t.offset)
            self._data[i] = f.read(t.size)
            if len(self._data) > 64: self._data.pop(next(iter(self._data)))
        return self._data[i]

    def read_tag(self, i):
        t = self.tags[i]
        key = self.L.group_map.get(t.group)
        if key is None: return None
        self._d = self.data(i)
        return self.read_struct(key, t.defoff)

    def read_value(self, kind, info, sz, o):
        d, E = self._d, self.E
        if kind in ('prim', 'enum'):
            return struct.unpack_from(E + PRIMFMT[info], d, o)[0]
        if kind == 'sid':
            return self.sid_str(struct.unpack_from(E + 'I', d, o)[0])
        if kind == 'ref':
            g, _, _, idx = struct.unpack_from(E + 'IIIi', d, o)
            return self.tag_by_datum(idx & 0xffffffff)
        if kind == 'raw':
            return struct.unpack_from(E + RAWFMT[info], d, o)
        if kind == 'pad':
            return b''
        if kind == 'struct':
            return self.read_struct(info, o)
        if kind == 'data':
            size, flags, soff, addr, defn = struct.unpack_from(E + 'IIIII', d, o)
            if not size or not addr: return b''
            p = addr - BASE
            return bytes(d[p:p + size])
        if kind == 'block':
            cnt, addr, _ = struct.unpack_from(E + 'III', d, o)
            if not cnt or not addr: return []
            p = addr - BASE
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

    def read_struct(self, key, o):
        st = self.L.structs[key]
        out = {}
        for name, fo, sz, kind, info in st['fields']:
            out[name] = self.read_value(kind, info, sz, o + fo)
        if key == 'TagTool.Tags.TagFunction' and out.get('Data'):
            import functions
            out['Data'] = functions.le_to_be(out['Data'])   # Halo Online writes function words little endian
        return out
