# Attributes every plot shares (Makie's `mixin_generic_plot_attributes` and
# `mixin_colormap_attributes`), theme overrides for plots, and palette cycling.

"How numbers become colors: `colormap`, `colorrange`, `colorscale` and clip colors."
struct ColorMap
    spec::ColormapSpec
    lo::Float64 # NaN = automatic
    hi::Float64
    scale::ScaleSpec
    lowclip::RGBA4
    highclip::RGBA4
    has_lowclip::Bool
    has_highclip::Bool
    nan_color::RGBA4
    alpha::Float64
    values::Vector{Float64} # the different values, for a `Categorical` colormap
end
ColorMap(a, b, c, d, e, f, g, h, i, j) = ColorMap(a, b, c, d, e, f, g, h, i, j, Float64[])
"Different values in ascending order, without NaN."
function _distinct(vals::Vector{Float64}, lo::Float64, hi::Float64)::Vector{Float64}
    out = Float64[]
    for x in vals
        isnan(x) && continue
        v = min(max(x, lo), hi)
        i = 1
        while i <= length(out) && out[i] < v
            i += 1
        end
        i <= length(out) && out[i] == v || insert!(out, i, v)
    end
    return out
end

"How a plot was moved after it was made, see `moves.jl`."
struct Movement
    t::NTuple{3, Float64} # translation
    s::NTuple{3, Float64} # scale
    q::NTuple{4, Float64} # rotation, as a quaternion
    o::NTuple{3, Float64} # origin of scale and rotation
end
const UNMOVED = Movement((0.0, 0.0, 0.0), (1.0, 1.0, 1.0), (0.0, 0.0, 0.0, 1.0), (0.0, 0.0, 0.0))

const LEGEND_ELEM_LINE = Int64(1)
const LEGEND_ELEM_MARKER = Int64(2)
const LEGEND_ELEM_POLY = Int64(3)
const LEGEND_ELEM_IMAGE = Int64(4)
const LEGEND_ELEM_HEATMAP = Int64(5)
const LEGEND_ELEM_MESH = Int64(6)
const LEGEND_ELEM_SURFACE = Int64(7)
const LEGEND_ELEM_MESHSCATTER = Int64(8)

"The picture or 3D shape of a legend symbol; whatever is empty or NaN follows the legend."
struct LegendShape
    grid::ColorGrid
    limits::NTuple{4, Float64} # x and y of a picture, fractions of the patch
    range::NTuple{2, Float64} # numbers that the ends of the colormap stand for
    cmap::ColormapSpec
    solid::ShapeMesh
    at::Vector{NTuple{3, Float64}} # where the shapes of a mesh scatter are
    size::Float64
end

"One symbol of a legend entry. NaN / -1 = follow the legend's attributes."
struct LegendElem
    kind::Int64
    points::Vector{NTuple{2, Float64}} # fractions of the patch, y up
    color::RGBA4 # (number, NaN, NaN, 1) = look it up in the colormap of the plot
    alpha::Float64
    linewidth::Float64
    linestyle::DashSpec
    linecap::Int64
    joinstyle::Int64
    marker::MarkerSpec
    markersize::Float64
    strokecolor::RGBA4
    strokewidth::Float64
    patterns::Vector{FillPattern} # fill of a patch, empty = `color`
    shape::Vector{LegendShape} # one entry for pictures and 3D shapes
end
"A label with its own look in legends, `label = \"a\" => (; markersize = 20)`."
struct PlotLabel
    text::String
    line::LegendElem # what to change, by kind of symbol
    marker::LegendElem
    poly::LegendElem
end

