# textlabel!, tooltip!, annotation! and pathtext!, ported from Makie v0.24.17
# src/basic_recipes/{textlabel,tooltip,annotation,pathtext}.jl. License: MIT (see VENDORED.md).
# Their layout depends on the size of the text on screen, so it happens while drawing.

"Bounds (x0, x1, y0, y1) of a text around its anchor, in pixels with y up."
function _text_bounds(
    s::String, size::Float64, font::FontSpec, ha::Float64, va::Float64, rot::Float64,
    lineheight::Float64,
)::NTuple{4, Float64}
    lines = _split_lines(s)
    w = 0.0
    for l in lines
        w = max(w, _string_advance_width(l, size, font))
    end
    asc = _line_extent(lines[1], size, font)[1]
    desc = _line_extent(lines[end], size, font)[2]
    h = asc + desc + Float64(length(lines) - 1) * _line_pitch(s, size, font) * lineheight
    x0 = -ha * w
    y0 = isnan(va) ? -desc : -va * h
    rot == 0.0 && return (x0, x0 + w, y0, y0 + h)
    sn, cs = sincos(rot)
    bx0 = by0 = Inf
    bx1 = by1 = -Inf
    for (x, y) in ((x0, y0), (x0 + w, y0), (x0 + w, y0 + h), (x0, y0 + h))
        u, v = cs * x - sn * y, sn * x + cs * y
        bx0, bx1, by0, by1 = min(bx0, u), max(bx1, u), min(by0, v), max(by1, v)
    end
    return (bx0, bx1, by0, by1)
end

"Text positions given as points, coordinates or `(text, point)` pairs."
_label_args(t::Tuple{<:_P2}, text) = (Float64[t[1][1]], Float64[t[1][2]], text)
_label_args(t::Tuple{<:AbstractVector{<:_P2}}, text) = (_xs(t[1]), _ys(t[1]), text)
_label_args(t::Tuple{Real, Real}, text) = (Float64[t[1]], Float64[t[2]], text)
_label_args(t::Tuple{<:AbstractVector{<:Real}, <:AbstractVector{<:Real}}, text) =
    (_f64vec(t[1]), _f64vec(t[2]), text)
_label_args(t::Tuple{<:_P2, <:_AnyText}, text) = (Float64[t[1][1]], Float64[t[1][2]], t[2])
_label_args(t::Tuple{<:AbstractVector{<:_P2}, <:AbstractVector}, text) = (_xs(t[1]), _ys(t[1]), t[2])
_label_args(t::Tuple{Real, Real, <:_AnyText}, text) = (Float64[t[1]], Float64[t[2]], t[3])
_label_args(t::Tuple{<:AbstractVector{<:Real}, <:AbstractVector{<:Real}, <:AbstractVector}, text) =
    (_f64vec(t[1]), _f64vec(t[2]), t[3])
_label_args(t::Tuple{<:AbstractVector{<:Tuple{<:_AnyText, <:_P2}}}, text) = (
    Float64[Float64(p[2][1]) for p in t[1]], Float64[Float64(p[2][2]) for p in t[1]],
    String[_text_string(p[1]) for p in t[1]],
)

function _text_part(
    ax, x::Vector{Float64}, y::Vector{Float64}, text, (color, colors)::Tuple{RGBA4, Vector{RGBA4}},
    (size, sizes)::Tuple{Float64, Vector{Float64}}, font::FontSpec, align,
    (rotation, rotations)::Tuple{Float64, Vector{Float64}}, justification, lineheight::Float64, st::PlotStyle,
)::TextPlot
    n = length(x)
    strs = text isa AbstractVector ? String[_text_string(s) for s in text] : fill(_text_string(text), n)
    p = TextPlot(
        x, y, strs, color, size, font.weight, font.family, font.italic, Int64(0), Int64(0),
        rotation, 0.0, 0.0, "", colors, sizes, rotations, _aligns(align),
        NTuple{2, Float64}[], st,
    )
    p.justification = justification isa Unset ? NaN : _halign_fraction(justification)
    p.lineheight = lineheight
    return p
end

# ── textlabel! ───────────────────────────────────────────────────────────────
const LABEL_RECT = Int64(0) # rounded rectangle
const LABEL_POINTS = Int64(1) # outline scaled to the text
const LABEL_FIXED = Int64(2) # outline as given, around the anchor
const LABEL_TIP = Int64(3) # rectangle with a triangle (tooltip)

_shape_code(::Rect2) = LABEL_RECT
_shape_code(::Function) = LABEL_FIXED
_shape_code(_) = LABEL_POINTS
_shape_points(r::Rect2) =
    NTuple{2, Float64}[(r.x, r.y), (r.x + r.w, r.y), (r.x + r.w, r.y + r.h), (r.x, r.y + r.h)]
_shape_points(c::Circle) = NTuple{2, Float64}[(Float64(p[1]), Float64(p[2])) for p in _ring(c)]
_shape_points(p::Polygon) = _shape_points(p.exterior)
_shape_points(v::AbstractVector{<:_P2}) = NTuple{2, Float64}[(Float64(p[1]), Float64(p[2])) for p in v]
function _shape_points(p::BezierPath)
    x, y = _path_points(p)
    return NTuple{2, Float64}[(x[i], y[i]) for i in eachindex(x) if !isnan(x[i])]
end
_shape_points(::Function) = NTuple{2, Float64}[]

