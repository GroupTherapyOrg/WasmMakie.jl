# Axis resolution — limits, autolimits, axis linking, then ticks and layout space
# for both dimensions (see line_axis.jl). Limit rules are ported from Makie
# v0.24.17 src/makielayout/blocks/axis.jl. License: MIT (see VENDORED.md).


"Fully resolved axis: limits (data and scaled), styles, ticks and protrusions."
struct ResolvedAxis
    xmin::Float64
    xmax::Float64
    ymin::Float64
    ymax::Float64
    sxmin::Float64 # scaled (transformed) limits
    sxmax::Float64
    symin::Float64
    symax::Float64
    xstyle::LineAxisStyle
    ystyle::LineAxisStyle
    x::LineAxisTicks
    y::LineAxisTicks
    prot::Protrusions
end

# `res.xticks` etc. read through to the per-dimension results.
@inline Base.getproperty(r::ResolvedAxis, s::Symbol) =
    s === :xticks ? getfield(r, :x).values :
    s === :xticklabels ? getfield(r, :x).labels :
    s === :yticks ? getfield(r, :y).values :
    s === :yticklabels ? getfield(r, :y).labels : getfield(r, s)

function _dl_primary(ax::Axis, kind::Int64, idx::Int64)
    if kind == PLOT_LINES
        return data_limits(ax.lines[idx])
    elseif kind == PLOT_SCATTER
        return data_limits(ax.scatters[idx])
    elseif kind == PLOT_BARPLOT
        return data_limits(ax.bars[idx])
    elseif kind == PLOT_HEATMAP
        return data_limits(ax.heatmaps[idx])
    else
        return data_limits(ax.images[idx])
    end
end

function _dl_extended(ax::Axis, kind::Int64, idx::Int64)
    if kind == PLOT_HVLINES
        return data_limits(ax.hvlines[idx])
    elseif kind == PLOT_HVSPAN
        return data_limits(ax.hvspans[idx])
    elseif kind == PLOT_ABLINES
        return data_limits(ax.ablines[idx])
    elseif kind == PLOT_SEGMENTS
        return data_limits(ax.segments[idx])
    elseif kind == PLOT_FILLEDCURVE
        return data_limits(ax.filledcurves[idx])
    elseif kind == PLOT_BAND
        return data_limits(ax.bands[idx])
    elseif kind == PLOT_POLY
        return data_limits(ax.polys[idx])
    elseif kind == PLOT_MESH
        return data_limits(ax.meshes[idx])
    elseif kind == PLOT_TEXT
        return data_limits(ax.texts[idx])
    elseif kind == PLOT_BRACKET
        return data_limits(ax.brackets[idx])
    elseif kind == PLOT_LABEL
        return data_limits(ax.labels[idx])
    elseif kind == PLOT_ANNOTATION
        return data_limits(ax.annotations[idx])
    elseif kind == PLOT_PATHTEXT
        return data_limits(ax.pathtexts[idx])
    else
        return data_limits(ax.arrows[idx])
    end
end

"The shared attributes of a plot in the axis."
function _plot_style(ax::Axis, kind::Int64, i::Int64)::PlotStyle
    kind == PLOT_LINES && return getfield(ax.lines[i], :style)
    kind == PLOT_SCATTER && return getfield(ax.scatters[i], :style)
    kind == PLOT_BARPLOT && return getfield(ax.bars[i], :style)
    kind == PLOT_HEATMAP && return getfield(ax.heatmaps[i], :style)
    kind == PLOT_IMAGE && return getfield(ax.images[i], :style)
    kind == PLOT_HVLINES && return getfield(ax.hvlines[i], :style)
    kind == PLOT_HVSPAN && return getfield(ax.hvspans[i], :style)
    kind == PLOT_ABLINES && return getfield(ax.ablines[i], :style)
    kind == PLOT_SEGMENTS && return getfield(ax.segments[i], :style)
    kind == PLOT_FILLEDCURVE && return getfield(ax.filledcurves[i], :style)
    kind == PLOT_BAND && return getfield(ax.bands[i], :style)
    kind == PLOT_POLY && return getfield(ax.polys[i], :style)
    kind == PLOT_MESH && return getfield(ax.meshes[i], :style)
    kind == PLOT_TEXT && return getfield(ax.texts[i], :style)
    kind == PLOT_BRACKET && return getfield(ax.brackets[i], :style)
    kind == PLOT_LABEL && return getfield(ax.labels[i], :style)
    kind == PLOT_ANNOTATION && return getfield(ax.annotations[i], :style)
    kind == PLOT_PATHTEXT && return getfield(ax.pathtexts[i], :style)
    return getfield(ax.arrows[i], :style)
end

