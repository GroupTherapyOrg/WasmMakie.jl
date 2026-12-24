# Small helpers Makie exports next to its plots and blocks (Makie v0.24.17
# src/makielayout/helpers.jl, src/shorthands.jl, src/figures.jl). License: MIT (see VENDORED.md).

# ── Limits ───────────────────────────────────────────────────────────────────
"""
    tightlimits!(ax, [Left(), Right(), Bottom(), Top()])

Remove the space between the data and the axis frame, on all sides or the given ones.
"""
tightlimits!(ax::Axis) = _tightlimits!(ax)
tightlimits!(ax::Axis, ::Left) = (ax.xautolimitmargin = (0.0, ax.xautolimitmargin[2]); nothing)
tightlimits!(ax::Axis, ::Right) = (ax.xautolimitmargin = (ax.xautolimitmargin[1], 0.0); nothing)
tightlimits!(ax::Axis, ::Bottom) = (ax.yautolimitmargin = (0.0, ax.yautolimitmargin[2]); nothing)
tightlimits!(ax::Axis, ::Top) = (ax.yautolimitmargin = (ax.yautolimitmargin[1], 0.0); nothing)
function tightlimits!(ax::Axis, a, b, rest::Vararg{Any, N}) where {N}
    tightlimits!(ax, a)
    return tightlimits!(ax, b, rest...)
end
tightlimits!(::Axis3) = nothing # as in Makie

"Limits are computed when a figure is drawn, so there is nothing to reset. For code from Makie."
reset_limits!(::Union{Axis, Axis3, PolarAxis}; kwargs...) = nothing

xlims!(ax::Union{Axis, Axis3}, i::ClosedInterval) = xlims!(ax, i.left, i.right)
ylims!(ax::Union{Axis, Axis3}, i::ClosedInterval) = ylims!(ax, i.left, i.right)
zlims!(ax::Axis3, i::ClosedInterval) = zlims!(ax, i.left, i.right)
limits!(ax::Axis, x::ClosedInterval, y::ClosedInterval) = (xlims!(ax, x); ylims!(ax, y))
limits!(ax::Axis, r::Rect2) = limits!(ax, r.x, r.x + r.w, r.y, r.y + r.h)

"Old name of [`ablines!`](@ref)."
abline!(ax::Axis, args::Vararg{Any, N}; kwargs...) where {N} = ablines!(ax, args...; kwargs...)

# ── Labels and ticks ─────────────────────────────────────────────────────────
xlabel!(ax::Union{Axis, Axis3}, s) = (ax.xlabel = s; nothing)
ylabel!(ax::Union{Axis, Axis3}, s) = (ax.ylabel = s; nothing)
zlabel!(ax::Axis3, s) = (ax.zlabel = s; nothing)
xtickrotation!(ax::Axis, angle::Real) = (ax.xticklabelrotation = Float64(angle); nothing)
ytickrotation!(ax::Axis, angle::Real) = (ax.yticklabelrotation = Float64(angle); nothing)
"Set tick positions and, optionally, their labels."
xticks!(ax::Axis; xtickrange, xticklabels = nothing) =
    (ax.xticks = xticklabels === nothing ? xtickrange : (xtickrange, xticklabels); nothing)
yticks!(ax::Axis; ytickrange, yticklabels = nothing) =
    (ax.yticks = yticklabels === nothing ? ytickrange : (ytickrange, yticklabels); nothing)

"""
    tight_ticklabel_spacing!(ax)

Give the tick labels only the space they need. Undoes a fixed `xticklabelspace` or `yticklabelspace`.
"""
tight_ticklabel_spacing!(ax::Axis) = (tight_xticklabel_spacing!(ax); tight_yticklabel_spacing!(ax))
tight_xticklabel_spacing!(ax::Axis) = (ax.xticklabelspace = automatic; nothing)
tight_yticklabel_spacing!(ax::Axis) = (ax.yticklabelspace = automatic; nothing)

# ── Current figure and axis ──────────────────────────────────────────────────
"The newest figure, or `nothing`."
current_figure() = isempty(_figure_now()) ? nothing : _figure_now()[1]
current_figure!(f::Figure) = (_set_current!(_figure_now(), f); f)
"The newest 2D or 3D axis, or `nothing`."
current_axis() = !isempty(_axis_now()) ? _axis_now()[1] :
    !isempty(_axis3_now()) ? _axis3_now()[1] :
    !isempty(_polar_now()) ? _polar_now()[1] : nothing
