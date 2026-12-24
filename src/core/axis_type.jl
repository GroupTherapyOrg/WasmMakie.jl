# The 2D axis: its type, properties and constructor. Attributes are in block_attributes.jl.

include("block_types.jl")

# ── Axis ─────────────────────────────────────────────────────────────────────
const _LINK_GROUP_COUNTER = Ref{Int64}(0)

"""
    Axis(fig[row, col]; title = "", xlabel = "", limits = nothing, ...)

A 2D axis. Every attribute of Makie's `Axis` is accepted and can be read or set
later as a property (`ax.title = "Speed"`).
"""
mutable struct Axis
    row::Int64
    col::Int64
    row2::Int64
    col2::Int64
    attrs::AxisAttrs
    theme::Theme # active when the axis was created; plots take defaults from it
    fonts::ThemeFonts
    # user limits — NaN = automatic
    xmin::Float64
    xmax::Float64
    ymin::Float64
    ymax::Float64
    aspect_mode::Int64
    aspect_val::Float64
    # axis linking group ids (0 = unlinked)
    link_x_group::Int64
    link_y_group::Int64
    legends::Vector{Legend} # from `axislegend`
    cycled::Vector{Symbol} # plot types that took a palette color, in order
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
    brackets::Vector{BracketPlot}
    labels::Vector{LabelPlot}
    annotations::Vector{AnnotationPlot}
    pathtexts::Vector{PathTextPlot}
    linelabels::Vector{LineLabels}
    plot_order::Vector{Tuple{Int64, Int64}}
    xdim::DimSpec
    ydim::DimSpec
end

# Block properties: own state first, then the attribute table, so `ax.title` and
# `ax.title = "..."` work as in Makie. The branches resolve at compile time.
@inline function Base.getproperty(ax::Axis, s::Symbol)
    hasfield(Axis, s) && return getfield(ax, s)
    return _axis_property(ax, Val{s}())
end
@inline _axis_property(ax::Axis, ::Val{S}) where {S} = getproperty(getfield(ax, :attrs), S)
# Names from before axis legends were blocks of their own.
_axis_property(ax::Axis, ::Val{:legend_active}) = !isempty(getfield(ax, :legends))
_axis_property(ax::Axis, ::Val{:legend_halign}) =
    Int64(round(2.0 * getfield(ax, :legends)[end].halign))
_axis_property(ax::Axis, ::Val{:legend_valign}) =
    Int64(round(2.0 * getfield(ax, :legends)[end].valign))
"Makie keeps the plots in a scene; here the axis itself holds them."
_axis_property(ax::Axis, ::Val{:scene}) = ax
_axis_property(ax::Axis, ::Val{:legend_nbanks}) = getfield(ax, :legends)[end].nbanks
@inline function Base.setproperty!(ax::Axis, s::Symbol, v)
    if hasfield(Axis, s)
        return setfield!(ax, s, convert(fieldtype(Axis, s), v))
    end
    return _set_axis_property!(ax, Val{s}(), v)
end
function _set_axis_property!(ax::Axis, ::Val{:limits}, v)
    x1, x2, y1, y2 = _parse_limits_kw(v)
    setfield!(ax, :xmin, x1)
    setfield!(ax, :xmax, x2)
    setfield!(ax, :ymin, y1)
    setfield!(ax, :ymax, y2)
    return v
end
_set_axis_property!(ax::Axis, ::Val{:dim1_conversion}, v) = (setfield!(ax, :xdim, _start_dim(v)); v)
_set_axis_property!(ax::Axis, ::Val{:dim2_conversion}, v) = (setfield!(ax, :ydim, _start_dim(v)); v)
function _set_axis_property!(ax::Axis, ::Val{:aspect}, v)
    mode, val = _parse_aspect(v)
    setfield!(ax, :aspect_mode, mode)
    setfield!(ax, :aspect_val, val)
    return v
end
function _set_axis_property!(ax::Axis, ::Val{S}, v) where {S}
    _setattrs!(getfield(ax, :attrs), NamedTuple{(S,)}((v,)))
    return v
end

_theme_fonts(th::Theme) = ThemeFonts(
    getfield(th, :regular), getfield(th, :bold), getfield(th, :italic),
    getfield(th, :bold_italic),
)

# Shorthands that set several Makie attributes at once. They apply first, so a
# specific attribute (`titlecolor`) still wins over the shorthand (`textcolor`).
_expand_axis_kwargs(nt::NamedTuple) = _expand_axis_spinecolor(_expand_axis_textcolor(nt))
function _expand_axis_textcolor(nt::NamedTuple)
    haskey(nt, :textcolor) || return nt
    c = nt.textcolor
    return merge(
        (; titlecolor = c, subtitlecolor = c, xlabelcolor = c, ylabelcolor = c),
        Base.structdiff(nt, NamedTuple{(:textcolor,)}),
    )
end
function _expand_axis_spinecolor(nt::NamedTuple)
    haskey(nt, :spinecolor) || return nt
    c = nt.spinecolor
    return merge(
        (; leftspinecolor = c, rightspinecolor = c, topspinecolor = c, bottomspinecolor = c),
        Base.structdiff(nt, NamedTuple{(:spinecolor,)}),
    )
end

function _build_axis(
    th::Theme; limits = nothing, aspect = nothing, dim1_conversion = nothing, dim2_conversion = nothing, kwargs...,
)
    attrs = _axis_attrs(th)
    _setattrs!(attrs, _expand_axis_kwargs(values(kwargs)))
    x1, x2, y1, y2 = _parse_limits_kw(limits)
    aspect_mode, aspect_val = _parse_aspect(aspect)
    return Axis(
        Int64(1),
        Int64(1),
        Int64(1),
        Int64(1),
        attrs,
        th,
        _theme_fonts(th),
        x1,
        x2,
        y1,
        y2,
        aspect_mode,
        aspect_val,
        Int64(0),
        Int64(0),
        Legend[],
        Symbol[],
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
        BracketPlot[],
        LabelPlot[],
        AnnotationPlot[],
        PathTextPlot[],
        LineLabels[],
        Tuple{Int64, Int64}[],
        _start_dim(dim1_conversion),
        _start_dim(dim2_conversion),
    )
end

Axis(; kwargs...) = _build_axis(current_theme(); kwargs...)
