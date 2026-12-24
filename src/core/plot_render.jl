# Drawing of plots inside an axis. Pixel geometry follows CairoMakie v0.15.17 for
# primitives and Makie v0.24.17 for arrows, brackets and contour labels. License: MIT
# (see VENDORED.md).

"Canvas miter limit for Makie's angle-based `miter_limit`."
_miter(p)::Float64 = 1.0 / sin(p.miter_limit / 2.0)

function _stroke_points!(
    ctx, p, pts::Vector{NTuple{2, Float64}}, c::RGBA4, lw::Float64, pattern::Vector{Float64},
)
    draw_lines!(
        ctx, pts, true, c[1], c[2], c[3], c[4], lw, pattern, p.linecap, p.joinstyle, _miter(p),
    )
    return nothing
end

function _fill_rings!(
    ctx, p, rings::Vector{Vector{NTuple{2, Float64}}}, c::RGBA4, sc::RGBA4, sw::Float64,
    dash::DashSpec, o::NTuple{2, Float64} = (NaN, NaN), i::Integer = 1,
)
    fills = getfield(p, :style).patterns
    if !isempty(fills)
        _fill_pattern!(ctx, rings, fills[min(i, length(fills))], o)
        sw > 0.0 || return nothing
        c = CLEAR
    end
    draw_poly_rings!(
        ctx, rings, c[1], c[2], c[3], c[4], sc[1], sc[2], sc[3], sc[4], sw,
        sw > 0.0 ? _linestyle_pattern(dash.code, dash.pattern, sw) : no_dash(), p.linecap,
        p.joinstyle, _miter(p),
    )
    return nothing
end

"Value of a per-element attribute that may be uniform."
@inline _each_or(v::Vector{T}, i::Integer, uniform::T) where {T} =
    isempty(v) ? uniform : v[min(i, length(v))]

function _draw_plot_primary!(ctx, ax::Axis, t::AxisTransform, kind::Int64, idx::Int64)
    if kind == PLOT_LINES
        _draw_lines_plot!(ctx, ax, t, ax.lines[idx], idx)
    elseif kind == PLOT_SCATTER
        _draw_scatter_plot!(ctx, ax, t, ax.scatters[idx])
    elseif kind == PLOT_BARPLOT
        _draw_bars_plot!(ctx, t, ax.bars[idx])
    elseif kind == PLOT_HEATMAP
        _draw_heatmap_plot!(ctx, ax, t, ax.heatmaps[idx])
    else
        _draw_image_plot!(ctx, t, ax.images[idx])
    end
    return nothing
end

function _draw_lines_plot!(ctx, ax::Axis, t::AxisTransform, p::LinesPlot, idx::Int64)
    p.visible || return nothing
    pts = _project_xy(t, p.x, p.y)
    for l in ax.linelabels
        l.plot == idx && return _draw_labelled_lines!(ctx, p, l, pts)
    end
    if length(p.colors) == length(pts) && !isempty(pts) || !isempty(p.linewidths)
        n = length(pts)
        cols = RGBA4[_each_or(p.colors, i, p.color) for i in 1:n]
        lws = Float64[_each_or(p.linewidths, i, p.linewidth) for i in 1:n]
        draw_lines_multi!(
            ctx, pts, true, cols, lws, _linestyle_unscaled_pattern(p.linestyle, p.dash_pattern),
            p.linecap, p.joinstyle, _miter(p),
        )
    elseif p.linewidth > 0.0
        _stroke_points!(
            ctx, p, pts, p.color, p.linewidth,
            _linestyle_pattern(p.linestyle, p.dash_pattern, p.linewidth),
        )
    end
    return nothing
end

function _draw_scatter_plot!(ctx, ax::Axis, t::AxisTransform, p::ScatterPlot)
    p.visible || return nothing
    fam = p.font_family >= 0 ? p.font_family : getfield(ax, :fonts).regular.family
    # `scale!` moves the points apart; the markers only follow with `transform_marker`.
    m = p.style.move
    gx = p.data_space == p.transform_marker ? 1.0 : p.data_space ? 1.0 / m.s[1] : m.s[1]
    gy = p.data_space == p.transform_marker ? 1.0 : p.data_space ? 1.0 / m.s[2] : m.s[2]
    step = 1.0
    if !isempty(p.dirs)
        x0, x1 = _extrema_finite(p.x)
        y0, y1 = _extrema_finite(p.y)
        step = 1.0e-5 * max(x1 - x0, y1 - y0)
        step > 0.0 || (step = 1.0e-5)
    end
    for i in eachindex(p.x)
        mx = px_x(t, p.x[i])
        my = px_y(t, p.y[i])
        (isfinite(mx) && isfinite(my)) || continue
        col = _each_or(p.colors, i, p.color)
        w = _each_or(p.markersizes, i, p.markersize)
        h = isempty(p.sizes_y) ? w : p.sizes_y[min(i, length(p.sizes_y))]
        rot = _each_or(p.rotations, i, p.rotation)
        if !isempty(p.dirs) # as seen on screen, which also depends on the axis scales
            d = p.dirs[i]
            q = (px_x(t, p.x[i] + step * d[1]), px_y(t, p.y[i] + step * d[2]))
            rot = atan(my - q[2], q[1] - mx) - pi / 2.0
        end
        # As in CairoMakie, a marker without a size or a direction is left out.
        (isfinite(rot) && isfinite(w) && isfinite(h) && (w != 0.0 || h != 0.0)) || continue
        w, h = w * gx, h * gy
        if p.data_space
            w = abs(px_x(t, p.x[i] + 0.5 * w) - px_x(t, p.x[i] - 0.5 * w))
            h = abs(px_y(t, p.y[i] + 0.5 * h) - px_y(t, p.y[i] - 0.5 * h))
        end
        m = isempty(p.markers) ? MarkerSpec(p.marker, p.marker_char) :
            p.markers[min(i, length(p.markers))]
        dx, dy = _each_or(getfield(p, :style).offsets, i, (p.offset_x, p.offset_y))
        mx += dx
        my -= dy
        sc, sw = _outline_color(p, i), _outline_width(p, i)
        if m.code == MARKER_BOX
            _draw_box_marker!(ctx, mx, my, w, h, rot, col, sc, sw)
        elseif m.code == MARKER_PATH
            _draw_path_marker!(
                ctx, m.path, mx, my, w, h, rot, col, sc, sw,
            )
        elseif m.code == MARKER_IMAGE
            _draw_image_marker!(ctx, m, mx, my, w, h, rot)
        elseif w == h || (m.code != MARKER_CHAR && h != 0.0)
            _draw_single_marker!(
                ctx, m.code, m.char, mx, my, h, rot, col, sc, sw, fam, w == h ? 1.0 : w / h,
            )
        else
            save(ctx)
            translate(ctx, mx, my)
            rotate(ctx, -rot)
            scale_xy(ctx, w / h, 1.0)
            _draw_single_marker!(
                ctx, m.code, m.char, 0.0, 0.0, h, 0.0, col, sc, sw, fam,
            )
            restore(ctx)
        end
    end
    return nothing
