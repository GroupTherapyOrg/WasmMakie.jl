# arc!, streamplot!, hexbin!, dendrogram!, timeseries!, rainclouds! and the plots on
# triangles, ported from Makie v0.24.17 src/basic_recipes/*.jl and src/stats/*.jl.
# License: MIT (see VENDORED.md).

"""
    arc!(ax, origin, radius, start_angle, stop_angle; resolution = 361, ...)

Circular arc around `origin`.
"""
function arc!(
    ax::Axis, origin::_P2, radius::Real, start_angle::Real, stop_angle::Real;
    resolution::Integer = 361, kwargs...,
)
    a0, a1, r, n = Float64(start_angle), Float64(stop_angle), Float64(radius), Int64(resolution)
    x, y = Vector{Float64}(undef, n), Vector{Float64}(undef, n)
    for k in 1:n
        a = a0 + (a1 - a0) * Float64(k - 1) / Float64(n - 1)
        x[k], y[k] = origin[1] + r * cos(a), origin[2] + r * sin(a)
    end
    return lines!(ax, x, y; kwargs...)
end

# ── streamplot! ──────────────────────────────────────────────────────────────
_at_point(f::F, x::Float64, y::Float64) where {F <: Function} =
    hasmethod(f, Tuple{Point{2, Float64}}) ? f(Point2d(x, y)) : f(x, y)

"Colors from `color_func(f(p))`: numbers for the colormap, or ready colors."
_stream_values(::Type{<:Real}) = Float64[]
_stream_values(::Type) = RGBA4[]
_stream_value(v::Real)::Float64 = Float64(v)
_stream_value(v)::RGBA4 = _color(v)

"""
    streamplot!(ax, f, xrange, yrange; gridsize = (32, 32), stepsize = 0.01, maxsteps = 500,
                density = 1, color = norm, arrow_size = 15, arrow_head = :utriangle, ...)

Lines that follow the vector field `f(point)` or `f(x, y)`. `color` is a function of the
field's value.
"""
streamplot!(ax::Axis, f::F, xspan, yspan; kwargs...) where {F <: Function} = streamplot!(
    ax, f, BBox(minimum(xspan), maximum(xspan), minimum(yspan), maximum(yspan)); kwargs...,
)
streamplot!(ax::Axis, f::F, area::Rect2; color::C = norm, kwargs...) where {F <: Function, C} =
    _streamplot!(ax, f, area, color isa Function ? color : _Always(color); kwargs...)

struct _Always{C} <: Function
    value::C
end
(a::_Always)(_) = a.value

function _streamplot!(
    ax::Axis, f::F, area::Rect2, colorize::C;
    stepsize::Real = 0.01,
    gridsize = (32, 32),
    maxsteps::Integer = 500,
    density::Real = 1.0,
    arrow_size = automatic,
    arrow_head = automatic,
    linewidth = nothing,
    linestyle = automatic,
    label = "",
    quality = nothing,
    kwargs...,
) where {F <: Function, C <: Function}
    parts = Int64(length(ax.plot_order))
    st = _style(ax, :StreamPlot; kwargs...)
    x0, y0, x1, y1 = area.x, area.y, area.x + area.w, area.y + area.h
    nx, ny = Int64(gridsize[1]), Int64(gridsize[2])
    sx, sy = area.w / Float64(nx), area.h / Float64(ny)
    first_value = colorize(_at_point(f, x0 + 0.5 * sx, y0 + 0.5 * sy))
    line_values = _stream_values(typeof(first_value))
    arrow_values = _stream_values(typeof(first_value))
    lx, ly, ax_, ay_ = Float64[], Float64[], Float64[], Float64[]
    dirs = NTuple{2, Float64}[]
    free = fill(true, nx * ny)
    visited = 0
    k = 0 # index of a low discrepancy sequence, which spreads the starting cells
    while Float64(visited) < Float64(nx * ny) * min(1.0, Float64(density))
        u = (0.5 + Float64(k) / 1.324717957244746) % 1.0
        v = (0.5 + Float64(k) / 1.324717957244746^2) % 1.0
        i0 = clamp(Int64(ceil(u * Float64(nx))), Int64(1), nx)
        j0 = clamp(Int64(ceil(v * Float64(ny))), Int64(1), ny)
        k += 1
        free[i0 + (j0 - 1) * nx] || continue
        px, py = x0 + (Float64(i0) - 0.5) * sx, y0 + (Float64(j0) - 0.5) * sy
        p = _at_point(f, px, py)
        len = hypot(Float64(p[1]), Float64(p[2]))
        c = _stream_value(colorize(p))
        push!(ax_, px)
        push!(ay_, py)
        push!(dirs, (Float64(p[1]) / len, Float64(p[2]) / len))
        push!(arrow_values, c)
        free[i0 + (j0 - 1) * nx] = false
        visited += 1
        for d in (-1.0, 1.0)
            x, y, i, j = px, py, i0, j0
            push!(lx, NaN); push!(ly, NaN); push!(line_values, c)
            push!(lx, x); push!(ly, y); push!(line_values, c)
            n = 1
            while n < maxsteps
                q = _at_point(f, x, y)
                l = hypot(Float64(q[1]), Float64(q[2]))
                x += d * Float64(stepsize) * Float64(q[1]) / l
                y += d * Float64(stepsize) * Float64(q[2]) / l
                (x0 <= x <= x1 && y0 <= y <= y1) || break # also ends at a zero of the field
                ci = min(Int64(floor((x - x0) / sx)) + 1, nx)
                cj = min(Int64(floor((y - y0) / sy)) + 1, ny)
                if ci != i || cj != j
                    free[ci + (cj - 1) * nx] || break
                    free[ci + (cj - 1) * nx] = false
                    visited += 1
                    i, j = ci, cj
                end
                push!(lx, x); push!(ly, y); push!(line_values, _stream_value(colorize(q)))
                n += 1
            end
        end
    end
    ast = copy_style(st)
    lc, lcs = _plot_colors!(ax, :StreamPlot, false, st, line_values)
    line = _add_lines!(
        ax, lx, ly, st, lc, lcs, _linewidth(ax, :StreamPlot, linewidth),
        _dash(ax, :StreamPlot, st, linestyle), _label!(st, label),
    )
    ac, acs = _plot_colors!(ax, :StreamPlot, false, ast, arrow_values)
    th = getfield(ax, :theme)
    ms, mss, msy = _marker_sizes(ax, :StreamPlot, arrow_size isa Unset ? 15.0 : arrow_size)
    head = _add_scatter!(
        ax, ax_, ay_, ast, ac, acs, ms, mss,
        attr_convert(Val{:Marker}(), arrow_head isa Unset ? :utriangle : arrow_head),
        th.markerstrokecolor, th.markerstrokewidth, "",
    )
    head.sizes_y = msy
    head.dirs = dirs
    return _link!(ax, parts, line)
