# One axis dimension — port of Makie v0.24.17 src/makielayout/lineaxis.jl.
# License: MIT (see VENDORED.md).
#
# `Axis` (x and y) and `Colorbar` share this engine, as in Makie. Upstream wires
# it with Observables; here it is two pure steps: `_measure_line_axis` (ticks,
# labels, protrusion) during layout and `_draw_line_axis!` once the pixel rect
# is known.

"Styling of one axis dimension, gathered from a block's attribute table."
struct LineAxisStyle
    horizontal::Bool
    flipped::Bool # top / right instead of bottom / left
    reversed::Bool
    scale::ScaleSpec
    # label
    label::String
    labelvisible::Bool
    labelsize::Float64
    labelcolor::RGBA4
    labelfont::FontSpec
    labelpadding::Float64
    labelrotation::Float64 # NaN = automatic
    flip_vertical_label::Bool
    # ticks
    ticks::TickSpec
    tickformat::TickFormat
    ticksvisible::Bool
    ticksize::Float64
    tickwidth::Float64
    tickalign::Float64
    tickcolor::RGBA4
    ticksmirrored::Bool
    # tick labels
    ticklabelsvisible::Bool
    ticklabelsize::Float64
    ticklabelcolor::RGBA4
    ticklabelfont::FontSpec
    ticklabelpad::Float64
    ticklabelspace::Float64 # NaN = automatic
    ticklabelrotation::Float64
    ticklabelalign::NTuple{2, Float64} # NaN = automatic
    # minor ticks
    minorticks::MinorTickSpec
    minorticksused::Bool # minor grid needs them even when the ticks are hidden
    minorticksvisible::Bool
    minorticksize::Float64
    minortickwidth::Float64
    minortickalign::Float64
    minortickcolor::RGBA4
    # spine
    spinevisible::Bool
    spinewidth::Float64
    spinecolor::RGBA4
    trimspine::NTuple{2, Bool}
end

"Tick positions, labels and layout space of one axis dimension."
struct LineAxisTicks
    values::Vector{Float64}
    labels::Vector{TickLabel}
    minor::Vector{Float64}
    ticklabelspace::Float64 # extent of the tick labels away from the axis
    protrusion::Float64
end

"Makie's `is_within_limits`: ticks sitting on the frame survive rounding error."
@inline _within_limits(v::Float64, lo::Float64, hi::Float64) =
    lo - 100.0 * eps(lo) < v && v < hi + 100.0 * eps(hi)

_is_blank(s::String) = !_is_rich(s) && all(b -> b == UInt8(' ') || (UInt8('\t') <= b <= UInt8('\r')), codeunits(s))

"Extents (width, height) of a `w` x `h` text box rotated by `rot`."
function _rotated_extent(w::Float64, h::Float64, rot::Float64)::NTuple{2, Float64}
    rot == 0.0 && return (w, h)
    c, s = abs(cos(rot)), abs(sin(rot))
    return (c * w + s * h, s * w + c * h)
end

"The same for a turned label of several lines: lines of different length leave its corners empty."
function _turned_lines_extent(text::String, w::Float64, st::LineAxisStyle)::Float64
    ha = _real_ticklabel_align(st)[1]
    s, c = sincos(st.ticklabelrotation)
    lo, hi = Inf, -Inf
    for (k, line) in enumerate(_split_lines(text))
        asc, desc = _line_extent(line, st.ticklabelsize, st.ticklabelfont)
        lw = _string_advance_width(line, st.ticklabelsize, st.ticklabelfont)
        base = -Float64(k - 1) * _line_pitch(text, st.ticklabelsize, st.ticklabelfont)
        for x in (ha * (w - lw), ha * (w - lw) + lw), y in (base - desc, base + asc)
            v = st.horizontal ? s * x + c * y : c * x - s * y
            lo, hi = min(lo, v), max(hi, v)
        end
    end
    return hi - lo
end

"Largest tick label extent perpendicular to the axis."
function _ticklabel_extent(labels::Vector{TickLabel}, st::LineAxisStyle)::Float64
    best = 0.0
    for l in labels
        asc, desc = _label_vertical_extent(l, st.ticklabelsize, st.ticklabelfont)
        h = asc + desc
        w = _label_advance_width(l, st.ticklabelsize, st.ticklabelfont)
        rot = st.ticklabelrotation
        if rot != 0.0 && !_is_rich(l.text) && '\n' in l.text
            best = max(best, _turned_lines_extent(l.text, w, st))
            continue
        end
        ew, eh = _rotated_extent(w, h, rot)
        best = max(best, st.horizontal ? eh : ew)
    end
    return best
end

"Space the ticks take up outside the frame."
_tickspace(st::LineAxisStyle)::Float64 =
    st.ticksvisible ? max(0.0, st.ticksize * (1.0 - st.tickalign)) : 0.0

