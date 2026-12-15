"""Halo 3 tag layouts from TagTool's C# definitions, read as text (nothing of TagTool is run).

layouts(platform) gives, for CacheVersion.Halo3Retail on 'Original' (Xbox 360) or 'MCC', every tag structure's size
and fields at their offsets, by TagTool's own rules (TagFieldEnumerable.Build, TagFieldInfo.GetFieldSize,
CacheVersionDetection.TestAttribute).

A field: (name, offset, size, kind, info)
  kind 'prim'   info = primitive type name ('int', 'float', 'short', 'byte', ...)
       'enum'   info = storage primitive
       'sid'    string id (4)
       'ref'    tag reference (16)
       'block'  info = element struct key
       'data'   tag data (20)
       'struct' info = struct key (inline)
       'array'  info = (element kind, element info, element size, count)
       'pad'    bytes kept as they are
       'raw'    info = special type name (RealPoint3d, ...): a run of floats/ints of `size` bytes
"""
import os, re, sys, functools

ROOT = '/home/claude/ext/TagTool/TagTool'
VERSIONS = ['HaloXbox', 'HaloPC', 'HaloCustomEdition', 'Halo2Alpha', 'Halo2Beta', 'Halo2Xbox', 'Halo2Vista',
            'Halo3Beta', 'Halo3Retail', 'Halo3ODST', 'HaloOnlineED', 'HaloOnline106708', 'HaloOnline235640',
            'HaloOnline301003', 'HaloOnline327043', 'HaloOnline372731', 'HaloOnline416097', 'HaloOnline430475',
            'HaloOnline454665', 'HaloOnline449175', 'HaloOnline498295', 'HaloOnline530605', 'HaloOnline532911',
            'HaloOnline554482', 'HaloOnline571627', 'HaloOnline604673', 'HaloOnline700123', 'HaloReach',
            'HaloReach11883', 'Halo4']
VIDX = {v: i for i, v in enumerate(VERSIONS)}
# MCC_GAME=odst: CacheVersion.Halo3ODST (both platforms); otherwise Halo3Retail
TARGET = VIDX['Halo3ODST' if os.environ.get('MCC_GAME') == 'odst' else 'Halo3Retail']
GEN = {'First': 'gen1', 'Second': 'gen2', 'Third': 'gen3', 'HaloOnline': 'ho', 'Fourth': 'gen4'}


def generation(vi):
    v = VERSIONS[vi]
    if vi <= VIDX['HaloCustomEdition']: return 'gen1'
    if vi <= VIDX['Halo2Vista']: return 'gen2'
    if v.startswith('HaloOnline'): return 'ho'
    if v == 'Halo4': return 'gen4'
    return 'gen3'


# ---------------------------------------------------------------- C# reading
def _safe(body):
    return ''.join('_' if ch in '{}[]()"\\\'' else ch for ch in body)


def strip(src):
    """Comments removed; string and char literals kept with their brackets, quotes and backslashes made harmless."""
    out, i, n = [], 0, len(src)
    while i < n:
        c = src[i]
        if src.startswith('//', i):
            j = src.find('\n', i); i = n if j < 0 else j
        elif src.startswith('/*', i):
            j = src.find('*/', i + 2); i = n if j < 0 else j + 2
        elif c in '@$' and i + 1 < n and (src[i + 1] == '"' or (src[i + 1] in '@$' and i + 2 < n and src[i + 2] == '"')):
            verb = '@' in src[i:i + 2]
            j = src.index('"', i) + 1
            body = []
            while j < n:
                if src[j] == '"':
                    if verb and j + 1 < n and src[j + 1] == '"': j += 2; continue
                    break
                if src[j] == '\\' and not verb: j += 2; continue
                body.append(src[j]); j += 1
            out.append('"' + _safe(''.join(body)) + '"'); i = j + 1
        elif c == '"':
            j = i + 1; body = []
            while j < n and src[j] != '"':
                if src[j] == '\\': j += 2; continue
                body.append(src[j]); j += 1
            out.append('"' + _safe(''.join(body)) + '"'); i = j + 1
        elif c == "'":
            j = i + 1
            while j < n and src[j] != "'":
                j += 2 if src[j] == '\\' else 1
            out.append("'_'"); i = j + 1
        else:
            out.append(c); i += 1
    return ''.join(out)