_forget_axes!() = (empty!(_axis_now()); empty!(_axis3_now()); empty!(_polar_now()); nothing)
current_axis!(ax::Axis) = (_forget_axes!(); _set_current!(_axis_now(), ax); ax)
current_axis!(ax::Axis3) = (_forget_axes!(); _set_current!(_axis3_now(), ax); ax)
current_axis!(ax::PolarAxis) = (_forget_axes!(); _set_current!(_polar_now(), ax); ax)

# ── Functions over an interval ───────────────────────────────────────────────
@inline function _value_or_nan(f::F, x::Float64)::Float64 where {F}
    try
        return Float64(f(x))
    catch err
        err isa DomainError || rethrow()
        return NaN
    end
end

"""
Points of `f` on `[a, b]`, denser where it bends more. Port of PlotUtils v1.4 `adapted_grid`
(MIT, see VENDORED.md), which Makie uses for `lines(a..b, f)`.
"""
function _adapted_grid(f::F, a::Float64, b::Float64) where {F}
    a > b && error("interval must be given as (min, max)")
    a == b && return (Float64[a], Float64[_value_or_nan(f, a)])
    n = 31
    xs = Float64[a + (b - a) * Float64(i) / 30.0 for i in 0:30]
    xs[n] = b
    xs[2] = xs[1] + (xs[2] - xs[1]) / 4.0
    xs[n - 1] = xs[n] - (xs[n] - xs[n - 1]) / 4.0
    for i in 2:(n - 1) # small fixed shifts, so that periodic functions are not missed
        d = Float64(reinterpret(Int64, UInt64(i) * 0x9e3779b97f4a7c15)) / 18446744073709551616.0
        xs[i] += 0.1 * d * (xs[i + 1] - xs[i - 1])
    end
    fs = Float64[_value_or_nan(f, x) for x in xs]
    m = n ÷ 2
    done = zeros(Int64, m) # times each interval was split
    while true
        lo, hi = _extrema_finite(fs)
        range = hi - lo
        (range == 0.0 || !isfinite(range)) && (range = 1.0)
        bend = zeros(m)
        active = fill(false, m)
        for k in 1:m
            p = 2k
            if done[k] >= 7
                continue
            elseif !(isfinite(fs[p - 1]) && isfinite(fs[p]) && isfinite(fs[p + 1]))
                active[k] = true
            else
                total = 0.0
                for q in -1:1
                    (k == 1 && q == -1 || k == m && q == 1) && continue
                    w = q == 0 ? 0.5 : 0.25
                    total += w
                    i = p + q
                    h = xs[i + 1] - xs[i - 1]
                    bend[k] += abs(
                        2.0 * (
                            (fs[i + 1] - fs[i]) / ((xs[i + 1] - xs[i]) * h) -
                            (fs[i] - fs[i - 1]) / ((xs[i] - xs[i - 1]) * h)
                        ) * h^2,
                    ) / range * w
                end
                bend[k] /= total
                active[k] = bend[k] > 0.01
            end
        end
        bend[1], active[1] = bend[2], active[2]
        bend[m], active[m] = bend[m - 1], active[m - 1]
        some = findall(active)
        open = false
        for k in some
            open |= done[k] < 7
        end
        open || break
        order = sortperm(bend[some])
        split = fill(false, m)
        for j in max(1, length(order) - m ÷ 2 + 1):length(order)
            split[some[order[j]]] = true
        end
        nx, nf, nd = Float64[xs[1]], Float64[fs[1]], Int64[]
        for k in 1:m
            p = 2k
            if split[k]
                u, v = 0.5 * (xs[p] + xs[p - 1]), 0.5 * (xs[p + 1] + xs[p])
                push!(nx, u); push!(nf, _value_or_nan(f, u))
                push!(nx, xs[p]); push!(nf, fs[p])
                push!(nx, v); push!(nf, _value_or_nan(f, v))
                push!(nd, done[k] + 1); push!(nd, done[k] + 1)
            else
                push!(nx, xs[p]); push!(nf, fs[p])
                push!(nd, done[k])
            end
            push!(nx, xs[p + 1]); push!(nf, fs[p + 1])
        end
        xs, fs, done = nx, nf, nd
        m = length(done)
    end
    return xs, fs
