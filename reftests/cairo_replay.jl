# Replays recorded canvas commands on a Cairo surface with Makie's own fonts, so a
# WasmMakie figure can be compared pixel by pixel with CairoMakie without a browser.

using CairoMakie
const MK = CairoMakie.Makie
const CR = CairoMakie.Cairo

mutable struct Paint
    fill::Any
    stroke::Any
    align::Int
    baseline::Int
    size::Float64
    font::Any
end

const FACES = Dict{NTuple{3, Int}, Any}()
face(fam, weight, italic) = get!(FACES, (fam, weight, italic)) do
    bold = weight >= 600
    name = if fam == 1
        "DejaVu Sans"
    elseif fam == 2
        "DejaVu Sans Mono"
    elseif fam == 3
        joinpath(dirname(dirname(pathof(MK.MathTeXEngine))), "assets", "fonts", "NewComputerModern",
            bold ? "NewCM10-Bold" * (italic != 0 ? "Italic.otf" : ".otf") : italic != 0 ? "NewCM10-Italic.otf" : "NewCMMath-Regular.otf")
    else
        "TeX Gyre Heros Makie" * (bold && italic != 0 ? " Bold Italic" : bold ? " Bold" : italic != 0 ? " Italic" : "")
    end
    MK.to_font(name)
end

# Cairo.jl's own `stroke` drops the current scale, which would thin every line.
cairo_stroke(cr) = ccall((:cairo_stroke_preserve, CR.libcairo), Cvoid, (Ptr{Cvoid},), cr.ptr)
fill_rule(cr, k) = ccall((:cairo_set_fill_rule, CR.libcairo), Cvoid, (Ptr{Cvoid}, Cint), cr.ptr, k)
setpaint(cr, c::NTuple{4, Float64}) = CR.set_source_rgba(cr, c...)
setpaint(cr, p) = CR.set_source(cr, p)

