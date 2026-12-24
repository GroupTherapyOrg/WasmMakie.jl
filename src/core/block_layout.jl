# From blocks to pixels: what every block reports to the grid solver, and where
# it ends up. One pass per grid; nested grids report their own size upwards.

"Size reported to the grid (`computed_size` upstream): NaN = not known."
_reported_size(s::SizeSpec, auto::Float64, tell::Bool)::Float64 =
    !tell ? NaN : s.kind == SIZE_FIXED ? s.value : s.kind == SIZE_AUTO ? auto : NaN
_target_size(s::SizeSpec, auto::Float64, cell::Float64)::Float64 =
    s.kind == SIZE_FIXED ? s.value : s.kind == SIZE_RELATIVE ? s.value * cell :
    s.kind == SIZE_AUTO ? auto : NaN

"Size of the block with its decorations as far as they stay within the cell; NaN = the cell's."
function _outer_size(s::SizeSpec, auto::Float64, tell::Bool, extra::Float64, cell::Float64)::Float64
    told = _reported_size(s, auto, tell)
    return isnan(told) ? _target_size(s, auto, cell) : told + extra
end
function _place(c::Rect2, p::BlockPlace)::Rect2
    l, r, b, t = _insets(p.align, p.prot)
    o = _align_in_cell(
        c, _outer_size(p.width, p.autowidth, p.tellwidth, l + r, c.w),
        _outer_size(p.height, p.autoheight, p.tellheight, b + t, c.h), p.halign, p.valign,
    )
    return Rect2(o.x + l, o.y + t, o.w - l - r, o.h - t - b)
end

"Makie snaps block frames to whole pixels (`round_to_IRect2D`)."
_round_rect(r::Rect2)::Rect2 = _round_corners(r)

"What a block reports to its grid, decorations within the cell included."
function _grid_item(r1::Int64, r2::Int64, c1::Int64, c2::Int64, p::BlockPlace)::GridItem
    l, r, b, t = _insets(p.align, p.prot)
    return GridItem(
        r1, r2, c1, c2, _outer(p.align, p.prot), _reported_size(p.width, p.autowidth, p.tellwidth) + l + r,
        _reported_size(p.height, p.autoheight, p.tellheight) + b + t,
    )
end

"A measured grid: solver input plus the resolved axes, in block order."
struct GridSetup
    spec::GridSpec
    items::Vector{GridItem} # axes, axes3, polars, widgets, colorbars, legends, labels, boxes, subgrids
    places::Vector{BlockPlace}
    resolved::Vector{ResolvedAxis}
    resolved3::Vector{ResolvedAxis3}
    polars::Vector{ResolvedPolar}
    subs::Vector{GridSetup} # the nested grids, measured
end

function _track_specs(set::Vector{SizeSpec}, first::Int64, n::Int64, default::SizeSpec)
    out = Vector{SizeSpec}(undef, n)
    for i in 1:n
        k = i + first - Int64(1)
        out[i] = (k >= 1 && k <= length(set) && set[k].kind != SIZE_UNSET) ? set[k] : default
    end
    return out
end

_block_place_fill(w::Float64, h::Float64) =
    BlockPlace(auto_size(), auto_size(), w, h, 0.5, 0.5, true, true, Protrusions(), Inside())

