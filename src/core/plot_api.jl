# The plotting API — Makie's mutating plot functions (`lines!`, `scatter!`,
# `barplot!`, `heatmap!`, `image!`, `contour!`, `contourf!`, `hist!`,
# `density!`, `boxplot!`, `violin!`, `errorbars!`, `rangebars!`, `arrows!`,
# `arrows2d!`, `text!`, `bracket!`, `spy!`, `ecdfplot!`, `series!`, etc.)
# over concrete typed structs with 100% WasmTarget v0.6 trim-verifiability.

function _tightlimits!(ax::Axis)
    ax.xautolimitmargin = 0.0
    ax.yautolimitmargin = 0.0
    return nothing
end

_limit_value(x::Real) = Float64(x)
_limit_value(::Nothing) = NaN

"Limits in ascending order, and whether they came high to low: that flips the axis, as in Makie."
function _ordered_limits(low, high)::Tuple{Float64, Float64, Bool}
    lo, hi = _limit_value(low), _limit_value(high)
    lo == hi && error("WasmMakie: the two limits must differ")
    return lo > hi ? (hi, lo, true) : (lo, hi, false)
end

function xlims!(
    ax::Axis,
    low::Union{Nothing, Real} = nothing,
    high::Union{Nothing, Real} = nothing,
)
    lo, hi, rev = _ordered_limits(low, high)
    ax.xmin, ax.xmax, ax.xreversed = lo, hi, rev
    return nothing
end
xlims!(ax::Axis, lims::Tuple{Union{Nothing, Real}, Union{Nothing, Real}}) = xlims!(
    ax,
    lims[1],
    lims[2],
)

function ylims!(
    ax::Axis,
    low::Union{Nothing, Real} = nothing,
    high::Union{Nothing, Real} = nothing,
)
    lo, hi, rev = _ordered_limits(low, high)
    ax.ymin, ax.ymax, ax.yreversed = lo, hi, rev
    return nothing
end
ylims!(ax::Axis, lims::Tuple{Union{Nothing, Real}, Union{Nothing, Real}}) = ylims!(
    ax,
    lims[1],
    lims[2],
)

function limits!(
    ax::Axis,
    xlims::Tuple{Union{Nothing, Real}, Union{Nothing, Real}},
    ylims::Tuple{Union{Nothing, Real}, Union{Nothing, Real}},
)
    WasmMakie.xlims!(ax, xlims)
    WasmMakie.ylims!(ax, ylims)
    return nothing
end
function limits!(
    ax::Axis,
    x1::Union{Nothing, Real},
    x2::Union{Nothing, Real},
    y1::Union{Nothing, Real},
    y2::Union{Nothing, Real},
)
    WasmMakie.xlims!(ax, x1, x2)
    WasmMakie.ylims!(ax, y1, y2)
    return nothing
end

function autolimits!(ax::Axis)
    ax.xmin = NaN
    ax.xmax = NaN
    ax.ymin = NaN
    ax.ymax = NaN
    return nothing
end


function _push_plot!(ax::Axis, kind::Int64, idx::Int64)
    push!(ax.plot_order, (kind, idx))
    return nothing
end

function _extrema_finite(v::Vector{Float64})
    lo = Inf
    hi = -Inf
    for x in v
        isfinite(x) || continue
        x < lo && (lo = x)
        x > hi && (hi = x)
    end
    return lo, hi
end

function _max_int(v::AbstractVector{<:Integer})::Int64
    m = typemin(Int64)
    for x in v
        ix = Int64(x)
        ix > m && (m = ix)
    end
    return m
end

# ── Primitives ───────────────────────────────────────────────────────────────
# `_add_*!` take resolved attributes; the public functions and all recipes resolve
# keywords against the theme first.
function _add_lines!(
    ax, x::Vector{Float64}, y::Vector{Float64}, st::PlotStyle, color::RGBA4,
    colors::Vector{RGBA4}, lw::Float64, dash::DashSpec, label::String,
    lws::Vector{Float64} = Float64[],
)
    push!(
        ax.lines,
        LinesPlot(
            x, y, color, colors, lw, dash.code, dash.pattern, st.cmap.spec, st.cmap.lo,
            st.cmap.hi, label, lws, st,
        ),
    )
    _push_plot!(ax, PLOT_LINES, Int64(length(ax.lines)))
    return ax.lines[end]
end

function _add_segments!(
    ax, x::Vector{Float64}, y::Vector{Float64}, st::PlotStyle, color::RGBA4,
    colors::Vector{RGBA4}, lw::Float64, dash::DashSpec, label::String,
    lws::Vector{Float64} = Float64[], whisker::Float64 = 0.0, horizontal::Bool = false,
)
    push!(
        ax.segments,
        SegmentsPlot(
            x, y, color, lw, dash.code, dash.pattern, label, colors, lws, whisker, horizontal,
            st,
        ),
    )
    _push_plot!(ax, PLOT_SEGMENTS, Int64(length(ax.segments)))
    return ax.segments[end]
end

function _add_scatter!(
    ax, x::Vector{Float64}, y::Vector{Float64}, st::PlotStyle, color::RGBA4,
    colors::Vector{RGBA4}, size::Float64, sizes::Vector{Float64}, marker::MarkerSpec,
    strokecolor::RGBA4, strokewidth::Float64, label::String,
)
    push!(
        ax.scatters,
        ScatterPlot(
            x, y, color, colors, size, sizes, marker.code, marker.char, 0.0, strokecolor,
            strokewidth, st.cmap.spec, st.cmap.lo, st.cmap.hi, label, Float64[], Float64[],
            MarkerSpec[], false, 0.0, 0.0, NTuple{2, Float64}[], Int64(-1), false, st,
        ),
    )
    _has_shape(marker) && push!(ax.scatters[end].markers, marker)
    _push_plot!(ax, PLOT_SCATTER, Int64(length(ax.scatters)))
    return ax.scatters[end]
end

function _add_poly!(
    ax, starts::Vector{Int64}, x::Vector{Float64}, y::Vector{Float64}, st::PlotStyle,
    color::RGBA4, colors::Vector{RGBA4}, strokecolor::RGBA4, strokewidth::Float64,
    dash::DashSpec, label::String, separate::Bool,
)
    push!(
        ax.polys,
        PolyPlot(
            starts, x, y, color, strokecolor, strokewidth, label, separate, colors, dash,
            Int64[], ColorBands(), st,
        ),
    )
    _push_plot!(ax, PLOT_POLY, Int64(length(ax.polys)))
    return ax.polys[end]
