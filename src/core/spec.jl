# Figures as values: `S.GridLayout([S.Axis(plots = [S.Scatter(x, y)])])`
# (Makie v0.24.17 src/specapi.jl). License: MIT (see VENDORED.md).
#
# Upstream a changed description updates the figure in place. Here a figure is made again for
# every change anyway, so a description only has to be turned into a figure.

"A plot that is not made yet: `S.Scatter(x, y; color = :red)`."
struct PlotSpec{S, A <: Tuple, K <: NamedTuple}
    args::A
    kwargs::K
end
"An `Axis`, `Colorbar`, `Legend` or other block that is not made yet: `S.Axis(plots = [...])`."
struct BlockSpec{S, A <: Tuple, K <: NamedTuple, P}
    args::A
    kwargs::K
    plots::P
    made::Vector{Axis} # the axis, once there is one, for `xaxislinks`
    after::Vector{Any}
end
"A grid of blocks that is not made yet: `S.GridLayout([a b; c d])`."
struct GridLayoutSpec{C, K <: NamedTuple}
    content::C # pairs of a position and a block
    kwargs::K
end
struct SpecMaker{S} end
struct _SpecApi end
"""
    import WasmMakie.SpecApi as S

Describes figures without making them. In WebAssembly use tuples for blocks and plots of
different kinds: `S.GridLayout(((1, 1) => S.Axis(...), (1, 2) => S.Colorbar(...)))`.
"""
const SpecApi = _SpecApi()
@inline Base.getproperty(::_SpecApi, s::Symbol) = SpecMaker{s}()

const _SPEC_PLOTS = (
    Lines = :lines!, Scatter = :scatter!, ScatterLines = :scatterlines!, BarPlot = :barplot!, Stairs = :stairs!,
    Stem = :stem!, Band = :band!, HLines = :hlines!, VLines = :vlines!, ABLines = :ablines!, HSpan = :hspan!,
    VSpan = :vspan!, LineSegments = :linesegments!, Poly = :poly!, Mesh = :mesh!, Surface = :surface!,
    Wireframe = :wireframe!, MeshScatter = :meshscatter!, Heatmap = :heatmap!, Image = :image!, Contour = :contour!,
    Contourf = :contourf!, Hist = :hist!, Density = :density!, BoxPlot = :boxplot!, Violin = :violin!,
    Errorbars = :errorbars!, Rangebars = :rangebars!, Arrows2D = :arrows2d!, Text = :text!, Bracket = :bracket!,
    Spy = :spy!, ECDFPlot = :ecdfplot!, Series = :series!, CrossBar = :crossbar!, Waterfall = :waterfall!, Pie = :pie!,
    StepHist = :stephist!, QQPlot = :qqplot!, QQNorm = :qqnorm!, Arc = :arc!, StreamPlot = :streamplot!,
    Hexbin = :hexbin!, Dendrogram = :dendrogram!, TimeSeries = :timeseries!, RainClouds = :rainclouds!,
    Tricontour = :tricontour!, Tricontourf = :tricontourf!, Triplot = :triplot!, Voronoiplot = :voronoiplot!,
    TextLabel = :textlabel!, Tooltip = :tooltip!, Annotation = :annotation!, PathText = :pathtext!, Arrows3D = :arrows3d!,
    Voxels = :voxels!, VolumeSlices = :volumeslices!, Contour3d = :contour3d!, DataShader = :datashader!, Plot = :plot!,
)
for (name, f!) in pairs(_SPEC_PLOTS)
    low = Symbol(chop(string(f!))) # `S.lines` works too
    for s in (name, low)
        @eval @inline (::SpecMaker{$(QuoteNode(s))})(args::Vararg{Any, N}; kwargs...) where {N} =
            (k = values(kwargs); PlotSpec{$(QuoteNode(name)), typeof(args), typeof(k)}(args, k))
    end
    @eval @inline _add_plot!(ax, p::PlotSpec{$(QuoteNode(name))}) = $f!(ax, getfield(p, :args)...; getfield(p, :kwargs)...)
end
const _SPEC_BLOCKS = (
    :Axis, :Axis3, :PolarAxis, :LScene, :Colorbar, :Legend, :Label, :Box, :Slider, :IntervalSlider, :SliderGrid, :Toggle,
    :Button, :Checkbox, :Menu, :Textbox,
)
for s in _SPEC_BLOCKS
    @eval @inline function (::SpecMaker{$(QuoteNode(s))})(args::Vararg{Any, N}; plots = (), kwargs...) where {N}
        k = values(kwargs)
        return BlockSpec{$(QuoteNode(s)), typeof(args), typeof(k), typeof(plots)}(args, k, plots, Axis[], Any[])
    end
    s in (:Colorbar, :Legend) || @eval @inline _make_block(gp, b::BlockSpec{$(QuoteNode(s))}) =
        (x = $s(gp, getfield(b, :args)...; getfield(b, :kwargs)...); _add_plots!(x, getfield(b, :plots)); x)