"Shared plot attributes; readable and settable on the plot (`plt.visible = false`)."
mutable struct PlotStyle
    visible::Bool
    linecap::Int64
    joinstyle::Int64
    miter_limit::Float64 # angle in radians, as in Makie
    xautolimits::Bool
    yautolimits::Bool
    cycled::NTuple{3, Int64} # palette index of color, linestyle, marker (0 = not cycled)
    cmap::ColorMap
    bounds::NTuple{4, Float64} # axis limits to use instead of the data (NaN = none)
    moved::Bool
    move::Movement
    parts::Vector{PlotStyle} # of the other plots a recipe drew with this one
    space::Int64 # what the coordinates mean, see `_space_code`
    patterns::Vector{FillPattern} # fills instead of colors, one or one per element
    labels::Vector{PlotLabel} # when the label is a list or changes the look of the symbols
    numbers::Vector{Float64} # behind the colors (empty = none)
    given::NTuple{2, Float64} # `colorrange` before the numbers were known
    outlines::Vector{RGBA4} # `strokecolor` per element (empty = the same for all)
    outline_widths::Vector{Float64}
    offsets::Vector{NTuple{2, Float64}} # `marker_offset` per marker, px, up
end

const SPACE_DATA, SPACE_PIXEL, SPACE_RELATIVE, SPACE_CLIP = Int64(0), Int64(1), Int64(2), Int64(3)
"Code of a `space`: `:data`, `:pixel` and `:relative` (0 to 1) from the lower left corner, or `:clip` (-1 to 1)."
function _space_code(s::Symbol)::Int64
    s === :data && return SPACE_DATA
    s === :pixel && return SPACE_PIXEL
    s === :relative && return SPACE_RELATIVE
    s === :clip && return SPACE_CLIP
    throw(ArgumentError("space must be :data, :pixel, :relative or :clip"))
end

const NO_BOUNDS = (NaN, NaN, NaN, NaN)
const NO_CYCLE = (Int64(0), Int64(0), Int64(0))
PlotStyle() = PlotStyle(
    true, Int64(0), Int64(0), pi / 3, true, true, NO_CYCLE,
    ColorMap(
        to_colormap_spec(:viridis), NaN, NaN, IDENTITY_SCALE, CLEAR, CLEAR, false, false, CLEAR,
        1.0,
    ),
    NO_BOUNDS, false, UNMOVED, PlotStyle[], SPACE_DATA, FillPattern[], PlotLabel[], Float64[], (NaN, NaN),
    RGBA4[], Float64[], NTuple{2, Float64}[],
)

"Color of value `v`, for resolved limits."
function map_color(m::ColorMap, v::Float64)::RGBA4
    isnan(v) && return m.nan_color
    m.has_lowclip && v < m.lo && return m.lowclip
    m.has_highclip && v > m.hi && return m.highclip
    c = if m.scale == IDENTITY_SCALE
        sample_colormap(m.spec, v, m.lo, m.hi)
    else
        clamped = min(max(v, m.lo), m.hi)
        sample_colormap(
            m.spec, _apply_scale(m.scale, clamped), _apply_scale(m.scale, m.lo),
            _apply_scale(m.scale, m.hi),
        )
    end
    return (c[1], c[2], c[3], c[4] * m.alpha)
end

"Fill automatic limits from the data."
function _with_range(m::ColorMap, vals::Vector{Float64})::ColorMap
    (isnan(m.lo) || isnan(m.hi) || m.spec.by_value) || return m
    lo = Inf
    hi = -Inf
    for v in vals
        (isfinite(v) && isfinite(_apply_scale(m.scale, v))) || continue
        lo = min(lo, v)
        hi = max(hi, v)
    end
    lo = isnan(m.lo) ? (isfinite(lo) ? lo : 0.0) : m.lo
    hi = isnan(m.hi) ? (isfinite(hi) ? hi : 1.0) : m.hi
    return ColorMap(
        m.spec, lo, hi, m.scale, m.lowclip, m.highclip, m.has_lowclip, m.has_highclip,
        m.nan_color, m.alpha, m.spec.by_value ? _distinct(vals, lo, hi) : Float64[],
    )
end

# ── Defaults: keyword, then theme section of the plot, then theme global ─────
const Unset = Union{Nothing, Automatic}

function _find_override(ax, plot::Symbol, attr::Symbol)::Int64
    plots = getfield(getfield(ax, :theme), :plots)
    for i in eachindex(plots)
        plots[i].plot === plot && plots[i].attr === attr && return Int64(i)
    end
    return Int64(0)
