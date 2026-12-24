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

"Position of `=` after the name in `NAMED_COLORS`, or 0. A name the compiler knows is looked up once, while compiling."
Base.@assume_effects :foldable function _find_color(name::String)::Int64
    n = Int64(ncodeunits(name))
    total = Int64(ncodeunits(NAMED_COLORS))
    i = Int64(1)
    while i <= total
        k = Int64(0)
        while k < n && codeunit(NAMED_COLORS, i + k) == codeunit(name, k + 1)
            k += 1
        end
        k == n && codeunit(NAMED_COLORS, i + n) == UInt8('=') && return i + n
        while codeunit(NAMED_COLORS, i) != UInt8(';')
            i += 1
        end
        i += 1
    end
    return Int64(0)
end

"Lower case, without spaces, and with `grey` as `gray`."
Base.@assume_effects :foldable function _color_key(name::String)::String
    out = UInt8[]
    for i in 1:ncodeunits(name)
        b = codeunit(name, i)
        b == UInt8(' ') && continue
        UInt8('A') <= b <= UInt8('Z') && (b += 0x20)
        k = length(out)
        if b == UInt8('y') && k >= 3 && out[k] == UInt8('e') && out[k - 1] == UInt8('r') && out[k - 2] == UInt8('g')
            out[k] = UInt8('a')
        end
        push!(out, b)
    end
    return String(out)
end

"Color by name: all names Makie knows (X11 and SVG), and `:transparent`."
Base.@assume_effects :foldable function named_color(s::Symbol)::NTuple{4, Float64}
    s === :transparent && return (0.0, 0.0, 0.0, 0.0)
    i = _find_color(_color_key(String(s)))
    i == 0 && error(_msg("WasmMakie: unknown named color :", s, " — pass an (r, g, b, a) tuple or hex string"))
    at(k) = Float64(16 * _hex_digit(codeunit(NAMED_COLORS, i + k)) + _hex_digit(codeunit(NAMED_COLORS, i + k + 1))) / 255.0
    return (at(1), at(3), at(5), 1.0)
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
    error(_msg("WasmMakie: invalid hex color string \"", s, "\""))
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