"""
    textlabel!(ax, positions; text, background_color = :white, strokecolor = :black,
               strokewidth = 1, padding = 4, cornerradius = 5, shape, text_color, text_align, ...)
    textlabel!(ax, position, text; ...)

Text on a background box, drawn on top of the other plots.
"""
textlabel!(ax::Axis, a; text = "", kwargs...) = _textlabel!(ax, _label_args((a,), text)...; kwargs...)
textlabel!(ax::Axis, a, b; text = "", kwargs...) = _textlabel!(ax, _label_args((a, b), text)...; kwargs...)
textlabel!(ax::Axis, a, b, c; text = "", kwargs...) = _textlabel!(ax, _label_args((a, b, c), text)...; kwargs...)
function _textlabel!(
    ax::Axis, x::Vector{Float64}, y::Vector{Float64}, content;
    background_color = :white,
    strokecolor = :black,
    strokewidth::Real = 1.0,
    linestyle = :solid,
    text_color = nothing,
    font = :regular,
    text_align = (:center, :center),
    text_rotation = 0.0,
    text_alpha::Real = 1.0,
    text_strokecolor = CLEAR,
    text_strokewidth = 0.0,
    fontsize = nothing,
    justification = automatic,
    lineheight::Real = 1.0,
    offset = (0.0, 0.0),
    word_wrap_width::Real = -1.0,
    shape = Rect2(0.0, 0.0, 1.0, 1.0),
    shape_limits::Rect2 = Rect2(0.0, 0.0, 1.0, 1.0),
    padding = 4.0,
    keep_aspect::Bool = false,
    cornerradius::Real = 5.0,
    cornervertices::Integer = 10,
    draw_on_top::Bool = true,
    text_glowwidth::Real = 0.0,
    text_glowcolor = CLEAR,
    fonts = nothing,
    shading = nothing,
    stroke_alpha = nothing, # in Makie's list, but unused there too
    label = "",
    kwargs...,
)
    st = _style(ax, :TextLabel; kwargs...)
    th = getfield(ax, :theme)
    c, cols = _text_colors(ax, :TextLabel, :text_color, st, text_color, th.textcolor)
    t = _text_part(
        ax, x, y, content,
        (_faded(c, Float64(text_alpha)), RGBA4[_faded(q, Float64(text_alpha)) for q in cols]),
        _text_sizes(ax, :TextLabel, fontsize), _text_font(ax, font, fonts), text_align,
        _rotation(text_rotation), justification, Float64(lineheight), copy_style(st),
    )
    offset isa AbstractVector ?
        (t.offsets = NTuple{2, Float64}[(Float64(o[1]), Float64(o[2])) for o in offset]) :
        ((t.offset_x, t.offset_y) = (Float64(offset[1]), Float64(offset[2])))
    t.strokecolor, t.strokewidth =
        _outline!(ax, :TextLabel, getfield(t, :style), text_strokecolor, text_strokewidth, CLEAR, 0.0)
    t.glowwidth, t.glowcolor = Float64(text_glowwidth), _color(text_glowcolor)
    t.wrap = Float64(word_wrap_width)
    p = LabelPlot(
        t, _faded(_fill_color(ax, :TextLabel, :background_color, st, background_color), st.cmap.alpha),
        _faded(_part_color(ax, :TextLabel, :strokecolor, st, strokecolor, CLEAR), st.cmap.alpha), Float64(strokewidth),
        attr_convert(Val{:Dash}(), linestyle), attr_convert(Val{:Sides}(), padding),
        _shape_code(shape), _shape_points(shape), shape_limits, keep_aspect, Float64(cornerradius),
        Int64(cornervertices), Vector{_Pt}[], PLACE_ABOVE, 0.5, 0.0, draw_on_top, _label!(st, label), st,
    )
    if shape isa Function
        for i in eachindex(x) # the box of the text does not depend on the axis
            b = _label_box(p, i)
            pts = shape(Vec2d(b[1], b[3]), Vec2d(b[2] - b[1], b[4] - b[3]))
            push!(p.outlines, _shape_points(pts))
        end
    end
    push!(ax.labels, p)
    _push_plot!(ax, PLOT_LABEL, Int64(length(ax.labels)))
    return p
end

"Padded box of label `i` around its anchor, pixels with y up."
function _label_box(p::LabelPlot, i::Int64)::NTuple{4, Float64}
    t = getfield(p, :text)
    ha, va = _each_or(t.aligns, i, (0.5, 0.5))
    font = FontSpec(t.font_family, t.font_weight, t.font_italic)
    b = _text_bounds(
        _wrapped(t, i), _each_or(t.fontsizes, i, t.fontsize), font, ha, va, _each_or(t.rotations, i, t.rotation),
        t.lineheight,
    )
    dx, dy = _each_or(t.offsets, i, (t.offset_x, t.offset_y))
    l, r, bt, tp = p.padding
    s = _outline_width(t, i) + t.glowwidth
    return (b[1] + dx - l - s, b[2] + dx + r + s, b[3] + dy - bt - s, b[4] + dy + tp + s)
end

function _rounded_ring(x0::Float64, y0::Float64, w::Float64, h::Float64, radius::Float64, n::Int64)::Vector{_Pt}
    r = min(0.5 * w, 0.5 * h, radius)
    out = _Pt[]
    corners = (
        (x0 + w - r, y0 + h - r, 0.0), (x0 + r, y0 + h - r, 0.5 * pi), (x0 + r, y0 + r, pi),
        (x0 + w - r, y0 + r, 1.5 * pi),
    )
    for (k, (cx, cy, a0)) in enumerate(corners)
        touching = isodd(k) ? 0.5 * w == r : 0.5 * h == r
        for j in 0:(touching ? n - 2 : n - 1)
            a = a0 + 0.5 * pi * Float64(j) / Float64(n - 1)
            push!(out, (cx + r * cos(a), cy + r * sin(a)))
        end
    end
    return out
end

"Outline of label `i` around its anchor, pixels with y up."
function _label_outline(p::LabelPlot, i::Int64)::Vector{_Pt}
    p.shape == LABEL_FIXED && return p.outlines[i]
    x0, x1, y0, y1 = _label_box(p, i)
    w, h = x1 - x0, y1 - y0
    if p.shape == LABEL_TIP
        s, a = p.tip_size, p.tip_align
        p.placement == PLACE_LEFT && return _Pt[
            (x0, y0), (x0, y1), (x1, y1), (x1, y0 + a * h + 0.5 * s), (x1 + s, y0 + a * h),
            (x1, y0 + a * h - 0.5 * s), (x1, y0),
        ]
        p.placement == PLACE_RIGHT && return _Pt[
            (x0, y0), (x0, y0 + a * h - 0.5 * s), (x0 - s, y0 + a * h), (x0, y0 + a * h + 0.5 * s),
            (x0, y1), (x1, y1), (x1, y0),
        ]
        p.placement == PLACE_BELOW && return _Pt[
            (x0, y0), (x0, y1), (x0 + a * w - 0.5 * s, y1), (x0 + a * w, y1 + s),
            (x0 + a * w + 0.5 * s, y1), (x1, y1), (x1, y0),
        ]
        return _Pt[
            (x0, y0), (x0, y1), (x1, y1), (x1, y0), (x0 + a * w + 0.5 * s, y0), (x0 + a * w, y0 - s),
            (x0 + a * w - 0.5 * s, y0),
        ]
    end
    lim = p.shape_limits
    sx, sy = w / lim.w, h / lim.h
    p.keep_aspect && (sx = sy = max(sx, sy))
    tx = 0.5 * (x0 + x1) - sx * (lim.x + 0.5 * lim.w)
    ty = 0.5 * (y0 + y1) - sy * (lim.y + 0.5 * lim.h)
    pts = _Pt[(tx + sx * q[1], ty + sy * q[2]) for q in p.points]
    if p.shape == LABEL_RECT && p.radius > 0.0
        a, b = pts[1], pts[3]
        return _rounded_ring(a[1], a[2], b[1] - a[1], b[2] - a[2], p.radius, p.corner_points)
    end
    return pts
