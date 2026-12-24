# Limits, layout and drawing of PolarAxis. Port of Makie v0.24.17
# src/makielayout/blocks/polaraxis.jl. License: MIT (see VENDORED.md).

"Tick values with their labels, and minor ticks."
struct LabelledTicks
    values::Vector{Float64}
    labels::Vector{TickLabel}
    minor::Vector{Float64}
end

"Limits, ticks and layout space of a `PolarAxis`."
struct ResolvedPolar
    rmin::Float64
    rmax::Float64
    tmin::Float64
    tmax::Float64
    r0::Float64 # radius drawn at the center
    r::LabelledTicks
    theta::LabelledTicks
    prot::Protrusions
end

"The map from angle and radius to pixels."
struct PolarMap
    cx::Float64
    cy::Float64
    k::Float64 # pixels per unit of radius
    r0::Float64
    theta_0::Float64
    dir::Float64
    theta_first::Bool
    clip_r::Bool
end

"Position relative to the center, in units of radius and y up."
function _polar_xy(m::PolarMap, a::Float64, b::Float64)::NTuple{2, Float64}
    theta, r = m.theta_first ? (a, b) : (b, a)
    r -= m.r0
    m.clip_r && r < 0.0 && return (NaN, NaN)
    s, c = sincos(m.dir * (theta + m.theta_0))
    return (r * c, r * s)
end
_polar_px(m::PolarMap, a::Float64, b::Float64)::NTuple{2, Float64} =
    (q = _polar_xy(m, a, b); (m.cx + m.k * q[1], m.cy - m.k * q[2]))

function _polar_columns(m::PolarMap, a::Vector{Float64}, b::Vector{Float64})
    x, y = Vector{Float64}(undef, length(a)), Vector{Float64}(undef, length(a))
    for i in eachindex(a)
        x[i], y[i] = _polar_xy(m, a[i], b[i])
    end
    return x, y
end

# ── Limits (`reset_limits!`) ─────────────────────────────────────────────────
function _polar_limits(po::PolarAxis)::NTuple{5, Float64}
    a = getfield(po, :attrs)
    ax = getfield(po, :plots)
    r1, r2 = a.rlimits
    t1, t2 = a.thetalimits
    origin = r1 == -Inf
    fixed = !isnan(a.radius_at_origin)
    r0 = fixed ? a.radius_at_origin : 0.0
    (origin || isnan(r1) || isnan(r2) || isnan(t1) || isnan(t2)) || return (r1, r2, t1, t2, r0)
    rmin, rmax, tmin, tmax = 0.0, 10.0, 0.0, 2.0 * pi
    xlo, xhi, ylo, yhi = _plots_limits(ax)
    if isfinite(xlo) && isfinite(ylo)
        tmin, tmax, rmin, rmax = a.theta_as_x ? (xlo, xhi, ylo, yhi) : (ylo, yhi, xlo, xhi)
        fixed || (r0 = min(0.0, rmin))
        # Images and filled contours touch the frame, as in a 2D axis.
        tight = ax.xautolimitmargin == (0.0, 0.0) && ax.yautolimitmargin == (0.0, 0.0)
        rm, tm = tight ? ((0.0, 0.0), (0.0, 0.0)) : (a.rautolimitmargin, a.thetaautolimitmargin)
        if rmin == rmax
            rmin = origin ? r0 : max(r0, rmin - 5.0)
            rmax = rmin + 10.0
        else
            dr = rmax - rmin
            rmin = origin ? r0 : max(r0, rmin - rm[1] * dr)
            rmax += rm[2] * dr
        end
        dt = tmax - tmin
        if dt == 0.0
            tmin, tmax = 0.0, 2.0 * pi
        elseif dt > 1.5 * pi
            tmax = tmin + 2.0 * pi
        else
            tmin -= tm[1] * dt
            tmax += tm[2] * dt
        end
    end
    return (
        origin || isnan(r1) ? rmin : r1, isnan(r2) ? rmax : r2, isnan(t1) ? tmin : t1,
        isnan(t2) ? tmax : t2, r0,
    )
end

function _polar_ticks(
    spec::TickSpec, fmt::TickFormat, minor::MinorTickSpec, lo::Float64, hi::Float64,
)::LabelledTicks
    values, labels = _axis_ticks(spec, fmt, IDENTITY_SCALE, lo, hi)
    # The first and the last angle of a full turn are the same place.
    if length(values) > 1 && values[end] - values[1] == 2.0 * pi
        values, labels = values[1:(end - 1)], labels[1:(end - 1)]
    end
    return LabelledTicks(values, labels, _minor_tickvalues(minor, IDENTITY_SCALE, values, lo, hi))
end

