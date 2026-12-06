"""Read Halo 3 MCC editing-kit tag files (single-tag 'BLAM' files: a 'blay' layout chunk then a 'bdat' data chunk;
TagTool's Cache/Monolithic/SingleTagFile*.cs and TagPersistLayout.cs describe the format) into one in-memory image
laid out like an MCC cache's tag data: every block's elements and every data field get an address in one buffer,
tag references become indices into this reader's own tag list and string ids indices into its own string list.
TagFiles then reads them as caches.Cache reads a map (the same layouts), so the converter takes a tag file's tag as
it takes an MCC map's."""
import difflib, os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import caches

TYPES = ['string', 'long string', 'string id', 'old string id', 'char integer', 'short integer', 'long integer',
         'int64 integer', 'angle', 'tag', 'char enum', 'short enum', 'long enum', 'long flags', 'word flags',
         'byte flags', 'point 2d', 'rectangle 2d', 'rgb color', 'argb color', 'real', 'real fraction', 'real point 2d',
         'real point 3d', 'real vector 2d', 'real vector 3d', 'real quaternion', 'real euler angles 2d',
         'real euler angles 3d', 'real plane 2d', 'real plane 3d', 'real rgb color', 'real argb color',
         'real hsv color', 'real ahsv color', 'short integer bounds', 'angle bounds', 'real bounds',
         'fraction bounds', 'tag reference', 'block', 'long block flags', 'word block flags', 'byte block flags',
         'char block index', 'custom char block index', 'short block index', 'custom short block index',
         'long block index', 'custom long block index', 'data', 'vertex buffer', 'pad', 'useless pad', 'skip',
         'non cache runtime value', 'explanation', 'custom', 'struct', 'array', 'pageable resource', 'api interop',
         'terminator X', 'byte integer', 'word integer', 'dword integer', 'qword integer']


def chunks(d, o, end):
    while o + 12 <= end:
        sig = d[o:o + 4][::-1].decode('latin-1')
        ver, size = struct.unpack_from('<Ii', d, o + 4)
        yield sig, ver, o + 12, o + 12 + size
        o += 12 + size


KIND = {'block': 'B', 'tag reference': 'R', 'string id': 'S', 'old string id': 'S', 'data': 'D', 'pageable resource': 'X'}
TT_KIND = {'block': 'B', 'ref': 'R', 'sid': 'S', 'data': 'D'}
SOURCE_ONLY = {'chud_curvature_info_block': ('/message anchor h. offset',)}
RESOURCE_BASE = 0x7f000000      # a tag file's resource: RESOURCE_BASE | its index in TagFiles.res_all


def function_blob(data):
    """a tag file's function data in the 360's order and size: little endian in the tag file (as in MCC's maps), and
    the editor's own data after the function dropped (the blob ends where its compact data does, as a built map's)"""
    if len(data) < 32: return data
    import functions
    data = functions.le_to_be(data)
    compact = struct.unpack_from('>I', data, 28)[0]
    return data[:32 + compact] if compact <= len(data) - 32 else data