end

function _draw_labels!(ctx, t::AxisTransform, p::LabelPlot)
    p.visible || return nothing
    txt = getfield(p, :text)
    for i in eachindex(txt.x)
        x, y = px_x(t, txt.x[i]), px_y(t, txt.y[i])
        (isfinite(x) && isfinite(y) && i <= length(txt.texts)) || continue
        ring = _Pt[(x + q[1], y - q[2]) for q in _label_outline(p, Int64(i))]
        _fill_rings!(ctx, p, Vector{_Pt}[ring], p.color, p.strokecolor, p.strokewidth, p.dash)
    end
    _draw_text_plot!(ctx, t, txt)
    return nothing
end

# ── tooltip! ─────────────────────────────────────────────────────────────────
function _placement(v::Symbol)::Int64
    v === :left && return PLACE_LEFT
    v === :right && return PLACE_RIGHT
    (v === :below || v === :down || v === :bottom) && return PLACE_BELOW
    (v === :above || v === :up || v === :top) && return PLACE_ABOVE
    error("tooltip placement must be :above, :below, :left or :right")
end

"""
    tooltip!(ax, position, text; placement = :above, offset = 10, align = 0.5,
             backgroundcolor = :white, triangle_size = 7, outline_color = :black, ...)

A text box with a small triangle that points at `position`.
"""
tooltip!(ax::Axis, a; text = "", kwargs...) = _tooltip!(ax, _label_args((a,), text)...; kwargs...)
tooltip!(ax::Axis, a, b; text = "", kwargs...) = _tooltip!(ax, _label_args((a, b), text)...; kwargs...)
tooltip!(ax::Axis, a, b, c; text = "", kwargs...) = _tooltip!(ax, _label_args((a, b, c), text)...; kwargs...)
function _tooltip!(
    ax::Axis, x::Vector{Float64}, y::Vector{Float64}, content;
    offset::Real = 10.0,
    placement::Symbol = :above,
    align::Real = 0.5,
    textpadding = (5.0, 5.0, 3.0, 3.0),
    textcolor = nothing,
    fontsize = nothing,
    font = :regular,
    strokewidth = 0.0,
    strokecolor = :white,
    justification = :left,
    backgroundcolor = :white,
    triangle_size::Real = 7.0,
    outline_color = :black,
    outline_linewidth::Real = 1.0,
    outline_linestyle = :solid,
    xautolimits::Bool = false,
    yautolimits::Bool = false,
    zautolimits = nothing,
    kwargs...,
)
    th = getfield(ax, :theme)
    place = _placement(placement)
    l, r, b, t = attr_convert(Val{:Sides}(), textpadding)
    a, o, s = Float64(align), Float64(offset), Float64(triangle_size)
    at = place == PLACE_LEFT ? (1.0, a) : place == PLACE_RIGHT ? (0.0, a) :
        place == PLACE_BELOW ? (a, 1.0) : (a, 0.0)
    move = place == PLACE_LEFT ? (-o - r - s, b - a * (b + t)) :
        place == PLACE_RIGHT ? (o + l + s, b - a * (b + t)) :
        place == PLACE_BELOW ? (l - a * (l + r), -o - t - s) : (l - a * (l + r), o + b + s)
    p = _textlabel!(
        ax, x, y, content; padding = (l, r, b, t), justification, text_align = at, offset = move,
        fontsize = fontsize isa Unset ? _num(ax, :Tooltip, :fontsize, nothing, th.fontsize) : fontsize, font,
        draw_on_top = false,
        text_color = textcolor isa Unset ? _col(ax, :Tooltip, :textcolor, nothing, th.textcolor) : textcolor,
        text_strokewidth = strokewidth, text_strokecolor = strokecolor,
        background_color = backgroundcolor, strokewidth = outline_linewidth,
        strokecolor = outline_color, linestyle = outline_linestyle, miter_limit = pi / 18,
        xautolimits, yautolimits, kwargs...,
    )
    p.shape = LABEL_TIP
    p.placement, p.tip_align, p.tip_size = place, a, s
    return p
end

# ── pathtext! ────────────────────────────────────────────────────────────────
const _GAUSS8 = (
    (0.181341891689181, 0.4082826787521751), (0.181341891689181, 0.5917173212478249),
    (0.15685332293894365, 0.2372337950418355), (0.15685332293894365, 0.7627662049581645),
    (0.11119051722668723, 0.10166676130026867), (0.11119051722668723, 0.8983332386997313),
    (0.05061426814518813, 0.01985507175123188), (0.05061426814518813, 0.9801449282487681),
)

"A line (`curved = false`) or cubic piece of a path, with its length moved sideways by the offset."
struct PathPiece
    curved::Bool
    p0::_Pt
    p1::_Pt
    p2::_Pt
    p3::_Pt
    len::Float64
    stop::Float64 # length of the path up to here
    part::Int64
end
_piece_slope(s::PathPiece, t::Float64)::_Pt = (
    3.0 * ((1.0 - t)^2 * (s.p1[1] - s.p0[1]) + 2.0 * (1.0 - t) * t * (s.p2[1] - s.p1[1]) + t^2 * (s.p3[1] - s.p2[1])),
    3.0 * ((1.0 - t)^2 * (s.p1[2] - s.p0[2]) + 2.0 * (1.0 - t) * t * (s.p2[2] - s.p1[2]) + t^2 * (s.p3[2] - s.p2[2])),
)
function _piece_length(s::PathPiece, d::Float64, t1::Float64)::Float64
    total = 0.0
    for (w, node) in _GAUSS8
        t = node * t1
        a = _piece_slope(s, t)
        speed = hypot(a[1], a[2])
        if d != 0.0 && speed > 1.0e-12
            bx = 6.0 * ((1.0 - t) * (s.p2[1] - 2.0 * s.p1[1] + s.p0[1]) + t * (s.p3[1] - 2.0 * s.p2[1] + s.p1[1]))
            by = 6.0 * ((1.0 - t) * (s.p2[2] - 2.0 * s.p1[2] + s.p0[2]) + t * (s.p3[2] - 2.0 * s.p2[2] + s.p1[2]))
            speed *= abs(1.0 - d * (a[1] * by - a[2] * bx) / speed^3)
        end
        total += w * speed
    end
    return total * t1