end
(::SpecMaker{S})(args...; kwargs...) where {S} = error("there is no plot or block with the name ", S)
PlotSpec(s::Symbol, args...; kwargs...) = SpecMaker{s}()(args...; kwargs...)
BlockSpec(s::Symbol, args...; kwargs...) = SpecMaker{s}()(args...; kwargs...)
"`block.then() do axis ... end` runs once the block is made."
@inline Base.getproperty(b::BlockSpec, s::Symbol) = _spec_property(b, Val{s}())
_spec_property(b::BlockSpec, ::Val{:then}) = f -> push!(getfield(b, :after), f)
@inline _spec_property(b::BlockSpec, ::Val{S}) where {S} = hasfield(BlockSpec, S) ? getfield(b, S) : getfield(getfield(b, :kwargs), S)

_add_plots!(ax, ::Tuple{}) = nothing
_add_plots!(ax, t::Tuple) = (_add_plot!(ax, t[1]); _add_plots!(ax, Base.tail(t)))
_add_plots!(ax, v::AbstractVector) = (for p in v; _add_plot!(ax, p); end; nothing)
_add_plots!(ax, p::PlotSpec) = (_add_plot!(ax, p); nothing)

# A colorbar or legend needs a plot to look at. It gets one that is never shown.
_shown_plot(gp, p::PlotSpec) = _add_plot!(_build_axis(_parent_theme(gp)), p)
_shown_plot(gp, x) = x
_make_block(gp, b::BlockSpec{:Colorbar, Tuple{}}) = Colorbar(gp; getfield(b, :kwargs)...)
_make_block(gp, b::BlockSpec{:Colorbar}) = Colorbar(gp, _shown_plot(gp, getfield(b, :args)[1]); getfield(b, :kwargs)...)
_make_block(gp, b::BlockSpec{:Legend}) =
    Legend(gp, map(x -> _legend_part(gp, x), getfield(b, :args))...; getfield(b, :kwargs)...)
_legend_part(gp, x::PlotSpec) = _shown_plot(gp, x)
_legend_part(gp, x::Tuple) = map(y -> _legend_part(gp, y), x)
_legend_part(gp, x::AbstractVector{<:AbstractString}) = x
_legend_part(gp, x::AbstractVector) = [_legend_part(gp, y) for y in x]
_legend_part(gp, x) = x

@inline (::SpecMaker{:GridLayout})(content; kwargs...) = GridLayoutSpec(_grid_content(content), values(kwargs))
@inline (::SpecMaker{:GridLayout})(first, more::Vararg{Any, N}; kwargs...) where {N} =
    GridLayoutSpec(_grid_content((first, more...)), values(kwargs))
_grid_content(b::Union{BlockSpec, GridLayoutSpec}) = ((1, 1) => b,)
_grid_content(p::Pair) = (p,)
_grid_content(v::AbstractVector{<:Pair}) = v
_grid_content(v::AbstractVector) = eltype(v) <: Pair || (!isempty(v) && first(v) isa Pair) ? v : [(i, 1) => v[i] for i in eachindex(v)]
_grid_content(m::AbstractMatrix) = [(i, j) => m[i, j] for j in axes(m, 2) for i in axes(m, 1)]
_grid_content(t::Tuple) = _rows(t, 1)
_rows(::Tuple{}, i::Int) = ()
_rows(t::Tuple, i::Int) = ((t[1] isa Pair ? t[1] : (i, 1) => t[1]), _rows(Base.tail(t), i + 1)...)

"Fill a figure or a grid with the described blocks."
function _fill_grid!(g, s::GridLayoutSpec, outer::Bool = true)
    k = s.kwargs
    outer && (colgap!(g, 16); rowgap!(g, 16)) # as in Makie; grids inside keep the gaps of the theme
    _spec_sizes!(colsize!, g, get(k, :colsizes, nothing))
    _spec_sizes!(rowsize!, g, get(k, :rowsizes, nothing))
    _spec_sizes!(colgap!, g, get(k, :colgaps, nothing))
    _spec_sizes!(rowgap!, g, get(k, :rowgaps, nothing))
    _fill_cells!(g, s.content)
    _spec_links!(linkxaxes!, get(k, :xaxislinks, nothing))
    _spec_links!(linkyaxes!, get(k, :yaxislinks, nothing))
    return nothing
