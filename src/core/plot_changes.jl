# Setting the attributes of a plot that is already made: `p.color = :red`, `p[2] = y`.
# Values are read the same way as the keyword arguments of the plot functions.

_as_field(::Type{F}, v::F) where {F} = v
_as_field(::Type{F}, v) where {F} = convert(F, v)
_as_field(::Type{RGBA4}, v::RGBA4) = v
_as_field(::Type{RGBA4}, v) = _color(v)
_as_field(::Type{Vector{Float64}}, v::Vector{Float64}) = v
_as_field(::Type{Vector{Float64}}, v::AbstractVector{<:Real}) = _f64vec(v)
_as_field(::Type{String}, v::String) = v
_as_field(::Type{String}, v) = _text_string(v)
_as_field(::Type{Vector{String}}, v::Vector{String}) = v
_as_field(::Type{Vector{String}}, v::_AnyText) = String[_text_string(v)]
_as_field(::Type{Vector{String}}, v::AbstractVector) = String[_text_string(s) for s in v]
_as_field(::Type{DashSpec}, v) = attr_convert(Val{:Dash}(), v)
_as_field(::Type{ColormapSpec}, v) = to_colormap_spec(v)
_as_field(::Type{Int64}, v::Symbol) = attr_convert(Val{:Count2}(), v)

@inline function _change!(p::T, ::Val{S}, v) where {T <: AnyPlot, S}
    hasfield(T, S) && return setfield!(p, S, _as_field(fieldtype(T, S), v))
    hasfield(PlotStyle, S) || error("this cannot be changed after the plot is made")
    return setfield!(getfield(p, :style), S, _as_field(fieldtype(PlotStyle, S), v))
end
_change!(p::AnyPlot, ::Val{:visible}, v) = _set_visible!(getfield(p, :style), v)

"One value for the whole plot, or a list with one for each element."
@inline function _change_each!(p, one::Symbol, each::Symbol, v)
    if v isa AbstractVector
        setfield!(p, each, _f64vec(v))
        isempty(v) || setfield!(p, one, Float64(v[1]))
    else
        setfield!(p, one, Float64(v))
        setfield!(p, each, Float64[])
    end
    return v
end
@inline _change!(p::T, ::Val{:linewidth}, v) where {T <: AnyPlot} =
    hasfield(T, :linewidths) ? _change_each!(p, :linewidth, :linewidths, v) : setfield!(p, :linewidth, Float64(v))
@inline function _change!(p::T, ::Val{:strokecolor}, v) where {T <: AnyPlot}
    hasfield(T, :strokecolor) || error("this plot has no outline")
    st = getfield(p, :style)
    c, st.outlines = _part_colors(nothing, :Scatter, :strokecolor, st, v, getfield(p, :strokecolor))
    return setfield!(p, :strokecolor, c)
end
@inline function _change!(p::T, ::Val{:strokewidth}, v) where {T <: AnyPlot}
    hasfield(T, :strokewidth) || error("this plot has no outline")
    getfield(p, :style).outline_widths = v isa AbstractVector ? _f64vec(v) : Float64[]
    return setfield!(p, :strokewidth, v isa AbstractVector ? Float64(v[1]) : Float64(v))
end
@inline _change!(p::T, ::Val{:rotation}, v) where {T <: AnyPlot} =
    hasfield(T, :rotations) ? _change_each!(p, :rotation, :rotations, v) : setfield!(p, :rotation, Float64(v))
_change!(p::TextPlot, ::Val{:fontsize}, v) = _change_each!(p, :fontsize, :fontsizes, v)
_change!(p::TextPlot, ::Val{:text}, v) = setfield!(p, :texts, _as_field(Vector{String}, v))
function _change!(p::ScatterPlot, ::Val{:markersize}, v)
    a = v isa Tuple || (v isa AbstractVector && eltype(v) <: Tuple) ? v : v isa AbstractVector ? _f64vec(v) : Float64(v)
    one, each, tall = _sizes_of(a)
    setfield!(p, :markersize, one)
    setfield!(p, :markersizes, each)
    setfield!(p, :sizes_y, tall)
    return v