end
_override(ax, i::Int64) = getfield(getfield(ax, :theme), :plots)[i]

_num(ax, plot::Symbol, attr::Symbol, v::Real, default::Float64)::Float64 = Float64(v)
function _num(ax, plot::Symbol, attr::Symbol, ::Unset, default::Float64)::Float64
    i = _find_override(ax, plot, attr)
    return i == 0 ? default : _override(ax, i).num
end
_col(ax, plot::Symbol, attr::Symbol, v, default::RGBA4)::RGBA4 = _plain_color(ax, v)
function _col(ax, plot::Symbol, attr::Symbol, ::Unset, default::RGBA4)::RGBA4
    i = _find_override(ax, plot, attr)
    return i == 0 ? default : _override(ax, i).color
end
_dash(ax, plot::Symbol, st::PlotStyle, v)::DashSpec = attr_convert(Val{:Dash}(), v)
function _dash(ax, plot::Symbol, st::PlotStyle, ::Automatic)::DashSpec
    pal = getfield(getfield(ax, :theme), :palette).linestyle
    st.cycled[2] > 0 && return pal[mod1(st.cycled[2], length(pal))]
    i = _find_override(ax, plot, :linestyle)
    i == 0 && return SOLID
    return attr_convert(Val{:Dash}(), _override(ax, i).sym)
end
const SOLID = DashSpec(LINESTYLE_SOLID, Float64[])
_mark(ax, plot::Symbol, st::PlotStyle, v)::MarkerSpec = attr_convert(Val{:Marker}(), v)
function _mark(ax, plot::Symbol, st::PlotStyle, ::Unset)::MarkerSpec
    pal = getfield(getfield(ax, :theme), :palette).marker
    st.cycled[3] > 0 && return pal[mod1(st.cycled[3], length(pal))]
    i = _find_override(ax, plot, :marker)
    i == 0 && return getfield(ax, :theme).marker
    return attr_convert(Val{:Marker}(), _override(ax, i).sym)
end
_linewidth(ax, plot::Symbol, v)::Float64 =
    _num(ax, plot, :linewidth, v, getfield(ax, :theme).linewidth)

_colorrange(::Unset)::NTuple{2, Float64} = (NaN, NaN)
_colorrange(r)::NTuple{2, Float64} = (_limit_or_auto(r[1]), _limit_or_auto(r[2]))
_limit_or_auto(v::Real)::Float64 = Float64(v)
_limit_or_auto(::Unset)::Float64 = NaN

function _plot_colormap(ax, plot::Symbol, ::Unset)::ColormapSpec
    i = _find_override(ax, plot, :colormap)
    return i == 0 ? getfield(ax, :theme).colormap : to_colormap_spec(_override(ax, i).sym)
end
_plot_colormap(ax, plot::Symbol, v)::ColormapSpec = to_colormap_spec(v)

