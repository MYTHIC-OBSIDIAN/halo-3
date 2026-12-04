"""A converted map's add-on files: <map>.mapinfo (BLF 'levl' v3) and its preview images (BLF 'mapi' chunks holding a
JPEG), unsigned (the PC build accepts unsigned add-on .mapinfo and image files, port/probe/tu overrides of
autosave_queue.cpp and network_storage_cache.cpp).

usage: package.py <out dir> <map file> <scenario file name> <map id> <name> <description> <picture> [sort order]
       [min players] [max players]
"""
import io, os, shutil, struct, sys
from PIL import Image


def chunk(tag, major, minor, payload):
    return struct.pack('>4sihh', tag, 12 + len(payload), major, minor) + payload


def start_of_file():
    return chunk(b'_blf', 1, 2, struct.pack('>H', 0xfffe) + b'\0' * 32 + b'\0' * 2)


def end_of_file(total_before):
    # the signed form's size (273 bytes), authentication none
    return chunk(b'_eof', 1, 1, struct.pack('>iB', total_before, 0) + b'\0' * 256)


def wide(text, n):
    b = text.encode('utf-16-be')[:2 * (n - 1)]
    return b + b'\0' * (2 * n - len(b))


def mapinfo(map_id, name, description, image_base, scenario_file, sort_order, min_players=2, max_players=16):
    p = struct.pack('>II', map_id, 0xcc)                        # flags: as the 360 DLC maps' .mapinfo (multiplayer)
    p += b''.join(wide(name, 32) for _ in range(12))
    p += b''.join(wide(description, 128) for _ in range(12))
    p += image_base.encode('latin-1').ljust(256, b'\0')
    p += scenario_file.encode('latin-1').ljust(256, b'\0')
    p += struct.pack('>II', 0, sort_order)
    p += struct.pack('>BB', min_players, max_players)
    p += bytes([8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8])              # maximum teams, every game type
    p += b'\0' * 7
    p += b'\0' * (4 * (8 + 768 + 3072))                          # no insertion points
    body = start_of_file() + chunk(b'levl', 3, 1, p)
    assert len(p) + 12 == 0x4d50, hex(len(p) + 12)
    return body + end_of_file(len(body))


def image_blf(image):
    # the image's type: 0 a JPEG (the main and small banners), 1 a PNG (film, clip and variant: their alpha lets the
    # film strip and the panel behind show through, as the stock ones' does)
    kind = 1 if image[:4] == b'\x89PNG' else 0
    body = start_of_file() + chunk(b'mapi', 1, 1, struct.pack('>ii', kind, len(image)) + image)
    return body + end_of_file(len(body))


# c_gui_custom_bitmap_widget reads a map image file into a 0xc000-byte buffer and loads only a smaller file
IMAGE_FILE_LIMIT = 0xc000


# the stock map images' Bungie watermark (m_guardian.blf, m_construct.blf, 463x152, matched against the logo): white,
# about 75% opaque, 65x25 (with its arc), 12 pixels from the right edge and 4 from the bottom
WATERMARK = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'bungie_white.png')


def watermark(im):
    logo = Image.open(WATERMARK).convert('RGBA')
    scale = im.width / 463
    logo = logo.resize((round(65 * scale), round(25 * scale)), Image.LANCZOS)
    alpha = logo.getchannel('A').point(lambda a: round(a * 0.75))
    logo.putalpha(alpha)
    x = im.width - round(12 * scale) - logo.width
    y = im.height - round(4 * scale) - logo.height
    out = im.convert('RGBA')
    out.alpha_composite(logo, (x, y))
    return out.convert('RGB')


# The main and small images are drawn into a banner the shape of the stock ones (m_guardian.blf, m_guardian_sm.blf:
# 463x152): a picture of another shape is stretched into it (a 16:9 picture was squashed to a third of its height).
BANNER = (463, 152)