end

# ── hexbin! ──────────────────────────────────────────────────────────────────
"Spacing, offset and count of the hexagon grid along both axes."
function _hex_grid(bins, ::Unset, lo::NTuple{2, Float64}, w::NTuple{2, Float64})
    nx, ny = bins isa Integer ? (Int64(bins), Int64(bins)) : (Int64(bins[1]), Int64(bins[2]))
    min(nx, ny) >= 2 || error(_msg("Minimum number of bins in one direction is 2, got ", bins, "."))
    return (w[1] / Float64(nx - 1), w[2] / Float64(ny - 1)), lo, (nx, ny)
end
_hex_grid(bins, cell::Real, lo::NTuple{2, Float64}, w::NTuple{2, Float64}) =
    _hex_grid(bins, (Float64(cell), Float64(cell) * 2.0 / sqrt(3.0)), lo, w)
function _hex_grid(bins, cell::Tuple{Real, Real}, lo::NTuple{2, Float64}, w::NTuple{2, Float64})
    sx, sy = Float64(cell[1]) / 2.0, Float64(cell[2]) / (4.0 / 3.0)
    one_axis(o, len, s) = (n = Int64(fld(len, s)); rest = mod(len, s);
        rest > 0.0 ? (o - (s - rest) / 2.0, n + 1) : (o, n))
    ox, nx = one_axis(lo[1], w[1], sx)
    oy, ny = one_axis(lo[2], w[2], sy)
    return (sx, sy), (ox, oy), (nx, ny)
end

"""
    hexbin!(ax, x, y; bins = 20, cellsize = nothing, threshold = 1, weights = nothing, ...)

Counts of points in hexagonal bins, colored by count.
"""
hexbin!(ax::Axis, points::AbstractVector{<:_P2}; kwargs...) =
    hexbin!(ax, _xs(points), _ys(points); kwargs...)