"""
Shared attributes of a plot. What only Makie's GPU backends use is accepted and has no
effect, as in CairoMakie.
"""
function _style(
    ax,
    plot::Symbol;
    visible::Bool = true,
    alpha::Real = 1.0,
    colormap = nothing,
    colorrange = automatic,
    colorscale::S = identity,
    lowclip = automatic,
    highclip = automatic,
    nan_color = CLEAR,
    linecap = nothing,
    joinstyle = nothing,
    miter_limit = nothing,
    xautolimits::Bool = true,
    yautolimits::Bool = true,
    cycle = automatic,
    inspectable = nothing,
    inspector_label = nothing,
    inspector_hover = nothing,
    inspector_clear = nothing,
    fxaa = nothing,
    ssao = nothing,
    overdraw = nothing,
    transparency = nothing,
    depth_shift = nothing,
    rasterize = nothing,
    clip_planes = nothing,
    space::Symbol = :data,
    transformation = automatic,
    distancefield = nothing,
    depthsorting = nothing,
    enable_depth = nothing,
    stroke_depth_shift = nothing,
    background_visible = nothing,
    material = nothing,
    text_fxaa = nothing,
    model = automatic,
)::PlotStyle where {S}
    model isa Unset || error("give `transformation = (; translation, scale, rotation)` instead of `model`")
    moved, move = _movement(transformation)
    th = getfield(ax, :theme)
    lo, hi = _colorrange(colorrange)
    haslow = !(lowclip isa Unset)
    hashigh = !(highclip isa Unset)
    cmap = ColorMap(
        _plot_colormap(ax, plot, colormap), lo, hi, _scale_code(colorscale),
        haslow ? _color(lowclip) : CLEAR, hashigh ? _color(highclip) : CLEAR, haslow, hashigh,
        _color(nan_color), Float64(alpha),
    )
    return PlotStyle(
        visible, linecap === nothing ? th.linecap : attr_convert(Val{:Count2}(), linecap),
        joinstyle === nothing ? th.joinstyle : attr_convert(Val{:Count2}(), joinstyle),
        miter_limit === nothing ? th.miter_limit : Float64(miter_limit), xautolimits,
        yautolimits, (_cycle_code(ax, plot, cycle), Int64(0), Int64(0)), cmap,
        NO_BOUNDS, moved, move, PlotStyle[], _space_code(space), FillPattern[], PlotLabel[],
        Float64[], (lo, hi), RGBA4[], Float64[], NTuple{2, Float64}[],
    )
end

"Text of a label. A label like `\"a\" => (; color = :red)`, or a list of labels, is kept in the style."
_label!(::PlotStyle, label)::String = _text_string(label)
function _label!(st::PlotStyle, p::Pair)::String
    push!(st.labels, PlotLabel(_text_string(p[1]), _legend_changes(p[2])...))
    return st.labels[1].text
end
function _label!(st::PlotStyle, v::AbstractVector)::String
    for l in v
        l isa Pair ? _label!(st, l) : _label!(st, l => (;))
    end
    return isempty(st.labels) ? "" : st.labels[1].text
end

# ── Cycling ──────────────────────────────────────────────────────────────────
"""
    Cycle([:color, :linestyle]; covary = true)

Plot attributes that step through the theme's palette. With `covary` they advance
together, otherwise the first one varies fastest.
"""
struct Cycle
    # base-8 digits: 1 the plot's own palette, 2 linestyle, 3 marker, 4 the `patchcolor` palette,
    # 5 the `color` palette; +512 = covary
    code::Int64
    Cycle(attrs; covary::Bool = false) = new(_attrs_code(attrs) + (covary ? 512 : 0))
end
_names_color(a::Symbol)::Bool = a in (:color, :patchcolor, :markercolor, :linecolor, :strokecolor, :stemcolor, :trunkcolor)
_attrs_code(a::Symbol)::Int64 =
    a === :patchcolor ? 4 : _names_color(a) ? 5 : a === :linestyle ? 2 : a === :marker ? 3 :
    error(_msg("WasmMakie: cannot cycle :", a, " (use :color, :linestyle or :marker)"))
_attrs_code(p::Pair)::Int64 = _attrs_code(p[2])
_attrs_code(p::Pair{<:AbstractVector})::Int64 = p[2] === :color ? Int64(1) : _attrs_code(p[2]) # all parts of the plot
function _attrs_code(v::Union{AbstractVector, Tuple})::Int64
    code = Int64(0)
    place = Int64(1)
    for a in v
        code += _attrs_code(a) * place
        place *= 8
    end
    return code
end
_as_cycle(c::Cycle)::Int64 = c.code
_as_cycle(::Nothing)::Int64 = Int64(0)
_as_cycle(v)::Int64 = _attrs_code(v)
_cycle_code(ax, plot::Symbol, v)::Int64 = _as_cycle(v)
function _cycle_code(ax, plot::Symbol, ::Automatic)::Int64
    i = _find_override(ax, plot, :cycle)
    return i == 0 ? Int64(1) : Int64(_override(ax, i).num)
end

_has_digit(code::Int64, d::Int64)::Bool =
    code % 8 == d || (code ÷ 8) % 8 == d || code ÷ 64 == d