end

function _draw_image_marker!(ctx, m::MarkerSpec, x::Float64, y::Float64, w::Float64, h::Float64, rot::Float64)
    isempty(m.pixels) && return nothing
    save(ctx)
    translate(ctx, x, y)
    rotate(ctx, -rot)
    draw_image_scaled!(ctx, m.pixels, m.columns, Int64(length(m.pixels)) ÷ m.columns, -0.5 * w, -0.5 * h, w, h, true)
    restore(ctx)
    return nothing
end

function _draw_path_marker!(
    ctx, path::Vector{PathCommand}, x::Float64, y::Float64, w::Float64, h::Float64, rot::Float64,
    c::RGBA4, sc::RGBA4, sw::Float64,
)
    codes, coords = _path_arrays(path)
    cs, sn = cos(-rot), sin(-rot)
    draw_marker_path!(
        ctx, x, y, cs * w, sn * w, -sn * h, cs * h, codes, coords, c[1], c[2], c[3], c[4], sc[1],
        sc[2], sc[3], sc[4], sw,
    )
    return nothing
end

function _draw_box_marker!(
    ctx, x::Float64, y::Float64, w::Float64, h::Float64, rot::Float64, c::RGBA4, sc::RGBA4,
    sw::Float64,
)
    turned = rot != 0.0
    if turned
        save(ctx)
        translate(ctx, x, y)
        rotate(ctx, -rot)
    end
    ox, oy = turned ? (0.0, 0.0) : (x, y)
    draw_poly_rect!(
        ctx, ox - 0.5 * w, oy - 0.5 * h, w, h, c[1], c[2], c[3], c[4], sc[1], sc[2], sc[3],
        sc[4], sw, no_dash(), Int64(0), Int64(0), 4.0,
    )
    turned && restore(ctx)
    return nothing
end

function _draw_bars_plot!(ctx, t::AxisTransform, p::BarPlotData)
    p.visible || return nothing
    for i in eachindex(p.x)
        h = 0.5 * _each_or(p.widths, i, p.width)
        base = _each_or(p.fillto, i, 0.0)
        across, along = p.horizontal ? (px_y, px_x) : (px_x, px_y)
        a0, a1 = minmax(across(t, p.x[i] - h), across(t, p.x[i] + h))
        b0, b1 = minmax(along(t, base), along(t, p.y[i]))
        (isfinite(a0) && isfinite(a1) && isfinite(b0) && isfinite(b1)) || continue
        c = _each_or(p.colors, i, p.color)
        sc, sw = _outline_color(p, i), _outline_width(p, i)
        x, y, w, hh = p.horizontal ? (b0, a0, b1 - b0, a1 - a0) : (a0, b0, a1 - a0, b1 - b0)
        if !isempty(p.style.patterns)
            _fill_rings!(
                ctx, p, Vector{NTuple{2, Float64}}[_rect_points(Rect2(x, y, w, hh))], c, sc, sw, SOLID,
                _pattern_origin(t), i,
            )
            continue
        end
        draw_poly_rect!(
            ctx, x, y, w, hh, c[1], c[2], c[3], c[4], sc[1], sc[2], sc[3], sc[4], sw,
            no_dash(), p.linecap, p.joinstyle, _miter(p),
        )
    end
    return nothing
end

"The plot's own (settable) colormap and limits win over the ones it was created with."
function _heatmap_colors(p::HeatmapPlot)::ColorMap
    cm = getfield(p, :style).cmap
    return _with_range(
        ColorMap(
            p.colormap, p.colorrange_min, p.colorrange_max, cm.scale, cm.lowclip, cm.highclip,
            cm.has_lowclip, cm.has_highclip, cm.nan_color, cm.alpha,
        ),
        p.values,
    )
end

"Colors of the cells of a heatmap."
function _heatmap_pixels(p::HeatmapPlot)::Vector{RGBA4}
    cm = _heatmap_colors(p)
    pixels = Vector{RGBA4}(undef, p.nx * p.ny)
    for k in 1:(p.nx * p.ny)
        pixels[k] = map_color(cm, p.values[k])
    end
    return pixels
end

function _draw_heatmap_plot!(ctx, ax::Axis, t::AxisTransform, p::HeatmapPlot)
    p.visible || return nothing
    isempty(p.shade) || (p = _shaded(p, t))
    nx = p.nx
    ny = p.ny
    pixels = _heatmap_pixels(p)
    if ax.xscale == SCALE_IDENTITY && ax.yscale == SCALE_IDENTITY &&
            _is_regular_edges(p.xs) && _is_regular_edges(p.ys)
        x0 = px_x(t, p.xs[1])
        y0 = px_y(t, p.ys[1])
        draw_image_scaled!(
            ctx, pixels, nx, ny, x0, y0, px_x(t, p.xs[end]) - x0, px_y(t, p.ys[end]) - y0,
            p.interpolate,
        )
    else
        stride = nx + Int64(1)
        xys = Vector{NTuple{2, Float64}}(undef, stride * (ny + Int64(1)))
        for j in Int64(0):ny
            yj = px_y(t, p.ys[j + 1])
            for i in Int64(1):stride
                xys[i + j * stride] = (px_x(t, p.xs[i]), yj)
            end
        end
        draw_rect_heatmap!(ctx, xys, nx, ny, pixels)
    end
    return nothing
