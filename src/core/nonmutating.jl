# Non-mutating Makie plot constructors:
#   fig, ax, plt = lines(x, y; figure = (...), axis = (...), kwargs...)
#   ax, plt = lines(fig[1, 2], x, y; axis = (...), kwargs...)
#
# Returns `FigureAxisPlot` / `AxisPlot` matching Makie / CairoMakie destructuring
# and display semantics.

const _NONMUTATING_PLOTS = (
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
)

function _build_nonmutating_axis(gp::GridPosition, default_axis, axis::NamedTuple)
    if haskey(axis, :type)
        atype = axis.type
        stripped = NamedTuple{filter(k -> k !== :type, keys(axis))}(axis)
        return atype(gp; stripped...)
    end
    return default_axis(gp; axis...)
end

const _AXIS3_DEFAULT_PLOTS = (:surface, :wireframe)

for (fn, fn!) in _NONMUTATING_PLOTS
    default_ax = fn in _AXIS3_DEFAULT_PLOTS ? Axis3 : Axis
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
    end
end