"""
Pick palette positions for the attributes the user left unset. As in Makie, each
plot type counts on its own, and only plots with an unset cycled attribute count.
"""
function _cycle!(
    ax, plot::Symbol, st::PlotStyle, color_unset::Bool, dash_unset::Bool = false,
    marker_unset::Bool = false,
)
    code = st.cycled[1]
    st.cycled = NO_CYCLE
    covary = code >= 512
    digits = covary ? code - 512 : code
    own, patch, line = _has_digit(digits, 1), _has_digit(digits, 4), _has_digit(digits, 5)
    c = color_unset && (own || patch || line)
    l = dash_unset && _has_digit(digits, 2)
    m = marker_unset && _has_digit(digits, 3)
    (c || l || m) || return nothing
    names = getfield(ax, :cycled)
    n = Int64(0)
    for name in names
        name === plot && (n += 1)
    end
    push!(names, plot)
    pal = getfield(getfield(ax, :theme), :palette)
    ic = il = im = n + 1
    if !covary
        while digits > 0
            d = digits % 8
            len = d == 1 || d == 5 ? length(pal.color) : d == 4 ? length(pal.patchcolor) : d == 2 ? length(pal.linestyle) : length(pal.marker)
            i = n % len + 1
            d == 2 ? (il = i) : d == 3 ? (im = i) : (ic = i)
            n = n ÷ len
            digits = digits ÷ 8
        end
    end
    # The palette is part of the number, see `_palette_color`.
    st.cycled = (c ? ic + (patch ? PALETTE_PATCH : line ? PALETTE_LINE : Int64(0)) : Int64(0), l ? il : Int64(0), m ? im : Int64(0))
    return nothing
end

# ── Colors ───────────────────────────────────────────────────────────────────
_faded(c::RGBA4, alpha::Float64)::RGBA4 = (c[1], c[2], c[3], c[4] * alpha)
const PALETTE_PATCH, PALETTE_LINE = Int64(1_000_000), Int64(2_000_000)
function _palette_color(ax, patch::Bool, i::Int64)::RGBA4
    p = getfield(getfield(ax, :theme), :palette)
    v = i > PALETTE_LINE ? p.color : i > PALETTE_PATCH || patch ? p.patchcolor : p.color
    return v[mod1(i % PALETTE_PATCH, length(v))]
end
_plain_color(ax, c)::RGBA4 = _color(c)
_plain_color(ax, c::Cycled)::RGBA4 = _palette_color(ax, false, c.i)

"Uniform color of a plot, `alpha` applied."
_plot_color(ax, plot::Symbol, patch::Bool, st::PlotStyle, c)::RGBA4 =
    _faded(_plain_color(ax, c), st.cmap.alpha)
_plot_color(ax, plot::Symbol, patch::Bool, st::PlotStyle, c::Cycled)::RGBA4 =
    _faded(_palette_color(ax, patch, c.i), st.cmap.alpha)
"One number is a place in the colormap, as in `lines!(ax, x, y; color = 2, colorrange = (1, 5))`."
_plot_color(ax, plot::Symbol, patch::Bool, st::PlotStyle, v::Real)::RGBA4 = _number_color!(st, Float64(v))
function _number_color!(st::PlotStyle, v::Float64)::RGBA4
    st.numbers = Float64[v]
    st.cmap = _with_range(st.cmap, st.numbers)
    return map_color(st.cmap, v)
end
function _plot_color(ax, plot::Symbol, patch::Bool, st::PlotStyle, p::FillPattern)::RGBA4
    push!(st.patterns, p)
    return p.linecolor
end
function _plot_color(ax, plot::Symbol, patch::Bool, st::PlotStyle, ::Unset)::RGBA4
    st.cycled[1] > 0 && return _faded(_palette_color(ax, patch, st.cycled[1]), st.cmap.alpha)
    th = getfield(ax, :theme)
    default = patch ? th.patchcolor : plot === :Scatter ? th.markercolor : th.linecolor
    return _faded(_col(ax, plot, :color, nothing, default), st.cmap.alpha)
end

