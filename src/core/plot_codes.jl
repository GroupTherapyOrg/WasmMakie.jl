# The static core's plot types — concrete typed structs matching Makie's 2D
# plot primitives and recipes. All fields have concrete types for 100%
# WasmTarget v0.6 trim-verifiability.

const PLOT_LINES = Int64(1)
const PLOT_SCATTER = Int64(2)
const PLOT_BARPLOT = Int64(3)
const PLOT_HEATMAP = Int64(4)
const PLOT_IMAGE = Int64(5)
const PLOT_HVLINES = Int64(6)
const PLOT_HVSPAN = Int64(7)
const PLOT_ABLINES = Int64(8)
const PLOT_SEGMENTS = Int64(9)
const PLOT_FILLEDCURVE = Int64(10)
const PLOT_BAND = Int64(11)
const PLOT_POLY = Int64(12)
const PLOT_MESH = Int64(13)
const PLOT_TEXT = Int64(14)
const PLOT_ARROWS = Int64(15)
const PLOT_BRACKET = Int64(16)
const PLOT_LABEL = Int64(17)
const PLOT_ANNOTATION = Int64(18)
const PLOT_PATHTEXT = Int64(19)

# Linestyles (Makie encoding + custom dash patterns)
const LINESTYLE_SOLID = Int64(0)
const LINESTYLE_DASH = Int64(1)
const LINESTYLE_DOT = Int64(2)
const LINESTYLE_DASHDOT = Int64(3)
const LINESTYLE_DASHDOTDOT = Int64(4)
const LINESTYLE_CUSTOM = Int64(5)

# Markers (full 2D Makie marker set + Char markers)
const MARKER_CIRCLE = Int64(0)
const MARKER_RECT = Int64(1)
const MARKER_UTRIANGLE = Int64(2)
const MARKER_DTRIANGLE = Int64(3)
const MARKER_LTRIANGLE = Int64(4)
const MARKER_RTRIANGLE = Int64(5)
const MARKER_DIAMOND = Int64(6)
const MARKER_CROSS = Int64(7)
const MARKER_XCROSS = Int64(8)
const MARKER_STAR5 = Int64(9)
const MARKER_HEXAGON = Int64(10)
const MARKER_PENTAGON = Int64(11)
const MARKER_OCTAGON = Int64(12)
const MARKER_HLINE = Int64(13)
const MARKER_VLINE = Int64(14)
const MARKER_CHAR = Int64(15)
const MARKER_PATH = Int64(20)
const MARKER_IMAGE = Int64(21) # a matrix of colors
const MARKER_BOX = Int64(16) # fills `markersize` exactly (Makie's `Rect`)
const MARKER_STAR4 = Int64(17)
const MARKER_STAR6 = Int64(18)
const MARKER_STAR8 = Int64(19)

_f64vec(v::Vector{Float64}) = v
function _f64vec(v::AbstractVector{<:Real})::Vector{Float64}
    n = length(v)
    out = Vector{Float64}(undef, n)
    i = 1
    for x in v
        out[i] = Float64(x)
        i += 1
    end
    return out
end

function _parse_linestyle(s::Symbol)::Tuple{Int64, Vector{Float64}}
    s === :solid && return (LINESTYLE_SOLID, Float64[])
    s === :dash && return (LINESTYLE_DASH, Float64[])
    s === :dot && return (LINESTYLE_DOT, Float64[])
    s === :dashdot && return (LINESTYLE_DASHDOT, Float64[])
    s === :dashdotdot && return (LINESTYLE_DASHDOTDOT, Float64[])
    error(_msg("WasmMakie: unsupported linestyle :", s))
end

_parse_linestyle(::Nothing) = (LINESTYLE_SOLID, Float64[])

function _parse_linestyle(v::AbstractVector{<:Real})::Tuple{Int64, Vector{Float64}}
    return (LINESTYLE_CUSTOM, _f64vec(v))
end

# Makie's `(style, gaps)`: `:normal`, `:dense`, `:loose`, one gap, or (dot gap, dash gap).
_dash_gaps(g::Real)::NTuple{2, Float64} = (Float64(g), Float64(g))
_dash_gaps(g::Union{Tuple{Real, Real}, AbstractVector{<:Real}})::NTuple{2, Float64} =
    (Float64(g[1]), Float64(g[2]))
function _dash_gaps(g::Symbol)::NTuple{2, Float64}
    g === :normal && return (2.0, 3.0)
    g === :dense && return (1.0, 2.0)
    g === :loose && return (4.0, 6.0)
    error(_msg("linestyle gaps must be :normal, :dense, :loose or numbers, not :", g))
end

"Cumulative dash stops of a pattern such as \"-..\" (Makie `line_diff_pattern`)."
function _dash_stops(pattern::String, gaps::NTuple{2, Float64})::Vector{Float64}
    cu = codeunits(pattern)
    n = length(cu)
    n > 0 || error("a linestyle pattern needs at least one dash (-) or dot (.)")
    out = Float64[0.0]
    for i in 1:n
        dot = cu[i] == UInt8('.')
        dot || cu[i] == UInt8('-') ||
            error("a linestyle pattern consists of dashes (-) and dots (.)")
        push!(out, out[end] + (dot ? 1.0 : 3.0))
        push!(out, out[end] + (dot && cu[mod1(i + 1, n)] == UInt8('.') ? gaps[1] : gaps[2]))
    end
    return out
end

_dash_string(s::AbstractString)::String = String(s)
function _dash_string(s::Symbol)::String
    s === :dash && return "-"
    s === :dot && return "."
    s === :dashdot && return "-."
    s === :dashdotdot && return "-.."
    error(_msg("WasmMakie: unsupported linestyle :", s))