end

function _draw_image_plot!(ctx, t::AxisTransform, p::ImagePlot)
    p.visible || return nothing
    x0 = px_x(t, p.x0)
    y0 = px_y(t, p.y0)
    draw_image_scaled!(
        ctx, p.pixels, p.ni, p.nj, x0, y0, px_x(t, p.x1) - x0, px_y(t, p.y1) - y0,
        p.interpolate,
    )
    return nothing
end

function _draw_plot_extended!(
    ctx, ax::Axis, t::AxisTransform, kind::Int64, idx::Int64,
)
    if kind == PLOT_HVLINES
        _draw_hvlines!(ctx, t, ax.hvlines[idx])
    elseif kind == PLOT_HVSPAN
        _draw_hvspans!(ctx, t, ax.hvspans[idx])
    elseif kind == PLOT_ABLINES
        _draw_ablines!(ctx, t, ax.ablines[idx])
    elseif kind == PLOT_SEGMENTS
        _draw_segments_plot!(ctx, t, ax.segments[idx])
    elseif kind == PLOT_FILLEDCURVE
        _draw_filled_curve!(ctx, t, ax.filledcurves[idx])
    elseif kind == PLOT_BAND
        _draw_band_plot!(ctx, t, ax.bands[idx])
    elseif kind == PLOT_POLY
        _draw_poly_plot!(ctx, t, ax.polys[idx])
    elseif kind == PLOT_MESH
        _draw_mesh_plot!(ctx, t, ax.meshes[idx])
    elseif kind == PLOT_TEXT
        _draw_text_plot!(ctx, t, ax.texts[idx])
    elseif kind == PLOT_BRACKET
        _draw_brackets!(ctx, t, ax.brackets[idx])
    elseif kind == PLOT_LABEL
        ax.labels[idx].on_top || _draw_labels!(ctx, t, ax.labels[idx])
    elseif kind == PLOT_ANNOTATION
        _draw_annotations!(ctx, t, ax.annotations[idx])
    elseif kind == PLOT_PATHTEXT
        _draw_path_text!(ctx, t, ax.pathtexts[idx])
    else
        _draw_arrows!(ctx, t, ax.arrows[idx])
    end
    return nothing
end

function _draw_hvlines!(ctx, t::AxisTransform, p::HVLines)
    p.visible || return nothing
    pattern = _linestyle_pattern(p.linestyle, p.dash_pattern, p.linewidth)
    for i in eachindex(p.values)
        v = p.values[i]
        lo, hi = _nth(p.lo, i), _nth(p.hi, i)
        pts = p.horizontal ?
            NTuple{2, Float64}[(t.rx + lo * t.rw, px_y(t, v)), (t.rx + hi * t.rw, px_y(t, v))] :
            NTuple{2, Float64}[
                (px_x(t, v), t.ry + t.rh - lo * t.rh), (px_x(t, v), t.ry + t.rh - hi * t.rh),
            ]
        _stroke_points!(ctx, p, pts, _each_or(p.colors, i, p.color), p.linewidth, pattern)
    end
    return nothing
end

function _draw_hvspans!(ctx, t::AxisTransform, p::HVSpan)
    p.visible || return nothing
    for i in 1:max(length(p.los), length(p.his))
        c = _each_or(p.colors, i, p.color)
        sc, sw = _outline_color(p, i), _outline_width(p, i)
        lo, hi = _nth(p.lo, i), _nth(p.hi, i)
        a, b = _nth(p.los, i), _nth(p.his, i)
        if p.horizontal
            y0, y1 = minmax(px_y(t, a), px_y(t, b))
            x, y, w, h = t.rx + lo * t.rw, y0, (hi - lo) * t.rw, y1 - y0
        else
            x0, x1 = minmax(px_x(t, a), px_x(t, b))
            x, y, w, h = x0, t.ry + (1.0 - hi) * t.rh, x1 - x0, (hi - lo) * t.rh
        end
        if !isempty(p.style.patterns)
            _fill_rings!(
                ctx, p, Vector{NTuple{2, Float64}}[_rect_points(Rect2(x, y, w, h))], c, sc, sw, p.dash,
                _pattern_origin(t), i,
            )
        elseif sw > 0.0
            draw_poly_rect!(
                ctx, x, y + h, w, -h, c[1], c[2], c[3], c[4], sc[1], sc[2], sc[3], sc[4], # dashes start below
                sw, _linestyle_pattern(p.dash.code, p.dash.pattern, sw), p.linecap, p.joinstyle,
                _miter(p),
            )
        else
            fill_rect_rgba!(ctx, x, y, w, h, c)
        end
    end
    return nothing
end

function _draw_ablines!(ctx, t::AxisTransform, p::ABLines)
    p.visible || return nothing
    x0, x1 = _inv_scale(t.xscale, t.xmin), _inv_scale(t.xscale, t.xmin + t.xspan)
    pattern = _linestyle_pattern(p.linestyle, p.dash_pattern, p.linewidth)
    for i in eachindex(p.intercepts)
        a = p.intercepts[i]
        b = p.slopes[i]
        pts = NTuple{2, Float64}[
            (px_x(t, x0), px_y(t, a + b * x0)),
            (px_x(t, x1), px_y(t, a + b * x1)),
        ]
        _stroke_points!(ctx, p, pts, _each_or(p.colors, i, p.color), p.linewidth, pattern)
    end
    return nothing
end

"Dashes for a line width of 1."
_dash_per_width(p)::Vector{Float64} =
    isempty(p.colors) && isempty(p.linewidths) ? _linestyle_pattern(p.linestyle, p.dash_pattern, 1.0) :
    _linestyle_unscaled_pattern(p.linestyle, p.dash_pattern)

