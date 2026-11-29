#!/usr/bin/env python3
"""Convert an Xbox 360 Halo 3 map variant into the port's built-in content folder.

The console writes saved-game files (blf: _blf, chdr, mapv, _eof chunks) in its own byte order, big-endian. The port's
game reads them in the host's, little-endian, and refuses a file that needs swapping
(tu/blamlibxbox/saved_game_files.cpp: saved_game_read_metadata_from_open_file_internal; game_options.cpp:
s_blffile_map_variant::copy_to_and_validate). This swaps every field by the layouts the game declares:
  chdr  s_saved_game_content_header (tu/blamlibxbox/saved_game_files.cpp) = build, slot, s_saved_game_item_metadata_packed
        (include/saved_games/saved_game_item_metadata_packed.h)
  mapv  a reserved word, then c_map_variant (include/game/map_variant.h, 0xe090 bytes)
  _blf  the byte-order mark; _eof the file size
and writes, for port/sdk/kernel/content.c's built-in content, a package folder named as the port names packages
(the file name in lower case) holding sandbox.map, beside its .header (the port's package header: file and display
names).

Usage: variant_to_pc.py [--stock] <sandbox.map from the 360 package> <output content folder> <file name> [display name]
  --stock       list the variant like a stock map: author Bungie, no date or size (see stock_metadata)
  file name     the package's file name on the console (usermap...), which names the item to the game
  display name  default: the variant's own name (its metadata)
       variant_to_pc.py --restock <converted sandbox.map>...
                applies --stock to files this tool already converted, in place
The sandbox.map comes out of the console's package with the port's STFS reader, e.g. the profile importer's code or
port/sdk/kernel/stfs.c.
"""
import struct
import sys
import os

# ---- byte swapping by layout ----

def swap(buf, off, fmt):
    """Swap the fields `fmt` (struct codes) at off in place, big-endian to little-endian."""
    size = struct.calcsize('>' + fmt)
    values = struct.unpack_from('>' + fmt, buf, off)
    struct.pack_into('<' + fmt, buf, off, *values)
    return off + size

def swap_metadata(buf, off):
    """s_saved_game_item_metadata_packed, 0xf8 bytes."""
    assert struct.calcsize('<Q16H128s16siB3sQQQiiiiiHhQ') == 0xf8
    return swap(buf, off, 'Q16H128s16siB3sQQQiiiiiHhQ')

OBJECT = 'HhiiifffffffffIhbb' + 'HBBBBbbffff'  # s_variant_object_datum (with its properties), 0x54 bytes
QUOTA = 'iBBBBf'                              # s_variant_quota, 12 bytes
assert struct.calcsize('<' + OBJECT) == 0x54 and struct.calcsize('<' + QUOTA) == 12

def swap_map_variant(buf, off):
    """c_map_variant, 0xe090 bytes."""
    start = off
    off = swap_metadata(buf, off)                       # 0x000 metadata
    off = swap(buf, off, 'hhhh')                        # 0x0f8 version, scenario/variant object and quota counts
    off = swap(buf, off, 'i' + 'f' * 6 + 'iff')         # 0x100 map id, bounds, engine subtype, budgets
    off = swap(buf, off, 'BB2si')                       # 0x128 flag, built in, (pad), original map signature hash
    assert off - start == 0x130
    for _ in range(640):
        off = swap(buf, off, OBJECT)                    # 0x130 objects
    off = swap(buf, off, 'h' * 14)                      # 0xd330 object type starts
    for _ in range(256):
        off = swap(buf, off, QUOTA)                     # 0xd34c quotas
    off = swap(buf, off, 'i' * 80)                      # 0xdf4c simulation indices
    assert off - start == 0xe08c
    return start + 0xe090

def convert_blf(data):
    buf = bytearray(data)
    off = 0
    names = []
    metadata = None
    while off < len(buf):
        kind, size, major, minor = struct.unpack_from('>4sIhh', buf, off)
        if size < 12 or off + size > len(buf):
            raise ValueError('bad chunk at %#x' % off)
        names.append(kind.decode('latin-1'))
        body = off + 12
        if kind == b'_blf':
            if struct.unpack_from('>H', buf, body)[0] != 0xfffe:
                raise ValueError('not a big-endian blf file (already converted?)')
            swap(buf, body, 'H')
        elif kind == b'chdr':
            if (major, minor) != (9, 2) and major != 9:
                raise ValueError('chdr version %d.%d' % (major, minor))
            swap(buf, body, 'HH')
            metadata = body + 4
            swap_metadata(buf, metadata)
        elif kind == b'mapv':
            if major != 12 or size != 12 + 4 + 0xe090:
                raise ValueError('mapv version %d size %d' % (major, size))
            swap(buf, body, 'I')
            swap_map_variant(buf, body + 4)
        elif kind == b'_eof':
            swap(buf, body, 'i')
        else:
            raise ValueError('unknown chunk %r' % kind)
        swap(buf, off, 'IIhh')                          # the chunk header (its type as a long, as the game reads it)
        off += size
        if kind == b'_eof':
            break
    if names[:1] != ['_blf'] or 'mapv' not in names or metadata is None:
        raise ValueError('not a map variant file: %s' % names)
    name = bytes(buf[metadata + 8:metadata + 40]).decode('utf-16-le').split('\0')[0]
    return bytes(buf), name  # anything after _eof (padding) is kept as it is

