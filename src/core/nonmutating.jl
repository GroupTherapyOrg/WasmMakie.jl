# Non-mutating Makie plot constructors:
#   fig, ax, plt = lines(x, y; figure = (...), axis = (...), kwargs...)
#   ax, plt = lines(fig[1, 2], x, y; axis = (...), kwargs...)
#
# Returns `FigureAxisPlot` / `AxisPlot` matching Makie / CairoMakie destructuring
# and display semantics.

const _NONMUTATING_PLOTS = (
    (:plot, :plot!),
    (:lines, :lines!),
    (:scatter, :scatter!),
    (:scatterlines, :scatterlines!),
    (:barplot, :barplot!),
    (:stairs, :stairs!),
    (:stem, :stem!),
    (:band, :band!),
    (:hlines, :hlines!),
    (:vlines, :vlines!),
    (:ablines, :ablines!),
    (:hspan, :hspan!),
    (:vspan, :vspan!),
    (:linesegments, :linesegments!),
    (:poly, :poly!),
    (:mesh, :mesh!),
    (:surface, :surface!),
    (:wireframe, :wireframe!),
    (:meshscatter, :meshscatter!),
    (:heatmap, :heatmap!),
    (:image, :image!),
    (:contour, :contour!),
    (:contourf, :contourf!),
    (:hist, :hist!),
    (:density, :density!),
    (:boxplot, :boxplot!),
    (:violin, :violin!),
    (:errorbars, :errorbars!),
    (:rangebars, :rangebars!),
    (:arrows, :arrows!),
    (:arrows2d, :arrows2d!),
    (:text, :text!),
    (:bracket, :bracket!),
    (:spy, :spy!),
    (:ecdfplot, :ecdfplot!),
    (:series, :series!),
    (:crossbar, :crossbar!),
    (:waterfall, :waterfall!),
    (:pie, :pie!),
    (:stephist, :stephist!),
    (:qqplot, :qqplot!),
    (:qqnorm, :qqnorm!),
    (:fill_between, :fill_between!),
    (:arc, :arc!),
    (:streamplot, :streamplot!),
    (:hexbin, :hexbin!),
    (:dendrogram, :dendrogram!),
    (:timeseries, :timeseries!),
    (:rainclouds, :rainclouds!),
    (:tricontour, :tricontour!),
    (:tricontourf, :tricontourf!),
    (:triplot, :triplot!),
    (:voronoiplot, :voronoiplot!),
    (:textlabel, :textlabel!),
    (:tooltip, :tooltip!),
    (:annotation, :annotation!),
    (:pathtext, :pathtext!),
    (:arrows3d, :arrows3d!),
    (:voxels, :voxels!),
    (:volumeslices, :volumeslices!),
    (:contour3d, :contour3d!),
    (:datashader, :datashader!),
    (:plotlist, :plotlist!),
)

function _build_nonmutating_axis(gp::GridPosition, default_axis, axis::NamedTuple)
    if haskey(axis, :type)
        atype = axis.type
        stripped = NamedTuple{filter(k -> k !== :type, keys(axis))}(axis)
        return atype(gp; stripped...)
    end
    return default_axis(gp; axis...)
end

const _AXIS3_DEFAULT_PLOTS =
    (:surface, :wireframe, :meshscatter, :arrows3d, :voxels, :volumeslices, :contour3d)
# Lines and points with three coordinates get a 3D axis.
_wants3d(args...) = false
_wants3d(::AbstractVector{<:_P3}, args...) = true
_wants3d(::AbstractVector, ::AbstractVector, ::AbstractVector) = true
_wants3d(::AbstractVector{<:_P3}, ::AbstractVector, ::AbstractVector) = true
_axis_for(D, ::Val{false}, args...) = D
_axis_for(D, ::Val{true}, args...) = _wants3d(args...) ? Axis3 : D

for (fn, fn!) in _NONMUTATING_PLOTS
    default_ax = fn in _AXIS3_DEFAULT_PLOTS ? :Axis3 :
        :(_axis_for(Axis, Val($(fn in (:lines, :scatter, :plot))), args...))
    @eval begin
        @inline function $fn(
            gp::GridPosition,
            args::Vararg{Any, N};
            axis::NamedTuple = NamedTuple(),
            kwargs...,
        ) where {N}
            ax = _build_nonmutating_axis(gp, $default_ax, axis)
            plt = $fn!(ax, args...; kwargs...)
            return AxisPlot(ax, plt)
        end
        @inline function $fn(
            args::Vararg{Any, N};
            figure::NamedTuple = NamedTuple(),
            axis::NamedTuple = NamedTuple(),
            kwargs...,
        ) where {N}
            fig = Figure(; figure...)
            ax = _build_nonmutating_axis(fig[1, 1], $default_ax, axis)
            plt = $fn!(ax, args...; kwargs...)
            return FigureAxisPlot(fig, ax, plt)
        end
        # Without an axis, plot into the newest one as Makie does.
        @inline function $fn!(args::Vararg{Any, N}; kwargs...) where {N}
            ax = current_axis()
            (ax === nothing || N == 0 || args[1] isa Union{Axis, Axis3, PolarAxis}) &&
                throw(MethodError($fn!, args))
            return $fn!(ax, args...; kwargs...)
        end
    end
end