function _draw_segments_plot!(ctx, t::AxisTransform, p::SegmentsPlot)
    p.visible || return nothing
    pts = _project_xy(t, p.x, p.y)
    n = length(pts)
    cols = Vector{RGBA4}(undef, n)
    lws = Vector{Float64}(undef, n)
    for k in 1:n
        cols[k] = _each_or(p.colors, k, p.color)
        lws[k] = _each_or(p.linewidths, k, p.linewidth)
    end
    if p.linewidth > 0.0 || !isempty(p.linewidths)
        draw_lines_multi!(
            ctx, pts, false, cols, lws, _dash_per_width(p),
            p.linecap, p.joinstyle, _miter(p),
        )
    end
    # Whiskers are filled boxes in pixels, as wide as the line is thick.
    p.whiskerwidth > 0.0 || return nothing
    for k in 1:n
        (isfinite(pts[k][1]) && isfinite(pts[k][2])) || continue
        w, h = p.horizontal ? (lws[k], p.whiskerwidth) : (p.whiskerwidth, lws[k])
        fill_rect_rgba!(ctx, pts[k][1] - 0.5 * w, pts[k][2] - 0.5 * h, w, h, cols[k])
    end
    return nothing
end

"Project a point of a plot that may run along y."
_project_dir(t::AxisTransform, flip::Bool, a::Float64, b::Float64)::NTuple{2, Float64} =
    flip ? (px_x(t, b), px_y(t, a)) : (px_x(t, a), px_y(t, b))

function _draw_filled_curve!(ctx, t::AxisTransform, p::FilledCurve)
    (p.visible && !isempty(p.x)) || return nothing
    n = length(p.x)
    ring = Vector{NTuple{2, Float64}}(undef, n + 2)
    for i in 1:n
        ring[i] = _project_dir(t, p.horizontal, p.x[i], p.y[i])
    end
    ring[n + 1] = _project_dir(t, p.horizontal, p.x[n], p.baseline)
    ring[n + 2] = _project_dir(t, p.horizontal, p.x[1], p.baseline)
    _fill_rings!(ctx, p, Vector{NTuple{2, Float64}}[ring], p.color, CLEAR, 0.0, SOLID, _pattern_origin(t))
    p.strokewidth > 0.0 || return nothing
    if p.around
        push!(ring, ring[1])
    else
        resize!(ring, n)
    end
    pattern = _linestyle_pattern(p.dash.code, p.dash.pattern, p.strokewidth)
    _stroke_points!(ctx, p, ring, p.strokecolor, p.strokewidth, pattern)
    return nothing
end

function _draw_band_plot!(ctx, t::AxisTransform, p::BandPlot)
    p.visible || return nothing
    isempty(p.colors) || return _draw_shaded_band!(ctx, t, p)
    rings = _band_rings(t, p)
    isempty(rings) || _fill_rings!(ctx, p, rings, p.color, CLEAR, 0.0, SOLID, _pattern_origin(t))
    return _stroke_band!(ctx, t, p)
end

"Outlines of a band in pixels; contiguous finite runs are separate polygons."
function _band_rings(t::AxisTransform, p::BandPlot)::Vector{Vector{NTuple{2, Float64}}}
    n = length(p.x)
    ok(i) = isfinite(p.x[i]) && isfinite(p.ylow[i]) && isfinite(p.yhigh[i])
    rings = Vector{Vector{NTuple{2, Float64}}}()
    i = 1
    while i <= n
        while i <= n && !ok(i)
            i += 1
        end
        j = i
        while j <= n && ok(j)
            j += 1
        end
        if j - i >= 2
            ring = NTuple{2, Float64}[]
            for k in i:(j - 1)
                push!(ring, _project_dir(t, p.horizontal, p.x[k], p.yhigh[k]))
            end
            for k in (j - 1):-1:i
                push!(ring, _project_dir(t, p.horizontal, p.x[k], p.ylow[k]))
            end
            push!(rings, ring)
        end
        i = j
    end
    return rings
end

"Makie strokes the lower and the upper curve, not the ends."
function _stroke_band!(ctx, t::AxisTransform, p::BandPlot)
    p.strokewidth > 0.0 || return nothing
    for ys in (p.ylow, p.yhigh)
        pts = NTuple{2, Float64}[
            _project_dir(t, p.horizontal, p.x[i], ys[i]) for i in eachindex(p.x)
        ]
        cols = getfield(p, :style).outlines
        if length(cols) == length(pts)
            draw_lines_multi!(
                ctx, pts, true, cols, fill(p.strokewidth, length(pts)), no_dash(), p.linecap, p.joinstyle, _miter(p),
            )
        else
            _stroke_points!(ctx, p, pts, p.strokecolor, p.strokewidth, no_dash())
        end
    end
    return nothing
end

"""
A band with one color per position is filled with a gradient. With separate colors for the
two curves it is a triangle mesh, clipped to the outline so that its edges stay smooth.
"""
function _draw_shaded_band!(ctx, t::AxisTransform, p::BandPlot)
    n = length(p.x)
    rings = _band_rings(t, p)
    isempty(rings) && return nothing
    if length(p.colors) != 2n
        _fill_band_gradient!(ctx, t, p, rings)
        return _stroke_band!(ctx, t, p)
    end
    fx, fy = Vector{Float64}(undef, 2n), Vector{Float64}(undef, 2n)
    r, g, b, a = (Vector{Float64}(undef, 2n) for _ in 1:4)
    for i in 1:n, upper in (false, true)
        k = upper ? n + i : i
        q = _project_dir(t, p.horizontal, p.x[i], upper ? p.yhigh[i] : p.ylow[i])
        # Reach past the outline, which cuts the mesh to shape.
        o = _project_dir(t, p.horizontal, p.x[i], upper ? p.ylow[i] : p.yhigh[i])
        gx, gy = 2.0 * sign(q[1] - o[1]), 2.0 * sign(q[2] - o[2])
        fx[k], fy[k] = q[1] - t.rx + gx, q[2] - t.ry + gy
        c = _each_or(p.colors, k, p.color)
        r[k], g[k], b[k], a[k] = c
    end
    faces = Int64[]
    for i in 1:(n - 1)
        (isfinite(fx[i]) && isfinite(fy[i]) && isfinite(fx[i + 1]) && isfinite(fy[i + 1])) ||
            continue
        _push_all!(faces, (i, i + 1, n + i + 1, i, n + i + 1, n + i))
    end
    save(ctx)
    _band_path!(ctx, rings)
    clip_nonzero(ctx)
    draw_mesh!(
        ctx, fx, fy, zeros(Float64, 2n), r, g, b, a, faces, t.rx, t.ry, Int64(round(t.rw)),
        Int64(round(t.rh)),
    )
    restore(ctx)
    return _stroke_band!(ctx, t, p)
