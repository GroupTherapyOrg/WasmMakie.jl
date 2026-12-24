# The static core's render pipeline: Figure → ctx ops through the shared
# draw/ layer. Stateless recompute — every call walks the whole figure.
# 100% concrete-typed and WasmTarget v0.6 trim-verifiable.

const GRID_COLOR = (0.0, 0.0, 0.0, 0.11999999731779099)
const COLORBAR_TICKSIZE = 5.0
const CIRCLE_R = 0.3525  # oracle: Makie :circle BezierPath radius
const RECT_HALF = 0.3157 # oracle: Makie :rect BezierPath half-width

"Per-axis projection: data → device px (y-down) within the inner rect."
struct AxisTransform
    rx::Float64
    ry::Float64
    rw::Float64
    rh::Float64
    xmin::Float64
    xspan::Float64
    ymin::Float64
    yspan::Float64
    xscale::ScaleSpec
    yscale::ScaleSpec
    xreversed::Bool
    yreversed::Bool
end

function AxisTransform(
    irect::Rect2,
    res::ResolvedAxis,
    xscale::ScaleSpec = IDENTITY_SCALE,
    yscale::ScaleSpec = IDENTITY_SCALE,
    xreversed::Bool = false,
    yreversed::Bool = false,
)
    return AxisTransform(
        irect.x,
        irect.y,
        irect.w,
        irect.h,
        res.sxmin,
        res.sxmax - res.sxmin,
        res.symin,
        res.symax - res.symin,
        xscale,
        yscale,
        xreversed,
        yreversed,
    )
end

"The same part of the canvas with the coordinates of another `space`."
function _space_axes(t::AxisTransform, space::Int64)::AxisTransform
    space == SPACE_DATA && return t
    lo, w, h = space == SPACE_PIXEL ? (0.0, t.rw, t.rh) : space == SPACE_RELATIVE ? (0.0, 1.0, 1.0) : (-1.0, 2.0, 2.0)
    return AxisTransform(t.rx, t.ry, t.rw, t.rh, lo, w, lo, h, IDENTITY_SCALE, IDENTITY_SCALE, false, false)
end

@inline function px_x(t::AxisTransform, x::Float64)::Float64
    sx = _apply_scale(t.xscale, x)
    frac = t.xspan == 0.0 ? 0.5 : (sx - t.xmin) / t.xspan
    t.xreversed && (frac = 1.0 - frac)
    return t.rx + frac * t.rw
end

@inline function px_y(t::AxisTransform, y::Float64)::Float64
    sy = _apply_scale(t.yscale, y)
    frac = t.yspan == 0.0 ? 0.5 : (sy - t.ymin) / t.yspan
    t.yreversed && (frac = 1.0 - frac)
    return t.ry + t.rh - frac * t.rh
end

"Where Makie starts the tiles of a pattern: half an axis before the (scaled) data origin."
function _pattern_origin(t::AxisTransform)::NTuple{2, Float64}
    fx = t.xspan == 0.0 ? 0.5 : -t.xmin / t.xspan
    fy = t.yspan == 0.0 ? 0.5 : -t.ymin / t.yspan
    t.xreversed && (fx = 1.0 - fx)
    t.yreversed && (fy = 1.0 - fy)
    return (t.rx + (fx - 0.5) * t.rw, t.ry + (0.5 - fy) * t.rh)
end

function _project_xy(t::AxisTransform, xs::Vector{Float64}, ys::Vector{Float64})
    n = length(xs)
    out = Vector{NTuple{2, Float64}}(undef, n)
    for i in 1:n
        out[i] = (px_x(t, xs[i]), px_y(t, ys[i]))
    end
    return out
end

"""
    screen_to_data(t::AxisTransform, px, py) -> (x, y)
    screen_to_data(ax::Axis, res::ResolvedAxis, irect::Rect2, px, py) -> (x, y)
    screen_to_data(fig::Figure, ax::Axis, px, py) -> (x, y)

Convert Canvas2D pixel coordinates `(px, py)` (y-down) back into data coordinates
`(x, y)` using the axis transform, reversing `xreversed`/`yreversed` and
nonlinear scales (`log10`, `log2`, `log`, `sqrt`, `pseudolog10`).
"""
@inline function screen_to_data(
    t::AxisTransform,
    px::Real,
    py::Real,
)::NTuple{2, Float64}
    xfrac = t.rw == 0.0 ? 0.5 : (Float64(px) - t.rx) / t.rw
    t.xreversed && (xfrac = 1.0 - xfrac)
    sx = t.xmin + xfrac * t.xspan

    yfrac = t.rh == 0.0 ? 0.5 : (t.ry + t.rh - Float64(py)) / t.rh
    t.yreversed && (yfrac = 1.0 - yfrac)
    sy = t.ymin + yfrac * t.yspan

    return (_inv_scale(t.xscale, sx), _inv_scale(t.yscale, sy))
