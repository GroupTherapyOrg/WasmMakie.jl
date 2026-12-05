# The static core's Figure / GridLayout / GridPosition / Axis / Legend /
# Colorbar / Label / Box blocks — concrete typed structs matching Makie's
# user-facing layout & block API with 100% WasmTarget v0.6 trim-verifiability.

const INT64_COLON = Int64(-999999)

# ── Scales (Makie xscale / yscale) ───────────────────────────────────────────
const SCALE_IDENTITY = Int64(0)
const SCALE_LOG10 = Int64(1)
const SCALE_LOG2 = Int64(2)
const SCALE_LOG = Int64(3)
const SCALE_SQRT = Int64(4)
const SCALE_PSEUDOLOG10 = Int64(5)

"Makie's `pseudolog10(x) = asinh(x / 2) / log(10)` (handles negative & zero values)."
pseudolog10(x::Real)::Float64 = asinh(Float64(x) * 0.5) / log(10.0)

function _scale_code(s)::Int64
    s isa Int64 && return s
    (s === identity || s === :identity) && return SCALE_IDENTITY
    (s === log10 || s === :log10) && return SCALE_LOG10
    (s === log2 || s === :log2) && return SCALE_LOG2
    (s === log || s === :log) && return SCALE_LOG
    (s === sqrt || s === :sqrt) && return SCALE_SQRT
    (s === pseudolog10 || s === :pseudolog10) && return SCALE_PSEUDOLOG10
    error(
        "WasmMakie: unsupported axis scale $s (supported: identity, log10, log2, log, sqrt, pseudolog10)",
    )
end

@inline function _apply_scale(code::Int64, v::Float64)::Float64
    code == SCALE_IDENTITY && return v
    if code == SCALE_LOG10
        return v > 0.0 ? log10(v) : NaN
    elseif code == SCALE_LOG2
        return v > 0.0 ? log2(v) : NaN
    elseif code == SCALE_LOG
        return v > 0.0 ? log(v) : NaN
    elseif code == SCALE_SQRT
        return v >= 0.0 ? sqrt(v) : NaN
    elseif code == SCALE_PSEUDOLOG10
        return asinh(v * 0.5) / log(10.0)
    end
    return v
end

@inline function _inv_scale(code::Int64, s::Float64)::Float64
    code == SCALE_IDENTITY && return s
    code == SCALE_LOG10 && return 10.0^s
    code == SCALE_LOG2 && return 2.0^s
    code == SCALE_LOG && return exp(s)
    code == SCALE_SQRT && return s >= 0.0 ? s * s : 0.0
    code == SCALE_PSEUDOLOG10 && return 2.0 * sinh(s * log(10.0))
    return s
end

# ── Tick & Aspect Specification Types (Makie parity) ─────────────────────────
struct LinearTicks
    n_ideal::Int64
end
LinearTicks(n::Integer) = LinearTicks(Int64(n))

struct WilkinsonTicks
    k_ideal::Int64
end
WilkinsonTicks(k::Integer) = WilkinsonTicks(Int64(k))

struct IntervalsBetween
    n::Int64
end
IntervalsBetween(n::Integer) = IntervalsBetween(Int64(n))

struct DataAspect end

struct AxisAspect
    aspect::Float64
end
AxisAspect(a::Real) = AxisAspect(Float64(a))

const ASPECT_FREE = Int64(0)
const ASPECT_DATA = Int64(1)
const ASPECT_AXIS = Int64(2)

const TICKS_AUTO = Int64(0)
const TICKS_LINEAR = Int64(1)
const TICKS_VALUES = Int64(2)
const TICKS_VALUES_LABELS = Int64(3)
const TICKS_WILKINSON = Int64(4)

function _parse_ticks(spec)::Tuple{Int64, Int64, Vector{Float64}, Vector{String}}
    if spec === nothing
        return (TICKS_AUTO, Int64(5), Float64[], String[])
    elseif spec isa LinearTicks
        return (TICKS_LINEAR, spec.n_ideal, Float64[], String[])
    elseif spec isa WilkinsonTicks
        return (TICKS_WILKINSON, spec.k_ideal, Float64[], String[])
    elseif spec isa AbstractVector{<:Real}
        return (TICKS_VALUES, Int64(length(spec)), _f64vec(spec), String[])
    elseif spec isa Tuple && length(spec) == 2 && spec[1] isa AbstractVector{<:Real}
        pos = _f64vec(spec[1])
        labs = String[String(s) for s in spec[2]]
        return (TICKS_VALUES_LABELS, Int64(length(pos)), pos, labs)
    end
    error("WasmMakie: unsupported ticks specification $(typeof(spec))")
end

function _parse_minorticks(spec)::Int64
    spec === nothing && return Int64(2)
    spec isa IntervalsBetween && return spec.n
    spec isa Integer && return Int64(spec)
    error("WasmMakie: unsupported minorticks specification $(typeof(spec))")
end

function _parse_aspect(spec)::Tuple{Int64, Float64}
    spec === nothing && return (ASPECT_FREE, 1.0)
    spec isa DataAspect && return (ASPECT_DATA, 1.0)
    spec isa AxisAspect && return (ASPECT_AXIS, spec.aspect)
    spec isa Real && return (ASPECT_AXIS, Float64(spec))
    error("WasmMakie: unsupported aspect specification $(typeof(spec))")
end

function _parse_limits_kw(lims)::NTuple{4, Float64}
    lims === nothing && return (NaN, NaN, NaN, NaN)
    if lims isa Tuple && length(lims) == 4
        return (_lim_f64(lims[1]), _lim_f64(lims[2]), _lim_f64(lims[3]), _lim_f64(lims[4]))
    elseif lims isa Tuple && length(lims) == 2
        x = lims[1]
        y = lims[2]
        (x === nothing || (x isa Tuple && length(x) == 2)) ||
            error("WasmMakie: unsupported x limits tuple in limits = $lims")
        (y === nothing || (y isa Tuple && length(y) == 2)) ||
            error("WasmMakie: unsupported y limits tuple in limits = $lims")
        x1, x2 = x === nothing ? (NaN, NaN) : (_lim_f64(x[1]), _lim_f64(x[2]))
        y1, y2 = y === nothing ? (NaN, NaN) : (_lim_f64(y[1]), _lim_f64(y[2]))
        return (x1, x2, y1, y2)
    end
    error("WasmMakie: unsupported Axis limits specification: $lims")
end

_lim_f64(::Nothing) = NaN
_lim_f64(x::Real) = Float64(x)

function _parse_margin_pair(m)::Tuple{Float64, Float64}
    m isa Real && return (Float64(m), NaN)
    if m isa Tuple && length(m) == 2 && m[1] isa Real && m[2] isa Real
        return (Float64(m[1]), Float64(m[2]))
    end
    error("WasmMakie: unsupported autolimitmargin specification (expected Real or 2-tuple)")
end

# ── Axis ─────────────────────────────────────────────────────────────────────
const _LINK_GROUP_COUNTER = Ref{Int64}(0)