end
_sizes_of(v::Float64) = (v, Float64[], Float64[])
_sizes_of(v::Vector{Float64}) = (isempty(v) ? 0.0 : v[1], v, Float64[])
_sizes_of(v::Union{Tuple, AbstractVector}) = _marker_sizes(nothing, :Scatter, v)
_change!(p::ScatterPlot, ::Val{:marker}, v::Int64) = setfield!(p, :marker, v)
function _change!(p::ScatterPlot, ::Val{:marker}, v)
    m = attr_convert(Val{:Marker}(), _first_marker(v))
    setfield!(p, :marker, m.code)
    setfield!(p, :marker_char, m.char)
    setfield!(p, :markers, v isa AbstractVector ? _marker_list(v) : _has_shape(m) ? MarkerSpec[m] : MarkerSpec[])
    return v
end
@inline function _change!(p::T, ::Val{:linestyle}, v) where {T <: AnyPlot}
    v isa Int64 && return setfield!(p, :linestyle, v)
    d = attr_convert(Val{:Dash}(), v)
    hasfield(T, :linestyle) || return setfield!(p, :dash, d)
    setfield!(p, :linestyle, d.code)
    setfield!(p, :dash_pattern, d.pattern)
    return v
end

# ── Colors ───────────────────────────────────────────────────────────────────
@inline function _change!(p::T, ::Val{:color}, v) where {T <: AnyPlot}
    st = getfield(p, :style)
    if v isa FillPattern
        st.patterns = FillPattern[v]
        return v
    end
    empty!(st.patterns)
    if v isa AbstractVector
        hasfield(T, :colors) || error("this plot has one color")
        st.numbers = Float64[]
        lo, hi = st.given
        st.cmap = _color_map(st.cmap; lo, hi)
        one, each = _plot_colors!(nothing, :Lines, false, st, v)
        setfield!(p, :color, one)
        setfield!(p, :colors, p isa SegmentsPlot ? _per_segment(each, Int64(length(p.x))) : each)
    else
        st.numbers = Float64[]
        c = v isa Real ? _number_color!(st, Float64(v)) : _faded(_color(v), st.cmap.alpha)
        hasfield(T, :colors) && setfield!(p, :colors, RGBA4[])
        setfield!(p, :color, c)
    end
    return v
end
_color_map(
    m::ColorMap; spec::ColormapSpec = m.spec, lo::Float64 = m.lo, hi::Float64 = m.hi, scale::ScaleSpec = m.scale,
    lowclip::RGBA4 = m.lowclip, highclip::RGBA4 = m.highclip, has_lowclip::Bool = m.has_lowclip,
    has_highclip::Bool = m.has_highclip, nan_color::RGBA4 = m.nan_color, alpha::Float64 = m.alpha,
) = ColorMap(spec, lo, hi, scale, lowclip, highclip, has_lowclip, has_highclip, nan_color, alpha)
"Give the numbers of a plot their colors again, after its colormap changed."
@inline function _recolor!(p::T, m::ColorMap) where {T}
    st = getfield(p, :style)
    st.cmap = m
    if hasfield(T, :colormap)
        setfield!(p, :colormap, m.spec)
        setfield!(p, :colorrange_min, m.lo)
        setfield!(p, :colorrange_max, m.hi)
    end
    if hasfield(T, :colors) && !isempty(st.numbers)
        numbers = st.numbers
        _, each = _plot_colors!(nothing, :Lines, false, st, numbers)
        setfield!(p, :colors, p isa SegmentsPlot ? _per_segment(each, Int64(length(p.x))) : each)
    end
    return nothing
end
@inline _own_range(p::T) where {T} = hasfield(T, :colorrange_min) ?
    _color_map(getfield(p, :style).cmap; lo = getfield(p, :colorrange_min), hi = getfield(p, :colorrange_max)) :
    getfield(p, :style).cmap