"Tie the plots that a recipe added after the first `n` to the one it returns."
function _link!(ax::Axis, n::Int64, p)
    st = getfield(p, :style)
    for k in (n + 1):length(ax.plot_order)
        kind, i = ax.plot_order[k]
        _link_styles!(st, _plot_style(ax, kind, i))
    end
    return p
end

"Whether a plot counts for the x and y autolimits; hidden plots do not."
function _limits_used(ax::Axis, kind::Int64, i::Int64)::Tuple{Bool, Bool}
    s = _plot_style(ax, kind, i)
    use = s.visible && s.space == SPACE_DATA
    return (use && s.xautolimits, use && s.yautolimits)
end

function _plots_limits(ax::Axis)
    xlo = Inf
    xhi = -Inf
    ylo = Inf
    yhi = -Inf
    for (kind, idx) in ax.plot_order
        use_x, use_y = _limits_used(ax, kind, idx)
        use_x || use_y || continue
        l = kind <= PLOT_IMAGE ? _dl_primary(ax, kind, idx) : _dl_extended(ax, kind, idx)
        st = _plot_style(ax, kind, idx)
        st.moved && (l = _moved_limits(ax, st.move, l))
        use_x && l[1] < xlo && (xlo = l[1])
        use_x && l[2] > xhi && (xhi = l[2])
        use_y && l[3] < ylo && (ylo = l[3])
        use_y && l[4] > yhi && (yhi = l[4])
    end
    return xlo, xhi, ylo, yhi
end

# Positive-only data limits for log scales (scans raw coordinates so zeros/negatives
# don't poison log autolimits, matching Makie's log-scale autolimit behavior)
function _positive_extrema(v::Vector{Float64})::Tuple{Float64, Float64}
    lo = Inf
    hi = -Inf
    for x in v
        (isfinite(x) && x > 0.0) || continue
        x < lo && (lo = x)
        x > hi && (hi = x)
    end
    return (lo, hi)
end

function _plots_limits_scaled(ax::Axis)
    xlo, xhi, ylo, yhi = _plots_limits(ax)
    if _is_log(ax.xscale) &&
            xlo <= 0.0
        pxlo = Inf
        pxhi = -Inf
        for p in ax.lines
            a, b = _positive_extrema(p.x)
            a < pxlo && (pxlo = a)
            b > pxhi && (pxhi = b)
        end
        for p in ax.scatters
            a, b = _positive_extrema(p.x)
            a < pxlo && (pxlo = a)
            b > pxhi && (pxhi = b)
        end
        for p in ax.bars
            a, b = _positive_extrema(p.x)
            a < pxlo && (pxlo = a)
            b > pxhi && (pxhi = b)
        end
        isfinite(pxlo) && (xlo = pxlo; xhi = pxhi)
    end
    if _is_log(ax.yscale) &&
            ylo <= 0.0
        pylo = Inf
        pyhi = -Inf
        for p in ax.lines
            a, b = _positive_extrema(p.y)
            a < pylo && (pylo = a)
            b > pyhi && (pyhi = b)
        end
        for p in ax.scatters
            a, b = _positive_extrema(p.y)
            a < pylo && (pylo = a)
            b > pyhi && (pyhi = b)
        end
        for p in ax.bars
            a, b = _positive_extrema(p.y)
            a < pylo && (pylo = a)
            b > pyhi && (pyhi = b)
        end
        isfinite(pylo) && (ylo = pylo; yhi = pyhi)
    end
    return xlo, xhi, ylo, yhi
end

"Limits of an empty dimension (Makie `defaultlimits`)."
function _default_limits(s::ScaleSpec)::NTuple{2, Float64}
    s.code == SCALE_IDENTITY && return (0.0, 10.0)
    s.code == SCALE_SQRT && return (0.0, 100.0)
    s.code == SCALE_HOST &&
        return (_inv_scale(s, _host_call(Int64(s.c), 0.0)), _inv_scale(s, _host_call(Int64(s.c), 1.0)))
    s.code == SCALE_LOGIT && return (0.01, 0.99)
    s.code == SCALE_SYMLOG10 && return (_inv_scale(s, -3.0), _inv_scale(s, 3.0))
    if _is_log(s) || s.code == SCALE_PSEUDOLOG10 || s.code == SCALE_LOGN
        return (_inv_scale(s, 0.0), _inv_scale(s, 3.0))
    end
    return (_inv_scale(s, 0.0), _inv_scale(s, 10.0))
end

"""
Expand data limits by margins applied in scaled space (Makie `expandlimits`).
Singular limits are centered between zero and twice the value.
"""
function _expand_limits(
    lo::Float64,
    hi::Float64,
    margin_lo::Float64,
    margin_hi::Float64,
    scale::ScaleSpec,
)::NTuple{2, Float64}
    slo, shi = _apply_scale(scale, min(lo, hi)), _apply_scale(scale, max(lo, hi))
    span = shi - slo
    a = _inv_scale(scale, slo - span * margin_lo)
    b = _inv_scale(scale, shi + span * margin_hi)
    b - a == 0.0 || return (a, b)
    zerodist = abs(_apply_scale(scale, a))
    zerodist == 0.0 && scale.code == SCALE_IDENTITY && return (-1.0, 1.0)
    return (
        _inv_scale(scale, _apply_scale(scale, a) - zerodist),
        _inv_scale(scale, _apply_scale(scale, b) + zerodist),
    )