end

"Per-point attributes as pairs of segment ends when one value per segment is given."
function _per_segment(v::Vector{T}, npoints::Int64) where {T}
    2 * length(v) == npoints || return v
    out = Vector{T}(undef, npoints)
    for i in eachindex(v)
        out[2 * i - 1] = v[i]
        out[2 * i] = v[i]
    end
    return out
end

# ── lines! ───────────────────────────────────────────────────────────────────
function lines!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    color = nothing,
    linewidth = nothing,
    linestyle = automatic,
    label = "",
    kwargs...,
)
    st = _style(ax, :Lines; kwargs...)
    _cycle!(ax, :Lines, st, color isa Unset, linestyle isa Automatic)
    c, cols = _plot_colors!(ax, :Lines, false, st, color)
    lw, lws = _scalar_or_each(linewidth, _linewidth(ax, :Lines, nothing))
    dash = _dash(ax, :Lines, st, linestyle)
    return _add_lines!(ax, _f64vec(x), _f64vec(y), st, c, cols, lw, dash, _label!(st, label), lws)
end

_sampled(f, x)::Vector{Float64} = Float64[Float64(f(v)) for v in x]
_indices(v)::Vector{Float64} = Float64[Float64(i) for i in 1:length(v)]
lines!(ax::Axis, x::AbstractVector{<:Real}, f::Function; kwargs...) =
    lines!(ax, x, _sampled(f, x); kwargs...)
lines!(ax::Axis, y::AbstractVector{<:Real}; kwargs...) = lines!(ax, _indices(y), y; kwargs...)

# ── linesegments! ────────────────────────────────────────────────────────────
function linesegments!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    color = nothing,
    linewidth = nothing,
    linestyle = automatic,
    label = "",
    kwargs...,
)
    st = _style(ax, :LineSegments; kwargs...)
    _cycle!(ax, :LineSegments, st, color isa Unset, linestyle isa Automatic)
    c, cols = _plot_colors!(ax, :LineSegments, false, st, color)
    lw, lws = _scalar_or_each(linewidth, _linewidth(ax, :LineSegments, nothing))
    dash = _dash(ax, :LineSegments, st, linestyle)
    n = Int64(length(x))
    return _add_segments!(
        ax, _f64vec(x), _f64vec(y), st, c, _per_segment(cols, n), lw, dash, _label!(st, label),
        _per_segment(lws, n),
    )
end

# ── scatter! ─────────────────────────────────────────────────────────────────
_marker_sizes(ax, plot::Symbol, v) =
    (_scalar_or_each(v, _markersize(ax, plot, nothing))..., Float64[])
_marker_sizes(ax, plot::Symbol, v::_P2) =
    (Float64(v[1]), Float64[], Float64[Float64(v[2])])
_marker_sizes(ax, plot::Symbol, v::AbstractVector{<:_P2}) = (
    isempty(v) ? 0.0 : Float64(v[1][1]), Float64[Float64(s[1]) for s in v],
    Float64[Float64(s[2]) for s in v],
)
_marker_list(v)::Vector{MarkerSpec} = MarkerSpec[]
_marker_list(v::AbstractVector)::Vector{MarkerSpec} =
    MarkerSpec[attr_convert(Val{:Marker}(), m) for m in v]
_first_marker(v) = v
_first_marker(v::AbstractVector) = first(v)
_rotation(v::Unset) = (0.0, Float64[])
_rotation(v) = _scalar_or_each(v, 0.0)

function scatter!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    color = nothing,
    markersize = nothing,
    marker = nothing,
    rotation = 0.0,
    strokecolor = nothing,
    strokewidth = nothing,
    markerspace::Symbol = :pixel,
    marker_offset = (0.0, 0.0),
    transform_marker::Bool = false,
    font = nothing,
    label = "",
    glowwidth = nothing,
    glowcolor = nothing,
    kwargs...,
)
    st = _style(ax, :Scatter; kwargs...)
    _cycle!(ax, :Scatter, st, color isa Unset, false, marker isa Unset)
    th = getfield(ax, :theme)
    c, cols = _plot_colors!(ax, :Scatter, false, st, color)
    ms, mss, msy = _marker_sizes(ax, :Scatter, markersize)
    sc, sw = _marker_outline!(ax, :Scatter, st, strokecolor, strokewidth)
    p = _add_scatter!(
        ax, _f64vec(x), _f64vec(y), st, c, cols, ms, mss,
        _mark(ax, :Scatter, st, _first_marker(marker)), sc, sw, _label!(st, label),
    )
    p.sizes_y = msy
    marker isa AbstractVector && (p.markers = _marker_list(marker))
    return _place_markers!(ax, p, rotation, markerspace, marker_offset, transform_marker, font)
end
function _place_markers!(ax, p::ScatterPlot, rotation, markerspace::Symbol, offset, transform_marker::Bool, font)
    p.rotation, p.rotations = _rotation(rotation)
    p.data_space = markerspace === :data
    if offset isa AbstractVector
        getfield(p, :style).offsets = NTuple{2, Float64}[(Float64(o[1]), Float64(o[2])) for o in offset]
    else
        p.offset_x = Float64(offset[1])
        p.offset_y = Float64(offset[2])
    end
    p.transform_marker = transform_marker
    font isa Unset || (p.font_family = _text_font(ax, font).family)
    return p
end
scatter!(ax::Axis, x::Real, y::Real; kwargs...) =
    scatter!(ax, Float64[Float64(x)], Float64[Float64(y)]; kwargs...)
scatter!(ax::Axis, x::AbstractVector{<:Real}, f::Function; kwargs...) =
    scatter!(ax, x, _sampled(f, x); kwargs...)
scatter!(ax::Axis, y::AbstractVector{<:Real}; kwargs...) = scatter!(ax, _indices(y), y; kwargs...)