def match_brace(s, i, o='{', c='}'):
    d = 0
    while i < len(s):
        ch = s[i]
        if ch == '"':
            j = i + 1
            while j < len(s) and s[j] != '"': j += 2 if s[j] == '\\' else 1
            i = j
        elif ch == o: d += 1
        elif ch == c:
            d -= 1
            if d == 0: return i
        i += 1
    raise ValueError('unbalanced')


def split_top(s, sep=','):
    parts, d, cur, q = [], 0, [], False
    for ch in s:
        if ch == '"': q = not q
        if not q:
            if ch in '([{<': d += 1
            elif ch in ')]}>': d -= 1
            elif ch == sep and d == 0:
                parts.append(''.join(cur)); cur = []; continue
        cur.append(ch)
    if ''.join(cur).strip(): parts.append(''.join(cur))
    return [p.strip() for p in parts]


def parse_attrs(text):
    """'[A(x = 1, y = 2)] [B]' -> [('A', {'x': '1', ...}, [positional])]"""
    res = []
    i = 0
    while True:
        i = text.find('[', i)
        if i < 0: break
        j = match_brace(text, i, '[', ']')
        body = text[i + 1:j]
        for one in split_top(body):
            m = re.match(r'([\w.]+)\s*(?:\((.*)\))?\s*$', one, re.S)
            if not m: continue
            name = m.group(1).split('.')[-1]
            if name.endswith('Attribute'): name = name[:-9]
            kw, pos = {}, []
            if m.group(2):
                for a in split_top(m.group(2)):
                    mm = re.match(r'(\w+)\s*=\s*(.*)$', a, re.S)
                    if mm and not a.startswith('"'): kw[mm.group(1)] = mm.group(2).strip()
                    else: pos.append(a)
            res.append((name, kw, pos))
        i = j + 1
    return res


class Type_:
    def __init__(s, kind, name, outer, ns, base, attrs, usings, file):
        s.kind, s.name, s.outer, s.ns, s.base, s.attrs, s.usings, s.file = kind, name, outer, ns, base, attrs, usings, file
        s.fields = []      # (type text, name, attrs)
        s.nested = {}      # simple name -> Type_
        s.enum_base = 'int'
        s.consts = {}

    @property
    def full(s):
        o = s.outer.full + '.' if s.outer else (s.ns + '.' if s.ns else '')
        return o + s.name


TYPES = {}       # full name -> Type_
TOP = {}         # simple name -> [Type_]   (top-level and nested, for fallback)


def parse_file(path):
    src = strip(open(path, encoding='utf-8-sig', errors='replace').read())
    usings = re.findall(r'^\s*using\s+static\s+([\w.]+)\s*;', src, re.M)
    ns = ''
    m = re.search(r'\bnamespace\s+([\w.]+)', src)
    if m: ns = m.group(1)
    parse_body(src, 0, len(src), None, ns, usings, path)


DECL = re.compile(r'((?:\[[^\[\]]*(?:\[[^\[\]]*\][^\[\]]*)*\]\s*)*)'
                  r'((?:(?:public|private|protected|internal|static|sealed|abstract|partial|readonly|new|unsafe|override|virtual|const)\s+)*)'
                  r'(class|struct|enum|interface)\s+(\w+)\s*(?:<[^>{]*>)?\s*(?::\s*([^{]+?))?\s*(?:where[^{]*)?\{', re.S)


