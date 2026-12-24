# Recipes composed of the primitive plots, ported from Makie v0.24.17
# src/basic_recipes/*.jl and src/stats/distributions.jl. License: MIT (see VENDORED.md).

copy_style(s::PlotStyle) = PlotStyle(
    s.visible, s.linecap, s.joinstyle, s.miter_limit, s.xautolimits, s.yautolimits, s.cycled,
    s.cmap, s.bounds, s.moved, s.move, PlotStyle[], s.space, s.patterns, PlotLabel[],
    s.numbers, s.given, s.outlines, s.outline_widths, s.offsets,
)

# ── stairs! ──────────────────────────────────────────────────────────────────
"""
    stairs!(ax, x, y; step = :pre, ...)

Step lines; `step` is `:pre`, `:post` or `:center`.
"""
stairs!(ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}; kwargs...) =
    _stairs!(ax, :Stairs, _f64vec(x), _f64vec(y); kwargs...)
stairs!(ax::Axis, y::AbstractVector{<:Real}; kwargs...) = stairs!(ax, _indices(y), y; kwargs...)

function _stairs!(
    ax, plot::Symbol, x::Vector{Float64}, y::Vector{Float64};
    step::Symbol = :pre,
    color = nothing,
    linewidth = nothing,
    linestyle = automatic,
    label = "",
    kwargs...,
)
    step === :pre || step === :post || step === :center ||
        error(_msg("Invalid step ", step, ". Valid options are :pre, :post and :center"))
    st = _style(ax, plot; kwargs...)
    _cycle!(ax, plot, st, color isa Unset, linestyle isa Automatic)
    c, cols = _plot_colors!(ax, plot, false, st, color)
    sx, sy, sc = Float64[], Float64[], RGBA4[]
    n = length(x)
    function add!(a, b, i)
        push!(sx, a)
        push!(sy, b)
        isempty(cols) || push!(sc, cols[i])
        return nothing
    end
    n > 0 && add!(x[1], y[1], 1)
    for i in 1:(n - 1)
        if step === :center
            h = 0.5 * (x[i] + x[i + 1])
            add!(h, y[i], i)
            add!(h, y[i + 1], i + 1)
        else
            step === :pre ? add!(x[i], y[i + 1], i + 1) : add!(x[i + 1], y[i], i)
            add!(x[i + 1], y[i + 1], i + 1)
        end
    end
    step === :center && n > 0 && add!(x[n], y[n], n)
    return _add_lines!(
        ax, sx, sy, st, c, sc, _linewidth(ax, plot, linewidth), _dash(ax, plot, st, linestyle),
        _label!(st, label),
    )
end

# ── scatterlines! ────────────────────────────────────────────────────────────
function scatterlines!(
    ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real};
    color = nothing,
    linewidth = nothing,
    linestyle = automatic,
    marker = nothing,
    markersize = nothing,
    markercolor = automatic,
    markercolormap = automatic,
    markercolorrange = automatic,
    strokecolor = nothing,
    strokewidth = nothing,
    rotation = 0.0,
    markerspace::Symbol = :pixel,
    marker_offset = (0.0, 0.0),
    transform_marker::Bool = false,
    font = nothing,
    label = "",
    glowwidth = nothing,
    glowcolor = nothing,
    kwargs...,
)
    parts = Int64(length(ax.plot_order))
    st = _style(ax, :ScatterLines; kwargs...)
    _cycle!(ax, :ScatterLines, st, color isa Unset, linestyle isa Automatic, marker isa Unset)
    th = getfield(ax, :theme)
    c, cols = _plot_colors!(ax, :ScatterLines, false, st, color)
    mst = st
    if !(markercolormap isa Unset && markercolorrange isa Unset) || markercolor isa Union{Real, AbstractVector{<:Real}}
        mst = copy_style(st)
        m = st.cmap
        lo, hi = markercolorrange isa Unset ? st.given : _colorrange(markercolorrange)
        spec = markercolormap isa Unset ? m.spec : to_colormap_spec(markercolormap)
        mst.cmap = _with_fields(m, (; spec, lo, hi))
    end
    mc, mcols = !(markercolor isa Unset) ? _plot_colors!(ax, :ScatterLines, false, mst, markercolor) :
        mst === st ? (c, cols) : _plot_colors!(ax, :ScatterLines, false, mst, color)
    xs, ys = _f64vec(x), _f64vec(y)
    # Both parts share `st`, which also makes them one legend entry.
    l = _add_lines!(
        ax, xs, ys, st, c, cols, _linewidth(ax, :ScatterLines, linewidth),
        _dash(ax, :ScatterLines, st, linestyle), _label!(st, label),
    )
    ms, mss, msy = _marker_sizes(ax, :ScatterLines, markersize)
    sc, sw = _marker_outline!(ax, :ScatterLines, mst, strokecolor, strokewidth)
    p = _add_scatter!(
        ax, xs, ys, mst, mc, mcols, ms, mss, _mark(ax, :ScatterLines, st, _first_marker(marker)), sc, sw, "",
    )
    p.sizes_y = msy
    marker isa AbstractVector && (p.markers = _marker_list(marker))
    _place_markers!(ax, p, rotation, markerspace, marker_offset, transform_marker, font)
    push!(l.points, p)
    return _link!(ax, parts, l)
end
scatterlines!(ax::Axis, y::AbstractVector{<:Real}; kwargs...) =
    scatterlines!(ax, _indices(y), y; kwargs...)