"""
    Axis(figure_position; title = "", xlabel = "", ylabel = "", ...)

A 2D axis mirroring `Makie.Axis`'s full user API (scales, aspect, limits,
ticks, minorticks, grids, spines, rotation, reversal, themes).
"""
mutable struct Axis
    row::Int64
    col::Int64
    row2::Int64
    col2::Int64
    title::String
    xlabel::String
    ylabel::String
    # axis limits — NaN = automatic
    xmin::Float64
    xmax::Float64
    ymin::Float64
    ymax::Float64
    titlesize::Float64
    xlabelsize::Float64
    ylabelsize::Float64
    # decoration attributes
    subtitle::String
    subtitlesize::Float64
    titlegap::Float64
    subtitlegap::Float64
    titlealign::Int64
    titlevisible::Bool
    subtitlevisible::Bool
    xlabelvisible::Bool
    ylabelvisible::Bool
    xgridvisible::Bool
    ygridvisible::Bool
    xminorgridvisible::Bool
    yminorgridvisible::Bool
    xminorticksvisible::Bool
    yminorticksvisible::Bool
    xminorticks_n::Int64
    yminorticks_n::Int64
    xticksvisible::Bool
    yticksvisible::Bool
    xticklabelsvisible::Bool
    yticklabelsvisible::Bool
    leftspinevisible::Bool
    rightspinevisible::Bool
    topspinevisible::Bool
    bottomspinevisible::Bool
    # autolimit margins (NaN *_hi means symmetric copy of lo margin)
    xautolimitmargin::Float64
    xautolimitmargin_hi::Float64
    yautolimitmargin::Float64
    yautolimitmargin_hi::Float64
    # scales, aspect, reversal, rotation
    xscale::Int64
    yscale::Int64
    aspect_mode::Int64
    aspect_val::Float64
    xreversed::Bool
    yreversed::Bool
    xticklabelrotation::Float64
    yticklabelrotation::Float64
    # custom ticks
    xticks_mode::Int64
    xticks_n::Int64
    xticks_pos::Vector{Float64}
    xticks_labels::Vector{String}
    yticks_mode::Int64
    yticks_n::Int64
    yticks_pos::Vector{Float64}
    yticks_labels::Vector{String}
    # styling (theme-inherited, per-axis overridable)
    backgroundcolor::NTuple{4, Float64}
    textcolor::NTuple{4, Float64}
    titlecolor::NTuple{4, Float64}
    subtitlecolor::NTuple{4, Float64}
    xlabelcolor::NTuple{4, Float64}
    ylabelcolor::NTuple{4, Float64}
    font_family::Int64
    xticklabelsize::Float64
    yticklabelsize::Float64
    xticklabelcolor::NTuple{4, Float64}
    yticklabelcolor::NTuple{4, Float64}
    xtickcolor::NTuple{4, Float64}
    ytickcolor::NTuple{4, Float64}
    xticksize::Float64
    yticksize::Float64
    xtickwidth::Float64
    ytickwidth::Float64
    xgridcolor::NTuple{4, Float64}
    ygridcolor::NTuple{4, Float64}
    xminorgridcolor::NTuple{4, Float64}
    yminorgridcolor::NTuple{4, Float64}
    xgridwidth::Float64
    ygridwidth::Float64
    spinewidth::Float64
    leftspinecolor::NTuple{4, Float64}
    rightspinecolor::NTuple{4, Float64}
    topspinecolor::NTuple{4, Float64}
    bottomspinecolor::NTuple{4, Float64}
    # axis linking group ids (0 = unlinked)
    link_x_group::Int64
    link_y_group::Int64
    # axislegend state
    legend_active::Bool
    legend_halign::Int64
    legend_valign::Int64
    legend_nbanks::Int64
    legend_title::String
    legend_framevisible::Bool
    legend_framecolor::NTuple{4, Float64}
    legend_backgroundcolor::NTuple{4, Float64}
    legend_padding::Float64
    legend_labelsize::Float64
    # typed plot containers
    lines::Vector{LinesPlot}
    scatters::Vector{ScatterPlot}
    bars::Vector{BarPlotData}
    heatmaps::Vector{HeatmapPlot}
    images::Vector{ImagePlot}
    hvlines::Vector{HVLines}
    hvspans::Vector{HVSpan}
    ablines::Vector{ABLines}
    segments::Vector{SegmentsPlot}
    filledcurves::Vector{FilledCurve}
    bands::Vector{BandPlot}
    polys::Vector{PolyPlot}
    meshes::Vector{MeshPlot}
    texts::Vector{TextPlot}
    arrows::Vector{ArrowsPlot}
    plot_order::Vector{Tuple{Int64, Int64}}
end

_titlealign_code(s::Symbol) = s === :left ? Int64(0) : s === :right ? Int64(2) : Int64(1)