"Measure every block of a figure or nested grid `g`."
function _measure_grid(g)::GridSetup
    layout, axes, axes3 = g.layout, g.axes, g.axes3
    rmin, rmax, cmin, cmax = _grid_bounds(g)
    nrows = max(Int64(1), rmax - rmin + Int64(1))
    ncols = max(Int64(1), cmax - cmin + Int64(1))
    resolved = resolve_axes(axes)
    resolved3 = resolve_axes3(axes3)
    items = GridItem[]
    places = BlockPlace[]

    function add!(b, p::BlockPlace)
        r1, r2, c1, c2 = _norm_span(b.row, b.row2, b.col, b.col2, rmin, cmin, nrows, ncols)
        push!(items, _grid_item(r1, r2, c1, c2, p))
        push!(places, p)
        return nothing
    end

    for i in eachindex(axes)
        add!(axes[i], _block_place(getfield(axes[i], :attrs), NaN, NaN, resolved[i].prot))
    end
    for i in eachindex(axes3)
        add!(axes3[i], _block_place(getfield(axes3[i], :attrs), NaN, NaN, resolved3[i].prot))
    end
    polars = ResolvedPolar[]
    for po in g.polars
        push!(polars, _resolve_polar(po))
        add!(po, _block_place(getfield(po, :attrs), NaN, NaN, polars[end].prot))
    end
    for wg in g.widgets
        add!(wg, wg.place)
    end
    for cb in g.colorbars
        a = getfield(cb, :attrs)
        w, h = a.vertical ? (a.size, NaN) : (NaN, a.size)
        add!(cb, _block_place(a, w, h, _colorbar_protrusions(cb)))
    end
    for lg in g.legends
        w, h = _legend_autosize(lg, lg.groups)
        add!(lg, _legend_place(lg, w, h))
    end
    for lb in g.labels
        w, h = _label_autosize(lb, NaN)
        add!(lb, _block_place(getfield(lb, :attrs), w, h))
    end
    for bx in g.boxes
        add!(bx, _block_place(getfield(bx, :attrs), NaN, NaN))
    end
    subs = GridSetup[]
    for sg in _nested(g)
        s = _measure_grid(sg)
        push!(subs, s)
        l = sg.layout
        if sg.side != SIDE_NONE # one cell that fills its place and asks for its largest block
            w = h = NaN
            for it in s.items
                isnan(it.width) || (w = isnan(w) ? it.width : max(w, it.width))
                isnan(it.height) || (h = isnan(h) ? it.height : max(h, it.height))
            end
            add!(sg, _block_place_fill(w, h))
            items[end] = _beside(items[end], sg.side)
            places[end] = _block_place_fill(NaN, NaN)
            continue
        end
        w = _grid_reported_size(s.spec, s.items, true)
        h = _grid_reported_size(s.spec, s.items, false)
        # The grid itself already counted its decorations.
        add!(
            sg, BlockPlace(
                l.width, l.height, w, h, l.halign, l.valign, l.tellwidth, l.tellheight,
                _grid_protrusions(s.spec, s.items), Inside(),
            ),
        )
    end

    auto = auto_size()
    spec = GridSpec(
        nrows, ncols, _track_specs(layout.rowsizes, rmin, nrows, auto),
        _track_specs(layout.colsizes, cmin, ncols, auto),
        _track_specs(layout.rowgaps, Int64(1), nrows - Int64(1), fixed_size(layout.rowgap)),
        _track_specs(layout.colgaps, Int64(1), ncols - Int64(1), fixed_size(layout.colgap)),
        layout.align, layout.halign, layout.valign,
    )
    return GridSetup(spec, items, places, resolved, resolved3, polars, subs)
end

"""
Widen the limits of axes with `autolimitaspect`, so that their units keep that ratio on screen
(Makie `adjustlimits!`). New limits bring new ticks, which move the axis a little: repeat.
"""
function _fit_limit_aspects!(s::GridSetup, r::Rect2, axes::Vector{Axis}, t::GridTracks)::GridTracks
    used = false
    for ax in axes
        used |= !isnan(ax.autolimitaspect)
    end
    used || return t
    target = copy(s.resolved)
    for _ in 1:3
        for i in eachindex(axes)
            ax = axes[i]
            isnan(ax.autolimitaspect) && continue
            it = s.items[i]
            area = _apply_aspect(_place(_item_cell(t, it), s.places[i]), ax, s.resolved[i])
            res = _with_limit_aspect(ax, target[i], area)
            s.resolved[i] = res
            s.places[i] = _block_place(getfield(ax, :attrs), NaN, NaN, res.prot)
            s.items[i] = _grid_item(it.r1, it.r2, it.c1, it.c2, s.places[i])
        end
        t = solve_tracks(s.spec, s.items, r)
    end
    return t