end

_parse_linestyle(s::AbstractString)::Tuple{Int64, Vector{Float64}} =
    (LINESTYLE_CUSTOM, _dash_stops(String(s), (2.0, 3.0)))
function _parse_linestyle(t::Tuple{Union{Symbol, AbstractString}, Any})::Tuple{Int64, Vector{Float64}}
    t[1] === :solid && return (LINESTYLE_SOLID, Float64[])
    return (LINESTYLE_CUSTOM, _dash_stops(_dash_string(t[1]), _dash_gaps(t[2])))
end

function _parse_linestyle(t::Tuple{Vararg{Real}})::Tuple{Int64, Vector{Float64}}
    out = Vector{Float64}(undef, length(t))
    for i in eachindex(t)
        out[i] = Float64(t[i])
    end
    return (LINESTYLE_CUSTOM, out)
end

_linestyle(s::Symbol)::Int64 = _parse_linestyle(s)[1]

function _linestyle_pattern(code::Int64, custom::Vector{Float64}, lw::Float64)::Vector{
    Float64,
}
    code == LINESTYLE_SOLID && return no_dash()
    code == LINESTYLE_DASH && return linestyle_to_pattern(Float64[0.0, 3.0, 6.0], lw)
    code == LINESTYLE_DOT && return linestyle_to_pattern(Float64[0.0, 1.0, 3.0], lw)
    code == LINESTYLE_DASHDOT &&
        return linestyle_to_pattern(Float64[0.0, 3.0, 6.0, 7.0, 10.0], lw)
    code == LINESTYLE_DASHDOTDOT &&
        return linestyle_to_pattern(Float64[0.0, 3.0, 6.0, 7.0, 9.0, 10.0, 13.0], lw)
    return isempty(custom) ? no_dash() : linestyle_to_pattern(custom, lw)
end

@inline function _linestyle_unscaled_pattern(code::Int64, custom::Vector{Float64})::Vector{Float64}
    out = _linestyle_pattern(code, custom, 1.0)
    # Unlike in lines of one color, an odd number of parts swaps lines and gaps in the next round.
    length(out) > 1 && out[end] == 0.0 && pop!(out)
    return out
end

const _MARKER_NAMES = (
    :circle, :o, :rect, :square, :s, :utriangle, :^, :dtriangle, :v, :ltriangle, :<, :rtriangle, :>,
    :diamond, :d, :cross, :+, :xcross, :x, :star4, :star5, :*, :star6, :star8, :hexagon, :h, :pentagon, :p,
    :octagon, :hline, :_, :vline, :|,
)
function _marker_spec(s::Symbol)::Tuple{Int64, String}
    (s === :circle || s === :o) && return (MARKER_CIRCLE, "")
    (s === :rect || s === :square || s === :s) && return (MARKER_RECT, "")
    (s === :utriangle || s === :^) && return (MARKER_UTRIANGLE, "")
    (s === :dtriangle || s === :v) && return (MARKER_DTRIANGLE, "")
    (s === :ltriangle || s === :<) && return (MARKER_LTRIANGLE, "")
    (s === :rtriangle || s === :>) && return (MARKER_RTRIANGLE, "")
    (s === :diamond || s === :d) && return (MARKER_DIAMOND, "")
    (s === :cross || s === :+) && return (MARKER_CROSS, "")
    (s === :xcross || s === :x) && return (MARKER_XCROSS, "")
    s === :star4 && return (MARKER_STAR4, "")
    s === :star6 && return (MARKER_STAR6, "")
    s === :star8 && return (MARKER_STAR8, "")
    (s === :star5 || s === :*) && return (MARKER_STAR5, "")
    (s === :hexagon || s === :h) && return (MARKER_HEXAGON, "")
    (s === :pentagon || s === :p) && return (MARKER_PENTAGON, "")
    s === :octagon && return (MARKER_OCTAGON, "")
    (s === :hline || s === :_) && return (MARKER_HLINE, "")
    (s === :vline || s === :|) && return (MARKER_VLINE, "")
    error(_msg("WasmMakie: unsupported marker :", s))
end

_marker_spec(c::Char)::Tuple{Int64, String} = (MARKER_CHAR, string(c))
_marker_spec(s::AbstractString)::Tuple{Int64, String} = (MARKER_CHAR, String(s))
_marker(s::Symbol)::Int64 = _marker_spec(s)[1]

function _align_codes(align)::Tuple{Int64, Int64}
    ha = Int64(0)
    va = Int64(3)
    if align isa Tuple && length(align) >= 2
        h = align[1]
        v = align[2]
        ha = h === :left ?
            Int64(0) :
            h === :center ?
                Int64(1) :
                h === :right ?
                    Int64(2) :
                    (
                        h isa Real ?
                            (
                                Float64(h) <= 0.25 ?
                                    Int64(0) :
                                    Float64(h) >= 0.75 ? Int64(2) : Int64(1)
                            ) :
                            Int64(0)
                    )
        va = v === :top ?
            Int64(1) :
            v === :center ?
                Int64(2) :
                v === :bottom ?
                    Int64(3) :
                    v === :baseline ?
                        Int64(0) :
                        (
                            v isa Real ?
                                (
                                    Float64(v) >= 0.75 ?
                                        Int64(1) :
                                        Float64(v) <= 0.25 ? Int64(3) : Int64(2)
                                ) :
                                Int64(3)
                        )
    end
    return (ha, va)
end