# ── poly! ────────────────────────────────────────────────────────────────────
function _poly!(
    ax, starts::Vector{Int64}, xs::Vector{Float64}, ys::Vector{Float64}, separate::Bool;
    color = nothing,
    strokecolor = nothing,
    strokewidth = nothing,
    linestyle = automatic,
    strokecolormap = nothing,
    shading = nothing,
    label = "",
    kwargs...,
)
    st = _style(ax, :Poly; kwargs...)
    _cycle!(ax, :Poly, st, color isa Unset)
    c, cols = _plot_colors!(ax, :Poly, true, st, color)
    sc, sw = _outline!(ax, :Poly, st, strokecolor, strokewidth, strokecolormap)
    dash = _dash(ax, :Poly, st, linestyle)
    parts = Int64(length(ax.plot_order))
    if length(cols) == length(xs) && length(cols) != length(starts) # a color for every corner
        faces = Int64[]
        for (k, lo) in enumerate(starts)
            _cut_ears!(faces, xs, ys, lo, k < length(starts) ? starts[k + 1] - 1 : Int64(length(xs)))
        end
        m = mesh!(ax, xs, ys, faces; color = cols)
        getfield(m, :style).xautolimits, getfield(m, :style).yautolimits = st.xautolimits, st.yautolimits
        c, cols = CLEAR, RGBA4[]
    end
    p = _add_poly!(ax, starts, xs, ys, st, c, cols, sc, sw, dash, _label!(st, label), separate)
    return _link!(ax, parts, p)
end
"""
Triangles of the simple polygon with corners `lo:hi`, by cutting off ears. The order of the cuts
is that of the earcut library, which Makie uses, so that colors blend along the same lines.
"""
function _cut_ears!(faces::Vector{Int64}, x::Vector{Float64}, y::Vector{Float64}, lo::Int64, hi::Int64)
    turn(a, b, c) = (x[b] - x[a]) * (y[c] - y[a]) - (y[b] - y[a]) * (x[c] - x[a])
    area = 0.0
    for k in lo:hi
        n = k < hi ? k + 1 : lo
        area += x[k] * y[n] - x[n] * y[k]
    end
    left = area >= 0.0 ? Int64[i for i in lo:hi] : Int64[lo + hi - i for i in lo:hi]
    at = length(left)
    tried = 0
    while length(left) > 3
        n = length(left)
        at = mod1(at, n)
        a, b, c = left[mod1(at - 1, n)], left[at], left[mod1(at + 1, n)]
        ear = turn(a, b, c) > 0.0
        for q in left
            ear || break
            (q == a || q == b || q == c) && continue
            ear = !(turn(a, b, q) >= 0.0 && turn(b, c, q) >= 0.0 && turn(c, a, q) >= 0.0)
        end
        if ear || tried >= n # sides that cross: any cut will do
            _push_all!(faces, (a, b, c))
            deleteat!(left, at)
            at += 1 # skip one corner, for fewer thin triangles
            tried = 0
        else
            at += 1
            tried += 1
        end
    end
    length(left) == 3 && _push_all!(faces, (left[1], left[2], left[3]))
    return nothing
end
poly!(ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}; kwargs...) =
    _poly!(ax, Int64[1], _f64vec(x), _f64vec(y), false; kwargs...)
poly!(ax::Axis, points::AbstractVector{<:_P2}; kwargs...) = _poly!(
    ax, Int64[1], Float64[Float64(p[1]) for p in points], Float64[Float64(p[2]) for p in points],
    false; kwargs...,
)
"Several polygons, each a vector of points; `color` may hold one color per polygon."
function poly!(
    ax::Axis,
    polygons::AbstractVector{<:AbstractVector{<:_P2}};
    kwargs...,
)
    starts = Int64[]
    xs = Float64[]
    ys = Float64[]
    for points in polygons
        push!(starts, Int64(length(xs) + 1))
        for p in points
            push!(xs, Float64(p[1]))
            push!(ys, Float64(p[2]))
        end
    end
    return _poly!(ax, starts, xs, ys, true; kwargs...)
end
poly!(ax::Axis, r::Rect2; kwargs...) = poly!(ax, Rect2[r]; kwargs...)
function poly!(ax::Axis, rects::AbstractVector{Rect2}; kwargs...)
    starts, xs, ys = Int64[], Float64[], Float64[]
    for r in rects
        _push_box!(starts, xs, ys, r.x, r.x + r.w, r.y, r.y + r.h, false)
    end
    return _poly!(ax, starts, xs, ys, true; kwargs...)
end

"Append a rectangle ring; `flip` swaps the two axes."
function _push_box!(
    starts::Vector{Int64}, xs::Vector{Float64}, ys::Vector{Float64}, x0::Float64, x1::Float64,
    y0::Float64, y1::Float64, flip::Bool,
)
    push!(starts, Int64(length(xs) + 1))
    for (x, y) in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))
        push!(xs, flip ? y : x)
        push!(ys, flip ? x : y)
    end
    return nothing
end

# ── heatmap! ─────────────────────────────────────────────────────────────────

function heatmap!(
    ax::Axis,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    values::AbstractVector{<:Real},
    nx::Int64,
    ny::Int64;
    interpolate::Bool = false,
    label = "",
    kwargs...,
)
    st = _style(ax, :Heatmap; kwargs...)
    length(values) == nx * ny || error("heatmap: flat values must have length nx*ny")
    exs = _f64vec(xs)
    eys = _f64vec(ys)
    length(exs) == nx && (exs = _centers_to_edges(exs))
    length(eys) == ny && (eys = _centers_to_edges(eys))
    length(exs) == nx + 1 ||
        error("heatmap: xs must have length $(nx) (centers) or $(nx + 1) (edges)")
    length(eys) == ny + 1 ||
        error("heatmap: ys must have length $(ny) (centers) or $(ny + 1) (edges)")
    push!(
        ax.heatmaps,
        HeatmapPlot(
            exs, eys, _f64vec(values), nx, ny, st.cmap.lo, st.cmap.hi, st.cmap.spec,
            interpolate, _label!(st, label), st,
        ),
    )
    _tightlimits!(ax)
    _push_plot!(ax, PLOT_HEATMAP, Int64(length(ax.heatmaps)))
    return ax.heatmaps[end]
end
heatmap!(
    ax::Axis,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    values::AbstractMatrix{<:Real};
    kwargs...,
) = heatmap!(
    ax, xs, ys, _flat(values), Int64(size(values, 1)), Int64(size(values, 2)); kwargs...,
)
heatmap!(ax::Axis, values::AbstractMatrix{<:Real}; kwargs...) =
    heatmap!(ax, 1:size(values, 1), 1:size(values, 2), values; kwargs...)

