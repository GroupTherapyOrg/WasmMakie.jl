# The static core's Figure / GridLayout / GridPosition / Axis / Legend /
# Colorbar / Label / Box blocks — concrete typed structs matching Makie's
# user-facing layout & block API, fully trim-verifiable by WasmTarget.

const INT64_COLON = Int64(-999999)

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

# ── Colorbar Block ───────────────────────────────────────────────────────────
include("polar_types.jl")

# ── GridLayout & NestedGrid ──────────────────────────────────────────────────
const _NO_KEPT = (typemax(Int64), typemin(Int64), typemax(Int64), typemin(Int64))
mutable struct GridLayout
    rowsizes::Vector{SizeSpec}
    colsizes::Vector{SizeSpec}
    rowgap::Float64 # default gap; `rowgaps` holds per-gap overrides
    colgap::Float64
    rowgaps::Vector{SizeSpec}
    colgaps::Vector{SizeSpec}
    halign::Float64
    valign::Float64
    align::AlignMode
    width::SizeSpec
    height::SizeSpec
    tellwidth::Bool
    tellheight::Bool
    kept::NTuple{4, Int64} # rows and columns to keep even when empty (first > last = none)
end
GridLayout(
    rowsizes::Vector{SizeSpec},
    colsizes::Vector{SizeSpec},
    rowgap::Float64,
    colgap::Float64,
) = GridLayout(
    rowsizes, colsizes, rowgap, colgap, SizeSpec[], SizeSpec[], 0.5, 0.5, Inside(), auto_size(),
    auto_size(), true, true, _NO_KEPT,
)
GridLayout(rowgap::Float64, colgap::Float64) =
    GridLayout(SizeSpec[], SizeSpec[], rowgap, colgap)

# `fig.layout.halign = :left`, `fig.layout.alignmode = Outside(10)`: values as in the constructor.
@inline Base.getproperty(l::GridLayout, s::Symbol) =
    s === :alignmode ? getfield(l, :align) : getfield(l, s)
@inline Base.setproperty!(l::GridLayout, s::Symbol, v) = _set_layout!(l, Val{s}(), v)
_set_layout!(l::GridLayout, ::Val{:halign}, v) = setfield!(l, :halign, attr_convert(Val{:HAlign}(), v))
_set_layout!(l::GridLayout, ::Val{:valign}, v) = setfield!(l, :valign, attr_convert(Val{:VAlign}(), v))
_set_layout!(l::GridLayout, ::Val{:width}, v) = setfield!(l, :width, attr_convert(Val{:Size}(), v))
_set_layout!(l::GridLayout, ::Val{:height}, v) = setfield!(l, :height, attr_convert(Val{:Size}(), v))
_set_layout!(l::GridLayout, ::Val{:alignmode}, v::AlignMode) = setfield!(l, :align, v)
_set_layout!(l::GridLayout, ::Val{S}, v) where {S} = setfield!(l, S, convert(fieldtype(GridLayout, S), v))

"Apply the layout keywords shared by all `GridLayout` constructors."
function _setup_layout!(l::GridLayout, nt::NamedTuple)
    _each_setting!(l, nt)
    return l
end
@generated function _each_setting!(l::GridLayout, nt::NamedTuple{N}) where {N}
    body = Expr(:block)
    allowed = (:halign, :valign, :width, :height, :tellwidth, :tellheight, :alignmode)
    for n in N
        n in allowed || return :(throw(InvalidAttributeError($("invalid keyword `$n` for GridLayout"))))
        push!(body.args, :(_set_layout!(l, Val{$(QuoteNode(n))}(), getfield(nt, $(QuoteNode(n))))))
    end
    push!(body.args, :(return nothing))
    return body
end