end

"Split a path in pixels into measured pieces."
function _path_pieces(commands::Vector{PathCommand}, d::Float64)::Vector{PathPiece}
    out = PathPiece[]
    last = (0.0, 0.0)
    part = Int64(0)
    total = 0.0
    for c in commands
        if c.code == PATH_MOVE
            last = (c.v[1], c.v[2])
            part += 1
            continue
        end
        curved = c.code == PATH_CURVE
        q1 = (c.v[1], c.v[2])
        q2, q3 = curved ? ((c.v[3], c.v[4]), (c.v[5], c.v[6])) : ((0.0, 0.0), (0.0, 0.0))
        s = PathPiece(curved, last, q1, q2, q3, 0.0, 0.0, part)
        len = curved ? _piece_length(s, d, 1.0) : hypot(q1[1] - last[1], q1[2] - last[2])
        last = curved ? q3 : q1
        len > 0.0 || continue
        total += len
        push!(out, PathPiece(curved, s.p0, s.p1, s.p2, s.p3, len, total, part))
    end
    return out
end

"Position and direction at length `s`: (x, y, dx, dy, part); `part` is 0 past the end."
function _path_at(pieces::Vector{PathPiece}, s::Float64, d::Float64)
    s < 0.0 && return (0.0, 0.0, 1.0, 0.0, Int64(0))
    for p in pieces
        p.stop < s && continue
        at = s - (p.stop - p.len)
        if !p.curved
            ux, uy = (p.p1[1] - p.p0[1]) / p.len, (p.p1[2] - p.p0[2]) / p.len
            return (p.p0[1] + at * ux - d * uy, p.p0[2] + at * uy + d * ux, ux, uy, p.part)
        end
        lo, hi = 0.0, 1.0
        for _ in 1:20
            mid = 0.5 * (lo + hi)
            _piece_length(p, d, mid) < at ? (lo = mid) : (hi = mid)
        end
        t = at <= 0.0 ? 0.0 : at >= p.len ? 1.0 : 0.5 * (lo + hi)
        a = _piece_slope(p, t)
        speed = hypot(a[1], a[2])
        ux, uy = speed < 1.0e-12 ? (1.0, 0.0) : (a[1] / speed, a[2] / speed)
        return (
            _cubic(t, p.p0[1], p.p1[1], p.p2[1], p.p3[1]) - d * uy,
            _cubic(t, p.p0[2], p.p1[2], p.p2[2], p.p3[2]) + d * ux, ux, uy, p.part,
        )
    end
    return (0.0, 0.0, 1.0, 0.0, Int64(0))
end

"A straight-sided path moved sideways, with its corners kept sharp (as Makie does)."
function _offset_corners(c::Vector{PathCommand}, d::Float64)::Vector{PathCommand}
    out = copy(c)
    normal(i) = (
        dx = c[i + 1].v[1] - c[i].v[1]; dy = c[i + 1].v[2] - c[i].v[2]; l = hypot(dx, dy);
        l == 0.0 ? (0.0, 0.0) : (-dy / l, dx / l)
    )
    for i in eachindex(c)
        before = i > 1 && c[i].code != PATH_MOVE ? normal(i - 1) : (0.0, 0.0)
        after = i < length(c) && c[i + 1].code != PATH_MOVE ? normal(i) : (0.0, 0.0)
        n = before == (0.0, 0.0) ? after : before
        k = d
        if before != (0.0, 0.0) && after != (0.0, 0.0)
            q = 1.0 + before[1] * after[1] + before[2] * after[2]
            if q >= 1.0e-3
                n = (before[1] + after[1], before[2] + after[2])
                k = d / q
            end
        end
        out[i] = PathCommand(c[i].code, (c[i].v[1] + k * n[1], c[i].v[2] + k * n[2], 0.0, 0.0, 0.0, 0.0, 0.0))
    end
    return out
end

"Draw text along `path`, which is in pixels with y up; `(ox, oy)` is its origin on the canvas."
function _draw_along_path!(
    ctx, path::Vector{PathCommand}, curved::Bool, s::String, size::Float64, font::FontSpec,
    ha::Float64, valign::Int64, offset::Float64, color::RGBA4, colors::Vector{RGBA4}, ox::Float64,
    oy::Float64,
)
    asc, desc = _font_extent(font)
    d = offset + size * (valign == 1 ? desc : valign == 2 ? -asc : valign == 3 ? -0.5 * (asc - desc) : 0.0)
    pieces = curved ? _path_pieces(path, d) : _path_pieces(d == 0.0 ? path : _offset_corners(path, d), 0.0)
    curved || (d = 0.0)
    isempty(pieces) && return nothing
    spans, width = _is_rich(s) ? _layout_rich(s, size, font) :
        (PlacedSpan[PlacedSpan(_span(SPAN_TEXT, s), 0.0, 0.0, size, font)], _string_advance_width(s, size, font))
    start = ha * (pieces[end].stop - width)
    k = 0
    for sp in spans
        x = start + sp.x
        c = isnan(sp.span.color[1]) ? color : sp.span.color
        for ch in sp.span.text
            k += 1
            glyph = string(ch)
            adv = _string_advance_width(glyph, sp.size, sp.font)
            a = _path_at(pieces, x, d)
            a[5] == 0 && return nothing
            b = _path_at(pieces, x + adv, d)
            ux, uy = a[3], a[4]
            if b[5] == a[5]
                l = hypot(b[1] - a[1], b[2] - a[2])
                l > 1.0e-6 && ((ux, uy) = ((b[1] - a[1]) / l, (b[2] - a[2]) / l))
            end
            _draw_text_at!(
                ctx, glyph, ox + a[1] - sp.y * uy, oy - a[2] - sp.y * ux, sp.size, 0.0, NaN, atan(uy, ux),
                _each_or(colors, k, c), sp.font,
            )
            x += adv
        end
    end
    return nothing
end

"""
    pathtext!(ax, path; text, fontsize, color, align = (:left, :baseline), offset = 0, space = :data)

Text that follows a line of points or a [`BezierPath`](@ref).
"""
function pathtext!(ax::Axis, path::BezierPath; kwargs...)
    c = _plain_path(path)
    return _pathtext!(ax, c, any(q -> q.code == PATH_CURVE, c); kwargs...)
end
pathtext!(ax::Axis, points::AbstractVector{<:_P2}; kwargs...) =
    pathtext!(ax, _xs(points), _ys(points); kwargs...)