end

@inline function screen_to_data(
    ax::Axis,
    res::ResolvedAxis,
    irect::Rect2,
    px::Real,
    py::Real,
)::NTuple{2, Float64}
    t = AxisTransform(
        _apply_aspect(irect, ax, res),
        res,
        ax.xscale,
        ax.yscale,
        ax.xreversed,
        ax.yreversed,
    )
    return screen_to_data(t, px, py)
end

function screen_to_data(fig::Figure, ax::Axis, px::Real, py::Real)::NTuple{2, Float64}
    found, t = _find_axis_transform(fig, ax)
    found || error("WasmMakie.screen_to_data: target Axis is not attached to Figure")
    return screen_to_data(t, px, py)
end

"Makie puts the corners of a plot area on whole pixels (`round_to_IRect2D` in `sceneareanode!`)."
function _round_corners(r::Rect2)::Rect2
    x, y = round(r.x), round(r.y)
    return Rect2(x, y, round(r.x + r.w) - x, round(r.y + r.h) - y)
end

_apply_aspect(irect::Rect2, ax::Axis, res::ResolvedAxis)::Rect2 =
    _round_corners(_aspect_rect(irect, ax, res))

function _aspect_rect(irect::Rect2, ax::Axis, res::ResolvedAxis)::Rect2
    ax.aspect_mode == ASPECT_FREE && return irect
    target_wh = if ax.aspect_mode == ASPECT_DATA
        dx = abs(res.sxmax - res.sxmin)
        dy = abs(res.symax - res.symin)
        (dx > 0.0 && dy > 0.0) ? dx / dy : 1.0
    else
        ax.aspect_val > 0.0 ? ax.aspect_val : 1.0
    end
    cur_wh = irect.h > 0.0 ? irect.w / irect.h : 1.0
    if cur_wh > target_wh
        nw = irect.h * target_wh
        return Rect2(irect.x + 0.5 * (irect.w - nw), irect.y, nw, irect.h)
    else
        nh = irect.w / target_wh
        return Rect2(irect.x, irect.y + 0.5 * (irect.h - nh), irect.w, nh)
    end
end

# ── Grid Span Normalization (0-indexing & Colon) ─────────────────────────────
@inline function _norm_span(
    r1::Int64,
    r2::Int64,
    c1::Int64,
    c2::Int64,
    rmin::Int64,
    cmin::Int64,
    nrows::Int64,
    ncols::Int64,
)
    nr1 = r1 == INT64_COLON ? Int64(1) : (r1 - rmin + Int64(1))
    nr2 = r2 == INT64_COLON ? nrows : (r2 - rmin + Int64(1))
    nc1 = c1 == INT64_COLON ? Int64(1) : (c1 - cmin + Int64(1))
    nc2 = c2 == INT64_COLON ? ncols : (c2 - cmin + Int64(1))
    return nr1, nr2, nc1, nc2
end

# ── Render Entry Points ──────────────────────────────────────────────────────
function render!(fig::Figure, ctx)
    begin_frame(ctx)
    bg = fig.backgroundcolor
    if bg[4] < 1.0
        clear_rect(ctx, 0.0, 0.0, fig.width, fig.height)
    end
    if bg[4] > 0.0
        set_fill_rgba(ctx, 255.0 * bg[1], 255.0 * bg[2], 255.0 * bg[3], bg[4])
        fill_rect(ctx, 0.0, 0.0, fig.width, fig.height)
    end

    s = _measure_grid(fig)
    area = Rect2(0.0, 0.0, fig.width, fig.height)
    _render_grid_contents!(ctx, s, area, fig)
    _has_open_list(fig) && _draw_lists!(ctx, s, area, fig, fig.height)
    return nothing
end

render!(fap::FigureAxisPlot, ctx) = render!(fap.figure, ctx)