"""
Positions around a grid cell, in the space of the axis decorations: `fig[1, 1, TopLeft()]`.
`Left()`, `Right()`, `Bottom()` and `Top()` are also sides of an axis for [`tightlimits!`](@ref).
"""
struct Left end
struct Right end
struct Top end
struct Bottom end
struct TopLeft end
struct TopRight end
struct BottomRight end
struct BottomLeft end
_side_code(::Left) = SIDE_LEFT
_side_code(::Right) = SIDE_RIGHT
_side_code(::Top) = SIDE_TOP
_side_code(::Bottom) = SIDE_BOTTOM
_side_code(::TopLeft) = SIDE_TOPLEFT
_side_code(::TopRight) = SIDE_TOPRIGHT
_side_code(::BottomRight) = SIDE_BOTTOMRIGHT
_side_code(::BottomLeft) = SIDE_BOTTOMLEFT
const _CellSide = Union{Left, Right, Top, Bottom, TopLeft, TopRight, BottomRight, BottomLeft}

mutable struct NestedGrid
    row::Int64
    col::Int64
    row2::Int64
    col2::Int64
    layout::GridLayout
    theme::Theme
    axes::Vector{Axis}
    axes3::Vector{Axis3}
    polars::Vector{PolarAxis}
    widgets::Vector{Widget}
    colorbars::Vector{Colorbar}
    legends::Vector{Legend}
    labels::Vector{Label}
    boxes::Vector{Box}
    subgrids::Vector{NestedGrid}
    side::Int64 # where in or around its cell, see `grid_solver.jl`
    box::Rect2 # for `SIDE_FREE`: the place in the figure, y up
end
NestedGrid(gl::GridLayout, th::Theme) = NestedGrid(
    Int64(1), Int64(1), Int64(1), Int64(1), gl, th, Axis[], Axis3[], PolarAxis[], Widget[], Colorbar[],
    Legend[], Label[], Box[], NestedGrid[], SIDE_NONE, Rect2(0.0, 0.0, 0.0, 0.0),
)

# ── Figure ───────────────────────────────────────────────────────────────────
"""
    Figure(; size = (600, 450), backgroundcolor = ..., figure_padding = 16, fontsize = 14, ...)

Top-level figure container mirroring `Makie.Figure`.
"""
mutable struct Figure
    width::Float64
    height::Float64
    backgroundcolor::NTuple{4, Float64}
    rowgap::Float64
    colgap::Float64
    theme::Theme
    layout::GridLayout
    axes::Vector{Axis}
    axes3::Vector{Axis3}
    polars::Vector{PolarAxis}
    widgets::Vector{Widget}
    colorbars::Vector{Colorbar}
    legends::Vector{Legend}
    labels::Vector{Label}
    boxes::Vector{Box}
    subgrids::Vector{NestedGrid}
    rowsizes::Vector{SizeSpec} # kept in sync with layout.rowsizes for backwards compat
    colsizes::Vector{SizeSpec} # kept in sync with layout.colsizes
end

_nested(g) = g.subgrids
@inline Base.getproperty(f::Figure, s::Symbol) =
    s === :padding ? getfield(getfield(f, :layout), :align).values[1] : s === :content ? contents(f) :
    s === :scene ? f : getfield(f, s)
@inline Base.setproperty!(f::Figure, s::Symbol, v) = s === :padding ?
    (_set_layout!(getfield(f, :layout), Val{:alignmode}(), Outside(attr_convert(Val{:Sides}(), v)...)); v) :
    setfield!(f, s, convert(fieldtype(Figure, s), v))