function hexbin!(
    ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real};
    bins = 20,
    cellsize = nothing,
    threshold::Real = 1,
    weights = nothing,
    strokewidth = 0.0,
    strokecolor = :black,
    label = "",
    kwargs...,
)
    st = _style(ax, :Hexbin; kwargs...)
    xs = Float64[_apply_scale(ax.xscale, Float64(v)) for v in x]
    ys = Float64[_apply_scale(ax.yscale, Float64(v)) for v in y]
    x0, x1 = _extrema_finite(xs)
    y0, y1 = _extrema_finite(ys)
    lo = (Float64(prevfloat(x0)), Float64(prevfloat(y0)))
    hi = (nextfloat(x0 + (x1 - x0)), nextfloat(y0 + (y1 - y0))) # rounded like Makie's `Rect2`
    s, o, nbins = _hex_grid(bins, cellsize, lo, (hi[1] - lo[1], hi[2] - lo[2]))
    cell = (2.0 * s[1], 4.0 / 3.0 * s[2])
    size = (cell[1] / sqrt(3.0), cell[2] / 2.0)
    yweight = cell[1] / cell[2]
    w = _weights(weights)
    # Bins as single numbers, sorted, so that equal ones are neighbors.
    keys = Vector{Int64}(undef, length(xs))
    K = Int64(4) * (max(nbins[1], nbins[2]) + 4)
    for i in eachindex(xs)
        dx, dy = Int64(fld(xs[i] - o[1], s[1])), Int64(fld(ys[i] - o[2], s[2]))
        ax1, ay1 = o[1] + s[1] * Float64(dx + dx % 2), o[2] + s[2] * Float64(dy + dy % 2)
        ax2, ay2 = o[1] + s[1] * Float64(dx + 1 - dx % 2), o[2] + s[2] * Float64(dy + 1 - dy % 2)
        d1 = (xs[i] - ax1)^2 + (yweight * (ys[i] - ay1))^2
        d2 = (xs[i] - ax2)^2 + (yweight * (ys[i] - ay2))^2
        ix, iy = d1 < d2 ? (cld(dx, 2), dy + dy % 2) : (fld(dx, 2), dy + 1 - dy % 2)
        keys[i] = ix * K + iy
    end
    order = sortperm(keys)
    ids, counts = Int64[], Float64[]
    for i in order
        v = isempty(w) ? 1.0 : w[i]
        if !isempty(ids) && ids[end] == keys[i]
            counts[end] += v
        else
            push!(ids, keys[i])
            push!(counts, v)
        end
    end
    if threshold == 0
        all_ids, all_counts = Int64[], Float64[]
        for iy in 0:(nbins[2] - 1), ix in 0:((isodd(iy) ? fld(nbins[1], 2) : cld(nbins[1], 2)) - 1)
            id = ix * K + iy
            j = searchsortedfirst(ids, id)
            push!(all_ids, id)
            push!(all_counts, j <= length(ids) && ids[j] == id ? counts[j] : 0.0)
        end
        ids, counts = all_ids, all_counts
    else
        keep = Bool[c >= threshold for c in counts]
        ids, counts = ids[keep], counts[keep]
    end
    starts, px, py = Int64[], Float64[], Float64[]
    bx0, bx1, by0, by1 = Inf, -Inf, Inf, -Inf
    for id in ids
        ix, iy = fld(id, K), mod(id, K)
        cx = o[1] + Float64(2 * ix + iy % 2) * s[1]
        cy = o[2] + Float64(iy) * s[2]
        bx0, bx1, by0, by1 = min(bx0, cx), max(bx1, cx), min(by0, cy), max(by1, cy)
        push!(starts, Int64(length(px) + 1))
        for k in 0:5
            a = pi / 6.0 + Float64(k) * pi / 3.0
            push!(px, _inv_scale(ax.xscale, cx + size[1] * cos(a)))
            push!(py, _inv_scale(ax.yscale, cy + size[2] * sin(a)))
        end
    end
    if isnan(st.cmap.lo) && !isempty(counts)
        clo, chi = _extrema_finite(counts)
        clo == chi && ((clo, chi) = (0.0, chi == 0.0 ? 1.0 : chi))
        st.cmap = _with_range(st.cmap, Float64[clo, chi])
    end
    c, cols = _plot_colors!(ax, :Hexbin, true, st, counts)
    if !isempty(ids)
        st.bounds = (
            _inv_scale(ax.xscale, bx0 - size[1]), _inv_scale(ax.xscale, bx1 + size[1]),
            _inv_scale(ax.yscale, by0 - size[2]), _inv_scale(ax.yscale, by1 + size[2]),
        )
    end
    return _add_poly!(
        ax, starts, px, py, st, c, cols, _outline!(ax, :Hexbin, st, strokecolor, strokewidth, CLEAR, 0.0)..., SOLID,
        _label!(st, label), true,
    )
end

# ── dendrogram! ──────────────────────────────────────────────────────────────
_tree_angle(r::Real)::Float64 = Float64(r)
_tree_angle(r::Symbol)::Float64 =
    r === :down ? 0.0 : r === :right ? pi / 2 : r === :up ? Float64(pi) : r === :left ? 1.5pi :
    error(_msg("Rotation ", r, " is not valid. Must be a number or :down, :right, :up or :left."))

"""
    dendrogram!(ax, x, y, merges; branch_shape = :box, rotation = :down, origin = (0, 0),
                groups = nothing, width, depth, absolute = false, ...)

Tree with leaves at `(x, y)`. Each pair in `merges` joins two nodes into a new one, which
later pairs can refer to by the next free number.
"""
dendrogram!(ax::Axis, leaves::AbstractVector{<:_P2}, merges::AbstractVector; kwargs...) =
    dendrogram!(ax, _xs(leaves), _ys(leaves), merges; kwargs...)