function _centers_to_edges(cs::Vector{Float64})
    n = length(cs)
    n == 1 && return Float64[cs[1] - 0.5, cs[1] + 0.5]
    edges = Vector{Float64}(undef, n + 1)
    for i in 2:n
        edges[i] = 0.5 * (cs[i - 1] + cs[i])
    end
    edges[1] = cs[1] - 0.5 * (cs[2] - cs[1])
    edges[n + 1] = cs[n] + 0.5 * (cs[n] - cs[n - 1])
    return edges
end

# ── image! ───────────────────────────────────────────────────────────────────
const _Span = Union{Tuple{Real, Real}, ClosedInterval}
function _image!(
    ax, xspan, yspan, flat::Vector{RGBA4}, ni::Int64, nj::Int64, interpolate::Bool,
    st::PlotStyle, label = "",
)
    length(flat) == ni * nj || error("image: flat pixels must have length ni*nj")
    push!(
        ax.images,
        ImagePlot(
            Float64(xspan[1]), Float64(xspan[2]), Float64(yspan[1]), Float64(yspan[2]), flat, ni,
            nj, interpolate, _label!(st, label), st,
        ),
    )
    _tightlimits!(ax)
    _push_plot!(ax, PLOT_IMAGE, Int64(length(ax.images)))
    return ax.images[end]
end
function image!(
    ax::Axis, xspan::_Span, yspan::_Span, pixels::AbstractVector{RGBA4}, ni::Int64, nj::Int64;
    interpolate::Bool = true, label = "", uv_transform = automatic, kwargs...,
)
    st = _style(ax, :Image; kwargs...)
    flat = RGBA4[_faded(c, st.cmap.alpha) for c in pixels]
    flat, ni, nj = _turned_image(flat, ni, nj, uv_transform)
    return _image!(ax, xspan, yspan, flat, ni, nj, interpolate, st, label)
end
"""
Pixels after a `uv_transform`: `:rotr90`, `:rotl90`, `:rot180`, `:transpose`, `:flip_x`, `:flip_y`,
`:flip_xy` or a tuple of these. As in Makie the turns start from the picture upside down, so
`:flip_y` changes nothing.
"""
_turned_image(px::Vector{RGBA4}, ni::Int64, nj::Int64, ::Unset) = (px, ni, nj)
function _turned_image(px::Vector{RGBA4}, ni::Int64, nj::Int64, steps::Tuple)
    for s in steps
        px, ni, nj = _turned_once(px, ni, nj, s)
    end
    return _turned_once(px, ni, nj, :flip_y)
end
_turned_image(px::Vector{RGBA4}, ni::Int64, nj::Int64, s::Symbol) = _turned_image(px, ni, nj, (s,))
function _turned_image(px::Vector{RGBA4}, ni::Int64, nj::Int64, s)
    s === identity || hasfield(typeof(s), :λ) || throw(ArgumentError("unknown uv_transform")) # `I` or `identity`
    return _turned_image(px, ni, nj, :identity)
end
function _turned_once(px::Vector{RGBA4}, ni::Int64, nj::Int64, s::Symbol)
    swap = s === :rotr90 || s === :rotl90 || s === :transpose || s === :swap_xy
    flipx = s === :rotr90 || s === :rot180 || s === :flip_x || s === :invert_x || s === :flip_xy || s === :invert_xy
    flipy = s === :rotl90 || s === :rot180 || s === :flip_y || s === :invert_y || s === :flip_xy || s === :invert_xy
    swap || flipx || flipy || s === :identity || throw(ArgumentError("unknown uv_transform"))
    mi, mj = swap ? (nj, ni) : (ni, nj)
    out = Vector{RGBA4}(undef, length(px))
    for j in 1:mj, i in 1:mi
        a, b = swap ? (j, i) : (i, j) # position in the given image
        a = flipx ? ni + 1 - a : a
        b = flipy ? nj + 1 - b : b
        out[i + (j - 1) * mi] = px[a + (b - 1) * ni]
    end
    return out, mi, mj
end

"Numbers are drawn through `colormap`, black to white by default."
function image!(
    ax::Axis, xspan::_Span, yspan::_Span, values::AbstractVector{<:Real}, ni::Int64, nj::Int64;
    interpolate::Bool = true, label = "", colormap = (:black, :white), uv_transform = automatic, kwargs...,
)
    st = _style(ax, :Image; colormap, kwargs...)
    vals = _f64vec(values)
    st.cmap = _with_range(st.cmap, vals)
    flat = RGBA4[map_color(st.cmap, v) for v in vals]
    flat, ni, nj = _turned_image(flat, ni, nj, uv_transform)
    return _image!(ax, xspan, yspan, flat, ni, nj, interpolate, st, label)
end
image!(ax::Axis, xspan::_Span, yspan::_Span, m::AbstractMatrix; kwargs...) = image!(
    ax, xspan, yspan, vec(collect(m)), Int64(size(m, 1)), Int64(size(m, 2)); kwargs...,
)
image!(ax::Axis, m::AbstractMatrix; kwargs...) =
    image!(ax, (0.0, Float64(size(m, 1))), (0.0, Float64(size(m, 2))), m; kwargs...)

# ── hlines! / vlines! / hspan! / vspan! / ablines! ───────────────────────────
function _hvlines!(
    ax, plot::Symbol, horizontal::Bool, values::Vector{Float64}, lo::Vector{Float64},
    hi::Vector{Float64};
    color = nothing,
    linewidth = nothing,
    linestyle = automatic,
    label = "",
    kwargs...,
)
    st = _style(ax, plot; kwargs...)
    _cycle!(ax, plot, st, color isa Unset, linestyle isa Automatic)
    c, cols = _plot_colors!(ax, plot, false, st, color)
    dash = _dash(ax, plot, st, linestyle)
    push!(
        ax.hvlines,
        HVLines(
            horizontal, values, c, _linewidth(ax, plot, linewidth), dash.code, dash.pattern,
            _label!(st, label), cols, lo, hi, st,
        ),
    )
    _push_plot!(ax, PLOT_HVLINES, Int64(length(ax.hvlines)))
    return ax.hvlines[end]
end
const _RealOrVec = Union{Real, AbstractVector{<:Real}}
hlines!(ax::Axis, ys::_RealOrVec; xmin::_RealOrVec = 0.0, xmax::_RealOrVec = 1.0, kwargs...) =
    _hvlines!(ax, :HLines, true, _each(ys), _each(xmin), _each(xmax); kwargs...)