function _build_axis(
    th::Theme;
    title::AbstractString = "",
    xlabel::AbstractString = "",
    ylabel::AbstractString = "",
    subtitle::AbstractString = "",
    titlealign::Symbol = :center,
    titlesize::Real = th.fontsize,
    subtitlesize::Real = th.fontsize,
    xlabelsize::Real = th.fontsize,
    ylabelsize::Real = th.fontsize,
    titlegap::Real = 4.0,
    subtitlegap::Real = 0.0,
    titlevisible::Bool = true,
    subtitlevisible::Bool = true,
    xlabelvisible::Bool = true,
    ylabelvisible::Bool = true,
    limits = nothing,
    aspect = nothing,
    xscale = identity,
    yscale = identity,
    xticks = nothing,
    yticks = nothing,
    xminorticks = nothing,
    yminorticks = nothing,
    xgridvisible::Bool = th.xgridvisible,
    ygridvisible::Bool = th.ygridvisible,
    xminorgridvisible::Bool = th.xminorgridvisible,
    yminorgridvisible::Bool = th.yminorgridvisible,
    xminorticksvisible::Bool = th.xminorticksvisible,
    yminorticksvisible::Bool = th.yminorticksvisible,
    xticksvisible::Bool = th.xticksvisible,
    yticksvisible::Bool = th.yticksvisible,
    xticklabelsvisible::Bool = true,
    yticklabelsvisible::Bool = true,
    leftspinevisible::Bool = th.leftspinevisible,
    rightspinevisible::Bool = th.rightspinevisible,
    topspinevisible::Bool = th.topspinevisible,
    bottomspinevisible::Bool = th.bottomspinevisible,
    xreversed::Bool = false,
    yreversed::Bool = false,
    xticklabelrotation::Real = 0.0,
    yticklabelrotation::Real = 0.0,
    xautolimitmargin = 0.05,
    yautolimitmargin = 0.05,
    backgroundcolor = th.axis_backgroundcolor,
    textcolor = th.textcolor,
    titlecolor = nothing,
    subtitlecolor = nothing,
    xlabelcolor = nothing,
    ylabelcolor = nothing,
    xticklabelsize::Real = th.fontsize,
    yticklabelsize::Real = th.fontsize,
    xticklabelcolor = th.xticklabelcolor,
    yticklabelcolor = th.yticklabelcolor,
    xtickcolor = th.xtickcolor,
    ytickcolor = th.ytickcolor,
    xticksize::Real = th.xticksize,
    yticksize::Real = th.yticksize,
    xtickwidth::Real = th.xtickwidth,
    ytickwidth::Real = th.ytickwidth,
    xgridcolor = th.xgridcolor,
    ygridcolor = th.ygridcolor,
    xminorgridcolor = th.xminorgridcolor,
    yminorgridcolor = th.yminorgridcolor,
    xgridwidth::Real = th.xgridwidth,
    ygridwidth::Real = th.ygridwidth,
    spinewidth::Real = th.spinewidth,
    spinecolor = th.spinecolor,
    leftspinecolor = nothing,
    rightspinecolor = nothing,
    topspinecolor = nothing,
    bottomspinecolor = nothing,
)
    x1, x2, y1, y2 = _parse_limits_kw(limits)
    amode, aval = _parse_aspect(aspect)
    xtm, xtn, xtp, xtl = _parse_ticks(xticks)
    ytm, ytn, ytp, ytl = _parse_ticks(yticks)
    xmg_lo, xmg_hi = _parse_margin_pair(xautolimitmargin)
    ymg_lo, ymg_hi = _parse_margin_pair(yautolimitmargin)
    tc = _color(textcolor)
    spc = _color(spinecolor)
    lsc = leftspinecolor === nothing ? spc : _color(leftspinecolor)
    rsc = rightspinecolor === nothing ? spc : _color(rightspinecolor)
    tsc = topspinecolor === nothing ? spc : _color(topspinecolor)
    bsc = bottomspinecolor === nothing ? spc : _color(bottomspinecolor)
    return Axis(
        Int64(1),
        Int64(1),
        Int64(1),
        Int64(1),
        String(title),
        String(xlabel),
        String(ylabel),
        x1,
        x2,
        y1,
        y2,
        Float64(titlesize),
        Float64(xlabelsize),
        Float64(ylabelsize),
        String(subtitle),
        Float64(subtitlesize),
        Float64(titlegap),
        Float64(subtitlegap),
        _titlealign_code(titlealign),
        titlevisible,
        subtitlevisible,
        xlabelvisible,
        ylabelvisible,
        xgridvisible,
        ygridvisible,
        xminorgridvisible,
        yminorgridvisible,
        xminorticksvisible,
        yminorticksvisible,
        _parse_minorticks(xminorticks),
        _parse_minorticks(yminorticks),
        xticksvisible,
        yticksvisible,
        xticklabelsvisible,
        yticklabelsvisible,
        leftspinevisible,
        rightspinevisible,
        topspinevisible,
        bottomspinevisible,
        xmg_lo,
        xmg_hi,
        ymg_lo,
        ymg_hi,
        _scale_code(xscale),
        _scale_code(yscale),
        amode,
        aval,
        xreversed,
        yreversed,
        Float64(xticklabelrotation),
        Float64(yticklabelrotation),
        xtm,
        xtn,
        xtp,
        xtl,
        ytm,
        ytn,
        ytp,
        ytl,
        _color(backgroundcolor),
        tc,
        titlecolor === nothing ? tc : _color(titlecolor),
        subtitlecolor === nothing ? tc : _color(subtitlecolor),
        xlabelcolor === nothing ? tc : _color(xlabelcolor),
        ylabelcolor === nothing ? tc : _color(ylabelcolor),
        th.font_family,
        Float64(xticklabelsize),
        Float64(yticklabelsize),
        _color(xticklabelcolor),
        _color(yticklabelcolor),
        _color(xtickcolor),
        _color(ytickcolor),
        Float64(xticksize),
        Float64(yticksize),
        Float64(xtickwidth),
        Float64(ytickwidth),
        _color(xgridcolor),
        _color(ygridcolor),
        _color(xminorgridcolor),
        _color(yminorgridcolor),
        Float64(xgridwidth),
        Float64(ygridwidth),
        Float64(spinewidth),
        lsc,
        rsc,
        tsc,
        bsc,
        Int64(0),
        Int64(0),
        false,
        Int64(2),
        Int64(2),
        Int64(1),
        "",
        th.legend_framevisible,
        th.legend_framecolor,
        th.legend_backgroundcolor,
        th.legend_padding,
        th.fontsize,
        LinesPlot[],
        ScatterPlot[],
        BarPlotData[],
        HeatmapPlot[],
        ImagePlot[],
        HVLines[],
        HVSpan[],
        ABLines[],
        SegmentsPlot[],
        FilledCurve[],
        BandPlot[],
        PolyPlot[],
        MeshPlot[],
        TextPlot[],
        ArrowsPlot[],
        Tuple{Int64, Int64}[],
    )
end

Axis(; kwargs...) = _build_axis(current_theme(); kwargs...)

"""
    axislegend(ax; position = :rt, nbanks = 1, title = "", framevisible = ..., ...)

Add a legend inside the axis (Makie parity): entries are the axis plots with
nonempty `label`s, in plot order.
"""
function axislegend(
    ax::Axis;
    position::Symbol = :rt,
    nbanks::Integer = 1,
    title::AbstractString = "",
    framevisible::Union{Nothing, Bool} = nothing,
    framecolor = nothing,
    backgroundcolor = nothing,
    padding::Union{Nothing, Real} = nothing,
    labelsize::Union{Nothing, Real} = nothing,
)
    ax.legend_halign = (position === :lt || position === :lc || position === :lb) ?
        Int64(0) :
        (position === :ct || position === :cc || position === :cb) ? Int64(1) : Int64(2)
    ax.legend_valign = (position === :lb || position === :cb || position === :rb) ?
        Int64(0) :
        (position === :lc || position === :cc || position === :rc) ? Int64(1) : Int64(2)
    ax.legend_nbanks = Int64(nbanks)
    ax.legend_title = String(title)
    framevisible !== nothing && (ax.legend_framevisible = framevisible)
    framecolor !== nothing && (ax.legend_framecolor = _color(framecolor))
    backgroundcolor !== nothing && (ax.legend_backgroundcolor = _color(backgroundcolor))
    padding !== nothing && (ax.legend_padding = Float64(padding))
    labelsize !== nothing && (ax.legend_labelsize = Float64(labelsize))
    ax.legend_active = true
    return ax
end

# ── Axis Linking (Makie linkxaxes! / linkyaxes! / linkaxes!) ─────────────────
function linkxaxes!(axes::Axis...)
    length(axes) < 2 && return nothing
    gid = Int64(0)
    for ax in axes
        if ax.link_x_group != 0
            gid = ax.link_x_group
            break
        end
    end
    if gid == 0
        _LINK_GROUP_COUNTER[] += Int64(1)
        gid = _LINK_GROUP_COUNTER[]
    end
    for ax in axes
        ax.link_x_group = gid
    end
    return nothing
end

function linkyaxes!(axes::Axis...)
    length(axes) < 2 && return nothing
    gid = Int64(0)
    for ax in axes
        if ax.link_y_group != 0
            gid = ax.link_y_group
            break
        end
    end
    if gid == 0
        _LINK_GROUP_COUNTER[] += Int64(1)
        gid = _LINK_GROUP_COUNTER[]
    end
    for ax in axes
        ax.link_y_group = gid
    end
    return nothing
end

function linkaxes!(axes::Axis...)
    linkxaxes!(axes...)
    linkyaxes!(axes...)
    return nothing
end

# ── Legend Elements & Standalone Legend Block ────────────────────────────────
const LEGEND_ELEM_LINE = Int64(1)
const LEGEND_ELEM_MARKER = Int64(2)
const LEGEND_ELEM_POLY = Int64(3)

struct LegendEntry
    kind::Int64
    label::String
    color::NTuple{4, Float64}
    linewidth::Float64
    linestyle::Int64
    dash_pattern::Vector{Float64}
    marker::Int64
    marker_char::String
    markersize::Float64
    strokecolor::NTuple{4, Float64}
    strokewidth::Float64
end

function LineElement(;
    color = :black,
    linewidth::Real = THEME_LINEWIDTH,
    linestyle = :solid,
)
    ls, dp = _parse_linestyle(linestyle)
    return LegendEntry(
        LEGEND_ELEM_LINE,
        "",
        _color(color),
        Float64(linewidth),
        ls,
        dp,
        MARKER_CIRCLE,
        "",
        THEME_MARKERSIZE,
        (0.0, 0.0, 0.0, 1.0),
        0.0,
    )
