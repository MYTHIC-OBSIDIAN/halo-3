"""Builds the HD Assets pack (hd_assets.pack) the game reads for the HD Assets setting: high-resolution textures for
the weapons and vehicles, made from a texture pack's source images and laid out as Halo 3's own bitmaps are on the
Xbox 360, so the game draws them in place of its own (port/probe/extra/hd_assets.cpp).

    python3 -I build_pack.py <texture pack folder> <out.pack>

The texture pack folder holds the pack's source images under .../data/gg18/<tag path>.tif (or .tiff). MAP names the
Halo 3 bitmap each one replaces; a Halo 3 name differs from the pack's (the pack follows the Halo 3 Editing Kit's
names: assault_rifle_diffuse for assault_rifle, assault_rifle_zbump for assault_rifle_bump, ...). Colour maps become
DXT5 with the retail bitmap's colour curve; normal maps biased DXN (as the retail bump maps). Every level of a full mip
chain is kept; level 0 apart from the mips, as the 360 keeps a large texture's. Where the pack's normal map leaves out
fine detail the retail one has (the Banshee canopy's honeycomb), retail_detail.py adds it back from the retail map.

Needs the mcc-convert tools (texconv: the port's Xenos layout code, built as a library) and the retail maps
(h3maps/) to read each replaced bitmap's format. The pack holds the texture pack's art: keep it out of the
repository (the Windows build stages it from build-pc/hd/hd_assets.pack).

Pack layout (little-endian): 'H3HD', version 1, entry count, 0; then the entries, 192 bytes each: the Halo 3 tag name
(160 bytes, NUL-padded), D3DFORMAT (untiled, no byte swap), width, height (u16), levels (u8), 3 spare bytes, the
mips' size and level 0's size (u32), the offset of the mips (u64; level 0 follows them, 4 KB aligned), 4 spare bytes.
"""
import sys, os, glob, io, struct
sys.path.insert(0, '/home/claude/mcc/conv'); sys.path.insert(0, '/home/claude/mcc/tt')
import numpy as np
from PIL import Image
import texconv
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import retail_detail

W = 'objects\\weapons\\'
V = 'objects\\vehicles\\'


def weapon(folder, base):
    path = W + folder.replace('/', '\\') + '\\bitmaps\\' + base
    return {'objects/weapons/%s/bitmaps/%s_diffuse' % (folder, base): path,
            'objects/weapons/%s/bitmaps/%s_zbump' % (folder, base): path + '_bump'}


MAP = {}
for _folder, _base in [('pistol/magnum', 'magnum'), ('pistol/needler', 'needler'), ('pistol/plasma_pistol', 'plasma_pistol'),
                       ('rifle/assault_rifle', 'assault_rifle'), ('rifle/battle_rifle', 'battle_rifle'),
                       ('rifle/covenant_carbine', 'covenant_carbine'), ('rifle/plasma_rifle', 'plasma_rifle'),
                       ('rifle/shotgun', 'shotgun'), ('rifle/smg', 'smg'), ('rifle/sniper_rifle', 'sniper_rifle'),
                       ('support_high/flak_cannon', 'flak_cannon'), ('support_high/rocket_launcher', 'rocket_launcher')]:
    MAP.update(weapon(_folder, _base))