class Layout:
    def __init__(self, d, o, end):
        self.root_block, nstr, n_off, n_lists, n_csbn, n_dtnm, n_arr, n_types, n_fields, n_structs, n_blocks, n_res, \
            n_iop = struct.unpack_from('<13i', d, o + 0x18)
        sig, _, lo, le = next(chunks(d, o + 0x18 + 0x34, end))
        assert sig == 'tgly', sig
        t = {s: (a, b) for s, v, a, b in chunks(d, lo, le)}
        sa, sb = t['str*']
        self.strbuf = d[sa:sb]
        rows = lambda key, n, fmt: [struct.unpack_from(fmt, d, t[key][0] + struct.calcsize(fmt) * i) for i in range(n)] \
            if key in t else []
        self.offsets = [r[0] for r in rows('sz+x', n_off, '<i')]
        self.lists = rows('sz[]', n_lists, '<3i')
        self.csbn = [r[0] for r in rows('csbn', n_csbn, '<i')]
        self.dtnm = [r[0] for r in rows('dtnm', n_dtnm, '<i')]
        self.types = [(self.s(a), b) for a, b, _ in rows('tgft', n_types, '<3i')]
        self.fields = rows('gras', n_fields, '<3i')
        self.blocks = rows('blv2', n_blocks, '<3i')
        if 'stv4' in t: self.structs = [r[4:] for r in rows('stv4', n_structs, '<16s3i')]
        else: self.structs = [(r[1], r[2]) for r in rows('stv2', n_structs, '<16s2i')]
        self.arrays = rows('arr!', n_arr, '<3i')
        self.res = rows('rcv2', n_res, '<3i')
        self.iop = rows(']==[', n_iop, '<6i')
        self._st = {}

    def s(self, o):
        e = self.strbuf.index(b'\0', o)
        return self.strbuf[o:e].decode('latin-1')

    def struct(self, i):
        """(name, size, [(field name, type name, offset, size, definition)])"""
        if i in self._st: return self._st[i]
        name_o, first = self.structs[i]
        out, size, k = [], 0, first
        self._st[i] = None
        while True:
            fn, ti, defn = self.fields[k]; k += 1
            tname, tsize = self.types[ti]
            if tname == 'terminator X': break
            if tname == 'struct': d2 = self.struct(defn); fs = d2[1]
            elif tname == 'array':
                an, cnt, si = self.arrays[defn]; d2 = (self.struct(si), cnt); fs = d2[0][1] * cnt
            elif tname in ('pad', 'skip'): d2 = defn; fs = defn
            elif tname == 'block': d2 = self.blocks[defn]; fs = tsize
            elif tname == 'pageable resource': d2 = self.res[defn]; fs = tsize
            elif tname == 'api interop': d2 = self.iop[defn]; fs = tsize
            else: d2 = defn; fs = tsize
            out.append((self.s(fn), tname, size, fs, d2))
            size += fs
        self._st[i] = (self.s(name_o), size, out)
        return self._st[i]