end

function MarkerElement(;
    color = :black,
    marker = :circle,
    markersize::Real = THEME_MARKERSIZE,
    strokecolor = :black,
    strokewidth::Real = 0.0,
)
    mk, mc = _marker_spec(marker)
    return LegendEntry(
        LEGEND_ELEM_MARKER,
        "",
        _color(color),
        THEME_LINEWIDTH,
        LINESTYLE_SOLID,
        Float64[],
        mk,
        mc,
        Float64(markersize),
        _color(strokecolor),
        Float64(strokewidth),
    )
end

function PolyElement(;
    color = THEME_PATCHCOLOR,
    strokecolor = :black,
    strokewidth::Real = 0.0,
)
    return LegendEntry(
        LEGEND_ELEM_POLY,
        "",
        _color(color),
        THEME_LINEWIDTH,
        LINESTYLE_SOLID,
        Float64[],
        MARKER_CIRCLE,
        "",
        THEME_MARKERSIZE,
        _color(strokecolor),
        Float64(strokewidth),
    )
end

function _legend_entry_from_elem(e::LegendEntry, lab::String)::LegendEntry
    return LegendEntry(
        e.kind,
        lab,
        e.color,
        e.linewidth,
        e.linestyle,
        e.dash_pattern,
        e.marker,
        e.marker_char,
        e.markersize,
        e.strokecolor,
        e.strokewidth,
    )
end
_legend_entry_from_elem(p::LinesPlot, lab::String) = LegendEntry(
    LEGEND_ELEM_LINE,
    lab,
    p.color,
    p.linewidth,
    p.linestyle,
    p.dash_pattern,
    MARKER_CIRCLE,
    "",
    THEME_MARKERSIZE,
    (0.0, 0.0, 0.0, 1.0),
    0.0,
)
_legend_entry_from_elem(p::ScatterPlot, lab::String) = LegendEntry(
    LEGEND_ELEM_MARKER,
    lab,
    p.color,
    THEME_LINEWIDTH,
    LINESTYLE_SOLID,
    Float64[],
    p.marker,
    p.marker_char,
    p.markersize,
    p.strokecolor,
    p.strokewidth,
)
_legend_entry_from_elem(p::BarPlotData, lab::String) = LegendEntry(
    LEGEND_ELEM_POLY,
    lab,
    p.color,
    THEME_LINEWIDTH,
    LINESTYLE_SOLID,
    Float64[],
    MARKER_CIRCLE,
    "",
    THEME_MARKERSIZE,
    p.strokecolor,
    p.strokewidth,
)
_legend_entry_from_elem(p::BandPlot, lab::String) = LegendEntry(
    LEGEND_ELEM_POLY,
    lab,
    p.color,
    THEME_LINEWIDTH,
    LINESTYLE_SOLID,
    Float64[],
    MARKER_CIRCLE,
    "",
    THEME_MARKERSIZE,
    p.strokecolor,
    p.strokewidth,
)
_legend_entry_from_elem(p::PolyPlot, lab::String) = LegendEntry(
    LEGEND_ELEM_POLY,
    lab,
    p.color,
    THEME_LINEWIDTH,
    LINESTYLE_SOLID,
    Float64[],
    MARKER_CIRCLE,
    "",
    THEME_MARKERSIZE,
    p.strokecolor,
    p.strokewidth,
)
_legend_entry_from_elem(p::FilledCurve, lab::String) = LegendEntry(
    LEGEND_ELEM_POLY,
    lab,
    p.color,
    THEME_LINEWIDTH,
    LINESTYLE_SOLID,
    Float64[],
    MARKER_CIRCLE,
    "",
    THEME_MARKERSIZE,
    p.strokecolor,
    p.strokewidth,
)
_legend_entry_from_elem(p::HVLines, lab::String) = LegendEntry(
    LEGEND_ELEM_LINE,
    lab,
    p.color,
    p.linewidth,
    p.linestyle,
    p.dash_pattern,
    MARKER_CIRCLE,
    "",
    THEME_MARKERSIZE,
    (0.0, 0.0, 0.0, 1.0),
    0.0,
)
_legend_entry_from_elem(p::ABLines, lab::String) = LegendEntry(
    LEGEND_ELEM_LINE,
    lab,
    p.color,
    p.linewidth,
    p.linestyle,
    p.dash_pattern,
    MARKER_CIRCLE,
    "",
    THEME_MARKERSIZE,
    (0.0, 0.0, 0.0, 1.0),
    0.0,
)
_legend_entry_from_elem(p::SegmentsPlot, lab::String) = LegendEntry(
    LEGEND_ELEM_LINE,
    lab,
    p.color,
    p.linewidth,
    p.linestyle,
    p.dash_pattern,
    MARKER_CIRCLE,
    "",
    THEME_MARKERSIZE,
    (0.0, 0.0, 0.0, 1.0),
    0.0,
)
_legend_entry_from_elem(p::HVSpan, lab::String) = LegendEntry(
    LEGEND_ELEM_POLY,
    lab,
    p.color,
    THEME_LINEWIDTH,
    LINESTYLE_SOLID,
    Float64[],
    MARKER_CIRCLE,
    "",
    THEME_MARKERSIZE,
    (0.0, 0.0, 0.0, 1.0),
    0.0,
)
_legend_entry_from_elem(p::ArrowsPlot, lab::String) = LegendEntry(
    LEGEND_ELEM_LINE,
    lab,
    p.color,
    p.linewidth,
    LINESTYLE_SOLID,
    Float64[],
    MARKER_CIRCLE,
    "",
    THEME_MARKERSIZE,
    (0.0, 0.0, 0.0, 1.0),
    0.0,
)

function _collect_axis_legend_entries(ax::Axis)::Vector{LegendEntry}
    entries = LegendEntry[]
    for (kind, idx) in ax.plot_order
        if kind == PLOT_LINES
            p = ax.lines[idx]
            !isempty(p.label) && push!(entries, _legend_entry_from_elem(p, p.label))
        elseif kind == PLOT_SCATTER
            p = ax.scatters[idx]
            !isempty(p.label) && push!(entries, _legend_entry_from_elem(p, p.label))
        elseif kind == PLOT_BARPLOT
            p = ax.bars[idx]
            !isempty(p.label) && push!(entries, _legend_entry_from_elem(p, p.label))
        elseif kind == PLOT_HVLINES
            p = ax.hvlines[idx]
            !isempty(p.label) && push!(entries, _legend_entry_from_elem(p, p.label))
        elseif kind == PLOT_HVSPAN
            p = ax.hvspans[idx]
            !isempty(p.label) && push!(entries, _legend_entry_from_elem(p, p.label))
        elseif kind == PLOT_ABLINES
            p = ax.ablines[idx]
            !isempty(p.label) && push!(entries, _legend_entry_from_elem(p, p.label))
        elseif kind == PLOT_SEGMENTS
            p = ax.segments[idx]
            !isempty(p.label) && push!(entries, _legend_entry_from_elem(p, p.label))
        elseif kind == PLOT_FILLEDCURVE
            p = ax.filledcurves[idx]
            !isempty(p.label) && push!(entries, _legend_entry_from_elem(p, p.label))
        elseif kind == PLOT_BAND
            p = ax.bands[idx]
            !isempty(p.label) && push!(entries, _legend_entry_from_elem(p, p.label))
        elseif kind == PLOT_POLY
            p = ax.polys[idx]
            !isempty(p.label) && push!(entries, _legend_entry_from_elem(p, p.label))
        elseif kind == PLOT_ARROWS
            p = ax.arrows[idx]
            !isempty(p.label) && push!(entries, _legend_entry_from_elem(p, p.label))
        end
    end
    return entries