# ---- stock-map metadata ----

STOCK_AUTHOR = b'Bungie'

def stock_metadata(buf, off):
    """Make a converted (little-endian) s_saved_game_item_metadata_packed at off read like a stock map's.

    The map list builds stock entries with saved_game_files_initialize_metadata(..., identifier 0, size 0)
    (tu/interfacelibxbox/gui_selected_items_map.cpp): author is the Bungie global string, no author id, and
    size 0, which makes saved_game_files_try_and_get_metadata_string leave the date and size lines blank.
    """
    buf[off + 0xa8:off + 0xb8] = STOCK_AUTHOR.ljust(16, b'\0')      # author
    buf[off + 0xbc:off + 0xc0] = bytes(4)                           # author_is_online, zero fill
    struct.pack_into('<QQQ', buf, off + 0xc0, 0, 0, 0)              # author_id, size_in_bytes, date

def chunk_offsets(buf):
    """Little-endian (converted) blf: {chunk type: body offset}."""
    out = {}
    off = 0
    while off + 12 <= len(buf):
        kind, size = struct.unpack_from('<II', buf, off)
        kind = struct.pack('>I', kind).decode('latin-1')
        out[kind] = off + 12
        if kind == '_eof' or size < 12:
            break
        off += size
    return out

def restock(data):
    """Apply stock_metadata to both metadata copies of a converted map variant: chdr's and the variant's own."""
    buf = bytearray(data)
    chunks = chunk_offsets(buf)
    if 'chdr' not in chunks or 'mapv' not in chunks:
        raise ValueError('not a converted map variant file: %s' % sorted(chunks))
    stock_metadata(buf, chunks['chdr'] + 4)
    stock_metadata(buf, chunks['mapv'] + 4)
    return bytes(buf)

# ---- the port's package folder and header ----

def host_name(file_name):
    out = ''
    for i, c in enumerate(file_name.lower()):
        if c.isascii() and (c.isalnum() or c in '_-' or (c == '.' and i)):
            out += c
        else:
            out += '%%%02X' % ord(c)
    return out

def fnv1a(data):
    h = 0x811c9dc5
    for b in data:
        h = ((h ^ b) * 0x01000193) & 0xffffffff
    return h

def main():
    args = sys.argv[1:]
    if args[:1] == ['--restock']:
        for path in args[1:]:
            data = restock(open(path, 'rb').read())
            open(path, 'wb').write(data)
            print('%s: listed as a stock map' % path)
        return 0 if args[1:] else 1
    stock = args[:1] == ['--stock']
    if stock:
        args = args[1:]
    if len(args) < 3:
        print(__doc__)
        return 1
    source, out_dir, file_name = args[0], args[1], args[2]
    data = open(source, 'rb').read()
    converted, name = convert_blf(data)
    if stock:
        converted = restock(converted)
    display = args[3] if len(args) > 3 else name
    folder = os.path.join(out_dir, host_name(file_name))
    os.makedirs(folder, exist_ok=True)
    open(os.path.join(folder, 'sandbox.map'), 'wb').write(converted)
    open(folder + '.header', 'wb').write(make_header(file_name, display))
    print('%s -> %s (%s)' % (source, folder, display))
    return 0

HEADER_MAGIC = 0x48433348  # "H3CH" (port/sdk/kernel/content.c)
HEADER_VERSION = 1
HEADER_SIZE = 336

def make_header(file_name, display):
    b = bytearray(HEADER_SIZE)
    struct.pack_into('<II', b, 0, HEADER_MAGIC, HEADER_VERSION)
    struct.pack_into('<IIII', b, 12, 0, 0, 0x4D5307E6, 1)  # owner (none: built in), title, XCONTENTTYPE_SAVEDGAME
    fn = file_name.encode('ascii')[:42]
    b[28:28 + len(fn)] = fn
    for i, ch in enumerate(display[:127]):
        struct.pack_into('<H', b, 72 + 2 * i, ord(ch))
    struct.pack_into('<I', b, 8, fnv1a(b[12:]))
    return bytes(b)

if __name__ == '__main__':
    sys.exit(main())