function _resolve_polar(po::PolarAxis)::ResolvedPolar
    a = getfield(po, :attrs)
    rmin, rmax, tmin, tmax, r0 = _polar_limits(po)
    values, labels = _axis_ticks(a.rticks, a.rtickformat, IDENTITY_SCALE, rmin, rmax)
    r = LabelledTicks(values, labels, _minor_tickvalues(a.rminorticks, IDENTITY_SCALE, values, rmin, rmax))
    theta = _polar_ticks(a.thetaticks, a.thetatickformat, a.thetaminorticks, tmin, tmax)
    top = isempty(a.title) ? 0.0 : 2.0 * a.titlegap + a.titlesize
    return ResolvedPolar(rmin, rmax, tmin, tmax, r0, r, theta, Protrusions(0.0, 0.0, top, 0.0))
end

# ── Geometry ─────────────────────────────────────────────────────────────────
"Box around the visible sector, relative to the center (`polaraxis_bbox`)."
function _polar_bbox(s::ResolvedPolar, dir::Float64, theta_0::Float64)::Rect2
    r1, r2 = max(0.0, s.rmin - s.r0), max(0.0, s.rmax - s.r0)
    abs(s.tmax - s.tmin) > 1.5 * pi && return Rect2(-r2, -r2, 2.0 * r2, 2.0 * r2)
    t1, t2 = minmax(dir * (s.tmin + theta_0), dir * (s.tmax + theta_0))
    turn = 2.0 * pi
    shift = turn * (max(0.0, trunc(-t1 / turn)) - max(0.0, trunc(t2 / turn)))
    t1 += shift
    t2 += shift
    x1, x2, y1, y2 = Inf, -Inf, Inf, -Inf
    for t in (t1, t2), r in (r1, r2)
        sn, cs = sincos(t)
        x1, x2 = min(x1, r * cs), max(x2, r * cs)
        y1, y2 = min(y1, r * sn), max(y2, r * sn)
    end
    lo, hi = t1, t2
    (lo < -1.5 * pi < hi || lo < 0.5 * pi < hi) && (y2 = r2)
    (lo < -pi < hi || lo < pi < hi) && (x1 = -r2)
    (lo < -0.5 * pi < hi || lo < 1.5 * pi < hi) && (y1 = -r2)
    lo < 0.0 < hi && (x2 = r2)
    return Rect2(x1, y1, x2 - x1, y2 - y1)
end

"Rotation and alignment of the radius labels, and their direction from the tick."
function _rlabel_turn(a::PolarAxisAttrs, s::ResolvedPolar)
    base = isnan(a.rtickangle) ?
        ((a.direction < 0.0) != a.rticksmirrored ? s.tmax : s.tmin) : a.rtickangle
    angle = mod(a.direction * (base + a.theta_0), 2.0 * pi) +
        (a.rticksmirrored ? 0.5 * pi : -0.5 * pi)
    sn, cs = sincos(angle)
    mode, turn = a.rticklabelrotation
    mode == TURN_AUTO && (mode = s.tmax - s.tmin > 1.9 * pi ? TURN_HORIZONTAL : TURN_ALIGNED)
    align = (0.0, 0.5)
    if mode == TURN_RADIAL
        turn = angle
    elseif mode == TURN_ALIGNED
        n = Int64(trunc((angle + 2.25 * pi) / (0.5 * pi))) % 4
        turn = angle - Float64(n) * 0.5 * pi
        align = n == 0 ? (0.0, 0.5) : n == 1 ? (0.5, 0.0) : n == 2 ? (1.0, 0.5) : (0.5, 1.0)
    else
        align = _box_side(angle - turn)
    end
    return base, (cs, sn), turn, align
end

"Alignment that puts the edge of a text box at its anchor, seen in direction `angle`."
function _box_side(angle::Float64)::NTuple{2, Float64}
    sn, cs = sincos(angle)
    scale = 0.5 / max(abs(sn), abs(cs))
    return (0.5 - scale * cs, 0.5 - scale * sn)
end

"Largest width and height of tick labels."
function _polar_label_size(labels::Vector{TickLabel}, size::Float64, font::FontSpec, turn::Float64)
    w, h = 0.0, 0.0
    for l in labels
        up, down = _label_vertical_extent(l, size, font)
        lw, lh = _rotated_extent(_label_advance_width(l, size, font), up + down, turn)
        w, h = max(w, lw), max(h, lh)
    end
    return w, h
end