_B = 'objects/vehicles/'
MAP.update({
    'objects/weapons/rifle/shotgun/bitmaps/shotgun_shell_eject_diffuse': W + 'rifle\\shotgun\\bitmaps\\shell_eject',
    'objects/weapons/rifle/shotgun/bitmaps/shotgun_shell_eject_zbump': W + 'rifle\\shotgun\\bitmaps\\shell_eject_bump',
    'objects/weapons/turret/flamethrower/bitmaps/flamethrower_diffuse': W + 'turret\\flamethrower\\bitmaps\\flamethrower_diffuse',
    'objects/weapons/turret/flamethrower/bitmaps/flamethrower_zbump': W + 'turret\\flamethrower\\bitmaps\\flamethrower_bump',
    _B + 'banshee/bitmaps/banshee_diffuse': V + 'banshee\\bitmaps\\banshee',
    _B + 'banshee/bitmaps/banshee_zbump': V + 'banshee\\bitmaps\\banshee_bump',
    _B + 'ghost/bitmaps/ghost_diffuse': V + 'ghost\\bitmaps\\ghost',
    _B + 'ghost/bitmaps/ghost_zbump': V + 'ghost\\bitmaps\\ghost_bump',
    _B + 'hornet/bitmaps/hornet_diffuse': V + 'hornet\\bitmaps\\hornet',
    _B + 'hornet/bitmaps/hornet_zbump': V + 'hornet\\bitmaps\\hornet_bump',
    _B + 'hornet/bitmaps/hornet_snow_diffuse': V + 'hornet\\bitmaps\\hornet_snow',
    _B + 'hornet/bitmaps/hornet_damage_diffuse': V + 'hornet\\bitmaps\\hornet_damage',
    _B + 'hornet/bitmaps/hornet_damage_snow_diffuse': V + 'hornet\\bitmaps\\hornet_damage_snow',
    _B + 'mongoose/bitmaps/mongoose_diffuse': V + 'mongoose\\bitmaps\\mongoose',
    _B + 'mongoose/bitmaps/mongoose_zbump': V + 'mongoose\\bitmaps\\mongoose_bump',
    _B + 'mongoose/bitmaps/mongoose_wheels_diffuse': V + 'mongoose\\bitmaps\\wheels',
    _B + 'mongoose/bitmaps/mongoose_wheels_zbump': V + 'mongoose\\bitmaps\\wheels_bump',
    _B + 'scorpion/bitmaps/scorpion_hull_diffuse': V + 'scorpion\\bitmaps\\scorpion_hull',
    _B + 'scorpion/bitmaps/scorpion_hull_zbump': V + 'scorpion\\bitmaps\\scorpion_hull_bump',
    _B + 'scorpion/bitmaps/scorpion_hull_arctic_diffuse': V + 'scorpion\\bitmaps\\scorpion_hull_snow',
    _B + 'scorpion/bitmaps/scorpion_treads_diffuse': V + 'scorpion\\bitmaps\\scorpion_treads',
    _B + 'scorpion/bitmaps/scorpion_treads_zbump': V + 'scorpion\\bitmaps\\scorpion_treads_bump',
    _B + 'scorpion/bitmaps/scorpion_treads_arctic_diffuse': V + 'scorpion\\bitmaps\\scorpion_treads_snow',
    _B + 'scorpion/turrets/anti_infantry/bitmaps/scorpion_anti_infantry_diffuse': V + 'scorpion\\turrets\\anti_infantry\\bitmaps\\anti_infantry',
    _B + 'scorpion/turrets/anti_infantry/bitmaps/scorpion_anti_infantry_zbump': V + 'scorpion\\turrets\\anti_infantry\\bitmaps\\anti_infantry_bump',
    _B + 'scorpion/turrets/anti_infantry/bitmaps/scorpion_anti_infantry_arctic_diffuse': V + 'scorpion\\turrets\\anti_infantry\\bitmaps\\anti_infantry_snow',
    _B + 'scorpion/turrets/cannon/bitmaps/scorpion_turret_cannon_diffuse': V + 'scorpion\\turrets\\cannon\\bitmaps\\turret_cannon',
    _B + 'scorpion/turrets/cannon/bitmaps/scorpion_turret_cannon_zbump': V + 'scorpion\\turrets\\cannon\\bitmaps\\turret_cannon_bump',
    _B + 'scorpion/turrets/cannon/bitmaps/scorpion_turret_cannon_arctic_diffuse': V + 'scorpion\\turrets\\cannon\\bitmaps\\turret_cannon_snow',
    _B + 'warthog/bitmaps/warthog_diffuse_h3': V + 'warthog\\bitmaps\\warthog',
    _B + 'warthog/bitmaps/warthog_h3_normal': V + 'warthog\\bitmaps\\warthog_bump',
    _B + 'warthog/bitmaps/warthog_h3_arctic': V + 'warthog\\bitmaps\\warthog_snow',
    _B + 'warthog/bitmaps/warthog_damaged_h3': V + 'warthog\\bitmaps\\warthog_damage',
    _B + 'warthog/bitmaps/warthog_arctic_damage_diffuse': V + 'warthog\\bitmaps\\warthog_damage_snow',
    _B + 'warthog/bitmaps/tires_diffuse_h3': V + 'warthog\\bitmaps\\tires',
    _B + 'warthog/bitmaps/tires_arctic_diffuse_h3': V + 'warthog\\bitmaps\\tires_snow',
    _B + 'warthog/turrets/chaingun/bitmaps/warthog_chaingun_diffuse_h3': V + 'warthog\\turrets\\chaingun\\bitmaps\\chaingun',
    _B + 'warthog/turrets/chaingun/bitmaps/warthog_chaingun_arctic_diffuse_h3': V + 'warthog\\turrets\\chaingun\\bitmaps\\chaingun_snow',
    _B + 'warthog/turrets/chaingun/bitmaps/warthog_chaingun_bullets_diffuse': V + 'warthog\\turrets\\chaingun\\bitmaps\\bullets',
    _B + 'warthog/turrets/chaingun/bitmaps/warthog_chaingun_bullets_zbump': V + 'warthog\\turrets\\chaingun\\bitmaps\\bullets_bump',
    _B + 'warthog/turrets/gauss/bitmaps/gauss_diffuse': V + 'warthog\\turrets\\gauss\\bitmaps\\gauss',
    _B + 'warthog/turrets/gauss/bitmaps/gauss_normal': V + 'warthog\\turrets\\gauss\\bitmaps\\gauss_bump',
    _B + 'warthog/turrets/gauss/bitmaps/gauss_arctic_diffuse': V + 'warthog\\turrets\\gauss\\bitmaps\\gauss_snow',
    _B + 'warthog/turrets/gauss/bitmaps/gauss_extra_diffuse': V + 'warthog\\turrets\\gauss\\bitmaps\\gauss_extra',
    _B + 'warthog/turrets/gauss/bitmaps/gauss_extra_normal': V + 'warthog\\turrets\\gauss\\bitmaps\\gauss_extra_bump',
    _B + 'warthog/turrets/gauss/bitmaps/gauss_extra_arctic_diffuse': V + 'warthog\\turrets\\gauss\\bitmaps\\gauss_extra_snow',
})
# Colour maps are xRGB (the 360's degamma when sampled), as nearly all retail colour bitmaps are. The retail snow
# (arctic) variants are kept linear instead, their texels already linearized: the pack's arctic maps are gamma-encoded
# like the others (degammaed, their mean brightness matches the retail snow maps'; sampled raw they are about twice as
# bright), so they go in xRGB too. The shotgun's shell is linear in retail and in the pack alike.
LINEAR_COLOUR = {W + 'rifle\\shotgun\\bitmaps\\shell_eject'}
ENTRY = 192