# ── errorbars! / rangebars! ──────────────────────────────────────────────────
function _range_bars!(
    ax, plot::Symbol, pos::Vector{Float64}, lo::Vector{Float64}, hi::Vector{Float64},
    horizontal::Bool;
    color = nothing,
    linewidth = nothing,
    linestyle = automatic,
    whiskerwidth::Real = 0.0,
    label = "",
    kwargs...,
)
    st = _style(ax, plot; kwargs...)
    _cycle!(ax, plot, st, color isa Unset, linestyle isa Automatic)
    c, cols = _plot_colors!(ax, plot, false, st, color)
    n = length(pos)
    x, y = Vector{Float64}(undef, 2n), Vector{Float64}(undef, 2n)
    along, across = horizontal ? (x, y) : (y, x)
    for i in 1:n
        along[2i - 1], along[2i] = lo[i], hi[i]
        across[2i - 1] = across[2i] = pos[i]
    end
    lw, lws = _scalar_or_each(linewidth, _linewidth(ax, plot, nothing))
    return _add_segments!(
        ax, x, y, st, c, _per_segment(cols, 2n), lw, _dash(ax, plot, st, linestyle),
        _label!(st, label), _per_segment(lws, 2n), Float64(whiskerwidth), horizontal,
    )
end

"""
    errorbars!(ax, x, y, error; direction = :y, whiskerwidth = 0, ...)
    errorbars!(ax, x, y, low, high; ...)

Error bars around `(x, y)`; `whiskerwidth` is in pixels.
"""
errorbars!(
    ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, err::_RealOrVec; kwargs...,
) = errorbars!(ax, x, y, err, err; kwargs...)
function errorbars!(
    ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, low::_RealOrVec,
    high::_RealOrVec; direction::Symbol = :y, kwargs...,
)
    horizontal = !_is_y_direction(direction)
    pos, mid = horizontal ? (_f64vec(y), _f64vec(x)) : (_f64vec(x), _f64vec(y))
    el, eh = _each(low), _each(high)
    lo = Float64[mid[i] - _nth(el, i) for i in eachindex(mid)]
    hi = Float64[mid[i] + _nth(eh, i) for i in eachindex(mid)]
    return _range_bars!(ax, :Errorbars, pos, lo, hi, horizontal; kwargs...)
end

"""
    rangebars!(ax, positions, low, high; direction = :y, whiskerwidth = 0, ...)
"""
function rangebars!(
    ax::Axis, val::AbstractVector{<:Real}, lo::_RealOrVec, hi::_RealOrVec;
    direction::Symbol = :y, kwargs...,
)
    n = length(val)
    l, h = _each(lo), _each(hi)
    return _range_bars!(
        ax, :Rangebars, _f64vec(val), Float64[_nth(l, i) for i in 1:n],
        Float64[_nth(h, i) for i in 1:n], !_is_y_direction(direction); kwargs...,
    )
end

"Style for one part of a recipe that may have its own colormap and color range."
function _part_style(st::PlotStyle, colormap, colorrange)::PlotStyle
    out = copy_style(st)
    m = st.cmap
    lo, hi = colorrange isa Unset ? (m.lo, m.hi) : (Float64(colorrange[1]), Float64(colorrange[2]))
    out.cmap = ColorMap(
        colormap isa Unset ? m.spec : to_colormap_spec(colormap), lo, hi,
        (getfield(m, i) for i in 4:fieldcount(ColorMap))...,
    )
    return out
end

# ── stem! ────────────────────────────────────────────────────────────────────
function stem!(
    ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real};
    offset = 0.0,
    color = nothing,
    stemcolor = nothing,
    trunkcolor = nothing,
    stemcolormap = nothing,
    stemcolorrange = nothing,
    trunkcolormap = nothing,
    trunkcolorrange = nothing,
    stemwidth = nothing,
    trunkwidth = nothing,
    stemlinestyle = automatic,
    trunklinestyle = automatic,
    marker = :circle,
    markersize = nothing,
    strokecolor = nothing,
    strokewidth = nothing,
    label = "",
    kwargs...,
)
    parts = Int64(length(ax.plot_order))
    st = _style(ax, :Stem; kwargs...)
    _cycle!(ax, :Stem, st, color isa Unset || stemcolor isa Unset || trunkcolor isa Unset)
    th = getfield(ax, :theme)
    xs, ys = _f64vec(x), _f64vec(y)
    n = length(xs)
    off = _each(offset)
    base = Float64[_nth(off, i) for i in 1:n]
    lw = th.linewidth
    tst = _part_style(st, trunkcolormap, trunkcolorrange)
    lines = st.cycled[1] < PALETTE_PATCH # `cycle = [:color]` is for the markers only
    lines || (tst.cycled = NO_CYCLE)
    tc, tcs = _plot_colors!(ax, :Stem, false, tst, trunkcolor)
    _add_lines!(
        ax, xs, base, copy_style(st), tc, tcs, _num(ax, :Stem, :trunkwidth, trunkwidth, lw),
        _dash(ax, :Stem, st, trunklinestyle), "",
    )
    sx, sy = Vector{Float64}(undef, 2n), Vector{Float64}(undef, 2n)
    for i in 1:n
        sx[2i - 1] = sx[2i] = xs[i]
        sy[2i - 1], sy[2i] = base[i], ys[i]
    end
    sst = _part_style(st, stemcolormap, stemcolorrange)
    lines || (sst.cycled = NO_CYCLE)
    sc, scs = _plot_colors!(ax, :Stem, false, sst, stemcolor)
    p = _add_segments!(
        ax, sx, sy, st, sc, _per_segment(scs, 2n), _num(ax, :Stem, :stemwidth, stemwidth, lw),
        _dash(ax, :Stem, st, stemlinestyle), _label!(st, label),
    )
    c, cs = _plot_colors!(ax, :Stem, false, st, color)
    ms, mss, msy = _marker_sizes(ax, :Stem, markersize)
    dots = _add_scatter!(
        ax, xs, ys, st, c, cs, ms, mss, _mark(ax, :Stem, st, _first_marker(marker)),
        _marker_outline!(ax, :Stem, st, strokecolor, strokewidth)..., "",
    )
    dots.sizes_y = msy
    marker isa AbstractVector && (dots.markers = _marker_list(marker))
    return _link!(ax, parts, p)
end
stem!(ax::Axis, y::AbstractVector{<:Real}; kwargs...) = stem!(ax, _indices(y), y; kwargs...)

