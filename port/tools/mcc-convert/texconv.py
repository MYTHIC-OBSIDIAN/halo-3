"""MCC (DX11, linear little-endian) texture data -> Xbox 360 Halo 3 bitmap resource data, laid out by the port's own
Xenos layout code (port/data/texture_convert.cpp, built as mcc/texlib/libtexconv.so) and checked by converting it
back with that code.

Textures are written untiled (D3DFORMAT bit 8 clear) and without byte swapping (endian bits 0), which the port's
loader reads as it reads tiled big-endian retail data.
"""
import ctypes, json, struct
import numpy as np

lib = ctypes.CDLL('/home/claude/mcc/texlib/libtexconv.so')
U = ctypes.c_uint32


class Desc(ctypes.Structure):
    _fields_ = [('d3d_format', U), ('dimension', U), ('width', U), ('height', U), ('depth', U), ('levels', U),
                ('packed_mips', U)]


class LevelLayout(ctypes.Structure):
    _fields_ = [(n, U) for n in ('from_mip_address', 'offset', 'row_pitch_bytes', 'height_blocks', 'slice_stride',
                                 'packed_x_blocks', 'packed_y_blocks', 'packed_z', 'packed')]


class Layout(ctypes.Structure):
    _fields_ = [(n, U) for n in ('block_width', 'block_height', 'bytes_per_block', 'layers', 'packed_level',
                                 'base_size', 'mip_size', 'contiguous_mip_offset')] + [('levels', LevelLayout * 16)]


class PcLevel(ctypes.Structure):
    _fields_ = [(n, U) for n in ('width', 'height', 'depth', 'offset', 'row_pitch', 'slice_pitch', 'layer_pitch')]


class PcInfo(ctypes.Structure):
    _fields_ = [('pc_format', U), ('block_width', U), ('block_height', U), ('bytes_per_block', U),
                ('swizzle', ctypes.c_uint8 * 4), ('signs', ctypes.c_uint8 * 4), ('gamma_channels', U),
                ('gamma_mask', U), ('levels', U), ('layers', U), ('total_size', U), ('level', PcLevel * 16)]


class Sources(ctypes.Structure):
    _fields_ = [('base', ctypes.c_void_p), ('base_size', ctypes.c_size_t), ('mip', ctypes.c_void_p),
                ('mip_size', ctypes.c_size_t)]


lib.xenos_texture_get_layout.argtypes = [ctypes.POINTER(Desc), ctypes.POINTER(Layout)]
lib.xenos_texture_get_pc_info.argtypes = [ctypes.POINTER(Desc), ctypes.POINTER(PcInfo)]
lib.xenos_texture_convert.argtypes = [ctypes.POINTER(Desc), ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p,
                                      ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t, ctypes.POINTER(PcInfo)]
lib.halo3_bitmap_texture_sources.argtypes = [ctypes.POINTER(Desc), ctypes.c_int, ctypes.c_void_p, ctypes.c_size_t,
                                            ctypes.c_void_p, ctypes.c_size_t, ctypes.POINTER(Sources)]

FORMATS = json.load(open('/home/claude/mcc/out/d3dformats.json'))
# formats no retail 360 map uses, so d3dformats.json (taken from the 360 maps) lacks them: A16B16G16R16 (bitmap format
# 28, 16-bit unsigned channels): Xenos 16_16_16_16 (26), unsigned, fraction, with the channel swizzle of the retail
# A16B16G16R16F (abgrfp16, 0x1a22aa5d); MCC's R16G16B16A16_UNORM keeps the same channel order in memory
FORMATS.setdefault('28,0,0,0', 0x1a20001a)
DIM = {0: 0, 1: 1, 2: 2, 3: 3}          # bitmap type: 2D, 3D, cube, array -> Xenos dimension
BLOCK = {14: (4, 8), 15: (4, 16), 16: (4, 16), 33: (4, 16), 34: (4, 8), 35: (4, 8), 36: (4, 8), 37: (4, 8),
         38: (4, 16), 39: (1, 4), 0: (1, 1), 1: (1, 1), 2: (1, 2), 3: (1, 2), 6: (1, 2), 9: (1, 2), 10: (1, 4),
         11: (1, 4), 12: (1, 4), 22: (1, 2), 28: (1, 8), 31: (4, 8)}
