# Legend — port of Makie v0.24.17 src/makielayout/blocks/legend.jl.
# License: MIT (see VENDORED.md). Types: block_types.jl.

# ── Elements ─────────────────────────────────────────────────────────────────
# Unset values (NaN / -1) fall back to the legend's own attributes when drawn.
const UNSET_COLOR = (0.0, 0.0, 0.0, NaN)
_opt_color(v::RGBA4)::RGBA4 = v
_opt_color(v)::RGBA4 = v === nothing ? UNSET_COLOR : _color(v)
_opt_color(v::Real)::RGBA4 = (Float64(v), NaN, NaN, 1.0)
_opt_num(v)::Float64 = v === nothing ? NaN : Float64(v)
_opt_dash(v)::DashSpec =
    v === nothing ? DashSpec(Int64(-1), Float64[]) : attr_convert(Val{:Dash}(), v)
_opt_style(v)::Int64 = v === nothing ? Int64(-1) : attr_convert(Val{:Count2}(), v)
_opt_marker(v)::MarkerSpec =
    v === nothing ? MarkerSpec(Int64(-1), "") : attr_convert(Val{:Marker}(), v)
function _fraction_points(v, default::Vector{NTuple{2, Float64}})::Vector{NTuple{2, Float64}}
    v === nothing && return default
    return NTuple{2, Float64}[(Float64(p[1]), Float64(p[2])) for p in v]
