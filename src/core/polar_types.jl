# PolarAxis: an axis with an angle and a radius. Attributes and defaults follow Makie
# v0.24.17 (src/makielayout/types.jl). License: MIT (see VENDORED.md).

"""
    PolarAxis(fig[row, col]; title = "", rlimits = (:origin, nothing), thetalimits = (0, 2pi), ...)

An axis for data given as angle (in radians) and radius: `lines!(ax, angles, radii)`.
Every attribute of Makie's `PolarAxis` is accepted and can be read or set later as a property.
"""
mutable struct PolarAxis
    row::Int64
    col::Int64
    row2::Int64
    col2::Int64
    attrs::PolarAxisAttrs
    plots::Axis # holds the plots, in angle and radius
end

@inline function Base.getproperty(po::PolarAxis, s::Symbol)
    hasfield(PolarAxis, s) && return getfield(po, s)
    s === :legends && return getfield(getfield(po, :plots), :legends)
    return getproperty(getfield(po, :attrs), s)
end
@inline function Base.setproperty!(po::PolarAxis, s::Symbol, v)
    hasfield(PolarAxis, s) && return setfield!(po, s, convert(fieldtype(PolarAxis, s), v))
    _setattrs!(getfield(po, :attrs), NamedTuple{(s,)}((v,)))
    return v
end

function _build_polar(th::Theme; kwargs...)
    attrs = _polar_attrs(th)
    _setattrs!(attrs, values(kwargs))
    return PolarAxis(Int64(1), Int64(1), Int64(1), Int64(1), attrs, _build_axis(th))
end
PolarAxis(; kwargs...) = _build_polar(current_theme(); kwargs...)