function dendrogram!(
    ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real},
    merges::AbstractVector{<:Tuple{<:Integer, <:Integer}};
    branch_shape::Symbol = :box,
    rotation = :down,
    origin = (0.0, 0.0),
    absolute::Bool = false,
    width = automatic,
    depth = automatic,
    groups = nothing,
    color = nothing,
    ungrouped_color = :gray,
    linewidth = nothing,
    linestyle = automatic,
    label = "",
    kwargs...,
)
    branch_shape === :box || branch_shape === :tree ||
        error(_msg("branch_shape must be :box or :tree, not :", branch_shape))
    st = _style(ax, :Dendrogram; nan_color = ungrouped_color, kwargs...)
    nx, ny = _f64vec(x), _f64vec(y)
    leaves = Int64(length(nx))
    left_child, right_child = zeros(Int64, leaves), zeros(Int64, leaves)
    for m in merges
        a, b = Int64(m[1]), Int64(m[2])
        push!(nx, min(nx[a], nx[b]) + 0.5 * abs(nx[a] - nx[b]))
        push!(ny, max(ny[a], ny[b]) + 1.0)
        push!(left_child, a)
        push!(right_child, b)
    end
    n = Int64(length(nx))
    # One value per node: the group all its leaves share, or NaN.
    value = groups === nothing ? Float64[] : _f64vec(groups)
    if groups !== nothing
        for k in (leaves + 1):n
            a, b = value[left_child[k]], value[right_child[k]]
            push!(value, a == b ? a : NaN)
        end
    end
    lo, hi = _extrema_finite(nx)
    sx = width isa Unset ? 1.0 : Float64(width) / (hi - lo)
    sy = depth isa Unset ? 1.0 : Float64(depth) / (hi - lo)
    ang = _tree_angle(rotation)
    c, s = cos(ang), sin(ang)
    rx, ry = absolute ? (0.0, 0.0) : (nx[n], ny[n])
    px, py, vals = Float64[], Float64[], Float64[]
    function add(k::Int64, u::Float64, v::Float64)
        a, b = sx * (u - rx), sy * (v - ry)
        push!(px, isnan(u) ? NaN : c * a - s * b + Float64(origin[1]))
        push!(py, isnan(u) ? NaN : s * a + c * b + Float64(origin[2]))
        isempty(value) || push!(vals, value[k])
        return nothing
    end
    stack = Int64[n]
    while !isempty(stack)
        k = pop!(stack)
        a, b = left_child[k], right_child[k]
        a == 0 && continue
        add(k, nx[a], ny[a])
        if branch_shape === :box
            add(k, nx[a], ny[k])
            add(k, nx[b], ny[k])
        else
            add(k, nx[k], ny[k])
        end
        add(k, nx[b], ny[b])
        add(k, NaN, NaN)
        push!(stack, b)
        push!(stack, a)
    end
    _cycle!(ax, :Dendrogram, st, color isa Unset, linestyle isa Automatic)
    col, cols = groups === nothing ? _plot_colors!(ax, :Dendrogram, false, st, color) :
        _plot_colors!(ax, :Dendrogram, false, st, vals)
    return _add_lines!(
        ax, px, py, st, col, cols, _linewidth(ax, :Dendrogram, linewidth),
        _dash(ax, :Dendrogram, st, linestyle), _label!(st, label),
    )
end

"""
    timeseries!(ax, values; history = 100, ...)

The last `history` values (or points) of a recording. Pass the growing vector on every
redraw and the plot follows it.
"""
function timeseries!(ax::Axis, values::AbstractVector{<:Real}; history::Integer = 100, kwargs...)
    n = length(values)
    i0 = max(1, n - Int64(history) + 1)
    return lines!(
        ax, Float64[Float64(i) for i in i0:n], Float64[Float64(values[i]) for i in i0:n]; kwargs...,
    )
end
function timeseries!(ax::Axis, points::AbstractVector{<:_P2}; history::Integer = 100, kwargs...)
    i0 = max(1, length(points) - Int64(history) + 1)
    return lines!(ax, _xs(points)[i0:end], _ys(points)[i0:end]; kwargs...)
end

# ── rainclouds! ──────────────────────────────────────────────────────────────
"Category positions, and the names to show for them."
_categories(v::AbstractVector{<:Real}) = (_f64vec(v), String[])
function _categories(v::AbstractVector{<:AbstractString})
    names = String[]
    pos = Vector{Float64}(undef, length(v))
    for (i, s) in enumerate(v)
        k = 0
        for (j, name) in enumerate(names)
            name == s && (k = j)
        end
        k == 0 && (push!(names, String(s)); k = length(names))
        pos[i] = Float64(k)
    end
    return (pos, names)
end

function _next_patch(ax, plot::Symbol, cycle = automatic)::RGBA4
    st = _style(ax, plot; cycle)
    _cycle!(ax, plot, st, true)
    st.cycled[1] == 0 && return getfield(ax, :theme).patchcolor
    return _palette_color(ax, true, st.cycled[1])
end

