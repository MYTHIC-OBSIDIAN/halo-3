"""Per-bitmap texture size caps for one MCC map, within a memory budget.

usage: texbudget.py <mcc map> <required MB now> <map file bytes now> [budget MB] [file limit MB]

MCC textures are converted at most 512 on a side (build360.MAX_TEXTURE_SIZE) so a map's required resources fit the
memory the game was tested with. This raises bitmaps' caps a step (x2) at a time, every bitmap one step before any
takes a second, the cheapest first within a step, while the map's required resource memory stays within the budget
(the largest converted map's, Skybridge's and Diamondback's 266 MB) and its file within the cache slot (400 MB).
Writes /home/claude/mcc/texcaps/<scenario>.json: {bitmap tag path: cap}; convert.py reads it.
"""
import json, os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from caches import Cache
from mccres import MccResources, SharedVersionMismatch
from plan import plan
import build360, texconv

MB = 1 << 20


NOT_COLOUR = ('zbump', '_bump', 'material_texture', '_spec', '_mask', 'cmask', '_sf', '_hm', '_em', '_illum', 'control',
              'blend', 'lightmap', 'cubemap', 'noise')


def is_colour(name):
    leaf = name.split('\\')[-1].lower()
    return not any(s in leaf for s in NOT_COLOUR)


def cost(fmt, typ, w, h, depth, levels, cap):
    """(required, optional) bytes of an image converted with this cap"""
    layers = 6 if typ == 2 else (depth if typ == 3 else 1)
    while max(w, h) > cap and levels > 1 and typ != 1:
        w, h, levels = max(1, w >> 1), max(1, h >> 1), levels - 1
    lv = texconv.dx11_levels(fmt, w, h, 1, levels, layers)
    total = sum(x[3] for x in lv) * layers
    top = lv[0][3] * layers
    if levels > 1 and top >= texconv.SPLIT_MINIMUM:
        return total - top, top
    return total, 0


def main():
    path, req_now, file_now = sys.argv[1], float(sys.argv[2]) * MB, int(sys.argv[3])
    budget = float(sys.argv[4]) * MB if len(sys.argv) > 4 else 264.0 * MB
    file_limit = float(sys.argv[5]) * MB if len(sys.argv) > 5 else 380.0 * MB
    decided, S, m = plan(path, 'sidewinder')
    mr = MccResources(m)
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from convert import Converter
    sky = Converter.find_sky_bitmaps(type('X', (), {'mcc': m})(), [k for k in m.index if k[0] == 'scnr'][0])
    images = {}                                  # tag -> [(fmt, typ, w, h, depth, levels)]
    # textures no MCC map has, taken from Halo Online (overrides_ho): the baseline was measured with placeholders in
    # their place, so their cost at the 512 cap is added to it
    ho_path = '/home/claude/mcc/overrides_ho/manifest.json'
    ho = json.load(open(ho_path)) if os.path.exists(ho_path) else {}
    ho_base = [0, 0]
    seen_ho = set()
    for ref, (src, _) in decided.items():
        if ref[0] != 'bitm' or src != 'mcc' or ref in sky or ref not in m.index: continue
        t = m.read_tag(m.index[ref])
        hw = t.get('HardwareTextures', [])
        out = []
        for k, img in enumerate(t['Images']):
            if k >= len(hw) or img['Format'] not in texconv.BLOCK: continue
            d = hw[k]['Gen3ResourceID'][0]
            mdd = None
            if d != 0xffffffff and mr.entry(d)['SegmentIndex'] >= 0:
                mdd = mr.definition(d)
            if not mdd:
                e = ho.get(ref[1]) if k == 0 else None
                if e is None or ref[1] in seen_ho: continue
                seen_ho.add(ref[1])
                i = (e['fmt'], 0, e['w'], e['h'], 1, e['levels'])
                r0, o0 = cost(*i, build360.MAX_TEXTURE_SIZE)
                ho_base[0] += r0; ho_base[1] += o0
                out.append(i)
                continue
            w, h = struct.unpack_from('<hh', mdd, 0x28)
            depth, levels, typ, _ = struct.unpack_from('<BbBB', mdd, 0x2c)
            out.append((img['Format'], typ, w, h, depth, levels))
        if out and max(max(i[2], i[3]) for i in out) > build360.MAX_TEXTURE_SIZE:
            images[ref[1]] = out
    caps = {n: build360.MAX_TEXTURE_SIZE for n in images}
    req_now += ho_base[0]; file_now += int((ho_base[0] + ho_base[1]) * 0.9)
    print('Halo Online textures at the 512 cap: required +%.1f MB, optional +%.1f MB' % (ho_base[0] / MB, ho_base[1] / MB))
    tag_cost = lambda n, c: [sum(x) for x in zip(*[cost(*i, c) for i in images[n]])]
    req, opt = 0, 0
    steps = 0
    while True:
        cand = []
        for n, c in caps.items():
            if max(max(i[2], i[3]) for i in images[n]) <= c: continue
            r0, o0 = tag_cost(n, c); r1, o1 = tag_cost(n, c * 2)
            cand.append((r1 - r0, o1 - o0, n))
        if not cand: break
        # the map's colour textures first (what the eye reads as sharpness), then the objects' colour textures, then the
        # rest (bump, material, specular, masks), each group cheapest first
        # (the map's own surfaces, levels\..., before objects: armour and weapons are many and seen up close only)
        cand.sort(key=lambda c: (not is_colour(c[2]), not c[2].startswith('levels\\'), c[0], c[1], c[2]))
        full = True
        for dr, do, n in cand:
            if req_now + req + dr > budget or file_now + (req + dr + opt + do) * 0.9 > file_limit:
                full = False
                break
            req += dr; opt += do; caps[n] *= 2
        steps += 1
        if not full: break
    raised = {n: c for n, c in caps.items() if c > build360.MAX_TEXTURE_SIZE}
    scen = [k for k in m.index if k[0] == 'scnr'][0][1].split('\\')[-1]
    json.dump(raised, open('/home/claude/mcc/texcaps/%s.json' % scen, 'w'), indent=0, sort_keys=True)
    hist = {}
    for c in raised.values(): hist[c] = hist.get(c, 0) + 1
    print('%s: %d bitmaps over 512, %d raised %s; required +%.1f MB (to %.1f), optional +%.1f MB, file ~%.0f MB' % (
        scen, len(images), len(raised), sorted(hist.items()), req / MB, (req_now + req) / MB, opt / MB,
        (file_now + (req + opt) * 0.9) / MB))


if __name__ == '__main__':
    main()