const _MapSetting = Union{
    Val{:colormap}, Val{:colorrange}, Val{:colorscale}, Val{:lowclip}, Val{:highclip}, Val{:nan_color},
}
_new_map(m::ColorMap, ::Val{:colormap}, v)::ColorMap = _color_map(m; spec = to_colormap_spec(v))
_new_map(m::ColorMap, ::Val{:colorrange}, v)::ColorMap = ((lo, hi) = _colorrange(v); _color_map(m; lo, hi))
_new_map(m::ColorMap, ::Val{:colorscale}, v)::ColorMap = _color_map(m; scale = _scale_code(v))
_new_map(m::ColorMap, ::Val{:lowclip}, v)::ColorMap = _color_map(m; lowclip = _color(v), has_lowclip = true)
_new_map(m::ColorMap, ::Val{:highclip}, v)::ColorMap = _color_map(m; highclip = _color(v), has_highclip = true)
_new_map(m::ColorMap, ::Val{:nan_color}, v)::ColorMap = _color_map(m; nan_color = _color(v))
@inline function _change!(p::AnyPlot, s::_MapSetting, v)
    m = _new_map(_own_range(p), s, v)
    s isa Val{:colorrange} && (getfield(p, :style).given = (m.lo, m.hi))
    _recolor!(p, m)
    return v
end
@inline function _change!(p::T, ::Val{:alpha}, v) where {T <: AnyPlot}
    old = getfield(p, :style).cmap.alpha
    if hasfield(T, :color) && old > 0.0
        setfield!(p, :color, _faded(getfield(p, :color), Float64(v) / old))
        hasfield(T, :colors) && isempty(getfield(p, :style).numbers) &&
            setfield!(p, :colors, RGBA4[_faded(c, Float64(v) / old) for c in getfield(p, :colors)])
    end
    _recolor!(p, _color_map(_own_range(p); alpha = Float64(v)))
    return v
end

# ── Data ─────────────────────────────────────────────────────────────────────
"Names of the arguments a plot was made with."
_argument_fields(::Type) = (:x, :y)
_argument_fields(::Type{BandPlot}) = (:x, :ylow, :yhigh)
_argument_fields(::Type{HVLines}) = (:values,)
_argument_fields(::Type{HVSpan}) = (:los, :his)
_argument_fields(::Type{ABLines}) = (:intercepts, :slopes)
_argument_fields(::Type{HeatmapPlot}) = (:xs, :ys, :values)
"`p[2] = y` changes the second argument of a plot; `p[1] = points` changes both."
@inline function Base.setindex!(p::T, v, i::Integer) where {T <: AnyPlot}
    names = _argument_fields(T)
    if v isa AbstractVector{<:_P2} && names == (:x, :y)
        setfield!(p, :x, _xs(v))
        setfield!(p, :y, _ys(v))
        return _moved_data!(p)
    end
    data = v isa Real ? Float64[Float64(v)] : v isa AbstractMatrix ? _flat(v) : _f64vec(v)
    i == 1 && length(names) >= 1 ? setfield!(p, names[v isa AbstractMatrix ? end : 1], data) :
        i == 2 && length(names) >= 2 ? setfield!(p, names[2], data) :
        i == 3 && length(names) >= 3 ? setfield!(p, names[3], data) : error("this plot has no such argument")
    return _moved_data!(p)
end
@inline Base.getindex(p::T, i::Integer) where {T <: AnyPlot} = getfield(p, _argument_fields(T)[i])

# ── Meshes: one color per corner ─────────────────────────────────────────────
const _AnyMesh = Union{MeshPlot, MeshBuffer3D}
_mesh_colors(p::MeshPlot) = (getfield(p, :vr), getfield(p, :vg), getfield(p, :vb), getfield(p, :va))
_mesh_colors(p::MeshBuffer3D) = (getfield(p, :r), getfield(p, :g), getfield(p, :b), getfield(p, :a))
"Colors for the corners; a plot of many shapes has fewer colors than corners."
function _paint_corners!(p::_AnyMesh, cols::Vector{RGBA4})
    r, g, b, a = _mesh_colors(p)
    n, k = length(r), length(cols)
    k > 0 && n % k == 0 || error("this mesh needs one color per corner")
    each = n ÷ k
    for i in 1:n
        c = cols[(i - 1) ÷ each + 1]
        r[i], g[i], b[i], a[i] = c[1], c[2], c[3], c[4]
    end
    return nothing