end

mutable struct Legend
    row::Int64
    col::Int64
    row2::Int64
    col2::Int64
    title::String
    entries::Vector{LegendEntry}
    nbanks::Int64
    horizontal::Bool
    framevisible::Bool
    framecolor::NTuple{4, Float64}
    backgroundcolor::NTuple{4, Float64}
    textcolor::NTuple{4, Float64}
    padding::Float64
    labelsize::Float64
    titlesize::Float64
    font_family::Int64
    tellwidth::Bool
    tellheight::Bool
end

# ── Colorbar Block ───────────────────────────────────────────────────────────
mutable struct Colorbar
    row::Int64
    col::Int64
    row2::Int64
    col2::Int64
    lo::Float64
    hi::Float64
    label::String
    vertical::Bool
    colormap::ColormapSpec
    flipaxis::Bool
    ticksvisible::Bool
    tickcolor::NTuple{4, Float64}
    ticklabelcolor::NTuple{4, Float64}
    textcolor::NTuple{4, Float64}
    spinewidth::Float64
    spinecolor::NTuple{4, Float64}
    ticklabelpad::Float64
    labelsize::Float64
    ticklabelsize::Float64
    size::Float64
    font_family::Int64
    ticks_mode::Int64
    ticks_n::Int64
    ticks_pos::Vector{Float64}
    ticks_labels::Vector{String}
end

# ── Label & Box Blocks ───────────────────────────────────────────────────────
mutable struct Label
    row::Int64
    col::Int64
    row2::Int64
    col2::Int64
    text::String
    fontsize::Float64
    font_weight::Int64
    font_family::Int64
    font_italic::Int64
    color::NTuple{4, Float64}
    halign::Int64
    valign::Int64
    rotation::Float64
    padding::Float64
    tellwidth::Bool
    tellheight::Bool
end

mutable struct Box
    row::Int64
    col::Int64
    row2::Int64
    col2::Int64
    color::NTuple{4, Float64}
    strokecolor::NTuple{4, Float64}
    strokewidth::Float64
    cornerradius::Float64
end

# ── GridLayout & NestedGrid ──────────────────────────────────────────────────
mutable struct GridLayout
    rowsizes::Vector{SizeSpec}
    colsizes::Vector{SizeSpec}
    rowgap::Float64
    colgap::Float64
end
GridLayout(rowgap::Float64, colgap::Float64) = GridLayout(
    SizeSpec[],
    SizeSpec[],
    rowgap,
    colgap,
)

mutable struct NestedGrid
    row::Int64
    col::Int64
    row2::Int64
    col2::Int64
    layout::GridLayout
    theme::Theme
    axes::Vector{Axis}
    axes3::Vector{Axis3}
    colorbars::Vector{Colorbar}
    legends::Vector{Legend}
    labels::Vector{Label}
    boxes::Vector{Box}
end

# ── Figure ───────────────────────────────────────────────────────────────────
"""
    Figure(; size = (600, 450), backgroundcolor = ..., figure_padding = 16, fontsize = 14, ...)

Top-level figure container mirroring `Makie.Figure`.
"""
mutable struct Figure
    width::Float64
    height::Float64
    backgroundcolor::NTuple{4, Float64}
    padding::Float64
    rowgap::Float64
    colgap::Float64
    theme::Theme
    layout::GridLayout
    axes::Vector{Axis}
    axes3::Vector{Axis3}
    colorbars::Vector{Colorbar}
    legends::Vector{Legend}
    labels::Vector{Label}
    boxes::Vector{Box}
    subgrids::Vector{NestedGrid}
    rowsizes::Vector{SizeSpec} # kept in sync with layout.rowsizes for backwards compat
    colsizes::Vector{SizeSpec} # kept in sync with layout.colsizes
end

function Figure(;
    theme::Theme = current_theme(),
    size::Tuple{Real, Real} = theme.size,
    resolution::Union{Nothing, Tuple{Real, Real}} = nothing,
    backgroundcolor = theme.backgroundcolor,
    figure_padding::Real = theme.figure_padding,
    fontsize::Union{Nothing, Real} = nothing,
    fonts = nothing,
    rowgap::Real = theme.rowgap,
    colgap::Real = theme.colgap,
)
    sz = resolution === nothing ?
        (Float64(size[1]), Float64(size[2])) :
        (Float64(resolution[1]), Float64(resolution[2]))
    th = (fontsize === nothing && fonts === nothing) ?
        theme :
        Theme(
            theme;
            fontsize = fontsize === nothing ? theme.fontsize : Float64(fontsize),
            fonts = fonts === nothing ? theme.font_family : fonts,
        )
    rg = Float64(rowgap)
    cg = Float64(colgap)
    rs = SizeSpec[]
    cs = SizeSpec[]
    gl = GridLayout(rs, cs, rg, cg)
    return Figure(
        sz[1],
        sz[2],
        _color(backgroundcolor),
        Float64(figure_padding),
        rg,
        cg,
        th,
        gl,
        Axis[],
        Axis3[],
        Colorbar[],
        Legend[],
        Label[],
        Box[],
        NestedGrid[],
        rs,
        cs,
    )
end

struct GridPosition
    figure::Figure
    subgrid::Union{Nothing, NestedGrid}
    row::Int64
    col::Int64
    row2::Int64
    col2::Int64
end
GridPosition(fig::Figure, r::Int64, c::Int64, r2::Int64, c2::Int64) = GridPosition(
    fig,
    nothing,
    r,
    c,
    r2,
    c2,
)

# Indexing on Figure (supports Int, UnitRange, Colon, and 0-indexed rows/cols like fig[0, :])
_idx_span(i::Integer) = (Int64(i), Int64(i))
_idx_span(r::UnitRange{<:Integer}) = (Int64(first(r)), Int64(last(r)))
_idx_span(::Colon) = (INT64_COLON, INT64_COLON)

function Base.getindex(
    fig::Figure,
    rows::Union{Integer, UnitRange{<:Integer}, Colon},
    cols::Union{Integer, UnitRange{<:Integer}, Colon},
)
    r1, r2 = _idx_span(rows)
    c1, c2 = _idx_span(cols)
    return GridPosition(fig, nothing, r1, c1, r2, c2)
end

mutable struct NestedGridHandle
    figure::Union{Nothing, Figure}
    subgrid::NestedGrid
end

function GridLayout(; rowgap::Real = THEME_ROWGAP, colgap::Real = THEME_COLGAP)
    ng = NestedGrid(
        Int64(1),
        Int64(1),
        Int64(1),
        Int64(1),
        GridLayout(Float64(rowgap), Float64(colgap)),
        default_theme(),
        Axis[],
        Axis3[],
        Colorbar[],
        Legend[],
        Label[],
        Box[],
    )
    return NestedGridHandle(nothing, ng)
end