function Figure(;
    theme::Theme = current_theme(),
    size::Tuple{Real, Real} = theme.size,
    resolution::Union{Nothing, Tuple{Real, Real}} = nothing,
    backgroundcolor = theme.backgroundcolor,
    figure_padding = getfield(theme, :globals).figure_padding,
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
    gl.alignmode = Outside(attr_convert(Val{:Sides}(), figure_padding)...)
    fig = Figure(
        sz[1],
        sz[2],
        _color(backgroundcolor),
        rg,
        cg,
        th,
        gl,
        Axis[],
        Axis3[],
        PolarAxis[],
        Widget[],
        Colorbar[],
        Legend[],
        Label[],
        Box[],
        NestedGrid[],
        rs,
        cs,
    )
    _set_current!(_figure_now(), fig)
    return fig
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

"The nested grid at a position and side; a new one if there is none yet."
function _grid_at(p::GridPosition, side::Int64)::NestedGrid
    grids = p.subgrid === nothing ? p.figure.subgrids : p.subgrid.subgrids
    for g in grids
        g.side == side && g.row == p.row && g.row2 == p.row2 && g.col == p.col && g.col2 == p.col2 &&
            return g
    end
    g = side == SIDE_NONE ?
        NestedGrid(GridLayout(p.figure.rowgap, p.figure.colgap), _parent_theme(p)) :
        _single_cell(_parent_theme(p), side)
    push!(grids, _place_at!(g, p))
    return g
end
"A grid with one cell that takes all the space it gets."
function _single_cell(th::Theme, side::Int64)::NestedGrid
    fill_cell = SizeSpec(SIZE_AUTO, 1.0, Int64(1))
    g = NestedGrid(GridLayout(SizeSpec[fill_cell], SizeSpec[fill_cell], 0.0, 0.0), th)
    g.side = side
    return g
end
const _GridIndex = Union{Integer, UnitRange{<:Integer}, Colon}
"`fig[1, 1][2, 1]`: a position in the grid inside a cell."
function Base.getindex(p::GridPosition, rows::_GridIndex, cols::_GridIndex)
    r1, r2 = _idx_span(rows)
    c1, c2 = _idx_span(cols)
    return GridPosition(p.figure, _grid_at(p, SIDE_NONE), r1, c1, r2, c2)
end
"`fig[1, 1, TopLeft()]`: a position beside a cell, in the space of the axis decorations."
_beside(p::GridPosition, side::_CellSide) =
    GridPosition(p.figure, _grid_at(p, _side_code(side)), Int64(1), Int64(1), Int64(1), Int64(1))
Base.getindex(f::Figure, rows::_GridIndex, cols::_GridIndex, side::_CellSide) = _beside(f[rows, cols], side)
Base.getindex(p::GridPosition, rows::_GridIndex, cols::_GridIndex, side::_CellSide) =
    _beside(p[rows, cols], side)
Base.getindex(g::NestedGridHandle, rows::_GridIndex, cols::_GridIndex, side::_CellSide) =
    _beside(g[rows, cols], side)

"""
    gl = fig[1, 2] = GridLayout()
    gl = GridLayout(fig[1, 2]; width, height, tellwidth, tellheight, halign, valign, alignmode, rowgap, colgap)

A grid inside a cell of a figure or of another grid.
"""
function GridLayout(;
    default_rowgap = THEME_ROWGAP, default_colgap = THEME_COLGAP, rowgap::Real = default_rowgap,
    colgap::Real = default_colgap, kwargs...,
)
    gl = _setup_layout!(GridLayout(Float64(rowgap), Float64(colgap)), values(kwargs))
    return NestedGridHandle(nothing, NestedGrid(gl, default_theme()))
end
"With `nrows` rows and `ncols` columns, kept even when they are empty."
function GridLayout(nrows::Integer, ncols::Integer; kwargs...)
    h = GridLayout(; kwargs...)
    h.subgrid.layout.kept = (Int64(1), Int64(nrows), Int64(1), Int64(ncols))
    return h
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
    gp::GridPosition; default_rowgap::Real = gp.figure.rowgap, default_colgap::Real = gp.figure.colgap,
    rowgap::Real = default_rowgap, colgap::Real = default_colgap, kwargs...,
)
    gl = _setup_layout!(GridLayout(Float64(rowgap), Float64(colgap)), values(kwargs))
    return _attach_grid!(gp, NestedGridHandle(gp.figure, NestedGrid(gl, _parent_theme(gp))))