end
function _with_limit_aspect(ax::Axis, res::ResolvedAxis, area::Rect2)::ResolvedAxis
    (area.w > 0.0 && area.h > 0.0) || return res
    x1, x2, y1, y2 = res.xmin, res.xmax, res.ymin, res.ymax
    factor = ax.autolimitaspect / ((x2 - x1) / (y2 - y1) / (area.w / area.h))
    if factor > 1.0
        x1, x2 = _widen(x1, x2, factor - 1.0, ax.xautolimitmargin)
    else
        y1, y2 = _widen(y1, y2, 1.0 / factor - 1.0, ax.yautolimitmargin)
    end
    return _resolve_axis_with_limits(
        ax, (x1, x2, _apply_scale(ax.xscale, x1), _apply_scale(ax.xscale, x2)),
        (y1, y2, _apply_scale(ax.yscale, y1), _apply_scale(ax.yscale, y2)),
    )
end
"Add `part` of the span, split like the margins."
function _widen(a::Float64, b::Float64, part::Float64, margin::NTuple{2, Float64})::NTuple{2, Float64}
    m = margin[1] + margin[2]
    l = m == 0.0 ? 0.5 : margin[1] / m
    w = (b - a) * part
    return (a - w * l, b + w * (1.0 - l))
end

"Pixel rect of every block, in the order of `GridSetup.items`."
function _solve_blocks(s::GridSetup, r::Rect2, g)
    labels = g.labels
    first_label = Int64(
        length(g.axes) + length(g.axes3) + length(g.polars) + length(g.widgets) +
        length(g.colorbars) + length(g.legends),
    )
    t = solve_tracks(s.spec, s.items, r)
    # Wrapped text only knows its height once its width is solved: solve again.
    rewrap = false
    for i in eachindex(labels)
        a = getfield(labels[i], :attrs)
        a.word_wrap || continue
        k = first_label + i
        it = s.items[k]
        p = s.places[k]
        cell = _item_cell(t, it)
        _, h = _label_autosize(labels[i], _place(cell, p).w)
        s.places[k] = _block_place(a, NaN, h)
        s.items[k] = _grid_item(it.r1, it.r2, it.c1, it.c2, s.places[k])
        rewrap = true
    end
    rewrap && (t = solve_tracks(s.spec, s.items, r))
    t = _fit_limit_aspects!(s, r, g.axes, t)
    rects = Vector{Rect2}(undef, length(s.items))
    for k in eachindex(s.items)
        rects[k] = _place(_item_cell(t, s.items[k]), s.places[k])
    end
    first_grid = length(rects) - length(g.subgrids)
    for i in eachindex(g.subgrids)
        sg = g.subgrids[i]
        sg.side == SIDE_FREE || continue
        b = sg.box
        rects[first_grid + i] = Rect2(r.x + b.x, r.y + r.h - b.y - b.h, b.w, b.h)
    end
    return rects
end

"Size of the solved grid, padding included (`tight_bbox` upstream)."
function _tight_size(s::GridSetup, r::Rect2)::NTuple{2, Float64}
    t = solve_tracks(s.spec, s.items, r)
    l, rr = _track_protrusions(s.items, s.spec.ncols, true)
    tt, b = _track_protrusions(s.items, s.spec.nrows, false)
    w = t.x[end] + t.w[end] - t.x[1]
    h = t.y[end] + t.h[end] - t.y[1]
    e, q = _grid_room(s.spec.align, (l[1], rr[end], b[end], tt[1]))
    return (w + e[1] + e[2] + q[1] + q[2], h + e[3] + e[4] + q[3] + q[4])
end