def dds_payload(im, fmt):
    b = io.BytesIO()
    im.save(b, 'DDS', pixel_format=fmt)
    d = b.getvalue()
    return d[148:] if d[84:88] == b'DX10' else d[128:]


def levels_of(im, normal):
    """the image's full mip chain, each level BC encoded (BC3, or BC5 of red and green): (bytes, ...)"""
    w, h = im.size
    n = 1
    while max(w >> (n - 1), h >> (n - 1)) > 1: n += 1
    out = []
    src = im.convert('RGB' if normal else 'RGBA')
    for l in range(n):
        lw, lh = max(1, w >> l), max(1, h >> l)
        # RGB and alpha apart: Pillow resizes RGBA premultiplied, and a colour map's alpha is a mask (specular, ...), not
        # coverage, so the colour under a low alpha came out as noise (bright specks on the mips)
        lv = (Image.merge('RGBA', (*src.convert('RGB').resize((lw, lh), Image.BOX).split(),
                                   src.getchannel('A').resize((lw, lh), Image.BOX)))
              if l and not normal else src.resize((lw, lh), Image.BOX) if l else src)
        if lw < 4 or lh < 4:
            lv = lv.resize((max(4, lw), max(4, lh)), Image.NEAREST)
        data = dds_payload(lv, 'BC5' if normal else 'DXT5')
        size = ((max(4, lw) + 3) // 4) * ((max(4, lh) + 3) // 4) * 16
        out.append(data[:size])
    return out


def build(root, out_path):
    sources = {}
    for f in glob.glob(os.path.join(root, '**', 'data', 'gg18', '**', '*.tif*'), recursive=True):
        rel = f.split(os.sep + 'gg18' + os.sep, 1)[1].rsplit('.', 1)[0].replace(os.sep, '/')
        sources[rel] = f
    entries, blobs = [], []
    for rel, name in sorted(MAP.items(), key=lambda kv: kv[1]):
        f = sources.get(rel)
        if f is None:
            print('missing source', rel); continue
        im = Image.open(f)
        im.load()
        normal = name.endswith('_bump')
        if normal and name in retail_detail.LATTICES:
            n = np.asarray(im.convert('RGB')).astype(np.float64) / 255 * 2 - 1
            n = retail_detail.detail(name, n / np.linalg.norm(n, axis=-1, keepdims=True))
            im = Image.fromarray(np.clip(np.round((n * 0.5 + 0.5) * 255), 0, 255).astype(np.uint8), 'RGB')
        w, h = im.size
        lv = levels_of(im, normal)
        primary = b''.join(lv)
        if normal:
            primary = texconv.flip_bc5(primary)     # texconv takes MCC's BC5 SNORM; the pack's is biased unsigned
            fmt, curve = 33, 3
        else:
            fmt, curve = 16, (3 if name in LINEAR_COLOUR else 1)
        p360, s360, d3d, split = texconv.convert(fmt, curve, 0, w, h, 1, len(lv), primary, b'')
        if not split:
            raise ValueError('%s: not split' % name)
        entries.append((name, d3d, w, h, len(lv), len(p360), len(s360)))
        blobs.append((p360, s360))
        print('%-70s %4dx%-4d %2d levels %s' % (name, w, h, len(lv), 'normal' if normal else 'colour'))
    align = lambda n: (n + 4095) & ~4095
    data_start = align(16 + ENTRY * len(entries))
    assert struct.calcsize('<160sIHHB3xIIQ4x') == ENTRY
    with open(out_path, 'wb') as o:
        o.write(b'H3HD' + struct.pack('<III', 1, len(entries), 0))
        offset = data_start
        table = []
        for (name, d3d, w, h, levels, ps, ss), (p, s) in zip(entries, blobs):
            nm = name.encode('ascii')
            assert len(nm) < 160
            table.append(struct.pack('<160sIHHB3xIIQ4x', nm, d3d, w, h, levels, ps, ss, offset))
            offset = align(align(offset + ps) + ss)
        o.write(b''.join(table))
        o.write(b'\0' * (data_start - o.tell()))
        for p, s in blobs:
            o.write(p); o.write(b'\0' * (align(o.tell()) - o.tell()))
            o.write(s); o.write(b'\0' * (align(o.tell()) - o.tell()))
    print(len(entries), 'textures,', os.path.getsize(out_path), 'bytes ->', out_path)


if __name__ == '__main__':
    build(sys.argv[1], sys.argv[2])