function pathtext!(ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}; kwargs...)
    c = PathCommand[]
    move = true
    for i in eachindex(x)
        if isnan(x[i]) || isnan(y[i])
            move = true
        else
            push!(c, move ? MoveTo(x[i], y[i]) : LineTo(x[i], y[i]))
            move = false
        end
    end
    return _pathtext!(ax, c, false; kwargs...)
end
_path_valign(v::Symbol)::Int64 = v === :baseline ? 0 : v === :bottom ? 1 : v === :top ? 2 : v === :center ? 3 :
    error("pathtext: vertical alignment must be :baseline, :bottom, :center or :top")
function _pathtext!(
    ax::Axis, path::Vector{PathCommand}, curved::Bool;
    text = "",
    color = nothing,
    font = :regular,
    fontsize = nothing,
    align = (:left, :baseline),
    offset::Real = 0.0,
    space::Symbol = :data,
    kwargs...,
)
    st = _style(ax, :PathText; kwargs...)
    th = getfield(ax, :theme)
    s = _text_string(text)
    any(b -> b == UInt8('\n'), codeunits(s)) && error("pathtext does not support line breaks")
    c, cols = color isa Unset ? (_col(ax, :PathText, :color, nothing, th.textcolor), RGBA4[]) :
        _plot_colors!(ax, :PathText, false, st, color)
    p = PathTextPlot(
        path, curved, space === :pixel, s, _faded(c, st.cmap.alpha), cols,
        _num(ax, :PathText, :fontsize, fontsize, th.fontsize), _text_font(ax, font),
        _halign_fraction(align[1]), _path_valign(align[2]), Float64(offset), st,
    )
    push!(ax.pathtexts, p)
    _push_plot!(ax, PLOT_PATHTEXT, Int64(length(ax.pathtexts)))
    return p
end

function _draw_path_text!(ctx, t::AxisTransform, p::PathTextPlot)
    p.visible || return nothing
    oy = t.ry + t.rh
    path = p.pixel_space ? p.path : PathCommand[_projected(c, t) for c in p.path]
    _draw_along_path!(
        ctx, path, p.curved, p.text, p.fontsize, p.font, p.halign, p.valign, p.offset, p.color,
        p.colors, t.rx, oy,
    )
    return nothing
end
"A path command in pixels from the lower left corner of the axis, y up."
function _projected(c::PathCommand, t::AxisTransform)::PathCommand
    x(v) = px_x(t, v) - t.rx
    y(v) = t.ry + t.rh - px_y(t, v)
    v = c.v
    c.code == PATH_CURVE && return CurveTo(x(v[1]), y(v[2]), x(v[3]), y(v[4]), x(v[5]), y(v[6]))
    return PathCommand(c.code, (x(v[1]), y(v[2]), 0.0, 0.0, 0.0, 0.0, 0.0))
end
function data_limits(p::PathTextPlot)
    p.pixel_space && return (Inf, -Inf, Inf, -Inf)
    return _path_bounds(BezierPath(p.path))
end

# ── annotation! ──────────────────────────────────────────────────────────────
"Paths, arrow heads and styles for [`annotation!`](@ref)."
baremodule Ann
    module Paths
        struct Line end
        struct Corner end
        struct Arc
            height::Float64 # 1 is a half circle, negative bends the other way
        end
        Arc(; height::Real = 0.5) = Arc(Float64(height))
    end
    module Arrows
        struct Line{C, W}
            length::Float64
            angle::Float64
            color::C
            linewidth::W
        end
        Line(; length::Real = 8.0, angle::Real = deg2rad(60), color = nothing, linewidth = nothing) =
            Line(Float64(length), Float64(angle), color, linewidth)
        struct Head{C}
            length::Float64
            angle::Float64
            color::C
            notch::Float64
        end
        Head(; length::Real = 8.0, angle::Real = deg2rad(60), color = nothing, notch::Real = 0.0) =
            Head(Float64(length), Float64(angle), color, Float64(notch))
    end
    module Styles
        using ..Arrows: Arrows
        struct Line end
        struct LineArrow{H, T}
            head::H
            tail::T
        end
        LineArrow(; head = Arrows.Line(), tail = nothing) = LineArrow(head, tail)
        "Another style with text along the line."
        struct WithText{S, T, A, C}
            style::S
            text::T
            fontsize::Float64
            align::A
            offset::Float64
            color::C
        end
        WithText(style; text = "", fontsize::Real = 12.0, align = (:center, :bottom), offset::Real = 4.0, color = nothing) =
            WithText(style, text, Float64(fontsize), align, Float64(offset), color)
    end
end

_arrow_end(::Nothing) = ArrowEnd(Int64(0), 0.0, 0.0, 0.0, _NO_COLOR, NaN)
_arrow_end(l::Ann.Arrows.Line) =
    ArrowEnd(Int64(1), l.length, l.angle, 0.0, _span_color(l.color), _or(l.linewidth, NaN))
_arrow_end(h::Ann.Arrows.Head) =
    ArrowEnd(Int64(2), h.length, h.angle, h.notch, _span_color(h.color), NaN)
_arrow_ends(::Union{Unset, Ann.Styles.Line}) = (_arrow_end(nothing), _arrow_end(nothing))
_arrow_ends(s::Ann.Styles.LineArrow) = (_arrow_end(s.head), _arrow_end(s.tail))
_arrow_ends(s::Ann.Styles.WithText) = _arrow_ends(s.style)
_path_kind(::Ann.Paths.Line) = (Int64(0), 0.0)
_path_kind(::Ann.Paths.Corner) = (Int64(1), 0.0)
_path_kind(a::Ann.Paths.Arc) = abs(a.height) < 1.0e-4 ? (Int64(0), 0.0) : (Int64(2), a.height)
_line_text(style, color::RGBA4) = ("", 12.0, 0.5, Int64(1), 0.0, color)
_line_text(s::Ann.Styles.WithText, color::RGBA4) = (
    _text_string(s.text), s.fontsize, _halign_fraction(s.align[1]), _path_valign(s.align[2]), s.offset,
    s.color === nothing ? color : _color(s.color),
)

"""
    annotation!(ax, x_target, y_target; text)
    annotation!(ax, x_label, y_label, x_target, y_target; text, path = Ann.Paths.Line(),
                style = Ann.Styles.LineArrow(), labelspace = :relative_pixel, shrink = (5, 7), ...)

Labels joined to points. Label positions are pixels from the target, or data with
`labelspace = :data`. Without label positions, labels are placed so that they do not overlap.
"""
annotation!(ax::Axis, x::Real, y::Real; kwargs...) =
    _annotation!(ax, [NaN], [NaN], Float64[x], Float64[y]; kwargs...)