# ── Drawing ──────────────────────────────────────────────────────────────────
function draw_polar!(ctx, po::PolarAxis, s::ResolvedPolar, cell::Rect2)
    a = getfield(po, :attrs)
    ax = getfield(po, :plots)
    fonts = getfield(ax, :fonts)
    w, h = round(cell.w), round(cell.h)
    x, y = round(cell.x), round(cell.y + cell.h) - h
    rfont, tfont = _resolve_font(fonts, a.rticklabelfont), _resolve_font(fonts, a.thetaticklabelfont)
    rbase, rdir, rturn, ralign = _rlabel_turn(a, s)

    # The circle leaves room for the labels around it.
    mw, mh = 0.0, 0.0
    if a.rticklabelsvisible
        mw, mh = _polar_label_size(s.r.labels, a.rticklabelsize, rfont, rturn)
    end
    if a.thetaticklabelsvisible
        lw, lh = _polar_label_size(s.theta.labels, a.thetaticklabelsize, tfont, 0.0)
        mw, mh = max(mw, lw), max(mh, lh)
    end
    rtick = a.rticksvisible ? (1.0 - a.rtickalign) * a.rticksize : 0.0
    ttick = a.thetaticksvisible ? (1.0 - a.thetatickalign) * a.thetaticksize : 0.0
    pad = max(2.0 * a.rticklabelpad + rtick, 2.0 * a.thetaticklabelpad + ttick)
    bb = _polar_bbox(s, a.direction, a.theta_0)
    k = min((w - 2.0 * (pad + mw)) / bb.w, (h - 2.0 * (pad + mh)) / bb.h)
    (isfinite(k) && k > 0.0) || return nothing
    cx = x + 0.5 * w - k * (bb.x + 0.5 * bb.w)
    cy = y + 0.5 * h + k * (bb.y + 0.5 * bb.h)
    m = PolarMap(cx, cy, k, s.r0, a.theta_0, a.direction, a.theta_as_x, a.clip_r)

    a.backgroundcolor[4] > 0.0 && fill_rect_rgba!(ctx, x, y, w, h, a.backgroundcolor)
    outline = _polar_outline(m, s, a.sample_density)
    if a.clip && !isnan(a.clipcolor[1])
        fill_rect_rgba!(ctx, x, y, w, h, a.clipcolor)
        b = a.backgroundcolor
        _band_path!(ctx, outline)
        set_fill_rgba(ctx, 255.0 * b[1], 255.0 * b[2], 255.0 * b[3], b[4])
        fill_nonzero(ctx)
    end
    save(ctx)
    if a.clip
        _band_path!(ctx, outline)
    else
        begin_path(ctx)
        rect(ctx, x, y, w, h)
    end
    clip_nonzero(ctx)
    a.gridz > 0.0 || _draw_polar_grid!(ctx, a, m, s)
    t = AxisTransform(
        x, y, w, h, (x - cx) / k, w / k, (cy - y - h) / k, h / k, IDENTITY_SCALE, IDENTITY_SCALE,
        false, false,
    )
    for (kind, idx) in ax.plot_order
        space = _plot_style(ax, kind, idx).space
        space == SPACE_DATA ? _draw_polar_plot!(ctx, ax, t, m, kind, idx) :
            _draw_plot!(ctx, ax, _space_axes(t, space), kind, idx)
    end
    for p in ax.labels
        p.on_top && _draw_labels!(ctx, t, _polar_label(m, p))
    end
    a.gridz > 0.0 && _draw_polar_grid!(ctx, a, m, s)
    restore(ctx)

    if a.spinevisible
        for ring in outline
            _polar_line!(ctx, ring, a.spinecolor, a.spinewidth, a.spinestyle)
        end
    end
    _draw_polar_ticks!(ctx, a, m, s, rbase)
    if a.rticklabelsvisible
        d = a.rticklabelpad + rtick
        for i in eachindex(s.r.values)
            px, py = _polar_at(m, s.r.values[i], rbase)
            _draw_polar_label!(
                ctx, s.r.labels[i], px + d * rdir[1], py - d * rdir[2], a.rticklabelsize, ralign,
                rturn, a.rticklabelcolor, rfont, a.rticklabelstrokewidth,
                _polar_stroke(a, a.rticklabelstrokecolor),
            )
        end
    end
    if a.thetaticklabelsvisible
        d = a.thetaticklabelpad + ttick
        for i in eachindex(s.theta.values)
            v = s.theta.values[i]
            px, py = _polar_at(m, a.thetaticksmirrored ? s.rmin : s.rmax, v)
            angle = a.direction * (v + a.theta_0) + (a.thetaticksmirrored ? pi : 0.0)
            sn, cs = sincos(angle)
            _draw_polar_label!(
                ctx, s.theta.labels[i], px + d * cs, py - d * sn, a.thetaticklabelsize,
                _box_side(angle), 0.0, a.thetaticklabelcolor, tfont, a.thetaticklabelstrokewidth,
                _polar_stroke(a, a.thetaticklabelstrokecolor),
            )
        end
    end
    _draw_polar_title!(ctx, a, m, s, x, y, w, h, _resolve_font(fonts, a.titlefont))
    _draw_axis_legends!(ctx, ax, Rect2(x, y, w, h))
    return nothing
end

_polar_stroke(a::PolarAxisAttrs, c::RGBA4)::RGBA4 =
    !isnan(c[1]) ? c : isnan(a.clipcolor[1]) ? a.backgroundcolor : a.clipcolor

"A position given by radius and angle, whatever `theta_as_x` says."
_polar_at(m::PolarMap, r::Float64, theta::Float64)::NTuple{2, Float64} =
    m.theta_first ? _polar_px(m, theta, r) : _polar_px(m, r, theta)