"Uniform color and per-element colors (empty = uniform); numbers go through the colormap."
_plot_colors!(ax, plot::Symbol, patch::Bool, st::PlotStyle, c)::Tuple{RGBA4, Vector{RGBA4}} =
    (_plot_color(ax, plot, patch, st, c), RGBA4[])
function _plot_colors!(
    ax, plot::Symbol, patch::Bool, st::PlotStyle, v::AbstractVector{<:Real},
)::Tuple{RGBA4, Vector{RGBA4}}
    vals = _f64vec(v)
    st.numbers = vals
    st.cmap = _with_range(st.cmap, vals)
    cols = RGBA4[map_color(st.cmap, x) for x in vals]
    return (isempty(cols) ? CLEAR : cols[1], cols)
end
function _plot_colors!(
    ax, plot::Symbol, patch::Bool, st::PlotStyle, v::AbstractVector{FillPattern},
)::Tuple{RGBA4, Vector{RGBA4}}
    append!(st.patterns, v)
    return (v[1].linecolor, RGBA4[p.linecolor for p in v])
end
function _plot_colors!(
    ax, plot::Symbol, patch::Bool, st::PlotStyle, v::AbstractVector,
)::Tuple{RGBA4, Vector{RGBA4}}
    cols = RGBA4[_faded(_plain_color(ax, c), st.cmap.alpha) for c in v]
    return (isempty(cols) ? CLEAR : cols[1], cols)
end

# ── Theme defaults of lines, patches and markers ─────────────────────────────
_linecolor(ax, plot::Symbol, attr::Symbol, v)::RGBA4 =
    _col(ax, plot, attr, v, getfield(ax, :theme).linecolor)
"""
Color of a part of a plot, such as its outline: the first color, and one per element when `v`
is a list. Numbers go through the plot's colormap.
"""
_part_colors(ax, plot::Symbol, attr::Symbol, st::PlotStyle, v, default::RGBA4)::Tuple{RGBA4, Vector{RGBA4}} =
    (_col(ax, plot, attr, v, default), RGBA4[])
function _part_colors(
    ax, plot::Symbol, attr::Symbol, st::PlotStyle, v::Union{Real, AbstractVector{<:Real}}, default::RGBA4,
)::Tuple{RGBA4, Vector{RGBA4}}
    vals = _each(v)
    m = _with_range(_with_fields(st.cmap, (; lo = st.given[1], hi = st.given[2])), vals)
    cols = RGBA4[map_color(m, x) for x in vals]
    return (isempty(cols) ? default : cols[1], v isa Real ? RGBA4[] : cols)
end
function _part_colors(
    ax, plot::Symbol, attr::Symbol, st::PlotStyle, v::AbstractVector, default::RGBA4,
)::Tuple{RGBA4, Vector{RGBA4}}
    cols = RGBA4[_plain_color(ax, c) for c in v]
    return (isempty(cols) ? default : cols[1], cols)
end
_part_color(ax, plot::Symbol, attr::Symbol, st::PlotStyle, v, default::RGBA4)::RGBA4 =
    _part_colors(ax, plot, attr, st, v, default)[1]
"Color of a text and the colors of its parts."
_text_colors(ax, plot::Symbol, attr::Symbol, st::PlotStyle, ::Unset, default::RGBA4)::Tuple{RGBA4, Vector{RGBA4}} =
    (_col(ax, plot, attr, nothing, default), RGBA4[])
_text_colors(ax, plot::Symbol, attr::Symbol, st::PlotStyle, v, default::RGBA4)::Tuple{RGBA4, Vector{RGBA4}} =
    _part_colors(ax, plot, attr, st, v, default)
_text_sizes(ax, plot::Symbol, v)::Tuple{Float64, Vector{Float64}} =
    _scalar_or_each(v, _num(ax, plot, :fontsize, nothing, getfield(ax, :theme).fontsize))