def banner_of(im):
    """the picture cut to the banner's shape about its centre, at the banner's size"""
    w, h = im.size
    target = BANNER[0] / BANNER[1]
    if w / h > target:
        cw = round(h * target)
        im = im.crop(((w - cw) // 2, 0, (w - cw) // 2 + cw, h))
    else:
        ch = round(w / target)
        im = im.crop((0, (h - ch) // 2, w, (h - ch) // 2 + ch))
    return im.resize(BANNER, Image.LANCZOS)


# The other images, as the stock ones (m_guardian_film.blf / _clip.blf, m_guardian_variant.blf): PNGs, transparent but
# for the picture (their alpha, *_mask.png, is the stock ones'): film and clip 256x141, the picture 192x119 at (32, 11);
# variant 182x100, the picture (177x94 at (4, 3)) folded like a map: a flap at each end and eight facets between, their
# top and bottom edges zigzagging, every other facet shaded.
MASKS = os.path.dirname(os.path.abspath(__file__))
FILM = (256, 141)
FILM_PICTURE = (32, 11, 192, 119)
VARIANT = (182, 100)
VARIANT_PICTURE = (4, 3, 177, 94)
VARIANT_TOP = [(4, 3), (21, 3), (22, 11), (42, 3), (62, 11), (82, 3), (102, 11), (121, 3), (141, 11), (161, 3), (180, 3)]
VARIANT_BOTTOM = [(4, 96), (21, 96), (22, 95), (42, 88), (62, 95), (82, 88), (102, 96), (121, 88), (141, 96), (161, 88),
                  (162, 96), (180, 96)]
VARIANT_FOLDS = [22, 42, 62, 82, 102, 121, 141, 161]


def cut(im, size):
    """the picture cut to `size`'s shape about its centre, at that size"""
    w, h = im.size
    target = size[0] / size[1]
    if w / h > target:
        cw = round(h * target)
        im = im.crop(((w - cw) // 2, 0, (w - cw) // 2 + cw, h))
    else:
        ch = round(w / target)
        im = im.crop((0, (h - ch) // 2, w, (h - ch) // 2 + ch))
    return im.resize(size, Image.LANCZOS)


def piecewise(points, x):
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        if x0 <= x <= x1:
            return y0 + (y1 - y0) * (x - x0) / max(1, x1 - x0)
    return None


def masked(rgb, kind):
    out = rgb.convert('RGBA')
    out.putalpha(Image.open(os.path.join(MASKS, kind + '_mask.png')).convert('L'))
    return out


def film_image(im, kind='film'):
    out = Image.new('RGB', FILM, (255, 255, 255))
    x, y, w, h = FILM_PICTURE
    out.paste(cut(im, (w, h)), (x, y))
    return masked(out, kind)


def variant_image(im):
    out = Image.new('RGB', VARIANT, (255, 255, 255))
    x0, y0, w, h = VARIANT_PICTURE
    pic = cut(im, (w, h))
    src, dst = pic.load(), out.load()
    for x in range(VARIANT[0]):
        facet = sum(1 for f in VARIANT_FOLDS if x >= f)
        shade = 0.78 if facet % 2 == 1 and facet < len(VARIANT_FOLDS) else 1.0
        for y in range(VARIANT[1]):
            # the picture, its edge rows and columns carried out to the image's (the mask's soft edges reach them)
            r, g, b = src[min(max(x - x0, 0), w - 1), min(max(y - y0, 0), h - 1)]
            dst[x, y] = (int(r * shade), int(g * shade), int(b * shade))
    return masked(out, 'variant')


def jpeg_image(im):
    for quality in range(92, 20, -4):
        b = io.BytesIO()
        im.save(b, 'JPEG', quality=quality)
        if len(image_blf(b.getvalue())) < IMAGE_FILE_LIMIT:
            break
    return b.getvalue()


def png_image(im):
    """a PNG of `im` (RGBA) small enough to load: full colour, else a 256-colour palette with alpha"""
    b = io.BytesIO()
    im.save(b, 'PNG', optimize=True)
    if len(image_blf(b.getvalue())) >= IMAGE_FILE_LIMIT:
        b = io.BytesIO()
        im.quantize(256, method=Image.FASTOCTREE, dither=Image.FLOYDSTEINBERG).save(b, 'PNG', optimize=True)
    return b.getvalue()


def map_images(picture):
    """{suffix: image file} of every image a map has, each the stock one's size, style and format"""
    im = Image.open(picture).convert('RGB')
    banner = jpeg_image(watermark(cut(im, BANNER)))
    return {'.blf': banner, '_sm.blf': banner, '_variant.blf': png_image(variant_image(im)),
            '_film.blf': png_image(film_image(im)), '_clip.blf': png_image(film_image(im, 'clip'))}


def jpeg_of(path, width, marked=False, banner=False):
    im = Image.open(path).convert('RGB')
    if banner:
        im = banner_of(im)
    elif im.width > width:
        im = im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)
    if marked:
        im = watermark(im)
    for quality in range(92, 20, -4):
        b = io.BytesIO()
        im.save(b, 'JPEG', quality=quality)
        if len(image_blf(b.getvalue())) < IMAGE_FILE_LIMIT:
            break
    return b.getvalue()


def package(out_dir, map_file, scenario_file, map_id, name, description, picture, sort_order=0, players=(2, 16)):
    os.makedirs(out_dir, exist_ok=True)
    dest = os.path.join(out_dir, scenario_file + '.map')
    try:
        os.link(map_file, dest)            # no second copy of a 300 MB map
    except OSError:
        shutil.copyfile(map_file, dest)
    with open(os.path.join(out_dir, scenario_file + '.mapinfo'), 'wb') as f:
        f.write(mapinfo(map_id, name, description, scenario_file, scenario_file, sort_order, *players))
    # every image the stock one's size and style; the main and small ones (a banner, the same image) carry the Bungie
    # watermark, the variant, film and clip ones do not
    # Made from the picture when it is there (and kept in maps/images/<scenario>), else those kept images; else none
    # (the zip then leaves a folder's existing images as they are)
    kept = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'maps', 'images', scenario_file)
    if os.path.exists(picture):
        os.makedirs(kept, exist_ok=True)
        for suffix, data in map_images(picture).items():
            blf = image_blf(data)
            assert len(blf) < IMAGE_FILE_LIMIT, (suffix, len(blf))
            for d in (out_dir, kept):
                with open(os.path.join(d, scenario_file + suffix), 'wb') as f:
                    f.write(blf)
    elif os.path.isdir(kept):
        for fn in sorted(os.listdir(kept)):
            shutil.copyfile(os.path.join(kept, fn), os.path.join(out_dir, fn))
    else:
        print('package.py: no picture (%s) and no kept images: none packaged' % picture, file=sys.stderr)


if __name__ == '__main__':
    a = sys.argv
    package(a[1], a[2], a[3], int(a[4]), a[5], a[6], a[7], int(a[8]) if len(a) > 8 else 0,
            (int(a[9]), int(a[10])) if len(a) > 10 else (2, 16))