annotation!(ax::Axis, p::_P2; kwargs...) = annotation!(ax, p[1], p[2]; kwargs...)
annotation!(ax::Axis, x::Real, y::Real, x2::Real, y2::Real; kwargs...) =
    _annotation!(ax, Float64[x], Float64[y], Float64[x2], Float64[y2]; kwargs...)
annotation!(ax::Axis, p::_P2, q::_P2; kwargs...) = annotation!(ax, p[1], p[2], q[1], q[2]; kwargs...)
annotation!(ax::Axis, v::AbstractVector{<:_P2}; kwargs...) =
    _annotation!(ax, fill(NaN, length(v)), fill(NaN, length(v)), _xs(v), _ys(v); kwargs...)
annotation!(ax::Axis, v::AbstractVector{<:_P2}, w::AbstractVector{<:_P2}; kwargs...) =
    _annotation!(ax, _xs(v), _ys(v), _xs(w), _ys(w); kwargs...)
annotation!(ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}; kwargs...) =
    _annotation!(ax, fill(NaN, length(x)), fill(NaN, length(x)), _f64vec(x), _f64vec(y); kwargs...)
annotation!(
    ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, x2::AbstractVector{<:Real},
    y2::AbstractVector{<:Real}; kwargs...,
) = _annotation!(ax, _f64vec(x), _f64vec(y), _f64vec(x2), _f64vec(y2); kwargs...)
function _annotation!(
    ax::Axis, lx::Vector{Float64}, ly::Vector{Float64}, x::Vector{Float64}, y::Vector{Float64};
    text = "",
    textcolor = nothing,
    color = nothing,
    font = :regular,
    fontsize = nothing,
    align = (:center, :center),
    justification = automatic,
    lineheight::Real = 1.0,
    path = Ann.Paths.Line(),
    style = automatic,
    shrink = (5.0, 7.0),
    clipstart = automatic,
    maxiter = automatic,
    labelspace::Symbol = :relative_pixel,
    linewidth::Real = 1.0,
    algorithm = nothing,
    fonts = nothing,
    kwargs...,
)
    labelspace in (:relative_pixel, :data, :pixel, :relative, :clip) ||
        error("annotation: labelspace must be :relative_pixel or :data")
    st = _style(ax, :Annotation; kwargs...)
    th = getfield(ax, :theme)
    c = color isa Unset ? _linecolor(ax, :Annotation, :color, color) : _part_color(ax, :Annotation, :color, st, color, CLEAR)
    t = _text_part(
        ax, x, y, text, _text_colors(ax, :Annotation, :textcolor, st, textcolor isa Unset ? color : textcolor, c),
        _text_sizes(ax, :Annotation, fontsize), _text_font(ax, font, fonts), align, (0.0, Float64[]),
        justification, Float64(lineheight), copy_style(st),
    )
    head, tail = _arrow_ends(style)
    kind, height = _path_kind(path)
    p = AnnotationPlot(
        t, lx, ly, labelspace !== :relative_pixel, c, Float64(linewidth), kind, height, head, tail,
        (Float64(shrink[1]), Float64(shrink[2])),
        clipstart isa Rect2 ? clipstart : Rect2(NaN, NaN, NaN, NaN), Int64(maxiter isa Unset ? 200 : maxiter),
        _line_text(style, c)..., st,
    )
    push!(ax.annotations, p)
    _push_plot!(ax, PLOT_ANNOTATION, Int64(length(ax.annotations)))
    return p
end

data_limits(p::AnnotationPlot) = data_limits(getfield(p, :text))
data_limits(p::LabelPlot) = data_limits(getfield(p, :text))

_rect_center(r::Rect2)::_Pt = (r.x + 0.5 * r.w, r.y + 0.5 * r.h)
_shifted(r::Rect2, d::_Pt)::Rect2 = Rect2(r.x + d[1], r.y + d[2], r.w, r.h)

# Label placement: boxes push each other and the points away and pull toward their own point.
function _interval_push(al::Float64, ar::Float64, bl::Float64, br::Float64)::Float64
    first = al < bl
    ll, lr, rl, rr = first ? (al, ar, bl, br) : (bl, br, al, ar)
    v = lr <= rl ? 0.0 : lr < rr ? lr - rl : rl - ll > lr - rr ? rr - rl : -(rr - rl)
    return first ? v : -v
end
function _overlap_push(a::Rect2, b::Rect2)::_Pt
    x = _interval_push(a.x, a.x + a.w, b.x, b.x + b.w)
    y = _interval_push(a.y, a.y + a.h, b.y, b.y + b.h)
    ax, ay = abs(x), abs(y)
    ax == 0.0 && ay == 0.0 && return (0.0, 0.0)
    return ax < ay ? (x, y * ax / (ax + ay)) : (x * ay / (ax + ay), y)
end
_smaller(a::Float64, b::Float64) = abs(b) < abs(a) ? b : a

function _place_labels(tx::Vector{Float64}, ty::Vector{Float64}, boxes::Vector{Rect2}, w::Float64, h::Float64, iters::Int64)
    n = length(boxes)
    k = 0.1 # strength of every force
    pad = Rect2[Rect2(b.x - 6.0, b.y - 5.0, b.w + 12.0, b.h + 10.0) for b in boxes]
    off = Vector{_Pt}(undef, n)
    for i in 1:n
        c = _rect_center(pad[i])
        dx, dy = 0.5 * w - c[1], 0.5 * h - c[2]
        l = hypot(dx, dy)
        off[i] = l > 0.0 ? (0.1 * k / l * dx, 0.1 * k / l * dy) : (0.0, 0.0)
    end
    for _ in 1:iters
        now = Rect2[_shifted(pad[i], off[i]) for i in 1:n]
        for i in 1:n, j in (i + 1):n
            o = _overlap_push(now[i], now[j])
            off[i] = (off[i][1] - k * o[1], off[i][2] - k * o[2])
            off[j] = (off[j][1] + k * o[1], off[j][2] + k * o[2])
        end
        for i in 1:n
            b, x, y = now[i], tx[i], ty[i]
            dx = x <= b.x ? x - b.x : x >= b.x + b.w ? x - b.x - b.w : 0.0
            dy = y < b.y ? y - b.y : y > b.y + b.h ? y - b.y - b.h : 0.0
            off[i] = (off[i][1] + k * dx, off[i][2] + k * dy)
        end
        for i in 1:n, j in 1:n
            b, x, y = now[i], tx[j], ty[j]
            dx = x <= b.x || x >= b.x + b.w ? 0.0 : _smaller(x - b.x, x - b.x - b.w)
            dy = y <= b.y || y >= b.y + b.h ? 0.0 : _smaller(y - b.y, y - b.y - b.h)
            off[i] = abs(dx) < abs(dy) ? (off[i][1] + k * dx, off[i][2]) : (off[i][1], off[i][2] + k * dy)
        end
        for i in 1:n
            b = pad[i]
            ox, oy = off[i]
            nx = b.x + ox < 0.0 ? -b.x : b.x + b.w + ox > w ? w - b.x - b.w : ox
            ny = b.y + oy < 0.0 ? -b.y : b.y + b.h + oy > h ? h - b.y - b.h : oy
            off[i] = (nx, ny)
        end
    end
    return off