_find_axis_transform(fig::Figure, target_ax::Axis)::Tuple{Bool, AxisTransform} =
    _find_axis_transform(_measure_grid(fig), Rect2(0.0, 0.0, fig.width, fig.height), fig, target_ax)
function _find_axis_transform(s::GridSetup, r::Rect2, g, target_ax::Axis)::Tuple{Bool, AxisTransform}
    rects = _solve_blocks(s, r, g)
    found, t = _axis_transform_in(g.axes, s, rects, target_ax)
    found && return (true, t)
    first = length(rects) - length(g.subgrids)
    for k in eachindex(g.subgrids)
        found, t = _find_axis_transform(s.subs[k], rects[first + k], g.subgrids[k], target_ax)
        found && return (true, t)
    end
    return (false, t)
end

function _axis_transform_in(
    axes::Vector{Axis},
    s::GridSetup,
    rects::Vector{Rect2},
    target::Axis,
)::Tuple{Bool, AxisTransform}
    for i in eachindex(axes)
        ax = axes[i]
        ax === target || continue
        res = s.resolved[i]
        r = _apply_aspect(rects[i], ax, res)
        return (true, AxisTransform(r, res, ax.xscale, ax.yscale, ax.xreversed, ax.yreversed))
    end
    dummy = AxisTransform(
        0.0, 0.0, 1.0, 1.0, 0.0, 1.0, 0.0, 1.0,
        IDENTITY_SCALE, IDENTITY_SCALE, false, false,
    )
    return (false, dummy)
end

function _render_grid_contents!(ctx, s::GridSetup, r::Rect2, g)
    axes, axes3, colorbars, legends, labels, boxes =
        g.axes, g.axes3, g.colorbars, g.legends, g.labels, g.boxes
    n3 = length(axes)
    npo = n3 + length(axes3)
    nwg = npo + length(g.polars)
    ncb = nwg + length(g.widgets)
    nlg = ncb + length(colorbars)
    nlb = nlg + length(legends)
    nbx = nlb + length(labels)
    nsg = nbx + length(boxes)
    rects = _solve_blocks(s, r, g)

    for i in eachindex(boxes)
        boxes[i].z > 0.0 || draw_box!(ctx, boxes[i], rects[nbx + i])
    end
    for i in eachindex(axes)
        res = s.resolved[i]
        draw_axis!(ctx, axes[i], res, _apply_aspect(rects[i], axes[i], res))
    end
    for i in eachindex(axes3)
        draw_axis3!(ctx, axes3[i], s.resolved3[i], rects[n3 + i])
    end
    for i in eachindex(g.polars)
        draw_polar!(ctx, g.polars[i], s.polars[i], rects[npo + i])
    end
    for i in eachindex(g.widgets)
        draw_widget!(ctx, g.widgets[i], rects[nwg + i])
    end
    for i in eachindex(colorbars)
        draw_colorbar!(ctx, colorbars[i], rects[ncb + i])
    end
    for i in eachindex(legends)
        draw_legend!(ctx, legends[i], rects[nlg + i])
    end
    for i in eachindex(labels)
        draw_label!(ctx, labels[i], rects[nlb + i])
    end
    for i in eachindex(g.subgrids)
        _render_grid_contents!(ctx, s.subs[i], rects[nsg + i], g.subgrids[i])
    end
    for i in eachindex(boxes)
        boxes[i].z > 0.0 && draw_box!(ctx, boxes[i], rects[nbx + i])
    end
    return nothing
end

# ── Low-level Draw Helpers ───────────────────────────────────────────────────
function fill_rect_rgba!(
    ctx,
    x::Float64,
    y::Float64,
    w::Float64,
    h::Float64,
    c::NTuple{4, Float64},
)
    set_fill_rgba(ctx, 255.0 * c[1], 255.0 * c[2], 255.0 * c[3], c[4])
    fill_rect(ctx, x, y, w, h)
    return nothing
end

function _set_stroke!(ctx, c::NTuple{4, Float64}, w::Float64)
    set_stroke_rgba(ctx, 255.0 * c[1], 255.0 * c[2], 255.0 * c[3], c[4])
    set_line_width(ctx, w)
    return nothing
end

function _hline!(ctx, x1::Float64, x2::Float64, y::Float64)
    begin_path(ctx)
    move_to(ctx, x1, y)
    line_to(ctx, x2, y)
    stroke(ctx)
    return nothing
end

