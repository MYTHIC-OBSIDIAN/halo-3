"""MCC ODST layouts corrected from Assembly's plugins (XboxChaos/Assembly, src/Assembly/Plugins/ODST and ODSTMCC: XML,
read as data). TagTool lacks some MCC ODST structures (unit: no ODST MCC variant, so a biped read without its unit
fields); where it does, its MCC offsets are kept.

For a group with both plugins: each TagTool field's 360 ODST offset is looked up in the ODST plugin (the element
covering it, by name and how many same-named elements precede it), and the same element in the ODST MCC plugin gives
its MCC offset. Blocks are followed into their elements. A field with no counterpart is left out of the MCC layout
(read as missing).
"""
import os, sys, xml.etree.ElementTree as ET

PLUGINS = '/home/claude/ext/asm/Assembly/src/Assembly/Plugins'
SIZES = {'int8': 1, 'uint8': 1, 'enum8': 1, 'flags8': 1, 'int16': 2, 'uint16': 2, 'enum16': 2, 'flags16': 2,
         'int32': 4, 'uint32': 4, 'float32': 4, 'enum32': 4, 'flags32': 4, 'stringid': 4, 'degree': 4,
         'undefined': 4, 'datum': 4, 'color32': 4, 'tag': 4, 'uint64': 8, 'tagref': 16, 'dataref': 20,
         'tagblock': 12, 'rangef': 8, 'ranged': 8, 'range16': 4, 'range': 8, 'vector3': 12, 'point3': 12,
         'degree3': 12, 'point2': 8, 'vector2': 8, 'degree2': 8, 'rect16': 8, 'quat16': 8, 'plane3': 16,
         'plane2': 12, 'vector4': 16, 'point16': 4, 'shader': 4, 'unic': 0}


class Elem:
    __slots__ = ('kind', 'name', 'off', 'size', 'children', 'esize')

    def __init__(self, kind, name, off, size, children=None, esize=0):
        self.kind, self.name, self.off, self.size, self.children, self.esize = kind, name, off, size, children, esize


def _num(s):
    return int(s, 0) if s else 0


def _elems(node):
    out = []
    for e in node:
        k = e.tag.lower()
        if k in ('revisions', 'comment', 'option', 'bit', 'revision'): continue
        if 'offset' not in e.attrib: continue
        off = _num(e.attrib['offset'])
        if k == 'tagblock':
            out.append(Elem(k, e.attrib.get('name', ''), off, 12, _elems(e), _num(e.attrib.get('elementSize'))))
            continue
        if k in ('ascii', 'string', 'hexstring', 'data'):
            size = _num(e.attrib.get('length', e.attrib.get('size', '0')))
        elif k == 'colorf':
            size = 16 if ('a' in e.attrib.get('format', 'rgb') or e.attrib.get('alpha', '').lower() == 'true') else 12
        else:
            size = SIZES.get(k)
            if size is None: continue
        out.append(Elem(k, e.attrib.get('name', ''), off, size))
    out.sort(key=lambda x: x.off)
    return out


def plugin(game, group):
    p = os.path.join(PLUGINS, game, group.replace('*', '_') + '.xml')
    if not os.path.exists(p): return None
    root = ET.parse(p).getroot()
    return Elem('root', group, 0, _num(root.attrib.get('baseSize')), _elems(root), _num(root.attrib.get('baseSize')))


def _covering(elems, off):
    best = None
    for i, e in enumerate(elems):
        if e.off <= off < e.off + max(e.size, 1): best = i
    return best


def _counterpart(e_list, i, m_list):
    """the MCC element matching ODST element e_list[i]: same name, same ordinal among same-named elements"""
    e = e_list[i]
    ordinal = sum(1 for x in e_list[:i] if x.name == e.name and x.kind == e.kind)
    same = [x for x in m_list if x.name == e.name and x.kind == e.kind]
    if ordinal < len(same): return same[ordinal]
    same = [x for x in m_list if x.name == e.name]
    return same[ordinal] if ordinal < len(same) else None