# ── band! ────────────────────────────────────────────────────────────────────
function _add_band!(
    ax, st::PlotStyle, x::Vector{Float64}, lo::Vector{Float64}, hi::Vector{Float64},
    color::RGBA4, colors::Vector{RGBA4}, sc::RGBA4, sw::Float64, horizontal::Bool, label::String,
)
    n = length(x)
    n == length(lo) == length(hi) ||
        error("length of lower band is not equal to length of upper band!")
    push!(ax.bands, BandPlot(x, lo, hi, color, sc, sw, label, colors, horizontal, st))
    _push_plot!(ax, PLOT_BAND, Int64(length(ax.bands)))
    return ax.bands[end]
end

"""
    band!(ax, x, lower, upper; direction = :x, ...)

Area between two curves. A color vector holds one color per `x`, or one per vertex of
the lower and then the upper curve. `strokecolor` may also hold one color per `x`.
"""
function band!(
    ax::Axis, x::AbstractVector{<:Real}, lower::_RealOrVec, upper::_RealOrVec;
    color = nothing,
    strokecolor = nothing,
    strokewidth = nothing,
    direction::Symbol = :x,
    label = "",
    strokecolormap = nothing, # Makie does not use it either; the rest is for lighting
    shading = nothing,
    diffuse = nothing,
    specular = nothing,
    shininess = nothing,
    backlight = nothing,
    matcap = nothing,
    interpolate = nothing,
    uv_transform = nothing,
    kwargs...,
)
    st = _style(ax, :Band; kwargs...)
    _cycle!(ax, :Band, st, color isa Unset)
    c, cols = _plot_colors!(ax, :Band, true, st, color)
    sc, st.outlines = strokecolor isa Cycled ? (_fill_color(ax, :Band, :strokecolor, st, strokecolor), RGBA4[]) :
        _part_colors(ax, :Band, :strokecolor, st, strokecolor, getfield(ax, :theme).patchstrokecolor)
    st.outlines = RGBA4[_faded(q, st.cmap.alpha) for q in st.outlines]
    n = length(x)
    l, h = _each(lower), _each(upper)
    return _add_band!(
        ax, st, _f64vec(x), Float64[_nth(l, i) for i in 1:n], Float64[_nth(h, i) for i in 1:n],
        c, cols, _faded(sc, st.cmap.alpha), _strokewidth(ax, :Band, strokewidth),
        _is_y_direction(direction), _label!(st, label),
    )
end
"Makie's `fill_between!`: `band!` between two curves over `x`."
fill_between!(ax::Axis, x::AbstractVector{<:Real}, y1, y2; kwargs...) =
    band!(ax, x, y1, y2; kwargs...)

# ── pie! ─────────────────────────────────────────────────────────────────────
"""
    pie!(ax, [x, y,] values; radius = 1, inner_radius = 0, offset = 0, offset_radius = 0, ...)

Pie or donut chart; `radius`, `inner_radius` and `offset_radius` may be per slice.
"""
pie!(ax::Axis, values::AbstractVector{<:Real}; kwargs...) = pie!(ax, 0.0, 0.0, values; kwargs...)
function pie!(
    ax::Axis, x::_RealOrVec, y::_RealOrVec, values::AbstractVector{<:Real};
    color = nothing,
    colors = nothing,
    radius = 1.0,
    inner_radius = 0.0,
    offset::Real = 0.0,
    offset_radius = 0.0,
    normalize::Bool = true,
    vertex_per_deg::Real = 1.0,
    strokecolor = :black,
    strokewidth = 1.0,
    label = "",
    kwargs...,
)
    st = _style(ax, :Pie; kwargs...)
    given = color === nothing ? colors : color
    c, cols = _plot_colors!(ax, :Pie, true, st, given === nothing ? :gray : given)
    vals = _f64vec(values)
    px, py = _each(x), _each(y)
    r, ri, ro = _each(radius), _each(inner_radius), _each(offset_radius)
    total = 0.0
    for v in vals
        total += v
    end
    unit = normalize ? 2.0 * pi / total : 1.0
    off = Float64(offset)
    starts, xs, ys = Int64[], Float64[], Float64[]
    a0 = 0.0
    for (i, v) in enumerate(vals)
        a1 = a0 + v * unit
        mid = 0.5 * (a0 + a1) + off
        cx = _nth(px, i) + cos(mid) * _nth(ro, i)
        cy = _nth(py, i) + sin(mid) * _nth(ro, i)
        n = max(2, Int64(ceil((a1 - a0) * 180.0 / pi * Float64(vertex_per_deg))))
        push!(starts, Int64(length(xs) + 1))
        for k in 0:(n - 1)
            a = a0 + (a1 - a0) * Float64(k) / Float64(n - 1) + off
            push!(xs, cx + _nth(r, i) * cos(a))
            push!(ys, cy + _nth(r, i) * sin(a))
        end
        inner = _nth(ri, i)
        for k in (inner == 0.0 ? (0:0) : ((n - 1):-1:0))
            a = a0 + (a1 - a0) * Float64(k) / Float64(n - 1) + off
            push!(xs, cx + inner * cos(a))
            push!(ys, cy + inner * sin(a))
        end
        a0 = a1
    end
    return _add_poly!(
        ax, starts, xs, ys, st, c, cols, _outline!(ax, :Pie, st, strokecolor, strokewidth)..., SOLID,
        _label!(st, label), true,
    )
end

# ── series! ──────────────────────────────────────────────────────────────────
# Makie's default `color = :lighttest`.
const LIGHTTEST = RGBA4[
    (0.3, 0.3, 0.8450980392156863, 1.0), (0.8411764705882353, 0.46862745098039216, 1.0, 1.0),
    (0.3, 0.8450980392156863, 0.8450980392156863, 1.0), (0.3, 0.8019607843137255, 0.3, 1.0),
    (1.0, 1.0, 0.3, 1.0), (1.0, 0.9470588235294117, 0.3, 1.0), (1.0, 0.3, 0.3, 1.0),
]
function _series_colors(color, n::Int64)::Vector{RGBA4}
    color isa Unset && return RGBA4[LIGHTTEST[mod1(i, 7)] for i in 1:n]
    if color isa AbstractVector
        return RGBA4[_color(color[mod1(i, length(color))]) for i in 1:n]
    end
    return categorical_colors(color, n, true)
