# VENDORED from Makie v0.24.11 — src/colorsampler.jl (interpolated_getindex).
# License: MIT (see VENDORED.md).
#
# WASM-DIVERGENCE: colors are NTuple{4,Float64} (the draw-layer convention)
# and the lerp runs in Float64, where Makie lerps RGBA{Float32} — results
# agree within ~1e-7, irrelevant after 8-bit canvas quantization (asserted
# against live Makie in CanvasMakie's tests).

"Like getindex, but interpolates `i01 ∈ [0,1]` across the colormap."
function interpolated_getindex(cmap::Vector{NTuple{4, Float64}}, i01::Float64)
    isfinite(i01) ||
        error("Looking up a non-finite or NaN value in a colormap is undefined.")
    i1len = (i01 * (length(cmap) - 1)) + 1
    down = floor(Int, i1len)
    up = ceil(Int, i1len)
    down == up && return cmap[down]
    w = i1len - down
    d = cmap[down]
    u = cmap[up]
    return (
        d[1] * (1.0 - w) + u[1] * w,
        d[2] * (1.0 - w) + u[2] * w,
        d[3] * (1.0 - w) + u[3] * w,
        d[4] * (1.0 - w) + u[4] * w,
    )
end

@inline function _unpack_rgb(hex::UInt32)::NTuple{3, Float64}
    r = Float64((hex >> 16) & UInt32(0xff)) / 255.0
    g = Float64((hex >> 8) & UInt32(0xff)) / 255.0
    b = Float64(hex & UInt32(0xff)) / 255.0
    return (r, g, b)
end

function interpolated_getindex(cmap::Vector{UInt32}, i01::Float64)
    isfinite(i01) ||
        error("Looking up a non-finite or NaN value in a colormap is undefined.")
    i1len = (i01 * (length(cmap) - 1)) + 1
    down = floor(Int, i1len)
    up = ceil(Int, i1len)
    d = _unpack_rgb(cmap[down])
    down == up && return (d[1], d[2], d[3], 1.0)
    w = i1len - down
    u = _unpack_rgb(cmap[up])
    return (
        d[1] * (1.0 - w) + u[1] * w,
        d[2] * (1.0 - w) + u[2] * w,
        d[3] * (1.0 - w) + u[3] * w,
        1.0,
    )
end

"Range-normalized variant: clamps `(value - cmin)/(cmax - cmin)` into [0,1]."
function interpolated_getindex(
    cmap::Union{Vector{NTuple{4, Float64}}, Vector{UInt32}},
    value::Float64,
    cmin::Float64,
    cmax::Float64,
)
    cmin == cmax &&
        error(
            "Can't interpolate in a range where cmin == cmax. This can happen, for example, if a colorrange is set automatically but there's only one unique value present.",
        )
    i01 = clamp((value - cmin) / (cmax - cmin), 0.0, 1.0)
    return interpolated_getindex(cmap, i01)
end

"The default colormap lookup (`:viridis`, Makie's default)."
colormap_color(t::Float64) = interpolated_getindex(VIRIDIS, t)

"""
    Cycled(i::Integer)

Select the `i`-th color from the active Wong color cycle (Makie `Cycled(i)` parity).
"""
struct Cycled
    i::Int64
end
Cycled(i::Integer) = Cycled(Int64(i))

# Wong palette (vendored from Makie wong_colors): the default color cycle.
const WONG_COLORS = (
    (0.0 / 255, 114.0 / 255, 178.0 / 255, 1.0),   # blue
    (230.0 / 255, 159.0 / 255, 0.0 / 255, 1.0),   # orange
    (0.0 / 255, 158.0 / 255, 115.0 / 255, 1.0),   # green
    (204.0 / 255, 121.0 / 255, 167.0 / 255, 1.0), # reddish purple
    (86.0 / 255, 180.0 / 255, 233.0 / 255, 1.0),  # sky blue
    (213.0 / 255, 94.0 / 255, 0.0 / 255, 1.0),    # vermilion
    (240.0 / 255, 228.0 / 255, 66.0 / 255, 1.0),  # yellow
)