"Evenly mixed numbers in -0.5..0.5, the same on every draw."
function _jitter(n::Int64)::Vector{Float64}
    out = Vector{Float64}(undef, n)
    s = Int64(20231)
    for i in 1:n
        s = (s * Int64(48271)) % Int64(2147483647)
        out[i] = clamp(Float64(s) / 2147483647.0 - 0.5, -0.45, 0.45) / 0.9
    end
    return out
end

"""
    rainclouds!(ax, categories, values; clouds = violin, side = :left, orientation = :vertical,
                plot_boxplots = true, jitter_width = 0.05, ...)

Distribution as a cloud (`violin`, `hist` or `nothing`), a boxplot and the points themselves.
"""
function rainclouds!(
    ax::Axis, category_labels::AbstractVector, data_array::AbstractVector{<:Real};
    side::Symbol = :left,
    orientation::Symbol = :vertical,
    center_boxplot::Bool = true,
    cloud_width::Real = 0.75,
    violin_limits = (-Inf, Inf),
    boxplot_width::Real = 0.1,
    whiskerwidth::Real = 0.5,
    strokewidth::Real = 1.0,
    show_median::Bool = true,
    boxplot_nudge::Real = 0.075,
    gap::Real = 0.2,
    markersize = 2.0,
    dodge = automatic,
    n_dodge = automatic,
    dodge_gap::Real = 0.01,
    plot_boxplots::Bool = true,
    show_boxplot_outliers::Bool = false,
    clouds = violin,
    hist_bins = 30,
    side_nudge = automatic,
    jitter_width::Real = 0.05,
    color = nothing,
    cycle = automatic, # each cloud takes the next palette color
    title = nothing,
    xlabel = nothing,
    ylabel = nothing,
)
    parts = Int64(length(ax.plot_order))
    side === :left || side === :right || error(_msg("Unknown side = ", side, ". Should be :left or :right."))
    length(category_labels) == length(data_array) ||
        error("Length of category_labels must match with length of data_array")
    pos, names = _categories(category_labels)
    vertical = _is_vertical(orientation)
    vals = _f64vec(data_array)
    n = Int64(length(vals))
    oside = vertical ? side : side === :left ? :right : :left
    dir = oside === :left ? 1.0 : -1.0
    nudge = side_nudge isa Unset ? (plot_boxplots ? 0.2 : 0.075) : Float64(side_nudge)
    recenter = center_boxplot && plot_boxplots ? Float64(boxplot_nudge) * dir : 0.0
    full = Float64(jitter_width) + nudge + (plot_boxplots ? Float64(boxplot_width) : 0.0) +
        (clouds === nothing ? 0.0 : 1.0 + abs(recenter))
    dg = _ints(dodge)
    xs, w = _dodged(
        pos .+ recenter / 2.0, full, Float64(gap), dg, _int_or_zero(n_dodge), Float64(dodge_gap),
    )
    scale = w / full
    # Every part takes the next palette color of its own plot type, as in Makie.
    c = color isa Unset ? _next_patch(ax, :RainClouds, cycle) : color
    patch = c isa Cycled ? _palette_color(ax, true, c.i) : c
    if clouds === violin
        violin!(
            ax, xs .- recenter * scale, vals; show_median, side = oside,
            width = Float64(cloud_width) * scale, datalimits = violin_limits, color = patch,
            gap = 0.0, orientation,
        )
    elseif clouds === hist
        edges = hist_bins isa Integer ? _hist_edges(vals, hist_bins) : _f64vec(hist_bins)
        slot = isempty(dg) ? zeros(Float64, n) : Float64[Float64(d) for d in dg]
        group = pos .* 4096.0 .+ slot
        for g in _sorted_unique(group)
            idx = _members(group, g)
            hist!(
                ax, vals[idx]; offset = xs[idx[1]] - recenter,
                scale_to = (oside === :left ? -1.0 : 1.0) * Float64(cloud_width) * scale,
                bins = edges, direction = vertical ? :x : :y,
                color = patch isa AbstractVector ? patch[idx[1]] : patch,
            )
        end
    elseif clouds !== nothing
        error(_msg("cloud attribute accepts (violin, hist, nothing), but not: ", clouds))
    end
    jit = _jitter(n)
    sx = Float64[
        xs[i] + nudge * dir * scale + Float64(jitter_width) * scale * jit[i] - recenter * scale
            for i in 1:n
    ]
    p = scatter!(ax, vertical ? sx : vals, vertical ? vals : sx; markersize, color = patch)
    if plot_boxplots
        boxplot!(
            ax, xs .+ (Float64(boxplot_nudge) * dir - recenter) * scale, vals; orientation,
            strokewidth, whiskerwidth = Float64(whiskerwidth) * scale,
            width = Float64(boxplot_width) * scale, markersize,
            show_outliers = show_boxplot_outliers, color = patch,
        )
    end
    if !isempty(names)
        ticks = (Float64[Float64(i) for i in 1:length(names)], names)
        vertical ? (ax.xticks = ticks) : (ax.yticks = ticks)
    end
    title === nothing || (ax.title = _text_string(title))
    xlabel === nothing || (ax.xlabel = _text_string(xlabel))
    ylabel === nothing || (ax.ylabel = _text_string(ylabel))
    return _link!(ax, parts, p)