function _vline!(ctx, x::Float64, y1::Float64, y2::Float64)
    begin_path(ctx)
    move_to(ctx, x, y1)
    line_to(ctx, x, y2)
    stroke(ctx)
    return nothing
end

_split_lines(s::String)::Vector{String} =
    _is_rich(s) ? _split_rich_lines(s) : _split_plain_lines(s)
function _split_plain_lines(s::String)::Vector{String}
    out = String[]
    buf = UInt8[]
    cu = codeunits(s)
    n = length(cu)
    for i in 1:n
        b = cu[i]
        if b == UInt8('\n')
            push!(out, String(buf))
            buf = UInt8[]
        elseif b == UInt8('\r') && i < n && cu[i + 1] == UInt8('\n')
            continue
        else
            push!(buf, b)
        end
    end
    push!(out, String(buf))
    return out
end

function _text!(
    ctx,
    s::String,
    x::Float64,
    y::Float64,
    size::Float64,
    halign::Int64,
    valign::Int64,
    color::NTuple{4, Float64},
    weight::Int64 = Int64(400),
    fam::Int64 = Int64(0),
    italic::Int64 = Int64(0),
)
    if _is_rich(s)
        _draw_rich_line!(ctx, s, x, y, size, halign, valign, color, FontSpec(fam, weight, italic))
        return nothing
    end
    set_font(ctx, fam, size, weight, italic)
    set_text_align(ctx, halign)    # 0 left, 1 center, 2 right
    set_text_baseline(ctx, valign) # 0 alphabetic, 1 top, 2 middle, 3 bottom
    set_fill_rgba(ctx, 255.0 * color[1], 255.0 * color[2], 255.0 * color[3], color[4])
    has_nl = false
    for b in codeunits(s)
        if b == UInt8('\n')
            has_nl = true
            break
        end
    end
    if !has_nl
        fill_text_str(ctx, s, x, y)
        return nothing
    end
    lines = _split_lines(s)
    nl = length(lines)
    lh = _font_height(FontSpec(fam, weight, italic)) * size
    for k in 1:nl
        yk = if valign == Int64(2)
            y + (Float64(k - 1) - 0.5 * Float64(nl - 1)) * lh
        elseif valign == Int64(3)
            y - Float64(nl - k) * lh
        else
            y + Float64(k - 1) * lh
        end
        fill_text_str(ctx, lines[k], x, yk)
    end
    return nothing
end

"Draw a `TickLabel`; a superscript is sized and raised as in Makie's rich text."
function _draw_tick_label!(
    ctx,
    lab::TickLabel,
    x::Float64,
    y::Float64,
    size::Float64,
    halign::Int64,
    valign::Int64,
    color::NTuple{4, Float64},
    weight::Int64 = Int64(400),
    fam::Int64 = Int64(0),
    italic::Int64 = Int64(0),
)
    if isempty(lab.sup)
        _text!(ctx, lab.text, x, y, size, halign, valign, color, weight, fam, italic)
        return nothing
    end
    font = FontSpec(fam, weight, italic)
    sup = SUP_SCALE * size
    base = _string_advance_width(lab.text, size, font) + SUP_NUDGE * sup
    total = base + _string_advance_width(lab.sup, sup, font)
    x0 = x - 0.5 * Float64(halign) * total
    # Both parts share a baseline, so place it explicitly for every alignment.
    asc, desc = _font_extent(font)
    y0 = valign == Int64(1) ? y + asc * size :
        valign == Int64(2) ? y + 0.5 * (asc - desc) * size :
        valign == Int64(3) ? y - desc * size : y
    _text!(ctx, lab.text, x0, y0, size, Int64(0), Int64(0), color, weight, fam, italic)
    _text!(
        ctx, lab.sup, x0 + base, y0 - SUP_RAISE * size, sup, Int64(0), Int64(0), color, weight,
        fam, italic,
    )
    return nothing
end