"Color-cycle lookup: 1-based plot index → Wong palette color (wraps mod 7)."
function cycle_color(i::Int64)::NTuple{4, Float64}
    return WONG_COLORS[mod1(i, 7)]
end
cycle_color(i::Integer) = cycle_color(Int64(i))

"""
    wong_colors(alpha = 1.0) -> Vector{NTuple{4,Float64}}

Return Makie's 7-color Wong colorblind-safe palette with optional alpha.
"""
function wong_colors(alpha::Real = 1.0)::Vector{NTuple{4, Float64}}
    a = Float64(alpha)
    out = Vector{NTuple{4, Float64}}(undef, 7)
    for i in 1:7
        c = WONG_COLORS[i]
        out[i] = (c[1], c[2], c[3], a)
    end
    return out
end

@inline _rgb255(r::Int, g::Int, b::Int) = (
    Float64(r) / 255.0,
    Float64(g) / 255.0,
    Float64(b) / 255.0,
    1.0,
)
@inline _gray_pct(p::Float64) = (p, p, p, 1.0)

function _named_color_grays(s::Symbol)::NTuple{4, Float64}
    (s === :gray5 || s === :grey5) && return _gray_pct(0.05)
    (s === :gray10 || s === :grey10) && return _gray_pct(0.1)
    (s === :gray15 || s === :grey15) && return _gray_pct(0.15)
    (s === :gray20 || s === :grey20) && return _gray_pct(0.2)
    (s === :gray21 || s === :grey21) && return _gray_pct(0.21)
    (s === :gray25 || s === :grey25) && return _gray_pct(0.25)
    (s === :gray30 || s === :grey30) && return _gray_pct(0.3)
    (s === :gray31 || s === :grey31) && return _gray_pct(0.31)
    (s === :gray35 || s === :grey35) && return _gray_pct(0.35)
    (s === :gray40 || s === :grey40) && return _gray_pct(0.4)
    (s === :gray45 || s === :grey45) && return _gray_pct(0.45)
    (s === :gray50 || s === :grey50) && return _gray_pct(0.5)
    (s === :gray55 || s === :grey55) && return _gray_pct(0.55)
    (s === :gray60 || s === :grey60) && return _gray_pct(0.6)
    (s === :gray65 || s === :grey65) && return _gray_pct(0.65)
    (s === :gray70 || s === :grey70) && return _gray_pct(0.7)
    (s === :gray75 || s === :grey75) && return _gray_pct(0.75)
    (s === :gray80 || s === :grey80) && return _gray_pct(0.8)
    (s === :gray85 || s === :grey85) && return _gray_pct(0.85)
    (s === :gray90 || s === :grey90) && return _gray_pct(0.9)
    (s === :gray92 || s === :grey92) && return _gray_pct(0.92)
    (s === :gray95 || s === :grey95) && return _gray_pct(0.95)
    return (-1.0, -1.0, -1.0, -1.0)
end