end

# ── Plots on triangles ───────────────────────────────────────────────────────
_box_edges(b::Rect2) = (b.x, b.x + b.w, b.y, b.y + b.h)
_box_edges(b::Tuple) = (Float64(b[1]), Float64(b[2]), Float64(b[3]), Float64(b[4]))
_box_edges(c::Circle) = (
    Float64(c.center[1] - c.r), Float64(c.center[1] + c.r), Float64(c.center[2] - c.r),
    Float64(c.center[2] + c.r),
)

_as_triangulation(x, y, ::Unset)::Triangulation = triangulate(x, y)
_as_triangulation(x, y, t::Triangulation)::Triangulation = t
_as_triangulation(x, y, m::AbstractMatrix{<:Integer})::Triangulation = triangulate(x, y, m)

"""
    tricontourf!(ax, x, y, z; levels = 10, mode = :normal, triangulation, ...)
    tricontourf!(ax, triangulation, z; ...)

Filled contours of values at scattered points.
"""
tricontourf!(
    ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, z::AbstractVector{<:Real};
    triangulation = automatic, kwargs...,
) = tricontourf!(ax, _as_triangulation(x, y, triangulation), z; kwargs...)
function tricontourf!(
    ax::Axis, t::Triangulation, z::AbstractVector{<:Real};
    levels::Union{Integer, AbstractVector{<:Real}} = 10,
    mode::Symbol = :normal,
    extendlow = nothing,
    extendhigh = nothing,
    kwargs...,
)
    st = _style(ax, :Tricontourf; kwargs...)
    zv = _scaled(st, _f64vec(z))
    lo, hi = _extrema_finite(zv)
    edges = _band_edges(levels isa Integer ? levels : _scaled(st, _f64vec(levels)), lo, hi, mode === :relative)
    rings = Vector{Vector{NTuple{2, Float64}}}[
        _region_rings(t, zv, k < length(edges) ? prevfloat(e) : e >= hi ? Inf : prevfloat(e))
            for (k, e) in enumerate(edges)
    ]
    return _add_filled_bands!(
        ax, st, edges, rings, _region_rings(t, zv, -Inf), extendlow, extendhigh,
    )
end

"""
    tricontour!(ax, x, y, z; levels = 10, color = nothing, triangulation, ...)

Contour lines of values at scattered points, colored by level.
"""
tricontour!(
    ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, z::AbstractVector{<:Real};
    triangulation = automatic, kwargs...,
) = tricontour!(ax, _as_triangulation(x, y, triangulation), z; kwargs...)
function tricontour!(
    ax::Axis, t::Triangulation, z::AbstractVector{<:Real};
    levels::Union{Integer, AbstractVector{<:Real}} = 10,
    color = nothing,
    linewidth = nothing,
    linestyle = automatic,
    label = "",
    kwargs...,
)
    st = _style(ax, :Tricontour; kwargs...)
    zv = _f64vec(z)
    lo, hi = _extrema_finite(zv)
    hs = levels isa Integer ?
        Float64[lo + (hi - lo) * Float64(k) / Float64(levels - 1) for k in 0:(levels - 1)] :
        _f64vec(levels)
    x, y, v = Float64[], Float64[], Float64[]
    for h in hs, line in _level_lines(t, zv, h)
        for p in line
            push!(x, p[1]); push!(y, p[2]); push!(v, h)
        end
        push!(x, NaN); push!(y, NaN); push!(v, h)
    end
    isnan(st.cmap.lo) && (st.cmap = _with_range(st.cmap, hs))
    c, cs = _plot_colors!(ax, :Tricontour, false, st, color === nothing ? v : color)
    return _add_lines!(
        ax, x, y, st, c, cs, _linewidth(ax, :Tricontour, linewidth),
        _dash(ax, :Tricontour, st, linestyle), _label!(st, label),
    )
end

"""
    triplot!(ax, x, y; triangle_color = :transparent, strokewidth = 1, show_points = false,
             show_convex_hull = false, show_ghost_edges = false, ...)
    triplot!(ax, triangulation; ...)
"""
triplot!(ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}; kwargs...) =
    triplot!(ax, triangulate(x, y); kwargs...)
triplot!(ax::Axis, points::AbstractVector{<:_P2}; kwargs...) =
    triplot!(ax, triangulate(points); kwargs...)