"Render `commands` to a `w × h` figure at `px` pixels per unit; returns a color matrix."
function replay(commands, w, h; px = 2)
    pw, ph = round(Int, w * px), round(Int, h * px)
    surface = CR.CairoARGBSurface(pw, ph)
    cr = CR.CairoContext(surface)
    CR.scale(cr, px, px)
    CR.set_antialias(cr, 6)
    p = Paint((0.0, 0.0, 0.0, 1.0), (0.0, 0.0, 0.0, 1.0), 0, 0, 10.0, nothing)
    stack = Paint[]
    grads = Any[]
    dash, offset = Float64[], 0.0
    buf = Vector{NTuple{4, Int}}()
    iw = ih = 0
    smooth = true
    setdash() = CR.set_dash(cr, dash, offset)
    for c in commands
        f, i, s = c.fargs, c.iargs, c.sargs
        op = c.op
        if op === :begin_path; CR.new_path(cr)
        elseif op === :close_path; CR.close_path(cr)
        elseif op === :begin_frame || op === :pixel_scale
        elseif op === :move_to; CR.move_to(cr, f[1], f[2])
        elseif op === :line_to; CR.line_to(cr, f[1], f[2])
        elseif op === :bezier_curve_to; CR.curve_to(cr, f...)
        elseif op === :arc
            (i[1] != 0 ? CR.arc_negative : CR.arc)(cr, f...)
        elseif op === :rect; CR.rectangle(cr, f...)
        elseif op === :fill_nonzero || op === :fill_evenodd
            setpaint(cr, p.fill)
            fill_rule(cr, op === :fill_evenodd ? 1 : 0)
            CR.fill_preserve(cr)
            fill_rule(cr, 0)
        elseif op === :stroke; setpaint(cr, p.stroke); cairo_stroke(cr)
        elseif op === :fill_rect
            CR.new_path(cr); CR.rectangle(cr, f...); setpaint(cr, p.fill); CR.fill(cr)
        elseif op === :clip_nonzero; CR.clip_preserve(cr)
        elseif op === :set_fill_rgba; p.fill = (f[1] / 255, f[2] / 255, f[3] / 255, f[4])
        elseif op === :set_stroke_rgba; p.stroke = (f[1] / 255, f[2] / 255, f[3] / 255, f[4])
        elseif op === :set_line_width; CR.set_line_width(cr, f[1])
        elseif op === :set_line_cap; CR.set_line_cap(cr, i[1])
        elseif op === :set_line_join; CR.set_line_join(cr, i[1])
        elseif op === :set_miter_limit; ccall((:cairo_set_miter_limit, CR.libcairo), Cvoid, (Ptr{Cvoid}, Float64), cr.ptr, f[1])
        elseif op === :set_line_dash4; dash = f[1:i[1]]; setdash()
        elseif op === :dash_buf_clear; dash = Float64[]
        elseif op === :dash_buf_push; push!(dash, f[1])
        elseif op === :set_line_dash_buf; setdash()
        elseif op === :set_line_dash_offset; offset = f[1]; setdash()
        elseif op === :save; CR.save(cr); push!(stack, deepcopy_paint(p))
        elseif op === :restore; CR.restore(cr); p = pop!(stack)
        elseif op === :translate; CR.translate(cr, f...)
        elseif op === :scale_xy; CR.scale(cr, f...)
        elseif op === :transform; CairoMakie.cairo_transform(cr, CR.CairoMatrix(f...))
        elseif op === :rotate; CR.rotate(cr, f[1])
        elseif op === :gradient_linear_new; push!(grads, CR.CairoPattern(ccall((:cairo_pattern_create_linear, CR.libcairo), Ptr{Cvoid}, (Float64, Float64, Float64, Float64), f[1], f[2], f[3], f[4])))
        elseif op === :gradient_add_stop
            CR.pattern_add_color_stop_rgba(grads[i[1] + 1], f[1], f[2] / 255, f[3] / 255, f[4] / 255, f[5])
        elseif op === :set_stroke_gradient; p.stroke = grads[i[1] + 1]
        elseif op === :set_fill_gradient; p.fill = grads[i[1] + 1]
        elseif op === :gradient_clear_all; grads = Any[]
        elseif op === :set_font; p.font = face(i[1], i[2], i[3]); p.size = f[1]
        elseif op === :set_text_align; p.align = i[1]
        elseif op === :fill_text_str; draw_text(cr, p, s[1], f[1], f[2])
        elseif op === :stroke_text_str; draw_text(cr, p, s[1], f[1], f[2]; outline = true)
        elseif op === :set_text_baseline; p.baseline = i[1]
        elseif op === :img_buf_new; iw, ih = i; empty!(buf)
        elseif op === :img_buf_push_rgba; push!(buf, Tuple(i))
        elseif op === :set_image_smoothing; smooth = i[1] != 0
        elseif op === :draw_image_buf || op === :put_image_buf
            pix(k) = (a = buf[k]; q = a[4] / 255; r(v) = round(UInt32, v * q);
                UInt32(a[4]) << 24 | r(a[1]) << 16 | r(a[2]) << 8 | r(a[3]))
            data = [pix(x + (y - 1) * iw) for x in 1:iw, y in 1:ih]
            img = CR.CairoImageSurface(data, CR.FORMAT_ARGB32; flipxy = false)
            CR.save(cr)
            CR.translate(cr, f[1], f[2])
            length(f) > 2 && CR.scale(cr, f[3] / iw, f[4] / ih)
            CR.set_source_surface(cr, img, 0, 0)
            pat = CR.get_source(cr)
            CR.pattern_set_filter(pat, smooth ? CR.FILTER_BILINEAR : CR.FILTER_NEAREST)
            CR.paint(cr)
            CR.restore(cr)
        else
            error("cairo_replay: op $op not handled")
        end
    end
    CR.flush(surface)
    data = ccall((:cairo_image_surface_get_data, CR.libcairo), Ptr{UInt32}, (Ptr{Cvoid},), surface.ptr)
    pixels = copy(unsafe_wrap(Array, data, (pw, ph))) # ARGB32 rows have no padding
    return permutedims([
        (v = pixels[x, y]; MK.RGBf((v >> 16 & 0xff) / 255, (v >> 8 & 0xff) / 255, (v & 0xff) / 255))
            for x in axes(pixels, 1), y in axes(pixels, 2)
    ])
end
deepcopy_paint(p) = Paint(p.fill, p.stroke, p.align, p.baseline, p.size, p.font)

"Glyph by glyph like Makie: advances without kerning."
function draw_text(cr, p::Paint, s, x, y; outline = false)
    FT = MK.FreeTypeAbstraction
    adv = [FT.hadvance(FT.get_extent(p.font, ch)) * p.size for ch in s]
    x -= p.align / 2 * sum(adv; init = 0.0)
    asc, desc = FT.ascender(p.font) * p.size, -FT.descender(p.font) * p.size
    y += (0.0, asc, 0.5 * (asc - desc), -desc)[p.baseline + 1]
    CR.save(cr)
    CR.new_path(cr)
    old = CairoMakie.set_ft_font(cr, p.font)
    CR.set_font_size(cr, p.size)
    setpaint(cr, p.fill)
    for (k, ch) in enumerate(s)
        id = FT.glyph_index(p.font, ch)
        outline ? CairoMakie.glyph_path(cr, id, x, y) : CairoMakie.show_glyph(cr, id, x, y)
        x += adv[k]
    end
    outline && (setpaint(cr, p.stroke); cairo_stroke(cr))
    CairoMakie.cairo_font_face_destroy(old)
    CR.new_path(cr)
    CR.restore(cr)
    return nothing
end

"Share of pixels that differ visibly, and the image difference."
function image_difference(a, b; tol = 0.12)
    size(a) == size(b) || return (1.0, nothing)
    d = [max(abs(x.r - y.r), abs(x.g - y.g), abs(x.b - y.b)) for (x, y) in zip(a, b)]
    return (count(>(tol), d) / length(d), d)
end