end

function _band_path!(ctx, rings::Vector{Vector{NTuple{2, Float64}}})
    begin_path(ctx)
    for ring in rings
        _ring_path!(ctx, ring)
    end
    return nothing
end

function _fill_band_gradient!(
    ctx, t::AxisTransform, p::BandPlot, rings::Vector{Vector{NTuple{2, Float64}}},
)
    n = length(p.x)
    pos = Vector{Float64}(undef, n) # along the band, in pixels
    lo, hi = Inf, -Inf
    for i in 1:n
        q = _project_dir(t, p.horizontal, p.x[i], p.ylow[i])
        pos[i] = p.horizontal ? q[2] : q[1]
        isfinite(pos[i]) || continue
        lo, hi = min(lo, pos[i]), max(hi, pos[i])
    end
    hi > lo || return nothing
    id = p.horizontal ? gradient_linear_new(ctx, 0.0, lo, 0.0, hi) :
        gradient_linear_new(ctx, lo, 0.0, hi, 0.0)
    for i in 1:n
        isfinite(pos[i]) || continue
        c = _each_or(p.colors, i, p.color)
        gradient_add_stop(
            ctx, id, (pos[i] - lo) / (hi - lo), 255.0 * c[1], 255.0 * c[2], 255.0 * c[3], c[4],
        )
    end
    set_fill_gradient(ctx, id)
    _band_path!(ctx, rings)
    fill_nonzero(ctx)
    gradient_clear_all(ctx)
    return nothing
end

function _draw_poly_plot!(ctx, t::AxisTransform, p::PolyPlot)
    p.visible || return nothing
    n = length(p.ring_starts)
    rings = Vector{Vector{NTuple{2, Float64}}}()
    polygon = Int64(1)
    for r in 1:n
        lo = p.ring_starts[r]
        hi = r < n ? p.ring_starts[r + 1] - 1 : length(p.xs)
        push!(rings, NTuple{2, Float64}[(px_x(t, p.xs[i]), px_y(t, p.ys[i])) for i in lo:hi])
        last_ring = r == n || p.separate || (!isempty(p.groups) && p.groups[r + 1] != p.groups[r])
        last_ring || continue
        c = _each_or(p.colors, polygon, p.color)
        _fill_rings!(
            ctx, p, rings, c, _outline_color(p, polygon), _outline_width(p, polygon), p.dash, _pattern_origin(t),
            polygon,
        )
        rings = Vector{Vector{NTuple{2, Float64}}}()
        polygon += 1
    end
    return nothing
end

function _draw_mesh_plot!(ctx, t::AxisTransform, p::MeshPlot)
    p.visible || return nothing
    n = length(p.vx)
    fx = Vector{Float64}(undef, n)
    fy = Vector{Float64}(undef, n)
    for i in 1:n
        fx[i] = px_x(t, p.vx[i]) - t.rx
        fy[i] = px_y(t, p.vy[i]) - t.ry
    end
    draw_mesh!(
        ctx, fx, fy, p.vz, p.vr, p.vg, p.vb, p.va, p.faces, t.rx, t.ry, Int64(round(t.rw)),
        Int64(round(t.rh)),
    )
    return nothing
end

# ── Text ─────────────────────────────────────────────────────────────────────
"""
Draw (multi-line) text at a pixel position. `va` is a fraction of the text box, or NaN to
put the last line on the baseline.
"""
function _draw_text_at!(
    ctx, s::String, x::Float64, y::Float64, size::Float64, ha::Float64, va::Float64,
    rot::Float64, color::RGBA4, font::FontSpec, just::Float64 = NaN, lineheight::Float64 = 1.0,
)
    lines = _split_lines(s)
    n = length(lines)
    asc = _line_extent(lines[1], size, font)[1]
    desc = _line_extent(lines[n], size, font)[2]
    step = _line_pitch(s, size, font) * lineheight
    rest = Float64(n - 1) * step
    # Baseline of the last line below the anchor.
    dy = isnan(va) ? (_sits_on_edge(s) ? -desc : 0.0) : va * (asc + rest) - (1.0 - va) * desc
    sn, cs = sincos(rot)
    wide = 0.0
    if n > 1 && !isnan(just)
        for l in lines
            wide = max(wide, _string_advance_width(l, size, font))
        end
    end
    for k in 1:n
        d = dy - Float64(n - k) * step
        if n == 1 || isnan(just) || just == ha
            _draw_aligned_baseline!(ctx, lines[k], x + sn * d, y + cs * d, size, ha, rot, color, font)
        else # lines keep their own place inside the block
            u = -ha * wide + just * wide
            _draw_aligned_baseline!(
                ctx, lines[k], x + sn * d + cs * u, y + cs * d - sn * u, size, just, rot, color, font,
            )
        end
    end
    return nothing
end