function _draw_single_marker!(
    ctx,
    marker::Int64,
    marker_char::String,
    mx::Float64,
    my::Float64,
    ms::Float64,
    rot::Float64,
    col::NTuple{4, Float64},
    scol::NTuple{4, Float64},
    sw::Float64,
    fam::Int64,
    wide::Float64 = 1.0, # width over height; the outline keeps its thickness
)
    if marker == MARKER_CHAR
        # Centered by its ink, as in Makie
        dx = dy = 0.0
        for c in marker_char
            e = glyph_extent!(TableExtents(), nothing, Int64(codepoint(c)), fam, Int64(400), Int64(0))
            dx, dy = -0.5 * (e.right - e.left) * ms, 0.5 * (e.ascent - e.descent) * ms
            break
        end
        outlined = sw > 0.0 && scol[4] > 0.0
        if abs(rot) > 1.0e-6
            save(ctx)
            translate(ctx, mx, my)
            rotate(ctx, -rot)
            mx = my = 0.0
        end
        _text!(ctx, marker_char, mx + dx, my + dy, ms, Int64(0), Int64(0), col, Int64(400), fam)
        if outlined
            _set_outline!(ctx, sw, scol)
            _text!(OutlineCtx(ctx), marker_char, mx + dx, my + dy, ms, Int64(0), Int64(0), scol, Int64(400), fam)
        end
        abs(rot) > 1.0e-6 && restore(ctx)
        return nothing
    end

    if marker == MARKER_CIRCLE && wide == 1.0
        r = CIRCLE_R * ms
        draw_marker_circle!(
            ctx,
            mx,
            my,
            2.0 * r,
            0.0,
            0.0,
            2.0 * r,
            col[1],
            col[2],
            col[3],
            col[4],
            scol[1],
            scol[2],
            scol[3],
            scol[4],
            sw,
        )
        return nothing
    elseif marker == MARKER_RECT && abs(rot) <= 1.0e-6
        h = RECT_HALF * ms
        draw_marker_rect!(
            ctx,
            mx,
            my,
            2.0 * h * wide,
            0.0,
            0.0,
            2.0 * h,
            col[1],
            col[2],
            col[3],
            col[4],
            scol[1],
            scol[2],
            scol[3],
            scol[4],
            sw,
        )
        return nothing
    end

    coords = _marker_outline(marker)
    if isempty(coords) # an unknown code draws as a circle
        d = 2.0 * CIRCLE_R * ms
        c, s = cos(-rot) * d, sin(-rot) * d
        draw_marker_circle!(
            ctx, mx, my, c * wide, s * wide, -s, c, col[1], col[2], col[3], col[4],
            scol[1], scol[2], scol[3], scol[4], sw,
        )
        return nothing
    end
    n = div(length(coords), 2)
    codes = fill(PATH_LINE, n + 1)
    codes[1] = PATH_MOVE
    codes[n + 1] = PATH_CLOSE
    c, s = cos(-rot) * ms, sin(-rot) * ms
    draw_marker_path!(
        ctx, mx, my, c * wide, s * wide, -s, c, codes, coords, col[1], col[2], col[3], col[4],
        scol[1], scol[2], scol[3], scol[4], sw,
    )
    return nothing
end

# ── Axis Drawing ─────────────────────────────────────────────────────────────
function _is_regular_edges(v::Vector{Float64})::Bool
    n = length(v)
    n <= 2 && return true
    step = (v[end] - v[1]) / Float64(n - 1)
    tol = max(1.0e-9, 1.0e-6 * abs(step))
    for i in 2:n
        abs((v[i] - v[i - 1]) - step) > tol && return false
    end
    return true
end

_draw_plot!(ctx, ax::Axis, t::AxisTransform, kind::Int64, idx::Int64) =
    kind <= PLOT_IMAGE ? _draw_plot_primary!(ctx, ax, t, kind, idx) :
    _draw_plot_extended!(ctx, ax, t, kind, idx)
