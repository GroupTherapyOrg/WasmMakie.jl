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

mutable struct LinesPlot
    x::Vector{Float64}
    y::Vector{Float64}
    color::NTuple{4, Float64}
    colors::Vector{NTuple{4, Float64}} # per-vertex colors (empty = uniform .color)
    linewidth::Float64
    linestyle::Int64
    dash_pattern::Vector{Float64} # custom cumulative dash stops (LINESTYLE_CUSTOM)
    colormap::ColormapSpec
    colorrange_min::Float64
    colorrange_max::Float64
    label::String # legend entry ("" = none)
end

mutable struct ScatterPlot
    x::Vector{Float64}
    y::Vector{Float64}
    color::NTuple{4, Float64}
    colors::Vector{NTuple{4, Float64}} # per-point colors (empty = uniform .color)
    markersize::Float64
    markersizes::Vector{Float64} # per-point sizes (empty = uniform .markersize)
    marker::Int64
    marker_char::String # non-empty when marker == MARKER_CHAR
    rotation::Float64   # radians CCW
    strokecolor::NTuple{4, Float64}
    strokewidth::Float64
    colormap::ColormapSpec
    colorrange_min::Float64
    colorrange_max::Float64
    label::String
end

mutable struct BarPlotData
    x::Vector{Float64}
    y::Vector{Float64}
    color::NTuple{4, Float64}
    gap::Float64
    strokecolor::NTuple{4, Float64}
    strokewidth::Float64
    label::String
    width::Float64                     # drawn bar width in DATA units
    fillto::Vector{Float64}            # per-bar baseline (empty = 0; stack/waterfall)
    colors::Vector{NTuple{4, Float64}} # per-bar colors (empty = uniform .color)
    horizontal::Bool                   # false = vertical (:y), true = horizontal (:x)
end

mutable struct HVLines
    horizontal::Bool # hlines! vs vlines!
    values::Vector{Float64}
    color::NTuple{4, Float64}
    linewidth::Float64
    linestyle::Int64
    dash_pattern::Vector{Float64}
    label::String
end

mutable struct HVSpan
    horizontal::Bool # hspan! vs vspan!
    los::Vector{Float64}
    his::Vector{Float64}
    color::NTuple{4, Float64}
    label::String
end

mutable struct ABLines
    intercepts::Vector{Float64}
    slopes::Vector{Float64}
    color::NTuple{4, Float64}
    linewidth::Float64
    linestyle::Int64
    dash_pattern::Vector{Float64}
    label::String
end

mutable struct SegmentsPlot
    x::Vector{Float64} # consecutive pairs form segments
    y::Vector{Float64}
    color::NTuple{4, Float64}
    linewidth::Float64
    linestyle::Int64
    dash_pattern::Vector{Float64}
    label::String
end

mutable struct FilledCurve
    x::Vector{Float64}
    y::Vector{Float64}
    baseline::Float64
    color::NTuple{4, Float64}
    strokecolor::NTuple{4, Float64}
    strokewidth::Float64
    label::String
end

mutable struct BandPlot
    x::Vector{Float64}
    ylow::Vector{Float64}
    yhigh::Vector{Float64}
    color::NTuple{4, Float64}
    strokecolor::NTuple{4, Float64}
    strokewidth::Float64
    label::String
end

mutable struct PolyPlot
    ring_starts::Vector{Int64} # 1-based start index per ring
    xs::Vector{Float64}
    ys::Vector{Float64}
    color::NTuple{4, Float64}
    strokecolor::NTuple{4, Float64}
    strokewidth::Float64
    label::String
end

mutable struct MeshPlot
    vx::Vector{Float64}
    vy::Vector{Float64}
    vz::Vector{Float64}
    vr::Vector{Float64}
    vg::Vector{Float64}
    vb::Vector{Float64}
    va::Vector{Float64}
    faces::Vector{Int64}
    label::String
end

mutable struct HeatmapPlot
    xs::Vector{Float64}     # nx+1 edges
    ys::Vector{Float64}     # ny+1 edges
    values::Vector{Float64} # column-major flat (i + (j-1)*nx)
    nx::Int64
    ny::Int64
    colorrange_min::Float64 # NaN = automatic
    colorrange_max::Float64
    colormap::ColormapSpec
