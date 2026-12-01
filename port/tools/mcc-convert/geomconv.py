"""MCC (D3D11, little-endian) vertex buffers -> Xbox 360 Halo 3 vertex buffers.

Each MCC element is decoded (TagTool's VertexStreamHalo3RetailMCC element list, with the signed-short normals the
data actually holds), re-encoded as the 360 declaration's element (port/data/geometry_swap.cpp tables) in host
order, then swapped to the 360's stored byte order by the port's own port_geometry_swap_vertices.
"""
import ctypes, struct

g = ctypes.CDLL('/home/claude/mcc/texlib/libgeomswap.so')
g.port_geometry_swap_vertices.argtypes = [ctypes.c_uint32] * 3 + [ctypes.c_void_p, ctypes.c_uint32]
g.port_geometry_vertex_declaration_stride.restype = ctypes.c_uint32
g.port_geometry_swap_indices.argtypes = [ctypes.c_uint32, ctypes.c_uint32, ctypes.c_void_p]

# MCC element lists (bytes): u16x4 / u16x2 / u16x3 / u16 raw unsigned shorts, s16x4 signed-normalized shorts,
# f1..f4 floats, u8x4 bytes, u32 a 32-bit word
MCC = {
    1: ['f3', 'f2', 's16x4', 's16x4', 's16x4'],
    2: ['u16x4', 'u16x2', 's16x4', 's16x4', 's16x4'],
    3: ['u16x4', 'u16x2', 's16x4', 's16x4', 's16x4', 'u8x4', 'u8x4'],
    4: ['u16x2'],
    6: ['u32'] * 5,
    9: ['f1'],
    10: ['u8x4'],
    11: ['s16x4'] * 3,
    14: ['f3'],
    20: ['u16x3', 'u16', 'u8x4', 'u32'],
    24: ['u16x4', 'u16x2', 's16x4'],
    26: ['u16x2'] * 3,
    27: ['f3'] * 3,
    28: ['f4'] * 8,
}
SIZE = {'f1': 4, 'f2': 8, 'f3': 12, 'f4': 16, 'u16x4': 8, 'u16x2': 4, 'u16x3': 6, 'u16': 2, 's16x4': 8, 'u8x4': 4,
        'u32': 4}
FMT = {'f1': '<f', 'f2': '<2f', 'f3': '<3f', 'f4': '<4f', 'u16x4': '<4H', 'u16x2': '<2H', 'u16x3': '<3H', 'u16': '<H',
       's16x4': '<4h', 'u8x4': '<4B', 'u32': '<I'}


def snorm(v, bits):
    m = (1 << (bits - 1)) - 1
    q = int(round(max(-1.0, min(1.0, v)) * m))
    return q & ((1 << bits) - 1)


def dhen3n(x, y, z):
    return snorm(x, 10) | (snorm(y, 11) << 10) | (snorm(z, 11) << 21)


def dec3n(x, y, z):
    return snorm(x, 10) | (snorm(y, 10) << 10) | (snorm(z, 10) << 20)


def n16(v):
    return v / 32767.0