function Base.getindex(
    ng::NestedGridHandle,
    rows::Union{Integer, UnitRange{<:Integer}, Colon},
    cols::Union{Integer, UnitRange{<:Integer}, Colon},
)
    fig = ng.figure
    fig === nothing &&
        error(
            "GridLayout must be placed in a Figure (e.g. `gl = fig[1, 2] = GridLayout()`) before indexing",
        )
    r1, r2 = _idx_span(rows)
    c1, c2 = _idx_span(cols)
    return GridPosition(fig, ng.subgrid, r1, c1, r2, c2)
end

function GridLayout(
    gp::GridPosition;
    rowgap::Real = gp.figure.rowgap,
    colgap::Real = gp.figure.colgap,
)
    ng = NestedGrid(
        gp.row,
        gp.col,
        gp.row2,
        gp.col2,
        GridLayout(Float64(rowgap), Float64(colgap)),
        gp.figure.theme,
        Axis[],
        Axis3[],
        Colorbar[],
        Legend[],
        Label[],
        Box[],
    )
    push!(gp.figure.subgrids, ng)
    return NestedGridHandle(gp.figure, ng)
end

function Base.setindex!(
    fig::Figure,
    ng::NestedGridHandle,
    rows::Union{Integer, UnitRange{<:Integer}, Colon},
    cols::Union{Integer, UnitRange{<:Integer}, Colon},
)
    r1, r2 = _idx_span(rows)
    c1, c2 = _idx_span(cols)
    ng.figure = fig
    ng.subgrid.row = r1
    ng.subgrid.col = c1
    ng.subgrid.row2 = r2
    ng.subgrid.col2 = c2
    ng.subgrid.theme = fig.theme
    push!(fig.subgrids, ng.subgrid)
    return ng
end

# ── Grid Sizing & Gap Helpers ────────────────────────────────────────────────
Relative(f::Real) = relative_size(Float64(f))
Fixed(px::Real) = fixed_size(Float64(px))
Auto(w::Real = 1.0) = SizeSpec(SIZE_AUTO, Float64(w))

function colsize!(gl::GridLayout, i::Integer, sz::SizeSpec)
    while length(gl.colsizes) < i
        push!(gl.colsizes, auto_size())
    end
    gl.colsizes[i] = sz
    return gl
end
colsize!(gl::GridLayout, i::Integer, px::Real) = colsize!(gl, i, fixed_size(Float64(px)))
colsize!(fig::Figure, i::Integer, sz::SizeSpec) = (colsize!(fig.layout, i, sz); fig)
colsize!(fig::Figure, i::Integer, px::Real) = (
    colsize!(fig.layout, i, fixed_size(Float64(px)));
    fig
)
colsize!(ng::NestedGridHandle, i::Integer, sz::SizeSpec) = (
    colsize!(ng.subgrid.layout, i, sz);
    ng
)
colsize!(ng::NestedGridHandle, i::Integer, px::Real) = (
    colsize!(ng.subgrid.layout, i, fixed_size(Float64(px)));
    ng
)

function rowsize!(gl::GridLayout, i::Integer, sz::SizeSpec)
    while length(gl.rowsizes) < i
        push!(gl.rowsizes, auto_size())
    end
    gl.rowsizes[i] = sz
    return gl
end
rowsize!(gl::GridLayout, i::Integer, px::Real) = rowsize!(gl, i, fixed_size(Float64(px)))
rowsize!(fig::Figure, i::Integer, sz::SizeSpec) = (rowsize!(fig.layout, i, sz); fig)
rowsize!(fig::Figure, i::Integer, px::Real) = (
    rowsize!(fig.layout, i, fixed_size(Float64(px)));
    fig
)
rowsize!(ng::NestedGridHandle, i::Integer, sz::SizeSpec) = (
    rowsize!(ng.subgrid.layout, i, sz);
    ng
)
rowsize!(ng::NestedGridHandle, i::Integer, px::Real) = (
    rowsize!(ng.subgrid.layout, i, fixed_size(Float64(px)));
    ng
)

colgap!(gl::GridLayout, g::Real) = (gl.colgap = Float64(g); gl)
rowgap!(gl::GridLayout, g::Real) = (gl.rowgap = Float64(g); gl)
colgap!(fig::Figure, g::Real) = (
    fig.colgap = Float64(g);
    fig.layout.colgap = Float64(g);
    fig
)
rowgap!(fig::Figure, g::Real) = (
    fig.rowgap = Float64(g);
    fig.layout.rowgap = Float64(g);
    fig
)
colgap!(ng::NestedGridHandle, g::Real) = (ng.subgrid.layout.colgap = Float64(g); ng)
rowgap!(ng::NestedGridHandle, g::Real) = (ng.subgrid.layout.rowgap = Float64(g); ng)
# Per-gap index overload (Makie `colgap!(gl, idx, g)` — applies to layout gap)
colgap!(gl::GridLayout, ::Integer, g::Real) = colgap!(gl, g)
rowgap!(gl::GridLayout, ::Integer, g::Real) = rowgap!(gl, g)
colgap!(fig::Figure, ::Integer, g::Real) = colgap!(fig, g)
rowgap!(fig::Figure, ::Integer, g::Real) = rowgap!(fig, g)

"Resize the figure to tightly fit fixed rows/columns and padding (Makie `resize_to_layout!` parity)."
function resize_to_layout!(fig::Figure)
    rmin, rmax, cmin, cmax = _grid_bounds(fig)
    nrows = rmax - rmin + Int64(1)
    ncols = cmax - cmin + Int64(1)
    # Sum fixed column widths / row heights if all tracks are fixed; else keep reasonable minimums
    fw = 0.0
    all_c_fixed = ncols > 0
    for c in 1:ncols
        if c <= length(fig.layout.colsizes) && fig.layout.colsizes[c].kind == SIZE_FIXED
            fw += fig.layout.colsizes[c].value
        else
            all_c_fixed = false
        end
    end
    fh = 0.0
    all_r_fixed = nrows > 0
    for r in 1:nrows
        if r <= length(fig.layout.rowsizes) && fig.layout.rowsizes[r].kind == SIZE_FIXED
            fh += fig.layout.rowsizes[r].value
        else
            all_r_fixed = false
        end
    end
    if all_c_fixed
        fig.width = max(
            fig.width,
            fw + 2.0 * fig.padding + fig.layout.colgap * Float64(ncols - 1) + 80.0,
        )
    end
    if all_r_fixed
        fig.height = max(
            fig.height,
            fh + 2.0 * fig.padding + fig.layout.rowgap * Float64(nrows - 1) + 80.0,
        )
    end
    return fig
end

# ── Block Attachment Helpers ─────────────────────────────────────────────────
function _attach_axis!(gp::GridPosition, ax::Axis)
    ax.row = gp.row
    ax.col = gp.col
    ax.row2 = gp.row2
    ax.col2 = gp.col2
    if gp.subgrid === nothing
        push!(gp.figure.axes, ax)
    else
        push!(gp.subgrid.axes, ax)
    end
    return ax
end

function Axis(gp::GridPosition; kwargs...)
    th = gp.subgrid === nothing ? gp.figure.theme : gp.subgrid.theme
    ax = _build_axis(th; kwargs...)
    return _attach_axis!(gp, ax)
end