function _label_extent(st::LineAxisStyle)::NTuple{2, Float64}
    w, h = _text_box(st.label, st.labelsize, st.labelfont)
    rot = isnan(st.labelrotation) ? (st.horizontal ? 0.0 : pi / 2) : st.labelrotation
    return _rotated_extent(w, h, rot)
end

"Resolve ticks and layout space for data limits `lo..hi`."
function _measure_line_axis(st::LineAxisStyle, lo::Float64, hi::Float64)::LineAxisTicks
    all_values, all_labels = _axis_ticks(st.ticks, st.tickformat, st.scale, lo, hi)
    values = Float64[]
    labels = TickLabel[]
    for i in 1:min(length(all_values), length(all_labels))
        _within_limits(all_values[i], lo, hi) || continue
        push!(values, all_values[i])
        push!(labels, all_labels[i])
    end
    minor = (st.minorticksvisible || st.minorticksused) ?
        _minor_tickvalues(st.minorticks, st.scale, values, lo, hi) : Float64[]

    space = 0.0
    if st.ticklabelsvisible
        space = isnan(st.ticklabelspace) ? _ticklabel_extent(labels, st) : st.ticklabelspace
    end
    protrusion = isempty(labels) ? 0.0 : _tickspace(st)
    space > 0.0 && (protrusion += space + st.ticklabelpad)
    if st.labelvisible && !_is_blank(st.label)
        ew, eh = _label_extent(st)
        protrusion += st.labelpadding + (st.horizontal ? eh : ew)
    end
    return LineAxisTicks(values, labels, minor, space, protrusion)
end

# ── Styles from attribute tables ─────────────────────────────────────────────
# x and y attributes differ only by prefix, so both constructors are generated
# from one definition (upstream passes them to `LineAxis` by keyword).
for (fname, p, spine, opposite, flip_label) in (
        (:_xaxis_style, :x, :bottomspine, :topspine, false),
        (:_yaxis_style, :y, :leftspine, :rightspine, true),
    )
    f(name) = :(getproperty(a, $(QuoteNode(Symbol(p, name)))))
    side(prefix, name) = :(getproperty(a, $(QuoteNode(Symbol(prefix, name)))))
    @eval function $fname(a::AxisAttrs, fonts::ThemeFonts, dim::DimSpec)::LineAxisStyle
        flipped = $(f(:axisposition)) == Int64(1)
        return LineAxisStyle(
            $(p === :x),
            flipped,
            $(f(:reversed)),
            $(f(:scale)),
            $(f(:label)),
            $(f(:labelvisible)),
            $(f(:labelsize)),
            $(f(:labelcolor)),
            _resolve_font(fonts, $(f(:labelfont))),
            $(f(:labelpadding)),
            $(f(:labelrotation)),
            $(flip_label ? :(a.flip_ylabel) : false),
            _dim_ticks($(f(:ticks)), dim),
            $(f(:tickformat)),
            $(f(:ticksvisible)),
            $(f(:ticksize)),
            $(f(:tickwidth)),
            $(f(:tickalign)),
            $(f(:tickcolor)),
            $(f(:ticksmirrored)),
            $(f(:ticklabelsvisible)),
            $(f(:ticklabelsize)),
            $(f(:ticklabelcolor)),
            _resolve_font(fonts, $(f(:ticklabelfont))),
            $(f(:ticklabelpad)),
            $(f(:ticklabelspace)),
            $(f(:ticklabelrotation)),
            $(f(:ticklabelalign)),
            $(f(:minorticks)),
            $(f(:minorgridvisible)),
            $(f(:minorticksvisible)),
            $(f(:minorticksize)),
            $(f(:minortickwidth)),
            $(f(:minortickalign)),
            $(f(:minortickcolor)),
            flipped ? $(side(opposite, :visible)) : $(side(spine, :visible)),
            a.spinewidth,
            flipped ? $(side(opposite, :color)) : $(side(spine, :color)),
            $(f(:trimspine)),
        )
    end
end

# ── Drawing ──────────────────────────────────────────────────────────────────
"""
Pixel geometry of the axis line. `out` is the canvas direction pointing away
from the frame (+1 down/right, -1 up/left).
"""
struct LineAxisFrame
    position::Float64 # y of a horizontal axis, x of a vertical one
    from::Float64 # pixel of the lower data limit
    to::Float64
    out::Float64
end

function _line_axis_frame(st::LineAxisStyle, r::Rect2)::LineAxisFrame
    if st.horizontal
        a, b = r.x, r.x + r.w
        st.reversed && ((a, b) = (b, a))
        return LineAxisFrame(st.flipped ? r.y : r.y + r.h, a, b, st.flipped ? -1.0 : 1.0)
    end
    a, b = r.y + r.h, r.y
    st.reversed && ((a, b) = (b, a))
    return LineAxisFrame(st.flipped ? r.x + r.w : r.x, a, b, st.flipped ? 1.0 : -1.0)