end

"""
    series!(ax, [x,] curves; labels, color, solid_color, marker, ...)

One line per row of `curves`; giving a marker attribute draws scatterlines.
"""
series!(ax::Axis, x::AbstractVector{<:Real}, curves::AbstractMatrix{<:Real}; kwargs...) =
    _series!(ax, _f64vec(x), _flat(curves), Int64(size(curves, 1)), Int64(size(curves, 2)); kwargs...)
series!(ax::Axis, curves::AbstractMatrix{<:Real}; kwargs...) =
    series!(ax, 1:size(curves, 2), curves; kwargs...)
series!(ax::Axis, flat::AbstractVector{<:Real}, nseries::Int64, npoints::Int64; kwargs...) =
    _series!(ax, Float64[Float64(j) for j in 1:npoints], _f64vec(flat), nseries, npoints; kwargs...)

"Entry `i` of a list, or the one value for all."
_part_of(v, ::Integer) = v
_part_of(v::AbstractVector, i::Integer) = v[i]
function _series!(
    ax, x::Vector{Float64}, flat::Vector{Float64}, ns::Int64, np::Int64;
    color = nothing,
    solid_color = nothing,
    labels = String[],
    linewidth::Real = 2.0,
    linestyle = automatic,
    marker = nothing,
    markersize = nothing,
    markercolor = automatic,
    strokecolor = nothing,
    strokewidth = nothing,
    cycle_color = nothing, # colors always repeat when there are too few
    kwargs...,
)
    parts = Int64(length(ax.plot_order))
    cols = _series_colors(color, ns)
    if solid_color !== nothing
        one, each = _part_colors(ax, :Series, :solid_color, PlotStyle(), solid_color, CLEAR)
        cols = RGBA4[_each_or(each, i, one) for i in 1:ns]
    end
    points = !(
        marker === nothing && markersize === nothing && strokecolor === nothing &&
            strokewidth === nothing
    )
    for i in 1:ns
        ys = Float64[flat[i + (j - 1) * ns] for j in 1:np]
        label = labels isa AbstractVector ? (i <= length(labels) ? labels[i] : "") : _msg("series ", i)
        common = (; color = cols[i], linewidth, linestyle, label)
        if points
            scatterlines!(
                ax, x, ys; common..., marker, markersize, markercolor = _part_of(markercolor, i),
                strokecolor, strokewidth, kwargs...,
            )
        else
            lines!(ax, x, ys; common..., kwargs...)
        end
    end
    return _link!(ax, parts, ax.lines[end])
end

# ── bracket! ─────────────────────────────────────────────────────────────────
"""
    bracket!(ax, x1, y1, x2, y2; text, offset = 0, width = 15, orientation = :up,
             style = :curly, ...)

Bracket between two points with a label; `offset` and `width` are in pixels.
"""
bracket!(ax::Axis, x1::Real, y1::Real, x2::Real, y2::Real; kwargs...) = bracket!(
    ax, Float64[Float64(x1)], Float64[Float64(y1)], Float64[Float64(x2)], Float64[Float64(y2)];
    kwargs...,
)
function bracket!(
    ax::Axis, x1::AbstractVector{<:Real}, y1::AbstractVector{<:Real},
    x2::AbstractVector{<:Real}, y2::AbstractVector{<:Real};
    text = "",
    offset = 0.0,
    width::Real = 15.0,
    orientation::Symbol = :up,
    style::Symbol = :curly,
    color = nothing,
    linewidth = nothing,
    linestyle = automatic,
    fontsize = nothing,
    font = :regular,
    textcolor = nothing,
    textoffset = automatic,
    rotation = automatic,
    align = (:center, :center),
    justification = automatic,
    label = "",
    kwargs...,
)
    orientation === :up || orientation === :down ||
        error(_msg("Orientation must be :up or :down but is ", orientation, "."))
    style === :curly || style === :square || error("Bracket style must be :curly or :square.")
    st = _style(ax, :Bracket; kwargs...)
    th = getfield(ax, :theme)
    n = length(x1)
    size, sizes = _text_sizes(ax, :Bracket, fontsize)
    c, cols = color isa Unset ? (_linecolor(ax, :Bracket, :color, color), RGBA4[]) :
        _part_colors(ax, :Bracket, :color, st, color, CLEAR)
    tc, tcols = _text_colors(ax, :Bracket, :textcolor, st, textcolor, th.textcolor)
    off, offs = _scalar_or_each(offset, 0.0)
    toff, toffs = _scalar_or_each(textoffset, 0.75 * size)
    textoffset isa Unset && (toffs = Float64[0.75 * v for v in sizes])
    rot, rots = _scalar_or_each(rotation, NaN)
    push!(
        ax.brackets,
        BracketPlot(
            _f64vec(x1), _f64vec(y1), _f64vec(x2), _f64vec(y2),
            text isa AbstractVector ? String[_text_string(s) for s in text] : fill(_text_string(text), n),
            off, Float64(width), orientation === :up, style === :curly, _faded(c, st.cmap.alpha),
            _linewidth(ax, :Bracket, linewidth), _dash(ax, :Bracket, st, linestyle), size,
            _text_font(ax, font), tc, toff, rot, _aligns(align)[1],
            _label!(st, label), justification isa Unset ? NaN : _halign_fraction(justification),
            RGBA4[_faded(q, st.cmap.alpha) for q in cols], offs, tcols, sizes, toffs, rots, _aligns(align), st,
        ),
    )
    _push_plot!(ax, PLOT_BRACKET, Int64(length(ax.brackets)))
    return ax.brackets[end]
end

# ── spy! ─────────────────────────────────────────────────────────────────────
"""
    spy!(ax, [xspan, yspan,] matrix; marker = Rect, marker_gap = 0, framecolor, ...)

Non-zero entries of a matrix, one marker per entry, in a frame.
"""
spy!(ax::Axis, m::AbstractMatrix{<:Real}; kwargs...) = spy!(
    ax, (0.0, Float64(size(m, 1))), (0.0, Float64(size(m, 2))), m; kwargs...,
)
spy!(ax::Axis, xspan::_Span, yspan::_Span, m::AbstractMatrix{<:Real}; kwargs...) =
    _spy!(ax, xspan, yspan, _flat(m), Int64(size(m, 1)), Int64(size(m, 2)); kwargs...)
