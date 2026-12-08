"""MCC large collision BSPs (LargeCollisionBsps: more than 32767 planes or 2D nodes) written in the port's large
layout (halo-3 include/physics/collision_bsp_large.h), which only the PC build reads:

  bsp3d_nodes       retail 64-bit nodes (front 24 | back 24 | plane 16), the plane read as unsigned
  planes            reordered: every plane a surface or a cluster portal uses first, so those indices stay below 32768
                    and surface plane designators (index | 0x8000 flip), portals and everything reading them stay retail
  leaves            retail
  bsp2d_references  8 bytes: plane designator (index | 0x80000000 flip), 2D node or 0x80000000 | surface (-1 none)
  bsp2d_nodes       20 bytes: plane2d, two children as above
  surfaces, edges, vertices: retail
The bsp3d_nodes header's definition word carries the signature 'lbsp'. Every block goes to the required page (the
port's resource swap walks the two wide blocks there).

A BSP with more than 65536 planes (Beachhead's 73378) takes the wide node layout instead, signature 'lbs2': front 23 |
back 23 | plane 18 (children: node index, 0x400000 | leaf, 0x7fffff none).
"""
import struct

SIGNATURE = 0x6c627370
WIDE_SIGNATURE = 0x6c627332
PAGED = 2


def rawblock(items, fmt, pack, definition=0):
    data = b''.join(struct.pack(fmt, *pack(x)) for x in items)
    return ('rawblock', PAGED, len(items), data, definition)


def node_child(c):
    if c >= 0:
        if c >= 0x800000: raise ValueError('large BSP: 3D node child %d past 24 bits' % c)
        return c
    if c == -1: return 0xffffff
    leaf = c & 0x7fffffff
    if leaf >= 0x800000: raise ValueError('large BSP: leaf %d past 23 bits' % leaf)
    return 0x800000 | leaf


def wide_child(c):
    """a child in the wide layout's 23 bits: node index, 0x400000 | leaf, 0x7fffff none"""
    if c >= 0:
        if c >= 0x400000: raise ValueError('large BSP: 3D node child %d past 22 bits' % c)
        return c
    if c == -1: return 0x7fffff
    leaf = c & 0x7fffffff
    if leaf >= 0x3fffff: raise ValueError('large BSP: leaf %d past 22 bits' % leaf)
    return 0x400000 | leaf


def u16(v, what):
    v = int(v)
    if v == -1: return 0xffff
    if not 0 <= v < 0x10000: raise ValueError('large BSP: %s %d past 16 bits' % (what, v))
    return v


def convert(L, sbsp):
    """L: the MCC LargeCollisionBspBlock tree; sbsp: the structure BSP tag (its cluster portal planes are remapped)"""
    get = lambda name: L[name][2]
    nodes, planes, leaves = get('Bsp3dNodes'), get('Planes'), get('Leaves')
    refs, nodes2d, surfaces = get('Bsp2dReferences'), get('Bsp2dNodes'), get('Surfaces')
    edges, vertices = get('Edges'), get('Vertices')

    # planes: those designators keep 15 bits for first
    first = {s['Plane'] & 0x7fffffff for s in surfaces}
    portals = sbsp.get('ClusterPortals') or []
    first |= {p['PlaneIndex'] for p in portals if p['PlaneIndex'] >= 0}
    order = sorted(first) + [i for i in range(len(planes)) if i not in first]
    if len(first) >= 0x8000: raise ValueError('large BSP: %d surface/portal planes' % len(first))
    wide = len(planes) > 0x10000
    if len(planes) > 0x40000: raise ValueError('large BSP: %d planes' % len(planes))
    remap = {old: new for new, old in enumerate(order)}
    for p in portals:
        if p['PlaneIndex'] >= 0: p['PlaneIndex'] = remap[p['PlaneIndex']]
    if len(surfaces) >= 0x8000: raise ValueError('large BSP: %d surfaces' % len(surfaces))

    def node(n):
        if n['Plane'] < 0: raise ValueError('large BSP: negative 3D node plane')
        if wide:
            return ((wide_child(n['FrontChild']) << 41) | (wide_child(n['BackChild']) << 18) | remap[n['Plane']],)
        return ((node_child(n['FrontChild']) << 40) | (node_child(n['BackChild']) << 16) | remap[n['Plane']],)

    def designator(d):
        return remap[d & 0x7fffffff] | (d & 0x80000000)

    def ref(r):
        return (designator(r['PlaneIndex'] & 0xffffffff), r['Bsp2dNodeIndex'] & 0xffffffff)

    def node2d(n):
        return tuple(n['Plane']) + (n['LeftChild'] & 0xffffffff, n['RightChild'] & 0xffffffff)

    def surface(s):
        d = s['Plane'] & 0xffffffff
        return (remap[d & 0x7fffffff] | (0x8000 if d & 0x80000000 else 0), u16(s['FirstEdge'], 'surface edge'),
                s['Material'], s['BreakableSurfaceSet'], s['BreakableSurface'], s['Flags'] & 0xff,
                s['BestPlaneCalculationVertex'] & 0xff)

    def edge(e):
        return tuple(u16(e[k], 'edge ' + k) for k in ('StartVertex', 'EndVertex', 'ForwardEdge', 'ReverseEdge',
                                                      'LeftSurface', 'RightSurface'))

    def vertex(v):
        return tuple(v['Point']) + (u16(v['FirstEdge'], 'vertex edge'), v['Sink'])

    def leaf(l):
        if l['Bsp2dReferenceCount'] >= 0x10000: raise ValueError('large BSP: leaf reference count')
        return (l['Flags'] & 0xff, l['Flags2'] & 0xff, l['Bsp2dReferenceCount'], l['FirstBsp2dReference'] & 0xffffffff)

    return {
        'Bsp3dNodes': rawblock(nodes, '>Q', node, WIDE_SIGNATURE if wide else SIGNATURE),
        'Planes': rawblock([planes[i] for i in order], '>4f', lambda p: tuple(p['Value'])),
        'Leaves': rawblock(leaves, '>BBHI', leaf),
        'Bsp2dReferences': rawblock(refs, '>II', ref),
        'Bsp2dNodes': rawblock(nodes2d, '>3fII', node2d),
        'Surfaces': rawblock(surfaces, '>HHhhhBB', surface),
        'Edges': rawblock(edges, '>6H', edge),
        'Vertices': rawblock(vertices, '>3fHh', vertex),
    }


# ---- a model of the port's large traversal, to check a converted BSP against the MCC one ----

def unpack(block, fmt):
    _, _, count, data, _ = block
    size = struct.calcsize(fmt)
    return [struct.unpack_from(fmt, data, i * size) for i in range(count)]
