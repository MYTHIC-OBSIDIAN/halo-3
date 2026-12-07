"""Halo Online (ElDewrito) resources: a tag's pageable resource (its page and definition, read from the tag's data) and
the resource's bytes, from a resource cache (resources.dat, or a mod package's resources section) of LZ4 chunks
(TagTool Cache/HaloOnline/ResourceCacheHaloOnline.cs, Common/PageableResource.cs, Cache/Resources/ResourcePage.cs,
ResourceData.cs)."""
import struct

BASE = 0x40000000
IN_RESOURCES, IN_TEXTURES, IN_TEXTURES_B, IN_AUDIO, IN_RESOURCES_B, IN_MODS = 2, 4, 8, 0x10, 0x20, 0x40


def lz4_block(src, size):
    """an LZ4 block, decompressed to `size` bytes"""
    out = bytearray()
    i, n = 0, len(src)
    while i < n:
        token = src[i]; i += 1
        lit = token >> 4
        if lit == 15:
            while True:
                b = src[i]; i += 1; lit += b
                if b != 255: break
        out += src[i:i + lit]; i += lit
        if i >= n: break
        off = src[i] | src[i + 1] << 8; i += 2
        ml = token & 15
        if ml == 15:
            while True:
                b = src[i]; i += 1; ml += b
                if b != 255: break
        ml += 4
        start = len(out) - off
        if off >= ml:
            out += out[start:start + ml]
        else:
            for k in range(ml): out.append(out[start + k])
    if len(out) != size: raise ValueError('LZ4 block: %d bytes, expected %d' % (len(out), size))
    return bytes(out)


class ResourceCache:
    """a Halo Online resource cache: header 0x20 (unused, table offset, count, ...), the table of resource offsets"""
    def __init__(self, path):
        self.d = open(path, 'rb').read()
        _, self.table, self.count = struct.unpack_from('<iIi', self.d, 0)
        offs = list(struct.unpack_from('<%dI' % self.count, self.d, self.table))
        valid = sorted(set(o for o in offs if o != 0xffffffff))
        ends = {o: (valid[k + 1] if k + 1 < len(valid) else self.table) for k, o in enumerate(valid)}
        self.entries = [(o, ends[o] - o) if o != 0xffffffff else None for o in offs]

    def get(self, index, size):
        """resource `index`, decompressed (`size` bytes)"""
        e = self.entries[index] if 0 <= index < self.count else None
        if e is None: return None
        o, n = e
        out, p, end = bytearray(), o, o + n
        while p < end and len(out) < size:
            dsize, csize = struct.unpack_from('<II', self.d, p); p += 8
            out += lz4_block(self.d[p:p + csize], dsize); p += csize
        return bytes(out[:size])


def pageable(tagdata, pointer):
    """the pageable resource at `pointer` (BASE + offset) in a tag's data: (page dict, data dict)"""
    o = pointer - BASE
    salt, flags, codec, index, csize, usize, crc = struct.unpack_from('<hBbiIIi', tagdata, o)
    page = {'Flags': flags, 'Codec': codec, 'Index': index, 'CompressedSize': csize, 'UncompressedSize': usize}
    r = o + 0x24
    rtype, rflags = struct.unpack_from('<bB', tagdata, r + 0x12)
    dsize = struct.unpack_from('<i', tagdata, r + 0x14)[0]
    daddr = struct.unpack_from('<I', tagdata, r + 0x14 + 0x0c)[0]
    defaddr = struct.unpack_from('<I', tagdata, r + 0x28)[0]
    fix_n, fix_a = struct.unpack_from('<iI', tagdata, r + 0x2c)
    int_n, int_a = struct.unpack_from('<iI', tagdata, r + 0x38)
    definition = tagdata[daddr - BASE:daddr - BASE + dsize] if dsize and daddr else b''
    fixups = [struct.unpack_from('<II', tagdata, fix_a - BASE + 8 * k) for k in range(fix_n)] if fix_n else []
    interops = [struct.unpack_from('<II', tagdata, int_a - BASE + 8 * k) for k in range(int_n)] if int_n else []
    return page, {'Type': rtype, 'Flags': rflags, 'Definition': definition, 'DefinitionAddress': defaddr,
                  'Fixups': fixups, 'Interops': interops}