vlines!(ax::Axis, xs::_RealOrVec; ymin::_RealOrVec = 0.0, ymax::_RealOrVec = 1.0, kwargs...) =
    _hvlines!(ax, :VLines, false, _each(xs), _each(ymin), _each(ymax); kwargs...)

function _hvspan!(
    ax, plot::Symbol, horizontal::Bool, los::Vector{Float64}, his::Vector{Float64},
    lo::Vector{Float64}, hi::Vector{Float64};
    color = nothing,
    strokecolor = nothing,
    strokewidth = nothing,
    linestyle = nothing,
    strokecolormap = nothing,
    shading = nothing,
    label = "",
    kwargs...,
)
    st = _style(ax, plot; kwargs...)
    _cycle!(ax, plot, st, color isa Unset)
    c, cols = _plot_colors!(ax, plot, true, st, color)
    push!(
        ax.hvspans,
        HVSpan(
            horizontal, los, his, c, _label!(st, label), cols, lo, hi,
            _outline!(ax, plot, st, strokecolor, strokewidth, strokecolormap)..., attr_convert(Val{:Dash}(), linestyle), st,
        ),
    )
    _push_plot!(ax, PLOT_HVSPAN, Int64(length(ax.hvspans)))
    return ax.hvspans[end]
end
hspan!(
    ax::Axis, lo::_RealOrVec, hi::_RealOrVec; xmin::_RealOrVec = 0.0, xmax::_RealOrVec = 1.0,
    kwargs...,
) = _hvspan!(ax, :HSpan, true, _each(lo), _each(hi), _each(xmin), _each(xmax); kwargs...)
vspan!(
    ax::Axis, lo::_RealOrVec, hi::_RealOrVec; ymin::_RealOrVec = 0.0, ymax::_RealOrVec = 1.0,
    kwargs...,
) = _hvspan!(ax, :VSpan, false, _each(lo), _each(hi), _each(ymin), _each(ymax); kwargs...)

function ablines!(
    ax::Axis,
    intercepts::_RealOrVec,
    slopes::_RealOrVec;
    color = nothing,
    linewidth = nothing,
    linestyle = automatic,
    label = "",
    kwargs...,
)
    st = _style(ax, :ABLines; kwargs...)
    _cycle!(ax, :ABLines, st, color isa Unset, linestyle isa Automatic)
    c, cols = _plot_colors!(ax, :ABLines, false, st, color)
    dash = _dash(ax, :ABLines, st, linestyle)
    a = _each(intercepts)
    b = _each(slopes)
    n = max(length(a), length(b))
    push!(
        ax.ablines,
        ABLines(
            Float64[_nth(a, i) for i in 1:n], Float64[_nth(b, i) for i in 1:n], c,
            _linewidth(ax, :ABLines, linewidth), dash.code, dash.pattern, _label!(st, label), cols,
            st,
        ),
    )
    _push_plot!(ax, PLOT_ABLINES, Int64(length(ax.ablines)))
    return ax.ablines[end]
end

"""
    text!(ax, x, y; text, fontsize, color, align, rotation, offset, space, font)
    text!(ax, str; position = (x, y), ...)
    text!(ax, x, y, str; ...)

Draw texts. With `markerspace = :data` their size is in data units.
"""
function text!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    text = "",
    fontsize = nothing,
    color = nothing,
    font = :regular,
    align = (:left, :bottom),
    rotation = 0.0,
    offset = (0.0, 0.0),
    markerspace::Symbol = :pixel,
    fonts = nothing,
    transform_marker::Bool = false,
    justification = automatic,
    lineheight::Real = 1.0,
    word_wrap_width::Real = -1.0,
    strokewidth = 0.0,
    strokecolor = CLEAR,
    glowwidth::Real = 0.0,
    glowcolor = CLEAR,
    label = "",
    kwargs...,
)
    st = _style(ax, :Text; kwargs...)
    th = getfield(ax, :theme)
    xs = _f64vec(x)
    n = length(xs)
    strs = text isa AbstractVector ? String[_text_string(s) for s in text] : fill(_text_string(text), n)
    f = _text_font(ax, font, fonts)
    c, cols = color isa Unset ?
        (_faded(_col(ax, :Text, :color, nothing, th.textcolor), st.cmap.alpha), RGBA4[]) :
        _plot_colors!(ax, :Text, false, st, color)
    size, sizes = _scalar_or_each(fontsize, _num(ax, :Text, :fontsize, nothing, th.fontsize))
    rot, rots = _rotation(rotation)
    each_offset = offset isa AbstractVector
    dx, dy = each_offset ? (0.0, 0.0) : (Float64(offset[1]), Float64(offset[2]))
    push!(
        ax.texts,
        TextPlot(
            xs, _f64vec(y), strs, c, size, f.weight, f.family, f.italic, Int64(0), Int64(0),
            rot, dx, dy, _label!(st, label), cols, sizes, rots,
            _aligns(align),
            each_offset ?
                NTuple{2, Float64}[(Float64(o[1]), Float64(o[2])) for o in offset] :
                NTuple{2, Float64}[],
            st,
        ),
    )
    p = ax.texts[end]
    align isa AbstractVector || ((p.halign, p.valign) = _align_codes(align))
    p.justification = justification isa Unset ? NaN : _halign_fraction(justification)
    p.data_size = markerspace === :data
    p.lineheight = Float64(lineheight)
    p.wrap = Float64(word_wrap_width)
    p.strokecolor, p.strokewidth = _outline!(ax, :Text, st, strokecolor, strokewidth)
    p.glowwidth, p.glowcolor = Float64(glowwidth), _color(glowcolor)
    _push_plot!(ax, PLOT_TEXT, Int64(length(ax.texts)))
    return p
end

_text_font(ax, font)::FontSpec =
    _resolve_font(_theme_fonts(getfield(ax, :theme)), attr_convert(Val{:Font}(), font))
"`fonts = (; bold)` replaces fonts of the theme for one plot."
_text_font(ax, font, ::Unset)::FontSpec = _text_font(ax, font)
_text_font(ax, font, fonts::NamedTuple)::FontSpec =
    font isa Symbol && haskey(fonts, font) ? _text_font(ax, fonts[font]) : _text_font(ax, font)