function draw_axis!(ctx, ax::Axis, res::ResolvedAxis, irect::Rect2)
    a = getfield(ax, :attrs)
    t = AxisTransform(irect, res, ax.xscale, ax.yscale, ax.xreversed, ax.yreversed)

    # axis background (skip if fully transparent)
    if a.backgroundcolor[4] > 0.0
        fill_rect_rgba!(ctx, irect.x, irect.y, irect.w, irect.h, a.backgroundcolor)
    end

    # grid (under the data); minor grid first (Makie z-order)
    xs, ys = res.xstyle, res.ystyle
    sx0, sx1, sy0, sy1 = res.sxmin, res.sxmax, res.symin, res.symax
    set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
    a.xminorgridvisible && _draw_grid_lines!(
        ctx, xs, irect, sx0, sx1, res.x.minor, a.xminorgridcolor, a.xminorgridwidth,
        a.xminorgridstyle,
    )
    a.yminorgridvisible && _draw_grid_lines!(
        ctx, ys, irect, sy0, sy1, res.y.minor, a.yminorgridcolor, a.yminorgridwidth,
        a.yminorgridstyle,
    )
    a.xgridvisible && _draw_grid_lines!(
        ctx, xs, irect, sx0, sx1, res.x.values, a.xgridcolor, a.xgridwidth, a.xgridstyle,
    )
    a.ygridvisible && _draw_grid_lines!(
        ctx, ys, irect, sy0, sy1, res.y.values, a.ygridcolor, a.ygridwidth, a.ygridstyle,
    )

    # plots, clipped to the axis rect
    save(ctx)
    begin_path(ctx)
    rect(ctx, t.rx, t.ry, t.rw, t.rh)
    clip_nonzero(ctx)
    for (kind, idx) in _draw_order(ax)
        st = _plot_style(ax, kind, idx)
        ts = _space_axes(t, st.space)
        st.moved ? _draw_moved!(ctx, ax, ts, st.move, kind, idx) : _draw_plot!(ctx, ax, ts, kind, idx)
    end
    for p in ax.labels
        p.on_top && _draw_labels!(ctx, _space_axes(t, getfield(p, :style).space), p)
    end
    restore(ctx)

    # ticks and labels, then spines on top (Makie z-order)
    _draw_line_axis!(ctx, xs, res.x, irect, sx0, sx1)
    _draw_line_axis!(ctx, ys, res.y, irect, sy0, sy1)
    _draw_spine!(ctx, xs, _line_axis_frame(xs, irect), sx0, sx1, res.x.values)
    _draw_spine!(ctx, ys, _line_axis_frame(ys, irect), sy0, sy1, res.y.values)
    _draw_opposite_spines!(ctx, a, irect)

    _draw_axis_titles!(ctx, ax, res, irect)
    _draw_axis_legends!(ctx, ax, irect)
    return nothing
end

"The two spines without ticks: top/right unless the axis position is flipped."
function _draw_opposite_spines!(ctx, a::AxisAttrs, r::Rect2)
    w = a.spinewidth
    w > 0.0 || return nothing
    h = 0.5 * w
    top = a.xaxisposition == Int64(0)
    if top ? a.topspinevisible : a.bottomspinevisible
        _set_stroke!(ctx, top ? a.topspinecolor : a.bottomspinecolor, w)
        _hline!(ctx, r.x - h, r.x + r.w + h, top ? r.y : r.y + r.h)
    end
    right = a.yaxisposition == Int64(0)
    if right ? a.rightspinevisible : a.leftspinevisible
        _set_stroke!(ctx, right ? a.rightspinecolor : a.leftspinecolor, w)
        _vline!(ctx, right ? r.x + r.w : r.x, r.y - h, r.y + r.h + h)
    end
    return nothing
end

function _draw_axis_titles!(ctx, ax::Axis, res::ResolvedAxis, r::Rect2)
    a = getfield(ax, :attrs)
    fonts = getfield(ax, :fonts)
    x = r.x + a.titlealign * r.w
    # Titles sit above the tick labels when the x axis is on top.
    y = r.y - (res.xstyle.flipped ? res.x.protrusion : 0.0)
    if a.subtitlevisible && !_is_blank(a.subtitle)
        _draw_title!(
            ctx, a.subtitle, x, y - a.titlegap, a.subtitlesize, a.titlealign,
            a.subtitlecolor, _resolve_font(fonts, a.subtitlefont), a.subtitlelineheight,
        )
    end
    if a.titlevisible && !_is_blank(a.title)
        _draw_title!(
            ctx, a.title, x, y - a.titlegap - _subtitle_space(a, fonts), a.titlesize, a.titlealign,
            a.titlecolor, _resolve_font(fonts, a.titlefont), a.titlelineheight,
        )
    end
    return nothing
end

"Bottom-anchored, possibly multi-line text aligned to the fraction `halign`."
function _draw_title!(
    ctx,
    s::String,
    x::Float64,
    y::Float64,
    size::Float64,
    halign::Float64,
    color::RGBA4,
    font::FontSpec,
    lineheight::Float64,
)
    lines = _split_lines(s)
    n = length(lines)
    step = _line_pitch(s, size, font) * lineheight
    for i in 1:n
        _draw_aligned_label!(
            ctx, TickLabel(lines[i], ""), x, y - Float64(n - i) * step, size, halign, 0.0,
            0.0, color, font,
        )
    end
    return nothing
end