def location(page):
    f = page['Flags']
    for bit, name in ((IN_MODS, 'mods'), (IN_RESOURCES, 'resources'), (IN_TEXTURES, 'textures'),
                      (IN_TEXTURES_B, 'textures_b'), (IN_AUDIO, 'audio'), (IN_RESOURCES_B, 'resources_b')):
        if f & bit: return name
    return None


def geometry_buffers(page_data, definition):
    """the vertex and index buffers of a render geometry resource: ([(count, format, stride, bytes)],
    [(format, bytes)]), from its definition (data['Definition'], fixups applied) and the resource's bytes"""
    D = bytearray(definition['Definition'])
    for off, val in definition['Fixups']:
        struct.pack_into('<I', D, off, val)
    root = definition['DefinitionAddress'] - 0x20000000
    def block(o):
        n, a = struct.unpack_from('<iI', D, o)
        return n, (a - 0x20000000 if n else 0)
    def data_ref(o):
        size = struct.unpack_from('<i', D, o)[0]
        addr = struct.unpack_from('<I', D, o + 12)[0]
        return page_data[addr - BASE:addr - BASE + size]
    vbs, ibs = [], []
    n, a = block(root + 24)
    for k in range(n):
        p = struct.unpack_from('<I', D, a + 12 * k)[0] - 0x20000000
        count, fmt, size = struct.unpack_from('<ihh', D, p)
        vbs.append((count, fmt, size, data_ref(p + 8)))
    n, a = block(root + 36)
    for k in range(n):
        p = struct.unpack_from('<I', D, a + 12 * k)[0] - 0x20000000
        fmt = struct.unpack_from('<i', D, p)[0]
        ibs.append((fmt, data_ref(p + 4)))
    return vbs, ibs


class ExtractCache:
    """resources copied out of Halo Online's own caches by extract_ho_resources.ps1 (ho_resources_extract.bin:
    "HOEX", count, then per resource: file id (0 resources, 1 textures, 2 textures_b, 3 resources_b), index, size,
    its chunks as the cache holds them)"""
    FILES = ('resources', 'textures', 'textures_b', 'resources_b')

    def __init__(self, path):
        self.d = open(path, 'rb').read()
        if self.d[:4] != b'HOEX': raise ValueError('%s: not a Halo Online resource extract' % path)
        n = struct.unpack_from('<i', self.d, 4)[0]
        self.entries, p = {}, 8
        for _ in range(n):
            f, index, size = struct.unpack_from('<Bii', self.d, p); p += 9
            if size: self.entries[(self.FILES[f], index)] = (p, size)
            p += size

    def has(self, location, index):
        return (location, index) in self.entries

    def get(self, location, index, size):
        e = self.entries.get((location, index))
        if e is None: return None
        o, n = e
        out, p, end = bytearray(), o, o + n
        while p < end and len(out) < size:
            dsize, csize = struct.unpack_from('<II', self.d, p); p += 8
            out += lz4_block(self.d[p:p + csize], dsize); p += csize
        return bytes(out[:size])


class Sources:
    """a page's bytes from where they are: the mod package's resources ('mods') or the extract (Halo Online's own)"""
    def __init__(self, pak=None, extract=None):
        self.pak, self.extract = pak, extract

    def has(self, page):
        loc = location(page)
        if loc == 'mods': return self.pak is not None and 0 <= page['Index'] < self.pak.count \
            and self.pak.entries[page['Index']] is not None
        return self.extract is not None and self.extract.has(loc, page['Index'])

    def get(self, page):
        loc = location(page)
        if loc == 'mods':
            return self.pak.get(page['Index'], page['UncompressedSize']) if self.pak is not None else None
        return self.extract.get(loc, page['Index'], page['UncompressedSize']) if self.extract is not None else None
