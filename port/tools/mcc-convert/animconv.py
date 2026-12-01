"""MCC (little-endian) animation data -> Xbox 360 (big-endian), by the port's own converter
(port/data/resource_swap.cpp port_resource_swap_animation_data, built as mcc/texlib/libresswap.so), which knows every
codec section (uncompressed static / animated, 8-byte quantized rotations, byte / word keyframes, blend screen) and
the node flags, movement and pill data after them. Each result is checked by converting it back."""
import ctypes, struct

lib = ctypes.CDLL('/home/claude/mcc/texlib/libresswap.so')
lib.port_resource_swap_animation_data.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_uint32, ctypes.c_int,
                                                  ctypes.c_void_p]
lib.port_resource_swap_animation_data.restype = ctypes.c_int


def member_struct(m):
    """the GroupMember (0x30 bytes, host order) the swapper reads its sizes from"""
    s = m['PackedDataSizes']
    b = bytearray(0x30)
    struct.pack_into('<HBB', b, 8, m['FrameCount'] & 0xffff, m['NodeCount'] & 0xff, m['MovementDataType'] & 0xff)
    struct.pack_into('<BBHHHII', b, 0x0c, s['StaticNodeFlags'], s['AnimatedNodeFlags'], s['MovementData'],
                     s['PillOffsetData'], s['StaticDataSize'], s['UncompressedDataSize'], s['CompressedDataSize'])
    return bytes(b)


def swap(m, data, from_be):
    mem = ctypes.create_string_buffer(member_struct(m), 0x30)
    buf = ctypes.create_string_buffer(bytes(data), len(data))
    if not lib.port_resource_swap_animation_data(mem, buf, len(data), from_be, None):
        raise ValueError('animation data the port cannot convert (%d bytes)' % len(data))
    return buf.raw[:len(data)]


def to_360(m, data):
    out = swap(m, data, 0)
    if swap(m, out, 1) != bytes(data):
        raise ValueError('animation data does not convert back')
    return out