function _named_color_css_ext(s::Symbol)::NTuple{4, Float64}
    s === :steelblue && return _rgb255(70, 130, 180)
    s === :crimson && return _rgb255(220, 20, 60)
    s === :coral && return _rgb255(255, 127, 80)
    s === :teal && return _rgb255(0, 128, 128)
    s === :navy && return _rgb255(0, 0, 128)
    s === :maroon && return _rgb255(128, 0, 0)
    s === :olive && return _rgb255(128, 128, 0)
    s === :lime && return _rgb255(0, 255, 0)
    s === :aqua && return _rgb255(0, 255, 255)
    s === :fuchsia && return _rgb255(255, 0, 255)
    s === :silver && return _rgb255(192, 192, 192)
    s === :gold && return _rgb255(255, 215, 0)
    s === :indigo && return _rgb255(75, 0, 130)
    s === :violet && return _rgb255(238, 130, 238)
    s === :pink && return _rgb255(255, 192, 203)
    s === :brown && return _rgb255(165, 42, 42)
    s === :salmon && return _rgb255(250, 128, 114)
    s === :tomato && return _rgb255(255, 99, 71)
    s === :firebrick && return _rgb255(178, 34, 34)
    s === :darkred && return _rgb255(139, 0, 0)
    s === :darkblue && return _rgb255(0, 0, 139)
    s === :darkgreen && return _rgb255(0, 100, 0)
    (s === :darkgray || s === :darkgrey) && return _rgb255(169, 169, 169)
    (s === :lightgray || s === :lightgrey) && return _rgb255(211, 211, 211)
    (s === :dimgray || s === :dimgrey) && return _rgb255(105, 105, 105)
    (s === :slategray || s === :slategrey) && return _rgb255(112, 128, 144)
    s === :cornflowerblue && return _rgb255(100, 149, 237)
    s === :dodgerblue && return _rgb255(30, 144, 255)
    s === :royalblue && return _rgb255(65, 105, 225)
    s === :skyblue && return _rgb255(135, 206, 235)
    s === :deepskyblue && return _rgb255(0, 191, 255)
    s === :mediumseagreen && return _rgb255(60, 179, 113)
    s === :seagreen && return _rgb255(46, 139, 87)
    s === :forestgreen && return _rgb255(34, 139, 34)
    s === :limegreen && return _rgb255(50, 205, 50)
    s === :goldenrod && return _rgb255(218, 165, 32)
    s === :darkorange && return _rgb255(255, 140, 0)
    s === :orangered && return _rgb255(255, 69, 0)
    s === :hotpink && return _rgb255(255, 105, 180)
    s === :deeppink && return _rgb255(255, 20, 147)
    s === :orchid && return _rgb255(218, 112, 214)
    s === :plum && return _rgb255(221, 160, 221)
    s === :khaki && return _rgb255(240, 230, 140)
    s === :tan && return _rgb255(210, 180, 140)
    s === :chocolate && return _rgb255(210, 105, 30)
    s === :sienna && return _rgb255(160, 82, 45)
    s === :peru && return _rgb255(205, 133, 63)
    s === :wheat && return _rgb255(245, 222, 179)
    s === :beige && return _rgb255(245, 245, 220)
    s === :ivory && return _rgb255(255, 255, 240)
    s === :linen && return _rgb255(250, 240, 230)
    s === :snow && return _rgb255(255, 250, 250)
    s === :whitesmoke && return _rgb255(245, 245, 245)
    s === :gainsboro && return _rgb255(220, 220, 220)
    return (-1.0, -1.0, -1.0, -1.0)
end

"Named colors the API accepts as Symbols (CSS values, matching Makie.to_color)."
function named_color(s::Symbol)::NTuple{4, Float64}
    s === :black && return (0.0, 0.0, 0.0, 1.0)
    s === :white && return (1.0, 1.0, 1.0, 1.0)
    s === :red && return (1.0, 0.0, 0.0, 1.0)
    s === :green && return (0.0, 128.0 / 255.0, 0.0, 1.0)
    s === :blue && return (0.0, 0.0, 1.0, 1.0)
    s === :orange && return (1.0, 165.0 / 255.0, 0.0, 1.0)
    s === :purple && return (128.0 / 255.0, 0.0, 128.0 / 255.0, 1.0)
    (s === :gray || s === :grey) && return (
        128.0 / 255.0,
        128.0 / 255.0,
        128.0 / 255.0,
        1.0,
    )
    s === :cyan && return (0.0, 1.0, 1.0, 1.0)
    s === :magenta && return (1.0, 0.0, 1.0, 1.0)
    s === :yellow && return (1.0, 1.0, 0.0, 1.0)
    s === :transparent && return (0.0, 0.0, 0.0, 0.0)
    g = _named_color_grays(s)
    g[1] >= 0.0 && return g
    e = _named_color_css_ext(s)
    e[1] >= 0.0 && return e
    error("WasmMakie: unknown named color :$s — pass an (r, g, b, a) tuple or hex string")
end

@inline function _hex_digit(b::UInt8)::Int64
    UInt8('0') <= b <= UInt8('9') && return Int64(b - UInt8('0'))
    UInt8('a') <= b <= UInt8('f') && return Int64(b - UInt8('a')) + Int64(10)
    UInt8('A') <= b <= UInt8('F') && return Int64(b - UInt8('A')) + Int64(10)
    return Int64(-1)
