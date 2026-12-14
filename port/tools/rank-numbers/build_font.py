"""Builds port/data/fonts/halo3_rank.ttf, the figures HD Text draws Halo 3's lobby roster playlist ranks (1-50) in.

Retail draws those ranks from a sprite sheet (ui\\halox\\common\\roster\\lvl_sm_ui): narrow, square-cornered figures
21 pixels tall in 25 x 23 cells, built from straight strokes (most like a seven-segment display's). HD Text draws them
from this font instead, so they stay sharp at any resolution in the same style: each figure is the strokes below,
measured in the sheet's pixels (x from the figure's left edge, y down from its top, 21 tall), with square ends,
rounded joins and the sheet's 2.4 pixel stroke, then traced to outlines.

    python3 build_font.py [out.ttf]      (needs numpy, opencv-python and fontTools)
"""
import sys
import numpy as np
import cv2
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

HEIGHT = 21.0              # a figure's height, in the sheet's pixels
STROKE = 2.4               # the sheet's stroke width
GAP = 2.4                  # between two figures (a figure's side bearings are half of it)
UNITS = 700.0 / HEIGHT     # font units per sheet pixel: figures 700 units tall (0.7 em)
SCALE = 48                 # tracing resolution: canvas pixels per sheet pixel

h = STROKE / 2
T, B, M = h, HEIGHT - h, 10.0   # the top and bottom strokes' centres, the middle bar's (just above half way)


def box(width):
    return h, width - h          # the left and right strokes' centres


def figures():
    """each figure: its width and its strokes (polylines; a closed one repeats its first point)"""
    f = {}
    L, R = box(9.6)
    f['zero'] = (9.6, [[(L, T), (R, T), (R, B), (L, B), (L, T)]])
    f['one'] = (STROKE, [[(h, T), (h, B)]])
    f['two'] = (9.6, [[(L, T), (R, T), (R, M), (L, M), (L, B), (R, B)]])
    f['three'] = (9.6, [[(L, T), (R, T), (R, B), (L, B)], [(L + 1.0, M), (R, M)]])
    L4, R4 = box(10.8)
    stem, bar = 7.6, 14.0
    f['four'] = (10.8, [[(stem, B + h), (stem, T), (L4, bar), (R4, bar)]])  # stem, diagonal, bar: one stroke
    f['five'] = (9.6, [[(R, T), (L, T), (L, M), (R, M), (R, B), (L, B)]])
    f['six'] = (9.6, [[(R, T), (L, T), (L, B), (R, B), (R, M), (L, M)]])
    f['seven'] = (9.6, [[(L, T), (R, T), (R, 3.6), (3.6, HEIGHT + h)]])
    f['eight'] = (9.6, [[(L, T), (R, T), (R, B), (L, B), (L, T)], [(L, M), (R, M)]])
    f['nine'] = (9.6, [[(R, M), (L, M), (L, T), (R, T), (R, B), (L, B)]])
    return f


def rasterise(width, strokes):
    pad = 4
    W, H = int((width + 2 * pad) * SCALE), int((HEIGHT + 2 * pad) * SCALE)
    canvas = np.zeros((H, W), np.uint8)
    to = lambda p: ((p[0] + pad) * SCALE, (p[1] + pad) * SCALE)
    for line in strokes:
        closed = line[0] == line[-1] and len(line) > 2
        pts = [np.array(p, float) for p in line]
        for i in range(len(pts) - 1):
            a, b = pts[i].copy(), pts[i + 1].copy()
            d = (b - a) / np.linalg.norm(b - a)
            n = np.array([-d[1], d[0]]) * h
            if not closed and i == 0:
                a -= d * h                    # square ends
            if not closed and i == len(pts) - 2:
                b += d * h
            quad = np.array([to(a + n), to(b + n), to(b - n), to(a - n)])
            cv2.fillPoly(canvas, [np.round(quad * 16).astype(np.int32)], 255, cv2.LINE_8, 4)
        joins = pts[1:-1] + ([pts[0]] if closed else [])
        for p in joins:                       # rounded joins
            c = to(p)
            cv2.circle(canvas, (int(round(c[0] * 16)), int(round(c[1] * 16))), int(round(h * SCALE * 16)), 255, -1,
                       cv2.LINE_8, 4)
    # the figure's height: nothing above its top or below its bottom
    canvas[:int(pad * SCALE), :] = 0
    canvas[int((pad + HEIGHT) * SCALE):, :] = 0
    contours, _ = cv2.findContours(canvas, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)
    out = []
    for c in contours:
        c = cv2.approxPolyDP(c, 0.6, True)[:, 0, :].astype(float)
        if len(c) < 3:
            continue
        # sheet pixels, then font units: x from the left side bearing, y up from the baseline
        pts = [((x / SCALE - pad + GAP / 2) * UNITS, (HEIGHT - (y / SCALE - pad)) * UNITS) for x, y in c]
        out.append(pts)
    return out


def area(pts):
    return 0.5 * sum(pts[i][0] * pts[i - 1][1] - pts[i - 1][0] * pts[i][1] for i in range(len(pts)))


def build(path):
    names = ['.notdef', 'space', 'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine']
    fb = FontBuilder(1000, isTTF=True)
    fb.setupGlyphOrder(names)
    fb.setupCharacterMap({0x20: 'space', **{0x30 + i: names[2 + i] for i in range(10)}})
    glyphs, metrics = {}, {}
    empty = TTGlyphPen(None)
    glyphs['.notdef'] = empty.glyph(); metrics['.notdef'] = (500, 0)
    glyphs['space'] = TTGlyphPen(None).glyph(); metrics['space'] = (int(round((9.6 + GAP) * UNITS)), 0)
    for name, (width, strokes) in figures().items():
        pen = TTGlyphPen(None)
        contours = rasterise(width, strokes)
        # TrueType: outer contours clockwise, holes anticlockwise (y up); the tracer gives outers first per region
        outer_sign = None
        for pts in contours:
            pts = [(int(round(x)), int(round(y))) for x, y in pts]
            inside = any(cv2.pointPolygonTest(np.array(o, np.float32), (float(pts[0][0]), float(pts[0][1])), False) > 0
                         for o in contours if o is not pts and abs(area(o)) > abs(area(pts)))
            clockwise = area(pts) < 0
            if clockwise == inside:
                pts = pts[::-1]
            pen.moveTo(pts[0])
            for p in pts[1:]:
                pen.lineTo(p)
            pen.closePath()
        glyphs[name] = pen.glyph()
        metrics[name] = (int(round((width + GAP) * UNITS)), int(round(GAP / 2 * UNITS)))
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=800, descent=-200)
    fb.setupNameTable({'familyName': 'Halo 3 Rank Numbers', 'styleName': 'Regular',
                       'uniqueFontIdentifier': 'Halo 3 Rank Numbers Regular', 'fullName': 'Halo 3 Rank Numbers',
                       'psName': 'Halo3RankNumbers-Regular', 'version': 'Version 1.000'})
    fb.setupOS2(sTypoAscender=800, sTypoDescender=-200, sTypoLineGap=0, usWinAscent=800, usWinDescent=200,
                sCapHeight=700, sxHeight=500, achVendID='NONE', fsType=0)
    fb.setupPost()
    fb.setupHead(unitsPerEm=1000)
    fb.save(path)


if __name__ == '__main__':
    build(sys.argv[1] if len(sys.argv) > 1 else 'halo3_rank.ttf')