end

mutable struct ImagePlot
    x0::Float64
    x1::Float64
    y0::Float64
    y1::Float64
    pixels::Vector{NTuple{4, Float64}} # column-major flat (i + (j-1)*ni)
    ni::Int64
    nj::Int64
    interpolate::Bool
end

mutable struct TextPlot
    x::Vector{Float64}
    y::Vector{Float64}
    texts::Vector{String}
    color::NTuple{4, Float64}
    fontsize::Float64
    font_weight::Int64   # 400 regular, 700 bold
    font_family::Int64   # 0 sans, 1 dejavu, 2 mono, 3 serif
    font_italic::Int64   # 0 normal, 1 italic
    halign::Int64        # 0 left, 1 center, 2 right
    valign::Int64        # 0 alphabetic, 1 top, 2 middle, 3 bottom
    rotation::Float64    # radians CCW
    offset_x::Float64    # px (+right)
    offset_y::Float64    # px (+up, Makie convention)
    space_relative::Bool # false = :data, true = :relative (0..1)
    label::String
end

mutable struct ArrowsPlot
    x::Vector{Float64}
    y::Vector{Float64}
    u::Vector{Float64}
    v::Vector{Float64}
    color::NTuple{4, Float64}
    colors::Vector{NTuple{4, Float64}}
    linewidth::Float64
    arrowsize::Float64
    lengthscale::Float64
    align_center::Bool
    colormap::ColormapSpec
    colorrange_min::Float64
    colorrange_max::Float64
    label::String
end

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
    error("WasmMakie: unsupported linestyle :$s")
end

_parse_linestyle(::Nothing) = (LINESTYLE_SOLID, Float64[])

function _parse_linestyle(v::AbstractVector{<:Real})::Tuple{Int64, Vector{Float64}}
    return (LINESTYLE_CUSTOM, _f64vec(v))
end

function _parse_linestyle(t::Tuple{Symbol, Symbol})::Tuple{Int64, Vector{Float64}}
    kind, density = t
    scale = density === :dense ? 0.5 : (density === :loose ? 2.0 : 1.0)
    if kind === :dash
        return (LINESTYLE_CUSTOM, Float64[0.0, 3.0 * scale, 4.0 * scale])
    elseif kind === :dot
        return (LINESTYLE_CUSTOM, Float64[0.0, 1.0 * scale, 2.0 * scale])
    elseif kind === :dashdot
        return (
            LINESTYLE_CUSTOM,
            Float64[0.0, 3.0 * scale, 4.0 * scale, 5.0 * scale, 6.0 * scale],
        )
    elseif kind === :dashdotdot
        return (
            LINESTYLE_CUSTOM,
            Float64[
                0.0,
                3.0 * scale,
                4.0 * scale,
                5.0 * scale,
                6.0 * scale,
                7.0 * scale,
                8.0 * scale,
            ],
        )
    end
    return _parse_linestyle(kind)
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
    code == LINESTYLE_DASH && return linestyle_to_pattern(Float64[0.0, 3.0, 4.0], lw)
    code == LINESTYLE_DOT && return linestyle_to_pattern(Float64[0.0, 1.0, 2.0], lw)
    code == LINESTYLE_DASHDOT && return linestyle_to_pattern(
        Float64[0.0, 3.0, 4.0, 5.0, 6.0],
        lw,
    )
    code == LINESTYLE_DASHDOTDOT && return linestyle_to_pattern(
        Float64[0.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0],
        lw,
    )
    return isempty(custom) ? no_dash() : linestyle_to_pattern(custom, lw)
end

@inline function _linestyle_unscaled_pattern(code::Int64, custom::Vector{Float64})::Vector{Float64}
    return _linestyle_pattern(code, custom, 1.0)
end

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
    (s === :star5 || s === :*) && return (MARKER_STAR5, "")
    (s === :hexagon || s === :h) && return (MARKER_HEXAGON, "")
    (s === :pentagon || s === :p) && return (MARKER_PENTAGON, "")
    s === :octagon && return (MARKER_OCTAGON, "")
    (s === :hline || s === :_) && return (MARKER_HLINE, "")
    (s === :vline || s === :|) && return (MARKER_VLINE, "")
    error("WasmMakie: unsupported marker :$s")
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