function _push_arc!(
    pts::Vector{NTuple{2, Float64}}, m::PolarMap, r::Float64, t1::Float64, t2::Float64, n::Int64,
)
    for i in 0:(n - 1)
        push!(pts, _polar_at(m, r, t1 + (t2 - t1) * Float64(i) / Float64(n - 1)))
    end
    return nothing
end

"The spine: one or two circles, or the edge of a sector."
function _polar_outline(m::PolarMap, s::ResolvedPolar, n::Int64)::Vector{Vector{NTuple{2, Float64}}}
    outer = NTuple{2, Float64}[]
    if abs(s.tmax - s.tmin) ≈ 2.0 * pi
        _push_arc!(outer, m, s.rmax, s.tmin, s.tmax, n)
        rings = Vector{NTuple{2, Float64}}[outer]
        if (s.rmin - s.r0) / (s.rmax - s.r0) > 1.0e-6
            inner = NTuple{2, Float64}[]
            _push_arc!(inner, m, s.rmin, s.tmax, s.tmin, n) # other way round: a hole
            push!(rings, inner)
        end
        return rings
    end
    _push_arc!(outer, m, s.rmin, s.tmin, s.tmax, n)
    _push_arc!(outer, m, s.rmax, s.tmax, s.tmin, n)
    push!(outer, outer[1])
    return Vector{NTuple{2, Float64}}[outer]
end

function _polar_line!(
    ctx, pts::Vector{NTuple{2, Float64}}, c::RGBA4, width::Float64, dash::DashSpec,
)
    draw_lines!(
        ctx, pts, true, c[1], c[2], c[3], c[4], width,
        _linestyle_pattern(dash.code, dash.pattern, width), Int64(0), Int64(0), 2.0,
    )
    return nothing
end

function _draw_polar_grid!(ctx, a::PolarAxisAttrs, m::PolarMap, s::ResolvedPolar)
    for minor in (false, true)
        if minor ? a.rminorgridvisible : a.rgridvisible
            for r in (minor ? s.r.minor : s.r.values)
                pts = NTuple{2, Float64}[]
                _push_arc!(pts, m, r, s.tmin, s.tmax, a.sample_density)
                minor ? _polar_line!(ctx, pts, a.rminorgridcolor, a.rminorgridwidth, a.rminorgridstyle) :
                    _polar_line!(ctx, pts, a.rgridcolor, a.rgridwidth, a.rgridstyle)
            end
        end
        if minor ? a.thetaminorgridvisible : a.thetagridvisible
            for t in (minor ? s.theta.minor : s.theta.values)
                pts = NTuple{2, Float64}[_polar_at(m, s.rmin, t), _polar_at(m, s.rmax, t)]
                minor ?
                    _polar_line!(
                    ctx, pts, a.thetaminorgridcolor, a.thetaminorgridwidth, a.thetaminorgridstyle,
                ) : _polar_line!(ctx, pts, a.thetagridcolor, a.thetagridwidth, a.thetagridstyle)
            end
        end
    end
    return nothing
end

"One tick mark: a small box that points along `angle` + 90 degrees."
function _polar_tick!(
    ctx, p::NTuple{2, Float64}, angle::Float64, align::Float64, len::Float64, width::Float64,
    c::RGBA4,
)
    sn, cs = sincos(angle)
    d = (align - 0.5) * len
    _draw_box_marker!(ctx, p[1] - d * sn, p[2] - d * cs, width, len, angle, c, CLEAR, 0.0)
    return nothing
end

function _draw_polar_ticks!(ctx, a::PolarAxisAttrs, m::PolarMap, s::ResolvedPolar, rbase::Float64)
    back = a.rticksmirrored ? -pi : 0.0
    if a.rticksvisible
        for r in s.r.values
            angle = a.direction * (rbase + a.theta_0 + back)
            _polar_tick!(ctx, _polar_at(m, r, rbase), angle, a.rtickalign, a.rticksize, a.rtickwidth, a.rtickcolor)
        end
    end
    if a.rminorticksvisible
        side = (a.direction < 0.0) != a.rticksmirrored ? s.tmax : s.tmin
        for r in s.r.minor
            angle = a.direction * (side + a.theta_0 + back)
            _polar_tick!(
                ctx, _polar_at(m, r, side), angle, a.rminortickalign, a.rminorticksize,
                a.rminortickwidth, a.rminortickcolor,
            )
        end
    end
    r = a.thetaticksmirrored ? s.rmin : s.rmax
    turn = a.theta_0 + a.direction * 0.5 * pi + (a.thetaticksmirrored ? -pi : 0.0)
    if a.thetaticksvisible
        for t in s.theta.values
            _polar_tick!(
                ctx, _polar_at(m, r, t), a.direction * (t + turn), a.thetatickalign, a.thetaticksize,
                a.thetatickwidth, a.thetatickcolor,
            )
        end
    end
    if a.thetaminorticksvisible
        for t in s.theta.minor
            _polar_tick!(
                ctx, _polar_at(m, r, t), a.direction * (t + turn), a.thetaminortickalign,
                a.thetaminorticksize, a.thetaminortickwidth, a.thetaminortickcolor,
            )
        end
    end
    return nothing