end

"Final (data, scaled) limits from the data union, user limits, margins and scale."
function _final_1d(
    lo::Float64,
    hi::Float64,
    user_lo::Float64,
    user_hi::Float64,
    margin::NTuple{2, Float64},
    scale::ScaleSpec,
)::NTuple{4, Float64}
    a, b = _default_limits(scale)
    if isfinite(_apply_scale(scale, lo)) && isfinite(_apply_scale(scale, hi))
        a, b = _expand_limits(lo, hi, margin[1], margin[2], scale)
    end
    isnan(user_lo) || (a = user_lo)
    isnan(user_hi) || (b = user_hi)
    # A log-like scale cannot show a user limit outside its domain: keep the default.
    sa, sb = _apply_scale(scale, a), _apply_scale(scale, b)
    if !isfinite(sa)
        a = _default_limits(scale)[1]
        sa = _apply_scale(scale, a)
    end
    if !isfinite(sb)
        b = _default_limits(scale)[2]
        sb = _apply_scale(scale, b)
    end
    return (a, b, sa, sb)
end

"Limits set by the user count in the unit that is shown."
_limits_1d(lo::Float64, hi::Float64, a::Float64, b::Float64, margin, scale, u::UnitSpec) =
    _final_1d(lo, hi, _from_shown(u, a), _from_shown(u, b), margin, scale)
_xfinal(ax::Axis, lo::Float64, hi::Float64) =
    _limits_1d(lo, hi, ax.xmin, ax.xmax, ax.xautolimitmargin, ax.xscale, ax.xdim.unit)
_yfinal(ax::Axis, lo::Float64, hi::Float64) =
    _limits_1d(lo, hi, ax.ymin, ax.ymax, ax.yautolimitmargin, ax.yscale, ax.ydim.unit)

"""
    final_limits(ax) -> (xmin, xmax, ymin, ymax)

Makie's autolimits: 5% margins around the plots' data union; the scale's default
limits when empty; user-set Axis limits override per side.
"""
function final_limits(ax::Axis)
    xlo, xhi, ylo, yhi = _plots_limits_scaled(ax)
    xmin, xmax, _, _ = _xfinal(ax, xlo, xhi)
    ymin, ymax, _, _ = _yfinal(ax, ylo, yhi)
    return xmin, xmax, ymin, ymax
end

const REGULAR_FONT = FontSpec(Int64(0), Int64(400), Int64(0))

# Superscripts (Makie rich text): 0.66 size, raised 0.4 em, nudged right 0.1.
const SUP_SCALE = 0.66
const SUP_RAISE = 0.4
const SUP_NUDGE = 0.1

function _label_advance_width(l::TickLabel, size::Float64, font::FontSpec = REGULAR_FONT)
    if !_is_rich(l.text) && '\n' in l.text
        return _text_box(l.text, size, font)[1]
    end
    w = _string_advance_width(l.text, size, font)
    isempty(l.sup) && return w
    sup = SUP_SCALE * size
    return w + SUP_NUDGE * sup + _string_advance_width(l.sup, sup, font)
end

"Font ascent and descent (both positive) of `font` at size 1."
function _font_extent(font::FontSpec)::NTuple{2, Float64}
    f = FACE_METRICS[_metric_face_index(font.family, font.weight, font.italic)]
    return (f[1], f[2])
end

"Distance between lines of `font` at size 1."
_font_height(font::FontSpec)::Float64 =
    FACE_METRICS[_metric_face_index(font.family, font.weight, font.italic)][3]

"Distance from baseline to the top and bottom of a label's box."
function _label_vertical_extent(l::TickLabel, size::Float64, font::FontSpec)::NTuple{2, Float64}
    if !_is_rich(l.text) && '\n' in l.text # from the first baseline
        lines = _split_lines(l.text)
        asc, desc = _line_extent(lines[1], size, font)
        return (asc, desc + Float64(length(lines) - 1) * _line_pitch(l.text, size, font))
    end
    isempty(l.sup) && return _line_extent(l.text, size, font)
    asc, desc = _font_extent(font)
    asc = max(asc, SUP_RAISE + SUP_SCALE * asc)
    return (asc * size, desc * size)
end

function _string_advance_width(s::String, size::Float64, font::FontSpec = REGULAR_FONT)
    _is_rich(s) && return _rich_width(s, size, font)
    t = TableExtents()
    w = 0.0
    for c in s
        w += glyph_extent!(
            t,
            nothing,
            Int64(codepoint(c)),
            font.family,
            font.weight,
            font.italic,
        ).hadvance
    end
    return w * size