end

function _attach_grid!(gp::GridPosition, h::NestedGridHandle)
    _place_at!(h.subgrid, gp)
    h.figure = gp.figure
    _set_theme!(h.subgrid, _parent_theme(gp))
    gp.subgrid === nothing ? push!(gp.figure.subgrids, h.subgrid) : push!(gp.subgrid.subgrids, h.subgrid)
    return h
end
function _set_theme!(g::NestedGrid, th::Theme)
    g.theme = th
    for s in g.subgrids
        _set_theme!(s, th)
    end
    return nothing
end

Base.setindex!(fig::Figure, h::NestedGridHandle, rows::_GridIndex, cols::_GridIndex) =
    _attach_grid!(fig[rows, cols], h)
Base.setindex!(g::NestedGridHandle, h::NestedGridHandle, rows::_GridIndex, cols::_GridIndex) =
    _attach_grid!(g[rows, cols], h)
# `gl.halign = :left` sets the layout of the grid.
@inline Base.getproperty(h::NestedGridHandle, s::Symbol) =
    s === :figure || s === :subgrid ? getfield(h, s) : getproperty(getfield(h, :subgrid).layout, s)
@inline function Base.setproperty!(h::NestedGridHandle, s::Symbol, v)
    s === :figure && return setfield!(h, :figure, convert(Union{Nothing, Figure}, v))
    s === :subgrid && return setfield!(h, :subgrid, v)
    return setproperty!(getfield(h, :subgrid).layout, s, v)
end

# ── Grid Sizing & Gap Helpers ────────────────────────────────────────────────
Relative(f::Real) = relative_size(Float64(f))
Fixed(px::Real) = fixed_size(Float64(px))
Auto(w::Real = 1.0) = SizeSpec(SIZE_AUTO, Float64(w))
"`Auto(false, w)` ignores the size of the content (Makie's `trydetermine`)."
Auto(trydetermine::Bool, w::Real = 1.0) =
    SizeSpec(SIZE_AUTO, Float64(w), trydetermine ? Int64(0) : Int64(1))
"Size a column relative to a row or the other way round: `colsize!(fig, 1, Aspect(1, 1.0))`."
Aspect(index::Integer, ratio::Real) = SizeSpec(SIZE_ASPECT, Float64(ratio), Int64(index))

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

"Set gap `i` of `gaps`; unset entries keep the grid's default gap."
function _set_gap!(gaps::Vector{SizeSpec}, i::Integer, g::SizeSpec)
    while length(gaps) < i
        push!(gaps, SizeSpec(SIZE_UNSET, 0.0))
    end
    gaps[i] = g
    return nothing
end

# A new default applies to every gap, so earlier per-gap overrides are dropped.
colgap!(gl::GridLayout, g::Real) = (empty!(gl.colgaps); gl.colgap = Float64(g); gl)
rowgap!(gl::GridLayout, g::Real) = (empty!(gl.rowgaps); gl.rowgap = Float64(g); gl)
colgap!(gl::GridLayout, i::Integer, g::SizeSpec) = (_set_gap!(gl.colgaps, i, g); gl)
rowgap!(gl::GridLayout, i::Integer, g::SizeSpec) = (_set_gap!(gl.rowgaps, i, g); gl)
colgap!(gl::GridLayout, i::Integer, g::Real) = colgap!(gl, i, fixed_size(Float64(g)))
rowgap!(gl::GridLayout, i::Integer, g::Real) = rowgap!(gl, i, fixed_size(Float64(g)))
colgap!(fig::Figure, g::Real) = (fig.colgap = Float64(g); colgap!(fig.layout, g); fig)
rowgap!(fig::Figure, g::Real) = (fig.rowgap = Float64(g); rowgap!(fig.layout, g); fig)
colgap!(fig::Figure, i::Integer, g::Union{Real, SizeSpec}) = (colgap!(fig.layout, i, g); fig)
rowgap!(fig::Figure, i::Integer, g::Union{Real, SizeSpec}) = (rowgap!(fig.layout, i, g); fig)
colgap!(ng::NestedGridHandle, g::Real) = (colgap!(ng.subgrid.layout, g); ng)
rowgap!(ng::NestedGridHandle, g::Real) = (rowgap!(ng.subgrid.layout, g); ng)
colgap!(ng::NestedGridHandle, i::Integer, g::Union{Real, SizeSpec}) =
    (colgap!(ng.subgrid.layout, i, g); ng)