def encode(fmt, els):
    """host-order 360 bytes of one vertex from the decoded MCC elements"""
    if fmt in (1,):
        pos, uv, n, t, b = els
        return struct.pack('<3f2f3I', *pos, *uv, dhen3n(*map(n16, n[:3])), dhen3n(*map(n16, t[:3])),
                           dhen3n(*map(n16, b[:3])))
    if fmt in (2, 3):
        pos, uv, n, t, b = els[:5]
        out = struct.pack('<4H2H3I', *pos, *uv, dhen3n(*map(n16, n[:3])), dhen3n(*map(n16, t[:3])),
                          dhen3n(*map(n16, b[:3])))
        if fmt == 3:
            out += bytes(els[5]) + bytes(els[6])
        return out
    if fmt == 4:
        return struct.pack('<2H', *els[0])
    if fmt == 6:
        # static per-vertex lighting: 5 SH coefficients of 4 bytes, BYTE4N on the 360; MCC keeps each byte biased
        # like the PRT data (s + 127, or s + 126 below zero). Copied raw, the DC terms read negative (black) and the
        # w terms large (overbright): Icebox's instanced geometry is all lit this way.
        out = b''
        for e in els:
            out += bytes(((b - 127) if b >= 127 else (b - 126)) & 0xff for b in e[0].to_bytes(4, 'little'))
        return out
    if fmt == 10:
        # MCC keeps each coefficient biased (s + 127, or s + 126 below zero); the 360 a signed byte
        return bytes(((b - 127) if b >= 127 else (b - 126)) & 0xff for b in els[0])
    if fmt == 11:
        return struct.pack('<3I', *[dec3n(*map(n16, e[:3])) for e in els])
    if fmt == 14:
        return struct.pack('<3f', *els[0])
    if fmt == 20:
        pos, variant, normal, color = els
        # the orientation quaternion: signed bytes on the 360 (retail x, y around 0, z around +60); MCC biases each
        # byte by 127 like the lighting data (x, y around 127, z around 187), which tilted Icebox's litter decorators
        quat = bytes(((b - 127) if b >= 127 else (b - 126)) & 0xff for b in normal)
        return struct.pack('<4H', *pos, variant[0]) + quat + struct.pack('<I', color[0])
    if fmt == 24:
        pos, uv, n = els
        return struct.pack('<4H2HI', *pos, *uv, dhen3n(*map(n16, n[:3])))
    if fmt == 26:
        # water triangle indices: three (mesh vertex, water vertex) pairs; the 360 three SHORT2
        return struct.pack('<6H', *els[0], *els[1], *els[2])
    if fmt == 28:
        # the 360 declaration: eight FLOAT4 (water)
        return struct.pack('<32f', *[x for e in els for x in e])
    if fmt == 27:
        # tessellated water parameters: nine floats (local info, base texcoord); the 360 three FLOAT3. Reactor's
        # faux lightmap failed on it and was dropped, and the map had no lighting
        return struct.pack('<9f', *els[0], *els[1], *els[2])
    raise ValueError('vertex format %d' % fmt)


def convert_vertices(fmt, count, data):
    """MCC vertex data -> (360 stored bytes, 360 stride, MCC stride, 360 element count)"""
    if fmt == 9:
        # ambient PRT: the 360 packs one byte a vertex, four vertices an element, in vertex order as stored
        vals = struct.unpack_from('<%df' % count, data)
        out = bytes(int(round(max(0.0, min(1.0, v)) * 255)) for v in vals)
        out += b'\0' * ((-len(out)) % 4)
        return out, 4, 4, len(out) // 4
    kinds = MCC[fmt]
    stride_in = sum(SIZE[k] for k in kinds)
    if len(data) < count * stride_in:
        raise ValueError('format %d: %d bytes for %d vertices of %d' % (fmt, len(data), count, stride_in))
    stride_out = g.port_geometry_vertex_declaration_stride(fmt)
    if not stride_out: raise ValueError('no 360 declaration for vertex format %d' % fmt)
    out = bytearray()
    for v in range(count):
        o = v * stride_in
        els = []
        for k in kinds:
            els.append(struct.unpack_from(FMT[k], data, o)); o += SIZE[k]
        b = encode(fmt, els)
        if len(b) != stride_out: raise ValueError('format %d: %d bytes, declaration %d' % (fmt, len(b), stride_out))
        out += b
    buf = ctypes.create_string_buffer(bytes(out), len(out))
    rc = g.port_geometry_swap_vertices(fmt, stride_out, count, buf, len(out))
    if rc != 0: raise ValueError('port_geometry_swap_vertices: %d' % rc)
    return buf.raw[:len(out)], stride_out, stride_in, count


def convert_indices(index_size, data):
    n = len(data) // index_size
    buf = ctypes.create_string_buffer(bytes(data), len(data))
    g.port_geometry_swap_indices(index_size, n, buf)
    return buf.raw