function _draw_aligned_baseline!(
    ctx, s::String, x::Float64, y::Float64, size::Float64, ha::Float64, rot::Float64,
    color::RGBA4, font::FontSpec,
)
    native = ha == 0.0 || ha == 0.5 || ha == 1.0
    code = native ? Int64(round(2.0 * ha)) : Int64(0)
    dx = native ? 0.0 : -ha * _string_advance_width(s, size, font)
    if rot == 0.0
        _text!(
            ctx, s, x + dx, y, size, code, Int64(0), color, font.weight, font.family,
            font.italic,
        )
        return nothing
    end
    save(ctx)
    translate(ctx, x, y)
    rotate(ctx, -rot)
    _text!(
        ctx, s, dx, 0.0, size, code, Int64(0), color, font.weight, font.family, font.italic,
    )
    restore(ctx)
    return nothing
end

function _draw_text_plot!(ctx, t::AxisTransform, p::TextPlot)
    p.visible || return nothing
    font = FontSpec(p.font_family, p.font_weight, p.font_italic)
    uniform = (0.5 * Float64(p.halign), _valign_code_fraction(p.valign))
    for i in eachindex(p.x)
        x = px_x(t, p.x[i])
        y = px_y(t, p.y[i])
        (isfinite(x) && isfinite(y) && i <= length(p.texts)) || continue
        dx, dy = _each_or(p.offsets, i, (p.offset_x, p.offset_y))
        ha, va = _each_or(p.aligns, i, uniform)
        str, size = _wrapped(p, i), _each_or(p.fontsizes, i, p.fontsize)
        rot, color = _each_or(p.rotations, i, p.rotation), _each_or(p.colors, i, p.color)
        just = isnan(p.justification) ? (ha == 0.0 || ha == 1.0 ? ha : 0.5) : p.justification
        if p.data_size # the letters stretch with the axis
            kx, ky = (t.xreversed ? -1.0 : 1.0) * t.rw / t.xspan, (t.yreversed ? -1.0 : 1.0) * t.rh / t.yspan
            save(ctx)
            translate(ctx, x, y)
            scale_xy(ctx, kx / abs(ky), sign(ky))
            x, y, dx, dy, size = 0.0, 0.0, dx * abs(ky), dy * abs(ky), size * abs(ky)
        end
        if p.glowwidth > 0.0 && p.glowcolor[4] > 0.0
            n = max(1.0, round(p.glowwidth))
            c = p.glowcolor
            set_line_style!(ctx, no_dash(), Int64(2), Int64(2), 10.0)
            set_stroke_rgba(ctx, 255.0 * c[1], 255.0 * c[2], 255.0 * c[3], c[4] / n)
            for k in Int64(n):-1:1
                set_line_width(ctx, 2.0 * p.glowwidth * Float64(k) / n)
                _draw_text_at!(
                    OutlineCtx(ctx), str, x + dx, y - dy, size, ha, va, rot, color, font, just,
                    p.lineheight,
                )
            end
        end
        _draw_text_at!(ctx, str, x + dx, y - dy, size, ha, va, rot, color, font, just, p.lineheight)
        sc, sw = _outline_color(p, i), _outline_width(p, i)
        if sw > 0.0 && sc[4] > 0.0
            _set_outline!(ctx, sw, sc)
            _draw_text_at!(
                OutlineCtx(ctx), str, x + dx, y - dy, size, ha, va, rot, color, font, just,
                p.lineheight,
            )
        end
        p.data_size && restore(ctx)
    end
    return nothing
end
function _set_outline!(ctx, width::Float64, c::RGBA4)
    set_line_style!(ctx, no_dash(), Int64(0), Int64(0), 10.0)
    set_line_width(ctx, width)
    set_stroke_rgba(ctx, 255.0 * c[1], 255.0 * c[2], 255.0 * c[3], c[4])
    return nothing
end
"Text `i`, broken into lines of at most `word_wrap_width`."
function _wrapped(p::TextPlot, i::Integer)::String
    p.wrap > 0.0 || return p.texts[i]
    return _wrap_text(
        p.texts[i], _each_or(p.fontsizes, i, p.fontsize),
        FontSpec(p.font_family, p.font_weight, p.font_italic), p.wrap,
    )
end
_valign_code_fraction(v::Int64)::Float64 =
    v == 0 ? NaN : v == 1 ? 1.0 : v == 2 ? 0.5 : 0.0

"Draw one piece of an arrow; `pts` are (along, across) offsets from `(x, y)`."
function _arrow_part!(
    ctx, p::ArrowsPlot, x::Float64, y::Float64, ux::Float64, uy::Float64,
    pts::Vector{NTuple{2, Float64}}, c::RGBA4,
)
    ring = NTuple{2, Float64}[(x + a * ux + b * uy, y + a * uy - b * ux) for (a, b) in pts]
    _fill_rings!(ctx, p, Vector{NTuple{2, Float64}}[ring], c, c, p.strokemask, SOLID)
    return nothing
end