end
function _recolor_mesh!(p::_AnyMesh, m::ColorMap)
    st = getfield(p, :style)
    st.cmap = m
    isempty(st.numbers) || _paint_corners!(p, RGBA4[map_color(m, x) for x in st.numbers])
    return nothing
end
function _paint!(p::_AnyMesh, v)
    st = getfield(p, :style)
    st.numbers = Float64[]
    _paint_corners!(p, RGBA4[_faded(_color(v), st.cmap.alpha)])
    return v
end
function _paint!(p::_AnyMesh, v::AbstractVecOrMat)
    st = getfield(p, :style)
    st.numbers = Float64[]
    lo, hi = st.given
    st.cmap = _color_map(st.cmap; lo, hi)
    _, cols = _plot_colors!(nothing, :Mesh, false, st, _flat_colors(v))
    _paint_corners!(p, cols)
    return v
end
_change!(p::MeshPlot, ::Val{:color}, v) = _paint!(p, v)
function _mesh_change!(p::_AnyMesh, s::_MapSetting, v)
    st = getfield(p, :style)
    m = _new_map(st.cmap, s, v)
    s isa Val{:colorrange} && (st.given = (m.lo, m.hi))
    _recolor_mesh!(p, m)
    return v
end
function _mesh_change!(p::_AnyMesh, ::Val{:alpha}, v)
    m = getfield(p, :style).cmap
    a = _mesh_colors(p)[4]
    m.alpha > 0.0 && (a .*= Float64(v) / m.alpha)
    getfield(p, :style).cmap = _color_map(m; alpha = Float64(v))
    p isa MeshBuffer3D && v < 1 && setfield!(p, :transparency, true)
    return v
end
_change!(p::MeshPlot, s::_MapSetting, v) = _mesh_change!(p, s, v)
_change!(p::MeshPlot, s::Val{:alpha}, v) = _mesh_change!(p, s, v)

# ── Lines with markers ───────────────────────────────────────────────────────
@inline _marker_only(s::Symbol)::Bool = s === :marker || s === :markersize || s === :markercolor ||
    s === :strokecolor || s === :strokewidth || s === :rotation
@inline _for_both(s::Symbol)::Bool = s === :color || s === :colormap || s === :colorrange || s === :colorscale ||
    s === :alpha || s === :lowclip || s === :highclip || s === :nan_color
@inline function Base.setproperty!(p::LinesPlot, s::Symbol, v)
    points = getfield(p, :points)
    if _marker_only(s)
        isempty(points) && error("these lines have no markers")
        return _change!(points[1], Val{s === :markercolor ? :color : s}(), v)
    end
    if _for_both(s) && !isempty(points)
        q = points[1]
        old = getfield(p, :style).cmap
        follows = getfield(q, :color) == getfield(p, :color) && getfield(q, :colors) == getfield(p, :colors)
        _change!(p, Val{s}(), v)
        if follows || s !== :color
            getfield(q, :style) === getfield(p, :style) && (getfield(q, :style).cmap = old) # not twice
            _change!(q, Val{s}(), v)
        end
        return v
    end
    return _change!(p, Val{s}(), v)
end
@inline function Base.getproperty(p::LinesPlot, s::Symbol)
    hasfield(LinesPlot, s) && return getfield(p, s)
    _marker_only(s) && return getfield(getfield(p, :points)[1], s === :markercolor ? :color : s)
    return getfield(getfield(p, :style), s)
end
"New data also moves the markers."
_moved_data!(p) = p
function _moved_data!(p::LinesPlot)
    for q in getfield(p, :points)
        setfield!(q, :x, getfield(p, :x))
        setfield!(q, :y, getfield(p, :y))
    end
    return p
end