def parse_body(src, start, end, outer, ns, usings, path):
    i = start
    while i < end:
        m = DECL.search(src, i, end)
        if not m: break
        # members between i and m.start() belong to outer
        if outer is not None: parse_members(src[i:m.start()], outer)
        attrs, mods, kind, name, base = m.group(1), m.group(2), m.group(3), m.group(4), m.group(5)
        b = m.end() - 1
        e = match_brace(src, b)
        t = Type_(kind, name, outer, ns, (base or '').strip(), parse_attrs(attrs or ''), usings, path)
        if kind == 'enum':
            t.enum_base = (base or 'int').strip()
            t.members = src[b + 1:e]
            val = -1
            for mem in split_top(re.sub(r'\[[^\]]*\]', '', t.members)):
                mm = re.match(r'(\w+)\s*(?:=\s*(.+))?$', mem.strip(), re.S)
                if not mm: continue
                if mm.group(2):
                    try: val = int(eval(re.sub(r'(?<=[0-9a-fA-F])[uUlL]+\b', '', mm.group(2)), {}, {}))
                    except Exception: val = val + 1
                else: val += 1
                t.consts[mm.group(1)] = str(val)
        TYPES[t.full] = t
        TOP.setdefault(name, []).append(t)
        if outer is not None: outer.nested[name] = t
        if kind in ('class', 'struct'):
            parse_body(src, b + 1, e, t, ns, usings, path)
        i = e + 1
    if outer is not None and i < end: parse_members(src[i:end], outer)


FIELD = re.compile(r'((?:\[[^\[\]]*(?:\[[^\[\]]*\][^\[\]]*)*\]\s*)*)\bpublic\s+((?:readonly\s+|new\s+)*)([\w.<>\[\], ?]+?)\s+(\w+)\s*(=[^;]*)?;', re.S)


def parse_members(text, owner):
    # drop method/property bodies: remove every {...} at this level
    out, d, i = [], 0, 0
    while i < len(text):
        ch = text[i]
        if ch == '{':
            d += 1
        elif ch == '}':
            d -= 1; i += 1
            if d == 0: out.append(' __BODY__;')
            continue
        if d == 0: out.append(ch)
        i += 1
    flat = ''.join(out)
    for m in FIELD.finditer(flat):
        attrs, typ, name = m.group(1), m.group(3).strip(), m.group(4)
        pre = flat[max(0, m.start() - 0):m.start()]
        if re.search(r'\b(static|const)\b', m.group(0).split(name)[0].split(']')[-1]):
            cm = re.search(r'\bconst\s+\w+\s+(\w+)\s*=\s*([^;]+);', m.group(0))
            if cm: owner.consts[cm.group(1)] = cm.group(2)
            continue
        if '(' in typ or typ in ('return', 'else') or name == '__BODY__' or 'this[' in typ: continue
        if m.group(5) and m.group(5).startswith('=>'): continue
        owner.fields.append((typ, name, parse_attrs(attrs or '')))
    for cm in re.finditer(r'\bconst\s+\w+\s+(\w+)\s*=\s*([^;]+);', flat):
        owner.consts[cm.group(1)] = cm.group(2)


def load():
    if TYPES: return
    for dp, dn, fn in os.walk(ROOT):
        rel = os.path.relpath(dp, ROOT)
        if re.search(r'Definitions[/\\](Gen1|Gen2|Gen4)', rel) or rel.startswith(('Commands', 'obj', 'bin')): continue
        for f in fn:
            if f.endswith('.cs'): parse_file(os.path.join(dp, f))


# ---------------------------------------------------------------- resolution
def resolve(name, ctx):
    """Type_ for a (possibly qualified) type name seen inside ctx (a Type_), or None."""
    name = name.strip()
    if name.startswith('TagTool.'):
        if name in TYPES: return TYPES[name]
    if '.' in name and ('TagTool.' + name) in TYPES: return TYPES['TagTool.' + name]
    parts = name.split('.')
    first = parts[0]
    t = None
    c = ctx
    while c is not None and t is None:           # nested in the context, its outers, and their bases
        k = c
        seen = set()
        while k is not None and t is None and id(k) not in seen:
            seen.add(id(k))
            if first in k.nested: t = k.nested[first]
            k = resolve(k.base.split(',')[0].split('<')[0], k.outer) if k.base and k.kind != 'enum' and k.base.split(',')[0].strip() not in ('TagStructure',) else None
        c = c.outer
    if t is None and ctx is not None:
        for u in ctx.usings:
            ut = TYPES.get(u)
            if ut and first in ut.nested: t = ut.nested[first]; break
    if t is None:
        cands = [x for x in TOP.get(first, []) if x.outer is None]
        if ctx is not None:
            same = [x for x in cands if x.ns == ctx.ns]
            if same: cands = same
        pref = [x for x in cands if x.ns in ('TagTool.Tags.Definitions', 'TagTool.Common', 'TagTool.Tags')]
        t = (pref or cands or [None])[0]
        if t is None:
            cands = TOP.get(first, [])
            t = cands[0] if len(cands) == 1 else None
    for p in parts[1:]:
        if t is None: return None
        t = t.nested.get(p)
    return t


