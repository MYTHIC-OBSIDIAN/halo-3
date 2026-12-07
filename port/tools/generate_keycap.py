#!/usr/bin/env python3
"""Draw a transparent menu keycap. Labels are outlined so exports need no installed font."""
import argparse
from functools import lru_cache
from html import escape
from pathlib import Path

from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.ttLib import TTFont

FONT = Path(__file__).resolve().parents[1] / "data/fonts/halo3_body.otf"
# Upper lip, lower skirt, face highlight, face base, legend.
PALETTES = {
    "silver": ("#f2f6f8", "#606e7e", "#e4e9eb", "#acb7c1", "#253547"),
    "green":  ("#9acb79", "#284626", "#445f37", "#263e24", "#dbf7c5"),
    "red":    ("#f1847b", "#612c32", "#80403d", "#4f2529", "#ffe0d9"),
    "blue":   ("#80b6e9", "#284664", "#395d84", "#223d5d", "#d5ecff"),
    "gold":   ("#efc656", "#71501d", "#876622", "#553c14", "#fff1b7"),
}


@lru_cache
def typeface():
    return TTFont(FONT)


def keycap(label, color):
    if not label.strip():
        raise ValueError("A keycap needs a visible legend")
    font = typeface()
    glyphs = font.getGlyphSet()
    cmap = font.getBestCmap()
    paths = []
    left = float("inf")
    right = float("-inf")
    advance = 0
    for char in label:
        if ord(char) not in cmap:
            raise ValueError(f"Missing font outline for {char!r}")
        glyph = glyphs[cmap[ord(char)]]
        outline = SVGPathPen(glyphs)
        glyph.draw(outline)
        bounds = BoundsPen(glyphs)
        glyph.draw(bounds)
        if bounds.bounds:
            x0, _, x1, _ = bounds.bounds
            left, right = min(left, advance + x0), max(right, advance + x1)
            paths.append(f'<path transform="translate({advance})" d="{outline.getCommands()}"/>')
        advance += glyph.width
    scale = 14 / font["OS/2"].sCapHeight
    width = max(28, round((right - left) * scale + 13))
    x = (width - (right + left) * scale) / 2
    # A shared baseline leaves room for descenders below the cap line.
    baseline = 19
    rim, skirt, highlight, base, ink = PALETTES[color]
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="28" viewBox="0 0 {width} 28">
  <title>{escape(label)} key</title>
  <defs>
    <linearGradient id="rim" x2="0" y2="1" gradientUnits="objectBoundingBox">
      <stop stop-color="{rim}"/><stop offset=".70" stop-color="{skirt}"/>
    </linearGradient>
    <linearGradient id="face" x2="0" y2="1" gradientUnits="objectBoundingBox">
      <stop stop-color="{highlight}"/><stop offset="1" stop-color="{base}"/>
    </linearGradient>
  </defs>
  <rect x=".5" y="1" width="{width-1}" height="26" rx="5.5" fill="url(#rim)" stroke="#070d14" stroke-width=".8"/>
  <rect x="1.75" y="2.25" width="{width-3.5}" height="21.8" rx="4.3" fill="url(#face)" stroke="{rim}" stroke-width=".8"/>
  <g fill="{ink}" transform="translate({x:.9f} {baseline}) scale({scale:.12f} {-scale:.12f})">
    {''.join(paths)}
  </g>
</svg>
'''


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("label", help="The displayed binding, e.g. Enter or F1")
    parser.add_argument("color", choices=PALETTES)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.write_text(keycap(args.label, args.color), encoding="utf-8")