end

for f in (:lines!, :scatter!, :scatterlines!, :stairs!, :stem!, :barplot!)
    @eval function $f(ax::Axis, i::ClosedInterval, g::F; kwargs...) where {F <: Function}
        x, y = _adapted_grid(g, Float64(i.left), Float64(i.right))
        return $f(ax, x, y; kwargs...)
    end
    f in (:lines!, :scatter!) || @eval $f(ax::Axis, x::AbstractVector{<:Real}, g::F; kwargs...) where {F <: Function} =
        $f(ax, x, _sampled(g, x); kwargs...)
    @eval $f(ax::Axis, i::ClosedInterval, y::AbstractVector{<:Real}; kwargs...) = $f(
        ax, Float64[i.left + (i.right - i.left) * (k - 1) / max(1, length(y) - 1) for k in 1:length(y)], y;
        kwargs...,
    )
end
# Matrices over intervals, `heatmap!(ax, 0 .. 1, (0, 2), z)`, and functions of two numbers,
# `surface!(ax, xs, ys, (x, y) -> x * y)`.
_spread(s::_Span, n::Int64)::Vector{Float64} =
    Float64[Float64(s[1]) + (Float64(s[2]) - Float64(s[1])) * (k - 1) / max(1, n - 1) for k in 1:n]
_spread(v::AbstractVector{<:Real}, n::Int64)::Vector{Float64} = _f64vec(v)
for (f, A) in (
        (:heatmap!, :Axis), (:contour!, :Axis), (:contourf!, :Axis), (:surface!, :Axis),
        (:surface!, :Axis3), (:wireframe!, :Axis3), (:contour3d!, :Axis3),
    )
    for (X, Y) in ((:_Span, :_Span), (:_Span, :(AbstractVector{<:Real})), (:(AbstractVector{<:Real}), :_Span))
        @eval $f(ax::$A, x::$X, y::$Y, z::AbstractMatrix{<:Real}; kwargs...) = $f(
            ax, _spread(x, Int64(size(z, 1))), _spread(y, Int64(size(z, 2))), z; kwargs...,
        )
    end
    @eval $f(
        ax::$A, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, g::F; kwargs...,
    ) where {F <: Function} = $f(ax, x, y, Float64[Float64(g(a, b)) for a in x, b in y]; kwargs...)
end
"The lower and upper edge can be a function that returns an interval."
function band!(ax::Axis, x::AbstractVector{<:Real}, g::F; kwargs...) where {F <: Function}
    lo, hi = Float64[], Float64[]
    for v in x
        i = g(v)
        push!(lo, Float64(i.left)); push!(hi, Float64(i.right))
    end
    return band!(ax, x, lo, hi; kwargs...)
end
function band!(ax::Axis, i::ClosedInterval, g::F; kwargs...) where {F <: Function}
    x, _ = _adapted_grid(v -> (q = g(v); 0.5 * (q.left + q.right)), Float64(i.left), Float64(i.right))
    return band!(ax, x, g; kwargs...)
end

# ── Removing plots and blocks ────────────────────────────────────────────────
function _drop!(v::Vector{T}, x::T)::Bool where {T}
    for i in eachindex(v)
        v[i] === x && (deleteat!(v, i); return true)
    end
    return false
end
_blocks(f, ::Axis) = f.axes
_blocks(f, ::Axis3) = f.axes3
_blocks(f, ::PolarAxis) = f.polars
_blocks(f, ::Colorbar) = f.colorbars
_blocks(f, ::Legend) = f.legends
_blocks(f, ::Label) = f.labels
_blocks(f, ::Box) = f.boxes
_blocks(f, ::Widget) = f.widgets

function _delete_from!(g, b)::Bool
    size = _grid_bounds(g)
    _drop!(_blocks(g, b), b) && (g.layout.kept = size; return true)
    for s in g.subgrids
        _delete_from!(s, b) && return true
    end
    return false
end