end

function _max_label_width(labels::Vector{TickLabel}, size::Float64)
    w = 0.0
    for l in labels
        w = max(w, _label_advance_width(l, size))
    end
    return w
end

"Width and height of possibly multi-line text."
function _text_box(s::String, size::Float64, font::FontSpec, lineheight::Float64 = 1.0)
    lines = _split_lines(s)
    w = 0.0
    for line in lines
        w = max(w, _string_advance_width(line, size, font))
    end
    if _is_rich(s)
        h = _line_extent(lines[1], size, font)[1] + _line_extent(lines[end], size, font)[2] +
            Float64(length(lines) - 1) * _line_pitch(s, size, font)
        return (w, h)
    end
    asc, desc = _font_extent(font)
    h = size * (asc + desc + _font_height(font) * lineheight * Float64(length(lines) - 1))
    return (w, h)
end

"Height of the title or subtitle block, including its gap (0 when absent)."
function _title_space(
    visible::Bool, s::String, size::Float64, lineheight::Float64, gap::Float64, font::FontSpec,
)::Float64
    (visible && !_is_blank(s)) || return 0.0
    return _text_box(s, size, font, lineheight)[2] + gap
end
_subtitle_space(a::AxisAttrs, fonts::ThemeFonts) = _title_space(
    a.subtitlevisible, a.subtitle, a.subtitlesize, a.subtitlelineheight, a.subtitlegap,
    _resolve_font(fonts, a.subtitlefont),
)

function _resolve_axis_with_limits(
    ax::Axis,
    x::NTuple{4, Float64},
    y::NTuple{4, Float64},
)::ResolvedAxis
    a = getfield(ax, :attrs)
    fonts = getfield(ax, :fonts)
    xstyle = _xaxis_style(a, fonts, getfield(ax, :xdim))
    ystyle = _yaxis_style(a, fonts, getfield(ax, :ydim))
    xt = _measure_line_axis(xstyle, x[1], x[2])
    yt = _measure_line_axis(ystyle, y[1], y[2])
    top = _title_space(
        a.titlevisible, a.title, a.titlesize, a.titlelineheight, a.titlegap, _resolve_font(fonts, a.titlefont),
    ) + _subtitle_space(a, fonts)
    prot = Protrusions(
        ystyle.flipped ? 0.0 : yt.protrusion,
        ystyle.flipped ? yt.protrusion : 0.0,
        xstyle.flipped ? top + xt.protrusion : top,
        xstyle.flipped ? 0.0 : xt.protrusion,
    )
    return ResolvedAxis(
        x[1], x[2], y[1], y[2], x[3], x[4], y[3], y[4], xstyle, ystyle, xt, yt, prot,
    )
end

"""
    resolve_axis(ax) -> ResolvedAxis

Limits → ticks → labels → protrusions.
"""
function resolve_axis(ax::Axis)::ResolvedAxis
    xlo, xhi, ylo, yhi = _plots_limits_scaled(ax)
    return _resolve_axis_with_limits(ax, _xfinal(ax, xlo, xhi), _yfinal(ax, ylo, yhi))
end

"Union the limits of every axis sharing a nonzero link group."
function _link_limits!(groups::Vector{Int64}, limits::Vector{NTuple{4, Float64}})
    n = length(groups)
    for i in 1:n
        groups[i] == 0 && continue
        a, b, sa, sb = limits[i]
        for j in 1:n
            groups[j] == groups[i] || continue
            l = limits[j]
            a, b = min(a, l[1]), max(b, l[2])
            sa, sb = min(sa, l[3]), max(sb, l[4])
        end
        for j in 1:n
            groups[j] == groups[i] && (limits[j] = (a, b, sa, sb))
        end
    end
    return limits
end

"Resolve all axes in a list, harmonizing limits for any linked x/y groups."
function resolve_axes(axes::Vector{Axis})::Vector{ResolvedAxis}
    n = length(axes)
    xs = NTuple{4, Float64}[]
    ys = NTuple{4, Float64}[]
    xgroups = Int64[]
    ygroups = Int64[]
    for ax in axes
        xlo, xhi, ylo, yhi = _plots_limits_scaled(ax)
        push!(xs, _xfinal(ax, xlo, xhi))
        push!(ys, _yfinal(ax, ylo, yhi))
        push!(xgroups, ax.link_x_group)
        push!(ygroups, ax.link_y_group)
    end
    _link_limits!(xgroups, xs)
    _link_limits!(ygroups, ys)
    out = ResolvedAxis[]
    for i in 1:n
        push!(out, _resolve_axis_with_limits(axes[i], xs[i], ys[i]))
    end
    return out
end
