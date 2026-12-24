# Drawing of Colorbar, Label and Box — ports of Makie v0.24.17
# src/makielayout/blocks/{colorbar,label,box}.jl. License: MIT (see VENDORED.md).

# ── Colorbar ─────────────────────────────────────────────────────────────────
function _colorbar_style(cb::Colorbar)::LineAxisStyle
    a = getfield(cb, :attrs)
    fonts = getfield(cb, :fonts)
    return LineAxisStyle(
        !a.vertical, a.flipaxis, false, a.scale,
        a.label, a.labelvisible, a.labelsize, a.labelcolor, _resolve_font(fonts, a.labelfont),
        a.labelpadding, a.labelrotation, a.flip_vertical_label,
        a.ticks, a.tickformat, a.ticksvisible, a.ticksize, a.tickwidth, a.tickalign,
        a.tickcolor, false,
        a.ticklabelsvisible, a.ticklabelsize, a.ticklabelcolor,
        _resolve_font(fonts, a.ticklabelfont), a.ticklabelpad, a.ticklabelspace,
        a.ticklabelrotation, a.ticklabelalign,
        a.minorticks, false, a.minorticksvisible, a.minorticksize, a.minortickwidth,
        a.minortickalign, a.minortickcolor,
        false, a.spinewidth, (0.0, 0.0, 0.0, 0.0), (false, false),
    )
end

function _colorbar_protrusions(cb::Colorbar)::Protrusions
    p = _measure_line_axis(_colorbar_style(cb), cb.lo, cb.hi).protrusion
    if cb.vertical
        return cb.flipaxis ? Protrusions(0.0, p, 0.0, 0.0) : Protrusions(p, 0.0, 0.0, 0.0)
    end
    return cb.flipaxis ? Protrusions(0.0, 0.0, p, 0.0) : Protrusions(0.0, 0.0, 0.0, p)
end

"The bar without the clip triangles at its ends."
function _colorbar_bar(cb::Colorbar, r::Rect2)::Rect2
    tri = cb.vertical ? r.w : r.h # the triangles are a little lower than this, as in Makie
    lo = cb.has_lowclip ? tri : 0.0
    hi = cb.has_highclip ? tri : 0.0
    cb.vertical && return Rect2(r.x, r.y + hi, r.w, r.h - lo - hi)
    return Rect2(r.x + lo, r.y, r.w - lo - hi, r.h)
end

function _fill_triangle!(ctx, a::NTuple{2, Float64}, b::NTuple{2, Float64}, c::NTuple{2, Float64}, col::RGBA4)
    col[4] > 0.0 || return nothing
    set_fill_rgba(ctx, 255.0 * col[1], 255.0 * col[2], 255.0 * col[3], col[4])
    begin_path(ctx)
    move_to(ctx, a[1], a[2])
    line_to(ctx, b[1], b[2])
    line_to(ctx, c[1], c[2])
    close_path(ctx)
    fill_nonzero(ctx)
    return nothing
end

function _draw_gradient!(ctx, cb::Colorbar, bar::Rect2)
    vertical = cb.vertical
    n = max(Int64(1), cb.nsteps - Int64(1)) # one pixel between two steps
    pixels = Vector{RGBA4}(undef, n)
    for j in 1:n
        t = (Float64(j) - 0.5) / Float64(n)
        pixels[j] = sample_colormap(cb.colormap, vertical ? 1.0 - t : t)
    end
    ni, nj = vertical ? (Int64(1), n) : (n, Int64(1))
    draw_image_scaled!(ctx, pixels, ni, nj, bar.x, bar.y, bar.w, bar.h, true)
    return nothing
end

function _draw_bands!(ctx, cb::Colorbar, bar::Rect2)
    e = cb.bands.edges
    for (k, c) in enumerate(cb.bands.colors)
        a, b = (e[k] - e[1]) / (e[end] - e[1]), (e[k + 1] - e[1]) / (e[end] - e[1])
        set_fill_rgba(ctx, 255.0 * c[1], 255.0 * c[2], 255.0 * c[3], c[4])
        if cb.vertical
            fill_rect(ctx, bar.x, bar.y + (1.0 - b) * bar.h, bar.w, (b - a) * bar.h)
        else
            fill_rect(ctx, bar.x + a * bar.w, bar.y, (b - a) * bar.w, bar.h)
        end
    end
    return nothing
end