end

function _draw_polar_label!(
    ctx, l::TickLabel, x::Float64, y::Float64, size::Float64, align::NTuple{2, Float64},
    turn::Float64, c::RGBA4, font::FontSpec, sw::Float64, sc::RGBA4,
)
    _draw_aligned_label!(ctx, l, x, y, size, align[1], align[2], turn, c, font)
    if sw > 0.0
        _set_outline!(ctx, sw, sc)
        _draw_aligned_label!(OutlineCtx(ctx), l, x, y, size, align[1], align[2], turn, c, font)
    end
    return nothing
end

function _draw_polar_title!(
    ctx, a::PolarAxisAttrs, m::PolarMap, s::ResolvedPolar, x::Float64, y::Float64, w::Float64,
    h::Float64, font::FontSpec,
)
    (a.titlevisible && !_is_blank(a.title)) || return nothing
    t1, t2 = minmax(a.direction * (s.tmin + a.theta_0), a.direction * (s.tmax + a.theta_0))
    turn = 2.0 * pi
    rpx = m.k * (s.rmax - s.r0)
    if t1 - floor((t2 - 0.5 * pi) / turn) * turn < 0.5 * pi # the top of the circle shows
        up = rpx + 2.0 * a.thetaticklabelpad + a.thetaticklabelsize + a.titlegap
    else
        scale = s.rmin / s.rmax
        y1, y2 = sin(t1), sin(t2)
        up = rpx * max(scale * y1, scale * y2, y1, y2) +
            2.0 * max(a.thetaticklabelpad, a.rticklabelpad) +
            max(a.thetaticklabelsize, a.rticklabelsize) + a.titlegap
    end
    _draw_title!(ctx, a.title, x + a.titlealign * w, m.cy - up, a.titlesize, a.titlealign, a.titlecolor, font, 1.0)
    return nothing
end

# ── Plots ────────────────────────────────────────────────────────────────────
"A copy of a plot with some fields replaced."
@generated function _with_fields(p::T, nt::NamedTuple{N}) where {T, N}
    args = [
        f in N ? :(getfield(nt, $(QuoteNode(f)))) : :(getfield(p, $(QuoteNode(f)))) for
        f in fieldnames(T)
    ]
    return :(T($(args...)))
end

# Plots are moved to straight coordinates around the center and drawn as in any 2D axis.
# Flat plots in an `Axis3` go the same way, with a `PlaneMap` in place of the `PolarMap`.
# Bars, bands and cells are built here, since their edges are curved.
function _draw_polar_plot!(ctx, ax::Axis, t, m, kind::Int64, idx::Int64)
    if kind == PLOT_LINES
        p = ax.lines[idx]
        x, y = _polar_columns(m, p.x, p.y)
        _draw_lines_plot!(ctx, ax, t, _with_fields(p, (; x, y)), idx)
    elseif kind == PLOT_SCATTER
        p = ax.scatters[idx]
        x, y = _polar_columns(m, p.x, p.y)
        dirs = NTuple{2, Float64}[]
        for i in eachindex(p.dirs)
            q = _polar_xy(m, p.x[i] + 1.0e-6 * p.dirs[i][1], p.y[i] + 1.0e-6 * p.dirs[i][2])
            push!(dirs, (1.0e6 * (q[1] - x[i]), 1.0e6 * (q[2] - y[i])))
        end
        _draw_scatter_plot!(ctx, ax, t, _with_fields(p, (; x, y, dirs)))
    elseif kind == PLOT_SEGMENTS
        p = ax.segments[idx]
        x, y = _polar_columns(m, p.x, p.y)
        _draw_segments_plot!(ctx, t, _with_fields(p, (; x, y)))
    elseif kind == PLOT_POLY
        p = ax.polys[idx]
        xs, ys = _polar_columns(m, p.xs, p.ys)
        _draw_poly_plot!(ctx, t, _with_fields(p, (; xs, ys)))
    elseif kind == PLOT_MESH
        p = ax.meshes[idx]
        vx, vy = _polar_columns(m, p.vx, p.vy)
        _draw_mesh_plot!(ctx, t, _with_fields(p, (; vx, vy)))
    elseif kind == PLOT_TEXT
        _draw_text_plot!(ctx, t, _polar_text(m, ax.texts[idx]))
    elseif kind == PLOT_BARPLOT
        _draw_polar_bars!(ctx, m, ax.bars[idx])
    elseif kind == PLOT_BAND
        _draw_polar_band!(ctx, t, m, ax.bands[idx])
    elseif kind == PLOT_FILLEDCURVE
        p = ax.filledcurves[idx]
        low = fill(p.baseline, length(p.x))
        ring = _polar_band_ring(m, p.horizontal, p.x, low, p.y, 1, length(p.x))
        p.visible && _fill_rings!(ctx, p, Vector{NTuple{2, Float64}}[ring], p.color, p.strokecolor, p.strokewidth, p.dash)
    elseif kind == PLOT_HEATMAP
        p = ax.heatmaps[idx]
        p.visible && _draw_polar_cells!(ctx, m, p.xs, p.ys, p.nx, p.ny, _heatmap_pixels(p))
    elseif kind == PLOT_IMAGE
        p = ax.images[idx]
        xs = Float64[p.x0 + (p.x1 - p.x0) * Float64(i) / Float64(p.ni) for i in 0:p.ni]
        ys = Float64[p.y0 + (p.y1 - p.y0) * Float64(j) / Float64(p.nj) for j in 0:p.nj]
        p.visible && _draw_polar_cells!(ctx, m, xs, ys, p.ni, p.nj, p.pixels)
    elseif kind == PLOT_ARROWS
        p = ax.arrows[idx]
        x, y = _polar_columns(m, p.x, p.y)
        x2, y2 = _polar_columns(m, p.x2, p.y2)
        _draw_arrows!(ctx, t, _with_fields(p, (; x, y, x2, y2)))
    elseif kind == PLOT_BRACKET
        p = ax.brackets[idx]
        x1, y1 = _polar_columns(m, p.x1, p.y1)
        x2, y2 = _polar_columns(m, p.x2, p.y2)
        _draw_brackets!(ctx, t, _with_fields(p, (; x1, y1, x2, y2)))
    elseif kind == PLOT_LABEL
        ax.labels[idx].on_top || _draw_labels!(ctx, t, _polar_label(m, ax.labels[idx]))
    elseif kind == PLOT_ANNOTATION
        p = ax.annotations[idx]
        text = _polar_text(m, getfield(p, :text))
        label_x, label_y = p.data_space ? _polar_columns(m, p.label_x, p.label_y) :
            (p.label_x, p.label_y)
        _draw_annotations!(ctx, t, _with_fields(p, (; text, label_x, label_y)))
    end
    return nothing
