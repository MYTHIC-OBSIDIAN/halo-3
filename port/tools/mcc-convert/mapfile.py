"""Write an Xbox 360 Halo 3 cache file (version 11, big-endian) from tag trees, string ids, tag names, resource pages
and locale data.

The layout follows the retail maps (sidewinder.map): a 0x3000-byte header; the debug section (string id indices,
string id data, tag name data, tag name indices, each 0x1000-aligned); the resource section (pages); the tag section
(loaded at tag_memory_base, ending at 0xBFC00000); the locale section.
"""
import struct, sys, time
sys.path.insert(0, '/home/claude/mcc/conv')
from caches import index_to_sid, sid_to_index, H3_SETS
from writer import TagHeap

TAG_MEMORY_END = 0xBFC00000
MARKER = b'MCC->360 CONVERTED MAP (UNSIGNED)'   # in signature[]: port/probe/tu/blamlibxbox/cache_files.cpp accepts it


def align(n, a):
    return (n + a - 1) & ~(a - 1)


class SidTable:
    """The donor map's string ids, then the strings the new map adds."""
    def __init__(self, base_strings, sidp=None):
        self.sidp = sidp or (H3_SETS, 0x4B7, 16, 8)
        self.strings = list(base_strings)
        self.index = {}
        for i, s in enumerate(self.strings):
            self.index.setdefault(s, i)

    def value(self, s):
        if not s: return 0
        i = self.index.get(s)
        if i is None:
            i = len(self.strings); self.strings.append(s); self.index[s] = i
        sets, smin, ib, sb = self.sidp
        return index_to_sid(i, sets, smin, ib)

    def blobs(self):
        idx, buf = bytearray(), bytearray()
        for s in self.strings:
            idx += struct.pack('>i', len(buf))
            buf += s.encode('latin-1') + b'\0'
        return bytes(idx), bytes(buf)


# where the retail maps put each tag group (range index); everything else goes to range 5. Ranges 1 and 5 are made
# read-only once the map is loaded (scenario_tags_load_internal); the game writes to the zone tag's DefinitionData
# (resource fixups) and to the sound gestalt's permutation chunks, pitch ranges, promotions and runtime flags, which
# the retail maps keep in range 2 while the tags themselves are in range 1. The converter keeps whole tags together,
# so zone and ugh! go to range 2 (writing the zone's definition data in range 1 crashed the map load).
# Range 5 is read-only after load too, so every tag group whose blocks the game writes at load (the retail maps keep
# those blocks in range 3: script expressions and strings, mopp codes, BSP clusters and physics, shader microcode,
# havok shapes, sound classes, atmosphere settings) goes wholly to range 3, which stays writable.
WRITABLE_GROUPS = ('scnr', 'sbsp', 'sLdT', 'pixl', 'vtsh', 'glps', 'glvs', 'sddt', 'skya', 'sncl', 'vehi', 'bipd')
RANGE_OF_GROUP = {'play': 0, 'ugh!': 2, 'zone': 2, 'snd!': 1, 'matg': 2, 'phmo': 3, 'weap': 3, 'eqip': 3,
                  'vehi': 3, 'bipd': 3, 'proj': 3, 'scen': 3, 'bloc': 3, 'mach': 3, 'ctrl': 3, 'term': 3, 'crea': 3,
                  'gint': 3, 'efsc': 3, 'ssce': 3}
RANGE_OF_GROUP.update({g: 3 for g in WRITABLE_GROUPS})


def cached_map_checksum(parts):
    """s_cache_file_header.cached_map_checksum (0x2c4): what cache_files_windows.cpp checks when it copies a map to a
    cache slot: every 64-bit word after the header XORed (big-endian), its halves XORed together"""
    import numpy as np
    x = 0
    parts = list(parts)
    for k, b in enumerate(parts):
        n = len(b) // 8
        assert k == len(parts) - 1 or len(b) % 8 == 0
        if n: x ^= int(np.bitwise_xor.reduce(np.frombuffer(bytes(b[:n * 8]) if not isinstance(b, (bytes, bytearray)) else b, dtype='>u8', count=n)))
    return ((x >> 32) ^ x) & 0xffffffff