"Color of a filled part; `Cycled` picks from the palette for fills."
_fill_color(ax, plot::Symbol, attr::Symbol, st::PlotStyle, c::Cycled)::RGBA4 = _palette_color(ax, true, c.i)
_fill_color(ax, plot::Symbol, attr::Symbol, st::PlotStyle, c)::RGBA4 = _part_color(ax, plot, attr, st, c, CLEAR)
"Color and width of the outlines. Lists, with one for each element, are kept in the style."
function _outline!(
    ax, plot::Symbol, st::PlotStyle, color, width, c0::RGBA4, w0::Float64, ck::Symbol = :strokecolor,
    wk::Symbol = :strokewidth,
)::Tuple{RGBA4, Float64}
    c, st.outlines = _part_colors(ax, plot, ck, st, color, c0)
    if width isa AbstractVector
        st.outline_widths = _f64vec(width)
        return (c, isempty(width) ? w0 : Float64(width[1]))
    end
    st.outline_widths = Float64[]
    return (c, _num(ax, plot, wk, width, w0))
end
"""
The outline of a filled shape fades with `alpha`, that of a marker or text does not. Numbers as
outline colors have a colormap and range of their own.
"""
function _outline!(ax, plot::Symbol, st::PlotStyle, color, width, colormap = nothing)::Tuple{RGBA4, Float64}
    th = getfield(ax, :theme)
    if plot === :Text
        return _outline!(ax, plot, st, color, width, th.patchstrokecolor, th.patchstrokewidth)
    end
    own = color isa Union{Real, AbstractVector{<:Real}} ? _with_colormap(ax, colormap) : st
    c, w = _outline!(ax, plot, own, color, width, th.patchstrokecolor, th.patchstrokewidth)
    st.outlines, st.outline_widths = own.outlines, own.outline_widths
    st.outlines = RGBA4[_faded(q, st.cmap.alpha) for q in st.outlines]
    return (_faded(c, st.cmap.alpha), w)
end
function _with_colormap(ax, colormap)::PlotStyle
    st = PlotStyle()
    spec = colormap isa Unset ? getfield(ax, :theme).colormap : to_colormap_spec(colormap)
    st.cmap = _with_fields(st.cmap, (; spec))
    return st
end
_marker_outline!(
    ax, plot::Symbol, st::PlotStyle, color, width, ck::Symbol = :strokecolor, wk::Symbol = :strokewidth,
)::Tuple{RGBA4, Float64} = _outline!(
    ax, plot, st, color, width, getfield(ax, :theme).markerstrokecolor, getfield(ax, :theme).markerstrokewidth, ck, wk,
)
@inline _outline_color(p, i::Integer)::RGBA4 = _each_or(getfield(p, :style).outlines, i, getfield(p, :strokecolor))
@inline _outline_width(p, i::Integer)::Float64 =
    _each_or(getfield(p, :style).outline_widths, i, getfield(p, :strokewidth))
_strokecolor(ax, plot::Symbol, st::PlotStyle, v)::RGBA4 =
    _part_color(ax, plot, :strokecolor, st, v, getfield(ax, :theme).patchstrokecolor)
_strokewidth(ax, plot::Symbol, v)::Float64 =
    _num(ax, plot, :strokewidth, v, getfield(ax, :theme).patchstrokewidth)
_markersize(ax, plot::Symbol, v)::Float64 =
    _num(ax, plot, :markersize, v, getfield(ax, :theme).markersize)

"Scalar and per-element parts of a numeric attribute."
_scalar_or_each(v::AbstractVector{<:Real}, default::Float64) =
    (isempty(v) ? default : Float64(first(v)), _f64vec(v))
_scalar_or_each(v::Real, default::Float64) = (Float64(v), Float64[])
_scalar_or_each(::Unset, default::Float64) = (default, Float64[])
"A number or one number per element, always as a vector."
_each(v::Real)::Vector{Float64} = Float64[Float64(v)]
_each(v::AbstractVector{<:Real})::Vector{Float64} = _f64vec(v)
@inline _nth(v::Vector{T}, i::Integer) where {T} = v[length(v) == 1 ? 1 : i]
@inline _nth(v::Vector{T}, i::Integer, default::T) where {T} =
    isempty(v) ? default : v[length(v) == 1 ? 1 : i]
