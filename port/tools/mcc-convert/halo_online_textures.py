"""Halo Online textures for the MCC converter: the textures no MCC map has pixels for, taken from an ElDewrito
(Halo Online) maps folder.

    python3 halo_online_textures.py <Halo Online maps folder> [out folder]

needs tags.dat, textures.dat and textures_b.dat; writes <out>/<tag path>.bin (all levels, MCC byte layout) and
<out>/manifest.json, which convert.py (halo_online_bitmap) and texbudget.py read from /home/claude/mcc/overrides_ho.
The Halo Online tag for each texture was found by its decal name or shader and checked by eye.

Read-only parser for Halo Online (ElDewrito) tags.dat / string_ids.dat / textures*.dat.
Format reference: TagTool C# source (read as text only)."""
import struct, os
import lz4.block

BASE = 0x40000000


class StringIds:
    def __init__(self, path):
        d = open(path, 'rb').read()
        n, size = struct.unpack_from('<ii', d, 0)
        offs = struct.unpack_from('<%di' % n, d, 8)
        data = d[8 + 4 * n:]
        self.strings = []
        for o in offs:
            if o < 0 or o >= size:
                self.strings.append(None)
                continue
            e = data.index(b'\0', o)
            self.strings.append(data[o:e].decode('ascii', 'replace'))
        # MS23 resolver (HaloOnlineED): sets
        self.set_offsets = [0x90F, 0x1, 0x685, 0x720, 0x7C4, 0x778, 0x7D4, 0x8EA, 0x902]

    def index(self, sid):
        if sid == 0xffffffff:
            return 0
        if sid >> 31:
            return sid & 0x7fffffff
        st = (sid >> 16) & 0xf
        ix = sid & 0xffff
        if st == 0 and (ix < 0x1 or ix > 0xF1E):
            return ix
        if st >= len(self.set_offsets):
            return -1
        if st == 0:
            ix -= 0x1
        return ix + self.set_offsets[st]

    def get(self, sid):
        i = self.index(sid)
        if 0 <= i < len(self.strings):
            return self.strings[i]
        return None


class Tag:
    pass


class TagsDat:
    def __init__(self, path):
        self.f = open(path, 'rb')
        h = self.f.read(0x20)
        _, tbl, count, _, ctime, _, _ = struct.unpack('<iIiiqii', h)
        self.f.seek(tbl)
        offs = struct.unpack('<%dI' % count, self.f.read(4 * count))
        self.tags = []
        for i, o in enumerate(offs):
            if o == 0:
                self.tags.append(None)
                continue
            self.f.seek(o)
            hd = self.f.read(0x24)
            cks, total, nd, nf, nr, nt, defoff, g, pg, gpg, gid = struct.unpack('<IIHHHHI4s4s4sI', hd)
            t = Tag()
            t.index = i
            t.offset = o
            t.size = total
            t.group = g[::-1].decode('latin1')
            t.defoff = defoff
            rest = self.f.read(4 * (nd + nf + nr + nt))
            vals = struct.unpack('<%dI' % (nd + nf + nr + nt), rest)
            t.deps = [v for v in vals[:nd]]
            t.res_fixups = [v - BASE for v in vals[nd + nf:nd + nf + nr]]
            self.tags.append(t)
        self._cache = {}

    def data(self, t):
        if t.index not in self._cache:
            self.f.seek(t.offset)
            self._cache[t.index] = self.f.read(t.size)
            if len(self._cache) > 64:
                self._cache.pop(next(iter(self._cache)))
        return self._cache[t.index]

    def of(self, group):
        return [t for t in self.tags if t and t.group == group]


def block(d, off):
    n, ptr = struct.unpack_from('<iI', d, off)
    return n, (ptr - BASE if n else 0)


IMAGE = 0x30


def bitmap(tags, t):
    d = tags.data(t)
    m = t.defoff
    usage, flags, spacing, bump, fade = struct.unpack_from('<iHhff', d, m)
    curve, maxmip, maxres, atlas, force = struct.unpack_from('<BBhhh', d, m + 0x10)
    n, p = block(d, m + 0x70)
    images = []
    for k in range(n):
        o = p + k * IMAGE
        sig, w, h, depth, xflags, typ, fmt, iflags, rx, ry, mips, crv, ii, iti, dataoff, datasize = \
            struct.unpack_from('<4shhbBhhHhhbBBBii', d, o)
        images.append(dict(w=w, h=h, depth=depth, type=typ, fmt=fmt, flags=iflags, mips=mips, curve=crv))
    n2, p2 = block(d, m + 0x9C)
    hw = []
    for k in range(n2):
        ptr, = struct.unpack_from('<I', d, p2 + k * 8)
        if ptr == 0:
            hw.append(None)
            continue
        o = ptr - BASE
        salt, pflags, codec, index, csize, usize, crc = struct.unpack_from('<hbbiIIi', d, o)
        hw.append(dict(flags=pflags & 0xff, codec=codec, index=index, csize=csize, usize=usize, ptr_off=o))
    return dict(usage=usage, bump=bump, fade=fade, curve=curve, maxres=maxres, atlas=atlas, force=force,
                images=images, hw=hw)