# ── Arrows ───────────────────────────────────────────────────────────────────
_sized(pts::Vector{NTuple{2, Float64}}, l::Float64, w::Float64) = NTuple{2, Float64}[(l * q[1], w * q[2]) for q in pts]
function _draw_arrows!(ctx, t::AxisTransform, p::ArrowsPlot)
    p.visible || return nothing
    for i in eachindex(p.x)
        x0, y0 = px_x(t, p.x[i]), px_y(t, p.y[i])
        dx, dy = px_x(t, p.x2[i]) - x0, px_y(t, p.y2[i]) - y0
        len = hypot(dx, dy)
        (isfinite(len) && len > 0.0) || continue
        # Sizes in data units scale like the arrow itself.
        unit = p.data_space ? len / hypot(p.x2[i] - p.x[i], p.y2[i] - p.y[i]) : 1.0
        room = len / unit - p.taillength - p.tiplength
        shaft = isnan(p.shaftlength) ? min(max(room, p.minshaftlength), p.maxshaftlength) :
            p.shaftlength
        k = len / (shaft + p.taillength + p.tiplength)
        ux, uy = dx / len, dy / len
        at = 0.0
        if p.taillength > 0.0 && p.tailwidth > 0.0
            l, w = k * p.taillength, max(0.0, k * p.tailwidth - p.strokemask)
            s = 0.5 * k * p.shaftwidth
            _arrow_part!(
                ctx, p, x0 + at * ux, y0 + at * uy, ux, uy,
                isempty(p.tail) ? NTuple{2, Float64}[
                    (0.0, 0.0), (-0.3 * w, -0.5 * w), (l - 0.3 * w, -0.5 * w), (l, -s), (l, s),
                    (l - 0.3 * w, 0.5 * w), (-0.3 * w, 0.5 * w),
                ] : _sized(p.tail, l, w),
                _each_or(p.tailcolors, i, p.tailcolor),
            )
            at += l
        end
        if p.shaftwidth > 0.0
            l, h = k * shaft, 0.5 * max(0.0, k * p.shaftwidth - p.strokemask)
            _arrow_part!(
                ctx, p, x0 + at * ux, y0 + at * uy, ux, uy,
                isempty(p.shaft) ? NTuple{2, Float64}[(0.0, -h), (l, -h), (l, h), (0.0, h)] : _sized(p.shaft, l, 2.0 * h),
                _each_or(p.colors, i, p.color),
            )
            at += l
        end
        if p.tiplength > 0.0 && p.tipwidth > 0.0
            l, h = k * p.tiplength, 0.5 * max(0.0, k * p.tipwidth - p.strokemask)
            _arrow_part!(
                ctx, p, x0 + at * ux, y0 + at * uy, ux, uy,
                isempty(p.tip) ? NTuple{2, Float64}[(0.0, -h), (l, 0.0), (0.0, h)] : _sized(p.tip, l, 2.0 * h),
                _each_or(p.tipcolors, i, p.tipcolor),
            )
        end
    end
    return nothing
end

# ── Brackets ─────────────────────────────────────────────────────────────────
function _draw_brackets!(ctx, t::AxisTransform, p::BracketPlot)
    p.visible || return nothing
    pattern = _linestyle_pattern(p.dash.code, p.dash.pattern, p.linewidth)
    for i in eachindex(p.x1)
        ax, ay = px_x(t, p.x1[i]), px_y(t, p.y1[i])
        bx, by = px_x(t, p.x2[i]), px_y(t, p.y2[i])
        len = hypot(bx - ax, by - ay)
        (isfinite(len) && len > 0.0) || continue
        # Normal of the bracket, on the requested side (canvas y points down).
        nx, ny = (by - ay) / len, -(bx - ax) / len
        p.up == (ny <= 0.0) || ((nx, ny) = (-nx, -ny))
        off, c = _each_or(p.offsets, i, p.offset), _each_or(p.colors, i, p.color)
        ax, ay = ax + off * nx, ay + off * ny
        bx, by = bx + off * nx, by + off * ny
        wx, wy = p.width * nx, p.width * ny
        mx, my = 0.5 * (ax + bx) + wx, 0.5 * (ay + by) + wy
        if p.curly
            set_line_style!(ctx, pattern, p.linecap, p.joinstyle, _miter(p))
            _set_stroke!(ctx, c, p.linewidth)
            begin_path(ctx)
            move_to(ctx, ax, ay)
            bezier_curve_to(ctx, ax + wx, ay + wy, mx - wx, my - wy, mx, my)
            bezier_curve_to(ctx, mx - wx, my - wy, bx + wx, by + wy, bx, by)
            stroke(ctx)
            _end_dash!(ctx, pattern)
        else
            pts = NTuple{2, Float64}[(ax, ay), (ax + wx, ay + wy), (bx + wx, by + wy), (bx, by)]
            _stroke_points!(ctx, p, pts, c, p.linewidth, pattern)
        end
        s = p.texts[min(i, length(p.texts))]
        isempty(s) && continue
        # Text stands on the bracket, upright.
        rot = _each_or(p.rotations, i, p.rotation)
        if isnan(rot)
            u, v = ny <= 0.0 ? (nx, ny) : (-nx, -ny)
            rot = atan(-u, -v)
        end
        d, at = _each_or(p.textoffsets, i, p.textoffset), _each_or(p.aligns, i, p.align)
        _draw_text_at!(
            ctx, s, mx + d * nx, my + d * ny, _each_or(p.fontsizes, i, p.fontsize), at[1], at[2], rot,
            _each_or(p.textcolors, i, p.textcolor), p.font, p.justification,
        )
    end
    return nothing
end

# ── Contour labels ───────────────────────────────────────────────────────────
"""
Lines with a label in the middle of each: the point halfway along an open line, or above
the center of a loop. The line leaves a gap for the padded text box.
"""
function _draw_labelled_lines!(ctx, p::LinesPlot, l::LineLabels, pts::Vector{NTuple{2, Float64}})
    unscaled = _dash_per_width(p)
    asc, desc = _font_extent(l.font)
    half_h = 0.5 * (asc + desc) * l.fontsize + l.padding
    for k in eachindex(l.starts)
        lo = l.starts[k]
        hi = (k < length(l.starts) ? l.starts[k + 1] : length(pts) + 1) - 2
        c = _each_or(p.colors, lo, p.color)
        lw = _each_or(p.linewidths, lo, p.linewidth)
        pattern = Float64[lw * d for d in unscaled]
        width = _string_advance_width(l.texts[k], l.fontsize, l.font)
        half_w = 0.5 * width + l.padding
        at = _label_anchor(pts, lo, hi, l.positions[k], width)
        if isnan(l.positions[k]) || at.length < 2.0 * half_w + 10.0
            _stroke_points!(ctx, p, pts[lo:hi], c, lw, pattern)
            continue
        end
        sn, cs = sincos(at.angle)
        inside(q) = (
            u = q[1] - at.x; v = q[2] - at.y;
            abs(u * cs - v * sn) < half_w && abs(u * sn + v * cs) < half_h
        )
        run = NTuple{2, Float64}[]
        for i in lo:hi
            here = pts[i]
            if i > lo && inside(here) != inside(pts[i - 1])
                push!(run, _box_crossing(inside, pts[i - 1], here))
                if inside(here)
                    _stroke_points!(ctx, p, run, c, lw, pattern)
                    run = NTuple{2, Float64}[]
                end
            end
            inside(here) || push!(run, here)
        end
        length(run) > 1 && _stroke_points!(ctx, p, run, c, lw, pattern)
        _draw_text_at!(
            ctx, l.texts[k], at.x, at.y, l.fontsize, 0.5, 0.5, at.angle, l.colors[k], l.font,
        )
    end
    return nothing