"Horizontal and vertical alignment as fractions; NaN stands for the baseline."
_align_fractions(a)::NTuple{2, Float64} = (_halign_fraction(a[1]), _valign_fraction(a[2]))
"One alignment for all texts, or one for each."
_aligns(a)::Vector{NTuple{2, Float64}} = NTuple{2, Float64}[_align_fractions(a)]
_aligns(v::AbstractVector)::Vector{NTuple{2, Float64}} = NTuple{2, Float64}[_align_fractions(a) for a in v]
_halign_fraction(v::Real)::Float64 = Float64(v)
_halign_fraction(v::Symbol)::Float64 = v === :left ? 0.0 : v === :right ? 1.0 : 0.5
_valign_fraction(v::Real)::Float64 = Float64(v)
_valign_fraction(v::Symbol)::Float64 =
    v === :baseline ? NaN : v === :bottom ? 0.0 : v === :top ? 1.0 : 0.5

text!(ax::Axis, x::Real, y::Real; kwargs...) = text!(
    ax,
    Float64[Float64(x)],
    Float64[Float64(y)];
    kwargs...,
)

text!(ax::Axis, x::Real, y::Real, s::_AnyText; kwargs...) = text!(
    ax,
    Float64[Float64(x)],
    Float64[Float64(y)];
    text = s,
    kwargs...,
)

text!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real},
    s::AbstractVector{<:_AnyText};
    kwargs...,
) = text!(ax, x, y; text = s, kwargs...)

function text!(
    ax::Axis,
    s::_AnyText;
    position::_P2 = (0.0, 0.0),
    kwargs...,
)
    return text!(
        ax,
        Float64[Float64(position[1])],
        Float64[Float64(position[2])];
        text = s,
        kwargs...,
    )
end

function text!(
    ax::Axis,
    s::AbstractVector{<:_AnyText};
    position::AbstractVector{<:_P2},
    kwargs...,
)
    n = length(position)
    xs = Vector{Float64}(undef, n)
    ys = Vector{Float64}(undef, n)
    for i in 1:n
        xs[i] = Float64(position[i][1])
        ys[i] = Float64(position[i][2])
    end
    return text!(ax, xs, ys; text = s, kwargs...)
end

"""
    arrows2d!(ax, x, y, u, v; align = :tail, lengthscale = 1, normalize = false, ...)
    arrows2d!(ax, x, y, f; ...)

Arrows from `(x, y)` along `(u, v)`. Sizes (`shaftwidth`, `tipwidth`, `tiplength`,
`tailwidth`, `taillength`) are in pixels; short arrows shrink as a whole once the shaft
would be shorter than `minshaftlength`. `argmode = :endpoint` reads `(u, v)` as targets.
"""
function arrows2d!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real},
    u::AbstractVector{<:Real},
    v::AbstractVector{<:Real};
    color = :black,
    shaftcolor = nothing,
    tipcolor = nothing,
    tailcolor = nothing,
    taillength::Real = 0.0,
    tailwidth::Real = 14.0,
    shaftlength = automatic,
    minshaftlength::Real = 10.0,
    maxshaftlength::Real = Inf,
    shaftwidth::Real = 3.0,
    tiplength::Real = 8.0,
    tipwidth::Real = 14.0,
    strokemask::Real = 0.75,
    tail = nothing,
    shaft = nothing,
    tip = nothing,
    markerspace::Symbol = :pixel,
    lengthscale = 1.0,
    normalize::Bool = false,
    align = :tail,
    argmode::Symbol = :direction,
    label = "",
    kwargs...,
)
    st = _style(ax, :Arrows2D; kwargs...)
    a = _arrow_align(align)
    n = length(x)
    x1, y1 = Vector{Float64}(undef, n), Vector{Float64}(undef, n)
    x2, y2 = Vector{Float64}(undef, n), Vector{Float64}(undef, n)
    endpoint = argmode === :endpoint || argmode === :endpoints
    for i in 1:n
        px, py = Float64(x[i]), Float64(y[i])
        dx, dy = Float64(u[i]), Float64(v[i])
        if endpoint
            dx -= px
            dy -= py
            px += a * dx
            py += a * dy
        end
        len = normalize ? hypot(dx, dy) : 1.0
        s = Float64(lengthscale isa AbstractVector ? lengthscale[i] : lengthscale) / len
        dx *= s
        dy *= s
        x1[i], y1[i] = px - a * dx, py - a * dy
        x2[i], y2[i] = x1[i] + dx, y1[i] + dy
    end
    c, cs = _plot_colors!(ax, :Arrows2D, false, st, color)
    sc, scs = _part_colors(ax, st, shaftcolor, c, cs)
    tc, tcs = _part_colors(ax, st, tipcolor, c, cs)
    lc, lcs = _part_colors(ax, st, tailcolor, c, cs)
    push!(
        ax.arrows,
        ArrowsPlot(
            x1, y1, x2, y2, lc, sc, tc, lcs, scs, tcs, Float64(taillength), Float64(tailwidth),
            shaftlength isa Real ? Float64(shaftlength) : NaN, Float64(minshaftlength),
            Float64(maxshaftlength), Float64(shaftwidth), Float64(tiplength), Float64(tipwidth),
            Float64(strokemask), markerspace === :data, _label!(st, label), _part_shape(tail), _part_shape(shaft),
            _part_shape(tip), st,
        ),
    )
    _push_plot!(ax, PLOT_ARROWS, Int64(length(ax.arrows)))
    return ax.arrows[end]
end
_part_colors(ax, st::PlotStyle, ::Unset, c::RGBA4, cs::Vector{RGBA4}) = (c, cs)
_part_colors(ax, st::PlotStyle, v, c::RGBA4, cs::Vector{RGBA4}) =
    _plot_colors!(ax, :Arrows2D, false, st, v)
"Outline of an arrow part along x from 0 to 1, with a width of 1 around y = 0; empty = the default."
_part_shape(::Unset)::Vector{NTuple{2, Float64}} = NTuple{2, Float64}[]
_part_shape(shape)::Vector{NTuple{2, Float64}} = _shape_points(shape)
_arrow_align(a::Real)::Float64 = Float64(a)
_arrow_align(a::Symbol)::Float64 =
    a === :tail || a === :origin ? 0.0 : a === :center ? 0.5 : a === :tip ? 1.0 :
    error(_msg("align = ", a, " not recognized. Use :tail, :center, :tip or a fraction."))