class TagFiles:
    """Tag files under a tags root, read on demand. Same reading interface as caches.Cache (index, read_tag,
    name, sid_str, tag_by_datum, groups, L) over an in-memory image; resources(i) gives a tag's pageable resources."""
    def __init__(self, root):
        self.root = root
        self.le, self.E, self.plat = True, '<', 'MCC'
        from layout import layouts
        self.L = layouts('MCC')
        self.m = bytearray(16)
        self.groups, self.inst, self.names, self.index, self.files = [], [], [], {}, {}
        self.sids, self.sid_index = [''], {'': 0}
        self.resources = {}                       # tag index -> [(resource struct name, address), ...]
        self.layouts = {}                         # group -> the tag file's own layout
        for dp, dn, fn in os.walk(root):
            for f in fn:
                p = os.path.join(dp, f)
                with open(p, 'rb') as h: head = h.read(0x40)
                if len(head) < 0x40 or head[0x3c:0x40] != b'MALB': continue
                g = head[0x30:0x34][::-1].decode('latin-1')
                rel = os.path.relpath(os.path.splitext(p)[0], root).replace('/', '\\')
                self.files[(g, rel)] = p
                self.add_name((g, rel))
        self.loaded = {}
        self.notes, self._pairs, self.res_all = [], {}, []
        self.scan_versions()

    def add_name(self, ref):
        if ref in self.index: return self.index[ref]
        g = ref[0]
        gs = [x[0] for x in self.groups]
        if g not in gs: self.groups.append((g, '', '')); gs.append(g)
        self.inst.append((gs.index(g), 0, 0))
        self.names.append(ref[1])
        self.index[ref] = len(self.inst) - 1
        return self.index[ref]

    # caches.Cache's interface
    def name(self, i): return self.names[i]
    def sid_str(self, v): return self.sids[v] if 0 <= v < len(self.sids) else ''
    def ptr(self, a): return a
    def tag_by_datum(self, d):
        if d == 0xffffffff or d >= len(self.inst): return None
        return (self.groups[self.inst[d][0]][0], self.names[d])
    def path(self, ref): return self.files[ref]
    def exists(self, ref): return ref in self.files

    def read_tag(self, i):
        ref = self.tag_by_datum(i)
        if i not in self.loaded: self.loaded[i] = self.load(ref)
        key = self.L.group_map.get(ref[0])
        return None if key is None or self.loaded[i] is None else caches.Cache.read_struct(self, key, self.loaded[i])

    read_value = caches.Cache.read_value

    def read_struct(self, key, o):
        out = {name: self.read_value(kind, info, sz, o + fo) for name, fo, sz, kind, info in self.L.structs[key]['fields']}
        if key == 'TagTool.Tags.TagFunction' and out.get('Data'):
            out['Data'] = function_blob(out['Data'])
        return out

    def alloc(self, data):
        while len(self.m) % 16: self.m.append(0)
        a = len(self.m); self.m += data
        return a

    def sid(self, s):
        if s not in self.sid_index:
            self.sid_index[s] = len(self.sids); self.sids.append(s)
        return self.sid_index[s]

    def load(self, ref):
        """the tag's root struct, converted to TagTool's MCC layout, written into the image: its address"""
        d = open(self.path(ref), 'rb').read()
        assert d[0x3c:0x40] == b'MALB', ref
        sig, _, a, b = next(chunks(d, 0x40, len(d)))
        assert sig == 'tag!', sig
        cs = list(chunks(d, a, b))
        assert cs[0][0] == 'blay' and cs[1][0] == 'bdat', [c[0] for c in cs]
        if struct.unpack_from('<I', d, cs[0][2] + 0x14)[0] != 3:
            self.notes.append(('tag file layout version not read', ref)); return None
        lay = Layout(d, cs[0][2], cs[0][3])
        self.layouts[ref[0]] = lay
        self.cur = (d, lay, self.index[ref])
        bs = list(chunks(d, cs[1][2], cs[1][3]))
        bn, mx, si = lay.blocks[lay.root_block]
        root = self.parse_block(bs[0], lay.struct(si))
        key = self.L.group_map.get(ref[0])
        if key is None or not root: return None
        return self.emit_block(key, root)[1]

    # ---- the tag file's data as a tree of its own layout: element = (struct, raw bytes, {leaf offset: value})
    def parse_block(self, ch, st):
        d, lay, owner = self.cur
        sig, ver, a, b = ch
        assert sig == 'tgbl', sig
        cnt, _ = struct.unpack_from('<ii', d, a)
        size = st[1]
        raw = d[a + 8:a + 8 + size * cnt]
        sub = list(chunks(d, a + 8 + size * cnt, b))
        out = []
        for e in range(cnt):
            vals = {}
            if sub:
                c = sub[e]; assert c[0] == 'tgst', (st[0], c[0])
                if c[2] != c[3]: self.parse_fields(iter(chunks(d, c[2], c[3])), st, 0, vals)
            out.append((st, raw[e * size:(e + 1) * size], vals))
        return out

    def parse_fields(self, sub, st, base, vals):
        d, lay, owner = self.cur
        for fname, tname, fo, fs, defn in st[2]:
            o = base + fo
            if tname == 'block':
                vals[o] = self.parse_block(next(sub), lay.struct(defn[2]))
            elif tname == 'struct':
                c = next(sub); assert c[0] == 'tgst', c[0]
                if c[2] != c[3]: self.parse_fields(iter(chunks(d, c[2], c[3])), defn, o, vals)
            elif tname == 'array':
                ast, n = defn
                if self.needs_chunks(ast):
                    c = next(sub); assert c[0] == 'tgar', (fname, c[0])
                    sub2 = iter(chunks(d, c[2], c[3]))
                    for e in range(n):
                        c2 = next(sub2)
                        if c2[2] != c2[3]: self.parse_fields(iter(chunks(d, c2[2], c2[3])), ast, o + e * ast[1], vals)
            elif tname == 'tag reference':
                c = next(sub); assert c[0] == 'tgrf', c[0]
                if c[3] - c[2] >= 4:
                    g = d[c[2]:c[2] + 4][::-1].decode('latin-1')
                    nm = d[c[2] + 4:c[3]].split(b'\0')[0].decode('latin-1')
                    vals[o] = (g, nm)
            elif tname in ('string id', 'old string id'):
                c = next(sub); assert c[0] == 'tgsi', c[0]
                vals[o] = d[c[2]:c[3]].split(b'\0')[0].decode('latin-1')
            elif tname == 'data':
                c = next(sub); assert c[0] == 'tgda', c[0]
                vals[o] = d[c[2]:c[3]]
            elif tname == 'pageable resource':
                c = next(sub)
                if c[0] == 'tgrc':
                    rst = lay.struct(defn[2])
                    rs = list(chunks(d, c[2], c[3]))
                    assert rs and rs[0][0] == 'tgdt', [x[0] for x in rs]
                    rv = {}
                    rest = list(chunks(d, rs[0][2] + rst[1], rs[0][3])) + rs[1:]
                    if len(rest) == 1 and rest[0][0] == 'tgst':          # the root struct's chunks, wrapped
                        rest = list(chunks(d, rest[0][2], rest[0][3]))
                    if rest: self.parse_fields(iter(rest), rst, 0, rv)
                    vals[o] = ('resource', (rst, d[rs[0][2]:rs[0][2] + rst[1]], rv))

    # ---- written in TagTool's layout: fields paired by kind and size (difflib), anchored by blocks, references,
    # string ids and data; the source's own fields with no counterpart (errors blocks, import data) are dropped
    def leaves_src(self, st, base=0, out=None, path=''):
        out = [] if out is None else out
        for fname, tname, fo, fs, defn in st[2]:
            o = base + fo
            p = path + '/' + fname
            if tname == 'struct': self.leaves_src(defn, o, out, p)
            elif tname == 'array':
                ast, n = defn
                for e in range(n): self.leaves_src(ast, o + e * ast[1], out, p + '[%d]' % e)
            elif tname in KIND: out.append((KIND[tname], o, fs, p, defn))
            elif fs: self.units(out, o, fs, p)
        return out

    def leaves_tt(self, key, base=0, out=None):
        out = [] if out is None else out
        for name, fo, sz, kind, info in self.L.structs[key]['fields']:
            o = base + fo
            if kind == 'struct' and info == 'TagTool.Tags.TagResourceReference':
                out.append(('X', o, sz, name, info))
            elif kind == 'struct': self.leaves_tt(info, o, out)
            elif kind == 'array':
                ek, einfo, es, n = info
                for e in range(n):
                    if ek == 'struct': self.leaves_tt(einfo, o + e * es, out)
                    elif ek in TT_KIND: out.append((TT_KIND[ek], o + e * es, es, name, einfo))
                    else: self.units(out, o + e * es, es, name)
            elif kind in TT_KIND: out.append((TT_KIND[kind], o, sz, name, info))
            elif sz: self.units(out, o, sz, name)
        return out

    @staticmethod
    def units(out, o, size, name):
        k = 0
        while k < size:
            u = 4 if size - k >= 4 and (o + k) % 4 == 0 else (2 if size - k >= 2 and (o + k) % 2 == 0 else 1)
            out.append(('V%d' % u, o + k, u, name, None)); k += u

    def raw_compatible(self, st, key):
        """same size, and every TagTool block / reference / string id / data / resource has the same kind of field at
        its offset in the source struct: (the pairs of those, the source's other anchors to clear) or None"""
        if st[1] != self.L.structs[key]['size']: return None
        s = {x[1]: x for x in self.leaves_src(st) if x[0] in 'BRSDX'}
        anchors, used = [], set()
        for x in self.leaves_tt(key):
            if x[0] not in 'BRSDX': continue
            y = s.get(x[1])
            if y is None or y[0] != x[0]: return None
            anchors.append((y, x)); used.add(x[1])
        return anchors, [y for o, y in s.items() if o not in used]

    def pairing(self, st, key):
        """(byte copies [(source offset, size, TagTool offset)], anchors [(source leaf, TagTool leaf)], source anchors
        to clear)"""
        pk = (id(st), key)
        if pk in self._pairs: return self._pairs[pk]
        rc = self.raw_compatible(st, key)
        if rc is not None:
            res = ([(0, st[1], 0)], rc[0], rc[1])
            if rc[1]:
                self.notes.append(('tag file struct: source-only fields cleared', (st[0], [y[3] for y in rc[1]])))
        else:
            s, t = self.leaves_src(st), self.leaves_tt(key)
            canon = next((c for c in self.versions.get(st[0], ()) if self.raw_compatible(c, key) is not None), None)
            if canon is not None:
                # another tag file has this struct as TagTool lays it out: paired with that by field name
                def named(xs):
                    seen, out = {}, {}
                    for x in xs:
                        k = (x[3], x[0], x[2]); n = seen.get(k, 0); seen[k] = n + 1
                        out[k + (n,)] = x
                    return out
                cs = named(self.leaves_src(canon))
                tt_at = {x[1]: x for x in t}
                pairs = []
                for k, x in named(s).items():
                    c = cs.get(k)
                    if c is None: continue
                    if x[0] in 'BRSDX':
                        y = tt_at.get(c[1])
                        if y is not None and y[0] == x[0]: pairs.append((x, y))
                    else:
                        pairs.append((x, ('V', c[1], x[2], '', None)))     # bytes at the canonical (= TagTool) offset
                how = 'by field name, after another tag file'
            else:
                # fields MCC's layout lacks, where kinds alone cannot tell which (TagTool's HudAttribute: 96 bytes, the
                # tag file's 100 with 'message anchor h. offset', 0 in Digsite's alpha HUD: the values after it are
                # retail's order, 0.72 0.15 0.07 -1)
                s = [x for x in s if x[3] not in SOURCE_ONLY.get(st[0], ())]
                sm = difflib.SequenceMatcher(None, [x[0] for x in s], [x[0] for x in t], autojunk=False)
                pairs = []
                for tag, i1, i2, j1, j2 in sm.get_opcodes():
                    if tag == 'equal': pairs += list(zip(s[i1:i2], t[j1:j2]))
                how = 'by field kinds'
            done = set(id(p[0]) for p in pairs)
            dropped = [x[3] for x in s if x[0] in 'BRSDX' and id(x) not in done]
            self.notes.append(('tag file struct paired ' + how, (st[0], key.rpartition('.')[2], st[1],
                               self.L.structs[key]['size'], 'dropped: ' + ', '.join(dropped))))
            res = ([(x[1], x[2], y[1]) for x, y in pairs if x[0] not in 'BRSDX'],
                   [(x, y) for x, y in pairs if x[0] in 'BRSDX'], [])
        self._pairs[pk] = res
        return res

    def scan_versions(self):
        """every tag file's struct definitions by name (a struct can be laid out differently in older tag files)"""
        self.versions = {}
        for ref, p in self.files.items():
            d = open(p, 'rb').read()
            sig, _, a, b = next(chunks(d, 0x40, len(d)))
            cs = list(chunks(d, a, b))
            if cs[0][0] != 'blay' or struct.unpack_from('<I', d, cs[0][2] + 0x14)[0] != 3: continue
            lay = Layout(d, cs[0][2], cs[0][3])
            for i in range(len(lay.structs)):
                st = lay.struct(i)
                vs = self.versions.setdefault(st[0], [])
                if not any(v[1] == st[1] and [f[:4] for f in v[2]] == [f[:4] for f in st[2]] for v in vs):
                    vs.append(st)

    def emit_block(self, key, elems):
        """elements of a source block written as TagTool struct `key` (or a block of primitives): (count, address)"""
        if not elems: return 0, 0
        if isinstance(key, tuple):
            ek, einfo = key
            es = {'sid': 4, 'ref': 16}.get(ek) or struct.calcsize(caches.PRIMFMT.get(einfo) or caches.RAWFMT[einfo])
            out = bytearray()
            for st, raw, vals in elems:
                if ek == 'sid': out += struct.pack('<I', self.sid(vals.get(0, '')))
                elif ek == 'ref': out += self.ref_bytes(vals.get(0))
                else: out += raw[:es].ljust(es, b'\0')
            return len(elems), self.alloc(bytes(out))
        size = self.L.structs[key]['size']
        out = bytearray(size * len(elems))
        for e, (st, raw, vals) in enumerate(elems):
            base = e * size
            copies, anchors, clear = self.pairing(st, key)
            for so, n, to in copies: out[base + to:base + to + n] = raw[so:so + n]
            for x in clear: out[base + x[1]:base + x[1] + x[2]] = bytes(x[2])
            for (sk, so, ss, sn, sd), (tk, to, ts, tn, td) in anchors:
                o = base + to
                if sk == 'B':
                    cnt, addr = self.emit_block(td, vals.get(so, []))
                    struct.pack_into('<III', out, o, cnt, addr, 0)
                elif sk == 'R': out[o:o + 16] = self.ref_bytes(vals.get(so))
                elif sk == 'S': struct.pack_into('<I', out, o, self.sid(vals.get(so, '')))
                elif sk == 'D':
                    blob = vals.get(so, b'')
                    struct.pack_into('<IIIII', out, o, len(blob), 0, 0, self.alloc(blob) if blob else 0, 0)
                elif sk == 'X':
                    r = vals.get(so)
                    if r is None: struct.pack_into('<II', out, o, 0xffffffff, 0)
                    else:
                        struct.pack_into('<II', out, o, RESOURCE_BASE | len(self.res_all), 0)
                        self.res_all.append((self.cur[2], r[1]))
        return len(elems), self.alloc(bytes(out))

    def ref_bytes(self, ref):
        if not ref: return struct.pack('<IIII', 0xffffffff, 0, 0, 0xffffffff)
        return struct.pack('<4sIII', ref[0][::-1].encode('latin-1'), 0, 0, self.add_name(ref))

    def needs_chunks(self, st):
        for fname, tname, fo, fs, defn in st[2]:
            if tname in ('block', 'tag reference', 'string id', 'old string id', 'data', 'pageable resource'): return True
            if tname == 'struct' and self.needs_chunks(defn): return True
            if tname == 'array' and self.needs_chunks(defn[0]): return True
        return False

    # ---- pageable resources (tag resource groups' animation data): the resource's root struct as resview reads one
    # (blocks ('block', part, list), data ('data', part, bytes); data in the required segment, blocks in the definition)
    def resource_tree(self, handle, key):
        owner, elem = self.res_all[handle & 0xffffff]
        self.cur = (None, None, owner)
        cnt, addr = self.emit_block(key, [elem])
        return self.read_resource_struct(key, addr)

    def read_resource_struct(self, key, o):
        out = {}
        for name, fo, sz, kind, info in self.L.structs[key]['fields']:
            a = o + fo
            if kind == 'block':
                cnt, addr, _ = struct.unpack_from('<III', self.m, a)
                if isinstance(info, tuple):
                    ek, einfo = info
                    es = {'sid': 4, 'ref': 16}.get(ek) or struct.calcsize(caches.PRIMFMT.get(einfo) or caches.RAWFMT[einfo])
                    out[name] = ('block', 1, [self.read_value(ek, einfo, es, addr + k * es) for k in range(cnt)])
                else:
                    es = self.L.structs[info]['size']
                    out[name] = ('block', 1, [self.read_resource_struct(info, addr + k * es) for k in range(cnt)])
            elif kind == 'data':
                out[name] = ('data', 2, self.read_value(kind, info, sz, a))
            elif kind == 'struct':
                out[name] = self.read_resource_struct(info, a)
            else:
                out[name] = self.read_value(kind, info, sz, a)
        return out
