"""Fine detail a texture pack's normal map leaves out, taken from the retail bitmap it replaces.

The pack's Banshee normal map (banshee_zbump) is baked from a high-poly model: it carries the panels' curvature but not
the honeycomb the retail map (banshee_bump) has on the canopy, so with HD Assets on the canopy came out smooth where the
original (and MCC) has the honeycomb. That honeycomb is a lattice: its cells repeat every 24 texels down and every
(12, +-18) texels across at 2048x2048, and only there does the map match itself at all three of those shifts, so the
match marks the honeycomb and nothing else (a panel line matches itself only along the line). Where it is marked, the
retail normals are laid over the pack's (reoriented normal mapping), so the pack's shapes stay and the cells come back.

    detail(name, normal) -> the normal map (h, w, 3) with the retail detail added

`normal` is the pack's map as unit vectors (x, y, z), x and y the way the retail bump maps have them.
"""
import ctypes, glob, json, zlib
import numpy as np
from scipy import ndimage as nd
from caches import Cache
from resources import Source, SharedFileSource
import texconv
from texconv import lib, Desc, PcInfo, Sources

MAP_DIRS = ['/home/claude/h3maps/nf', '/home/claude/h3maps/req']
FORMATS = '/home/claude/mcc/out/d3dformats.json'     # the retail bitmap formats' D3DFORMATs (mcc-convert)

# the bitmaps to add detail to: their lattice's repeat vectors (texels, at the pack map's size)
LATTICES = {
    'objects\\vehicles\\banshee\\bitmaps\\banshee_bump': ((24, 0), (12, 18), (12, -18)),
}

_sources = {}


def _source(path):
    if path not in _sources:
        _sources[path] = Source(Cache(path))
    return _sources[path]


def _segment(src, page, offset):
    p = src.play['Pages'][page]
    if p['SharedCacheIndex'] != -1:
        name = src.shared_paths[p['SharedCacheIndex']].split('\\')[-1]
        f = [g for d in MAP_DIRS for g in glob.glob(d + '/' + name)][0]
        return SharedFileSource(f).page(p)[offset:]
    a = src.res_off + p['BlockAddress']
    blob = bytes(src.c.m[a:a + p['CompressedBlockSize']])
    return (blob if p['CompressionCodecIndex'] == -1 else zlib.decompress(blob, -15))[offset:]


def retail_normal(name):
    """the retail bitmap's level 0 as x and y in [-1, 1], (h, w, 2), from the first multiplayer map that has it"""
    for path in sorted(p for d in MAP_DIRS for p in glob.glob(d + '/*.map')):
        if any(s in path for s in ('shared', 'mainmenu', 'campaign')): continue
        src = _source(path)
        if ('bitm', name) in src.c.index: break
    else:
        raise FileNotFoundError(name)
    t = src.c.read_tag(src.c.index[('bitm', name)])
    im = t['Images'][0]
    e = src.zone['TagResources'][t['HardwareTextures'][0]['Gen3ResourceID'][0] & 0xffff]
    sec = src.play['Sections'][e['SegmentIndex']]
    req = _segment(src, sec['RequiredPageIndex'], sec['RequiredSegmentOffset']) if sec['RequiredPageIndex'] >= 0 else b''
    opt = _segment(src, sec['OptionalPageIndex'], sec['OptionalSegmentOffset']) if sec['OptionalPageIndex'] >= 0 else b''
    formats = json.load(open(FORMATS))
    key = next(k for k in ('%d,%d,%d,0' % (im['Format'], im['Curve'], im['Type']), '%d,%d,0,0' % (im['Format'], im['Curve']))
               if k in formats)
    levels = im['MipmapCount'] + 1
    desc = Desc(formats[key], 0, im['Width'], im['Height'], 1, levels, 1 if levels > 1 else 0)
    srcs = Sources()
    pb = ctypes.create_string_buffer(req, len(req))
    sb = ctypes.create_string_buffer(opt, len(opt)) if opt else None
    if not lib.halo3_bitmap_texture_sources(ctypes.byref(desc), 1 if opt else 0, pb, len(req), sb, len(opt), ctypes.byref(srcs)):
        raise ValueError('%s: texture sources' % name)
    info = PcInfo()
    lib.xenos_texture_get_pc_info(ctypes.byref(desc), ctypes.byref(info))
    out = ctypes.create_string_buffer(info.total_size)
    if not lib.xenos_texture_convert(ctypes.byref(desc), srcs.base, srcs.base_size, srcs.mip, srcs.mip_size, out,
                                     info.total_size, ctypes.byref(info)):
        raise ValueError('%s: convert' % name)
    if info.pc_format != 17:
        raise ValueError('%s: PC format %d, not signed r8g8' % (name, info.pc_format))
    L = info.level[0]
    w, h = im['Width'], im['Height']
    raw = out.raw[L.offset:L.offset + L.row_pitch * h]
    return np.frombuffer(raw, np.int8).reshape(h, L.row_pitch // 2, 2)[:, :w].astype(np.float64) / 127


def detail(name, normal):
    lattice = LATTICES.get(name)
    if lattice is None:
        return normal
    h, w = normal.shape[:2]
    r = retail_normal(name)
    r = np.dstack([nd.zoom(r[..., c], (h / r.shape[0], w / r.shape[1]), order=3) for c in range(2)])
    # where the retail map matches itself at every repeat of the lattice
    a = r[..., 0] - nd.gaussian_filter(r[..., 0], 6)
    energy = nd.gaussian_filter(a * a, 12) + 1e-6

    def match(dy, dx):
        shifted = (np.roll(a, (dy, dx), (0, 1)) + np.roll(a, (-dy, -dx), (0, 1))) / 2
        return nd.gaussian_filter(a * shifted, 12) / energy
    m = np.minimum.reduce([match(dy, dx) for dy, dx in lattice]) * (energy > np.percentile(energy, 40))
    marked = m > 0.4
    labels, n = nd.label(marked)
    areas = nd.sum(marked, labels, range(1, n + 1))
    marked = np.isin(labels, 1 + np.nonzero(areas > 4000 * (h * w) / 2048 ** 2)[0])
    weight = nd.gaussian_filter(marked.astype(np.float64), 3)
    # the retail normals over the pack's (reoriented normal mapping), as much as the weight says
    dx, dy = r[..., 0] * weight, r[..., 1] * weight
    d = np.dstack([dx, dy, np.sqrt(np.clip(1 - dx * dx - dy * dy, 0, 1))])
    t = normal + np.array([0, 0, 1.0])
    u = d * np.array([-1, -1, 1.0])
    out = t * (t * u).sum(-1, keepdims=True) / t[..., 2:3] - u
    print('  %s: retail detail over %.1f%% of it' % (name, 100 * marked.mean()))
    return out / np.linalg.norm(out, axis=-1, keepdims=True)