"Vector field on the grid `x × y`; `u` and `v` are matrices, or `f((x, y))` returns `(u, v)`."
function arrows2d!(
    ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, u::AbstractMatrix{<:Real},
    v::AbstractMatrix{<:Real}; kwargs...,
)
    xs, ys = _grid_points(x, y)
    return arrows2d!(ax, xs, ys, _flat(u), _flat(v); kwargs...)
end
function arrows2d!(
    ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, f::Function; kwargs...,
)
    xs, ys = _grid_points(x, y)
    uv = [f((xs[i], ys[i])) for i in eachindex(xs)]
    return arrows2d!(
        ax, xs, ys, Float64[Float64(d[1]) for d in uv], Float64[Float64(d[2]) for d in uv];
        kwargs...,
    )
end
_grid_points(x, y) = (
    Float64[Float64(a) for b in y for a in x], Float64[Float64(b) for b in y for a in x],
)
arrows!(ax::Axis, args...; kwargs...) = arrows2d!(ax, args...; kwargs...)

# ── mesh! / surface! / meshscatter! ──────────────────────────────────────────
function mesh!(
    ax::Axis,
    vx::AbstractVector{<:Real},
    vy::AbstractVector{<:Real},
    faces::AbstractVector{<:Integer};
    color = nothing,
    label = "",
    shading = nothing, # the rest is for lighting and pictures, which flat meshes do not have
    diffuse = nothing,
    specular = nothing,
    shininess = nothing,
    backlight = nothing,
    matcap = nothing,
    interpolate = nothing,
    uv_transform = nothing,
    kwargs...,
)
    st = _style(ax, :Mesh; kwargs...)
    _cycle!(ax, :Mesh, st, color isa Unset)
    n = length(vx)
    vr = Vector{Float64}(undef, n)
    vg = Vector{Float64}(undef, n)
    vb = Vector{Float64}(undef, n)
    va = Vector{Float64}(undef, n)
    c, cols = _plot_colors!(ax, :Mesh, true, st, color)
    if !isempty(cols)
        for i in 1:n
            ci = cols[i]
            vr[i] = ci[1]
            vg[i] = ci[2]
            vb[i] = ci[3]
            va[i] = ci[4]
        end
    else
        for i in 1:n
            vr[i] = c[1]
            vg[i] = c[2]
            vb[i] = c[3]
            va[i] = c[4]
        end
    end
    fc = Vector{Int64}(undef, length(faces))
    for i in eachindex(faces)
        fc[i] = Int64(faces[i])
    end
    push!(
        ax.meshes,
        MeshPlot(
            _f64vec(vx),
            _f64vec(vy),
            zeros(Float64, n),
            vr,
            vg,
            vb,
            va,
            fc,
            _label!(st, label),
        ),
    )
    _push_plot!(ax, PLOT_MESH, Int64(length(ax.meshes)))
    ax.meshes[end].style = st
    return ax.meshes[end]
end

function surface!(
    ax::Axis,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    z::AbstractMatrix{<:Real};
    azimuth::Real = 1.275 * pi,
    elevation::Real = pi / 8,
    colormap = :viridis,
)
    nx, ny = size(z)
    flat = Vector{Float64}(undef, nx * ny)
    for j in 1:ny, i in 1:nx
        flat[i + (j - 1) * nx] = Float64(z[i, j])
    end
    return surface!(ax, xs, ys, flat, Int64(nx), Int64(ny); azimuth, elevation, colormap)
end

function surface!(
    ax::Axis,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    z::AbstractVector{<:Real},
    nx::Int64,
    ny::Int64;
    azimuth::Real = 1.275 * pi,
    elevation::Real = pi / 8,
    colormap = :viridis,
)
    xv = _f64vec(xs)
    yv = _f64vec(ys)
    zv = _f64vec(z)
    zmin, zmax = _extrema_finite(zv)
    zspan = zmax == zmin ? 1.0 : zmax - zmin
    xspan = xv[end] == xv[1] ? 1.0 : xv[end] - xv[1]
    yspan = yv[end] == yv[1] ? 1.0 : yv[end] - yv[1]
    ca = cos(Float64(azimuth))
    sa = sin(Float64(azimuth))
    ce = cos(Float64(elevation))
    se = sin(Float64(elevation))
    cm = to_colormap_spec(colormap)
    n = nx * ny
    px = Vector{Float64}(undef, n)
    py = Vector{Float64}(undef, n)
    pd = Vector{Float64}(undef, n)
    vr = Vector{Float64}(undef, n)
    vg = Vector{Float64}(undef, n)
    vb = Vector{Float64}(undef, n)
    va = Vector{Float64}(undef, n)
    for j in 1:ny
        for i in 1:nx
            k = i + (j - 1) * nx
            u = (xv[i] - xv[1]) / xspan - 0.5
            v = (yv[j] - yv[1]) / yspan - 0.5
            zn = (zv[k] - zmin) / zspan - 0.5
            rx = ca * u - sa * v
            ry = sa * u + ca * v
            px[k] = rx
            py[k] = se * ry + ce * zn
            pd[k] = ce * ry - se * zn
            c = sample_colormap(cm, zv[k], zmin, zmax)
            vr[k] = c[1]
            vg[k] = c[2]
            vb[k] = c[3]
            va[k] = c[4]
        end
    end
    faces = Int64[]
    for j in 1:(ny - 1)
        for i in 1:(nx - 1)
            a = i + (j - 1) * nx
            b = a + 1
            cidx = a + nx
            d = b + nx
            push!(faces, a)
            push!(faces, b)
            push!(faces, d)
            push!(faces, a)
            push!(faces, d)
            push!(faces, cidx)
        end
    end
    push!(ax.meshes, MeshPlot(px, py, pd, vr, vg, vb, va, faces, ""))
    _push_plot!(ax, PLOT_MESH, Int64(length(ax.meshes)))
    return ax.meshes[end]
end

meshscatter!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    kwargs...,
) = scatter!(ax, x, y; kwargs...)

# ── data_limits (consumed by axis.jl autolimits) ─────────────────────────────
data_limits(p::LinesPlot) = isnan(p.style.bounds[1]) ?
    (_extrema_finite(p.x)..., _extrema_finite(p.y)...) : p.style.bounds
