# T-004 generator — extract FreeType per-em metrics for the bundled fonts
# and emit src/vendor/font_metrics.jl (const tables compiled into wasm).
#
#   julia +1.12 --project=CanvasMakie/test reftests/gen_font_metrics.jl
#
# Field mapping mirrors Makie's GlyphExtent(font, char) exactly
# (src/types.jl): ink bbox from get_extent, ascender/descender(font),
# lineheight base font.height/units_per_EM. Canvas-semantics signs:
# left = −leftinkbound (actualBoundingBoxLeft), descent = −bottominkbound.
import CairoMakie: Makie
const FreeTypeAbstraction = Makie.FreeTypeAbstraction
const FTFont = FreeTypeAbstraction.FTFont

const FONTS_DIR = joinpath(dirname(@__DIR__), "assets", "fonts")
const OUT = joinpath(dirname(@__DIR__), "src", "vendor", "font_metrics.jl")

const FACES = [
    ("WasmMakieHeros-Regular.woff2", "WasmMakie Heros Regular (fam 0, w<700, upright)"),
    ("WasmMakieHeros-Bold.woff2", "WasmMakie Heros Bold (fam 0, w≥700, upright)"),
    ("WasmMakieHeros-Italic.woff2", "WasmMakie Heros Italic (fam 0, w<700, italic)"),
    ("WasmMakieHeros-BoldItalic.woff2", "WasmMakie Heros BoldItalic (fam 0, w≥700, italic)"),
    ("DejaVuSans.ttf", "DejaVu Sans (fam 1)"),
    ("WasmMakieModern-Regular.woff2", "WasmMakie Modern Regular (fam 3, w<700, upright)"),
    ("WasmMakieModern-Bold.woff2", "WasmMakie Modern Bold (fam 3, w≥700, upright)"),
    ("WasmMakieModern-Italic.woff2", "WasmMakie Modern Italic (fam 3, w<700, italic)"),
    ("WasmMakieModern-BoldItalic.woff2", "WasmMakie Modern BoldItalic (fam 3, w≥700, italic)"),
]

# tick/axis-label charset: printable ASCII + MINUS SIGN + MULTIPLICATION SIGN
const CPS = vcat(collect(32:126), [0x2212, 0x00D7])

io = IOBuffer()
println(io, """
# VENDORED (generated) from the bundled fonts via FreeTypeAbstraction —
# regenerate with reftests/gen_font_metrics.jl. License: fonts under
# assets/fonts/LICENSES.md; tables are derived data.
#
# T-004 deterministic metric tables: per-em glyph metrics for the 9 bundled
# faces over the tick-label charset (ASCII 32–126 + − U+2212 + × U+00D7).
# `TableExtents` serves these through the same `glyph_extent!` interface the
# vendored layouting consumes — host and wasm read the SAME consts, so text
# layout is bit-identical (the measureText provider stays available for
# arbitrary glyphs; unknown codepoints fall back to '?').
#
# Per-glyph tuple: (hadvance, ink_ascent, ink_descent, ink_left, ink_right)
# Per-face tuple:  (font_ascent, font_descent, font_height)

"Charset size per face block in GLYPH_METRICS."
const METRIC_NCPS = Int64($(length(CPS)))
""")

