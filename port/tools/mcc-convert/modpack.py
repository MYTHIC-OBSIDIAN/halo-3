"""Unpacks an ElDewrito mod package (.pak: TagTool ModPackage, "!dom" in the file, v4) for the converter's MCC_HO_PAK:
modpack.py <package.pak> <out folder> writes tags_<n>.dat (each tag cache), names_<n>.json (its tag names: index ->
name, the base tags.dat's names included), resources.dat (the package's resource cache) and section_6.bin /
section_7.bin (fonts, string ids). Sections: Metadata, Tags, TagNames, Resources, MapFiles, CampaignFiles, Fonts,
StringIds, Locales, Files (TagTool Cache/ModPackage.cs)."""
import json, os, struct, sys

SECTIONS = ['Metadata', 'Tags', 'TagNames', 'Resources', 'MapFiles', 'CampaignFiles', 'Fonts', 'StringIds', 'Locales',
            'Files']


def unpack(path, out):
    os.makedirs(out, exist_ok=True)
    d = open(path, 'rb').read()
    sig, vmaj, vmin, fsize = struct.unpack_from('<4shhI', d, 0)
    if sig != b'!dom': raise ValueError('%s: not a mod package' % path)
    _, _, sec_count, sec_off = struct.unpack_from('<iiiI', d, 0x20)
    secs = [struct.unpack_from('<II', d, sec_off + 8 * i) for i in range(sec_count)]
    for i, (sz, off) in enumerate(secs):
        print(i, SECTIONS[i] if i < len(SECTIONS) else i, hex(off), sz)
    sz, off = secs[0]
    if sz:
        m = d[off:off + sz]
        print('package', m[4:4 + 64].decode('utf-16-le').split('\0')[0], 'by', m[68:100].split(b'\0')[0].decode('latin-1'))
    sz, off = secs[1]
    count, table = struct.unpack_from('<iI', d, off)
    for i in range(count):
        s, o = struct.unpack_from('<II', d, off + table + 0x28 * i)
        open(os.path.join(out, 'tags_%d.dat' % i), 'wb').write(d[off + o:off + o + s])
    sz, off = secs[2]
    count, table = struct.unpack_from('<iI', d, off)
    for i in range(count):
        s, o = struct.unpack_from('<II', d, off + table + 8 * i)
        n, entries = struct.unpack_from('<iI', d, off + o)
        names = {}
        for j in range(n):
            e = off + entries + 0x104 * j
            names[struct.unpack_from('<i', d, e)[0]] = d[e + 4:e + 0x104].split(b'\0')[0].decode('latin-1')
        json.dump(names, open(os.path.join(out, 'names_%d.json' % i), 'w'))
    sz, off = secs[3]
    if sz: open(os.path.join(out, 'resources.dat'), 'wb').write(d[off:off + sz])
    for k in (6, 7):
        sz, off = secs[k]
        if sz: open(os.path.join(out, 'section_%d.bin' % k), 'wb').write(d[off:off + sz])


if __name__ == '__main__':
    unpack(sys.argv[1], sys.argv[2])
