"""Rebuild the outlined wordmarks on macOS with fontTools and a google/fonts checkout.

Run this script with the checkout path, then run selection/build-boards.mjs with
the comet directory as its argument. Only lettering for the word Comet is exported.
"""
import argparse
import json
from pathlib import Path
import re

from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.svgLib.path import parse_path
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont


ICON = ("M.6 1.1 16.8 7a7 7 0 1 1-8.6 9.5L4 8.8 12.8 14l-2.2-4.1Z "
        "M1 9.4l4.7 2.8 3.2 6.5-2.6-2.4z")
ICON_SCALE = 20 / 22
FACES = [
    ("Helvetica Neue Bold", None, {}),
    ("Space Grotesk SemiBold", "spacegrotesk/SpaceGrotesk[wght].ttf", {"wght": 600}),
    ("Bricolage Grotesque Bold", "bricolagegrotesque/BricolageGrotesque[opsz,wdth,wght].ttf",
     {"wght": 700, "opsz": 24, "wdth": 100}),
    ("Barlow Condensed SemiBold Italic", "barlowcondensed/BarlowCondensed-SemiBoldItalic.ttf", {}),
    ("DM Serif Text Italic", "dmseriftext/DMSerifText-Italic.ttf", {}),
    ("IBM Plex Mono SemiBold", "ibmplexmono/IBMPlexMono-SemiBold.ttf", {}),
    ("Nunito ExtraBold", "nunito/Nunito[wght].ttf", {"wght": 800}),
    ("Archivo Black", "archivoblack/ArchivoBlack-Regular.ttf", {}),
]


def number(value):
    return str(round(value, 3)).removesuffix(".0")


def outline(font, icon_bounds, reference_width):
    glyphs = font.getGlyphSet()
    cmap = font.getBestCmap()
    positions = []
    advance = 0
    bounds = BoundsPen(glyphs)
    for char in "Comet":
        name = cmap[ord(char)]
        positions.append((name, advance))
        glyphs[name].draw(TransformPen(bounds, (1, 0, 0, 1, advance, 0)))
        advance += glyphs[name].width
    x0, y0, x1, y1 = bounds.bounds
    # Match the accepted reference's visible ink height; only Helvetica also
    # reproduces the earlier wordmark's fitted width.
    sy = 14.125 / (y1 - y0)
    sx = (449/8) / (x1 - x0) if reference_width else sy
    word_width = (x1 - x0) * sx
    left, top, right, bottom = icon_bounds
    total_width = right - left + 6 + word_width
    icon_x, icon_y = -total_width/2 - left, -(top+bottom)/2
    word_x = total_width/2 - word_width
    pen = SVGPathPen(glyphs, ntos=number)
    for name, x in positions:
        placement = (sx, 0, 0, -sy, word_x + (x - x0)*sx, (y1+y0)*sy/2)
        glyphs[name].draw(TransformPen(pen, placement))
    ink = (f'<path transform="translate({number(icon_x)} {number(icon_y)}) '
           f'scale({number(ICON_SCALE)})" d="{ICON}"/><path d="{pen.getCommands()}"/>')
    return ink, round(total_width, 3)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("google_fonts", type=Path)
    folder = parser.parse_args().google_fonts / "ofl"
    icon = BoundsPen(None)
    parse_path(ICON, icon)
    bounds = tuple(v * ICON_SCALE for v in icon.bounds)
    samples = []
    for name, filename, axes in FACES:
        source = (TTFont(folder / filename) if filename else
                  TTFont("/System/Library/Fonts/HelveticaNeue.ttc", fontNumber=1))
        with source:
            font = instantiateVariableFont(source, axes, inplace=False) if axes else source
            ink, width = outline(font, bounds, reference_width=filename is None)
        samples.append({"font": name, "ink": ink, "width": width})
    picker = Path(__file__).with_name("picker.html")
    data = json.dumps(samples, separators=(",", ":"))
    pattern = r"^  const typeSamples=.*?;$"
    updated, count = re.subn(pattern, lambda _: f"  const typeSamples={data};",
                             picker.read_text(), count=1, flags=re.MULTILINE)
    if count != 1:
        raise ValueError("Missing typeSamples in picker")
    picker.write_text(updated)


if __name__ == "__main__":
    main()