"""
    delete!(fig, block)
    delete!(block)

Take an axis, colorbar, legend, label or box out of a figure (the newest one if not given).
"""
function Base.delete!(f::Figure, b::Union{Axis, Axis3, PolarAxis, Colorbar, Legend, Label, Box})
    _delete_from!(f, b) || error("delete!: this block is not in the figure")
    return nothing
end
Base.delete!(f::Figure, w::AbstractWidget) =
    _delete_from!(f, w.widget) ? nothing : error("delete!: this block is not in the figure")
Base.delete!(w::AbstractWidget) = isempty(_figure_now()) ?
    error("delete!: there is no current figure") : delete!(_figure_now()[1], w)
Base.delete!(b::Union{Axis, Axis3, PolarAxis, Colorbar, Legend, Label, Box}) = isempty(_figure_now()) ?
    error("delete!: there is no current figure") : delete!(_figure_now()[1], b)

"Remove every block from a figure."
function Base.empty!(f::Figure)
    empty!(f.axes); empty!(f.axes3); empty!(f.polars); empty!(f.widgets); empty!(f.colorbars)
    empty!(f.legends); empty!(f.labels); empty!(f.boxes); empty!(f.subgrids)
    f.layout.kept = _NO_KEPT
    _forget_axes!()
    return nothing
end

"Remove a plot from an axis, with everything its recipe drew."
function Base.delete!(ax::Axis, p::AnyPlot)
    st = getfield(p, :style)
    any(k -> _plot_style(ax, k[1], k[2]) === st, ax.plot_order) || error("delete!: this plot is not in the axis")
    p.visible = false # also stops labels that are drawn on top
    kept = Tuple{Int64, Int64}[]
    for k in ax.plot_order
        q = _plot_style(ax, k[1], k[2])
        q === st || any(r -> r === q, st.parts) || push!(kept, k)
    end
    ax.plot_order = kept
    return nothing
end
"Remove all plots from an axis."
function Base.empty!(ax::Axis)
    empty!(ax.plot_order)
    empty!(ax.labels)
    empty!(ax.linelabels)
    return ax
end
Base.delete!(ax::Axis3, p::Plot3D) = (p.visible = false; nothing)
Base.delete!(ax::Axis3, p::AnyPlot) = (p.visible = false; nothing)
function Base.empty!(ax::Axis3)
    empty!(ax.meshes); empty!(ax.lines); empty!(ax.scatters); empty!(ax.arrows)
    empty!(ax.plot_order); empty!(ax.flat); empty!(ax.places)
    return ax
end

# ── Grids ────────────────────────────────────────────────────────────────────
const _Grid = Union{Figure, NestedGrid}
_grid(f::Figure) = f
_grid(g::NestedGridHandle) = g.subgrid
function _grid_with(grids::Vector{NestedGrid}, l::GridLayout)::Union{Nothing, NestedGrid}
    for g in grids
        g.layout === l && return g
        found = _grid_with(g.subgrids, l)
        found === nothing || return found
    end
    return nothing
end
"A bare layout (`fig.layout`) is looked up in the newest figure."
function _grid(l::GridLayout)
    if !isempty(_figure_now())
        f = _figure_now()[1]
        f.layout === l && return f
        g = _grid_with(f.subgrids, l)
        g === nothing || return g
    end
    error("this layout is not part of the current figure; pass the figure instead")
end
const _GridLike = Union{Figure, NestedGridHandle, GridLayout}

"Number of rows and columns of a figure or a nested grid."
nrows(g::_GridLike)::Int64 = (b = _grid_bounds(_grid(g)); b[2] - b[1] + 1)
ncols(g::_GridLike)::Int64 = (b = _grid_bounds(_grid(g)); b[4] - b[3] + 1)

"The axes, colorbars, legends, labels, boxes and nested grids of a figure or grid."
function contents(g::_GridLike)
    q = _grid(g)
    out = Any[q.axes; q.axes3; q.polars; Any[w.owner for w in q.widgets]; q.colorbars; q.legends; q.labels; q.boxes]
    for s in _nested(q) # blocks at a side of a cell count as blocks of this grid
        s.side == SIDE_NONE ? push!(out, s) : append!(out, contents(NestedGridHandle(nothing, s)))
    end
    return out