spy!(ax::Axis, flat::AbstractVector{<:Real}, m::Int64, n::Int64; kwargs...) =
    _spy!(ax, (0.0, Float64(m)), (0.0, Float64(n)), _f64vec(flat), m, n; kwargs...)
function _spy!(
    ax, xspan, yspan, v::Vector{Float64}, m::Int64, n::Int64;
    color = nothing,
    marker = Rect,
    markersize = automatic,
    marker_gap::Real = 0.0,
    framecolor = :black,
    framesize::Real = 1.0,
    framevisible::Bool = true,
    label = "",
    kwargs...,
)
    parts = Int64(length(ax.plot_order))
    st = _style(ax, :Spy; kwargs...)
    x0, x1 = minmax(Float64(xspan[1]), Float64(xspan[2]))
    y0, y1 = minmax(Float64(yspan[1]), Float64(yspan[2]))
    dx, dy = (x1 - x0) / Float64(m), (y1 - y0) / Float64(n)
    wx, wy = dx - Float64(marker_gap), dy - Float64(marker_gap)
    if markersize isa Real
        wx = wy = Float64(markersize)
    elseif markersize isa _P2
        wx, wy = Float64(markersize[1]), Float64(markersize[2])
    end
    xs, ys, vals = Float64[], Float64[], Float64[]
    for j in 1:n, i in 1:m
        z = v[i + (j - 1) * m]
        z == 0.0 && continue
        push!(xs, x0 + Float64(i - 1) * dx + 0.5 * wx)
        push!(ys, y0 + Float64(j - 1) * dy + 0.5 * wy)
        push!(vals, z)
    end
    if markersize isa AbstractVector{<:Real}
        for i in eachindex(xs)
            xs[i] += 0.5 * (Float64(markersize[min(i, end)]) - wx)
            ys[i] += 0.5 * (Float64(markersize[min(i, end)]) - wy)
        end
    end
    c, cols = color === nothing ? _plot_colors!(ax, :Spy, false, st, vals) :
        _plot_colors!(ax, :Spy, false, st, color)
    p = _add_scatter!(
        ax, xs, ys, st, c, cols, wx, Float64[],
        _mark(ax, :Spy, st, marker), CLEAR, 0.0,
        _label!(st, label),
    )
    markersize isa AbstractVector{<:Real} ? (p.markersizes = _f64vec(markersize)) : (p.sizes_y = Float64[wy])
    p.data_space = true
    p.style.bounds = (x0, x1, y0, y1) # the matrix, as in Makie `data_limits(::Spy)`
    if framevisible
        _add_lines!(
            ax, Float64[x0, x1, x1, x0, x0], Float64[y0, y0, y1, y1, y0], copy_style(st),
            _part_color(ax, :Spy, :framecolor, st, framecolor, CLEAR), RGBA4[], Float64(framesize), SOLID, "",
        )
    end
    _tightlimits!(ax)
    return _link!(ax, parts, p)
end

# ── contour! / contourf! ─────────────────────────────────────────────────────
_levels(levels::AbstractVector{<:Real}, lo::Float64, hi::Float64)::Vector{Float64} = _f64vec(levels)
_levels(levels::Integer, lo::Float64, hi::Float64)::Vector{Float64} =
    contourlevels(lo, hi, Int64(levels))

contour!(ax::Axis, z::AbstractMatrix{<:Real}; kwargs...) =
    contour!(ax, 1:size(z, 1), 1:size(z, 2), z; kwargs...)
contour!(
    ax::Axis, xs::AbstractVector{<:Real}, ys::AbstractVector{<:Real}, z::AbstractMatrix{<:Real};
    kwargs...,
) = contour!(ax, xs, ys, _flat(z), Int64(size(z, 1)), Int64(size(z, 2)); kwargs...)

contour_label_formatter(level::Real)::String =
    (r = round(Float64(level); digits = 2); isinteger(r) ? string(Int64(r)) : string(r))

"""
Where the labels of level `k` go. `v` is one number for all, or one entry per level; an entry may
hold one number per line, with the lines ordered from left to right.
"""
_line_positions!(out::Vector{Float64}, v, k::Integer, levels::Integer, lines) =
    _level_positions!(out, v, lines)
function _line_positions!(out::Vector{Float64}, v::AbstractVector, k::Integer, levels::Integer, lines)
    length(v) == levels || error("contour: `labelposition` needs one entry per level")
    return _level_positions!(out, v[k], lines)
end
_level_positions!(out::Vector{Float64}, v::Real, lines) = (append!(out, fill(Float64(v), length(lines))); nothing)
_level_positions!(out::Vector{Float64}, ::Nothing, lines) = (append!(out, fill(NaN, length(lines))); nothing)
function _level_positions!(out::Vector{Float64}, v::AbstractVector, lines)
    length(v) == length(lines) || error("contour: `labelposition` needs one number per line of the level")
    sort!(lines; by = l -> l[1] == l[end] ? minimum(l) : min(l[1], l[end]))
    for p in v
        push!(out, p === nothing ? NaN : Float64(p))
    end
    return nothing
end

"One color per contour level."
function _level_colors(ax, plot::Symbol, st::PlotStyle, color, hs::Vector{Float64})::Vector{RGBA4}
    m = _with_fields(st.cmap, (; spec = _blended_steps(st.cmap.spec)))
    each = color === nothing ? RGBA4[map_color(m, h) for h in hs] :
        color isa AbstractVector ? _plot_colors!(ax, plot, false, st, color)[2] :
        fill(_plot_color(ax, plot, false, st, color), length(hs))
    length(each) == length(hs) || error("contour needs one color per level")
    return each
end