function triplot!(
    ax::Axis, t::Triangulation;
    show_points::Bool = false,
    show_convex_hull::Bool = false,
    show_ghost_edges::Bool = false,
    markersize = nothing,
    marker = nothing,
    markercolor = nothing,
    strokecolor = nothing,
    strokewidth::Real = 1.0,
    linestyle = :solid,
    triangle_color = :transparent,
    convex_hull_color = :red,
    convex_hull_linestyle = :dash,
    convex_hull_linewidth = nothing,
    ghost_edge_color = :blue,
    ghost_edge_linestyle = automatic,
    ghost_edge_linewidth = nothing,
    ghost_edge_extension_factor::Real = 0.1,
    bounding_box = automatic,
    show_constrained_edges = nothing, # our triangulations have no constrained edges
    constrained_edge_color = nothing,
    constrained_edge_linestyle = nothing,
    constrained_edge_linewidth = nothing,
    recompute_centers = nothing,
    kwargs...,
)
    parts = Int64(length(ax.plot_order))
    m = length(t.tri)
    starts = Int64[k for k in 1:3:m]
    p = _poly!(
        ax, starts, Float64[t.x[i] for i in t.tri], Float64[t.y[i] for i in t.tri], true;
        color = triangle_color, strokecolor = _strokecolor(ax, :Triplot, PlotStyle(), strokecolor), strokewidth,
        linestyle, kwargs...,
    )
    if !isempty(t.hull)
        x0, x1 = _extrema_finite(t.x)
        y0, y1 = _extrema_finite(t.y)
        e = Float64(ghost_edge_extension_factor)
        box = bounding_box isa Unset ?
            (x0 - e * (x1 - x0), x1 + e * (x1 - x0), y0 - e * (y1 - y0), y1 + e * (y1 - y0)) :
            _box_edges(bounding_box)
        c = _inner_center(NTuple{2, Float64}[(t.x[i], t.y[i]) for i in t.hull])
        gx, gy = Float64[], Float64[]
        for i in t.hull # from the hull away from the center, up to the box
            dx, dy = t.x[i] - c[1], t.y[i] - c[2]
            s = min(
                dx == 0.0 ? Inf : ((dx > 0.0 ? box[2] : box[1]) - c[1]) / dx,
                dy == 0.0 ? Inf : ((dy > 0.0 ? box[4] : box[3]) - c[2]) / dy,
            )
            push!(gx, t.x[i]); push!(gx, c[1] + s * dx)
            push!(gy, t.y[i]); push!(gy, c[2] + s * dy)
        end
        # Makie's limits include these edges even while they are hidden.
        gx0, gx1 = _extrema_finite(gx)
        gy0, gy1 = _extrema_finite(gy)
        p.style.bounds = (min(x0, gx0), max(x1, gx1), min(y0, gy0), max(y1, gy1))
        if show_ghost_edges
            linesegments!(
                ax, gx, gy; color = ghost_edge_color, linewidth = ghost_edge_linewidth,
                linestyle = ghost_edge_linestyle, xautolimits = false, yautolimits = false,
            )
            _tightlimits!(ax)
        end
    end
    if show_convex_hull
        h = _hull_line(t.hull)
        lines!(
            ax, t.x[h], t.y[h]; color = convex_hull_color, linewidth = convex_hull_linewidth,
            linestyle = convex_hull_linestyle,
        )
    end
    if show_points
        th = getfield(ax, :theme)
        scatter!(
            ax, t.x, t.y; markersize, marker, strokecolor = _strokecolor(ax, :Triplot, PlotStyle(), strokecolor),
            color = _part_color(ax, :Triplot, :markercolor, getfield(p, :style), markercolor, th.markercolor),
        )
    end
    return _link!(ax, parts, p)
end

"""
    voronoiplot!(ax, x, y; color = automatic, smooth = false, show_generators = true,
                 clip = automatic, unbounded_edge_extension_factor = 0.1, ...)
    voronoiplot!(ax, matrix; ...)

Each point's cell: the area closer to it than to any other point.
"""
voronoiplot!(ax::Axis, points::AbstractVector{<:_P2}; kwargs...) =
    voronoiplot!(ax, _xs(points), _ys(points); kwargs...)
voronoiplot!(
    ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, z::AbstractVector{<:Real};
    kwargs...,
) = voronoiplot!(ax, x, y; kwargs..., color = z)
function voronoiplot!(ax::Axis, m::AbstractMatrix{<:Real}; kwargs...)
    nx, ny = size(m)
    return voronoiplot!(
        ax, Float64[Float64(i) for j in 1:ny for i in 1:nx],
        Float64[Float64(j) for j in 1:ny for i in 1:nx]; kwargs..., color = _flat(m),
    )