def fix_struct(L360, LMCC, key, a360, amcc, base360, basemcc, fixes, depth=0):
    """the MCC layout of TagTool struct `key` whose 360 fields start at base360 in the ODST plugin element list a360
    (and at basemcc in the MCC one): fixes[key] = list of fields with MCC offsets, size."""
    if depth > 30: return
    out = []
    for name, off, size, kind, info in L360.structs[key]['fields']:
        i = _covering(a360, base360 + off)
        if i is None: continue
        e = a360[i]; m = _counterpart(a360, i, amcc)
        if m is None: continue
        delta = base360 + off - e.off
        moff = m.off + delta - basemcc
        if kind == 'block' and isinstance(info, tuple):
            if e.kind != 'tagblock' or m.kind != 'tagblock' or delta: continue
            out.append((name, moff, size, kind, info))
        elif kind == 'block':
            if e.kind != 'tagblock' or m.kind != 'tagblock' or delta: continue
            if info not in fixes:
                fixes[info] = None
                fix_struct(L360, LMCC, info, e.children, m.children, 0, 0, fixes, depth + 1)
                if fixes[info] is not None: fixes[info]['size'] = m.esize
            out.append((name, moff, size, kind, info))
        elif kind == 'struct':
            if info not in fixes:
                fixes[info] = None
                fix_struct(L360, LMCC, info, a360, amcc, base360 + off, basemcc + moff, fixes, depth + 1)
                if fixes[info] is not None:
                    fixes[info]['size'] = L360.structs[info]['size']
            out.append((name, moff, size, kind, info))
        else:
            out.append((name, moff, size, kind, info))
    fixes[key] = {'fields': out, 'size': None}


def group_fixes(L360, LMCC, group):
    a360, amcc = plugin('ODST', group), plugin('ODSTMCC', group)
    if a360 is None or amcc is None: return None
    fixes = {}
    key = L360.group_map[group]
    fix_struct(L360, LMCC, key, a360.children, amcc.children, 0, 0, fixes)
    fixes[key]['size'] = amcc.esize
    return {k: v for k, v in fixes.items() if v is not None}


def compare(L360, LMCC, fixes):
    """struct key -> list of (field, TagTool MCC offset, plugin MCC offset) that differ, and size differences"""
    diffs = {}
    for key, fx in fixes.items():
        st = LMCC.structs.get(key)
        mine = {f[0]: f[1] for f in st['fields']} if st else {}
        d = [(n, mine.get(n), o) for n, o, *_ in fx['fields'] if mine.get(n) != o]
        if d or (st and fx['size'] and st['size'] != fx['size']):
            diffs[key] = (st['size'] if st else None, fx['size'], d)
    return diffs


if __name__ == '__main__':
    sys.path.insert(0, '/home/claude/mcc/tt')
    os.environ['MCC_GAME'] = 'odst'
    from layout import layouts
    L360, LMCC = layouts('Original'), layouts('MCC')
    for g in sys.argv[1:]:
        fx = group_fixes(L360, LMCC, g)
        if fx is None: print(g, 'no plugin pair'); continue
        diffs = compare(L360, LMCC, fx)
        print('==', g, 'structs', len(fx), 'differing', len(diffs))
        for k, (s1, s2, d) in list(diffs.items())[:12]:
            print('  %s size tagtool %s plugin %s; %d fields differ, first %s' % (
                k.replace('TagTool.Tags.Definitions.', ''), hex(s1) if s1 else s1, hex(s2) if s2 else s2, len(d),
                [(n, hex(a) if a is not None else a, hex(b)) for n, a, b in d[:3]]))


def apply(L360, LMCC):
    """MCC ODST: replace the TagTool MCC structures the plugins show to be wrong (missing, empty, or of another size
    than the ODST MCC plugin's) by the plugin-derived ones. A structure several groups use takes the fix of the group
    it belongs to (its key under that group's own structure), else the first."""
    groups = sorted(f[:-4].replace('_', '*') if f[:-4] == 'snd_' else f[:-4]
                    for f in os.listdir(os.path.join(PLUGINS, 'ODSTMCC')) if f.endswith('.xml'))
    chosen = {}
    for g in groups:
        if g not in L360.group_map: continue
        try:
            fx = group_fixes(L360, LMCC, g)
        except Exception:
            continue
        if not fx: continue
        own = L360.group_map[g]
        for k, v in fx.items():
            if not v['size']: continue
            mine = k == own or k.startswith(own + '.')
            if k not in chosen or (mine and not chosen[k][0]): chosen[k] = (mine, v, g)
    applied = []
    for k, (mine, v, g) in chosen.items():
        st = LMCC.structs.get(k)
        if st and st['size'] == v['size'] and st['fields']: continue
        # a structure another group's plugin describes (coll's havok shapes, say) is taken only where TagTool has
        # none: coll's made the physics models' mopp shapes 0x20 bytes where MCC ODST's are 0x40 (TagTool's), and every
        # mopp shape after the first was read out of step (a building's elevator: a child shape out of range, a crash)
        if not mine and st and st['fields'] and st['size']: continue
        new = dict(st) if st else {'group': None, 'name': k}
        new.update(fields=v['fields'], size=v['size'], fields_size=v['size'], fixed_from=g)
        LMCC.structs[k] = new
        applied.append(k)
    for g in groups:
        if g in L360.group_map and g not in LMCC.group_map:
            LMCC.group_map[g] = L360.group_map[g]
    return applied


