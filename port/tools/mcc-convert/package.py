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


def image_blf(jpeg):
    body = start_of_file() + chunk(b'mapi', 1, 1, struct.pack('>ii', 0, len(jpeg)) + jpeg)
    return body + end_of_file(len(body))


# c_gui_custom_bitmap_widget reads a map image file into a 0xc000-byte buffer and loads only a smaller file
IMAGE_FILE_LIMIT = 0xc000


# the stock map images' Bungie watermark (m_guardian.blf, 463x152): white, about 75% opaque, 14% of the image's width,
# in the bottom-right corner, 2.8% of the width from the right edge and 2.4% from the bottom
WATERMARK = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'bungie_white.png')


def watermark(im):
    logo = Image.open(WATERMARK).convert('RGBA')
    w = round(im.width * 0.14)
    logo = logo.resize((w, round(logo.height * w / logo.width)), Image.LANCZOS)
    alpha = logo.getchannel('A').point(lambda a: round(a * 0.75))
    logo.putalpha(alpha)
    x = im.width - round(im.width * 0.028) - logo.width
    y = im.height - round(im.width * 0.024) - logo.height
    out = im.convert('RGBA')
    out.alpha_composite(logo, (x, y))
    return out.convert('RGB')


def jpeg_of(path, width, marked=False):
    im = Image.open(path).convert('RGB')
    if im.width > width:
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
    # the stock maps' main and small images carry the Bungie watermark; their variant, film and clip images do not
    large, small = jpeg_of(picture, 640), jpeg_of(picture, 256, marked=True)
    main = jpeg_of(picture, 640, marked=True)
    for suffix, data in (('.blf', main), ('_variant.blf', large), ('_film.blf', large), ('_clip.blf', large),
                         ('_sm.blf', small)):
        blf = image_blf(data)
        assert len(blf) < IMAGE_FILE_LIMIT, (suffix, len(blf))
        with open(os.path.join(out_dir, scenario_file + suffix), 'wb') as f:
            f.write(blf)


if __name__ == '__main__':
    a = sys.argv
    package(a[1], a[2], a[3], int(a[4]), a[5], a[6], a[7], int(a[8]) if len(a) > 8 else 0,
            (int(a[9]), int(a[10])) if len(a) > 10 else (2, 16))