end
function voronoiplot!(
    ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real};
    show_generators::Bool = true,
    smooth::Bool = false,
    markersize = nothing,
    marker = nothing,
    markercolor = nothing,
    strokecolor = nothing,
    strokewidth::Real = 1.0,
    color = automatic,
    unbounded_edge_extension_factor::Real = 0.1,
    clip = automatic,
    kwargs...,
)
    parts = Int64(length(ax.plot_order))
    t = triangulate(x, y)
    if smooth
        t, cells = _smooth_cells(t)
    else
        x0, x1 = _extrema_finite(t.x)
        y0, y1 = _extrema_finite(t.y)
        e = Float64(unbounded_edge_extension_factor)
        box = clip isa Unset ?
            (x0 - e * (x1 - x0), x1 + e * (x1 - x0), y0 - e * (y1 - y0), y1 + e * (y1 - y0)) :
            _box_edges(clip)
        far = 10.0 * max(box[2] - box[1], box[4] - box[3])
        cells = Vector{NTuple{2, Float64}}[_cut_to_box(c, box) for c in _voronoi_cells(t, far)]
        if clip isa Circle
            for i in eachindex(cells)
                cells[i] = _cut_to_circle(cells[i], clip)
            end
        end
    end
    starts, px, py = Int64[], Float64[], Float64[]
    kept = Int64[]
    for (i, cell) in enumerate(cells)
        length(cell) > 2 || continue
        push!(kept, i)
        push!(starts, Int64(length(px) + 1))
        for q in cell
            push!(px, q[1]); push!(py, q[2])
        end
    end
    fill = color isa Unset ? Float64[Float64(i) for i in kept] :
        color isa AbstractVector ? color[kept] : color
    p = _poly!(
        ax, starts, px, py, true; color = fill,
        strokecolor = _strokecolor(ax, :Voronoiplot, PlotStyle(), strokecolor), strokewidth, kwargs...,
    )
    smooth || _tightlimits!(ax)
    if show_generators
        th = getfield(ax, :theme)
        scatter!(
            ax, t.x[kept], t.y[kept]; markersize, marker,
            color = _part_color(ax, :Voronoiplot, :markercolor, getfield(p, :style), markercolor, th.markercolor),
        )
    end
    return _link!(ax, parts, p)
end

# ── Points instead of separate coordinates ───────────────────────────────────
for f in (
        :lines!, :scatter!, :scatterlines!, :linesegments!, :barplot!, :stem!, :stairs!, :text!,
        :waterfall!,
    )
    @eval $f(ax::Axis, points::AbstractVector{<:_P2}; kwargs...) =
        $f(ax, _xs(points), _ys(points); kwargs...)
end
scatter!(ax::Axis, p::_P2; kwargs...) = scatter!(ax, p[1], p[2]; kwargs...)
"Segments as pairs of points."
linesegments!(ax::Axis, pairs::AbstractVector{<:Tuple{<:_P2, <:_P2}}; kwargs...) = linesegments!(
    ax, Float64[Float64(p[k][1]) for p in pairs for k in 1:2],
    Float64[Float64(p[k][2]) for p in pairs for k in 1:2]; kwargs...,
)
arrows2d!(ax::Axis, points::AbstractVector{<:_P2}, dirs::AbstractVector{<:_P2}; kwargs...) =
    arrows2d!(ax, _xs(points), _ys(points), _xs(dirs), _ys(dirs); kwargs...)
band!(ax::Axis, lower::AbstractVector{<:_P2}, upper::AbstractVector{<:_P2}; kwargs...) =
    band!(ax, _xs(lower), _ys(lower), _ys(upper); kwargs...)

lines!(ax::Axis, p::BezierPath; kwargs...) = lines!(ax, _path_points(p)...; kwargs...)
function poly!(ax::Axis, p::BezierPath; kwargs...)
    x, y = _path_points(p, 120)
    starts, xs, ys = Int64[1], Float64[], Float64[]
    for i in eachindex(x)
        isnan(x[i]) ? push!(starts, Int64(length(xs) + 1)) : (push!(xs, x[i]); push!(ys, y[i]))
    end
    out = _poly!(ax, starts, xs, ys, false; kwargs...)
    out.groups = fill(Int64(1), length(starts)) # one shape with holes
    return out
end
poly!(ax::Axis, c::Circle; kwargs...) = poly!(ax, _ring(c); kwargs...)
poly!(ax::Axis, cs::AbstractVector{Circle}; kwargs...) =
    poly!(ax, Vector{Point{2, Float64}}[_ring(c) for c in cs]; kwargs...)
poly!(ax::Axis, p::Polygon; kwargs...) = poly!(ax, Polygon[p]; kwargs...)
function poly!(ax::Axis, ps::AbstractVector{Polygon}; kwargs...)
    starts, xs, ys, groups = Int64[], Float64[], Float64[], Int64[]
    for (k, p) in enumerate(ps), i in 0:length(p.interiors)
        push!(starts, Int64(length(xs) + 1))
        push!(groups, k)
        for q in (i == 0 ? p.exterior : p.interiors[i])
            push!(xs, q[1])
            push!(ys, q[2])
        end
    end
    out = _poly!(ax, starts, xs, ys, false; kwargs...)
    out.groups = groups
    return out
end

export arc!, streamplot!, hexbin!, dendrogram!, timeseries!, rainclouds!
export tricontour!, tricontourf!, triplot!, voronoiplot!