rowgap!(ng::NestedGridHandle, i::Integer, g::Union{Real, SizeSpec}) =
    (rowgap!(ng.subgrid.layout, i, g); ng)

"""
    resize_to_layout!(fig)

Resize the figure so that content of fixed size fits exactly.
"""
function resize_to_layout!(fig::Figure)
    w, h = _tight_size(_measure_grid(fig), Rect2(0.0, 0.0, fig.width, fig.height))
    fig.width = w
    fig.height = h
    return fig
end

# ── Block Attachment Helpers ─────────────────────────────────────────────────
_parent_theme(gp::GridPosition)::Theme =
    gp.subgrid === nothing ? gp.figure.theme : gp.subgrid.theme
# The newest figure and axis, held in vectors so that WebAssembly needs no `nothing`.
# A compiled figure starts with what its globals hold at that moment, so it gets lists of its
# own: otherwise the last figure drawn on the host would be stored in every module.
for (now, T) in ((:_figure_now, Figure), (:_axis_now, Axis), (:_axis3_now, Axis3), (:_polar_now, PolarAxis))
    host, wasm = Symbol(:_HOST, now), Symbol(:_WASM, now)
    @eval begin
        const $host = $T[]
        const $wasm = $T[]
        $now()::Vector{$T} = $host
        WasmTarget.@wasm_overlay $now()::Vector{$T} = $wasm
    end
end
_set_current!(v::Vector{T}, x::T) where {T} = (isempty(v) ? push!(v, x) : (v[1] = x); nothing)

"The figure or nested grid that a position belongs to; `f` picks a list of blocks from it."
_push_block!(gp::GridPosition, f::F, b) where {F <: Function} =
    (gp.subgrid === nothing ? push!(f(gp.figure), b) : push!(f(gp.subgrid), b); b)
function _place_at!(b, gp::GridPosition)
    b.row, b.col, b.row2, b.col2 = gp.row, gp.col, gp.row2, gp.col2
    return b
end

function _attach_axis!(gp::GridPosition, ax::Axis)
    empty!(_axis3_now())
    empty!(_polar_now())
    _set_current!(_axis_now(), ax)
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

"Extend grid bounds `b` = (first row, last row, first column, last column) by blocks."
function _bounds_with(b::NTuple{4, Int64}, blocks)::NTuple{4, Int64}
    for x in blocks
        b = _update_bounds(b[1], b[2], b[3], b[4], x.row, x.row2, x.col, x.col2)
    end
    return b
end

"First and last row and column of a figure or a nested grid."
function _grid_bounds(g)::NTuple{4, Int64}
    b = g.layout.kept
    b = _bounds_with(b, g.axes)
    b = _bounds_with(b, g.axes3)
    b = _bounds_with(b, g.polars)
    b = _bounds_with(b, g.widgets)
    b = _bounds_with(b, g.colorbars)
    b = _bounds_with(b, g.legends)
    b = _bounds_with(b, g.labels)
    b = _bounds_with(b, g.boxes)
    b = _bounds_with(b, _nested(g))
    rmin, rmax, cmin, cmax = b
    rmin > rmax && (rmin = Int64(1); rmax = Int64(1))
    cmin > cmax && (cmin = Int64(1); cmax = Int64(1))
    return rmin, rmax, cmin, cmax
end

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
