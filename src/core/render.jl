# The static core's render pipeline: Figure → ctx ops through the shared
# draw/ layer. Stateless recompute — every call walks the whole figure.
# 100% concrete-typed and WasmTarget v0.6 trim-verifiable.

const GRID_COLOR = (0.0, 0.0, 0.0, 0.11999999731779099)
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
    xscale::Int64
    yscale::Int64
    xreversed::Bool
    yreversed::Bool
end

function AxisTransform(
    irect::Rect2,
    res::ResolvedAxis,
    xscale::Int64 = SCALE_IDENTITY,
    yscale::Int64 = SCALE_IDENTITY,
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
    found, t = _find_axis_transform(
        0.0,
        0.0,
        fig.width,
        fig.height,
        fig.padding,
        fig.layout,
        fig.axes,
        fig.axes3,
        fig.colorbars,
        fig.legends,
        fig.labels,
        fig.boxes,
        fig.subgrids,
        ax,
    )
    found || error("WasmMakie.screen_to_data: target Axis is not attached to Figure")
    return screen_to_data(t, px, py)
end

function _apply_aspect(irect::Rect2, ax::Axis, res::ResolvedAxis)::Rect2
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

function _merge_span_prots!(
    prots::Vector{Protrusions},
    p::Protrusions,
    ncols::Int64,
    r1::Int64,
    r2::Int64,
    c1::Int64,
    c2::Int64,
)
    for r in r1:r2
        for c in c1:c2
            i = (r - 1) * ncols + c
            old = prots[i]
            prots[i] = Protrusions(
                c == c1 ? max(old.l, p.l) : old.l,
                c == c2 ? max(old.r, p.r) : old.r,
                r == r1 ? max(old.t, p.t) : old.t,
                r == r2 ? max(old.b, p.b) : old.b,
            )
        end
    end
    return nothing
end

"Bounding rect of a span's inner cells."
function _span_rect(
    rects::Vector{Rect2},
    ncols::Int64,
    r1::Int64,
    r2::Int64,
    c1::Int64,
    c2::Int64,
)
    a = rects[(r1 - 1) * ncols + c1]
    b = rects[(r2 - 1) * ncols + c2]
    return Rect2(a.x, a.y, b.x + b.w - a.x, b.y + b.h - a.y)
end

# ── Render Entry Points ──────────────────────────────────────────────────────
function render!(fig::Figure, ctx)
    bg = fig.backgroundcolor
    if bg[4] < 1.0
        clear_rect(ctx, 0.0, 0.0, fig.width, fig.height)
    end
    if bg[4] > 0.0
        set_fill_rgba(ctx, 255.0 * bg[1], 255.0 * bg[2], 255.0 * bg[3], bg[4])
        fill_rect(ctx, 0.0, 0.0, fig.width, fig.height)
    end

    _render_grid_contents!(
        ctx,
        0.0,
        0.0,
        fig.width,
        fig.height,
        fig.padding,
        fig.layout,
        fig.axes,
        fig.axes3,
        fig.colorbars,
        fig.legends,
        fig.labels,
        fig.boxes,
        fig.subgrids,
    )
    return nothing
end

render!(fap::FigureAxisPlot, ctx) = render!(fap.figure, ctx)

function _has_axis_in_col(
    axes::Vector{Axis},
    axes3::Vector{Axis3},
    subgrids::Vector{NestedGrid},
    col::Int64,
    rmin::Int64,
    cmin::Int64,
    nrows::Int64,
    ncols::Int64,
)::Bool
    for a in axes
        _, _, c1, c2 = _norm_span(a.row, a.row2, a.col, a.col2, rmin, cmin, nrows, ncols)
        (c1 <= col <= c2) && return true
    end
    for a in axes3
        _, _, c1, c2 = _norm_span(a.row, a.row2, a.col, a.col2, rmin, cmin, nrows, ncols)
        (c1 <= col <= c2) && return true
    end
    for sg in subgrids
        _, _, c1, c2 = _norm_span(
            sg.row,
            sg.row2,
            sg.col,
            sg.col2,
            rmin,
            cmin,
            nrows,
            ncols,
        )
        (c1 <= col <= c2) && return true
    end
    return false
end

function _has_axis_in_row(
    axes::Vector{Axis},
    axes3::Vector{Axis3},
    subgrids::Vector{NestedGrid},
    row::Int64,
    rmin::Int64,
    cmin::Int64,
    nrows::Int64,
    ncols::Int64,
)::Bool
    for a in axes
        r1, r2, _, _ = _norm_span(a.row, a.row2, a.col, a.col2, rmin, cmin, nrows, ncols)
        (r1 <= row <= r2) && return true
    end
    for a in axes3
        r1, r2, _, _ = _norm_span(a.row, a.row2, a.col, a.col2, rmin, cmin, nrows, ncols)
        (r1 <= row <= r2) && return true
    end
    for sg in subgrids
        r1, r2, _, _ = _norm_span(
            sg.row,
            sg.row2,
            sg.col,
            sg.col2,
            rmin,
            cmin,
            nrows,
            ncols,
        )
        (r1 <= row <= r2) && return true
    end
    return false
end

function _solve_grid_rects(
    gx::Float64,
    gy::Float64,
    gw::Float64,
    gh::Float64,
    outside_pad::Float64,
    layout::GridLayout,
    axes::Vector{Axis},
    axes3::Vector{Axis3},
    colorbars::Vector{Colorbar},
    legends::Vector{Legend},
    labels::Vector{Label},
    boxes::Vector{Box},
    subgrids::Vector{NestedGrid},
)
    rmin, rmax, cmin, cmax = _grid_bounds(axes, axes3, colorbars, legends, labels, boxes, subgrids)
    nrows = max(Int64(1), rmax - rmin + Int64(1))
    ncols = max(Int64(1), cmax - cmin + Int64(1))

    resolved = resolve_axes(axes)
    resolved3 = resolve_axes3(axes3)
    prots = fill(Protrusions(), nrows * ncols)
    for i in eachindex(axes)
        ax = axes[i]
        r1, r2, c1, c2 = _norm_span(
            ax.row,
            ax.row2,
            ax.col,
            ax.col2,
            rmin,
            cmin,
            nrows,
            ncols,
        )
        _merge_span_prots!(prots, resolved[i].prot, ncols, r1, r2, c1, c2)
    end
    for i in eachindex(axes3)
        ax = axes3[i]
        r1, r2, c1, c2 = _norm_span(
            ax.row,
            ax.row2,
            ax.col,
            ax.col2,
            rmin,
            cmin,
            nrows,
            ncols,
        )
        _merge_span_prots!(prots, resolved3[i].prot, ncols, r1, r2, c1, c2)
    end
    for cb in colorbars
        r1, r2, c1, c2 = _norm_span(
            cb.row,
            cb.row2,
            cb.col,
            cb.col2,
            rmin,
            cmin,
            nrows,
            ncols,
        )
        _merge_span_prots!(prots, _colorbar_protrusions(cb), ncols, r1, r2, c1, c2)
    end

    sizes_r = Vector{SizeSpec}(undef, nrows)
    for r in 1:nrows
        # Map original track index (1-based) to rowsizes override
        orig_r = r + rmin - Int64(1)
        sizes_r[r] = (orig_r >= 1 && orig_r <= length(layout.rowsizes)) ?
            layout.rowsizes[orig_r] :
            auto_size()
    end
    sizes_c = Vector{SizeSpec}(undef, ncols)
    for c in 1:ncols
        orig_c = c + cmin - Int64(1)
        sizes_c[c] = (orig_c >= 1 && orig_c <= length(layout.colsizes)) ?
            layout.colsizes[orig_c] :
            auto_size()
    end

    # Auto-fixed sizing for colorbar-only tracks
    for cb in colorbars
        r1, r2, c1, c2 = _norm_span(
            cb.row,
            cb.row2,
            cb.col,
            cb.col2,
            rmin,
            cmin,
            nrows,
            ncols,
        )
        if cb.vertical && c1 == c2 && sizes_c[c1].kind == SIZE_AUTO
            _has_axis_in_col(axes, axes3, subgrids, c1, rmin, cmin, nrows, ncols) ||
                (sizes_c[c1] = fixed_size(cb.size))
        elseif !cb.vertical && r1 == r2 && sizes_r[r1].kind == SIZE_AUTO
            _has_axis_in_row(axes, axes3, subgrids, r1, rmin, cmin, nrows, ncols) ||
                (sizes_r[r1] = fixed_size(cb.size))
        end
    end

    # Auto-fixed sizing for standalone Label tracks (e.g., fig[0, :] super titles)
    for lb in labels
        r1, r2, c1, c2 = _norm_span(
            lb.row,
            lb.row2,
            lb.col,
            lb.col2,
            rmin,
            cmin,
            nrows,
            ncols,
        )
        if lb.tellheight && r1 == r2 && sizes_r[r1].kind == SIZE_AUTO
            if !_has_axis_in_row(axes, axes3, subgrids, r1, rmin, cmin, nrows, ncols)
                lh = TEXT_HEIGHT_RATIO * lb.fontsize + 2.0 * lb.padding
                sizes_r[r1] = fixed_size(lh)
            end
        end
        if lb.tellwidth && c1 == c2 && sizes_c[c1].kind == SIZE_AUTO
            if !_has_axis_in_col(axes, axes3, subgrids, c1, rmin, cmin, nrows, ncols)
                lw = _string_advance_width(lb.text, lb.fontsize) + 2.0 * lb.padding
                sizes_c[c1] = fixed_size(lw)
            end
        end
    end

    # Auto-fixed sizing for standalone Legend tracks
    for lg in legends
        r1, r2, c1, c2 = _norm_span(
            lg.row,
            lg.row2,
            lg.col,
            lg.col2,
            rmin,
            cmin,
            nrows,
            ncols,
        )
        lw, lh = _measure_legend_box(
            lg.entries,
            lg.title,
            lg.nbanks,
            lg.horizontal,
            lg.padding,
            lg.labelsize,
            lg.titlesize,
        )
        if lg.tellwidth && c1 == c2 && sizes_c[c1].kind == SIZE_AUTO
            _has_axis_in_col(axes, axes3, subgrids, c1, rmin, cmin, nrows, ncols) ||
                (sizes_c[c1] = fixed_size(lw))
        end
        if lg.tellheight && r1 == r2 && sizes_r[r1].kind == SIZE_AUTO
            _has_axis_in_row(axes, axes3, subgrids, r1, rmin, cmin, nrows, ncols) ||
                (sizes_r[r1] = fixed_size(lh))
        end
    end

    rects = solve_grid(
        gx,
        gy,
        gw,
        gh,
        nrows,
        ncols,
        prots,
        sizes_r,
        sizes_c,
        layout.rowgap,
        layout.colgap;
        outside_pad = outside_pad,
    )
    return (rmin, cmin, nrows, ncols, resolved, resolved3, rects)
end

function _find_axis_transform(
    gx::Float64,
    gy::Float64,
    gw::Float64,
    gh::Float64,
    outside_pad::Float64,
    layout::GridLayout,
    axes::Vector{Axis},
    axes3::Vector{Axis3},
    colorbars::Vector{Colorbar},
    legends::Vector{Legend},
    labels::Vector{Label},
    boxes::Vector{Box},
    subgrids::Vector{NestedGrid},
    target_ax::Axis,
)::Tuple{Bool, AxisTransform}
    rmin, cmin, nrows, ncols, resolved, _, rects = _solve_grid_rects(
        gx,
        gy,
        gw,
        gh,
        outside_pad,
        layout,
        axes,
        axes3,
        colorbars,
        legends,
        labels,
        boxes,
        subgrids,
    )
    for i in eachindex(axes)
        ax = axes[i]
        if ax === target_ax
            r1, r2, c1, c2 = _norm_span(
                ax.row,
                ax.row2,
                ax.col,
                ax.col2,
                rmin,
                cmin,
                nrows,
                ncols,
            )
            irect = _apply_aspect(_span_rect(rects, ncols, r1, r2, c1, c2), ax, resolved[i])
            return (
                true,
                AxisTransform(irect, resolved[i], ax.xscale, ax.yscale, ax.xreversed, ax.yreversed),
            )
        end
    end
    for sg in subgrids
        r1, r2, c1, c2 = _norm_span(
            sg.row,
            sg.row2,
            sg.col,
            sg.col2,
            rmin,
            cmin,
            nrows,
            ncols,
        )
        srect = _span_rect(rects, ncols, r1, r2, c1, c2)
        found, t = _find_axis_transform(
            srect.x,
            srect.y,
            srect.w,
            srect.h,
            0.0,
            sg.layout,
            sg.axes,
            sg.axes3,
            sg.colorbars,
            sg.legends,
            sg.labels,
            sg.boxes,
            NestedGrid[],
            target_ax,
        )
        found && return (true, t)
    end
    dummy = AxisTransform(0.0, 0.0, 1.0, 1.0, 0.0, 1.0, 0.0, 1.0, Int64(0), Int64(0), false, false)
    return (false, dummy)
end

function _render_grid_contents!(
    ctx,
    gx::Float64,
    gy::Float64,
    gw::Float64,
    gh::Float64,
    outside_pad::Float64,
    layout::GridLayout,
    axes::Vector{Axis},
    axes3::Vector{Axis3},
    colorbars::Vector{Colorbar},
    legends::Vector{Legend},
    labels::Vector{Label},
    boxes::Vector{Box},
    subgrids::Vector{NestedGrid},
)
    rmin, cmin, nrows, ncols, resolved, resolved3, rects = _solve_grid_rects(
        gx,
        gy,
        gw,
        gh,
        outside_pad,
        layout,
        axes,
        axes3,
        colorbars,
        legends,
        labels,
        boxes,
        subgrids,
    )

    for bx in boxes
        r1, r2, c1, c2 = _norm_span(
            bx.row,
            bx.row2,
            bx.col,
            bx.col2,
            rmin,
            cmin,
            nrows,
            ncols,
        )
        draw_box!(ctx, bx, _span_rect(rects, ncols, r1, r2, c1, c2))
    end
    for i in eachindex(axes)
        ax = axes[i]
        r1, r2, c1, c2 = _norm_span(
            ax.row,
            ax.row2,
            ax.col,
            ax.col2,
            rmin,
            cmin,
            nrows,
            ncols,
        )
        irect = _apply_aspect(_span_rect(rects, ncols, r1, r2, c1, c2), ax, resolved[i])
        draw_axis!(ctx, ax, resolved[i], irect)
    end
    for i in eachindex(axes3)
        ax = axes3[i]
        r1, r2, c1, c2 = _norm_span(
            ax.row,
            ax.row2,
            ax.col,
            ax.col2,
            rmin,
            cmin,
            nrows,
            ncols,
        )
        draw_axis3!(ctx, ax, resolved3[i], _span_rect(rects, ncols, r1, r2, c1, c2))
    end
    for cb in colorbars
        r1, r2, c1, c2 = _norm_span(
            cb.row,
            cb.row2,
            cb.col,
            cb.col2,
            rmin,
            cmin,
            nrows,
            ncols,
        )
        draw_colorbar!(ctx, cb, _span_rect(rects, ncols, r1, r2, c1, c2))
    end
    for lg in legends
        r1, r2, c1, c2 = _norm_span(
            lg.row,
            lg.row2,
            lg.col,
            lg.col2,
            rmin,
            cmin,
            nrows,
            ncols,
        )
        draw_legend!(ctx, lg, _span_rect(rects, ncols, r1, r2, c1, c2))
    end
    for lb in labels
        r1, r2, c1, c2 = _norm_span(
            lb.row,
            lb.row2,
            lb.col,
            lb.col2,
            rmin,
            cmin,
            nrows,
            ncols,
        )
        draw_label!(ctx, lb, _span_rect(rects, ncols, r1, r2, c1, c2))
    end
    for sg in subgrids
        r1, r2, c1, c2 = _norm_span(
            sg.row,
            sg.row2,
            sg.col,
            sg.col2,
            rmin,
            cmin,
            nrows,
            ncols,
        )
        srect = _span_rect(rects, ncols, r1, r2, c1, c2)
        _render_grid_contents!(
            ctx,
            srect.x,
            srect.y,
            srect.w,
            srect.h,
            0.0,
            sg.layout,
            sg.axes,
            sg.axes3,
            sg.colorbars,
            sg.legends,
            sg.labels,
            sg.boxes,
            NestedGrid[],
        )
    end
    return nothing
end

# ── Colorbar ─────────────────────────────────────────────────────────────────
const COLORBAR_SIZE = 12.0
const COLORBAR_TICKLABELPAD = 3.0
const COLORBAR_LABELPADDING = 5.0

function _colorbar_ticks(cb::Colorbar)
    return _resolve_1d_ticks(
        cb.lo,
        cb.hi,
        SCALE_IDENTITY,
        cb.ticks_mode,
        cb.ticks_n,
        cb.ticks_pos,
        cb.ticks_labels,
    )
end

function _colorbar_protrusions(cb::Colorbar)
    _, labels = _colorbar_ticks(cb)
    tlsize = cb.ticklabelsize
    tlen = cb.ticksvisible ? AXIS_TICKSIZE : 0.0
    if cb.vertical
        side = tlen + cb.ticklabelpad + _max_label_width(labels, tlsize)
        if !isempty(cb.label)
            side += COLORBAR_LABELPADDING + TEXT_HEIGHT_RATIO * cb.labelsize
        end
        return cb.flipaxis ?
            Protrusions(0.0, side, 0.0, 0.0) :
            Protrusions(side, 0.0, 0.0, 0.0)
    else
        side = tlen + cb.ticklabelpad + TEXT_HEIGHT_RATIO * tlsize
        if !isempty(cb.label)
            side += COLORBAR_LABELPADDING + TEXT_HEIGHT_RATIO * cb.labelsize
        end
        return cb.flipaxis ?
            Protrusions(0.0, 0.0, side, 0.0) :
            Protrusions(0.0, 0.0, 0.0, side)
    end
end

function draw_colorbar!(ctx, cb::Colorbar, irect::Rect2)
    n = Int64(256)
    pixels = Vector{NTuple{4, Float64}}(undef, n)
    denom = Float64(n - 1)
    if cb.vertical
        for j in 1:n
            pixels[j] = sample_colormap(cb.colormap, Float64(n - j) / denom)
        end
        draw_image_scaled!(
            ctx,
            pixels,
            Int64(1),
            n,
            irect.x,
            irect.y,
            irect.w,
            irect.h,
            true,
        )
    else
        for j in 1:n
            pixels[j] = sample_colormap(cb.colormap, Float64(j - 1) / denom)
        end
        draw_image_scaled!(
            ctx,
            pixels,
            n,
            Int64(1),
            irect.x,
            irect.y,
            irect.w,
            irect.h,
            true,
        )
    end

    if cb.spinewidth > 0.0 && cb.spinecolor[4] > 0.0
        _set_stroke!(ctx, cb.spinecolor, cb.spinewidth)
        set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
        begin_path(ctx)
        rect(ctx, irect.x, irect.y, irect.w, irect.h)
        stroke(ctx)
    end

    ticks, labels = _colorbar_ticks(cb)
    tlsize = cb.ticklabelsize
    span = cb.hi - cb.lo
    tlen = cb.ticksvisible ? AXIS_TICKSIZE : 0.0
    _set_stroke!(ctx, cb.tickcolor, 1.0)
    set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
    for i in eachindex(ticks)
        v = ticks[i]
        lab = labels[i]
        frac = span == 0.0 ? 0.5 : (v - cb.lo) / span
        if cb.vertical
            y = irect.y + irect.h - frac * irect.h
            if cb.flipaxis
                cb.ticksvisible &&
                    _hline!(ctx, irect.x + irect.w, irect.x + irect.w + AXIS_TICKSIZE, y)
                _draw_tick_label!(
                    ctx,
                    lab,
                    irect.x + irect.w + cb.spinewidth + tlen + cb.ticklabelpad,
                    y,
                    tlsize,
                    Int64(0),
                    Int64(2),
                    cb.ticklabelcolor,
                    Int64(400),
                    cb.font_family,
                )
            else
                cb.ticksvisible && _hline!(ctx, irect.x - AXIS_TICKSIZE, irect.x, y)
                _draw_tick_label!(
                    ctx,
                    lab,
                    irect.x - cb.spinewidth - tlen - cb.ticklabelpad,
                    y,
                    tlsize,
                    Int64(2),
                    Int64(2),
                    cb.ticklabelcolor,
                    Int64(400),
                    cb.font_family,
                )
            end
        else
            x = irect.x + frac * irect.w
            if cb.flipaxis
                cb.ticksvisible && _vline!(ctx, x, irect.y - AXIS_TICKSIZE, irect.y)
                _draw_tick_label!(
                    ctx,
                    lab,
                    x,
                    irect.y - cb.spinewidth - tlen - cb.ticklabelpad,
                    tlsize,
                    Int64(1),
                    Int64(3),
                    cb.ticklabelcolor,
                    Int64(400),
                    cb.font_family,
                )
            else
                cb.ticksvisible &&
                    _vline!(ctx, x, irect.y + irect.h, irect.y + irect.h + AXIS_TICKSIZE)
                _draw_tick_label!(
                    ctx,
                    lab,
                    x,
                    irect.y + irect.h + cb.spinewidth + tlen + cb.ticklabelpad,
                    tlsize,
                    Int64(1),
                    Int64(1),
                    cb.ticklabelcolor,
                    Int64(400),
                    cb.font_family,
                )
            end
        end
    end

    if !isempty(cb.label)
        if cb.vertical
            tick_w = _max_label_width(labels, tlsize)
            save(ctx)
            if cb.flipaxis
                translate(
                    ctx,
                    irect.x +
                        irect.w +
                        tlen +
                        cb.ticklabelpad +
                        tick_w +
                        COLORBAR_LABELPADDING +
                        0.5 * TEXT_HEIGHT_RATIO * cb.labelsize,
                    irect.y + 0.5 * irect.h,
                )
                rotate(ctx, pi / 2)
            else
                translate(
                    ctx,
                    irect.x -
                        tlen -
                        cb.ticklabelpad -
                        tick_w -
                        COLORBAR_LABELPADDING -
                        0.5 * TEXT_HEIGHT_RATIO * cb.labelsize,
                    irect.y + 0.5 * irect.h,
                )
                rotate(ctx, -pi / 2)
            end
            _text!(
                ctx,
                cb.label,
                0.0,
                0.0,
                cb.labelsize,
                Int64(1),
                Int64(2),
                cb.textcolor,
                Int64(400),
                cb.font_family,
            )
            restore(ctx)
        else
            if cb.flipaxis
                _text!(
                    ctx,
                    cb.label,
                    irect.x + 0.5 * irect.w,
                    irect.y -
                        tlen -
                        cb.ticklabelpad -
                        TEXT_HEIGHT_RATIO * tlsize -
                        COLORBAR_LABELPADDING,
                    cb.labelsize,
                    Int64(1),
                    Int64(3),
                    cb.textcolor,
                    Int64(400),
                    cb.font_family,
                )
            else
                _text!(
                    ctx,
                    cb.label,
                    irect.x + 0.5 * irect.w,
                    irect.y +
                        irect.h +
                        tlen +
                        cb.ticklabelpad +
                        TEXT_HEIGHT_RATIO * tlsize +
                        COLORBAR_LABELPADDING,
                    cb.labelsize,
                    Int64(1),
                    Int64(1),
                    cb.textcolor,
                    Int64(400),
                    cb.font_family,
                )
            end
        end
    end
    return nothing
end

# ── Label & Box Blocks ───────────────────────────────────────────────────────
function draw_label!(ctx, lb::Label, irect::Rect2)
    tx = lb.halign == 0 ?
        irect.x + lb.padding :
        lb.halign == 2 ? irect.x + irect.w - lb.padding : irect.x + 0.5 * irect.w
    ty = lb.valign == 1 ?
        irect.y + lb.padding :
        lb.valign == 3 ? irect.y + irect.h - lb.padding : irect.y + 0.5 * irect.h
    if abs(lb.rotation) > 1.0e-6
        save(ctx)
        translate(ctx, tx, ty)
        rotate(ctx, -lb.rotation)
        _text!(
            ctx,
            lb.text,
            0.0,
            0.0,
            lb.fontsize,
            lb.halign,
            lb.valign,
            lb.color,
            lb.font_weight,
            lb.font_family,
            lb.font_italic,
        )
        restore(ctx)
    else
        _text!(
            ctx,
            lb.text,
            tx,
            ty,
            lb.fontsize,
            lb.halign,
            lb.valign,
            lb.color,
            lb.font_weight,
            lb.font_family,
            lb.font_italic,
        )
    end
    return nothing
end

function draw_box!(ctx, bx::Box, irect::Rect2)
    x = irect.x
    y = irect.y
    w = irect.w
    h = irect.h
    r = min(bx.cornerradius, 0.5 * min(w, h))
    begin_path(ctx)
    if r > 0.0
        move_to(ctx, x + r, y)
        line_to(ctx, x + w - r, y)
        quadratic_curve_to(ctx, x + w, y, x + w, y + r)
        line_to(ctx, x + w, y + h - r)
        quadratic_curve_to(ctx, x + w, y + h, x + w - r, y + h)
        line_to(ctx, x + r, y + h)
        quadratic_curve_to(ctx, x, y + h, x, y + h - r)
        line_to(ctx, x, y + r)
        quadratic_curve_to(ctx, x, y, x + r, y)
        close_path(ctx)
    else
        rect(ctx, x, y, w, h)
    end
    if bx.color[4] > 0.0
        set_fill_rgba(
            ctx,
            255.0 * bx.color[1],
            255.0 * bx.color[2],
            255.0 * bx.color[3],
            bx.color[4],
        )
        fill_nonzero(ctx)
    end
    if bx.strokewidth > 0.0 && bx.strokecolor[4] > 0.0
        _set_stroke!(ctx, bx.strokecolor, bx.strokewidth)
        set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
        stroke(ctx)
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

function _split_lines(s::String)::Vector{String}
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
    lh = TEXT_HEIGHT_RATIO * size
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

"Render a `TickLabel`, drawing `lab.sup` as a raised superscript at 0.7x size when present."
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
    sup_size = 0.7 * size
    w_base = _string_advance_width(lab.text, size)
    w_sup = _string_advance_width(lab.sup, sup_size)
    w_tot = w_base + w_sup
    x0 = halign == Int64(0) ? x : (halign == Int64(1) ? x - 0.5 * w_tot : x - w_tot)
    y_sup = valign == Int64(1) ? (y - 0.12 * size) :
        valign == Int64(2) ? (y - 0.30 * size) :
        (y - 0.40 * size)
    _text!(ctx, lab.text, x0, y, size, Int64(0), valign, color, weight, fam, italic)
    _text!(
        ctx,
        lab.sup,
        x0 + w_base,
        y_sup,
        sup_size,
        Int64(0),
        valign,
        color,
        weight,
        fam,
        italic,
    )
    return nothing
end

# ── Full 16-Marker Renderer ──────────────────────────────────────────────────
function _polygon_path(n::Int64, r::Float64, phase::Float64)
    codes = Vector{Int64}(undef, n + 1)
    coords = Vector{Float64}(undef, 2 * n)
    for k in 0:(n - 1)
        ang = phase + 2.0 * pi * Float64(k) / Float64(n)
        codes[k + 1] = k == 0 ? PATH_MOVE : PATH_LINE
        coords[2 * k + 1] = r * cos(ang)
        coords[2 * k + 2] = r * sin(ang)
    end
    codes[n + 1] = PATH_CLOSE
    return codes, coords
end

function _star5_path(r_outer::Float64, r_inner::Float64)
    codes = Vector{Int64}(undef, 11)
    coords = Vector{Float64}(undef, 20)
    for k in 0:9
        ang = pi / 2.0 + pi * Float64(k) / 5.0
        r = iseven(k) ? r_outer : r_inner
        codes[k + 1] = k == 0 ? PATH_MOVE : PATH_LINE
        coords[2 * k + 1] = r * cos(ang)
        coords[2 * k + 2] = r * sin(ang)
    end
    codes[11] = PATH_CLOSE
    return codes, coords
end

function _cross_path(arm::Float64, half_t::Float64)
    a = arm
    t = half_t
    codes = Int64[
        PATH_MOVE,
        PATH_LINE,
        PATH_LINE,
        PATH_LINE,
        PATH_LINE,
        PATH_LINE,
        PATH_LINE,
        PATH_LINE,
        PATH_LINE,
        PATH_LINE,
        PATH_LINE,
        PATH_LINE,
        PATH_CLOSE,
    ]
    coords = Float64[
        -t,
        a,
        t,
        a,
        t,
        t,
        a,
        t,
        a,
        -t,
        t,
        -t,
        t,
        -a,
        -t,
        -a,
        -t,
        -t,
        -a,
        -t,
        -a,
        t,
        -t,
        t,
    ]
    return codes, coords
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
)
    if marker == MARKER_CHAR
        if abs(rot) > 1.0e-6
            save(ctx)
            translate(ctx, mx, my)
            rotate(ctx, -rot)
            _text!(ctx, marker_char, 0.0, 0.0, ms, Int64(1), Int64(2), col, Int64(400), fam)
            restore(ctx)
        else
            _text!(ctx, marker_char, mx, my, ms, Int64(1), Int64(2), col, Int64(400), fam)
        end
        return nothing
    end

    if marker == MARKER_CIRCLE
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
            2.0 * h,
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

    # General rotated / polygon BezierPath marker in unit frame scaled by ms
    eff_rot = marker == MARKER_XCROSS ? (rot + pi / 4.0) : rot
    c = cos(-eff_rot) * ms
    s = sin(-eff_rot) * ms
    m11 = c
    m12 = s
    m21 = -s
    m22 = c
    if marker == MARKER_RECT
        h = RECT_HALF
        codes = Int64[PATH_MOVE, PATH_LINE, PATH_LINE, PATH_LINE, PATH_CLOSE]
        coords = Float64[-h, -h, h, -h, h, h, -h, h]
        draw_marker_path!(
            ctx,
            mx,
            my,
            m11,
            m12,
            m21,
            m22,
            codes,
            coords,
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
    elseif marker == MARKER_DIAMOND
        codes, coords = _polygon_path(Int64(4), 0.42, 0.0)
        draw_marker_path!(
            ctx,
            mx,
            my,
            m11,
            m12,
            m21,
            m22,
            codes,
            coords,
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
    elseif marker == MARKER_UTRIANGLE
        codes, coords = _polygon_path(Int64(3), 0.43, pi / 2.0)
        draw_marker_path!(
            ctx,
            mx,
            my,
            m11,
            m12,
            m21,
            m22,
            codes,
            coords,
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
    elseif marker == MARKER_DTRIANGLE
        codes, coords = _polygon_path(Int64(3), 0.43, -pi / 2.0)
        draw_marker_path!(
            ctx,
            mx,
            my,
            m11,
            m12,
            m21,
            m22,
            codes,
            coords,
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
    elseif marker == MARKER_LTRIANGLE
        codes, coords = _polygon_path(Int64(3), 0.43, Float64(pi))
        draw_marker_path!(
            ctx,
            mx,
            my,
            m11,
            m12,
            m21,
            m22,
            codes,
            coords,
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
    elseif marker == MARKER_RTRIANGLE
        codes, coords = _polygon_path(Int64(3), 0.43, 0.0)
        draw_marker_path!(
            ctx,
            mx,
            my,
            m11,
            m12,
            m21,
            m22,
            codes,
            coords,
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
    elseif marker == MARKER_CROSS || marker == MARKER_XCROSS
        codes, coords = _cross_path(0.38, 0.11)
        draw_marker_path!(
            ctx,
            mx,
            my,
            m11,
            m12,
            m21,
            m22,
            codes,
            coords,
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
    elseif marker == MARKER_STAR5
        codes, coords = _star5_path(0.45, 0.19)
        draw_marker_path!(
            ctx,
            mx,
            my,
            m11,
            m12,
            m21,
            m22,
            codes,
            coords,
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
    elseif marker == MARKER_HEXAGON
        codes, coords = _polygon_path(Int64(6), 0.38, 0.0)
        draw_marker_path!(
            ctx,
            mx,
            my,
            m11,
            m12,
            m21,
            m22,
            codes,
            coords,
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
    elseif marker == MARKER_PENTAGON
        codes, coords = _polygon_path(Int64(5), 0.39, pi / 2.0)
        draw_marker_path!(
            ctx,
            mx,
            my,
            m11,
            m12,
            m21,
            m22,
            codes,
            coords,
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
    elseif marker == MARKER_OCTAGON
        codes, coords = _polygon_path(Int64(8), 0.38, pi / 8.0)
        draw_marker_path!(
            ctx,
            mx,
            my,
            m11,
            m12,
            m21,
            m22,
            codes,
            coords,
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
    elseif marker == MARKER_HLINE
        codes = Int64[PATH_MOVE, PATH_LINE, PATH_LINE, PATH_LINE, PATH_CLOSE]
        coords = Float64[-0.42, -0.09, 0.42, -0.09, 0.42, 0.09, -0.42, 0.09]
        draw_marker_path!(
            ctx,
            mx,
            my,
            m11,
            m12,
            m21,
            m22,
            codes,
            coords,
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
    elseif marker == MARKER_VLINE
        codes = Int64[PATH_MOVE, PATH_LINE, PATH_LINE, PATH_LINE, PATH_CLOSE]
        coords = Float64[-0.09, -0.42, 0.09, -0.42, 0.09, 0.42, -0.09, 0.42]
        draw_marker_path!(
            ctx,
            mx,
            my,
            m11,
            m12,
            m21,
            m22,
            codes,
            coords,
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
    else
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
    end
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

function _draw_plot_primary!(ctx, ax::Axis, t::AxisTransform, kind::Int64, idx::Int64)
    if kind == PLOT_LINES
        p = ax.lines[idx]
        pts = _project_xy(t, p.x, p.y)
        pattern = _linestyle_pattern(p.linestyle, p.dash_pattern, p.linewidth)
        if !isempty(p.colors) && length(p.colors) == length(pts)
            lws = fill(p.linewidth, length(pts))
            unscaled = _linestyle_unscaled_pattern(p.linestyle, p.dash_pattern)
            draw_lines_multi!(
                ctx,
                pts,
                true,
                p.colors,
                lws,
                unscaled,
                THEME_LINECAP,
                THEME_JOINSTYLE,
                2.0 / sin(THEME_MITER_LIMIT_ANGLE / 2.0) / 2.0,
            )
        else
            draw_lines!(
                ctx,
                pts,
                true,
                p.color[1],
                p.color[2],
                p.color[3],
                p.color[4],
                p.linewidth,
                pattern,
                THEME_LINECAP,
                THEME_JOINSTYLE,
                2.0 / sin(THEME_MITER_LIMIT_ANGLE / 2.0) / 2.0,
            )
        end
    elseif kind == PLOT_SCATTER
        p = ax.scatters[idx]
        has_cols = !isempty(p.colors)
        has_sizes = !isempty(p.markersizes)
        for i in eachindex(p.x)
            mx = px_x(t, p.x[i])
            my = px_y(t, p.y[i])
            (isfinite(mx) && isfinite(my)) || continue
            col = (has_cols && i <= length(p.colors)) ? p.colors[i] : p.color
            ms = (has_sizes && i <= length(p.markersizes)) ? p.markersizes[i] : p.markersize
            _draw_single_marker!(
                ctx,
                p.marker,
                p.marker_char,
                mx,
                my,
                ms,
                p.rotation,
                col,
                p.strokecolor,
                p.strokewidth,
                ax.font_family,
            )
        end
    elseif kind == PLOT_BARPLOT
        p = ax.bars[idx]
        n = length(p.x)
        if p.horizontal
            barh = p.width / (t.yspan == 0.0 ? 1.0 : t.yspan) * t.rh
            for i in 1:n
                cy = px_y(t, p.x[i])
                base = isempty(p.fillto) ? 0.0 : p.fillto[i]
                x0 = px_x(t, base)
                xtop = px_x(t, p.y[i])
                bc = isempty(p.colors) ? p.color : p.colors[i]
                draw_poly_rect!(
                    ctx,
                    min(x0, xtop),
                    cy - 0.5 * barh,
                    abs(xtop - x0),
                    barh,
                    bc[1],
                    bc[2],
                    bc[3],
                    bc[4],
                    p.strokecolor[1],
                    p.strokecolor[2],
                    p.strokecolor[3],
                    p.strokecolor[4],
                    p.strokewidth,
                    no_dash(),
                    THEME_LINECAP,
                    THEME_JOINSTYLE,
                    4.0,
                )
            end
        else
            barw = p.width / (t.xspan == 0.0 ? 1.0 : t.xspan) * t.rw
            for i in 1:n
                cx = px_x(t, p.x[i])
                base = isempty(p.fillto) ? 0.0 : p.fillto[i]
                y0 = px_y(t, base)
                ytop = px_y(t, p.y[i])
                bc = isempty(p.colors) ? p.color : p.colors[i]
                draw_poly_rect!(
                    ctx,
                    cx - 0.5 * barw,
                    min(y0, ytop),
                    barw,
                    abs(y0 - ytop),
                    bc[1],
                    bc[2],
                    bc[3],
                    bc[4],
                    p.strokecolor[1],
                    p.strokecolor[2],
                    p.strokecolor[3],
                    p.strokecolor[4],
                    p.strokewidth,
                    no_dash(),
                    THEME_LINECAP,
                    THEME_JOINSTYLE,
                    4.0,
                )
            end
        end
    elseif kind == PLOT_HEATMAP
        p = ax.heatmaps[idx]
        nx = p.nx
        ny = p.ny
        lo_hi = _extrema_finite(p.values)
        lo = isnan(p.colorrange_min) ? lo_hi[1] : p.colorrange_min
        hi = isnan(p.colorrange_max) ? lo_hi[2] : p.colorrange_max
        pixels = Vector{NTuple{4, Float64}}(undef, nx * ny)
        for k in 1:(nx * ny)
            pixels[k] = sample_colormap(p.colormap, p.values[k], lo, hi)
        end
        if ax.xscale == SCALE_IDENTITY &&
                ax.yscale == SCALE_IDENTITY &&
                _is_regular_edges(p.xs) &&
                _is_regular_edges(p.ys)
            x0 = px_x(t, p.xs[1])
            x1 = px_x(t, p.xs[end])
            y0p = px_y(t, p.ys[1])
            y1p = px_y(t, p.ys[end])
            draw_image_scaled!(
                ctx,
                pixels,
                Int64(nx),
                Int64(ny),
                x0,
                y0p,
                x1 - x0,
                y1p - y0p,
                false,
            )
        else
            stride = nx + Int64(1)
            xys = Vector{NTuple{2, Float64}}(undef, stride * (ny + Int64(1)))
            for j in Int64(0):ny
                yj = px_y(t, p.ys[j + 1])
                row_off = j * stride
                for i in Int64(1):stride
                    xys[i + row_off] = (px_x(t, p.xs[i]), yj)
                end
            end
            draw_rect_heatmap!(ctx, xys, Int64(nx), Int64(ny), pixels)
        end
    else
        # PLOT_IMAGE
        p = ax.images[idx]
        x0 = px_x(t, p.x0)
        x1 = px_x(t, p.x1)
        y0p = px_y(t, p.y0)
        y1p = px_y(t, p.y1)
        draw_image_scaled!(
            ctx,
            p.pixels,
            p.ni,
            p.nj,
            x0,
            y0p,
            x1 - x0,
            y1p - y0p,
            p.interpolate,
        )
    end
    return nothing
end

function _draw_plot_extended!(
    ctx,
    ax::Axis,
    t::AxisTransform,
    res::ResolvedAxis,
    kind::Int64,
    idx::Int64,
)
    if kind == PLOT_HVLINES
        p = ax.hvlines[idx]
        pattern = _linestyle_pattern(p.linestyle, p.dash_pattern, p.linewidth)
        for v in p.values
            pts = p.horizontal ?
                NTuple{2, Float64}[(t.rx, px_y(t, v)), (t.rx + t.rw, px_y(t, v))] :
                NTuple{2, Float64}[(px_x(t, v), t.ry), (px_x(t, v), t.ry + t.rh)]
            draw_lines!(
                ctx,
                pts,
                true,
                p.color[1],
                p.color[2],
                p.color[3],
                p.color[4],
                p.linewidth,
                pattern,
                THEME_LINECAP,
                THEME_JOINSTYLE,
                10.0,
            )
        end
    elseif kind == PLOT_HVSPAN
        p = ax.hvspans[idx]
        for i in eachindex(p.los)
            if p.horizontal
                y1 = px_y(t, p.his[i])
                y2 = px_y(t, p.los[i])
                fill_rect_rgba!(ctx, t.rx, min(y1, y2), t.rw, abs(y2 - y1), p.color)
            else
                x1 = px_x(t, p.los[i])
                x2 = px_x(t, p.his[i])
                fill_rect_rgba!(ctx, min(x1, x2), t.ry, abs(x2 - x1), t.rh, p.color)
            end
        end
    elseif kind == PLOT_ABLINES
        p = ax.ablines[idx]
        pattern = _linestyle_pattern(p.linestyle, p.dash_pattern, p.linewidth)
        for i in eachindex(p.intercepts)
            a = p.intercepts[i]
            b = p.slopes[i]
            y_at_min = a + b * res.xmin
            y_at_max = a + b * res.xmax
            pts = NTuple{
                2,
                Float64,
            }[
                (px_x(t, res.xmin), px_y(t, y_at_min)),
                (px_x(t, res.xmax), px_y(t, y_at_max)),
            ]
            draw_lines!(
                ctx,
                pts,
                true,
                p.color[1],
                p.color[2],
                p.color[3],
                p.color[4],
                p.linewidth,
                pattern,
                THEME_LINECAP,
                THEME_JOINSTYLE,
                10.0,
            )
        end
    elseif kind == PLOT_SEGMENTS
        p = ax.segments[idx]
        pts = _project_xy(t, p.x, p.y)
        unscaled = _linestyle_unscaled_pattern(p.linestyle, p.dash_pattern)
        set_line_cap(ctx, THEME_LINECAP)
        cols = Vector{NTuple{4, Float64}}(undef, length(pts))
        lws = Vector{Float64}(undef, length(pts))
        for k in eachindex(pts)
            cols[k] = p.color
            lws[k] = p.linewidth
        end
        draw_multi_segments!(ctx, pts, cols, lws, unscaled)
    elseif kind == PLOT_FILLEDCURVE
        p = ax.filledcurves[idx]
        isempty(p.x) && return nothing
        ring = Vector{NTuple{2, Float64}}(undef, length(p.x) + 2)
        for i in eachindex(p.x)
            ring[i] = (px_x(t, p.x[i]), px_y(t, p.y[i]))
        end
        ring[length(p.x) + 1] = (px_x(t, p.x[end]), px_y(t, p.baseline))
        ring[length(p.x) + 2] = (px_x(t, p.x[1]), px_y(t, p.baseline))
        rings = Vector{Vector{NTuple{2, Float64}}}(undef, 1)
        rings[1] = ring
        draw_poly_rings!(
            ctx,
            rings,
            p.color[1],
            p.color[2],
            p.color[3],
            p.color[4],
            p.strokecolor[1],
            p.strokecolor[2],
            p.strokecolor[3],
            p.strokecolor[4],
            p.strokewidth,
            no_dash(),
            THEME_LINECAP,
            THEME_JOINSTYLE,
            4.0,
        )
    elseif kind == PLOT_BAND
        # NaN-splitting band rendering: contiguous finite runs become separate polygon rings
        p = ax.bands[idx]
        n = length(p.x)
        rings = Vector{Vector{NTuple{2, Float64}}}()
        i = 1
        while i <= n
            while i <= n &&
                    !(isfinite(p.x[i]) && isfinite(p.ylow[i]) && isfinite(p.yhigh[i]))
                i += 1
            end
            i > n && break
            j = i
            while j <= n && isfinite(p.x[j]) && isfinite(p.ylow[j]) && isfinite(p.yhigh[j])
                j += 1
            end
            seg_len = j - i
            if seg_len >= 2
                ring = Vector{NTuple{2, Float64}}(undef, 2 * seg_len)
                for k in 0:(seg_len - 1)
                    ring[k + 1] = (px_x(t, p.x[i + k]), px_y(t, p.yhigh[i + k]))
                end
                for k in 0:(seg_len - 1)
                    ring[seg_len + k + 1] = (
                        px_x(t, p.x[j - 1 - k]),
                        px_y(t, p.ylow[j - 1 - k]),
                    )
                end
                push!(rings, ring)
            end
            i = j + 1
        end
        isempty(rings) ||
            draw_poly_rings!(
                ctx,
                rings,
                p.color[1],
                p.color[2],
                p.color[3],
                p.color[4],
                p.strokecolor[1],
                p.strokecolor[2],
                p.strokecolor[3],
                p.strokecolor[4],
                p.strokewidth,
                no_dash(),
                THEME_LINECAP,
                THEME_JOINSTYLE,
                4.0,
            )
    elseif kind == PLOT_POLY
        p = ax.polys[idx]
        nrings = length(p.ring_starts)
        rings = Vector{Vector{NTuple{2, Float64}}}(undef, nrings)
        for ri in 1:nrings
            lo = p.ring_starts[ri]
            hi = ri < nrings ? p.ring_starts[ri + 1] - 1 : length(p.xs)
            ring = Vector{NTuple{2, Float64}}(undef, hi - lo + 1)
            for i in lo:hi
                ring[i - lo + 1] = (px_x(t, p.xs[i]), px_y(t, p.ys[i]))
            end
            rings[ri] = ring
        end
        draw_poly_rings!(
            ctx,
            rings,
            p.color[1],
            p.color[2],
            p.color[3],
            p.color[4],
            p.strokecolor[1],
            p.strokecolor[2],
            p.strokecolor[3],
            p.strokecolor[4],
            p.strokewidth,
            no_dash(),
            THEME_LINECAP,
            THEME_JOINSTYLE,
            4.0,
        )
    elseif kind == PLOT_MESH
        p = ax.meshes[idx]
        n = length(p.vx)
        mw = Int64(round(t.rw))
        mh = Int64(round(t.rh))
        fx = Vector{Float64}(undef, n)
        fy = Vector{Float64}(undef, n)
        for i in 1:n
            fx[i] = px_x(t, p.vx[i]) - t.rx
            fy[i] = px_y(t, p.vy[i]) - t.ry
        end
        draw_mesh!(ctx, fx, fy, p.vz, p.vr, p.vg, p.vb, p.va, p.faces, t.rx, t.ry, mw, mh)
    elseif kind == PLOT_TEXT
        p = ax.texts[idx]
        for i in eachindex(p.x)
            tx = p.space_relative ? (t.rx + p.x[i] * t.rw) : px_x(t, p.x[i])
            ty = p.space_relative ? (t.ry + t.rh - p.y[i] * t.rh) : px_y(t, p.y[i])
            (isfinite(tx) && isfinite(ty)) || continue
            tx += p.offset_x
            ty -= p.offset_y
            s = i <= length(p.texts) ? p.texts[i] : ""
            if abs(p.rotation) > 1.0e-6
                save(ctx)
                translate(ctx, tx, ty)
                rotate(ctx, -p.rotation)
                _text!(
                    ctx,
                    s,
                    0.0,
                    0.0,
                    p.fontsize,
                    p.halign,
                    p.valign,
                    p.color,
                    p.font_weight,
                    p.font_family,
                    p.font_italic,
                )
                restore(ctx)
            else
                _text!(
                    ctx,
                    s,
                    tx,
                    ty,
                    p.fontsize,
                    p.halign,
                    p.valign,
                    p.color,
                    p.font_weight,
                    p.font_family,
                    p.font_italic,
                )
            end
        end
    else
        # PLOT_ARROWS
        p = ax.arrows[idx]
        sc = p.lengthscale
        has_cols = !isempty(p.colors)
        set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
        set_line_cap(ctx, Int64(0))
        for i in eachindex(p.x)
            x0 = p.x[i]
            y0 = p.y[i]
            dx = p.u[i] * sc
            dy = p.v[i] * sc
            x1 = p.align_center ? x0 - 0.5 * dx : x0
            y1 = p.align_center ? y0 - 0.5 * dy : y0
            x2 = p.align_center ? x0 + 0.5 * dx : x0 + dx
            y2 = p.align_center ? y0 + 0.5 * dy : y0 + dy
            px1 = px_x(t, x1)
            py1 = px_y(t, y1)
            px2 = px_x(t, x2)
            py2 = px_y(t, y2)
            (isfinite(px1) && isfinite(py1) && isfinite(px2) && isfinite(py2)) || continue
            pdx = px2 - px1
            pdy = py2 - py1
            plen = hypot(pdx, pdy)
            plen > 1.0e-6 || continue
            ux = pdx / plen
            uy = pdy / plen
            head_len = min(p.arrowsize, 0.45 * plen)
            head_w = 0.55 * head_len
            bx = px2 - head_len * ux
            by = py2 - head_len * uy
            col = (has_cols && i <= length(p.colors)) ? p.colors[i] : p.color
            _set_stroke!(ctx, col, p.linewidth)
            begin_path(ctx)
            move_to(ctx, px1, py1)
            line_to(ctx, bx, by)
            stroke(ctx)
            # Filled triangular arrowhead
            set_fill_rgba(ctx, 255.0 * col[1], 255.0 * col[2], 255.0 * col[3], col[4])
            begin_path(ctx)
            move_to(ctx, px2, py2)
            line_to(ctx, bx - head_w * uy, by + head_w * ux)
            line_to(ctx, bx + head_w * uy, by - head_w * ux)
            close_path(ctx)
            fill_nonzero(ctx)
        end
    end
    return nothing
end

function draw_axis!(ctx, ax::Axis, res::ResolvedAxis, irect::Rect2)
    t = AxisTransform(irect, res, ax.xscale, ax.yscale, ax.xreversed, ax.yreversed)

    # axis background (skip if fully transparent)
    if ax.backgroundcolor[4] > 0.0
        fill_rect_rgba!(ctx, irect.x, irect.y, irect.w, irect.h, ax.backgroundcolor)
    end

    # grid (under the data); minor grid first (Makie z-order)
    set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
    if ax.xminorgridvisible
        _set_stroke!(ctx, ax.xminorgridcolor, 1.0)
        for v in _minor_positions(res.xticks, ax.xminorticks_n, ax.xscale)
            xv = px_x(t, v)
            (xv >= irect.x && xv <= irect.x + irect.w) &&
                _vline!(ctx, xv, irect.y, irect.y + irect.h)
        end
    end
    if ax.yminorgridvisible
        _set_stroke!(ctx, ax.yminorgridcolor, 1.0)
        for v in _minor_positions(res.yticks, ax.yminorticks_n, ax.yscale)
            yv = px_y(t, v)
            (yv >= irect.y && yv <= irect.y + irect.h) &&
                _hline!(ctx, irect.x, irect.x + irect.w, yv)
        end
    end
    if ax.xgridvisible
        _set_stroke!(ctx, ax.xgridcolor, ax.xgridwidth)
        for v in res.xticks
            xv = px_x(t, v)
            (xv >= irect.x - 0.5 && xv <= irect.x + irect.w + 0.5) &&
                _vline!(ctx, xv, irect.y, irect.y + irect.h)
        end
    end
    if ax.ygridvisible
        _set_stroke!(ctx, ax.ygridcolor, ax.ygridwidth)
        for v in res.yticks
            yv = px_y(t, v)
            (yv >= irect.y - 0.5 && yv <= irect.y + irect.h + 0.5) &&
                _hline!(ctx, irect.x, irect.x + irect.w, yv)
        end
    end

    # plots, clipped to the axis rect
    save(ctx)
    begin_path(ctx)
    rect(ctx, t.rx, t.ry, t.rw, t.rh)
    clip_nonzero(ctx)
    for (kind, idx) in ax.plot_order
        if kind <= PLOT_IMAGE
            _draw_plot_primary!(ctx, ax, t, kind, idx)
        else
            _draw_plot_extended!(ctx, ax, t, res, kind, idx)
        end
    end
    restore(ctx)

    # spines (over the data), per-side visibility and colors
    if ax.spinewidth > 0.0
        set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
        if ax.leftspinevisible
            _set_stroke!(ctx, ax.leftspinecolor, ax.spinewidth)
            _vline!(ctx, irect.x, irect.y, irect.y + irect.h)
        end
        if ax.rightspinevisible
            _set_stroke!(ctx, ax.rightspinecolor, ax.spinewidth)
            _vline!(ctx, irect.x + irect.w, irect.y, irect.y + irect.h)
        end
        if ax.topspinevisible
            _set_stroke!(ctx, ax.topspinecolor, ax.spinewidth)
            _hline!(ctx, irect.x, irect.x + irect.w, irect.y)
        end
        if ax.bottomspinevisible
            _set_stroke!(ctx, ax.bottomspinecolor, ax.spinewidth)
            _hline!(ctx, irect.x, irect.x + irect.w, irect.y + irect.h)
        end
    end

    # ticks + tick labels
    xtlsize = ax.xticklabelsize
    ytlsize = ax.yticklabelsize
    set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
    if ax.xminorticksvisible
        _set_stroke!(ctx, ax.xtickcolor, ax.xtickwidth)
        for v in _minor_positions(res.xticks, ax.xminorticks_n, ax.xscale)
            x = px_x(t, v)
            (x >= irect.x && x <= irect.x + irect.w) &&
                _vline!(ctx, x, irect.y + irect.h, irect.y + irect.h + AXIS_MINORTICKSIZE)
        end
    end
    if ax.yminorticksvisible
        _set_stroke!(ctx, ax.ytickcolor, ax.ytickwidth)
        for v in _minor_positions(res.yticks, ax.yminorticks_n, ax.yscale)
            y = px_y(t, v)
            (y >= irect.y && y <= irect.y + irect.h) &&
                _hline!(ctx, irect.x - AXIS_MINORTICKSIZE, irect.x, y)
        end
    end
    if ax.xticksvisible
        _set_stroke!(ctx, ax.xtickcolor, ax.xtickwidth)
    end
    for i in eachindex(res.xticks)
        v = res.xticks[i]
        lab = res.xticklabels[i]
        x = px_x(t, v)
        (x >= irect.x - 0.5 && x <= irect.x + irect.w + 0.5) || continue
        ax.xticksvisible &&
            _vline!(ctx, x, irect.y + irect.h, irect.y + irect.h + ax.xticksize)
        if ax.xticklabelsvisible
            ly = irect.y +
                irect.h +
                ax.spinewidth +
                (ax.xticksvisible ? ax.xticksize : 0.0) +
                AXIS_XTICKLABELPAD
            if abs(ax.xticklabelrotation) > 1.0e-6
                save(ctx)
                translate(ctx, x, ly)
                rotate(ctx, -ax.xticklabelrotation)
                ha = ax.xticklabelrotation > 0.0 ? Int64(2) : Int64(0)
                _draw_tick_label!(
                    ctx,
                    lab,
                    0.0,
                    0.0,
                    xtlsize,
                    ha,
                    Int64(1),
                    ax.xticklabelcolor,
                    Int64(400),
                    ax.font_family,
                )
                restore(ctx)
            else
                _draw_tick_label!(
                    ctx,
                    lab,
                    x,
                    ly,
                    xtlsize,
                    Int64(1),
                    Int64(1),
                    ax.xticklabelcolor,
                    Int64(400),
                    ax.font_family,
                )
            end
        end
    end
    if ax.yticksvisible
        _set_stroke!(ctx, ax.ytickcolor, ax.ytickwidth)
    end
    for i in eachindex(res.yticks)
        v = res.yticks[i]
        lab = res.yticklabels[i]
        y = px_y(t, v)
        (y >= irect.y - 0.5 && y <= irect.y + irect.h + 0.5) || continue
        ax.yticksvisible && _hline!(ctx, irect.x - ax.yticksize, irect.x, y)
        if ax.yticklabelsvisible
            lx = irect.x -
                ax.spinewidth -
                (ax.yticksvisible ? ax.yticksize : 0.0) -
                AXIS_YTICKLABELPAD
            if abs(ax.yticklabelrotation) > 1.0e-6
                save(ctx)
                translate(ctx, lx, y)
                rotate(ctx, -ax.yticklabelrotation)
                _draw_tick_label!(
                    ctx,
                    lab,
                    0.0,
                    0.0,
                    ytlsize,
                    Int64(2),
                    Int64(2),
                    ax.yticklabelcolor,
                    Int64(400),
                    ax.font_family,
                )
                restore(ctx)
            else
                _draw_tick_label!(
                    ctx,
                    lab,
                    lx,
                    y,
                    ytlsize,
                    Int64(2),
                    Int64(2),
                    ax.yticklabelcolor,
                    Int64(400),
                    ax.font_family,
                )
            end
        end
    end

    # title (BOLD — Makie titlefont :bold) + subtitle + axis labels
    title_x = ax.titlealign == 0 ?
        irect.x :
        ax.titlealign == 2 ? irect.x + irect.w : irect.x + 0.5 * irect.w
    title_halign = ax.titlealign == 0 ? Int64(0) : ax.titlealign == 2 ? Int64(2) : Int64(1)
    sub_h = (ax.subtitlevisible && !isempty(ax.subtitle)) ?
        TEXT_HEIGHT_RATIO * ax.subtitlesize + ax.subtitlegap :
        0.0
    if ax.subtitlevisible && !isempty(ax.subtitle)
        _text!(
            ctx,
            ax.subtitle,
            title_x,
            irect.y - ax.subtitlegap,
            ax.subtitlesize,
            title_halign,
            Int64(3),
            ax.subtitlecolor,
            Int64(400),
            ax.font_family,
        )
    end
    if ax.titlevisible && !isempty(ax.title)
        _text!(
            ctx,
            ax.title,
            title_x,
            irect.y - sub_h - ax.titlegap,
            ax.titlesize,
            title_halign,
            Int64(3),
            ax.titlecolor,
            Int64(700),
            ax.font_family,
        )
    end
    if ax.xlabelvisible && !isempty(ax.xlabel)
        xlabel_y = irect.y + irect.h + res.prot.b - TEXT_HEIGHT_RATIO * ax.xlabelsize
        _text!(
            ctx,
            ax.xlabel,
            irect.x + 0.5 * irect.w,
            xlabel_y,
            ax.xlabelsize,
            Int64(1),
            Int64(1),
            ax.xlabelcolor,
            Int64(400),
            ax.font_family,
        )
    end
    if ax.ylabelvisible && !isempty(ax.ylabel)
        save(ctx)
        translate(
            ctx,
            irect.x - res.prot.l + TEXT_HEIGHT_RATIO * ax.ylabelsize * 0.5,
            irect.y + 0.5 * irect.h,
        )
        rotate(ctx, -pi / 2)
        _text!(
            ctx,
            ax.ylabel,
            0.0,
            0.0,
            ax.ylabelsize,
            Int64(1),
            Int64(2),
            ax.ylabelcolor,
            Int64(400),
            ax.font_family,
        )
        restore(ctx)
    end

    ax.legend_active && _draw_axis_legend!(ctx, ax, irect)
    return nothing
end

# ── Shared Legend Rendering (axislegend + standalone Legend block) ───────────
const LEGEND_PAD = 6.0
const LEGEND_MARGIN = 6.0
const LEGEND_PATCH = 20.0
const LEGEND_PATCHLABELGAP = 5.0
const LEGEND_ROWGAP = 3.0
const LEGEND_COLGAP = 16.0

function _measure_legend_box(
    entries::Vector{LegendEntry},
    title::String,
    nbanks_in::Int64,
    horizontal::Bool,
    pad::Float64,
    lsize::Float64,
    tsize::Float64,
)
    n = length(entries)
    n == 0 && return (0.0, 0.0)
    nbanks = horizontal ? n : (nbanks_in < 1 ? Int64(1) : nbanks_in)
    nrows = Int64(cld(n, nbanks))
    total_w = 2.0 * pad + LEGEND_COLGAP * Float64(nbanks - 1)
    for b in 1:nbanks
        w = 0.0
        for r in 1:nrows
            i = (b - 1) * nrows + r
            i <= n || continue
            lw = _string_advance_width(entries[i].label, lsize)
            lw > w && (w = lw)
        end
        total_w += LEGEND_PATCH + LEGEND_PATCHLABELGAP + w
    end
    title_h = 0.0
    if !isempty(title)
        tw = _string_advance_width(title, tsize) + 2.0 * pad
        tw > total_w && (total_w = tw)
        title_h = TEXT_HEIGHT_RATIO * tsize + LEGEND_ROWGAP
    end
    rowh = max(LEGEND_PATCH, TEXT_HEIGHT_RATIO * lsize)
    total_h = 2.0 * pad +
        title_h +
        Float64(nrows) * rowh +
        Float64(nrows - 1) * LEGEND_ROWGAP
    return (total_w, total_h)
end

function _draw_legend_box!(
    ctx,
    entries::Vector{LegendEntry},
    title::String,
    x0::Float64,
    y0::Float64,
    total_w::Float64,
    total_h::Float64,
    nbanks_in::Int64,
    horizontal::Bool,
    framevisible::Bool,
    framecolor::NTuple{4, Float64},
    bgcolor::NTuple{4, Float64},
    textcolor::NTuple{4, Float64},
    pad::Float64,
    lsize::Float64,
    tsize::Float64,
    fam::Int64,
)
    n = length(entries)
    n == 0 && return nothing
    nbanks = horizontal ? n : (nbanks_in < 1 ? Int64(1) : nbanks_in)
    nrows = Int64(cld(n, nbanks))
    bankw = Vector{Float64}(undef, nbanks)
    for b in 1:nbanks
        w = 0.0
        for r in 1:nrows
            i = (b - 1) * nrows + r
            i <= n || continue
            lw = _string_advance_width(entries[i].label, lsize)
            lw > w && (w = lw)
        end
        bankw[b] = LEGEND_PATCH + LEGEND_PATCHLABELGAP + w
    end

    if bgcolor[4] > 0.0
        fill_rect_rgba!(ctx, x0, y0, total_w, total_h, bgcolor)
    end
    if framevisible && framecolor[4] > 0.0
        _set_stroke!(ctx, framecolor, 1.0)
        set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
        begin_path(ctx)
        rect(ctx, x0, y0, total_w, total_h)
        stroke(ctx)
    end

    y_off = y0 + pad
    if !isempty(title)
        _text!(
            ctx,
            title,
            x0 + 0.5 * total_w,
            y_off,
            tsize,
            Int64(1),
            Int64(1),
            textcolor,
            Int64(700),
            fam,
        )
        y_off += TEXT_HEIGHT_RATIO * tsize + LEGEND_ROWGAP
    end

    rowh = max(LEGEND_PATCH, TEXT_HEIGHT_RATIO * lsize)
    bx = x0 + pad
    for b in 1:nbanks
        for r in 1:nrows
            i = (b - 1) * nrows + r
            i <= n || continue
            py = y_off + Float64(r - 1) * (rowh + LEGEND_ROWGAP)
            cy = py + 0.5 * rowh
            e = entries[i]
            if e.kind == LEGEND_ELEM_LINE
                pattern = _linestyle_pattern(e.linestyle, e.dash_pattern, e.linewidth)
                pts = NTuple{2, Float64}[(bx, cy), (bx + LEGEND_PATCH, cy)]
                draw_lines!(
                    ctx,
                    pts,
                    true,
                    e.color[1],
                    e.color[2],
                    e.color[3],
                    e.color[4],
                    e.linewidth,
                    pattern,
                    THEME_LINECAP,
                    THEME_JOINSTYLE,
                    10.0,
                )
            elseif e.kind == LEGEND_ELEM_MARKER
                mx = bx + 0.5 * LEGEND_PATCH
                _draw_single_marker!(
                    ctx,
                    e.marker,
                    e.marker_char,
                    mx,
                    cy,
                    e.markersize,
                    0.0,
                    e.color,
                    e.strokecolor,
                    e.strokewidth,
                    fam,
                )
            else
                # LEGEND_ELEM_POLY
                draw_poly_rect!(
                    ctx,
                    bx,
                    py + 2.0,
                    LEGEND_PATCH,
                    rowh - 4.0,
                    e.color[1],
                    e.color[2],
                    e.color[3],
                    e.color[4],
                    e.strokecolor[1],
                    e.strokecolor[2],
                    e.strokecolor[3],
                    e.strokecolor[4],
                    e.strokewidth,
                    no_dash(),
                    THEME_LINECAP,
                    THEME_JOINSTYLE,
                    4.0,
                )
            end
            _text!(
                ctx,
                e.label,
                bx + LEGEND_PATCH + LEGEND_PATCHLABELGAP,
                cy,
                lsize,
                Int64(0),
                Int64(2),
                textcolor,
                Int64(400),
                fam,
            )
        end
        bx += bankw[b] + LEGEND_COLGAP
    end
    return nothing
end

function _draw_axis_legend!(ctx, ax::Axis, irect::Rect2)
    entries = _collect_axis_legend_entries(ax)
    isempty(entries) && return nothing
    total_w, total_h = _measure_legend_box(
        entries,
        ax.legend_title,
        ax.legend_nbanks,
        false,
        ax.legend_padding,
        ax.legend_labelsize,
        ax.legend_labelsize,
    )
    x0 = ax.legend_halign == 0 ?
        irect.x + LEGEND_MARGIN :
        ax.legend_halign == 1 ?
            irect.x + 0.5 * (irect.w - total_w) :
            irect.x + irect.w - LEGEND_MARGIN - total_w
    y0 = ax.legend_valign == 2 ?
        irect.y + LEGEND_MARGIN :
        ax.legend_valign == 1 ?
            irect.y + 0.5 * (irect.h - total_h) :
            irect.y + irect.h - LEGEND_MARGIN - total_h
    _draw_legend_box!(
        ctx,
        entries,
        ax.legend_title,
        x0,
        y0,
        total_w,
        total_h,
        ax.legend_nbanks,
        false,
        ax.legend_framevisible,
        ax.legend_framecolor,
        ax.legend_backgroundcolor,
        ax.textcolor,
        ax.legend_padding,
        ax.legend_labelsize,
        ax.legend_labelsize,
        ax.font_family,
    )
    return nothing
end

function draw_legend!(ctx, lg::Legend, irect::Rect2)
    isempty(lg.entries) && return nothing
    total_w, total_h = _measure_legend_box(
        lg.entries,
        lg.title,
        lg.nbanks,
        lg.horizontal,
        lg.padding,
        lg.labelsize,
        lg.titlesize,
    )
    x0 = irect.x + 0.5 * (irect.w - total_w)
    y0 = irect.y + 0.5 * (irect.h - total_h)
    _draw_legend_box!(
        ctx,
        lg.entries,
        lg.title,
        x0,
        y0,
        total_w,
        total_h,
        lg.nbanks,
        lg.horizontal,
        lg.framevisible,
        lg.framecolor,
        lg.backgroundcolor,
        lg.textcolor,
        lg.padding,
        lg.labelsize,
        lg.titlesize,
        lg.font_family,
    )
    return nothing
end