end

# Paths of straight lines and circular arcs, in pixels with y up.
_start_of(c::Vector{PathCommand})::_Pt = (c[1].v[1], c[1].v[2])
_end_of(c::PathCommand)::_Pt = _path_end(c, (0.0, 0.0))
_between(x::Float64, a::Float64, b::Float64) = min(a, b) <= x <= max(a, b)

function _connection(kind::Int64, height::Float64, a::_Pt, b::_Pt)::Vector{PathCommand}
    if kind == 1
        corner = abs(b[1] - a[1]) > abs(b[2] - a[2]) ? (a[1], b[2]) : (b[1], a[2])
        return PathCommand[MoveTo(a), LineTo(corner), LineTo(b)]
    elseif kind == 2
        cx, cy = b[1] - a[1], b[2] - a[2]
        len = hypot(cx, cy)
        h = abs(height) * len / 2.0
        r = len^2 / (8.0 * h) + h / 2.0
        s = sign(height) * cx > 0.0 ? -1.0 : 1.0
        ox = 0.5 * (a[1] + b[1]) - s * cy / len * (r - h)
        oy = 0.5 * (a[2] + b[2]) + s * cx / len * (r - h)
        return PathCommand[
            MoveTo(a), EllipticalArc(ox, oy, r, r, 0.0, atan(a[2] - oy, a[1] - ox), atan(b[2] - oy, b[1] - ox)),
        ]
    end
    return PathCommand[MoveTo(a), LineTo(b)]
end

"Where the step from `p` leaves the circle: (found, start point, rest of the step)."
function _leave_circle(c::_Pt, r::Float64, p::_Pt, cmd::PathCommand)
    none = (false, p, cmd)
    if cmd.code == PATH_LINE
        q = (cmd.v[1], cmd.v[2])
        x, y, dx, dy = p[1] - c[1], p[2] - c[2], q[1] - p[1], q[2] - p[2]
        A, B, C = dx^2 + dy^2, 2.0 * (x * dx + y * dy), x^2 + y^2 - r^2
        D = B^2 - 4.0 * A * C
        D < 0.0 && return none
        t1, t2 = (-B - sqrt(D)) / (2.0 * A), (-B + sqrt(D)) / (2.0 * A)
        t = 0.0 <= t2 <= 1.0 ? t2 : 0.0 <= t1 <= 1.0 ? t1 : NaN
        return isnan(t) ? none : (true, (p[1] + t * dx, p[2] + t * dy), cmd)
    end
    ox, oy, ra, a1, a2 = cmd.v[1], cmd.v[2], cmd.v[3], cmd.v[6], cmd.v[7]
    ux, uy = ox - c[1], oy - c[2]
    d = hypot(ux, uy)
    (d > r + ra || d < abs(r - ra)) && return none
    a = (r^2 - ra^2 + d^2) / (2.0 * d)
    h = sqrt(max(0.0, r^2 - a^2))
    for s in (1.0, -1.0)
        q = (c[1] + a * ux / d - s * h * uy / d, c[2] + a * uy / d + s * h * ux / d)
        t = atan(q[2] - oy, q[1] - ox)
        _between(t, a1, a2) && return (true, q, EllipticalArc(ox, oy, ra, ra, 0.0, t, a2))
    end
    return none
end
"A step walked backwards from its end: (end point, step back to `p`)."
_reversed(p::_Pt, c::PathCommand) = c.code == PATH_LINE ? ((c.v[1], c.v[2]), LineTo(p)) :
    (_end_of(c), EllipticalArc(c.v[1], c.v[2], c.v[3], c.v[4], c.v[5], c.v[7], c.v[6]))

"Cut circles of the given radii off both ends of a path."
function _shrink_path(path::Vector{PathCommand}, r0::Float64, r1::Float64)::Vector{PathCommand}
    length(path) < 2 && return path
    first_point, last_point = _start_of(path), _end_of(path[end])
    if r0 > 0.0
        for i in 2:length(path)
            found, q, rest = _leave_circle(first_point, r0, _end_of(path[i - 1]), path[i])
            if found
                out = PathCommand[MoveTo(q), rest]
                for k in (i + 1):length(path)
                    push!(out, path[k])
                end
                path = out
                break
            end
            i == length(path) && return path[1:1]
        end
    end
    if r1 > 0.0
        for i in length(path):-1:2
            before = _end_of(path[i - 1])
            stop, back = _reversed(before, path[i])
            found, q, rest = _leave_circle(last_point, r1, stop, back)
            if found
                out = path[1:(i - 1)]
                push!(out, _reversed(q, rest)[2])
                return out
            end
            i == 2 && return path[1:1]
        end
    end
    return path
end