function _build_colorbar(
    gp::GridPosition,
    lo::Float64,
    hi::Float64,
    cmap::ColormapSpec;
    label::AbstractString = "",
    vertical::Bool = true,
    flipaxis::Bool = true,
    ticksvisible::Union{Nothing, Bool} = nothing,
    tickcolor = nothing,
    ticklabelcolor = nothing,
    spinewidth::Union{Nothing, Real} = nothing,
    spinecolor = nothing,
    ticklabelpad::Union{Nothing, Real} = nothing,
    labelsize::Union{Nothing, Real} = nothing,
    ticklabelsize::Union{Nothing, Real} = nothing,
    size::Real = 12.0,
    ticks = nothing,
)
    th = gp.subgrid === nothing ? gp.figure.theme : gp.subgrid.theme
    tm, tn, tp, tl = _parse_ticks(ticks)
    cb = Colorbar(
        gp.row,
        gp.col,
        gp.row2,
        gp.col2,
        lo,
        hi,
        String(label),
        vertical,
        cmap,
        flipaxis,
        ticksvisible === nothing ? th.colorbar_ticksvisible : ticksvisible,
        tickcolor === nothing ? th.colorbar_tickcolor : _color(tickcolor),
        ticklabelcolor === nothing ? th.colorbar_ticklabelcolor : _color(ticklabelcolor),
        th.textcolor,
        spinewidth === nothing ? th.colorbar_spinewidth : Float64(spinewidth),
        spinecolor === nothing ? th.colorbar_spinecolor : _color(spinecolor),
        ticklabelpad === nothing ? th.colorbar_ticklabelpad : Float64(ticklabelpad),
        labelsize === nothing ? th.fontsize : Float64(labelsize),
        ticklabelsize === nothing ? th.fontsize : Float64(ticklabelsize),
        Float64(size),
        th.font_family,
        tm,
        tn,
        tp,
        tl,
    )
    if gp.subgrid === nothing
        push!(gp.figure.colorbars, cb)
    else
        push!(gp.subgrid.colorbars, cb)
    end
    return cb
end

function Colorbar(
    gp::GridPosition;
    limits::Tuple{Real, Real} = (0.0, 1.0),
    colorrange::Union{Nothing, Tuple{Real, Real}} = nothing,
    colormap = nothing,
    kwargs...,
)
    th = gp.subgrid === nothing ? gp.figure.theme : gp.subgrid.theme
    lims = colorrange === nothing ? limits : colorrange
    cm = colormap === nothing ? th.colormap : to_colormap_spec(colormap)
    return _build_colorbar(gp, Float64(lims[1]), Float64(lims[2]), cm; kwargs...)
end

function Colorbar(gp::GridPosition, hm::HeatmapPlot; colormap = nothing, kwargs...)
    vlo = Inf
    vhi = -Inf
    for v in hm.values
        isfinite(v) || continue
        v < vlo && (vlo = v)
        v > vhi && (vhi = v)
    end
    lo = isnan(hm.colorrange_min) ? (isfinite(vlo) ? vlo : 0.0) : hm.colorrange_min
    hi = isnan(hm.colorrange_max) ? (isfinite(vhi) ? vhi : 1.0) : hm.colorrange_max
    cm = colormap === nothing ? hm.colormap : to_colormap_spec(colormap)
    return _build_colorbar(gp, lo, hi, cm; kwargs...)
end

function Colorbar(gp::GridPosition, sc::ScatterPlot; colormap = nothing, kwargs...)
    lo = isnan(sc.colorrange_min) ? 0.0 : sc.colorrange_min
    hi = isnan(sc.colorrange_max) ? 1.0 : sc.colorrange_max
    cm = colormap === nothing ? sc.colormap : to_colormap_spec(colormap)
    return _build_colorbar(gp, lo, hi, cm; kwargs...)
end

function Colorbar(gp::GridPosition, ln::LinesPlot; colormap = nothing, kwargs...)
    lo = isnan(ln.colorrange_min) ? 0.0 : ln.colorrange_min
    hi = isnan(ln.colorrange_max) ? 1.0 : ln.colorrange_max
    cm = colormap === nothing ? ln.colormap : to_colormap_spec(colormap)
    return _build_colorbar(gp, lo, hi, cm; kwargs...)
end

function _build_legend(
    gp::GridPosition,
    entries::Vector{LegendEntry},
    title::AbstractString;
    nbanks::Integer = 1,
    orientation::Symbol = :vertical,
    framevisible::Union{Nothing, Bool} = nothing,
    framecolor = nothing,
    backgroundcolor = nothing,
    padding::Union{Nothing, Real} = nothing,
    labelsize::Union{Nothing, Real} = nothing,
    titlesize::Union{Nothing, Real} = nothing,
    tellwidth::Union{Nothing, Bool} = nothing,
    tellheight::Union{Nothing, Bool} = nothing,
)
    th = gp.subgrid === nothing ? gp.figure.theme : gp.subgrid.theme
    horiz = orientation === :horizontal
    tw = tellwidth === nothing ? !horiz : tellwidth
    th_flag = tellheight === nothing ? horiz : tellheight
    leg = Legend(
        gp.row,
        gp.col,
        gp.row2,
        gp.col2,
        String(title),
        entries,
        Int64(nbanks),
        horiz,
        framevisible === nothing ? th.legend_framevisible : framevisible,
        framecolor === nothing ? th.legend_framecolor : _color(framecolor),
        backgroundcolor === nothing ? th.legend_backgroundcolor : _color(backgroundcolor),
        th.textcolor,
        padding === nothing ? th.legend_padding : Float64(padding),
        labelsize === nothing ? th.fontsize : Float64(labelsize),
        titlesize === nothing ? th.fontsize : Float64(titlesize),
        th.font_family,
        tw,
        th_flag,
    )
    if gp.subgrid === nothing
        push!(gp.figure.legends, leg)
    else
        push!(gp.subgrid.legends, leg)
    end
    return leg
end

function Legend(gp::GridPosition, ax::Axis, title::AbstractString = ""; kwargs...)
    return _build_legend(gp, _collect_axis_legend_entries(ax), title; kwargs...)
end

function Legend(
    gp::GridPosition,
    elements::AbstractVector,
    labels::AbstractVector{<:AbstractString},
    title::AbstractString = "";
    kwargs...,
)
    n = min(length(elements), length(labels))
    entries = Vector{LegendEntry}(undef, n)
    for i in 1:n
        entries[i] = _legend_entry_from_elem(elements[i], String(labels[i]))
    end
    return _build_legend(gp, entries, title; kwargs...)
end

function Label(
    gp::GridPosition,
    text::AbstractString;
    fontsize::Union{Nothing, Real} = nothing,
    font = :regular,
    color = nothing,
    halign::Symbol = :center,
    valign::Symbol = :center,
    rotation::Real = 0.0,
    padding::Real = 4.0,
    tellwidth::Bool = false,
    tellheight::Bool = true,
)
    th = gp.subgrid === nothing ? gp.figure.theme : gp.subgrid.theme
    fw = (font === :bold || font === :bolditalic) ? Int64(700) : Int64(400)
    fi = (font === :italic || font === :bolditalic) ? Int64(1) : Int64(0)
    ha = halign === :left ? Int64(0) : halign === :right ? Int64(2) : Int64(1)
    va = valign === :top ? Int64(1) : valign === :bottom ? Int64(3) : Int64(2)
    lab = Label(
        gp.row,
        gp.col,
        gp.row2,
        gp.col2,
        String(text),
        fontsize === nothing ? th.fontsize : Float64(fontsize),
        fw,
        th.font_family,
        fi,
        color === nothing ? th.textcolor : _color(color),
        ha,
        va,
        Float64(rotation),
        Float64(padding),
        tellwidth,
        tellheight,
    )
    if gp.subgrid === nothing
        push!(gp.figure.labels, lab)
    else
        push!(gp.subgrid.labels, lab)
    end
    return lab
