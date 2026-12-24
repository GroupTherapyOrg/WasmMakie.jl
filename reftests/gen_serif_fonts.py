# Makes the text font of `theme_latexfonts` from New Computer Modern, as shipped with MathTeXEngine.jl.
#
#   python3 reftests/gen_serif_fonts.py <MathTeXEngine>/assets/fonts/NewComputerModern
#
# Makie takes the upright face from the math font. The files are cut down to the characters of WasmMakieHeros and renamed, as the GUST Font License asks.
import os
import sys

from fontTools import subset
from fontTools.ttLib import TTFont

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "fonts")
RANGES = "U+0020-007E,U+00A0-017F,U+0391-03A9,U+03B1-03C9,U+2010-2026,U+2030,U+2032-2033,U+2070-2079,U+207A-208E,U+20AC,U+2190-2193,U+2202,U+2211-2213,U+221A,U+221E,U+2248,U+2260,U+2264-2265"
FAMILY = "WasmMakie Modern"

for old, new, style in (
    ("NewCMMath-Regular", "Regular", "Regular"), ("NewCM10-Bold", "Bold", "Bold"),
    ("NewCM10-Italic", "Italic", "Italic"), ("NewCM10-BoldItalic", "BoldItalic", "Bold Italic"),
):
    options = subset.Options()
    options.layout_features = ["kern", "liga", "tnum"]
    options.name_IDs = [0, 1, 2, 3, 4, 5, 6, 13, 14, 16, 17]
    options.drop_tables += ["DSIG", "MATH", "FFTM", "TeX "]
    options.notdef_outline = True
    options.hinting = False
    options.desubroutinize = True
    font = TTFont(os.path.join(SRC, old + ".otf"))
    sub = subset.Subsetter(options)
    sub.populate(unicodes=subset.parse_unicodes(RANGES))
    sub.subset(font)
    ps = "WasmMakieModern-" + new
    names = {1: FAMILY, 2: style, 3: "WasmMakie: " + ps, 4: FAMILY + " " + style, 6: ps, 16: FAMILY, 17: style}
    for record in list(font["name"].names):
        if record.nameID in names:
            record.string = names[record.nameID]
    cff = font["CFF "].cff
    cff.fontNames = [ps]
    top = cff.topDictIndex[0]
    top.FullName, top.FamilyName = FAMILY + " " + style, FAMILY
    font.flavor = "woff2"
    path = os.path.join(OUT, ps + ".woff2")
    font.save(path)
    print(ps, os.path.getsize(path), "bytes,", len(font.getBestCmap()), "characters")