end
_at(b, p::GridPosition) = b.row == p.row && b.row2 == p.row2 && b.col == p.col && b.col2 == p.col2
contents(p::GridPosition) =
    Any[b for b in (p.subgrid === nothing ? contents(p.figure) : contents(NestedGridHandle(p.figure, p.subgrid))) if _at(b, p)]
"The only block at a grid position."
function content(p::GridPosition)
    c = contents(p)
    length(c) == 1 || error("content: expected one block at this position, found $(length(c))")
    return c[1]
end

"Mark rows or columns that hold a block, then close the gaps of the others."
function _mark!(used::Vector{Bool}, v, row::Bool, first::Int64)
    for b in v
        a, z = row ? (b.row, b.row2) : (b.col, b.col2)
        for i in max(a, first):min(z, first + Int64(length(used)) - 1)
            used[i - first + 1] = true
        end
    end
    return nothing
end
function _shift!(v, row::Bool, at::Int64)
    for b in v
        if row
            b.row > at && b.row != INT64_COLON && (b.row -= 1)
            b.row2 > at && b.row2 != INT64_COLON && (b.row2 -= 1)
        else
            b.col > at && b.col != INT64_COLON && (b.col -= 1)
            b.col2 > at && b.col2 != INT64_COLON && (b.col2 -= 1)
        end
    end
    return nothing
end
"""
    trim!(fig)
    trim!(grid)

Remove rows and columns without blocks.
"""
function trim!(h::_GridLike)
    g = _grid(h)
    l = g.layout
    for row in (true, false)
        b = _grid_bounds(g)
        first, last = row ? (b[1], b[2]) : (b[3], b[4])
        used = fill(false, last - first + 1)
        _mark!(used, g.axes, row, first); _mark!(used, g.axes3, row, first)
        _mark!(used, g.colorbars, row, first); _mark!(used, g.legends, row, first)
        _mark!(used, g.labels, row, first); _mark!(used, g.boxes, row, first)
        _mark!(used, g.polars, row, first); _mark!(used, g.widgets, row, first)
        _mark!(used, _nested(g), row, first)
        for i in length(used):-1:1
            used[i] && continue
            at = first + Int64(i) - 1
            _shift!(g.axes, row, at); _shift!(g.axes3, row, at); _shift!(g.colorbars, row, at)
            _shift!(g.legends, row, at); _shift!(g.labels, row, at); _shift!(g.boxes, row, at)
            _shift!(g.polars, row, at); _shift!(g.widgets, row, at); _shift!(_nested(g), row, at)
            sizes, gaps = row ? (l.rowsizes, l.rowgaps) : (l.colsizes, l.colgaps)
            i <= length(sizes) && deleteat!(sizes, i)
            i <= length(gaps) && deleteat!(gaps, i)
        end
    end
    l.kept = _NO_KEPT
    return nothing
end
const _Placed = Union{Axis, Axis3, PolarAxis, Colorbar, Legend, Label, Box, NestedGrid, Widget}
"""
    swap!(blocks...)

Exchange the grid positions of blocks in the same grid: each takes the place of the next one.
"""
swap!(blocks::Vararg{AbstractWidget, N}) where {N} = swap!(map(b -> b.widget, blocks)...)
function swap!(blocks::Vararg{_Placed, N}) where {N}
    places = NTuple{4, Int64}[(b.row, b.row2, b.col, b.col2) for b in blocks]
    for (i, b) in enumerate(blocks)
        b.row, b.row2, b.col, b.col2 = places[i % N + 1]
    end
    return nothing
end

# ── Blocks without a place, and `fig[1, 2] = block` ──────────────────────────
"A place for a block that is not in the figure yet, or at `bbox` in pixels from the lower left corner."
function _loose(f::Figure, bbox)::GridPosition
    g = _single_cell(f.theme, SIDE_FREE)
    if bbox isa Rect2
        g.box = bbox
        g.row = g.row2 = g.col = g.col2 = INT64_COLON
        push!(f.subgrids, g)
    end
    return GridPosition(f, g, Int64(1), Int64(1), Int64(1), Int64(1))
end
for B in (
        :Axis, :Axis3, :PolarAxis, :Colorbar, :Legend, :Label, :Box, :Toggle, :Button, :Checkbox, :Menu,
        :Textbox, :Slider, :IntervalSlider, :SliderGrid,
    )
    @eval $B(f::Figure, args::Vararg{Any, N}; bbox = nothing, kwargs...) where {N} =
        $B(_loose(f, bbox), args...; kwargs...)
