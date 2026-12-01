"""Tag function blobs (c_function_definition, TagFunction.Data) from MCC's little-endian layout to the 360's big-endian
one. A function's data is bytes in the tag, so the tag readers keep it as it is; MCC writes its words little endian
and the 360 game (and the port, which swaps it as big endian: port/data/cache_swap.cpp swap_function_blob) reads them
big endian. Copied as they were, every converted function read garbage: Edge's and Waterfall's waterfalls stood
still (their scrolling is a periodic function on the texture transform).

The layout, as swap_function_blob walks it:
  0x00  u8 type, u8 flags, u8 count, u8 pad
  0x04  7 x u32 (colors or range, excluded range, compact data size at 0x1c)
  0x20  compact data: one function, two when flags & 1 (a range)"""
import struct

# compact function sizes and the words to swap in each: (offset of the first word, word count, size)
_FIXED = {2: (4, 2, 12), 3: (4, 4, 20), 4: (0, 2, 8), 5: (0, 20, 80), 7: (0, 4, 16), 9: (0, 3, 12), 10: (0, 7, 28)}


def _swap_words(b, o, n):
    for k in range(n):
        p = o + 4 * k
        b[p:p + 4] = b[p:p + 4][::-1]


def le_to_be(data):
    """an MCC function blob in the 360's byte order"""
    if len(data) < 32: return data
    b = bytearray(data)
    typ, flags = b[0], b[1]
    compact = struct.unpack_from('<I', b, 28)[0]
    compact = min(compact, len(b) - 32)
    cur, end = 32, 32 + compact
    for _ in range(2 if flags & 1 else 1):
        if cur >= end: break
        if typ in (0, 1): break
        if typ in _FIXED:
            first, words, size = _FIXED[typ]
            if end - cur < size: break
            _swap_words(b, cur + first, words); cur += size
        elif typ == 8:
            if end - cur < 4: break
            parts = struct.unpack_from('<I', b, cur)[0]
            _swap_words(b, cur, 1); cur += 4
            for _ in range(parts):
                if end - cur < 8: break
                psize = 16 if b[cur] == 4 else 24 if b[cur] == 7 else 36
                if end - cur < psize: cur = end; break
                _swap_words(b, cur + 4, (psize - 4) >> 2); cur += psize
        else:
            break
    _swap_words(b, 4, 7)
    return bytes(b)


def be_to_le(data):
    """the inverse (for checking)"""
    if len(data) < 32: return data
    b = bytearray(data)
    _swap_words(b, 4, 7)
    le = bytes(b)
    # the compact data is swapped word by word, so swapping the LE-ordered result's words back gives the original
    out = bytearray(le)
    typ, flags = out[0], out[1]
    compact = min(struct.unpack_from('<I', out, 28)[0], len(out) - 32)
    cur, end = 32, 32 + compact
    for _ in range(2 if flags & 1 else 1):
        if cur >= end or typ in (0, 1): break
        if typ in _FIXED:
            first, words, size = _FIXED[typ]
            if end - cur < size: break
            _swap_words(out, cur + first, words); cur += size
        elif typ == 8:
            if end - cur < 4: break
            _swap_words(out, cur, 1)
            parts = struct.unpack_from('<I', out, cur)[0]; cur += 4
            for _ in range(parts):
                if end - cur < 8: break
                psize = 16 if out[cur] == 4 else 24 if out[cur] == 7 else 36
                if end - cur < psize: cur = end; break
                _swap_words(out, cur + 4, (psize - 4) >> 2); cur += psize
        else:
            break
    return bytes(out)