def ev_version(s):
    s = s.strip()
    m = re.search(r'CacheVersion\.(\w+)', s)
    if m: return VIDX.get(m.group(1), None)
    m = re.match(r'(\w+)$', s)
    return VIDX.get(m.group(1), None) if m else None


def flags_of(kw):
    f = kw.get('Flags', '')
    return set(re.findall(r'\b(Runtime|Padding|Pointer|Short|Label|Hidden|Fraction|GlobalMaterial|Uncompressed)\b', f))


def platform_ok(v, plat):
    if v is None: return True
    m = re.search(r'(?:CachePlatform\.)?(\w+)$', v.strip())
    p = m.group(1) if m else 'All'
    return p == 'All' or p == plat


def attr_ok(kw, plat):
    if 'BuildType' in kw and 'TagsBuild' in kw['BuildType']: return False
    if not platform_ok(kw.get('Platform'), plat): return False
    if 'Gen' in kw:
        m = re.search(r'CacheGeneration\.(\w+)', kw['Gen'])
        if m and GEN.get(m.group(1)) != generation(TARGET): return False
    if 'Version' in kw:
        v = ev_version(kw['Version'])
        if v is not None and v != TARGET: return False
    lo, hi = kw.get('MinVersion'), kw.get('MaxVersion')
    lo = ev_version(lo) if lo else None
    hi = ev_version(hi) if hi else None
    if lo is not None and TARGET < lo: return False
    if hi is not None and TARGET > hi: return False
    return True


def ev_int(expr, ctx):
    expr = re.sub(r'^\((?:int|uint|short)\)', '', expr.strip()).strip()
    try:
        return int(eval(re.sub(r'(?<=[0-9a-fA-F])[uUlL]+\b', '', expr), {}, {}))
    except Exception:
        pass
    m = re.match(r'([\w.]+)$', expr)
    if m:
        parts = m.group(1).split('.')
        c = resolve('.'.join(parts[:-1]), ctx) if len(parts) > 1 else ctx
        while c is not None:
            if parts[-1] in c.consts: return ev_int(c.consts[parts[-1]], c)
            c = c.outer
    raise ValueError('cannot evaluate %r in %s' % (expr, ctx.full if ctx else None))


PRIM = {'bool': 1, 'sbyte': 1, 'byte': 1, 'char': 2, 'short': 2, 'ushort': 2, 'int': 4, 'uint': 4, 'float': 4,
        'long': 8, 'ulong': 8, 'double': 8, 'decimal': 16, 'Int16': 2, 'UInt16': 2, 'Int32': 4, 'UInt32': 4,
        'Single': 4, 'Byte': 1, 'SByte': 1, 'Int64': 8, 'UInt64': 8, 'Boolean': 1}
RAW = {'Angle': 4, 'ArgbColor': 4, 'Point2d': 4, 'VertexShaderReference': 4, 'PixelShaderReference': 4,
       'StructureSurfaceToTriangleMapping': 4, 'Rectangle2d': 8, 'RealEulerAngles2d': 8, 'RealPoint2d': 8,
       'RealVector2d': 8, 'RealRgbColor': 12, 'RealEulerAngles3d': 12, 'RealPoint3d': 12, 'RealVector3d': 12,
       'RealPlane2d': 12, 'RealArgbColor': 16, 'RealRgbaColor': 16, 'RealQuaternion': 16, 'RealPlane3d': 16,
       'RealBoundingBox': 24, 'RealRectangle3d': 24, 'RealMatrix4x3': 48, 'DatumHandle': 4, 'Tag': 4,
       'CacheAddress': 4, 'IndexBufferIndex': 2}