end

function _assign!(g::_Grid, b::_Placed, rows, cols)
    b.row, b.row2 = _idx_span(rows)
    b.col, b.col2 = _idx_span(cols)
    push!(b isa NestedGrid ? g.subgrids : _blocks(g, b), b)
    return nothing
end
_assign!(g::_Grid, w::AbstractWidget, rows, cols) = _assign!(g, w.widget, rows, cols)
_assign!(g::_Grid, s::SliderGrid, rows, cols) = _assign!(g, s.layout.subgrid, rows, cols)
_take!(f::Figure, b::_Placed) = (b isa NestedGrid || _delete_from!(f, b); nothing)
_take!(f::Figure, w::AbstractWidget) = _take!(f, w.widget)
_take!(::Figure, ::SliderGrid) = nothing
const _Assigned = Union{Axis, Axis3, PolarAxis, Colorbar, Legend, Label, Box, AbstractWidget, SliderGrid}
"Put a block into a cell; one that is already in the figure moves there."
Base.setindex!(f::Figure, b::_Assigned, rows::_GridIndex, cols::_GridIndex) =
    (_take!(f, b); _assign!(f, b, rows, cols))
function Base.setindex!(h::NestedGridHandle, b::_Assigned, rows::_GridIndex, cols::_GridIndex)
    f = h.figure
    f === nothing || _take!(f, b)
    return _assign!(h.subgrid, b, rows, cols)
end
Base.setindex!(f::Figure, b::_Assigned, rows::_GridIndex, cols::_GridIndex, side::_CellSide) =
    (_take!(f, b); _assign!(_grid_at(f[rows, cols], _side_code(side)), b, 1, 1))
Base.setindex!(h::NestedGridHandle, b::_Assigned, rows::_GridIndex, cols::_GridIndex, side::_CellSide) =
    (_take!(h.figure, b); _assign!(_grid_at(h[rows, cols], _side_code(side)), b, 1, 1))
Base.setindex!(f::Figure, h::NestedGridHandle, rows::_GridIndex, cols::_GridIndex, side::_CellSide) =
    _attach_grid!(f[rows, cols, side], h)

"""
    grid!([1, 1] => block, [1, 2] => block, ...)
    grid!([block block; block block])
    hgrid!(blocks...)
    vgrid!(blocks...)

A `GridLayout` filled with blocks: at the given positions, as a matrix, in a row, or in a column.
"""
function grid!(content::Vararg{Pair, N}; kwargs...) where {N}
    g = GridLayout(; kwargs...)
    _fill_grid!(g, content...)
    return g
end
_fill_grid!(g) = nothing
_fill_grid!(g, p::Pair, rest::Vararg{Pair, N}) where {N} =
    (g[p.first[1], p.first[2]] = p.second; _fill_grid!(g, rest...))
function grid!(content::AbstractMatrix; kwargs...)
    g = GridLayout(size(content, 1), size(content, 2); kwargs...)
    for i in axes(content, 1), j in axes(content, 2)
        g[i, j] = content[i, j]
    end
    return g
end
hgrid!(content::Vararg{Any, N}; kwargs...) where {N} =
    (g = GridLayout(1, N; kwargs...); _fill_line!(g, true, 1, content...); g)
vgrid!(content::Vararg{Any, N}; kwargs...) where {N} =
    (g = GridLayout(N, 1; kwargs...); _fill_line!(g, false, 1, content...); g)
_fill_line!(g, row::Bool, i::Int64) = nothing
function _fill_line!(g, row::Bool, i::Int64, b, rest::Vararg{Any, N}) where {N}
    row ? (g[1, i] = b) : (g[i, 1] = b)
    return _fill_line!(g, row, i + 1, rest...)
end

"Set the size of a figure in pixels."
function Base.resize!(f::Figure, w::Real, h::Real)
    f.width, f.height = Float64(w), Float64(h)
    return f
end

"`fig.layout[1, 2]` is `fig[1, 2]`."
_handle(l::GridLayout) =
    (g = _grid(l); g isa Figure ? g : NestedGridHandle(_figure_now()[1], g))