end
_linepoints() = NTuple{2, Float64}[(0.0, 0.5), (1.0, 0.5)]
_markerpoints() = NTuple{2, Float64}[(0.5, 0.5)]
_polypoints() = NTuple{2, Float64}[(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]

# A number is a place in the colormap. Without a `colorrange` it is in the middle.
_elem_color(v, colormap, colorrange) = v
_elem_color(v::Real, colormap, r)::RGBA4 = _number_in(Float64(v), to_colormap_spec(colormap), _colorrange(r))
_number_in(v::Float64, m::ColormapSpec, r::NTuple{2, Float64})::RGBA4 =
    sample_colormap(m, v, isnan(r[1]) ? v : r[1], isnan(r[2]) ? v : r[2])

function _legend_elem(
    kind::Int64,
    points::Vector{NTuple{2, Float64}};
    color = nothing,
    alpha::Real = 1.0,
    linewidth = nothing,
    linestyle = nothing,
    linecap = nothing,
    joinstyle = nothing,
    marker = nothing,
    markersize = nothing,
    strokecolor = nothing,
    strokewidth = nothing,
    patterns::Vector{FillPattern} = FillPattern[],
    shape::Vector{LegendShape} = LegendShape[],
)::LegendElem
    return LegendElem(
        kind, points, _opt_color(color), Float64(alpha), _opt_num(linewidth),
        _opt_dash(linestyle), _opt_style(linecap), _opt_style(joinstyle),
        _opt_marker(marker), _opt_num(markersize), _opt_color(strokecolor),
        _opt_num(strokewidth), patterns, shape,
    )
end

"""
    LineElement(; color, linewidth, linestyle, points = [(0, 0.5), (1, 0.5)], ...)

A line for a [`Legend`](@ref) entry. `points` are fractions of the patch.
Anything left out follows the legend's `linecolor`, `linewidth`, ...
"""
LineElement(;
    color = nothing, linecolor = color, points = nothing, linepoints = points,
    colormap = :viridis, linecolormap = colormap, colorrange = automatic, linecolorrange = colorrange, kwargs...,
) = _legend_elem(
    LEGEND_ELEM_LINE, _fraction_points(linepoints, _linepoints());
    color = _elem_color(linecolor, linecolormap, linecolorrange), kwargs...,
)

"""
    MarkerElement(; color, marker, markersize, points = [(0.5, 0.5)], ...)

A marker for a [`Legend`](@ref) entry.
"""
MarkerElement(;
    color = nothing, markercolor = color, points = nothing, markerpoints = points,
    strokecolor = nothing, markerstrokecolor = strokecolor, strokewidth = nothing,
    markerstrokewidth = strokewidth, colormap = :viridis, markercolormap = colormap,
    colorrange = automatic, markercolorrange = colorrange, kwargs...,
) = _legend_elem(
    LEGEND_ELEM_MARKER, _fraction_points(markerpoints, _markerpoints());
    color = _elem_color(markercolor, markercolormap, markercolorrange), strokecolor = markerstrokecolor, strokewidth = markerstrokewidth,
    kwargs...,
)

"""
    PolyElement(; color, strokecolor, strokewidth, points = unit square, ...)

A filled polygon for a [`Legend`](@ref) entry.
"""
PolyElement(;
    color = nothing, polycolor = color, patterns = FillPattern[], points = nothing, polypoints = points,
    strokecolor = nothing, polystrokecolor = strokecolor, strokewidth = nothing,
    polystrokewidth = strokewidth, colormap = :viridis, polycolormap = colormap,
    colorrange = automatic, polycolorrange = colorrange, kwargs...,
) = _legend_elem(
    LEGEND_ELEM_POLY, _fraction_points(polypoints, _polypoints());
    color = polycolor isa FillPattern ? nothing : _elem_color(polycolor, polycolormap, polycolorrange), strokecolor = polystrokecolor,
    strokewidth = polystrokewidth, patterns = polycolor isa FillPattern ? [polycolor] : patterns, kwargs...,
)

_shape_elem(
    kind::Int64; color = nothing, alpha::Real = 1.0, grid = automatic, limits = nothing, colorrange = automatic,
    colormap = :viridis, solid = automatic, at = (), size = nothing,
)::LegendElem = _legend_elem(
    kind, _markerpoints(); color, alpha, shape = LegendShape[LegendShape(
        attr_convert(Val{:Grid}(), grid), limits === nothing ? (NaN, NaN, NaN, NaN) : attr_convert(Val{:Box2}(), limits),
        attr_convert(Val{:Range}(), colorrange), to_colormap_spec(colormap), attr_convert(Val{:Shape}(), solid),
        attr_convert(Val{:Points3}(), at), _opt_num(size),
    )],
)
"""
    ImageElement(; data, limits = ((0, 1), (0, 1)), colormap, colorrange, interpolate = false)

A small picture for a [`Legend`](@ref) entry. `data` is a matrix of numbers or colors.
"""
ImageElement(;
    data = automatic, limits = nothing, colormap = :viridis, colorrange = automatic, interpolate::Bool = false, alpha = 1.0,
) = _shape_elem(interpolate ? LEGEND_ELEM_IMAGE : LEGEND_ELEM_HEATMAP; grid = data, limits, colormap, colorrange, alpha)
"""
    MeshElement(; mesh, color, alpha)

A 3D shape for a [`Legend`](@ref) entry, seen from (1, 1, 1). It should lie between -1 and 1.
"""
MeshElement(; mesh = automatic, color = nothing, alpha = 1.0) = _shape_elem(LEGEND_ELEM_MESH; solid = mesh, color, alpha)
"""
    MeshScatterElement(; position = [Point3f(0)], marker, markersize = 0.8, color, alpha)

Shaded 3D markers for a [`Legend`](@ref) entry, seen from (1, 1, 1).
"""
MeshScatterElement(; position = (), marker = automatic, markersize = nothing, color = nothing, alpha = 1.0) =
    _shape_elem(LEGEND_ELEM_MESHSCATTER; solid = marker, at = position, size = markersize, color, alpha)

"The surface `(x, y, z)`; its heights are the numbers for the colormap."
function attr_convert(::Val{:Shape}, s::Tuple{Any, Any, AbstractMatrix{<:Real}})::ShapeMesh
    z = s[3]
    nx, ny = Int64(size(z, 1)), Int64(size(z, 2))
    at(v, i::Int64, n::Int64) = v isa AbstractVector ? Float64(v[i]) :
        (e = _ends2(v isa ClosedInterval ? (v.left, v.right) : v); e[1] + (e[2] - e[1]) * Float64(i - 1) / Float64(n - 1))
    pts = _V3[(at(s[1], i, nx), at(s[2], j, ny), Float64(z[i, j])) for j in Int64(1):ny for i in Int64(1):nx]
    return ShapeMesh(
        pts, _V3[], _surface_grid_faces(_xs3(pts), _ys3(pts), _zs3(pts), nx, ny), Float64[p[3] for p in pts],
    )
end

"Changes to legend symbols, for lines, markers and patches."
_legend_changes(nt) = (
    _changes(LEGEND_ELEM_LINE; nt...), _changes(LEGEND_ELEM_MARKER; nt...), _changes(LEGEND_ELEM_POLY; nt...),
)
function _changes(
    kind::Int64; color = nothing, linecolor = color, markercolor = color, polycolor = color, points = nothing,
    linepoints = points, markerpoints = points, polypoints = points, strokecolor = nothing, strokewidth = nothing,
    markerstrokecolor = strokecolor, markerstrokewidth = strokewidth, polystrokecolor = strokecolor,
    polystrokewidth = strokewidth, polystrokestyle = nothing, linestyle = nothing, linewidth = nothing,
    linecap = nothing, joinstyle = nothing, marker = nothing, markersize = nothing, alpha = NaN,
)::LegendElem
    line, dot = kind == LEGEND_ELEM_LINE, kind == LEGEND_ELEM_MARKER
    return _legend_elem(
        kind, _fraction_points(line ? linepoints : dot ? markerpoints : polypoints, NTuple{2, Float64}[]);
        color = line ? linecolor : dot ? markercolor : polycolor, alpha, linewidth,
        linestyle = kind == LEGEND_ELEM_POLY && polystrokestyle !== nothing ? polystrokestyle : linestyle, linecap,
        joinstyle, marker, markersize, strokecolor = dot ? markerstrokecolor : polystrokecolor,
        strokewidth = dot ? markerstrokewidth : polystrokewidth,
    )
end
function _changed(e::LegendElem, l::PlotLabel, cmap::ColorMap)::LegendElem
    o = e.kind == LEGEND_ELEM_LINE ? l.line : e.kind == LEGEND_ELEM_MARKER ? l.marker : l.poly
    number(c::RGBA4)::RGBA4 = isnan(c[2]) && !isnan(c[1]) ? map_color(cmap, c[1]) : c
    c, sc = number(o.color), number(o.strokecolor)
    return LegendElem(
        e.kind, isempty(o.points) ? e.points : o.points, isnan(c[4]) ? e.color : c, _or(o.alpha, e.alpha),
        _or(o.linewidth, e.linewidth), _or(o.linestyle, e.linestyle), _or(o.linecap, e.linecap),
        _or(o.joinstyle, e.joinstyle), _or(o.marker, e.marker), _or(o.markersize, e.markersize),
        isnan(sc[4]) ? e.strokecolor : sc, _or(o.strokewidth, e.strokewidth), isempty(o.patterns) ? e.patterns : o.patterns, e.shape,
    )
end

_line_elem(p, dash::DashSpec)::LegendElem =
    LineElement(; color = p.color, linewidth = p.linewidth, linestyle = dash)
_poly_elem(p, strokecolor::RGBA4, strokewidth::Float64)::LegendElem =
    PolyElement(; color = p.color, strokecolor, strokewidth, patterns = getfield(p, :style).patterns)

"Legend elements that stand for a plot (`legendelements` upstream)."
legendelements(e::LegendElem)::Vector{LegendElem} = LegendElem[e]
legendelements(p::Union{LinesPlot, HVLines, ABLines, SegmentsPlot})::Vector{LegendElem} =
    LegendElem[_line_elem(p, DashSpec(p.linestyle, p.dash_pattern))]
legendelements(p::ArrowsPlot)::Vector{LegendElem} =
    LegendElem[LineElement(; color = p.color, linewidth = p.shaftwidth)]
legendelements(p::BracketPlot)::Vector{LegendElem} = LegendElem[_line_elem(p, p.dash)]
legendelements(p::Union{BarPlotData, BandPlot, PolyPlot, FilledCurve})::Vector{LegendElem} =
    LegendElem[_poly_elem(p, p.strokecolor, p.strokewidth)]
legendelements(p::HVSpan)::Vector{LegendElem} =
    LegendElem[_poly_elem(p, p.strokecolor, p.strokewidth)]
legendelements(p::ScatterPlot)::Vector{LegendElem} = LegendElem[
    MarkerElement(;
        color = p.color, marker = isempty(p.markers) ? MarkerSpec(p.marker, p.marker_char) : p.markers[1],
        markersize = p.markersize, strokecolor = p.strokecolor, strokewidth = p.strokewidth,
    ),
]
legendelements(p::Union{LineBuffer3D, ScatterBuffer3D})::Vector{LegendElem} = legendelements(getfield(p, :plot))
legendelements(p::HeatmapPlot)::Vector{LegendElem} = LegendElem[
    isempty(p.shade) || isempty(p.shade[1].total) ? _shape_elem(LEGEND_ELEM_HEATMAP; colormap = p.colormap) :
        PolyElement(; color = p.colormap.colors[end]),
]
legendelements(p::ImagePlot)::Vector{LegendElem} =
    LegendElem[_shape_elem(LEGEND_ELEM_IMAGE; colormap = p.style.cmap.spec)]
legendelements(p::MeshPlot)::Vector{LegendElem} = LegendElem[_shape_elem(LEGEND_ELEM_MESH)]
"One color of all corners, or nothing."
function legendelements(p::MeshBuffer3D)::Vector{LegendElem}
    c = isempty(p.r) ? UNSET_COLOR : (p.r[1], p.g[1], p.b[1], p.a[1])
    if p.symbol == LEGEND_ELEM_MESHSCATTER
        for i in eachindex(p.r)
            (p.r[i], p.g[i], p.b[i], p.a[i]) == c || (c = UNSET_COLOR; break)
        end
        isnan(c[4]) || (c = (c[1], c[2], c[3], 1.0))
    else
        c = UNSET_COLOR # the color of the legend, as in Makie
    end
    return LegendElem[_shape_elem(p.symbol; color = c, colormap = p.style.cmap.spec, alpha = p.style.cmap.alpha)]
end
"`plot => (; markersize = 20)` changes how the plot looks in the legend."
legendelements(p::Pair)::Vector{LegendElem} =
    (l = PlotLabel("", _legend_changes(p[2])...); LegendElem[_changed(e, l, PlotStyle().cmap) for e in legendelements(p[1])])
legendelements(p::Arrows3D)::Vector{LegendElem} = LegendElem[
    LineElement(; color = isempty(p.shaftcolors) ? CLEAR : p.shaftcolors[1]),
]
function legendelements(v::AbstractVector)::Vector{LegendElem}
    out = LegendElem[]
    for x in v
        append!(out, legendelements(x))
    end
    return out
end
legendelements(::Tuple{})::Vector{LegendElem} = LegendElem[]
legendelements(t::Tuple)::Vector{LegendElem} =
    append!(legendelements(first(t)), legendelements(Base.tail(t)))

const NO_STYLE = PlotStyle()
# ── Entries ──────────────────────────────────────────────────────────────────
function _add_entry!(
    out::Vector{LegendEntry},
    kinds::Vector{Int64},
    kind::Int64,
    label::String,
    p,
    merge::Bool,
    unique::Bool,
    st::PlotStyle,
)
    if !isempty(st.labels) # a list, or with changes
        for l in st.labels
            _add_entry!(
                out, kinds, kind, length(st.labels) == 1 ? label : l.text,
                LegendElem[_changed(e, l, st.cmap) for e in legendelements(p)], merge, unique, NO_STYLE,
            )
        end
        return nothing
    end
    isempty(label) && return nothing
    for i in eachindex(out)
        out[i].label == label || continue
        unique && kinds[i] == kind && return nothing
        merge || continue
        append!(out[i].elements, legendelements(p))
        return nothing
    end
    push!(out, LegendEntry(label, legendelements(p)))
    push!(kinds, kind)
    return nothing
end

function _join_entry!(e::LegendEntry, p, st::PlotStyle)
    more = legendelements(p)
    append!(e.elements, isempty(st.labels) ? more : LegendElem[_changed(m, st.labels[1], st.cmap) for m in more])
    return nothing
end

"Entries for the labelled plots of an axis, in plot order."
function _axis_entries!(
    out::Vector{LegendEntry},
    kinds::Vector{Int64},
    ax::Axis,
    merge::Bool,
    unique::Bool,
)
    last_entry = 0
    last_style = PlotStyle()
    for (kind, i) in ax.plot_order
        style = _plot_style(ax, kind, i)
        if kind == PLOT_SCATTER && last_entry > 0 && style === last_style
            # The markers of a scatterlines or stem plot join its entry.
            _join_entry!(out[last_entry], ax.scatters[i], style)
            continue
        end
        last_style = style
        count = length(out)
        if kind == PLOT_LINES
            _add_entry!(out, kinds, kind, ax.lines[i].label, ax.lines[i], merge, unique, style)
        elseif kind == PLOT_SCATTER
            _add_entry!(out, kinds, kind, ax.scatters[i].label, ax.scatters[i], merge, unique, style)
        elseif kind == PLOT_BARPLOT
            _add_entry!(out, kinds, kind, ax.bars[i].label, ax.bars[i], merge, unique, style)
        elseif kind == PLOT_HVLINES
            _add_entry!(out, kinds, kind, ax.hvlines[i].label, ax.hvlines[i], merge, unique, style)
        elseif kind == PLOT_HVSPAN
            _add_entry!(out, kinds, kind, ax.hvspans[i].label, ax.hvspans[i], merge, unique, style)
        elseif kind == PLOT_ABLINES
            _add_entry!(out, kinds, kind, ax.ablines[i].label, ax.ablines[i], merge, unique, style)
        elseif kind == PLOT_SEGMENTS
            _add_entry!(out, kinds, kind, ax.segments[i].label, ax.segments[i], merge, unique, style)
        elseif kind == PLOT_FILLEDCURVE
            p = ax.filledcurves[i]
            _add_entry!(out, kinds, kind, p.label, p, merge, unique, style)
        elseif kind == PLOT_BAND
            _add_entry!(out, kinds, kind, ax.bands[i].label, ax.bands[i], merge, unique, style)
        elseif kind == PLOT_POLY
            _add_entry!(out, kinds, kind, ax.polys[i].label, ax.polys[i], merge, unique, style)
        elseif kind == PLOT_ARROWS
            _add_entry!(out, kinds, kind, ax.arrows[i].label, ax.arrows[i], merge, unique, style)
        elseif kind == PLOT_HEATMAP
            _add_entry!(out, kinds, kind, ax.heatmaps[i].label, ax.heatmaps[i], merge, unique, style)
        elseif kind == PLOT_IMAGE
            _add_entry!(out, kinds, kind, ax.images[i].label, ax.images[i], merge, unique, style)
        elseif kind == PLOT_MESH
            _add_entry!(out, kinds, kind, ax.meshes[i].label, ax.meshes[i], merge, unique, style)
        elseif kind == PLOT_BRACKET
            _add_entry!(out, kinds, kind, ax.brackets[i].label, ax.brackets[i], merge, unique, style)
        end
        last_entry = length(out) > count ? length(out) : 0
    end
    return out
end

function _axis_entries!(
    out::Vector{LegendEntry}, kinds::Vector{Int64}, ax::Axis3, merge::Bool, unique::Bool,
)
    last_entry = 0
    last_style = PlotStyle()
    for (kind, i) in ax.plot_order
        kind == PLOT3D_FLAT && continue
        style = kind == PLOT3D_LINES ? ax.lines[i].plot.style : kind == PLOT3D_SCATTER ? ax.scatters[i].plot.style :
            kind == PLOT3D_MESH ? ax.meshes[i].style : ax.arrows[i].buffer.style
        if kind == PLOT3D_SCATTER && last_entry > 0 && style === last_style
            _join_entry!(out[last_entry], ax.scatters[i], style)
            continue
        end
        last_style = style
        count = length(out)
        if kind == PLOT3D_LINES
            _add_entry!(out, kinds, -kind, ax.lines[i].label, ax.lines[i], merge, unique, style)
        elseif kind == PLOT3D_SCATTER
            _add_entry!(out, kinds, -kind, ax.scatters[i].label, ax.scatters[i], merge, unique, style)
        elseif kind == PLOT3D_MESH
            _add_entry!(out, kinds, -kind, ax.meshes[i].label, ax.meshes[i], merge, unique, style)
        else
            _add_entry!(out, kinds, -kind, ax.arrows[i].label, ax.arrows[i], merge, unique, style)
        end
        last_entry = length(out) > count ? length(out) : 0
    end
    return _axis_entries!(out, kinds, ax.flat, merge, unique)
end

_legend_title(::Nothing) = ("", false)
_legend_title(s::_AnyText) = (_text_string(s), !isempty(_text_string(s)))
_label_count(v::AbstractVector) = length(v)
_label_count(t::Tuple) = length(t)

"One group from contents and labels, given as vectors or (for mixed plots) tuples."
function _entry_group(contents, labels, title)::LegendGroup
    _label_count(contents) == _label_count(labels) ||
        throw(ArgumentError("Legend: the number of elements and labels must be equal"))
    entries = LegendEntry[]
    _push_entries!(entries, contents, labels)
    name, has = _legend_title(title)
    return LegendGroup(name, has, entries)
end
function _push_entries!(entries::Vector{LegendEntry}, contents::AbstractVector, labels)
    for i in eachindex(contents)
        push!(entries, LegendEntry(_text_string(labels[i]), legendelements(contents[i])))
    end
    return nothing
end
_push_entries!(::Vector{LegendEntry}, ::Tuple{}, labels) = nothing
function _push_entries!(entries::Vector{LegendEntry}, contents::Tuple, labels)
    label = _text_string(labels[length(entries) + 1])
    push!(entries, LegendEntry(label, legendelements(first(contents))))
    return _push_entries!(entries, Base.tail(contents), labels)
end

# ── Constructors ─────────────────────────────────────────────────────────────
function _new_legend(
    th::Theme, attrs::LegendAttrs, groups::Vector{LegendGroup}, live::Bool, merge::Bool,
    unique::Bool,
)
    one_ = Int64(1)
    return Legend(one_, one_, one_, one_, attrs, _theme_fonts(th), groups, live, merge, unique)
end

function _place_legend!(gp::GridPosition, groups::Vector{LegendGroup}, nt::NamedTuple)
    th = _parent_theme(gp)
    attrs = _legend_attrs(th)
    _setattrs!(attrs, nt)
    lg = _new_legend(th, attrs, groups, false, false, false)
    lg.row, lg.col, lg.row2, lg.col2 = gp.row, gp.col, gp.row2, gp.col2
    push!(gp.subgrid === nothing ? gp.figure.legends : gp.subgrid.legends, lg)
    return lg
end

"""
    Legend(fig[row, col], ax, title = nothing; merge = false, unique = false, ...)
    Legend(fig[row, col], elements, labels, title = nothing; ...)
    Legend(fig[row, col], elementgroups, labelgroups, titles; ...)

A legend in the layout. Entries come from the labelled plots of an axis (or a
vector of axes), or from explicit plots and `LineElement`, `MarkerElement` and
`PolyElement`s. An entry can stack several elements: `[line, marker]`.
Every attribute of Makie's `Legend` is accepted.

Mixing plot types compiles to WebAssembly when they are passed as a tuple:
`Legend(fig[1, 2], (line, scatter), ["fit", "data"])`.
"""
function Legend(
    gp::GridPosition,
    ax::Union{Axis, Axis3, AbstractVector{Axis}},
    title = nothing;
    merge::Bool = false,
    unique::Bool = false,
    kwargs...,
)
    entries = LegendEntry[]
    kinds = Int64[]
    if ax isa Union{Axis, Axis3}
        _axis_entries!(entries, kinds, ax, merge, unique)
    else
        for a in ax
            _axis_entries!(entries, kinds, a, merge, unique)
        end
    end
    name, has = _legend_title(title)
    return _place_legend!(gp, LegendGroup[LegendGroup(name, has, entries)], values(kwargs))
end

function Legend(
    gp::GridPosition,
    contents::Union{AbstractVector, Tuple},
    labels::Union{AbstractVector{<:AbstractString}, Tuple{Vararg{AbstractString}}},
    title = nothing;
    kwargs...,
)
    return _place_legend!(gp, LegendGroup[_entry_group(contents, labels, title)], values(kwargs))
end

function Legend(
    gp::GridPosition,
    contents::Union{AbstractVector, Tuple},
    labels::Union{AbstractVector{<:AbstractVector}, Tuple{Vararg{AbstractVector}}},
    titles::Union{AbstractVector, Tuple};
    kwargs...,
)
    length(contents) == length(labels) == length(titles) ||
        throw(ArgumentError("Legend: titles, element groups and label groups must match"))
    groups = LegendGroup[]
    for i in 1:length(contents)
        push!(groups, _entry_group(contents[i], labels[i], titles[i]))
    end
    return _place_legend!(gp, groups, values(kwargs))
end

"`:rt`, `:lb`, ... or a tuple of alignments to (halign, valign)."
function _legend_position(p::Symbol)::NTuple{2, Float64}
    h = (p === :lt || p === :lc || p === :lb) ? 0.0 :
        (p === :ct || p === :cc || p === :cb) ? 0.5 :
        (p === :rt || p === :rc || p === :rb) ? 1.0 : NaN
    isnan(h) && throw(ArgumentError("legend position must be one of l, c, r followed by t, c, b"))
    v = (p === :lb || p === :cb || p === :rb) ? 0.0 :
        (p === :lc || p === :cc || p === :rc) ? 0.5 : 1.0
    return (h, v)
end
_legend_position(p::Tuple)::NTuple{2, Float64} =
    (attr_convert(Val{:HAlign}(), p[1]), attr_convert(Val{:VAlign}(), p[2]))

"""
    axislegend(ax, title = nothing; position = :rt, merge = false, unique = false, ...)
    axislegend(ax, elements, labels, title = nothing; position = :rt, ...)

Add a legend inside an axis. The first form lists the axis' labelled plots.
`position` is a symbol such as `:lt` or a tuple of alignments such as `(0.1, 0.9)`.
"""
function axislegend(
    ax::Union{Axis, Axis3},
    label_title = nothing;
    title = label_title,
    merge::Bool = false,
    unique::Bool = false,
    kwargs...,
)
    name, has = _legend_title(title)
    group = LegendGroup(name, has, LegendEntry[])
    return _add_axis_legend!(ax, group, true, merge, unique, values(kwargs))
end
function axislegend(
    ax::Union{Axis, Axis3},
    contents::Union{AbstractVector, Tuple},
    labels::Union{AbstractVector{<:AbstractString}, Tuple{Vararg{AbstractString}}},
    title = nothing;
    kwargs...,
)
    group = _entry_group(contents, labels, title)
    return _add_axis_legend!(ax, group, false, false, false, values(kwargs))
end

function _add_axis_legend!(
    ax::Union{Axis, Axis3}, group::LegendGroup, live::Bool, merge::Bool, unique::Bool, nt::NamedTuple,
)
    th = getfield(ax, :theme)
    attrs = _legend_attrs(th)
    # Inside an axis the margin is 6 unless the theme or the call sets one.
    _isset(getfield(th, :legend), Val{:margin}()) || _setattrs!(attrs, (; margin = 6))
    h, v = _legend_position(haskey(nt, :position) ? nt.position : :rt)
    _setattrs!(attrs, (; halign = h, valign = v))
    _setattrs!(attrs, Base.structdiff(nt, NamedTuple{(:position,)}))
    lg = _new_legend(th, attrs, LegendGroup[group], live, merge, unique)
    push!(ax isa Axis3 ? ax.flat.legends : getfield(ax, :legends), lg)
    return lg
end

# ── Layout ───────────────────────────────────────────────────────────────────
"Pixel rects of a legend's contents, group by group."
struct LegendLayout
    titles::Vector{Rect2}
    patches::Vector{Rect2} # entries of all groups, in order
    labels::Vector{Rect2}
end

_is_vertical(lg::Legend) = getfield(lg, :attrs).orientation == 0
_legend_tellwidth(lg::Legend) = lg.tellwidth == -1 ? _is_vertical(lg) : lg.tellwidth == 1
_legend_tellheight(lg::Legend) = lg.tellheight == -1 ? !_is_vertical(lg) : lg.tellheight == 1
_legend_place(lg::Legend, w::Float64, h::Float64) = BlockPlace(
    lg.width, lg.height, w, h, lg.halign, lg.valign, _legend_tellwidth(lg), _legend_tellheight(lg),
    Protrusions(), lg.alignmode,
)
_has_title(lg::Legend, g::LegendGroup) = g.has_title && lg.titlevisible
_auto_tracks(n::Int64) = fill(auto_size(), n)
_group_grid_item(row::Int64, col::Int64, w::Float64, h::Float64) =
    GridItem(row, row, col, col, Protrusions(), w, h)

"Patches and labels of one group: patch | label columns, `nbanks` entries per row."
function _group_grid(lg::Legend, g::LegendGroup)::Tuple{GridSpec, Vector{GridItem}}
    a = getfield(lg, :attrs)
    font = _resolve_font(getfield(lg, :fonts), a.labelfont)
    items = GridItem[]
    rows = cols = Int64(1)
    for n in eachindex(g.entries)
        major, minor = divrem(n - 1, a.nbanks) .+ 1
        i, j = _is_vertical(lg) ? (major, minor) : (minor, major)
        rows, cols = max(rows, i), max(cols, j)
        w, h = _text_box(g.entries[n].label, a.labelsize, font)
        push!(items, _group_grid_item(i, 2 * j - 1, a.patchsize[1], a.patchsize[2]))
        push!(items, _group_grid_item(i, 2 * j, w, h))
    end
    colgaps = SizeSpec[]
    for c in 1:(2 * cols - 1)
        push!(colgaps, fixed_size(isodd(c) ? a.patchlabelgap : a.colgap))
    end
    spec = GridSpec(
        rows, 2 * cols, _auto_tracks(rows), _auto_tracks(2 * cols),
        fill(fixed_size(a.rowgap), rows - 1), colgaps, false, (0.0, 0.0, 0.0, 0.0),
        a.gridshalign, a.gridsvalign,
    )
    return spec, items
end

"Drop empty tracks as `trim!` does: a track goes together with the gap before it."
function _trim_tracks!(used::Vector{Bool}, gaps::Vector{SizeSpec})
    kept = Int64(0)
    i = 1
    while i <= length(used)
        if !used[i] && length(used) > 1
            deleteat!(used, i)
            isempty(gaps) || deleteat!(gaps, i == 1 ? 1 : i - 1)
        else
            kept += 1
            i += 1
        end
    end
    return kept
end

"The outer grid: titles and entry grids. Items are title (if any), then grid, per group."
function _legend_grid(lg::Legend, groups::Vector{LegendGroup})
    a = getfield(lg, :attrs)
    vertical = _is_vertical(lg)
    left = a.titleposition == 0
    # Along the stacking direction every group has a title and a grid track
    # (or shares one track when the title sits beside the grid).
    stacked = vertical != left
    n = length(groups)
    used = Bool[]
    gaps = SizeSpec[]
    for g in groups
        if stacked
            isempty(used) || push!(gaps, fixed_size(a.groupgap))
            push!(used, _has_title(lg, g))
            push!(gaps, fixed_size(a.titlegap))
        else
            isempty(used) || push!(gaps, fixed_size(a.groupgap))
        end
        push!(used, true)
    end
    track = zeros(Int64, length(used)) # position after trimming
    k = 0
    for i in eachindex(used)
        used[i] && (k += 1; track[i] = k)
    end
    main = _trim_tracks!(used, gaps)
    anytitle = any(g -> _has_title(lg, g), groups)
    cross = (!stacked && anytitle) ? Int64(2) : Int64(1)
    crossgaps = cross == 2 ? SizeSpec[fixed_size(a.titlegap)] : SizeSpec[]

    font = _resolve_font(getfield(lg, :fonts), a.titlefont)
    items = GridItem[]
    specs = GridSpec[]
    contents = Vector{GridItem}[]
    for i in 1:n
        t = stacked ? track[2 * i - 1] : track[i]
        c = stacked ? track[2 * i] : track[i]
        if _has_title(lg, groups[i])
            w, h = _text_box(groups[i].title, a.titlesize, font)
            push!(items, vertical ? _group_grid_item(t, 1, w, h) : _group_grid_item(1, t, w, h))
        end
        spec, sub = _group_grid(lg, groups[i])
        w = _grid_reported_size(spec, sub, true)
        h = _grid_reported_size(spec, sub, false)
        push!(items, vertical ? _group_grid_item(c, cross, w, h) : _group_grid_item(cross, c, w, h))
        push!(specs, spec)
        push!(contents, sub)
    end
    rows, cols = vertical ? (main, cross) : (cross, main)
    outer = GridSpec(
        rows, cols, _auto_tracks(rows), _auto_tracks(cols), vertical ? gaps : crossgaps,
        vertical ? crossgaps : gaps, true, a.padding, 0.5, 0.5,
    )
    return outer, items, specs, contents
end

"Size of the legend including its margin."
function _legend_autosize(lg::Legend, groups::Vector{LegendGroup})::NTuple{2, Float64}
    outer, items, _, _ = _legend_grid(lg, groups)
    m = lg.margin
    w = _grid_reported_size(outer, items, true)
    h = _grid_reported_size(outer, items, false)
    return (w + m[1] + m[2], h + m[3] + m[4])
end

_legend_frame(lg::Legend, r::Rect2)::Rect2 = (a = _round_rect(r); m = lg.margin;
    Rect2(a.x + m[1], a.y + m[4], a.w - m[1] - m[2], a.h - m[3] - m[4]))

function _legend_layout(lg::Legend, groups::Vector{LegendGroup}, frame::Rect2)::LegendLayout
    a = getfield(lg, :attrs)
    outer, items, specs, contents = _legend_grid(lg, groups)
    tracks = solve_tracks(outer, items, frame)
    out = LegendLayout(Rect2[], Rect2[], Rect2[])
    k = 0
    for g in eachindex(groups)
        if _has_title(lg, groups[g])
            k += 1
            it = items[k]
            cell = _item_cell(tracks, it)
            push!(out.titles, _align_in_cell(cell, it.width, it.height, a.titlehalign, a.titlevalign))
        end
        k += 1
        # The entry grid aligns itself inside its cell (gridshalign / gridsvalign).
        sub = solve_tracks(specs[g], contents[g], _item_cell(tracks, items[k]))
        for i in 1:2:length(contents[g])
            p, l = contents[g][i], contents[g][i + 1]
            push!(out.patches, _align_in_cell(_item_cell(sub, p), p.width, p.height, 0.5, 0.5))
            push!(
                out.labels,
                _align_in_cell(_item_cell(sub, l), l.width, l.height, a.labelhalign, a.labelvalign),
            )
        end
    end
    return out
end

# ── Drawing ──────────────────────────────────────────────────────────────────
_or(x::Float64, default::Float64) = isnan(x) ? default : x
_or(x::Int64, default::Int64) = x < 0 ? default : x
_or(x::DashSpec, default::DashSpec) = x.code < 0 ? default : x
_or(x::MarkerSpec, default::MarkerSpec) = x.code < 0 ? default : x
function _or_color(c::RGBA4, default::RGBA4, alpha::Float64)::RGBA4
    k = isnan(c[4]) ? default : c
    return (k[1], k[2], k[3], k[4] * alpha)
end

function _draw_legend_elem!(ctx, e::LegendElem, a::LegendAttrs, r::Rect2, family::Int64)
    alpha = e.alpha * a.alpha
    pts = NTuple{2, Float64}[(r.x + p[1] * r.w, r.y + (1.0 - p[2]) * r.h) for p in e.points]
    if e.kind == LEGEND_ELEM_LINE
        c = _or_color(e.color, a.linecolor, alpha)
        lw = _or(e.linewidth, a.linewidth)
        dash = _or(e.linestyle, a.linestyle)
        draw_lines!(
            ctx, pts, true, c[1], c[2], c[3], c[4], lw,
            _linestyle_pattern(dash.code, dash.pattern, lw), _or(e.linecap, a.linecap),
            _or(e.joinstyle, a.joinstyle), 10.0,
        )
    elseif e.kind == LEGEND_ELEM_MARKER
        m = _or(e.marker, a.marker)
        c = _or_color(e.color, a.markercolor, alpha)
        sc = _or_color(e.strokecolor, a.markerstrokecolor, alpha)
        for p in pts
            m.code == MARKER_IMAGE ? _draw_image_marker!(
                ctx, m, p[1], p[2], _or(e.markersize, a.markersize), _or(e.markersize, a.markersize), 0.0,
            ) : m.code == MARKER_PATH ? _draw_path_marker!(
                ctx, m.path, p[1], p[2], _or(e.markersize, a.markersize), _or(e.markersize, a.markersize),
                0.0, c, sc, _or(e.strokewidth, a.markerstrokewidth),
            ) : _draw_single_marker!(
                ctx, m.code, m.char, p[1], p[2], _or(e.markersize, a.markersize), 0.0, c, sc,
                _or(e.strokewidth, a.markerstrokewidth), family,
            )
        end
    elseif e.kind == LEGEND_ELEM_IMAGE || e.kind == LEGEND_ELEM_HEATMAP
        _draw_legend_picture!(ctx, e, a, r, alpha)
    elseif e.kind != LEGEND_ELEM_POLY
        _draw_legend_shape!(ctx, e, a, r, alpha)
    else
        c = _or_color(e.color, a.polycolor, alpha)
        sc = _or_color(e.strokecolor, a.polystrokecolor, alpha)
        if !isempty(e.patterns)
            _fill_pattern!(ctx, [pts], e.patterns[1], (r.x, r.y + r.h))
            c = CLEAR
        end
        _draw_legend_poly!(ctx, pts, c, sc, _or(e.strokewidth, a.polystrokewidth), _or(e.linestyle, a.linestyle))
    end
    return nothing
end

"Colors of numbers, between the ends of `range` or of the numbers themselves."
function _range_colors(v::Vector{Float64}, spec::ColormapSpec, range::NTuple{2, Float64}, alpha::Float64)::Vector{RGBA4}
    m = _with_range(
        ColorMap(spec, range[1], range[2], IDENTITY_SCALE, CLEAR, CLEAR, false, false, CLEAR, alpha), v,
    )
    return RGBA4[map_color(m, x) for x in v]
end
function _draw_legend_picture!(ctx, e::LegendElem, a::LegendAttrs, r::Rect2, alpha::Float64)
    s, smooth = e.shape[1], e.kind == LEGEND_ELEM_IMAGE
    grid = s.grid.rows > 0 ? s.grid : smooth ? a.imagevalues : a.heatmapvalues
    lim = isnan(s.limits[1]) ? (smooth ? a.imagelimits : a.heatmaplimits) : s.limits
    range = isnan(s.range[1]) ? (smooth ? a.imagecolorrange : a.heatmapcolorrange) : s.range
    px = isempty(grid.values) ? grid.colors : _range_colors(grid.values, s.cmap, range, alpha)
    grid.rows > 0 && !isempty(px) || return nothing
    draw_image_scaled!(
        ctx, px, grid.rows, Int64(length(px)) ÷ grid.rows, r.x + lim[1] * r.w, r.y + (1.0 - lim[3]) * r.h,
        (lim[2] - lim[1]) * r.w, -(lim[4] - lim[3]) * r.h, smooth,
    )
    return nothing
end

"The default surface: 11 by 11 points of a cubic."
function _legend_surface()::ShapeMesh
    z = [-0.007 * Float64(x)^3 * (1.0 - 0.05 * Float64(y)^2) for x in -5:5, y in -5:5]
    return attr_convert(Val{:Shape}(), ((-0.7, 0.7), (-0.7, 0.7), z))
end
"A 3D shape, seen from (1, 1, 1) with z up. Only the markers of a mesh scatter are shaded."
function _draw_legend_shape!(ctx, e::LegendElem, a::LegendAttrs, r::Rect2, alpha::Float64)
    s, dots = e.shape[1], e.kind == LEGEND_ELEM_MESHSCATTER
    m = !isempty(s.solid.points) ? s.solid :
        dots ? a.meshscattermarker : e.kind == LEGEND_ELEM_MESH ? a.mesh : a.surfacedata
    if isempty(m.points)
        m = dots ? attr_convert(Val{:Shape}(), Sphere(Point3f(0, 0, 0), 1.0)) : e.kind == LEGEND_ELEM_SURFACE ? _legend_surface() :
            attr_convert(Val{:Shape}(), Rect3(-0.7, -0.7, -0.7, 1.4, 1.4, 1.4))
    end
    c = _or_color(e.color, dots ? a.meshscattercolor : a.meshcolor, alpha)
    values = e.kind == LEGEND_ELEM_SURFACE && !isempty(a.surfacevalues.values) ? a.surfacevalues.values : m.values
    cols = _range_colors(values, s.cmap, isnan(s.range[1]) ? a.surfacecolorrange : s.range, alpha)
    size = dots ? _or(s.size, a.meshscattersize) : 1.0
    places = !dots ? _V3[(0.0, 0.0, 0.0)] : isempty(s.at) ? a.meshscatterpoints : s.at
    k = 0.5 * min(r.w, r.h)
    x, y, z = Float64[], Float64[], Float64[]
    cr, cg, cb, ca, faces = Float64[], Float64[], Float64[], Float64[], Int64[]
    far = 0.0
    for place in places
        first = Int64(length(x))
        for i in eachindex(m.points)
            p = m.points[i]
            p = _v3_add(place, _turned(a.meshscatterrotation, (size * p[1], size * p[2], size * p[3])))
            q = _from_corner(p)
            push!(x, k * q[1]); push!(y, -k * q[2]); push!(z, -q[3])
            far = max(far, abs(k * q[1]), abs(k * q[2]))
            v = isempty(cols) ? c : cols[min(i, length(cols))]
            dots && !isempty(m.normals) && (v = _legend_light(v, _from_corner(_turned(a.meshscatterrotation, m.normals[i]))))
            push!(cr, v[1]); push!(cg, v[2]); push!(cb, v[3]); push!(ca, v[4])
        end
        for f in m.faces
            push!(faces, first + f)
        end
    end
    half = ceil(far) + 2.0
    x0, y0 = floor(r.x + 0.5 * r.w - half), floor(r.y + 0.5 * r.h - half)
    dx, dy = r.x + 0.5 * r.w - x0, r.y + 0.5 * r.h - y0
    draw_mesh!(
        ctx, Float64[v + dx for v in x], Float64[v + dy for v in y], z, cr, cg, cb, ca, faces, x0, y0,
        Int64(2.0 * half + 1.0), Int64(2.0 * half + 1.0),
    )
    return nothing
end
"Right, up and towards the viewer, for someone who looks from (1, 1, 1) to the origin."
_from_corner(p::_V3)::_V3 = (
    0.7071067811865476 * (p[2] - p[1]), 0.408248290463863 * (2.0 * p[3] - p[1] - p[2]),
    0.5773502691896258 * (p[1] + p[2] + p[3]),
)
"Light on a small shape. Makie's highlight there depends on the place in the figure; it is left out."
function _legend_light(c::RGBA4, n::_V3)::RGBA4
    d = 0.45 + 0.5 * max(0.0, -_v3_dot(DEFAULT_LIGHT_DIR_CAM, _v3_normalize(n)))
    return (d * c[1], d * c[2], d * c[3], c[4])
end

function _draw_legend_poly!(
    ctx, pts::Vector{NTuple{2, Float64}}, c::RGBA4, sc::RGBA4, width::Float64, dash::DashSpec,
)
    length(pts) >= 3 || return nothing
    begin_path(ctx)
    move_to(ctx, pts[1][1], pts[1][2])
    for i in 2:length(pts)
        line_to(ctx, pts[i][1], pts[i][2])
    end
    close_path(ctx)
    if c[4] > 0.0
        set_fill_rgba(ctx, 255.0 * c[1], 255.0 * c[2], 255.0 * c[3], c[4])
        fill_nonzero(ctx)
    end
    if width > 0.0 && sc[4] > 0.0
        _set_stroke!(ctx, sc, width)
        pattern = _linestyle_pattern(dash.code, dash.pattern, width)
        set_line_style!(ctx, pattern, Int64(0), Int64(0), 10.0)
        stroke(ctx)
        set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
    end
    return nothing
end

_rect_points(r::Rect2) = NTuple{2, Float64}[
    (r.x, r.y), (r.x + r.w, r.y), (r.x + r.w, r.y + r.h), (r.x, r.y + r.h),
]

function _draw_legend_groups!(ctx, lg::Legend, groups::Vector{LegendGroup}, rect::Rect2)
    a = getfield(lg, :attrs)
    fonts = getfield(lg, :fonts)
    frame = _legend_frame(lg, rect)
    solid = DashSpec(LINESTYLE_SOLID, Float64[])
    # Makie draws frame and background as one polygon, hidden by `framevisible`.
    a.framevisible && _draw_legend_poly!(
        ctx, _rect_points(frame), a.backgroundcolor, a.framecolor, a.framewidth, solid,
    )
    lay = _legend_layout(lg, groups, frame)
    titlefont = _resolve_font(fonts, a.titlefont)
    labelfont = _resolve_font(fonts, a.labelfont)
    just = isnan(a.labeljustification) ? a.labelhalign : a.labeljustification
    t = k = 0
    for g in groups
        if _has_title(lg, g)
            t += 1
            r = lay.titles[t]
            _draw_text_block!(
                ctx, g.title, r.x + 0.5 * r.w, r.y + 0.5 * r.h, a.titlesize, titlefont, 0.5,
                1.0, 0.0, a.titlecolor,
            )
        end
        for e in g.entries
            k += 1
            p = lay.patches[k]
            _draw_legend_poly!(
                ctx, _rect_points(p), a.patchcolor, a.patchstrokecolor, a.patchstrokewidth, solid,
            )
            for el in e.elements
                _draw_legend_elem!(ctx, el, a, p, labelfont.family)
            end
            r = lay.labels[k]
            _draw_text_block!(
                ctx, e.label, r.x + 0.5 * r.w, r.y + 0.5 * r.h, a.labelsize, labelfont, just,
                1.0, 0.0, a.labelcolor,
            )
        end
    end
    return nothing
end

_has_entries(groups::Vector{LegendGroup}) = any(g -> !isempty(g.entries), groups)

function draw_legend!(ctx, lg::Legend, r::Rect2)
    _has_entries(lg.groups) && _draw_legend_groups!(ctx, lg, lg.groups, r)
    return nothing
end

"Groups of an axis legend; live ones list the plots the axis has right now."
function _axis_legend_groups(ax::Union{Axis, Axis3}, lg::Legend)::Vector{LegendGroup}
    lg.live || return lg.groups
    entries = _axis_entries!(LegendEntry[], Int64[], ax, lg.merge, lg.unique)
    return LegendGroup[LegendGroup(lg.groups[1].title, lg.groups[1].has_title, entries)]
end

function _draw_axis_legends!(ctx, ax::Union{Axis, Axis3}, irect::Rect2)
    for lg in (ax isa Axis3 ? ax.flat.legends : getfield(ax, :legends))
        groups = _axis_legend_groups(ax, lg)
        _has_entries(groups) || continue
        w, h = _legend_autosize(lg, groups)
        p = BlockPlace(lg.width, lg.height, w, h, lg.halign, lg.valign)
        _draw_legend_groups!(ctx, lg, groups, _place(irect, p))
    end
    return nothing
end