function draw_colorbar!(ctx, cb::Colorbar, rect::Rect2)
    bar = _colorbar_bar(cb, _round_rect(rect))
    vertical = cb.vertical
    isempty(cb.bands.colors) ? _draw_gradient!(ctx, cb, bar) : _draw_bands!(ctx, cb, bar)

    # Corners in drawing order: from the low end's right / bottom side around.
    x1, x2, y1, y2 = bar.x, bar.x + bar.w, bar.y, bar.y + bar.h
    tri = (vertical ? bar.w : bar.h) * sin(pi / 3)
    lowtip = vertical ? (0.5 * (x1 + x2), y2 + tri) : (x1 - tri, 0.5 * (y1 + y2))
    hightip = vertical ? (0.5 * (x1 + x2), y1 - tri) : (x2 + tri, 0.5 * (y1 + y2))
    low1 = vertical ? (x2, y2) : (x1, y2)
    high1 = vertical ? (x2, y1) : (x2, y2)
    high2 = vertical ? (x1, y1) : (x2, y1)
    low2 = (vertical ? (x1, y2) : (x1, y1))
    cb.has_highclip && _fill_triangle!(ctx, high1, high2, hightip, cb.highclip)
    cb.has_lowclip && _fill_triangle!(ctx, low1, low2, lowtip, cb.lowclip)

    if cb.spinewidth > 0.0 && cb.topspinecolor[4] > 0.0
        _set_stroke!(ctx, cb.topspinecolor, cb.spinewidth)
        set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
        begin_path(ctx)
        move_to(ctx, low1[1], low1[2])
        line_to(ctx, high1[1], high1[2])
        cb.has_highclip && line_to(ctx, hightip[1], hightip[2])
        line_to(ctx, high2[1], high2[2])
        line_to(ctx, low2[1], low2[2])
        cb.has_lowclip && line_to(ctx, lowtip[1], lowtip[2])
        close_path(ctx)
        stroke(ctx)
    end

    st = _colorbar_style(cb)
    t = _measure_line_axis(st, cb.lo, cb.hi)
    slo, shi = _apply_scale(st.scale, cb.lo), _apply_scale(st.scale, cb.hi)
    _draw_line_axis!(ctx, st, t, bar, slo, shi)
    return nothing
end

# ── Text blocks (Label, legend titles and entries) ───────────────────────────
"Break `s` into lines no wider than `width`, at spaces (Makie's `word_wrap`)."
function _wrap_text(s::String, size::Float64, font::FontSpec, width::Float64)::String
    _is_rich(s) && return s
    space = _string_advance_width(" ", size, font)
    out = UInt8[]
    parts = _split_lines(s)
    for (k, line) in enumerate(parts)
        k > 1 && push!(out, UInt8('\n'))
        used = 0.0
        word = UInt8[]
        cu = codeunits(line)
        for i in 1:(length(cu) + 1)
            if i <= length(cu) && cu[i] != UInt8(' ')
                push!(word, cu[i])
                continue
            end
            w = _string_advance_width(String(copy(word)), size, font)
            # Makie also counts the space or line break after the word
            tail = k == length(parts) && i > length(cu) ? 0.0 : space
            if used > 0.0 && used + space + w + tail > width
                push!(out, UInt8('\n'))
                used = w
            else
                used > 0.0 && push!(out, UInt8(' '))
                used += (used > 0.0 ? space : 0.0) + w
            end
            append!(out, word)
            empty!(word)
        end
    end
    return String(out)
end

"""
Draw text centered on (`cx`, `cy`): lines are justified inside their common box,
which is then rotated about its center.
"""
function _draw_text_block!(
    ctx,
    s::String,
    cx::Float64,
    cy::Float64,
    size::Float64,
    font::FontSpec,
    justification::Float64,
    lineheight::Float64,
    rot::Float64,
    color::RGBA4,
)
    w, h = _text_box(s, size, font, lineheight)
    lines = _split_lines(s)
    asc = _line_extent(lines[1], size, font)[1]
    pitch = _line_pitch(s, size, font) * (_is_rich(s) ? 1.0 : lineheight)
    turned = rot != 0.0
    if turned
        save(ctx)
        translate(ctx, cx, cy)
        rotate(ctx, -rot)
    end
    ox, oy = turned ? (0.0, 0.0) : (cx, cy)
    y = oy - 0.5 * h + asc
    just = length(lines) == 1 ? 0.5 : justification
    for line in lines
        x = ox + (just - 0.5) * w
        _draw_line_at!(ctx, line, x, y, size, just, color, font)
        y += pitch
    end
    turned && restore(ctx)
    return nothing