class ResCache:
    def __init__(self, path):
        self.f = open(path, 'rb')
        _, tbl, count, *_ = struct.unpack('<iIiiqii', self.f.read(0x20))
        self.f.seek(tbl)
        self.offs = list(struct.unpack('<%dI' % count, self.f.read(4 * count)))
        valid = sorted(o for o in self.offs if o != 0xffffffff)
        self.end = {}
        for a, b in zip(valid, valid[1:] + [tbl]):
            self.end[a] = b

    def read(self, index, usize):
        o = self.offs[index]
        if o == 0xffffffff:
            return None
        self.f.seek(o)
        raw = self.f.read(self.end[o] - o)
        out = bytearray()
        p = 0
        while len(out) < usize and p + 8 <= len(raw):
            dsz, csz = struct.unpack_from('<ii', raw, p)
            p += 8
            out += lz4.block.decompress(raw[p:p + csz], uncompressed_size=dsz)
            p += csz
        return bytes(out[:usize])


def bitmaps(tags):
    return {t.index: bitmap(tags, t) for t in tags.of('bitm')}


PICK = {
 'levels\\multi\\s3d_edge\\bitmaps\\fr_floor_metal_01': 18113,
 'levels\\multi\\s3d_edge\\bitmaps\\fr_floor_metal_01_zbump': 18114,
 'levels\\multi\\s3d_edge\\bitmaps\\fr_floor_metal_01_control': 18115,
 'levels\\multi\\s3d_edge\\bitmaps\\fr_arch_01': 18034,
 'levels\\multi\\s3d_edge\\bitmaps\\fr_arch_01_zbump': 18035,
 'levels\\multi\\s3d_edge\\bitmaps\\fr_arch_02': 18043,
 'levels\\multi\\s3d_edge\\bitmaps\\fr_arch_02_zbump': 18044,
 'levels\\multi\\s3d_edge\\bitmaps\\fr_floor_01': 18027,
 'levels\\multi\\s3d_edge\\bitmaps\\fr_floor_01_zbump': 18028,
 'levels\\multi\\s3d_turf\\decals\\decal_painted_variety_0_diffuse': 17839,
 'levels\\multi\\s3d_turf\\decals\\decal_painted_variety_8_diffuse': 17855,
 'levels\\multi\\s3d_turf\\decals\\decal_painted_variety_9_diffuse': 17857,
 'levels\\multi\\s3d_reactor\\decals\\decal_painted_variety_3_blue': 17924,
 'levels\\multi\\s3d_reactor\\decals\\decal_painted_variety_3_red': 17926,
 'levels\\multi\\s3d_avalanche\\decals\\decal_line_orange_big_01': 17880,
 'levels\\multi\\s3d_avalanche\\decals\\decal_line_red_big_01': 17876,
 'levels\\multi\\s3d_avalanche\\decals\\cracked_ground_01': 17897,
 'levels\\multi\\s3d_avalanche\\decals\\cracked_ground_01_zbump': 17898,
 'levels\\multi\\s3d_reactor\\decals\\reactor_ground_wet_decal': 18198,
 'levels\\multi\\s3d_reactor\\decals\\reactor_ground_wet_decal_zbump': 18199,
 'levels\\solo\\010_jungle\\decals\\water_control': 18995,
}

BLOCK = {14: 8, 15: 16, 16: 16, 33: 16}


def level_size(fmt, w, h):
    if fmt in BLOCK: return max(1, (w + 3) // 4) * max(1, (h + 3) // 4) * BLOCK[fmt]
    if fmt == 11: return w * h * 4
    raise ValueError(fmt)


def main():
    import sys, json
    src = sys.argv[1]
    out_dir = sys.argv[2] if len(sys.argv) > 2 else '/home/claude/mcc/overrides_ho'
    tags = TagsDat(os.path.join(src, 'tags.dat'))
    caches = {4: ResCache(os.path.join(src, 'textures.dat')), 8: ResCache(os.path.join(src, 'textures_b.dat'))}
    manifest = {}
    for name, hi in PICK.items():
        b = bitmap(tags, tags.tags[hi])
        im, hw = b['images'][0], b['hw'][0]
        w, h, fmt = im['w'], im['h'], im['fmt']
        data = bytearray(caches[hw['flags'] & 0x7e].read(hw['index'], hw['usize']))
        total, levels = 0, 0
        while total < len(data):
            total += level_size(fmt, max(1, w >> levels), max(1, h >> levels)); levels += 1
        assert total == len(data), (name, total, len(data))
        if fmt == 33:
            # Halo Online's ATI2 (unsigned, Y block first) -> MCC's signed BC5 (X block first)
            for o in range(0, len(data), 16):
                a, c = data[o:o + 8], data[o + 8:o + 16]
                data[o:o + 8], data[o + 8:o + 16] = c, a
                for j in (0, 1, 8, 9): data[o + j] ^= 0x80
        path = os.path.join(out_dir, *name.split('\\')) + '.bin'
        os.makedirs(os.path.dirname(path), exist_ok=True)
        open(path, 'wb').write(data)
        manifest[name] = dict(w=w, h=h, fmt=fmt, levels=levels, ho_index=hi)
        print(name, w, h, fmt, levels, len(data))
    json.dump(manifest, open(os.path.join(out_dir, 'manifest.json'), 'w'), indent=1)


if __name__ == '__main__':
    main()