Base.getindex(l::GridLayout, rows::_GridIndex, cols::_GridIndex) = _handle(l)[rows, cols]
Base.setindex!(l::GridLayout, b::Union{_Assigned, NestedGridHandle}, rows::_GridIndex, cols::_GridIndex) =
    setindex!(_handle(l), b, rows, cols)

"A set of keywords to pass on: `lines!(ax, x, y; attributes...)`."
Attributes(; kwargs...) = values(kwargs)
Attributes(nt::NamedTuple) = nt
"A global theme value such as `theme(:fontsize)`."
theme(key::Symbol; default = nothing) =
    hasfield(Theme, key) ? getproperty(current_theme(), key) : default
"A dash pattern: the positions where dashes end and start, in line widths."
struct Linestyle
    value::Vector{Float64}
end
Linestyle(v::AbstractVector{<:Real}) = Linestyle(_f64vec(v))
_parse_linestyle(l::Linestyle)::Tuple{Int64, Vector{Float64}} = _parse_linestyle(l.value)

# ── plot: the usual plot type for the data ───────────────────────────────────
"""
    plot(args...; kwargs...)
    plot!(ax, args...; kwargs...)

Draw data with the plot type that fits it: points as a scatter plot, a matrix as a heatmap,
a function as a line, shapes as polygons. Name the plot type yourself when you know it.
"""
plot!(ax::Union{Axis, Axis3}, y::AbstractVector{<:Real}; kwargs...) = scatter!(ax, y; kwargs...)
plot!(ax::Union{Axis, Axis3}, p::AbstractVector{<:Union{_P2, _P3}}; kwargs...) = scatter!(ax, p; kwargs...)
plot!(ax::Union{Axis, Axis3}, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}; kwargs...) =
    scatter!(ax, x, y; kwargs...)
plot!(
    ax::Axis3, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, z::AbstractVector{<:Real}; kwargs...,
) = scatter!(ax, x, y, z; kwargs...)
plot!(ax::Axis, m::AbstractMatrix{<:Real}; kwargs...) = heatmap!(ax, m; kwargs...)
plot!(ax::Axis, x, y, m::AbstractMatrix{<:Real}; kwargs...) = heatmap!(ax, x, y, m; kwargs...)
plot!(ax::Axis, m::AbstractMatrix; kwargs...) = image!(ax, m; kwargs...)
plot!(ax::Axis, x::Union{ClosedInterval, AbstractVector{<:Real}}, f::F; kwargs...) where {F <: Function} =
    lines!(ax, x, f; kwargs...)
plot!(ax::Axis, s::Union{Circle, Polygon, Rect2, BezierPath}; kwargs...) = poly!(ax, s; kwargs...)
plot!(ax::Axis, s::AbstractVector{<:Union{Circle, Polygon, Rect2}}; kwargs...) = poly!(ax, s; kwargs...)

# ── Colors ───────────────────────────────────────────────────────────────────
"Colors as red, green, blue and alpha between 0 and 1."
RGBf(r::Real, g::Real, b::Real)::RGBA4 = (Float64(r), Float64(g), Float64(b), 1.0)
RGBf(gray::Real)::RGBA4 = RGBf(gray, gray, gray)
RGBAf(r::Real, g::Real, b::Real, a::Real = 1.0)::RGBA4 = (Float64(r), Float64(g), Float64(b), Float64(a))
RGBAf(c, a::Real)::RGBA4 = (q = _color(c); (q[1], q[2], q[3], Float64(a)))
"`colorant\"steelblue\"` or `colorant\"#4682b4\"`."
macro colorant_str(s)
    return _color(startswith(s, "#") ? s : Symbol(replace(s, " " => "")))
end

"Marker names that can be given as a symbol."
available_marker_symbols() = sort!(collect(Symbol, _MARKER_NAMES))

export Left, Right, Bottom, Top, tightlimits!, reset_limits!, abline!, xlabel!, ylabel!, zlabel!
export xtickrotation!, ytickrotation!, xticks!, yticks!, tight_ticklabel_spacing!
export tight_xticklabel_spacing!, tight_yticklabel_spacing!
export current_figure, current_figure!, current_axis, current_axis!, plot, plot!
export nrows, ncols, contents, content, trim!, swap!
export RGBf, RGBAf, @colorant_str, available_marker_symbols