"""
    contour!(ax, x, y, z; levels = 5, labels = false, labelposition = 0, ...)

Contour lines. `color` and `linewidth` take one value, or one per level; `labels = true` writes
the level on the lines. `labelposition` moves the labels along their lines, from -1 to 1.
"""
function contour!(
    ax::Axis, xs::AbstractVector{<:Real}, ys::AbstractVector{<:Real}, z::AbstractVector{<:Real},
    nx::Int64, ny::Int64;
    levels::Union{Integer, AbstractVector{<:Real}} = 5,
    color = nothing,
    linewidth::_RealOrVec = 1.0,
    linestyle = automatic,
    labels::Bool = false,
    labelposition = 0.0,
    labelsize::Real = 10.0,
    labelcolor = nothing,
    labelfont = :regular,
    labelformatter = contour_label_formatter,
    labelpadding::Real = 5.0,
    isorange = nothing, # only for 3D volumes
    label = "",
    kwargs...,
)
    st = _style(ax, :Contour; kwargs...)
    zv = _f64vec(z)
    st.cmap = _with_range(st.cmap, zv)
    lo, hi = _extrema_finite(zv)
    hs = _levels(levels, lo, hi)
    each = _level_colors(ax, :Contour, st, color, hs)
    xv, yv = _f64vec(xs), _f64vec(ys)
    st.bounds = (_extrema_finite(xv)..., _extrema_finite(yv)...) # the whole grid, as in Makie
    lx, ly, cols = Float64[], Float64[], RGBA4[]
    starts = Int64[]
    texts, tcols, places = String[], RGBA4[], Float64[]
    widths, each_width = Float64[], _each(linewidth)
    label_color = labelcolor isa Unset ? CLEAR : _part_color(ax, :Contour, :labelcolor, st, labelcolor, CLEAR)
    for (k, h) in enumerate(hs)
        lines = contour_lines(xv, yv, zv, nx, ny, h)
        labels && _line_positions!(places, labelposition, k, length(hs), lines)
        for line in lines
            push!(starts, Int64(length(lx) + 1))
            for p in line
                push!(lx, p[1])
                push!(ly, p[2])
                push!(cols, each[k])
                length(each_width) > 1 && push!(widths, each_width[k])
            end
            push!(lx, NaN)
            push!(ly, NaN)
            push!(cols, each[k])
            length(each_width) > 1 && push!(widths, each_width[k])
            if labels
                push!(texts, String(labelformatter(h)))
                push!(tcols, labelcolor isa Unset ? each[k] : label_color)
            end
        end
    end
    one_color = isempty(each) ? CLEAR : each[1]
    uniform = all(c -> c == one_color, each)
    p = _add_lines!(
        ax, lx, ly, st, one_color, uniform ? RGBA4[] : cols, each_width[1],
        _dash(ax, :Contour, st, linestyle), _label!(st, label),
    )
    p.linewidths = widths
    if labels
        push!(
            ax.linelabels,
            LineLabels(
                Int64(length(ax.lines)), starts, texts, tcols, Float64(labelsize),
                _text_font(ax, labelfont), Float64(labelpadding), places,
            ),
        )
    end
    return p
end

contourf!(ax::Axis, z::AbstractMatrix{<:Real}; kwargs...) =
    contourf!(ax, 1:size(z, 1), 1:size(z, 2), z; kwargs...)
contourf!(
    ax::Axis, xs::AbstractVector{<:Real}, ys::AbstractVector{<:Real}, z::AbstractMatrix{<:Real};
    kwargs...,
) = contourf!(ax, xs, ys, _flat(z), Int64(size(z, 1)), Int64(size(z, 2)); kwargs...)

function _padded(v::Vector{Float64})::Vector{Float64}
    out = Float64[v[1]]
    append!(out, v)
    push!(out, v[end])
    return out
end

"Bin edges for `levels` (a count or a vector) over the data range `lo..hi`."
function _band_edges(levels::Integer, lo::Float64, hi::Float64, relative::Bool)::Vector{Float64}
    relative && error("contourf: `mode = :relative` needs a vector of levels")
    levels >= 1 || error("WasmMakie: contourf levels must be >= 1")
    nb = Int64(levels)
    if lo == hi # a constant field sits in the middle of an odd number of bands
        d = max(1.0, abs(lo))
        isodd(nb) || (nb += 1)
        return Float64[lo - d + 2.0 * d * Float64(k) / Float64(nb) for k in 0:nb]
    end
    return Float64[lo + (hi - lo) * Float64(k) / Float64(nb) for k in 0:nb]
end
function _band_edges(
    levels::AbstractVector{<:Real}, lo::Float64, hi::Float64, relative::Bool,
)::Vector{Float64}
    length(levels) >= 2 ||
        error("WasmMakie: contourf levels vector must have at least 2 thresholds")
    v = sort(_f64vec(levels))
    return relative ? Float64[e * (hi - lo) + lo for e in v] : v
end

"Band that a value at the center of band `k` falls in, given an explicit `colorrange`."
function _band_index(edges::Vector{Float64}, k::Int64, lo::Float64, hi::Float64)::Int64
    n = length(edges) - 1
    t = (0.5 * (edges[k] + edges[k + 1]) - lo) / (hi - lo)
    i = 1
    while i < n && edges[1] + t * (edges[n + 1] - edges[1]) >= edges[i + 1]
        i += 1
    end
    return i
end

"Append the rings of one contour band; true if there was anything to add."
function _add_band_rings!(
    starts::Vector{Int64}, px::Vector{Float64}, py::Vector{Float64}, bands::Vector{Int64},
    band::Int64, rings::Vector{Vector{NTuple{2, Float64}}},
)::Bool
    any_ring = false
    for ring in rings
        length(ring) > 2 || continue
        any_ring = true
        push!(starts, Int64(length(px) + 1))
        push!(bands, band)
        for p in ring
            push!(px, p[1])
            push!(py, p[2])
        end
    end
    return any_ring
end