# format 22 is V8U8 (Xenos 8_8, signed X and Y: 2 bytes a texel), as retail's d3dformats say; listed as 8 bytes, every
# V8U8 bitmap failed the round-trip check and was dropped (Sky Bridge's rain-on-glass waterfall_zbump)


def d3dformat(fmt, curve, typ):
    for key in ('%d,%d,%d,0' % (fmt, curve, typ), '%d,%d,0,0' % (fmt, curve), '%d,3,0,0' % fmt, '%d,1,0,0' % fmt,
                '%d,0,0,0' % fmt):
        if key in FORMATS:
            v = FORMATS[key]
            return v & ~0x100 & ~0xc0          # untiled, no byte swap
    raise KeyError('no 360 D3DFORMAT for bitmap format %d curve %d' % (fmt, curve))


def dx11_levels(fmt, w, h, d, levels, layers):
    """byte size and (width, height) of each level as MCC packs them (tight block rows)"""
    bw, bpb = BLOCK[fmt]
    out = []
    for l in range(levels):
        lw, lh, ld = max(1, w >> l), max(1, h >> l), max(1, d >> l)
        out.append(((lw + bw - 1) // bw, (lh + bw - 1) // bw, ld, ((lw + bw - 1) // bw) * ((lh + bw - 1) // bw) * bpb * ld))
    return out


def flip_bc5(data):
    """BC5 <-> biased DXN: flip the top bit of both endpoints of both halves of every 16-byte block"""
    b = bytearray(data)
    for o in range(0, len(b) - 15, 16):
        b[o] ^= 0x80; b[o + 1] ^= 0x80; b[o + 8] ^= 0x80; b[o + 9] ^= 0x80
    return bytes(b)


def _bc4s_decode(blocks):
    """(n, 8) uint8 BC4 SNORM blocks -> (n, 16) values in -127..127"""
    e = blocks[:, :2].astype(np.int8).astype(np.float64)
    e = np.maximum(e, -127)
    e0, e1 = e[:, 0:1], e[:, 1:2]
    bits = np.zeros(len(blocks), np.uint64)
    for k in range(6):
        bits |= blocks[:, 2 + k].astype(np.uint64) << np.uint64(8 * k)
    idx = np.stack([(bits >> np.uint64(3 * i)) & np.uint64(7) for i in range(16)], 1).astype(np.int64)
    i8 = np.arange(8)[None, :]
    pal8 = np.where(i8 == 0, e0, np.where(i8 == 1, e1, ((8 - i8) * e0 + (i8 - 1) * e1) / 7))
    i6 = np.arange(8)[None, :]
    pal6 = np.where(i6 == 0, e0, np.where(i6 == 1, e1, ((6 - i6) * e0 + (i6 - 1) * e1) / 5))
    pal6 = np.where(i6 == 6, -127.0, np.where(i6 == 7, 127.0, pal6))
    pal = np.where(e0 > e1, pal8, pal6)
    return np.take_along_axis(pal, idx, 1)


def _bc4s_encode(v):
    """(n, 16) values in -127..127 -> (n, 8) uint8 BC4 SNORM blocks (8-value mode; constant blocks all index 0)"""
    hi = np.clip(np.round(v.max(1)), -127, 127)
    lo = np.clip(np.round(v.min(1)), -127, 127)
    flat = hi <= lo
    hi_e, lo_e = hi[:, None], lo[:, None]
    i8 = np.arange(8)[None, :]
    pal = np.where(i8 == 0, hi_e, np.where(i8 == 1, lo_e, ((8 - i8) * hi_e + (i8 - 1) * lo_e) / 7))
    idx = np.abs(v[:, :, None] - pal[:, None, :]).argmin(2).astype(np.uint64)
    idx[flat] = 0
    bits = np.zeros(len(v), np.uint64)
    for i in range(16):
        bits |= idx[:, i] << np.uint64(3 * i)
    out = np.zeros((len(v), 8), np.uint8)
    out[:, 0] = hi.astype(np.int8).view(np.uint8)
    out[:, 1] = np.where(flat, hi, lo).astype(np.int8).view(np.uint8)
    for k in range(6):
        out[:, 2 + k] = ((bits >> np.uint64(8 * k)) & np.uint64(0xff)).astype(np.uint8)
    return out


def scale_bc5_snorm(data, k):
    """BC5 SNORM data (whole 16-byte blocks) with both channels scaled by k (clipped to -1..1)"""
    n = len(data) // 16
    if n == 0: return bytes(data)
    b = np.frombuffer(bytes(data[:n * 16]), np.uint8).reshape(n, 2, 8)
    out = np.empty_like(b)
    for ch in range(2):
        out[:, ch] = _bc4s_encode(np.clip(_bc4s_decode(b[:, ch]) * k, -127, 127))
    return out.tobytes() + bytes(data[n * 16:])


SPLIT_MINIMUM = 0x8000


def convert(img_fmt, curve, typ, w, h, depth, levels, primary, secondary, allow_split=True):
    """MCC texture data (primary: levels 1.. or all; secondary: level 0 or b'') -> (360 primary, 360 secondary,
    d3d_format, split) checked by the port's converter."""
    layers = 6 if typ == 2 else (depth if typ == 3 else 1)
    d3 = depth if typ == 1 else 1
    fmtv = d3dformat(img_fmt, curve, typ)
    desc = Desc(fmtv, DIM[typ], w, h, d3 if typ != 3 else depth, levels, 1 if levels > 1 else 0)
    lay = Layout()
    if not lib.xenos_texture_get_layout(ctypes.byref(desc), ctypes.byref(lay)):
        raise ValueError('layout')
    bw, bpb = BLOCK[img_fmt]
    lv = dx11_levels(img_fmt, w, h, d3, levels, layers)
    # MCC: secondary holds level 0 of every layer; primary the rest, layer-major (D3D11 subresource order:
    # array slice, then mip)
    mcc_split = len(secondary) > 0
    src_levels = {}
    if mcc_split:
        o = 0
        for layer in range(layers):
            src_levels[(0, layer)] = secondary[o:o + lv[0][3]]; o += lv[0][3]
        o = 0
        for layer in range(layers):
            for l in range(1, levels):
                src_levels[(l, layer)] = primary[o:o + lv[l][3]]; o += lv[l][3]
    else:
        o = 0
        for layer in range(layers):
            for l in range(levels):
                src_levels[(l, layer)] = primary[o:o + lv[l][3]]; o += lv[l][3]
    if img_fmt == 33:   # DXN: MCC keeps BC5_SNORM; the 360 data is biased unsigned (the port flips it back)
        src_levels = {k: flip_bc5(v) for k, v in src_levels.items()}
    # the 360 keeps a large texture's level 0 apart (high-res, the resource's optional segment, streamed in when
    # needed) and its mips required; MCC splits fewer textures, which would make far too much data required
    split = mcc_split or (levels > 1 and lv[0][3] * layers >= SPLIT_MINIMUM and not lay.levels[0].packed)
    split = split and allow_split       # not split: every level loaded with the map (a first-person weapon's)
    if split:
        base, mip = bytearray(lay.base_size), bytearray(lay.mip_size)
        mip_shift = 0
    else:
        # one allocation: the base, with the mips at contiguous_mip_offset (0 when level 0 is in the packed tail)
        whole = bytearray(max(lay.base_size, lay.contiguous_mip_offset + (lay.mip_size if levels > 1 else 0)))
        base = mip = whole
        mip_shift = lay.contiguous_mip_offset
    for l in range(levels):
        L = lay.levels[l]
        wb, hb, dd, size = lv[l]
        for layer in range(layers):
            data = src_levels[(l, layer)]
            dst = mip if L.from_mip_address else base
            shift = mip_shift if L.from_mip_address else 0
            row = wb * bpb
            for z in range(dd):
                for y in range(hb):
                    so = (z * hb + y) * row
                    if L.packed:
                        do = L.offset + layer * L.slice_stride + (L.packed_z + z) * L.height_blocks * L.row_pitch_bytes \
                            + (L.packed_y_blocks + y) * L.row_pitch_bytes + L.packed_x_blocks * bpb
                    else:
                        do = L.offset + layer * L.slice_stride + z * L.height_blocks * L.row_pitch_bytes + y * L.row_pitch_bytes
                    do += shift
                    dst[do:do + row] = data[so:so + row]
    if split:
        out_primary, out_secondary = bytes(mip), bytes(base)
    else:
        out_primary, out_secondary = bytes(whole), b''
    if img_fmt == 33:
        src_levels = {k: flip_bc5(v) for k, v in src_levels.items()}
    # checked with the layout-equivalent plain format where the port transcodes on load (gamma 8888 -> 16 bit)
    check_desc = desc
    if (fmtv & 0x3f) == 50:
        check_desc = Desc((fmtv & ~0x3f | 6) & ~(0xff << 10) , desc.dimension, desc.width, desc.height, desc.depth,
                          desc.levels, desc.packed_mips)
    check(check_desc, split, out_primary, out_secondary, src_levels, lv, levels, layers, bpb)
    return out_primary, out_secondary, fmtv, split


def check(desc, split, primary, secondary, src_levels, lv, levels, layers, bpb):
    srcs = Sources()
    pb = ctypes.create_string_buffer(primary, len(primary))
    sb = ctypes.create_string_buffer(secondary, len(secondary)) if secondary else None
    if not lib.halo3_bitmap_texture_sources(ctypes.byref(desc), 1 if split else 0, pb, len(primary),
                                            sb, len(secondary), ctypes.byref(srcs)):
        raise ValueError('sources')
    info = PcInfo()
    lib.xenos_texture_get_pc_info(ctypes.byref(desc), ctypes.byref(info))
    out = ctypes.create_string_buffer(info.total_size)
    if not lib.xenos_texture_convert(ctypes.byref(desc), srcs.base, srcs.base_size, srcs.mip, srcs.mip_size, out,
                                     info.total_size, ctypes.byref(info)):
        raise ValueError('convert')
    o = out.raw
    for l in range(levels):
        P = info.level[l]
        wb, hb, dd, size = lv[l]
        for layer in range(layers):
            want = src_levels[(l, layer)]
            got = bytearray()
            for z in range(dd):
                for y in range(hb):
                    a = P.offset + layer * P.layer_pitch + z * P.slice_pitch + y * P.row_pitch
                    got += o[a:a + wb * bpb]
            if bytes(got) != bytes(want[:len(got)]):
                raise ValueError('level %d layer %d differs after the port converts it back' % (l, layer))


def _pc_pixels(desc, split, primary, secondary):
    """a 360 texture's data as the port converts it on load (PC layout), for comparing two layouts of one texture"""
    srcs = Sources()
    pb = ctypes.create_string_buffer(primary, len(primary))
    sb = ctypes.create_string_buffer(secondary, len(secondary)) if secondary else None
    if not lib.halo3_bitmap_texture_sources(ctypes.byref(desc), 1 if split else 0, pb, len(primary),
                                            sb, len(secondary), ctypes.byref(srcs)):
        raise ValueError('sources')
    info = PcInfo()
    lib.xenos_texture_get_pc_info(ctypes.byref(desc), ctypes.byref(info))
    out = ctypes.create_string_buffer(info.total_size)
    if not lib.xenos_texture_convert(ctypes.byref(desc), srcs.base, srcs.base_size, srcs.mip, srcs.mip_size, out,
                                     info.total_size, ctypes.byref(info)):
        raise ValueError('convert')
    return out.raw


def join_split(d3d_format, typ, w, h, depth, levels, mips, base):
    """a split 360 texture (base: level 0, the optional segment; mips: the rest, the required one) as one allocation,
    laid out as an unsplit texture: the base at 0 and the mips at its contiguous mip offset. Checked: the port reads
    the same pixels from both."""
    desc = Desc(d3d_format, DIM[typ], w, h, depth, levels, 1 if levels > 1 else 0)
    lay = Layout()
    if not lib.xenos_texture_get_layout(ctypes.byref(desc), ctypes.byref(lay)):
        raise ValueError('layout')
    # the 360's maps store a level allocation only up to its last texel's block (the definition's sizes): the rest of
    # the allocation, never read, is zero here
    if len(base) > lay.base_size or len(mips) > lay.mip_size:
        raise ValueError('split texture: %d/%d base, %d/%d mip bytes' % (len(base), lay.base_size, len(mips), lay.mip_size))
    base = bytes(base) + bytes(lay.base_size - len(base))
    mips = bytes(mips) + bytes(lay.mip_size - len(mips))
    whole = bytearray(max(lay.base_size, lay.contiguous_mip_offset + lay.mip_size))
    whole[:lay.base_size] = base[:lay.base_size]
    whole[lay.contiguous_mip_offset:lay.contiguous_mip_offset + lay.mip_size] = mips[:lay.mip_size]
    whole = bytes(whole)
    if _pc_pixels(desc, False, whole, b'') != _pc_pixels(desc, True, bytes(mips[:lay.mip_size]), bytes(base[:lay.base_size])):
        raise ValueError('joined texture reads differently')
    return whole
