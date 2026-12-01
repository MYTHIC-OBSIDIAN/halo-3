"""render_geometry_api_resource_definition control data (360 big-endian or MCC little-endian), with its fixups
applied: buffer definitions, then the D3DStructures, then the root (4 tag blocks: textures, interleaved textures,
vertex buffers, index buffers) at DefinitionAddress. Encoded addresses: bits 29..31 = 1 definition data,
2 required segment, 3 optional segment; low 29 bits = offset."""
import struct


def apply_fixups(dd, entry, E):
    dd = bytearray(dd)
    for f in entry['FixupLocations']:
        struct.pack_into(E + 'I', dd, f['BlockOffset'], f['Address'][0])
    return bytes(dd)


def parse(dd, entry, E):
    dd = apply_fixups(dd, entry, E)
    root = entry['DefinitionAddress'][0] & 0x1fffffff
    u = lambda o: struct.unpack_from(E + 'I', dd, o)[0]
    out = {'vertex': [], 'index': [], 'textures': u(root), 'interleaved': u(root + 12)}
    for kind, bo in (('vertex', 24), ('index', 36)):
        n, a = u(root + bo), u(root + bo + 4)
        for k in range(n):
            d3d = (a & 0x1fffffff) + 12 * k
            so = u(d3d) & 0x1fffffff
            if kind == 'vertex':
                cnt, fmt, stride = struct.unpack_from(E + 'ihh', dd, so)
                size, _, _, addr, _ = struct.unpack_from(E + 'IIIII', dd, so + 8)
                out['vertex'].append({'count': cnt, 'format': fmt, 'stride': stride, 'size': size, 'addr': addr})
            else:
                fmt = struct.unpack_from(E + 'i', dd, so)[0]
                size, _, _, addr, _ = struct.unpack_from(E + 'IIIII', dd, so + 4)
                out['index'].append({'format': fmt, 'size': size, 'addr': addr})
    return out