"A grid with a border of zero-width cells far below the data, which closes all contours."
function _bordered(xs::Vector{Float64}, ys::Vector{Float64}, z::Vector{Float64}, nx::Int64, ny::Int64)
    lo, hi = _extrema_finite(z)
    low = lo - 1.0e6 * (hi > lo ? hi - lo : 1.0)
    mx, my = nx + 2, ny + 2
    out = fill(low, mx * my)
    for j in 1:ny, i in 1:nx
        v = z[i + (j - 1) * nx]
        out[i + 1 + j * mx] = isfinite(v) ? v : low
    end
    return (_padded(xs), _padded(ys), out, mx, my)
end

"Heights on the plot's color scale, where the bands are found."
_scaled(st::PlotStyle, v::Vector{Float64})::Vector{Float64} =
    st.cmap.scale == IDENTITY_SCALE ? v : Float64[_apply_scale(st.cmap.scale, a) for a in v]
"""
Color of band `k`. With a `colorrange` a band takes the color at its middle, and bands outside
are clipped to the colors of the open ends.
"""
function _band_color(
    st::PlotStyle, edges::Vector{Float64}, colors::Vector{RGBA4}, k::Int64, low::RGBA4, high::RGBA4,
)::RGBA4
    (isnan(st.cmap.lo) || isnan(st.cmap.hi)) && return _faded(colors[k], st.cmap.alpha)
    a, b = _apply_scale(st.cmap.scale, st.cmap.lo), _apply_scale(st.cmap.scale, st.cmap.hi)
    mid = 0.5 * (edges[k] + edges[k + 1])
    return mid < a ? low : mid > b ? high : _faded(colors[_band_index(edges, k, a, b)], st.cmap.alpha)
end

"""
Add filled bands between `edges`. `rings[k]` outlines the region above `edges[k]`, and
`everything` the whole area with data.
"""
function _add_filled_bands!(
    ax, st::PlotStyle, edges::Vector{Float64}, rings::Vector{Vector{Vector{NTuple{2, Float64}}}},
    everything::Vector{Vector{NTuple{2, Float64}}}, extendlow, extendhigh,
)
    n = length(edges) - 1
    # Every band gets its own sample of the colormap; `:auto` ends take one more each.
    below, above = extendlow === :auto ? 1 : 0, extendhigh === :auto ? 1 : 0
    samples = resample_cmap(_blended_steps(st.cmap.spec), n + below + above)
    colors = RGBA4[samples[k + below] for k in 1:n]
    low = extendlow === nothing ? CLEAR : extendlow === :auto ? samples[1] : _color(extendlow)
    high = extendhigh === nothing ? CLEAR : extendhigh === :auto ? samples[end] : _color(extendhigh)
    starts, px, py, bands = Int64[], Float64[], Float64[], Int64[]
    cols = RGBA4[]
    if extendlow !== nothing
        a = _add_band_rings!(starts, px, py, bands, Int64(1), everything)
        b = _add_band_rings!(starts, px, py, bands, Int64(1), rings[1])
        (a || b) && push!(cols, low)
    end
    for k in 1:n
        id = Int64(length(cols) + 1)
        a = _add_band_rings!(starts, px, py, bands, id, rings[k])
        b = _add_band_rings!(starts, px, py, bands, id, rings[k + 1])
        (a || b) && push!(cols, _band_color(st, edges, colors, k, low, high))
    end
    if extendhigh !== nothing
        id = Int64(length(cols) + 1)
        _add_band_rings!(starts, px, py, bands, id, rings[n + 1]) &&
            push!(cols, high)
    end
    p = _add_poly!(
        ax, starts, px, py, st, isempty(cols) ? CLEAR : cols[1], cols, CLEAR, 0.0, SOLID, "", false,
    )
    p.groups = bands
    p.bands = ColorBands(
        edges,
        RGBA4[_band_color(st, edges, colors, k, low, high) for k in 1:n], low, high,
    )
    return p
end

"""
The same grid with four corners for every cell, so that neighbors share a line without a width.
Cells that touch a missing value are below every level, which leaves them empty.
"""
function _cells_apart(xs::Vector{Float64}, ys::Vector{Float64}, z::Vector{Float64}, nx::Int64, ny::Int64)
    mx, my = 2 * (nx - 1), 2 * (ny - 1)
    x = Float64[xs[k ÷ 2 + 1] for k in 1:mx]
    y = Float64[ys[k ÷ 2 + 1] for k in 1:my]
    out = fill(-Inf, mx * my)
    for j in 1:(ny - 1), i in 1:(nx - 1)
        a = i + (j - 1) * nx
        (isfinite(z[a]) && isfinite(z[a + 1]) && isfinite(z[a + nx]) && isfinite(z[a + nx + 1])) || continue
        b = 2i - 1 + (2j - 2) * mx
        out[b], out[b + 1], out[b + mx], out[b + mx + 1] = z[a], z[a + 1], z[a + nx], z[a + nx + 1]
    end
    return x, y, out, mx, my
end

"""
    contourf!(ax, x, y, z; levels = 10, mode = :normal, extendlow, extendhigh, ...)

Filled contours. `mode = :relative` reads `levels` as fractions of the data range;
`extendlow` and `extendhigh` (a color or `:auto`) fill below and above the levels.
"""
function contourf!(
    ax::Axis, xs::AbstractVector{<:Real}, ys::AbstractVector{<:Real}, z::AbstractVector{<:Real},
    nx::Int64, ny::Int64;
    levels::Union{Integer, AbstractVector{<:Real}} = 10,
    mode::Symbol = :normal,
    extendlow = nothing,
    extendhigh = nothing,
    kwargs...,
)
    st = _style(ax, :Contourf; kwargs...)
    zv = _scaled(st, _f64vec(z))
    lo, hi = _extrema_finite(zv)
    mode === :normal || mode === :relative ||
        error("contourf: mode must be :normal or :relative")
    edges = _band_edges(levels isa Integer ? levels : _scaled(st, _f64vec(levels)), lo, hi, mode === :relative)
    gaps = !all(isfinite, zv)
    gx, gy, gz, gnx, gny = gaps ? _cells_apart(_f64vec(xs), _f64vec(ys), zv, nx, ny) :
        (_f64vec(xs), _f64vec(ys), zv, nx, ny)
    bx, by, bz, mx, my = _bordered(gx, gy, gz, gnx, gny)
    # A band is the region above its lower edge minus the region above its upper edge.
    rings = Vector{Vector{NTuple{2, Float64}}}[
        contour_lines(bx, by, bz, mx, my, k < length(edges) ? prevfloat(e) : e >= hi ? Inf : prevfloat(e))
            for (k, e) in enumerate(edges) # `prevfloat`: a value on an edge is above it
    ]
    everything = gaps ? contour_lines(bx, by, bz, mx, my, prevfloat(lo)) : Vector{NTuple{2, Float64}}[
        [(bx[1], by[1]), (bx[end], by[1]), (bx[end], by[end]), (bx[1], by[end]), (bx[1], by[1])],
    ]
    p = _add_filled_bands!(
        ax, st, edges, rings, everything, extendlow, extendhigh,
    )
    # With given levels the bands may not fill the rectangle (Makie: needs_tight_limits)
    levels isa Integer && _tightlimits!(ax)
    return p
