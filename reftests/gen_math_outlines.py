# Called by gen_math.jl: reads "font|face|id:entry-start,..." lines and prints one table entry per
# glyph: the given start, the length of the outline (2 digits), and the outline itself.
#
# An outline is a list of runs. A run starts with one digit: 22 * kind + count - 1, where kind is
# 0 line, 2 curve, 3 move. Then follow the points, each relative to the one before.
import sys
from fontTools.pens.recordingPen import RecordingPen
from fontTools.ttLib import TTFont

DIGITS = [chr(c) for c in range(35, 127) if c not in (36, 92)]


def number(v):
    if -36 <= v <= 36:
        return DIGITS[v + 36]
    k = 2 * (abs(v) - 37) + (v < 0)
    if k < 1440:
        return DIGITS[73 + k // 90] + DIGITS[k % 90]
    v += 4050
    assert 0 <= v < 8100
    return DIGITS[89] + DIGITS[v // 90] + DIGITS[v % 90]


def outline(glyph):
    pen = RecordingPen()
    glyph.draw(pen)
    x = y = 0
    ops = []
    for op, points in pen.value:
        if op in ("closePath", "endPath"):
            continue
        s = ""
        for px, py in points:
            px, py = round(px), round(py)
            s += number(px - x) + number(py - y)
            x, y = px, py
        ops.append(({"lineTo": 0, "curveTo": 2, "moveTo": 3}[op], s))
    out, i = "", 0
    while i < len(ops):
        j = i
        while j < len(ops) and ops[j][0] == ops[i][0] and j - i < 22:
            j += 1
        out += DIGITS[22 * ops[i][0] + j - i - 1] + "".join(s for _, s in ops[i:j])
        i = j
    return out


for line in open(sys.argv[1], encoding="utf-8"):
    path, glyphs = line.rstrip("\n").split("|", 1)
    font = TTFont(path)
    names, shapes = font.getGlyphOrder(), font.getGlyphSet()
    for item in glyphs.split(" "):
        gid, start = item.split(":", 1)
        o = outline(shapes[names[int(gid)]])
        assert len(o) < 8100
        sys.stdout.write(start + DIGITS[len(o) // 90] + DIGITS[len(o) % 90] + o)
    sys.stdout.write("\n")
