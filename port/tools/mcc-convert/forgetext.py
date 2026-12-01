"""Forge (sandbox) object names: the menu shows a palette entry's name through ui\\halox\\sandbox_ui\\strings, whose
strings sit in the map's own locale tables (matg language packs). A converted map carries its donor's locale, so the
names of objects from other maps' palettes (DLC: golf club, crates, rust walls, shield doors, filters ...) were
blank. Their text is taken from the 360 maps whose sandbox strings have them and added to the donor's tables."""
import glob, hashlib, json, os, struct
from caches import Cache

SANDBOX = 'ui\\halox\\sandbox_ui\\strings'
CACHE = '/home/claude/mcc/maps/forge_text.json'
LANGS = 12


def locale(c):
    """(locale section file offset, section address, matg tree, [(pack, entries [(sid, utf8 bytes)])])"""
    laddr = struct.unpack_from('>I', c.m, 0x47c + 24)[0]
    loff = (laddr + struct.unpack_from('>I', c.m, 0x46c + 12)[0]) & 0xffffffff
    g = c.read_tag(c.index[[k for k in c.index if k[0] == 'matg'][0]])
    packs = []
    for lp in g['LanguagePacks']:
        entries = []
        if lp['StringCount'] and lp['LocaleIndexTableAddress']:
            it = loff + lp['LocaleIndexTableAddress'] - laddr
            dt = loff + lp['LocaleDataIndexAddress'] - laddr
            for i in range(lp['StringCount']):
                sid, off = struct.unpack_from('>Ii', c.m, it + i * 8)
                end = c.m.find(b'\0', dt + off)
                entries.append((sid, bytes(c.m[dt + off:end])))
        packs.append((lp, entries))
    return loff, laddr, g, packs


def source_texts(paths):
    """name -> [utf8 text per language or None], from every map's sandbox strings"""
    if os.path.exists(CACHE):
        return {k: [None if t is None else t.encode('utf8') for t in v] for k, v in json.load(open(CACHE)).items()}
    out = {}
    for p in paths:
        c = Cache(p)
        if ('unic', SANDBOX) not in c.index: continue
        oc = c.read_tag(c.index[('unic', SANDBOX)])['OffsetCounts']
        _, _, _, packs = locale(c)
        for lang, (lp, entries) in enumerate(packs):
            start, count = oc[2 * lang], oc[2 * lang + 1]
            for sid, text in entries[start:start + count]:
                name = c.sid_str(sid)
                slot = out.setdefault(name, [None] * LANGS)
                if slot[lang] is None: slot[lang] = text
        del c
    json.dump({k: [None if t is None else t.decode('utf8') for t in v] for k, v in out.items()}, open(CACHE, 'w'),
              ensure_ascii=False, indent=0)
    return out


def add_names(donor, unic_trees, matg, sid_value, names, texts, note):
    """Rebuilds the donor's locale section with `names` appended to the sandbox strings of every language.
    unic_trees: {name: tree} of the map's unicode string lists (their OffsetCounts shift); matg: the map's globals
    tree (its language packs are rewritten). Returns the new locale section bytes."""
    loff, laddr, _, packs = locale(donor)
    sandbox = unic_trees[SANDBOX]['OffsetCounts']
    out = bytearray()
    align = lambda: out.extend(b'\0' * ((-len(out)) % 0x1000))
    for lang, (lp_donor, entries) in enumerate(packs):
        lp = matg['LanguagePacks'][lang]
        start, count = sandbox[2 * lang], sandbox[2 * lang + 1]
        have = {sid for sid, _ in entries[start:start + count]}
        new = []
        if entries:
            for n in names:
                sid = sid_value(n)
                if sid in have: continue
                t = texts.get(n)
                text = (t[lang] or t[0]) if t else None
                if text is None:
                    if lang == 0: note('Forge name without text in any 360 map', n)
                    continue
                new.append((sid, text)); have.add(sid)
        at = start + count
        if new:
            entries = entries[:at] + new + entries[at:]
            for name, tree in unic_trees.items():
                oc = tree['OffsetCounts']
                if name != SANDBOX and oc[2 * lang + 1] and oc[2 * lang] >= at:
                    oc[2 * lang] += len(new)
            sandbox[2 * lang + 1] += len(new)
            if lang == 0: note('Forge names given text', len(new))
        if not entries:
            continue
        data = bytearray(); table = bytearray()
        for sid, text in entries:
            table += struct.pack('>Ii', sid, len(data)); data += text + b'\0'
        align(); it = len(out); out += table
        align(); dt = len(out); out += data
        lp['StringCount'] = len(entries)
        lp['LocaleTableSize'] = len(data)
        lp['LocaleIndexTableAddress'] = 0x30000000 + it
        lp['LocaleDataIndexAddress'] = 0x30000000 + dt
        lp['IndexTableHash'] = list(hashlib.sha1(bytes(table)).digest())
        lp['StringDataHash'] = list(hashlib.sha1(bytes(data)).digest())
    align()
    return bytes(out)