end

# ── qqplot! / qqnorm! ────────────────────────────────────────────────────────
"Standard normal quantile (Acklam's approximation with one Halley step)."
function _norm_quantile(p::Float64)::Float64
    0.0 < p < 1.0 || return p == 0.0 ? -Inf : p == 1.0 ? Inf : NaN
    q = min(p, 1.0 - p)
    x = if q < 0.02425
        t = sqrt(-2.0 * log(q))
        (((((-7.784894002430293e-3 * t - 0.3223964580411365) * t - 2.400758277161838) * t -
            2.549732539343734) * t + 4.374664141464968) * t + 2.938163982698783) /
            ((((7.784695709041462e-3 * t + 0.3224671290700398) * t + 2.445134137142996) * t +
            3.754408661907416) * t + 1.0)
    else
        t = q - 0.5
        r = t * t
        (((((-39.69683028665376 * r + 220.9460984245205) * r - 275.9285104469687) * r +
            138.357751867269) * r - 30.66479806614716) * r + 2.506628277459239) * t /
            (((((-54.47609879822406 * r + 161.5858368580409) * r - 155.6989798598866) * r +
            66.80131188771972) * r - 13.28068155288572) * r + 1.0)
    end
    return p <= 0.5 ? x : -x
end

"""
    qqplot!(ax, x, y; qqline = :none, ...)

Quantiles of `y` against those of `x`, a sample or a quantile function such as the one
[`qqnorm!`](@ref) uses. `qqline` is `:identity`, `:fit`, `:fitrobust` or `:none`.
"""
function qqplot!(ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}; kwargs...)
    xv, yv = _f64vec(x), _f64vec(y)
    n = min(length(xv), length(yv))
    grid = Float64[n == 1 ? 0.5 : Float64(i - 1) / Float64(n - 1) for i in 1:n]
    # Two samples are compared from smallest to largest (Distributions `qqbuild`)
    qx = Float64[_quantile7(xv, p) for p in grid]
    qy = Float64[_quantile7(yv, p) for p in grid]
    return _qqplot!(ax, :QQPlot, qx, qy, _quantile7(xv, 0.25), _quantile7(xv, 0.75), yv; kwargs...)
end
function qqplot!(ax::Axis, quantile::Function, y::AbstractVector{<:Real}; kwargs...)
    yv = _f64vec(y)
    n = length(yv)
    qx = Float64[Float64(quantile((Float64(i) - 0.5) / Float64(n))) for i in 1:n]
    return _qqplot!(
        ax, :QQPlot, qx, Float64[_quantile7(yv, (Float64(i) - 0.5) / Float64(n)) for i in 1:n],
        Float64(quantile(0.25)), Float64(quantile(0.75)), yv;
        kwargs...,
    )
end
"Q-Q plot of `y` against the standard normal distribution."
qqnorm!(ax::Axis, y::AbstractVector{<:Real}; kwargs...) = qqplot!(ax, _norm_quantile, y; kwargs...)

function _qqplot!(
    ax, plot::Symbol, qx::Vector{Float64}, qy::Vector{Float64}, x25::Float64, x75::Float64,
    y::Vector{Float64};
    qqline::Symbol = :none, color = nothing, markercolor = automatic, linewidth = nothing,
    linestyle = automatic, colormap = nothing, colorrange = automatic, markercolormap = nothing,
    markercolorrange = automatic, cycle = automatic, alpha::Real = 1.0, space::Symbol = :data,
    visible::Bool = true, transformation = automatic, kwargs...,
)
    parts = Int64(length(ax.plot_order))
    st = _style(ax, plot; cycle)
    _cycle!(ax, plot, st, color isa Unset)
    c = _plot_color(ax, plot, false, st, color)
    p = scatter!(
        ax, qx, qy; color = markercolor isa Unset ? c : markercolor,
        colormap = markercolormap === nothing ? colormap : markercolormap,
        colorrange = markercolorrange isa Automatic ? colorrange : markercolorrange, alpha, space, visible,
        transformation, kwargs...,
    )
    qqline === :none && return p
    a, b = _extrema_finite(qx)
    itc, slope = if qqline === :identity
        (0.0, 1.0)
    elseif qqline === :fit
        n = Float64(length(qx))
        mx, my = sum(qx) / n, sum(qy) / n
        sxy = sxx = 0.0
        for i in eachindex(qx)
            sxy += (qx[i] - mx) * (qy[i] - my)
            sxx += (qx[i] - mx)^2
        end
        (my - sxy / sxx * mx, sxy / sxx)
    elseif qqline === :fitrobust
        y25, y75 = _quantile7(y, 0.25), _quantile7(y, 0.75)
        s = (y75 - y25) / (x75 - x25)
        (y25 - s * x25, s)
    else
        error("valid values for qqline are :identity, :fit, :fitrobust or :none")
    end
    linesegments!(
        ax, Float64[a, b], Float64[itc + slope * a, itc + slope * b]; color = c, linewidth,
        linestyle, alpha, space, visible, transformation,
    )
    return _link!(ax, parts, p)
end