end

"Where the segment from `a` to `b` crosses the border of the box, by bisection."
function _box_crossing(inside, a::NTuple{2, Float64}, b::NTuple{2, Float64})
    start = inside(a)
    lo, hi = 0.0, 1.0
    for _ in 1:20
        m = 0.5 * (lo + hi)
        q = (a[1] + m * (b[1] - a[1]), a[2] + m * (b[2] - a[2]))
        inside(q) == start ? (lo = m) : (hi = m)
    end
    return (a[1] + hi * (b[1] - a[1]), a[2] + hi * (b[2] - a[2]))
end

struct LabelAnchor
    x::Float64
    y::Float64
    angle::Float64
    length::Float64
end

"""
Where the label of a line sits (Makie `label_anchor`). On an open line `pos` runs from the left end
(-1) to the right end (1). On a loop it is an angle: 0 is the top, and it goes clockwise to -1 = 1
at the bottom.
"""
function _label_anchor(
    pts::Vector{NTuple{2, Float64}}, lo::Int64, hi::Int64, pos::Float64, width::Float64,
)::LabelAnchor
    total = 0.0
    for i in lo:(hi - 1)
        total += hypot(pts[i + 1][1] - pts[i][1], pts[i + 1][2] - pts[i][2])
    end
    loop = hi > lo + 1 && pts[lo] == pts[hi]
    j, f = lo, 0.0
    if loop
        # Topmost crossing of the vertical through the area centroid.
        area = cx = cy = 0.0
        ox, oy = pts[lo]
        for i in lo:(hi - 1)
            x1, y1, x2, y2 = pts[i][1] - ox, pts[i][2] - oy, pts[i + 1][1] - ox, pts[i + 1][2] - oy
            w = x1 * y2 - x2 * y1
            area += w
            cx += (x1 + x2) * w
            cy += (y1 + y2) * w
        end
        cx = area == 0.0 ? ox : ox + cx / (3.0 * area)
        cy = area == 0.0 ? oy : oy + cy / (3.0 * area)
        top = Inf
        for i in lo:(hi - 1)
            a, b = pts[i], pts[i + 1]
            min(a[1], b[1]) <= cx < max(a[1], b[1]) || continue
            g = (cx - a[1]) / (b[1] - a[1])
            y = a[2] + g * (b[2] - a[2])
            y < top && ((top, j, f) = (y, i, g))
        end
        turn = mod(pos, 2.0) / 2.0
        turn > 0.0 && ((j, f) = _around_loop(pts, lo, hi, (cx, cy), j, f, area > 0.0, turn))
    else
        room = max(total - width, 0.0)
        left = 0.5 * (total - room) + 0.5 * (1.0 + pos) * room
        (pts[hi][1], -pts[hi][2]) < (pts[lo][1], -pts[lo][2]) && (left = total - left)
        for i in lo:(hi - 1)
            d = hypot(pts[i + 1][1] - pts[i][1], pts[i + 1][2] - pts[i][2])
            if d >= left && d > 0.0
                j, f = i, left / d
                break
            end
            left -= d
        end
    end
    j < hi || return LabelAnchor(pts[lo][1], pts[lo][2], 0.0, total)
    a, b = pts[j], pts[j + 1]
    dx, dy = b[1] - a[1], b[2] - a[2]
    dx < 0.0 && ((dx, dy) = (-dx, -dy))
    return LabelAnchor(a[1] + f * (b[1] - a[1]), a[2] + f * (b[2] - a[2]), atan(-dy, dx), total)
end

"Segment and fraction after the share `turn` of the angle that a loop sweeps around `c`, clockwise from `(j, f)`."
function _around_loop(
    pts::Vector{NTuple{2, Float64}}, lo::Int64, hi::Int64, c::NTuple{2, Float64}, j::Int64, f::Float64,
    forward::Bool, turn::Float64,
)::Tuple{Int64, Float64}
    n = hi - lo
    at(i::Int64, g::Float64) = (
        pts[i][1] + g * (pts[i + 1][1] - pts[i][1]) - c[1], pts[i][2] + g * (pts[i + 1][2] - pts[i][2]) - c[2],
    )
    swept(u, v) = abs(atan(u[1] * v[2] - u[2] * v[1], u[1] * v[1] + u[2] * v[2]))
    # Piece k of the walk: segment, and the fractions it starts and ends at.
    function piece(k::Int64)
        i = lo + mod(j - lo + (forward ? k : -k), n)
        g0 = k == 0 ? f : forward ? 0.0 : 1.0
        g1 = k == n ? f : forward ? 1.0 : 0.0
        return (i, g0, g1)
    end
    total = 0.0
    for k in 0:n
        i, g0, g1 = piece(k)
        total += swept(at(i, g0), at(i, g1))
    end
    left = turn * total
    for k in 0:n
        i, g0, g1 = piece(k)
        u, v = at(i, g0), at(i, g1)
        s = swept(u, v)
        if s > 0.0 && s >= left # where the ray that is turned by the rest crosses the segment
            d = (v[1] - u[1], v[2] - u[2])
            a = atan(u[2], u[1]) + sign(u[1] * d[2] - u[2] * d[1]) * left
            ray = (cos(a), sin(a))
            h = -(u[1] * ray[2] - u[2] * ray[1]) / (d[1] * ray[2] - d[2] * ray[1])
            return (i, g0 + clamp(h, 0.0, 1.0) * (g1 - g0))
        end
        left -= s
    end
    return (j, f)
end