end
_spec_sizes!(f::F, g, ::Nothing) where {F} = nothing
_spec_sizes!(f::F, g, x::Union{Real, SizeSpec}) where {F} = f === colgap! || f === rowgap! ? (f(g, x); nothing) : (f(g, 1, x); nothing)
_spec_sizes!(f::F, g, v::AbstractVector) where {F} = (for i in eachindex(v); f(g, i, v[i]); end; nothing)
_spec_sizes!(f::F, g, t::Tuple) where {F} = _spec_sizes!(f, g, t, 1)
_spec_sizes!(f::F, g, ::Tuple{}, i::Int) where {F} = nothing
_spec_sizes!(f::F, g, t::Tuple, i::Int) where {F} = (f(g, i, t[1]); _spec_sizes!(f, g, Base.tail(t), i + 1))
_fill_cells!(g, ::Tuple{}) = nothing
_fill_cells!(g, t::Tuple) = (_fill_cell!(g, t[1]); _fill_cells!(g, Base.tail(t)))
_fill_cells!(g, v::AbstractVector) = (for p in v; _fill_cell!(g, p); end; nothing)
_fill_cell!(g, p::Pair) = (_make!(g[p.first...], p.second); nothing)
function _make!(gp::GridPosition, b::BlockSpec)
    x = _make_block(gp, b)
    x isa Axis && push!(getfield(b, :made), x)
    _run_after(getfield(b, :after), x)
    return x
end
@noinline _run_after(fs::Vector{Any}, x) = (for f in fs; f(x); end; nothing)
WasmTarget.@wasm_overlay @noinline _run_after(fs::Vector{Any}, x) = nothing
function _make!(gp::GridPosition, s::GridLayoutSpec, outer::Bool = false)
    k = s.kwargs
    own = Base.structdiff(k, NamedTuple{(:colsizes, :rowsizes, :colgaps, :rowgaps, :xaxislinks, :yaxislinks)})
    g = GridLayout(gp; own...)
    _fill_grid!(g, s, outer)
    return g
end
_spec_links!(f::F, ::Nothing) where {F} = nothing
_spec_links!(f::F, v::Union{AbstractVector, Tuple}) where {F} = if first(v) isa BlockSpec
    axes = Axis[]
    for b in v, a in getfield(b, :made)
        push!(axes, a)
    end
    f(axes...)
    nothing
else
    for group in v
        _spec_links!(f, group)
    end
end

"""
    plot(spec; figure = (;))
    plot(fig[1, 2], spec)

Makes the figure that a [`SpecApi`](@ref) grid or block describes.
"""
plot(s::Union{GridLayoutSpec, BlockSpec}; figure::NamedTuple = NamedTuple()) =
    (f = Figure(; figure...); plot!(f, s); FigureAxisPlot(f, nothing, s))
plot(gp::GridPosition, s::BlockSpec) = _make!(gp, s)
plot(gp::GridPosition, s::GridLayoutSpec) = _make!(gp, s, true)
plot!(f::Figure, s::GridLayoutSpec) = (_fill_grid!(f, s); f)
plot!(f::Figure, s::BlockSpec) = (_make!(f[1, 1], s); f)
"`plotlist!(ax, [S.Lines(...), S.Scatter(...)])` adds several described plots."
plotlist!(ax::Union{Axis, Axis3, PolarAxis}, specs::Union{AbstractVector, Tuple}) = _add_plots!(ax, specs)
plot!(ax::Union{Axis, Axis3, PolarAxis}, p::PlotSpec) = _add_plot!(ax, p)
plot!(ax::Union{Axis, Axis3, PolarAxis}, specs::AbstractVector{<:PlotSpec}) = _add_plots!(ax, specs)
plot!(ax::Union{Axis, Axis3, PolarAxis}, specs::Tuple{Vararg{PlotSpec}}) = _add_plots!(ax, specs)

export plotlist, plotlist!, PlotSpec, SpecApi

# ── Changing a plot or block after it is made ────────────────────────────────
"`update!(plot; color = :red, linewidth = 3)` sets several attributes of a plot or block at once."
update!(p; kwargs...) = (_update_all!(p, values(kwargs)); nothing)
@inline _update_all!(p, ::NamedTuple{()}) = nothing
@inline function _update_all!(p, nt::NamedTuple{K}) where {K}
    _update_one!(p, Val{K[1]}(), nt[1])
    return _update_all!(p, Base.tail(nt))
end
_update_one!(p, ::Val{S}, v) where {S} = setproperty!(p, S === :arg1 ? :x : S === :arg2 ? :y : S, v)
"The old name of `arrows`."
const quiver = arrows
const quiver! = arrows!
const LegendElement = LegendElem