# Structures no plugin covers, measured on the Digsite maps' own data (resource definitions):
# InstancedGeometryBlock (StructureBspTagResources.InstancedGeometry): 0xb8 bytes in MCC ODST (as on the 360), not
# TagTool's MCC 0xc4: it has SmallSurfacesPlanes (0x98) and SurfacePlanes (0xa4) but no Planes block (the surface to
# triangle mapping); MeshIndex, CompressionIndex 0xb0, 0xb2, GlobalLightmapResolutionScale 0xb4.
MANUAL = {
    # a physics model's mopp shapes: 0x40 apart in MCC ODST (TagTool's MCC 0x3c leaves every one after the first read 4
    # bytes out of step; Rooftops' elevator)
    'TagTool.Havok.CMoppBvTreeShape': (0x40, {}),
    'TagTool.Geometry.BspCollisionGeometry.InstancedGeometryBlock': (0xb8, {
        'Planes': None, 'MeshIndex': 0xb0, 'CompressionIndex': 0xb2, 'GlobalLightmapResolutionScale': 0xb4}),
}
# ... and its block at 0xa4 is not the surfaces' (first triangle, count) pairs TagTool's MCC layout reads there (8
# bytes each) but the surface-to-triangle mapping itself (4 bytes each: Underground's last instance ran past the
# resource's end read as 8): read as Planes; MCC ODST has no per-surface table (the block at 0x98 is always empty), the
# converter rebuilds it (convert.py: odst_surface_planes)
RENAMED = {
    'TagTool.Geometry.BspCollisionGeometry.InstancedGeometryBlock': {
        'SurfacePlanes': ('Planes', 4, 'block', ('raw', 'StructureSurfaceToTriangleMapping')),
        'SmallSurfacesPlanes': ('SurfacePlanes', 12, 'block', 'TagTool.Geometry.BspCollisionGeometry.SmallSurfacesPlanes')},
}


def apply_manual(LMCC):
    for key, (size, moved) in MANUAL.items():
        st = LMCC.structs.get(key)
        if not st: continue
        st = dict(st)
        ren = RENAMED.get(key, {})
        st['fields'] = [((ren[n][0], moved.get(n, o), 12, ren[n][2], ren[n][3]) if n in ren else (n, moved.get(n, o), sz, k, i))
                        for n, o, sz, k, i in st['fields'] if not (n in moved and moved[n] is None)]
        st['size'] = st['fields_size'] = size
        LMCC.structs[key] = st


PRIM_OF = {'int8': 'sbyte', 'uint8': 'byte', 'enum8': 'byte', 'flags8': 'byte', 'int16': 'short', 'uint16': 'ushort',
           'enum16': 'short', 'flags16': 'ushort', 'int32': 'int', 'uint32': 'uint', 'float32': 'float',
           'enum32': 'int', 'flags32': 'uint', 'degree': 'float', 'undefined': 'uint', 'datum': 'uint',
           'color32': 'uint', 'tag': 'uint', 'uint64': 'ulong'}


def _plugin_struct(L, key, elems, size):
    """a layout structure (L.structs[key]) built from plugin elements; bytes no element covers are kept as bytes"""
    fields, pos, seen = [], 0, {}
    def gap(upto):
        if upto > pos: fields.append(('_gap%x' % pos, pos, upto - pos, 'array', ('prim', 'byte', 1, upto - pos)))
    for e in elems:
        if e.off < pos or e.off + e.size > size: continue
        gap(e.off)
        n = e.name.replace(' ', '') or 'Unnamed'
        seen[n] = seen.get(n, 0) + 1
        if seen[n] > 1: n += str(seen[n])
        if e.kind == 'tagblock':
            ck = key + '.' + n
            _plugin_struct(L, ck, e.children, e.esize)
            fields.append((n, e.off, 12, 'block', ck))
        elif e.kind == 'tagref': fields.append((n, e.off, 16, 'ref', None))
        elif e.kind == 'stringid': fields.append((n, e.off, 4, 'sid', None))
        elif e.kind == 'dataref': fields.append((n, e.off, 20, 'data', None))
        elif e.kind in PRIM_OF: fields.append((n, e.off, e.size, 'prim', PRIM_OF[e.kind]))
        else: fields.append((n, e.off, e.size, 'array', ('prim', 'byte', 1, e.size)))
        pos = e.off + e.size
    gap(size)
    L.structs[key] = {'size': size, 'fields': fields, 'group': None, 'name': key, 'fields_size': size}


def add_missing_groups(L, game, groups):
    """groups TagTool has no definition of (ODST's fwtg, spda): layouts from the plugin, under the key
    'Assembly.<game>.<group>'"""
    added = []
    for g in groups:
        if g in L.group_map: continue
        p = plugin(game, g)
        if p is None: continue
        key = 'Assembly.%s.%s' % (game, g)
        _plugin_struct(L, key, p.children, p.esize)
        L.group_map[g] = key
        added.append(g)
    return added