end

"Pixel coordinate along the axis for data value `v`."
@inline function _tick_px(f::LineAxisFrame, scale::ScaleSpec, slo::Float64, shi::Float64, v::Float64)
    return f.from + (f.to - f.from) * (_apply_scale(scale, v) - slo) / (shi - slo)
end

"Line perpendicular to the axis at `along`, between two offsets from it."
function _perp_line!(
    ctx,
    horizontal::Bool,
    along::Float64,
    p1::Float64,
    p2::Float64,
)
    horizontal ? _vline!(ctx, along, p1, p2) : _hline!(ctx, p1, p2, along)
    return nothing
end

"Ticks start half a spine width out and extend `size`, shifted inward by `align`."
function _draw_tick_marks!(
    ctx,
    st::LineAxisStyle,
    f::LineAxisFrame,
    slo::Float64,
    shi::Float64,
    values::Vector{Float64},
    size::Float64,
    width::Float64,
    align::Float64,
    color::RGBA4,
    opposite::Float64, # position of the mirrored axis line
)
    _set_stroke!(ctx, color, width)
    start = 0.5 * st.spinewidth - align * size
    for v in values
        a = _tick_px(f, st.scale, slo, shi, v)
        p = f.position + f.out * start
        _perp_line!(ctx, st.horizontal, a, p, p + f.out * size)
        if st.ticksmirrored
            q = opposite - f.out * start
            _perp_line!(ctx, st.horizontal, a, q, q - f.out * size)
        end
    end
    return nothing
end

"Grid lines across the axis rect at `values`."
function _draw_grid_lines!(
    ctx,
    st::LineAxisStyle,
    r::Rect2,
    slo::Float64,
    shi::Float64,
    values::Vector{Float64},
    color::RGBA4,
    width::Float64,
    dash::DashSpec,
)
    isempty(values) && return nothing
    f = _line_axis_frame(st, r)
    _set_stroke!(ctx, color, width)
    pattern = _linestyle_pattern(dash.code, dash.pattern, width)
    isempty(pattern) || set_line_style!(ctx, pattern, Int64(0), Int64(0), 10.0)
    for v in values
        a = _tick_px(f, st.scale, slo, shi, v)
        st.horizontal ? _vline!(ctx, a, r.y, r.y + r.h) : _hline!(ctx, r.x, r.x + r.w, a)
    end
    set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
    return nothing
end

"""
Automatic tick label alignment (`calculate_real_ticklabel_align`) as
(horizontal, vertical) fractions: 0 = left/bottom, 1 = right/top.
"""
function _real_ticklabel_align(st::LineAxisStyle)::NTuple{2, Float64}
    isnan(st.ticklabelalign[1]) || return st.ticklabelalign
    rot = st.ticklabelrotation
    near = st.flipped ? 0.0 : 1.0 # the label edge facing the axis
    far = 1.0 - near
    if rot == 0.0
        return st.horizontal ? (0.5, near) : (near, 0.5)
    elseif isapprox(rot, pi / 2)
        return st.horizontal ? (near, 0.5) : (0.5, far)
    elseif isapprox(rot, -pi / 2)
        return st.horizontal ? (far, 0.5) : (0.5, near)
    elseif rot > 0.0
        return st.horizontal ? (near, near) : (near, 0.5)
    end
    return st.horizontal ? (far, near) : (near, 0.5)
end

function _draw_spine!(
    ctx,
    st::LineAxisStyle,
    f::LineAxisFrame,
    slo::Float64,
    shi::Float64,
    values::Vector{Float64},
)
    (st.spinevisible && st.spinewidth > 0.0) || return nothing
    dir = f.to >= f.from ? 1.0 : -1.0
    a = f.from - dir * 0.5 * st.spinewidth
    b = f.to + dir * 0.5 * st.spinewidth
    if length(values) >= 2
        st.trimspine[1] &&
            (a = _tick_px(f, st.scale, slo, shi, values[1]) - dir * 0.5 * st.tickwidth)
        st.trimspine[2] &&
            (b = _tick_px(f, st.scale, slo, shi, values[end]) + dir * 0.5 * st.tickwidth)
    end
    lo, hi = min(a, b), max(a, b)
    _set_stroke!(ctx, st.spinecolor, st.spinewidth)
    st.horizontal ? _hline!(ctx, lo, hi, f.position) : _vline!(ctx, f.position, lo, hi)
    return nothing
end