RAW_UNIT = {'Rectangle2d': 2, 'Point2d': 2, 'ArgbColor': 1, 'IndexBufferIndex': 2, 'DatumHandle': 2}


class Layouts:
    def __init__(s, plat):
        load()
        s.plat = plat
        s.structs = {}   # key (full name) -> {'size': n, 'fields': [...], 'group': fourcc or None, 'name': ...}
        s.errors = []

    def struct_attr(s, t):
        cands = [kw for (n, kw, pos) in t.attrs if n == 'TagStructure']
        for kw in cands:
            if attr_ok(kw, s.plat): return kw
        return None

    def enum_storage(s, t, kw_field):
        if 'EnumType' in kw_field:
            m = re.search(r'typeof\((\w+)\)', kw_field['EnumType'])
            if m: return m.group(1)
        b = t.enum_base.split(',')[0].strip() if t.enum_base else 'int'
        return b if b in PRIM else 'int'

    def field(s, typ, kw, ctx):
        """(size, kind, info) for a field of C# type `typ` in ctx."""
        fl = flags_of(kw)
        if 'Runtime' in fl: return 0, None, None
        length = ev_int(kw['Length'], ctx) if 'Length' in kw else 0
        if 'Pointer' in fl: return 4, 'prim', 'uint'
        typ = typ.replace(' ', '')
        if typ.endswith('?'): typ = typ[:-1]
        if typ in PRIM: return PRIM[typ], 'prim', typ
        if typ in ('StringId',): return 4, 'sid', None
        if typ == 'CachedTag': return (4, 'prim', 'uint') if 'Short' in fl else (16, 'ref', None)
        if typ in ('PlatformUnsignedValue', 'PlatformSignedValue'):
            return (8, 'prim', 'ulong') if s.plat == 'MCC' else (4, 'prim', 'uint')
        if typ == 'TagData' or (typ == 'byte[]' and not length): return 20, 'data', None
        if typ == 'string':
            uni = 'Unicode' in kw.get('CharSet', '')
            return (length * 2 if uni else length), 'pad', 'string'
        if typ in RAW: return RAW[typ], 'raw', typ
        m = re.match(r'(?:List|TagBlock)<(.+)>$', typ)
        if m:
            et = s.resolve_struct(m.group(1), ctx)
            return 12, 'block', et
        m = re.match(r'Bounds<(.+)>$', typ)
        if m:
            sz, k, inf = s.field(m.group(1), {}, ctx)
            return sz * 2, 'array', (k, inf, sz, 2)
        m = re.match(r'FlagBits<(.+)>$', typ)
        if m:
            st = s.enum_storage(resolve(m.group(1), ctx) or Type_('enum', '', None, '', '', [], [], ''), kw)
            return PRIM[st], 'enum', st
        if typ.endswith('[]'):
            et = typ[:-2]
            if 'Padding' in fl and et == 'byte': return length, 'pad', None
            sz, k, inf = s.field(et, {k2: v for k2, v in kw.items() if k2 not in ('Length',)}, ctx)
            if not length: raise ValueError('array without Length: %s in %s' % (typ, ctx.full))
            return sz * length, 'array', (k, inf, sz, length)
        t = resolve(typ, ctx)
        if t is None: raise ValueError('unknown type %s in %s' % (typ, ctx.full if ctx else '?'))
        if t.kind == 'enum':
            st = s.enum_storage(t, kw)
            return PRIM[st], 'enum', st
        key = s.build(t)
        return s.structs[key]['size'], 'struct', key

    def resolve_struct(s, name, ctx):
        name = name.strip()
        if name in PRIM: return ('prim', name)
        if name in RAW: return ('raw', name)
        if name == 'StringId': return ('sid', None)
        if name == 'CachedTag': return ('ref', None)
        t = resolve(name, ctx)
        if t is None: raise ValueError('unknown block type %s in %s' % (name, ctx.full))
        if t.kind == 'enum': return ('enum', s.enum_storage(t, {}))
        return s.build(t)

    def chain(s, t):
        out = []
        k = t
        while k is not None:
            out.append(k)
            b = k.base.split(',')[0].strip() if k.base else ''
            b = b.split('<')[0]
            if not b or b in ('TagStructure', 'object'): break
            nb = resolve(b, k.outer if k.outer else k)
            if nb is None or nb is k: break
            k = nb
        return out

    def build(s, t):
        key = t.full
        if key in s.structs: return key
        s.structs[key] = {'size': 0, 'fields': [], 'group': None, 'name': t.name, 'building': True}
        total = 0
        group = None
        types = []
        for k in s.chain(t):
            a = s.struct_attr(k)
            if a is not None:
                types.append(k)
                total += ev_int(a.get('Size', '0'), k)
                if group is None and 'Tag' in a: group = a['Tag'].strip('"')
        fields = []
        off = 0
        for k in reversed(types):
            for typ, name, attrs in k.fields:
                kws = [kw for (n, kw, pos) in attrs if n == 'TagField']
                kw = None
                for c in kws:
                    if attr_ok(c, s.plat): kw = c; break
                if kw is None:
                    if kws: continue      # every TagField attribute excludes this target
                    kw = {}
                if not attr_ok(kw, s.plat): continue
                try:
                    sz, kind, info = s.field(typ, kw, k)
                except Exception as e:
                    s.errors.append('%s.%s: %s' % (key, name, e)); sz, kind, info = 0, None, None
                if kind is None and sz == 0: continue
                al = ev_int(kw['Align'], k) if 'Align' in kw else 0
                if not al and typ.strip() in ('PlatformUnsignedValue', 'PlatformSignedValue'):
                    al = 8 if s.plat == 'MCC' else 4
                if al: off = (off + al - 1) & ~(al - 1)
                fields.append((name, off, sz, kind, info))
                off += sz
        if off != total and types:
            s.errors.append('size %s: fields 0x%x, declared 0x%x' % (key, off, total))
        s.structs[key] = {'size': total if types else off, 'fields': fields, 'group': group, 'name': t.name,
                          'fields_size': off}
        if key == 'TagTool.Cache.Resources.PredictionMoleculeKey':
            # the cache files hold 12 bytes a key, the owner as a tag datum (the 360's
            # tag_resource_cache_initialize_hash_table reads them 12 bytes apart), not TagTool's 24-byte reference
            s.structs[key] = {'size': 12, 'fields': [('Owner', 0, 4, 'prim', 'uint'), ('FirstValue', 4, 4, 'prim', 'int'),
                                                     ('SecondValue', 8, 4, 'prim', 'int')],
                              'group': None, 'name': t.name, 'fields_size': 12}
        return key

    def groups(s):
        out = {}
        for t in list(TYPES.values()):
            if t.kind != 'class' or not t.full.startswith('TagTool.') or t.outer is not None: continue
            a = s.struct_attr(t)
            if a is None or 'Tag' not in a: continue
            k = s.build(t)
            g = a['Tag'].strip('"')
            if g not in out or t.full.startswith('TagTool.Tags.Definitions.'): out[g] = k
        return out


@functools.lru_cache(None)
def layouts(plat):
    L = Layouts(plat)
    L.group_map = L.groups()
    if plat == 'Original' and TARGET == VIDX['Halo3ODST']:
        # ODST groups TagTool has no definition of: from Assembly's ODST plugins (asmfix.py)
        import asmfix
        L.asm_added = asmfix.add_missing_groups(L, 'ODST', ('fwtg', 'spda'))
    if plat == 'MCC' and TARGET == VIDX['Halo3ODST']:
        # TagTool lacks some MCC ODST structures: corrected from Assembly's ODST / ODST MCC plugins (asmfix.py)
        import asmfix
        L.asm_fixed = asmfix.apply(layouts('Original'), L)
        asmfix.apply_manual(L)
    return L


if __name__ == '__main__':
    for p in ('Original', 'MCC'):
        L = layouts(p)
        print(p, 'groups', len(L.group_map), 'structs', len(L.structs), 'errors', len(L.errors))
        for e in L.errors[:40]: print('  ', e)