end

"One line on its baseline; `ha` is the fraction of its width left of `x`."
function _draw_line_at!(
    ctx, s::String, x::Float64, y::Float64, size::Float64, ha::Float64, color::RGBA4,
    font::FontSpec,
)
    native = ha == 0.0 || ha == 0.5 || ha == 1.0
    dx = native ? 0.0 : -ha * _string_advance_width(s, size, font)
    _text!(
        ctx, s, x + dx, y, size, native ? Int64(round(2.0 * ha)) : Int64(0), Int64(0), color,
        font.weight, font.family, font.italic,
    )
    return nothing
end

# ── Label ────────────────────────────────────────────────────────────────────
"Text as drawn: wrapped to the block's width when `word_wrap` is on."
function _label_text(lb::Label, width::Float64)::String
    (lb.word_wrap && !isnan(width)) || return lb.text
    inner = width - lb.padding[1] - lb.padding[2]
    return _wrap_text(lb.text, lb.fontsize, _resolve_font(getfield(lb, :fonts), lb.font), inner)
end

function _label_autosize(lb::Label, width::Float64)::NTuple{2, Float64}
    font = _resolve_font(getfield(lb, :fonts), lb.font)
    w, h = _text_box(_label_text(lb, width), lb.fontsize, font, lb.lineheight)
    w, h = _rotated_extent(w, h, lb.rotation)
    l, r, b, t = lb.padding
    return (lb.word_wrap ? NaN : w + l + r, h + b + t)
end

function draw_label!(ctx, lb::Label, r::Rect2)
    lb.visible || return nothing
    font = _resolve_font(getfield(lb, :fonts), lb.font)
    s = _label_text(lb, r.w)
    w, h = _text_box(s, lb.fontsize, font, lb.lineheight)
    w, h = _rotated_extent(w, h, lb.rotation)
    lb.word_wrap && (w = r.w - lb.padding[1] - lb.padding[2])
    # The text starts at the block's lower left corner (Makie measures y upwards).
    cx = r.x + lb.padding[1] + 0.5 * w
    cy = r.y + r.h - lb.padding[3] - 0.5 * h
    _draw_text_block!(
        ctx, s, cx, cy, lb.fontsize, font, lb.justification, lb.lineheight, lb.rotation,
        lb.color,
    )
    return nothing
end

# ── Box ──────────────────────────────────────────────────────────────────────
"Rectangle path with one radius per corner: top right, bottom right, bottom left, top left."
function _rounded_rect_path!(ctx, r::Rect2, radii::NTuple{4, Float64})
    begin_path(ctx)
    if radii == (0.0, 0.0, 0.0, 0.0)
        rect(ctx, r.x, r.y, r.w, r.h)
        return nothing
    end
    most = 0.5 * min(r.w, r.h)
    tr, br, bl, tl = min(most, radii[1]), min(most, radii[2]), min(most, radii[3]), min(most, radii[4])
    x2, y2 = r.x + r.w, r.y + r.h
    move_to(ctx, x2, r.y + 0.5 * r.h)
    arc(ctx, x2 - br, y2 - br, br, 0.0, 0.5 * pi, Int64(0))
    arc(ctx, r.x + bl, y2 - bl, bl, 0.5 * pi, 1.0 * pi, Int64(0))
    arc(ctx, r.x + tl, r.y + tl, tl, 1.0 * pi, 1.5 * pi, Int64(0))
    arc(ctx, x2 - tr, r.y + tr, tr, 1.5 * pi, 2.0 * pi, Int64(0))
    close_path(ctx)
    return nothing
end

function draw_box!(ctx, bx::Box, r::Rect2)
    bx.visible || return nothing
    _rounded_rect_path!(ctx, r, bx.cornerradius)
    c = bx.color
    if c[4] > 0.0
        set_fill_rgba(ctx, 255.0 * c[1], 255.0 * c[2], 255.0 * c[3], c[4])
        fill_nonzero(ctx)
    end
    if bx.strokevisible && bx.strokewidth > 0.0 && bx.strokecolor[4] > 0.0
        _set_stroke!(ctx, bx.strokecolor, bx.strokewidth)
        dash = bx.linestyle
        set_line_style!(
            ctx, _linestyle_pattern(dash.code, dash.pattern, bx.strokewidth), Int64(0),
            Int64(0), 10.0,
        )
        stroke(ctx)
        set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
    end
    return nothing
end