"Ticks, tick labels, axis label and spine of one dimension."
function _draw_line_axis!(
    ctx,
    st::LineAxisStyle,
    t::LineAxisTicks,
    r::Rect2,
    slo::Float64,
    shi::Float64,
)
    f = _line_axis_frame(st, r)
    opposite = st.horizontal ? (st.flipped ? r.y + r.h : r.y) : (st.flipped ? r.x : r.x + r.w)
    set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
    st.minorticksvisible && _draw_tick_marks!(
        ctx, st, f, slo, shi, t.minor, st.minorticksize, st.minortickwidth,
        st.minortickalign, st.minortickcolor, opposite,
    )
    st.ticksvisible && _draw_tick_marks!(
        ctx, st, f, slo, shi, t.values, st.ticksize, st.tickwidth, st.tickalign,
        st.tickcolor, opposite,
    )

    gap = st.spinewidth + _tickspace(st)
    if st.ticklabelsvisible
        font = st.ticklabelfont
        ha, va = _real_ticklabel_align(st)
        edge = f.position + f.out * (gap + st.ticklabelpad)
        for i in eachindex(t.values)
            a = _tick_px(f, st.scale, slo, shi, t.values[i])
            _draw_aligned_label!(
                ctx, t.labels[i], st.horizontal ? a : edge, st.horizontal ? edge : a,
                st.ticklabelsize, ha, va, st.ticklabelrotation, st.ticklabelcolor, font,
            )
        end
        gap += t.ticklabelspace + st.ticklabelpad
    end

    if st.labelvisible && !_is_blank(st.label)
        font = st.labelfont
        middle = 0.5 * (f.from + f.to)
        edge = f.position + f.out * (gap + st.labelpadding)
        lab = TickLabel(st.label, "")
        if isnan(st.labelrotation)
            near = st.flipped ? 0.0 : 1.0
            if st.horizontal
                _draw_aligned_label!(
                    ctx, lab, middle, edge, st.labelsize, 0.5, near, 0.0, st.labelcolor, font,
                )
            else
                rot = st.flip_vertical_label ? -pi / 2 : pi / 2
                va = st.flip_vertical_label ? near : 1.0 - near
                _draw_aligned_label!(
                    ctx, lab, edge, middle, st.labelsize, 0.5, va, rot, st.labelcolor, font,
                )
            end
        else
            # Explicit rotation: centered, pushed out by half its rotated extent.
            ew, eh = _label_extent(st)
            edge += f.out * 0.5 * (st.horizontal ? eh : ew)
            _draw_aligned_label!(
                ctx, lab, st.horizontal ? middle : edge, st.horizontal ? edge : middle,
                st.labelsize, 0.5, 0.5, st.labelrotation, st.labelcolor, font,
            )
        end
    end
    return nothing
end

"""
Draw a label with fractional alignment. Alignment applies to the unrotated text
box, which is then rotated counter-clockwise about the anchor (Makie semantics).
Text is placed on its baseline from the font tables: browsers disagree about the
canvas `top` and `middle` baselines.
"""
function _draw_aligned_label!(
    ctx,
    lab::TickLabel,
    x::Float64,
    y::Float64,
    size::Float64,
    ha::Float64,
    va::Float64,
    rot::Float64,
    color::RGBA4,
    font::FontSpec,
)
    asc, desc = _label_vertical_extent(lab, size, font)
    dy = va * asc - (1.0 - va) * desc
    # The canvas aligns plain text itself, with the browser's own kerning.
    native = isempty(lab.sup) && (ha == 0.0 || ha == 0.5 || ha == 1.0)
    hcode = native ? Int64(round(2.0 * ha)) : Int64(0)
    dx = native ? 0.0 : -ha * _label_advance_width(lab, size, font)
    turned = rot != 0.0
    if turned
        save(ctx)
        translate(ctx, x, y)
        rotate(ctx, -rot)
    end
    ox, oy = turned ? (dx, dy) : (x + dx, y + dy)
    if isempty(lab.sup) && !_is_rich(lab.text) && '\n' in lab.text
        for (k, line) in enumerate(_split_lines(lab.text))
            _text!(
                ctx, line, ox, oy + Float64(k - 1) * _line_pitch(lab.text, size, font), size, hcode, Int64(0), color,
                font.weight, font.family, font.italic,
            )
        end
        turned && restore(ctx)
        return nothing
    end
    _text!(
        ctx, lab.text, ox, oy, size, hcode, Int64(0), color, font.weight, font.family,
        font.italic,
    )
    if !isempty(lab.sup)
        sup = SUP_SCALE * size
        ox += _string_advance_width(lab.text, size, font) + SUP_NUDGE * sup
        _text!(
            ctx, lab.sup, ox, oy - SUP_RAISE * size, sup, Int64(0), Int64(0), color,
            font.weight, font.family, font.italic,
        )
    end
    turned && restore(ctx)
    return nothing
end