end

function _parse_hex_color(s::String)::NTuple{4, Float64}
    n = ncodeunits(s)
    if n == 4
        # #RGB
        r = _hex_digit(codeunit(s, 2))
        g = _hex_digit(codeunit(s, 3))
        b = _hex_digit(codeunit(s, 4))
        (r >= 0 && g >= 0 && b >= 0) && return (
            Float64(r * 17) / 255.0,
            Float64(g * 17) / 255.0,
            Float64(b * 17) / 255.0,
            1.0,
        )
    elseif n == 5
        # #RGBA
        r = _hex_digit(codeunit(s, 2))
        g = _hex_digit(codeunit(s, 3))
        b = _hex_digit(codeunit(s, 4))
        a = _hex_digit(codeunit(s, 5))
        (r >= 0 && g >= 0 && b >= 0 && a >= 0) && return (
            Float64(r * 17) / 255.0,
            Float64(g * 17) / 255.0,
            Float64(b * 17) / 255.0,
            Float64(a * 17) / 255.0,
        )
    elseif n == 7
        # #RRGGBB
        r1 = _hex_digit(codeunit(s, 2))
        r2 = _hex_digit(codeunit(s, 3))
        g1 = _hex_digit(codeunit(s, 4))
        g2 = _hex_digit(codeunit(s, 5))
        b1 = _hex_digit(codeunit(s, 6))
        b2 = _hex_digit(codeunit(s, 7))
        (r1 >= 0 && r2 >= 0 && g1 >= 0 && g2 >= 0 && b1 >= 0 && b2 >= 0) && return (
            Float64(r1 * 16 + r2) / 255.0,
            Float64(g1 * 16 + g2) / 255.0,
            Float64(b1 * 16 + b2) / 255.0,
            1.0,
        )
    elseif n == 9
        # #RRGGBBAA
        r1 = _hex_digit(codeunit(s, 2))
        r2 = _hex_digit(codeunit(s, 3))
        g1 = _hex_digit(codeunit(s, 4))
        g2 = _hex_digit(codeunit(s, 5))
        b1 = _hex_digit(codeunit(s, 6))
        b2 = _hex_digit(codeunit(s, 7))
        a1 = _hex_digit(codeunit(s, 8))
        a2 = _hex_digit(codeunit(s, 9))
        (
            r1 >= 0 &&
                r2 >= 0 &&
                g1 >= 0 &&
                g2 >= 0 &&
                b1 >= 0 &&
                b2 >= 0 &&
                a1 >= 0 &&
                a2 >= 0
        ) && return (
            Float64(r1 * 16 + r2) / 255.0,
            Float64(g1 * 16 + g2) / 255.0,
            Float64(b1 * 16 + b2) / 255.0,
            Float64(a1 * 16 + a2) / 255.0,
        )
    end
    error("WasmMakie: invalid hex color string \"$s\"")
end

function _color_from_string(s::String)::NTuple{4, Float64}
    ncodeunits(s) >= 4 && codeunit(s, 1) == UInt8('#') && return _parse_hex_color(s)
    return named_color(Symbol(s))
end

_color(c::NTuple{4, Float64}) = c
_color(c::NTuple{4, Real}) = (Float64(c[1]), Float64(c[2]), Float64(c[3]), Float64(c[4]))
_color(c::NTuple{3, Real}) = (Float64(c[1]), Float64(c[2]), Float64(c[3]), 1.0)
_color(c::Symbol) = named_color(c)
_color(c::String) = _color_from_string(c)
_color(c::AbstractString) = _color_from_string(String(c))
_color(c::Cycled) = cycle_color(c.i)
function _color(t::Tuple{Any, Real})::NTuple{4, Float64}
    base = _color(t[1])
    return (base[1], base[2], base[3], Float64(t[2]))
end
_apply_alpha(c::NTuple{4, Float64}, alpha::Real) = (c[1], c[2], c[3], c[4] * Float64(alpha))

"Convert any WasmMakie color specification to an `(r, g, b, a)` tuple in 0–1 (Makie `to_color` parity)."
to_color(c) = _color(c)