class MapWriter:
    def __init__(self, donor):
        """donor: a 360 Cache whose header, group table and string ids start the new map."""
        self.donor = donor
        self.sids = SidTable(donor.all_sids(), donor.sidp)
        self.groups = donor.groups                      # [[group, parent, grandparent]] in the donor's order
        self.group_index = {g[0]: k for k, g in enumerate(self.groups)}
        self.tags = []                                  # [group, name, tree]
        self.tag_index = {}
        self.pages = bytearray()                        # resource section
        self.locale = b''
        self.locale_fixups = None

    def add_tag(self, group, name, tree):
        key = (group, name)
        if key in self.tag_index:
            self.tags[self.tag_index[key]][2] = tree
            return self.tag_index[key]
        self.tag_index[key] = len(self.tags)
        self.tags.append([group, name, tree])
        return self.tag_index[key]

    def datum(self, i):
        return (((0xE175 + i) & 0xffff) << 16) | i

    def ref_datum(self, ref):
        i = self.tag_index.get(ref)
        return 0xffffffff if i is None else self.datum(i)

    def add_page(self, data, alignment=0x1000):
        off = align(len(self.pages), alignment)
        self.pages.extend(b'\0' * (off - len(self.pages)))
        self.pages.extend(data)
        return off

    def write(self, path, header_patch=None, map_name=None, scenario_path=None):
        n = len(self.tags)
        # ---- tag section, laid out from address 0 and moved to tag_memory_base at the end
        heap = TagHeap(0, self.ref_datum, self.sids.value)
        heap.pointer_slots = []
        by_range = [[] for _ in range(6)]
        for i in range(n):
            by_range[RANGE_OF_GROUP.get(self.tags[i][0], 5)].append(i)
        addrs = [0] * n
        starts = []
        tags_header_off = None
        for r in range(6):
            heap.alloc(0, 0x10000)
            starts.append(len(heap.buf))
            if r == 1:
                tags_header_off = self.write_tables_placeholder(heap, n)
            for i in by_range[r]:
                g, name, tree = self.tags[i]
                addrs[i] = heap.write_tag(g, tree)
                self.tags[i] = [g, name, None]     # written: its tree let go (Waterfall's write ran out of memory)
                del tree
        heap.alloc(0, 0x10000)
        total = len(heap.buf)
        base = TAG_MEMORY_END - total
        ends = starts[1:] + [total]
        ranges = [(base + s0, e - s0) for s0, e in zip(starts, ends)]
        self.relocate(heap, base)
        self.fill_tables(heap, tags_header_off, base, addrs)
        tags = heap.buf                   # no copies of the tag and page sections (Waterfall's write ran out of memory)

        # ---- debug section
        sid_idx, sid_buf = self.sids.blobs()
        name_buf, name_idx = bytearray(), bytearray()
        for g, name, tree in self.tags:
            name_idx += struct.pack('>i', len(name_buf))
            name_buf += name.encode('latin-1') + b'\0'
        debug = bytearray()
        parts = {}
        for key, blob in (('sid_idx', sid_idx), ('sid_buf', sid_buf), ('name_buf', bytes(name_buf)),
                          ('name_idx', bytes(name_idx))):
            parts[key] = len(debug)
            debug += blob
            debug += b'\0' * (align(len(debug), 0x1000) - len(debug))

        # ---- file
        hdr = bytearray(self.donor.m[:0x3000])
        debug_off = 0x3000
        res_off = debug_off + len(debug)
        self.pages.extend(b'\0' * (align(len(self.pages), 0x1000) - len(self.pages)))
        pages = self.pages
        tags_off = res_off + len(pages)
        locale = self.locale + b'\0' * (align(len(self.locale), 0x1000) - len(self.locale))
        locale_off = tags_off + len(tags)
        size = locale_off + len(locale)
        # section addresses: the debug section at the donor's address scheme (address + offset = file offset)
        sec_addr = [0x10000000, 0, 0x20000000, 0x30000000]
        sec_file = [debug_off, res_off, tags_off, locale_off]
        sec_size = [len(debug), len(pages), len(tags), len(locale)]
        P = lambda o, v: struct.pack_into('>I', hdr, o, v & 0xffffffff)
        P(0x08, size)
        P(0x10, base + tags_header_off)
        P(0x14, sec_addr[2])
        P(0x18, total)
        P(0x158, len(self.sids.strings)); P(0x15c, len(sid_buf))
        P(0x160, sec_addr[0] + parts['sid_idx']); P(0x164, sec_addr[0] + parts['sid_buf'])
        P(0x2b4, n); P(0x2b8, sec_addr[0] + parts['name_buf']); P(0x2bc, len(name_buf))
        P(0x2c0, sec_addr[0] + parts['name_idx'])
        P(0x2e8, base)
        for k, (s, z) in enumerate(ranges):
            P(0x2f0 + 8 * k, s); P(0x2f4 + 8 * k, z)
        for k in range(4):
            P(0x46c + 4 * k, sec_file[k] - sec_addr[k])
            P(0x47c + 8 * k, sec_addr[k]); P(0x480 + 8 * k, sec_size[k])
        if map_name is not None:
            hdr[0x18c:0x1ac] = map_name.encode('latin-1')[:31].ljust(32, b'\0')
        if scenario_path is not None:
            hdr[0x1b0:0x2b0] = scenario_path.encode('latin-1')[:255].ljust(256, b'\0')
        # unsigned: no digest, no signature; the marker tells the PC build to accept it
        hdr[0x330:0x36c] = b'\0' * 60                          # digest hashes
        hdr[0x36c:0x46c] = MARKER.ljust(256, b'\0')            # signature
        if header_patch: header_patch(hdr)
        # the build time (FILETIME, low word first): the game keeps a copied map in its cache slot while the source's
        # header timestamp is the same, so every conversion needs its own (the donor's made old copies stay in use)
        ft = int((time.time() + 11644473600) * 10000000)
        hdr[0x16c:0x174] = struct.pack('>II', ft & 0xffffffff, ft >> 32)
        hdr[0x2c4:0x2c8] = struct.pack('>I', cached_map_checksum((debug, pages, tags, locale)))
        with open(path, 'wb') as f:
            f.write(hdr); f.write(debug); f.write(pages); f.write(tags); f.write(locale)
        return {'size': size, 'tags': total, 'base': base, 'ranges': ranges, 'missing_fields': heap.missing_fields}

    # tags header + groups + instances + global tags, at the start of range 1
    def write_tables_placeholder(self, heap, n):
        off = heap.alloc(0x28, 16)
        self.groups_off = heap.alloc(16 * len(self.groups), 16)
        self.inst_off = heap.alloc(8 * n, 16)
        self.globals_list = [k for k, (g, name, t) in enumerate(self.tags) if g in ('draw', 'play', 'ugh!', 'zone', 'scnr', 'matg')]
        self.globals_off = heap.alloc(8 * len(self.globals_list), 16)
        return off

    def fill_tables(self, heap, off, base, addrs):
        b = heap.buf
        n = len(self.tags)
        struct.pack_into('>10I', b, off, len(self.groups), base + self.groups_off, n, base + self.inst_off,
                         len(self.globals_list), base + self.globals_off, 0, base + self.globals_off, 0, 0x74616773)
        for k, codes in enumerate(self.groups):
            raw = b''.join(c.encode('latin-1') for c in codes)
            b[self.groups_off + 16 * k:self.groups_off + 16 * k + 12] = raw
        # group name string ids (+12) as the donor has them
        d = self.donor
        th = d.va(struct.unpack_from('>I', d.m, 0x10)[0])
        gva = struct.unpack_from('>I', d.m, th + 4)[0]
        go = d.va(gva)
        for k in range(len(self.groups)):
            b[self.groups_off + 16 * k + 12:self.groups_off + 16 * k + 16] = d.m[go + 16 * k + 12:go + 16 * k + 16]
        for i, (g, name, tree) in enumerate(self.tags):
            struct.pack_into('>hHI', b, self.inst_off + 8 * i, self.group_index[g], (0xE175 + i) & 0xffff, addrs[i] + base)
        for k, i in enumerate(self.globals_list):
            b[self.globals_off + 8 * k:self.globals_off + 8 * k + 4] = self.tags[i][0].encode('latin-1')
            struct.pack_into('>I', b, self.globals_off + 8 * k + 4, self.datum(i))

    def relocate(self, heap, base):
        for slot in heap.pointer_slots:
            v = struct.unpack_from('>I', heap.buf, slot)[0]
            struct.pack_into('>I', heap.buf, slot, v + base)