end

function _polar_text(m, p::TextPlot)::TextPlot
    x, y = _polar_columns(m, p.x, p.y)
    return _with_fields(p, (; x, y))
end
_polar_label(m, p::LabelPlot)::LabelPlot =
    _with_fields(p, (; text = _polar_text(m, getfield(p, :text))))

"Pieces that an edge over `dt` radians is cut into, so that it looks round."
_arc_pieces(dt::Float64)::Int64 = clamp(Int64(ceil(abs(dt) / 0.035)), Int64(1), Int64(360))

"Outline of the box `[x1, x2] × [y1, y2]` given in angle and radius."
function _polar_box(m::PolarMap, x1::Float64, x2::Float64, y1::Float64, y2::Float64)
    t1, t2, r1, r2 = m.theta_first ? (x1, x2, y1, y2) : (y1, y2, x1, x2)
    if m.clip_r
        r1, r2 = max(r1, m.r0), max(r2, m.r0)
    end
    n = _arc_pieces(t2 - t1) + Int64(1)
    ring = NTuple{2, Float64}[]
    r1 == m.r0 ? push!(ring, (m.cx, m.cy)) : _push_arc!(ring, m, r1, t1, t2, n)
    _push_arc!(ring, m, r2, t2, t1, n)
    return ring
end

function _draw_polar_bars!(ctx, m, p::BarPlotData)
    p.visible || return nothing
    for i in eachindex(p.x)
        h = 0.5 * _each_or(p.widths, i, p.width)
        a, b = p.x[i] - h, p.x[i] + h
        lo, hi = minmax(_each_or(p.fillto, i, 0.0), p.y[i])
        (isfinite(a) && isfinite(b) && isfinite(lo) && isfinite(hi)) || continue
        ring = p.horizontal ? _polar_box(m, lo, hi, a, b) : _polar_box(m, a, b, lo, hi)
        _fill_rings!(
            ctx, p, Vector{NTuple{2, Float64}}[ring], _each_or(p.colors, i, p.color), p.strokecolor,
            p.strokewidth, SOLID,
        )
    end
    return nothing
end

_polar_dir(m, flip::Bool, a::Float64, b::Float64)::NTuple{2, Float64} =
    flip ? _polar_px(m, b, a) : _polar_px(m, a, b)

function _polar_band_ring(
    m, flip::Bool, x::Vector{Float64}, low::Vector{Float64}, high::Vector{Float64},
    i::Integer, j::Integer,
)
    ring = NTuple{2, Float64}[]
    for k in i:j
        push!(ring, _polar_dir(m, flip, x[k], high[k]))
    end
    for k in j:-1:i
        push!(ring, _polar_dir(m, flip, x[k], low[k]))
    end
    return ring
end