# face-level metrics
println(io, "const FACE_METRICS = NTuple{3,Float64}[")
glyph_rows = Vector{String}[]
mktempdir() do tmp_fonts
    for (file, desc) in FACES
        src_path = joinpath(FONTS_DIR, file)
        ft_path = if endswith(file, ".woff2")
            out_otf = joinpath(tmp_fonts, replace(file, ".woff2" => ".otf"))
            run(`python3 -c "from fontTools.ttLib import TTFont; f = TTFont('$(src_path)'); f.flavor = None; f.save('$(out_otf)')"`)
            out_otf
        else
            src_path
        end
        ft = FTFont(ft_path)
        fa = Float64(FreeTypeAbstraction.ascender(ft))
        fd = -Float64(FreeTypeAbstraction.descender(ft))   # store positive
        fh = Float64(ft.height / ft.units_per_EM)
        println(io, "    ($fa, $fd, $fh),  # $desc")
        rows = String[]
        for cp in CPS
            ext = FreeTypeAbstraction.get_extent(ft, Char(cp))
            ha = round(Int16, Float64(FreeTypeAbstraction.hadvance(ext)) * 10000.0)
            l = round(Int16, Float64(FreeTypeAbstraction.leftinkbound(ext)) * 10000.0)
            r = round(Int16, Float64(FreeTypeAbstraction.rightinkbound(ext)) * 10000.0)
            t = round(Int16, Float64(FreeTypeAbstraction.topinkbound(ext)) * 10000.0)
            b = round(Int16, Float64(FreeTypeAbstraction.bottominkbound(ext)) * 10000.0)
            push!(rows, "    (Int16($ha), Int16($t), Int16($(-b)), Int16($(-l)), Int16($r)),")
        end
        push!(glyph_rows, rows)
    end
end
println(io, "]")
println(io)
println(io, "const GLYPH_METRICS = NTuple{5,Int16}[")
for (fi, rows) in enumerate(glyph_rows)
    println(io, "    # face $fi: $(FACES[fi][2])")
    for row in rows
        println(io, row)
    end
end
println(io, "]")

println(io, """

"1-based charset index for `cp`; unknown codepoints map to '?' (Makie-style fallback, documented)."
function _metric_cp_index(cp::Int64)
    32 <= cp <= 126 && return cp - 31
    cp == 0x2212 && return Int64(96)
    cp == 0x00D7 && return Int64(97)
    return Int64(63 - 31)  # '?'
end

"Width of a character beyond ASCII at size 1, or 0 when it is not in the table."
function _wide_width(cp::Int64, fi::Int64)::Float64
    fi == 5 && return 0.0
    at = Int64(0)
    for (first, n) in WIDE_RUNS
        cp < first && return 0.0
        if cp < first + n
            widths = WIDE_WIDTHS[fi > 5 ? fi - 1 : fi]
            k = 2 * (at + cp - first)
            return 0.001 * Float64(92 * _wide_digit(codeunit(widths, k + 1)) + _wide_digit(codeunit(widths, k + 2)))
        end
        at += n
    end
    return 0.0
end
_wide_digit(b::UInt8)::Int64 = Int64(b) - 32 - (b > 0x22) - (b > 0x24) - (b > 0x5c)

"1-based face index from the set_font triple: DejaVu Sans is 5, the serif family 6 to 9, everything else 1 to 4."
function _metric_face_index(fam::Int64, weight::Int64, italic::Int64)
    fam == 1 && return Int64(5)
    first = fam == 3 ? Int64(6) : Int64(1)
    return first + Int64(weight >= 700) + 2 * Int64(italic != 0)
end

\"\"\"
    TableExtents()

The deterministic extent provider (T-004): serves the compiled-in FreeType
tables through the same `glyph_extent!` interface as `ExtentProvider`, with
no ctx traffic — host and wasm layouts are bit-identical.
\"\"\"
struct TableExtents end

function glyph_extent!(::TableExtents, ctx, cp::Int64, fam::Int64,
                       weight::Int64, italic::Int64)
    fi = _metric_face_index(fam, weight, italic)
    ci = _metric_cp_index(cp)
    g = GLYPH_METRICS[(fi - 1) * METRIC_NCPS + ci]
    f = FACE_METRICS[fi]
    s = 1.0e-4
    if ci == 32 && cp != 63
        w = _wide_width(cp, fi)
        w > 0.0 && return GlyphExtent(w, f[1], 0.0, 0.0, w, f[1], f[2], f[3])
    end
    return GlyphExtent(
        Float64(g[1]) * s,
        Float64(g[2]) * s,
        Float64(g[3]) * s,
        Float64(g[4]) * s,
        Float64(g[5]) * s,
        f[1],
        f[2],
        f[3],
    )
end
""")

write(OUT, String(take!(io)))
println("wrote ", OUT)
