# Constructors of Colorbar, Label and Box (types: block_types.jl).

"One color for the whole border, as Makie draws it."
function _expand_colorbar_kwargs(nt::NamedTuple)
    haskey(nt, :spinecolor) || return nt
    c = nt.spinecolor
    return merge(
        (; leftspinecolor = c, rightspinecolor = c, topspinecolor = c, bottomspinecolor = c),
        Base.structdiff(nt, NamedTuple{(:spinecolor,)}),
    )
end

function _build_colorbar(
    gp::GridPosition,
    lo::Float64,
    hi::Float64,
    cmap::ColormapSpec;
    lowclip = nothing,
    highclip = nothing,
    kwargs...,
)
    th = _parent_theme(gp)
    attrs = _colorbar_attrs(th)
    _setattrs!(attrs, _expand_colorbar_kwargs(values(kwargs)))
    clear = (0.0, 0.0, 0.0, 0.0)
    cb = Colorbar(
        gp.row, gp.col, gp.row2, gp.col2, attrs, _theme_fonts(th), lo, hi, cmap, clear,
        clear, false, false, ColorBands(),
    )
    _set_clip!(cb, lowclip, highclip)
    push!(gp.subgrid === nothing ? gp.figure.colorbars : gp.subgrid.colorbars, cb)
    return cb
end

function Colorbar(
    gp::GridPosition;
    limits::Union{Nothing, Tuple{Real, Real}} = nothing,
    colorrange::Union{Nothing, Tuple{Real, Real}} = nothing,
    colormap = nothing,
    kwargs...,
)
    limits === nothing || colorrange === nothing ||
        throw(ArgumentError("Colorbar: `limits` and `colorrange` are aliases, set only one"))
    lims = limits !== nothing ? limits : colorrange !== nothing ? colorrange : (0.0, 1.0)
    cm = colormap === nothing ? _parent_theme(gp).colormap : to_colormap_spec(colormap)
    return _build_colorbar(gp, Float64(lims[1]), Float64(lims[2]), cm; kwargs...)
end

"Makie keeps the color range of a plot in single precision, which the choice of ticks depends on."
_plot_range(v::Float64)::Float64 = Float64(Float32(v))

"""
    Colorbar(fig[row, col], plot; ...)

A colorbar for the colors of a plot: its colormap, range, scale and clip colors.
"""
function Colorbar(gp::GridPosition, hm::HeatmapPlot; kwargs...)
    isempty(hm.shade) || haskey(kwargs, :limits) || haskey(kwargs, :colorrange) || !isnan(hm.colorrange_max) ||
        error("the counts of `datashader!` are only known when the figure is drawn; give the colorbar `limits`")
    m = _heatmap_colors(hm)
    return _plot_colorbar(gp, m, m.lo, m.hi, m.spec; kwargs...)
end
function _plot_colorbar(
    gp::GridPosition, m::ColorMap, lo::Float64, hi::Float64, spec::ColormapSpec; colormap = nothing, kwargs...,
)
    cb = _build_colorbar(
        gp, _plot_range(isnan(lo) ? 0.0 : lo), _plot_range(isnan(hi) ? 1.0 : hi),
        colormap === nothing ? spec : to_colormap_spec(colormap); kwargs...,
    )
    haskey(kwargs, :scale) || (cb.scale = m.scale)
    n = length(m.values)
    if n > 0 # one block per value, as for `colormap = Categorical(:viridis)`
        range = ColorMap(spec, lo, hi, m.scale, CLEAR, CLEAR, false, false, CLEAR, 1.0)
        cb.bands = ColorBands(
            Float64[Float64(i) - 0.5 for i in 1:(n + 1)], RGBA4[map_color(range, v) for v in m.values], CLEAR, CLEAR,
        )
        cb.lo, cb.hi = 0.5, Float64(n) + 0.5
        cb.ticks = (Float64[Float64(i) for i in 1:n], String[string(v) for v in m.values])
        cb.scale = IDENTITY_SCALE
    end
    haskey(kwargs, :lowclip) || m.has_lowclip && (cb.lowclip = m.lowclip; cb.has_lowclip = true)
    haskey(kwargs, :highclip) || m.has_highclip && (cb.highclip = m.highclip; cb.has_highclip = true)
    return cb
end

"The colorbar of a filled contour plot shows its bands (Makie: `extract_colormap(::Contourf)`)."
function Colorbar(gp::GridPosition, p::PolyPlot; kwargs...)
    b = p.bands
    isempty(b.colors) && error("Colorbar: this plot has no color bands")
    cb = _build_colorbar(gp, _plot_range(b.edges[1]), _plot_range(b.edges[end]), p.style.cmap.spec; kwargs...)
    cb.bands = b
    b.below[4] > 0.0 && (cb.lowclip = b.below; cb.has_lowclip = true)
    b.above[4] > 0.0 && (cb.highclip = b.above; cb.has_highclip = true)
    return cb
end

for T in (:ScatterPlot, :LinesPlot, :LineBuffer3D, :ScatterBuffer3D)
    @eval Colorbar(gp::GridPosition, p::$T; kwargs...) =
        _plot_colorbar(gp, p.style.cmap, p.colorrange_min, p.colorrange_max, p.colormap; kwargs...)
end
Colorbar(gp::GridPosition, p::Union{AnyPlot, MeshBuffer3D}; kwargs...) =
    (m = getfield(p, :style).cmap; _plot_colorbar(gp, m, m.lo, m.hi, m.spec; kwargs...))
Colorbar(gp::GridPosition, p::Arrows3D; kwargs...) = Colorbar(gp, p.buffer; kwargs...)

function Label(gp::GridPosition, text::_AnyText; kwargs...)
    th = _parent_theme(gp)
    attrs = _label_attrs(th)
    _setattrs!(attrs, (; text))
    _setattrs!(attrs, values(kwargs))
    lab = Label(gp.row, gp.col, gp.row2, gp.col2, attrs, _theme_fonts(th))
    push!(gp.subgrid === nothing ? gp.figure.labels : gp.subgrid.labels, lab)
    return lab
end
Label(gp::GridPosition; text = "Text", kwargs...) = Label(gp, text; kwargs...)

function Box(gp::GridPosition; kwargs...)
    attrs = _box_attrs(_parent_theme(gp))
    _setattrs!(attrs, values(kwargs))
    bx = Box(gp.row, gp.col, gp.row2, gp.col2, attrs)
    push!(gp.subgrid === nothing ? gp.figure.boxes : gp.subgrid.boxes, bx)
    return bx
end