function _draw_polar_band!(ctx, t, m, p::BandPlot)
    p.visible || return nothing
    n = length(p.x)
    if isempty(p.colors)
        ok(i) = isfinite(p.x[i]) && isfinite(p.ylow[i]) && isfinite(p.yhigh[i])
        rings = Vector{NTuple{2, Float64}}[]
        i = 1
        while i <= n
            j = i
            while j <= n && ok(j)
                j += 1
            end
            j - i >= 2 && push!(rings, _polar_band_ring(m, p.horizontal, p.x, p.ylow, p.yhigh, i, j - 1))
            i = j + 1
        end
        isempty(rings) || _fill_rings!(ctx, p, rings, p.color, CLEAR, 0.0, SOLID)
    else
        fx, fy = Vector{Float64}(undef, 2n), Vector{Float64}(undef, 2n)
        r, g, b, a = (Vector{Float64}(undef, 2n) for _ in 1:4)
        two = length(p.colors) == 2n
        for i in 1:n, upper in (false, true)
            k = upper ? n + i : i
            q = _polar_dir(m, p.horizontal, p.x[i], upper ? p.yhigh[i] : p.ylow[i])
            fx[k], fy[k] = q[1] - t.rx, q[2] - t.ry
            r[k], g[k], b[k], a[k] = _each_or(p.colors, two ? k : i, p.color)
        end
        faces = Int64[]
        for i in 1:(n - 1)
            isfinite(fx[i] + fy[i] + fx[i + 1] + fy[i + 1] + fx[n + i] + fx[n + i + 1]) || continue
            _push_all!(faces, (i, i + 1, n + i + 1, i, n + i + 1, n + i))
        end
        draw_mesh!(
            ctx, fx, fy, zeros(Float64, 2n), r, g, b, a, faces, t.rx, t.ry, Int64(round(t.rw)),
            Int64(round(t.rh)),
        )
    end
    p.strokewidth > 0.0 || return nothing
    for ys in (p.ylow, p.yhigh)
        pts = NTuple{2, Float64}[_polar_dir(m, p.horizontal, p.x[i], ys[i]) for i in 1:n]
        _stroke_points!(ctx, p, pts, p.strokecolor, p.strokewidth, no_dash())
    end
    return nothing
end

"""
Colored cells. CairoMakie cannot draw these; cells become ring segments, as in GLMakie.
Opaque cells reach one pixel under the next cell and the next ring inward, so that no
background shows between them.
"""
function _draw_polar_cells!(
    ctx, m::PolarMap, xs::Vector{Float64}, ys::Vector{Float64}, nx::Int64, ny::Int64,
    pixels::Vector{RGBA4},
)
    ts, rs, nt, nr = m.theta_first ? (xs, ys, nx, ny) : (ys, xs, ny, nx)
    cx, cy = _polar_at(m, m.r0, 0.0)
    whole = abs(ts[nt + 1] - ts[1]) > 2pi - 1.0e-6
    for step in 1:nr, i in 1:nt
        # Outer rings first; each inner ring then covers the pixel under it.
        j = rs[nr + 1] > rs[1] ? nr + 1 - step : step
        c = m.theta_first ? pixels[i + (j - 1) * nx] : pixels[j + (i - 1) * nx]
        lo, hi = minmax(rs[j], rs[j + 1])
        m.clip_r && (lo = max(lo, m.r0); hi = max(hi, m.r0))
        (c[4] > 0.0 && isfinite(lo + hi + ts[i] + ts[i + 1]) && hi > lo) || continue
        under = c[4] == 1.0
        n = _arc_pieces(ts[i + 1] - ts[i])
        begin_path(ctx)
        for side in 1:2, k in 0:n
            r = side == 1 ? hi : lo
            q = Float64(side == 1 ? k : n - k) / Float64(n)
            x, y = _polar_at(m, r, ts[i] + (ts[i + 1] - ts[i]) * q)
            if under && side == 2 && step < nr
                d = hypot(x - cx, y - cy)
                f = d > 1.0 ? (d - 1.0) / d : 0.0
                x, y = cx + (x - cx) * f, cy + (y - cy) * f
            end
            if under && q == 1.0 && (i < nt || whole)
                # Along the arc, away from this cell.
                x1, y1 = _polar_at(m, hi, ts[i + 1])
                x0, y0 = _polar_at(m, hi, ts[i + 1] - (ts[i + 1] - ts[i]) / Float64(n))
                len = hypot(x1 - x0, y1 - y0)
                w = i < nt ? 1.0 : 0.5
                len > 0.0 && ((x, y) = (x + w * (x1 - x0) / len, y + w * (y1 - y0) / len))
            end
            side == 1 && k == 0 ? move_to(ctx, x, y) : line_to(ctx, x, y)
        end
        close_path(ctx)
        set_fill_rgba(ctx, 255.0 * c[1], 255.0 * c[2], 255.0 * c[3], c[4])
        fill_nonzero(ctx)
    end
    return nothing
end

# ── Functions on a PolarAxis ─────────────────────────────────────────────────
function PolarAxis(gp::GridPosition; kwargs...)
    po = _place_at!(_build_polar(_parent_theme(gp); kwargs...), gp)
    current_axis!(po)
    return _push_block!(gp, _polars_of, po)
end
_polars_of(g) = g.polars