"Start the path where it leaves the box."
function _clip_start(path::Vector{PathCommand}, b::Rect2)::Vector{PathCommand}
    length(path) < 2 && return path
    x0, x1, y0, y1 = b.x, b.x + b.w, b.y, b.y + b.h
    corners = (((x0, y0), (x1, y0)), ((x0, y0), (x0, y1)), ((x1, y0), (x1, y1)), ((x0, y1), (x1, y1)))
    inside(p) = x0 <= p[1] <= x1 && y0 <= p[2] <= y1
    for i in 2:length(path)
        p, c = _end_of(path[i - 1]), path[i]
        q = (NaN, NaN)
        rest = c
        if c.code == PATH_LINE
            e = (c.v[1], c.v[2])
            inside(p) && inside(e) && continue
            best = Inf
            for (a, d) in corners
                den = (d[2] - a[2]) * (e[1] - p[1]) - (d[1] - a[1]) * (e[2] - p[2])
                den == 0.0 && continue
                u = ((d[1] - a[1]) * (p[2] - a[2]) - (d[2] - a[2]) * (p[1] - a[1])) / den
                v = ((e[1] - p[1]) * (p[2] - a[2]) - (e[2] - p[2]) * (p[1] - a[1])) / den
                (0.0 <= u <= 1.0 && 0.0 <= v <= 1.0) || continue
                hit = (p[1] + u * (e[1] - p[1]), p[2] + u * (e[2] - p[2]))
                l = hypot(hit[1] - e[1], hit[2] - e[2])
                l < best && ((best, q) = (l, hit))
            end
        else
            ox, oy, r, a1, a2 = c.v[1], c.v[2], c.v[3], c.v[6], c.v[7]
            for (a, d) in corners
                isnan(q[1]) || break
                dx, dy, fx, fy = d[1] - a[1], d[2] - a[2], a[1] - ox, a[2] - oy
                A, B, C = dx^2 + dy^2, 2.0 * (fx * dx + fy * dy), fx^2 + fy^2 - r^2
                D = B^2 - 4.0 * A * C
                (D < 0.0 || A == 0.0) && continue
                for s in (-1.0, 1.0)
                    t = (-B + s * sqrt(D)) / (2.0 * A)
                    0.0 <= t <= 1.0 || continue
                    hit = (a[1] + t * dx, a[2] + t * dy)
                    ang = atan(hit[2] - oy, hit[1] - ox)
                    if _between(ang, a1, a2)
                        q = hit
                        rest = EllipticalArc(ox, oy, r, r, 0.0, ang, a2)
                        break
                    end
                end
            end
        end
        isnan(q[1]) && continue
        out = PathCommand[MoveTo(q), rest]
        for k in (i + 1):length(path)
            push!(out, path[k])
        end
        return out
    end
    return path
end

function _draw_arrow_end!(ctx, p::AnnotationPlot, e::ArrowEnd, at::_Pt, rot::Float64, ox::Float64, oy::Float64)
    c = isnan(e.color[1]) ? p.color : e.color
    half = 0.5 * e.angle
    l = e.length / cos(half)
    a = (at[1] - l * cos(half + rot), at[2] - l * sin(half + rot))
    b = (at[1] - l * cos(-half + rot), at[2] - l * sin(-half + rot))
    on(q) = (ox + q[1], oy - q[2])
    if e.kind == 1
        _stroke_points!(
            ctx, p, _Pt[on(a), on(at), on(b)], c, isnan(e.linewidth) ? p.linewidth : e.linewidth, no_dash(),
        )
    elseif e.kind == 2
        n = e.length * (1.0 - e.notch)
        ring = _Pt[on(at), on(a), on((at[1] - n * cos(rot), at[2] - n * sin(rot))), on(b)]
        _fill_rings!(ctx, p, Vector{_Pt}[ring], c, CLEAR, 0.0, SOLID)
    end
    return nothing
end

function _draw_annotations!(ctx, t::AxisTransform, p::AnnotationPlot)
    p.visible || return nothing
    txt = getfield(p, :text)
    n = length(txt.x)
    oy = t.ry + t.rh
    font = FontSpec(txt.font_family, txt.font_weight, txt.font_italic)
    tx = Float64[px_x(t, v) - t.rx for v in txt.x]
    ty = Float64[oy - px_y(t, v) for v in txt.y]
    boxes = Vector{Rect2}(undef, n)
    for i in 1:n
        ha, va = _nth(txt.aligns, i)
        b = isempty(txt.texts[i]) ? (0.0, 0.0, 0.0, 0.0) : _text_bounds(
            txt.texts[i], _each_or(txt.fontsizes, i, txt.fontsize), font, ha, va, 0.0, txt.lineheight,
        )
        boxes[i] = Rect2(tx[i] + b[1], ty[i] + b[3], b[2] - b[1], b[4] - b[3])
    end
    offsets = any(isnan, p.label_x) ? _place_labels(tx, ty, boxes, t.rw, t.rh, p.maxiter) :
        p.data_space ?
        _Pt[(px_x(t, p.label_x[i]) - t.rx - tx[i], oy - px_y(t, p.label_y[i]) - ty[i]) for i in 1:n] :
        _Pt[(p.label_x[i], p.label_y[i]) for i in 1:n]
    txt.offsets = offsets
    _draw_text_plot!(ctx, t, txt)
    for i in 1:n
        (isfinite(tx[i]) && isfinite(ty[i])) || continue
        box = _shifted(boxes[i], offsets[i])
        target = (tx[i], ty[i])
        box.x <= target[1] <= box.x + box.w && box.y <= target[2] <= box.y + box.h && continue
        c = _rect_center(box)
        from = c
        if p.path_kind == 1
            dx, dy = target[1] - c[1], target[2] - c[2]
            from = abs(dx) < abs(dy) ? (dx > 0.0 ? box.x + box.w : box.x, c[2]) :
                (c[1], dy > 0.0 ? box.y + box.h : box.y)
        end
        path = _connection(p.path_kind, p.path_height, from, target)
        path = _clip_start(path, isnan(p.clipstart.x) ? box : p.clipstart)
        path = _shrink_path(path, p.shrink[1], p.shrink[2])
        length(path) < 2 && continue
        head_at, tail_at = _end_of(path[end]), _start_of(path)
        inset(e) = e.kind == 2 ? e.length * (1.0 - e.notch) : 0.0
        line = _shrink_path(path, inset(p.tail), inset(p.head))
        if length(line) >= 2
            x, y = _path_points(BezierPath(line))
            _stroke_points!(ctx, p, _Pt[(t.rx + x[k], oy - y[k]) for k in eachindex(x)], p.color, p.linewidth, no_dash())
            e, s = _end_of(line[end]), _start_of(line)
            _draw_arrow_end!(ctx, p, p.head, head_at, atan(target[2] - e[2], target[1] - e[1]), t.rx, oy)
            _draw_arrow_end!(ctx, p, p.tail, tail_at, atan(from[2] - s[2], from[1] - s[1]), t.rx, oy)
        end
        isempty(p.line_text) || _draw_along_path!(
            ctx, _plain_path(BezierPath(path)), p.path_kind == 2, p.line_text, p.line_fontsize,
            font, p.line_halign, p.line_valign, p.line_offset, p.line_textcolor, RGBA4[], t.rx, oy,
        )
    end
    return nothing
end

export textlabel!, tooltip!, annotation!, pathtext!, Ann