end

function Box(
    gp::GridPosition;
    color = (0.9, 0.9, 0.9, 1.0),
    strokecolor = :black,
    strokewidth::Real = 1.0,
    cornerradius::Real = 0.0,
)
    bx = Box(
        gp.row,
        gp.col,
        gp.row2,
        gp.col2,
        _color(color),
        _color(strokecolor),
        Float64(strokewidth),
        Float64(cornerradius),
    )
    if gp.subgrid === nothing
        push!(gp.figure.boxes, bx)
    else
        push!(gp.subgrid.boxes, bx)
    end
    return bx
end

# ── Decoration & Spine Visibility Helpers ────────────────────────────────────
function hidexdecorations!(
    ax::Axis;
    label::Bool = true,
    ticklabels::Bool = true,
    ticks::Bool = true,
    grid::Bool = true,
    minorgrid::Bool = true,
    minorticks::Bool = true,
)
    label && (ax.xlabelvisible = false)
    ticklabels && (ax.xticklabelsvisible = false)
    ticks && (ax.xticksvisible = false)
    grid && (ax.xgridvisible = false)
    minorgrid && (ax.xminorgridvisible = false)
    minorticks && (ax.xminorticksvisible = false)
    return ax
end

function hideydecorations!(
    ax::Axis;
    label::Bool = true,
    ticklabels::Bool = true,
    ticks::Bool = true,
    grid::Bool = true,
    minorgrid::Bool = true,
    minorticks::Bool = true,
)
    label && (ax.ylabelvisible = false)
    ticklabels && (ax.yticklabelsvisible = false)
    ticks && (ax.yticksvisible = false)
    grid && (ax.ygridvisible = false)
    minorgrid && (ax.yminorgridvisible = false)
    minorticks && (ax.yminorticksvisible = false)
    return ax
end

function hidedecorations!(
    ax::Axis;
    label::Bool = true,
    ticklabels::Bool = true,
    ticks::Bool = true,
    grid::Bool = true,
    minorgrid::Bool = true,
    minorticks::Bool = true,
)
    hidexdecorations!(ax; label, ticklabels, ticks, grid, minorgrid, minorticks)
    hideydecorations!(ax; label, ticklabels, ticks, grid, minorgrid, minorticks)
    return ax
end

function hidespines!(ax::Axis, spines::Symbol...)
    sps = isempty(spines) ? (:l, :r, :t, :b) : spines
    for s in sps
        s === :l && (ax.leftspinevisible = false)
        s === :r && (ax.rightspinevisible = false)
        s === :t && (ax.topspinevisible = false)
        s === :b && (ax.bottomspinevisible = false)
    end
    return ax
end

# ── Grid Bounds (supports 0-indexed rows/cols and Colon spans) ───────────────
function _update_bounds(
    rmin::Int64,
    rmax::Int64,
    cmin::Int64,
    cmax::Int64,
    r1::Int64,
    r2::Int64,
    c1::Int64,
    c2::Int64,
)
    if r1 != INT64_COLON
        r1 < rmin && (rmin = r1)
        r2 > rmax && (rmax = r2)
    end
    if c1 != INT64_COLON
        c1 < cmin && (cmin = c1)
        c2 > cmax && (cmax = c2)
    end
    return rmin, rmax, cmin, cmax
end

function _grid_bounds(
    axes::Vector{Axis},
    axes3::Vector{Axis3},
    colorbars::Vector{Colorbar},
    legends::Vector{Legend},
    labels::Vector{Label},
    boxes::Vector{Box},
    subgrids::Vector{NestedGrid},
)
    rmin = typemax(Int64)
    rmax = typemin(Int64)
    cmin = typemax(Int64)
    cmax = typemin(Int64)
    for ax in axes
        rmin, rmax, cmin, cmax = _update_bounds(
            rmin,
            rmax,
            cmin,
            cmax,
            ax.row,
            ax.row2,
            ax.col,
            ax.col2,
        )
    end
    for ax in axes3
        rmin, rmax, cmin, cmax = _update_bounds(
            rmin,
            rmax,
            cmin,
            cmax,
            ax.row,
            ax.row2,
            ax.col,
            ax.col2,
        )
    end
    for cb in colorbars
        rmin, rmax, cmin, cmax = _update_bounds(
            rmin,
            rmax,
            cmin,
            cmax,
            cb.row,
            cb.row2,
            cb.col,
            cb.col2,
        )
    end
    for lg in legends
        rmin, rmax, cmin, cmax = _update_bounds(
            rmin,
            rmax,
            cmin,
            cmax,
            lg.row,
            lg.row2,
            lg.col,
            lg.col2,
        )
    end
    for lb in labels
        rmin, rmax, cmin, cmax = _update_bounds(
            rmin,
            rmax,
            cmin,
            cmax,
            lb.row,
            lb.row2,
            lb.col,
            lb.col2,
        )
    end
    for bx in boxes
        rmin, rmax, cmin, cmax = _update_bounds(
            rmin,
            rmax,
            cmin,
            cmax,
            bx.row,
            bx.row2,
            bx.col,
            bx.col2,
        )
    end
    for sg in subgrids
        rmin, rmax, cmin, cmax = _update_bounds(
            rmin,
            rmax,
            cmin,
            cmax,
            sg.row,
            sg.row2,
            sg.col,
            sg.col2,
        )
    end
    rmin > rmax && (rmin = Int64(1); rmax = Int64(1))
    cmin > cmax && (cmin = Int64(1); cmax = Int64(1))
    return rmin, rmax, cmin, cmax
end

_grid_bounds(fig::Figure) = _grid_bounds(
    fig.axes,
    fig.axes3,
    fig.colorbars,
    fig.legends,
    fig.labels,
    fig.boxes,
    fig.subgrids,
)
_grid_bounds(ng::NestedGrid) = _grid_bounds(
    ng.axes,
    ng.axes3,
    ng.colorbars,
    ng.legends,
    ng.labels,
    ng.boxes,
    NestedGrid[],
)

"Grid extents: (nrows, ncols) spanned by the figure's blocks (≥1×1)."
function grid_extents(fig::Figure)
    rmin, rmax, cmin, cmax = _grid_bounds(fig)
    return max(Int64(1), rmax - rmin + Int64(1)), max(Int64(1), cmax - cmin + Int64(1))
end

# ── FigureAxisPlot & AxisPlot (Makie non-mutating return types) ──────────────
struct FigureAxisPlot{A, P}
    figure::Figure
    axis::A
    plot::P
end

Base.iterate(fap::FigureAxisPlot) = (fap.figure, 2)
Base.iterate(fap::FigureAxisPlot, st::Int) = st == 2 ?
    (fap.axis, 3) :
    (st == 3 ? (fap.plot, 4) : nothing)
Base.length(::FigureAxisPlot) = 3

struct AxisPlot{A, P}
    axis::A
    plot::P
end

Base.iterate(ap::AxisPlot) = (ap.axis, 2)
Base.iterate(ap::AxisPlot, st::Int) = st == 2 ? (ap.plot, 3) : nothing
Base.length(::AxisPlot) = 2

@inline Colorbar(gp::GridPosition, fap::FigureAxisPlot; kwargs...) = Colorbar(
    gp,
    fap.plot;
    kwargs...,
)
@inline Colorbar(gp::GridPosition, ap::AxisPlot; kwargs...) = Colorbar(
    gp,
    ap.plot;
    kwargs...,
)