"""
    rlims!(ax::PolarAxis, [rmin], rmax)

Set the limits of the radius. `nothing` keeps a side automatic; `rmin` may also be `:origin`.
"""
rlims!(po::PolarAxis, r::Union{Nothing, Real}) = rlims!(po, getfield(po, :attrs).rlimits[1], r)
rlims!(po::PolarAxis, rmin::Union{Symbol, Nothing, Real}, rmax::Union{Nothing, Real}) =
    (po.rlimits = (rmin, rmax); nothing)
"""
    thetalims!(ax::PolarAxis, thetamin, thetamax)

Set the limits of the angle in radians. `nothing` keeps a side automatic.
"""
thetalims!(po::PolarAxis, a::Union{Nothing, Real}, b::Union{Nothing, Real}) =
    (po.thetalimits = (a, b); nothing)
"Fit the limits of a `PolarAxis` to the data on all sides."
function autolimits!(po::PolarAxis, unlock_zoom::Bool = true)
    po.rlimits = (nothing, nothing)
    po.thetalimits = (nothing, nothing)
    return nothing
end
function tightlimits!(po::PolarAxis)
    po.rautolimitmargin = (0, 0)
    po.thetaautolimitmargin = (0, 0)
    return nothing
end

"Hide labels and grid of the radius; keywords keep some of them."
function hiderdecorations!(po::PolarAxis; ticklabels::Bool = true, grid::Bool = true, minorgrid::Bool = true)
    ticklabels && (po.rticklabelsvisible = false)
    grid && (po.rgridvisible = false)
    minorgrid && (po.rminorgridvisible = false)
    return nothing
end
"Hide labels and grid of the angle; keywords keep some of them."
function hidethetadecorations!(po::PolarAxis; ticklabels::Bool = true, grid::Bool = true, minorgrid::Bool = true)
    ticklabels && (po.thetaticklabelsvisible = false)
    grid && (po.thetagridvisible = false)
    minorgrid && (po.thetaminorgridvisible = false)
    return nothing
end
function hidedecorations!(po::PolarAxis; kwargs...)
    hiderdecorations!(po; kwargs...)
    return hidethetadecorations!(po; kwargs...)
end
hidespines!(po::PolarAxis) = (po.spinevisible = false; nothing)

"A colored grid, the smooth way to color a `PolarAxis`: `surface!(ax, angles, radii, zeros(...); color)`."
function surface!(
    po::PolarAxis, xs, ys, zs::AbstractMatrix{<:Real}; color = zs, shading = false, kwargs...,
)
    nx, ny = Int64(size(zs, 1)), Int64(size(zs, 2))
    x, y = _cell_centers(xs, nx), _cell_centers(ys, ny)
    vx, vy, c = Float64[], Float64[], Float64[]
    for j in 1:ny, i in 1:nx
        push!(vx, x[i]); push!(vy, y[j]); push!(c, Float64(color[i, j]))
    end
    faces = Int64[]
    for j in 1:(ny - 1), i in 1:(nx - 1)
        k = i + (j - 1) * nx
        _push_all!(faces, (k, k + 1, k + nx + 1, k, k + nx + 1, k + nx))
    end
    return mesh!(getfield(po, :plots), vx, vy, faces; color = c, kwargs...)
end
_cell_centers(v::AbstractVector{<:Real}, n::Int64)::Vector{Float64} = _f64vec(v)
_cell_centers(v::ClosedInterval, n::Int64)::Vector{Float64} =
    Float64[v.left + (v.right - v.left) * Float64(i) / Float64(n - 1) for i in 0:(n - 1)]
_cell_centers(v::Tuple{Real, Real}, n::Int64)::Vector{Float64} =
    Float64[v[1] + (v[2] - v[1]) * Float64(i) / Float64(n - 1) for i in 0:(n - 1)]

# Makie does not define these on a PolarAxis either.
const _NOT_POLAR = (:hlines!, :vlines!, :hspan!, :vspan!, :ablines!, :surface!, :pathtext!,
    :wireframe!, :meshscatter!, :arrows3d!, :voxels!, :volumeslices!, :contour3d!)
for (_, f) in _NONMUTATING_PLOTS
    f in _NOT_POLAR && continue
    @eval @inline $f(po::PolarAxis, args::Vararg{Any, N}; kwargs...) where {N} =
        $f(getfield(po, :plots), args...; kwargs...)
end
Base.delete!(po::PolarAxis, p::AnyPlot) = delete!(getfield(po, :plots), p)
Base.empty!(po::PolarAxis) = (empty!(getfield(po, :plots)); po)
axislegend(po::PolarAxis, args::Vararg{Any, N}; kwargs...) where {N} =
    axislegend(getfield(po, :plots), args...; kwargs...)
Legend(gp::GridPosition, po::PolarAxis, args::Vararg{Any, N}; kwargs...) where {N} =
    Legend(gp, getfield(po, :plots), args...; kwargs...)

"The limits a `PolarAxis` is drawn with: (rmin, rmax, thetamin, thetamax)."
final_limits(po::PolarAxis) = _polar_limits(po)[1:4]