function data_limits(p::ScatterPlot)
    x0, x1 = _extrema_finite(p.x)
    y0, y1 = _extrema_finite(p.y)
    p.data_space || return (x0, x1, y0, y1)
    isnan(p.style.bounds[1]) || return p.style.bounds
    # Makie counts the box of the marker, not of its outline (`boundingbox(::Scatter)`).
    x0, x1, y0, y1 = Inf, -Inf, Inf, -Inf
    for i in eachindex(p.x)
        isfinite(p.x[i]) && isfinite(p.y[i]) || continue
        w = _each_or(p.markersizes, i, p.markersize)
        h = isempty(p.sizes_y) ? w : p.sizes_y[min(i, length(p.sizes_y))]
        m = isempty(p.markers) ? MarkerSpec(p.marker, "") : p.markers[min(i, length(p.markers))]
        b = _marker_box(m.code)
        if m.code == MARKER_PATH # Makie counts a square around the outline
            q = _path_bounds(BezierPath(m.path))
            b = (q[1], q[3], q[2] - q[1], q[4] - q[3])
        end
        x, y = p.x[i] + w * b[1], p.y[i] + h * b[2]
        x0, x1 = min(x0, x), max(x1, x + w * b[3])
        y0, y1 = min(y0, y), max(y1, y + h * b[4])
    end
    return (x0, x1, y0, y1)
end

function data_limits(p::BarPlotData)
    a0, a1, b0, b1 = Inf, -Inf, Inf, -Inf
    for i in eachindex(p.x)
        isfinite(p.x[i]) && isfinite(p.y[i]) || continue
        h = 0.5 * (isempty(p.widths) ? p.width : p.widths[i])
        base = isempty(p.fillto) ? 0.0 : p.fillto[i]
        a0, a1 = min(a0, p.x[i] - h), max(a1, p.x[i] + h)
        b0, b1 = min(b0, p.y[i], base), max(b1, p.y[i], base)
    end
    return p.horizontal ? (b0, b1, a0, a1) : (a0, a1, b0, b1)
end

data_limits(p::HeatmapPlot) = (p.xs[1], p.xs[end], p.ys[1], p.ys[end])
data_limits(p::ImagePlot) = (p.x0, p.x1, p.y0, p.y1)

function data_limits(p::HVLines)
    lo, hi = _extrema_finite(p.values)
    return p.horizontal ? (Inf, -Inf, lo, hi) : (lo, hi, Inf, -Inf)
end

function data_limits(p::HVSpan)
    lo, _ = _extrema_finite(p.los)
    _, hi = _extrema_finite(p.his)
    return p.horizontal ? (Inf, -Inf, lo, hi) : (lo, hi, Inf, -Inf)
end

data_limits(::ABLines) = (Inf, -Inf, Inf, -Inf)

function data_limits(p::BandPlot)
    xlo, xhi = _extrema_finite(p.x)
    llo, lhi = _extrema_finite(p.ylow)
    hlo, hhi = _extrema_finite(p.yhigh)
    lo, hi = min(llo, hlo), max(lhi, hhi)
    return p.horizontal ? (lo, hi, xlo, xhi) : (xlo, xhi, lo, hi)
end

function data_limits(p::MeshPlot)
    xlo, xhi = _extrema_finite(p.vx)
    ylo, yhi = _extrema_finite(p.vy)
    return (xlo, xhi, ylo, yhi)
end

function data_limits(p::PolyPlot)
    isnan(p.style.bounds[1]) || return p.style.bounds
    xlo, xhi = _extrema_finite(p.xs)
    ylo, yhi = _extrema_finite(p.ys)
    return (xlo, xhi, ylo, yhi)
end

function data_limits(p::FilledCurve)
    xlo, xhi = _extrema_finite(p.x)
    ylo, yhi = _extrema_finite(p.y)
    lo, hi = min(ylo, p.baseline), max(yhi, p.baseline)
    return p.horizontal ? (lo, hi, xlo, xhi) : (xlo, xhi, lo, hi)
end

data_limits(p::SegmentsPlot) = (_extrema_finite(p.x)..., _extrema_finite(p.y)...)

function data_limits(p::TextPlot)
    p.data_size && return _text_limits(p)
    return (_extrema_finite(p.x)..., _extrema_finite(p.y)...)
end

"Texts with a size in data units take up room in the axis."
function _text_limits(p::TextPlot)
    x0, x1, y0, y1 = Inf, -Inf, Inf, -Inf
    font = FontSpec(p.font_family, p.font_weight, p.font_italic)
    for i in eachindex(p.x)
        isfinite(p.x[i]) && isfinite(p.y[i]) && i <= length(p.texts) || continue
        s, size = _wrapped(p, i), _each_or(p.fontsizes, i, p.fontsize)
        lines = _split_lines(s)
        asc, desc = _line_extent(lines[1], size, font)[1], _line_extent(lines[end], size, font)[2]
        h = asc + desc + Float64(length(lines) - 1) * _line_pitch(s, size, font) * p.lineheight
        ha, va = _each_or(p.aligns, i, (0.5 * Float64(p.halign), _valign_code_fraction(p.valign)))
        w = _text_box(s, size, font)[1]
        dx, dy = _each_or(p.offsets, i, (p.offset_x, p.offset_y))
        bottom = isnan(va) ? -desc : -va * h
        sn, cs = sincos(_each_or(p.rotations, i, p.rotation))
        for a in (-ha * w, (1.0 - ha) * w), b in (bottom, bottom + h)
            u, v = p.x[i] + dx + cs * a - sn * b, p.y[i] + dy + sn * a + cs * b
            x0, x1, y0, y1 = min(x0, u), max(x1, u), min(y0, v), max(y1, v)
        end
    end
    return (x0, x1, y0, y1)
end

function data_limits(p::ArrowsPlot)
    ax, bx = _extrema_finite(p.x)
    ay, by = _extrema_finite(p.y)
    cx, dx = _extrema_finite(p.x2)
    cy, dy = _extrema_finite(p.y2)
    return (min(ax, cx), max(bx, dx), min(ay, cy), max(by, dy))
end

function data_limits(p::BracketPlot)
    a, b = _extrema_finite(p.x1)
    c, d = _extrema_finite(p.x2)
    e, f = _extrema_finite(p.y1)
    g, h = _extrema_finite(p.y2)
    return (min(a, c), max(b, d), min(e, g), max(f, h))
end
