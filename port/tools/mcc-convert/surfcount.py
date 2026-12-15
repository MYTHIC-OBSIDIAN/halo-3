"""MCC ODST keeps no per-surface table for its BSPs' and instances' surface-to-triangle mapping (the 360 has one:
StructureSurface, first mapping index and count). A collision surface's triangle count, checked on retail ODST sc100
(29671 of 29675 instance surfaces): none for an invisible surface, its polygon's (vertices - 2) twice for a two-sided
one, else once. Earlier note: hypothesis: a collision surface's triangle count in the surface-to-triangle mapping = its polygon's vertex count - 2.
Checked on a retail ODST 360 BSP's instances (SurfacePlanes known), then summed on an MCC instance."""
import sys
def poly_sizes(ci):
    surfaces, edges = ci['Surfaces'][2], ci['Edges'][2]
    out = []
    for si, s in enumerate(surfaces):
        e0 = s['FirstEdge']; e = e0; n = 0
        while True:
            n += 1
            ed = edges[e]
            e = ed['ForwardEdge'] if ed['LeftSurface'] == si else ed['ReverseEdge']
            if e == e0 or n > 1000: break
        out.append(n)
    return out


def surface_counts(ci):
    """each surface's triangle count: none for an invisible surface (flag 2), its polygon's triangles twice over for a
    two-sided one (flag 1), else once"""
    out = []
    for n, s in zip(poly_sizes(ci), ci['Surfaces'][2]):
        f = s['Flags']
        out.append(0 if f & 2 else (2 if f & 1 else 1) * (n - 2))
    return out


def swap_mapping(entries):
    """MCC's mapping entries (little-endian: part << 16 | triangle) in the 360's order (triangle << 16 | part)"""
    out = []
    for e in entries:
        v = e[0] if isinstance(e, tuple) else e
        out.append((((v & 0xffff) << 16) | (v >> 16),))
    return out


def surface_planes(ci, mapping_len):
    """the per-surface table for collision geometry `ci`; None when its counts do not add up to the mapping's length"""
    counts = surface_counts(ci)
    if sum(counts) != mapping_len: return None
    out, first = [], 0
    for n in counts:
        out.append({'FirstSurfaceToTriangleMappingIndex': first if n else 0, 'SurfaceToTriangleMappingCount': n})
        first += n
    return out
