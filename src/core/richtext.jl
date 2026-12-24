# Rich text: `rich`, `superscript`, `subscript`, `subsup`, `left_subsup`.
# Layout rules from Makie v0.24.17 src/basic_recipes/text.jl (MIT, see VENDORED.md).
#
# A `RichText` is a flat list of spans. Everything that shows text keeps an ordinary
# `String`; a rich one starts with `RICH_MARK` and carries each span's style in a few
# private-use characters, so titles, labels, ticks and legends all accept rich text.

const RICH_MARK = '\x02'
const SPAN_MARK = '\x1e'
const SPAN_TEXT = Int64(0)
const SPAN_GROUP = Int64(1) # start of two texts at one position
const SPAN_SECOND = Int64(2) # start of the second one
const SPAN_END = Int64(3)
const SPAN_END_RIGHT = Int64(4) # end, with both texts aligned on the right
const SPAN_REST = Int64(5) # text continued on a new line
const SPAN_RULE = Int64(6) # line of width `size`, drawn from the pen position
const SPAN_GLYPH = Int64(7) # text that leaves the pen where it is
const SPAN_OUTLINE = Int64(9) # like that, but the text is the outline of a glyph (latex.jl)
const SPAN_EXTENT = Int64(8) # no text; its height counts for the height of the line

"A length `rel * parent size + px`."
struct RelLength
    rel::Float64
    px::Float64
end
_inside(a::RelLength, parent::RelLength) =
    RelLength(a.rel * parent.rel, a.rel * parent.px + a.px)
_plus(a::RelLength, b::RelLength) = RelLength(a.rel + b.rel, a.px + b.px)
_pixels(a::RelLength, size::Float64)::Float64 = a.rel * size + a.px

struct RichSpan
    kind::Int64
    text::String
    size::RelLength
    dx::RelLength # moves the pen before the span
    dy::RelLength # up
    family::Int64 # -2 = as around it, -1 = the theme's
    face::Int64 # -1 = as around it, else 1 for bold plus 2 for italic
    color::NTuple{4, Float64} # NaN = as around it
end
const _NO_LENGTH = RelLength(0.0, 0.0)
const _SAME_SIZE = RelLength(1.0, 0.0)
const _NO_COLOR = (NaN, NaN, NaN, NaN)

struct RichText
    spans::Vector{RichSpan}
end
"Anything shown as text."
const _AnyText = Union{AbstractString, RichText}
_span(kind::Int64, text::String = "") =
    RichSpan(kind, text, _SAME_SIZE, _NO_LENGTH, _NO_LENGTH, Int64(-2), Int64(-1), _NO_COLOR)

_spans(s::AbstractString)::Vector{RichSpan} = RichSpan[_span(SPAN_TEXT, String(s))]
_spans(r::RichText)::Vector{RichSpan} = r.spans
_spans(x)::Vector{RichSpan} = RichSpan[_span(SPAN_TEXT, string(x))]

# `N` makes Julia compile a version for each list of types, which WebAssembly needs.
_all_spans(parts::Vararg{Any, N}) where {N} = _add_spans!(RichSpan[], parts)
_add_spans!(out::Vector{RichSpan}, ::Tuple{}) = out
function _add_spans!(out::Vector{RichSpan}, parts::Tuple)
    for s in _spans(first(parts))
        push!(out, s)
    end
    return _add_spans!(out, Base.tail(parts))
end

_rel_size(::Nothing, scale::Float64) = RelLength(scale, 0.0)
_rel_size(v::Real, scale::Float64) = RelLength(0.0, Float64(v))
_span_color(::Nothing) = _NO_COLOR
_span_color(c)::NTuple{4, Float64} = _color(c)
_span_font(::Nothing) = (Int64(-2), Int64(-1))
function _span_font(f)
    s = attr_convert(Val{:Font}(), f)
    return (s.family, Int64(s.weight >= 600 ? 1 : 0) + 2 * s.italic)
end

"Put `spans` inside a node of the given size, raised by `lift` parent sizes."
function _node(
    spans::Vector{RichSpan}, scale::Float64, lift::Float64; color = nothing, font = nothing,
    fontsize = nothing, offset = (0.0, 0.0),
)::RichText
    size = _rel_size(fontsize, scale)
    c = _span_color(color)
    fam, face = _span_font(font)
    dx = _inside(RelLength(Float64(offset[1]), 0.0), size)
    dy = _plus(_inside(RelLength(Float64(offset[2]), 0.0), size), RelLength(lift, 0.0))
    out = Vector{RichSpan}(undef, length(spans))
    for (i, s) in enumerate(spans)
        x = _inside(s.dx, size)
        out[i] = RichSpan(
            s.kind, s.text, _inside(s.size, size), i == 1 ? _plus(x, dx) : x,
            _plus(_inside(s.dy, size), dy), s.family == -2 ? fam : s.family,
            s.face == -1 ? face : s.face, isnan(s.color[1]) ? c : s.color,
        )
    end
    return RichText(out)
end

"""
    rich(parts...; color, font, fontsize, offset)

Text whose parts have their own style. Parts are strings or other rich text:
`rich("H", subscript("2"), "O"; color = :blue)`. Works wherever text is shown.
"""
rich(parts::Vararg{Any, N}; kwargs...) where {N} = _node(_all_spans(parts...), 1.0, 0.0; kwargs...)
"Raised, smaller text for use inside [`rich`](@ref)."
superscript(parts::Vararg{Any, N}; kwargs...) where {N} =
    _node(_all_spans(parts...), 0.66, 0.4; kwargs...)
"Lowered, smaller text for use inside [`rich`](@ref)."
subscript(parts::Vararg{Any, N}; kwargs...) where {N} =
    _node(_all_spans(parts...), 0.66, -0.25; kwargs...)
function _subsup(sub, sup, last::Int64; kwargs...)::RichText
    out = RichSpan[_span(SPAN_GROUP)]
    append!(out, _node(_spans(sub), 0.66, -0.25; kwargs...).spans)
    push!(out, _span(SPAN_SECOND))
    append!(out, _node(_spans(sup), 0.66, 0.4; kwargs...).spans)
    push!(out, _span(last))
    return RichText(out)
end
"A subscript and a superscript above each other."
subsup(sub, sup; kwargs...)::RichText = _subsup(sub, sup, SPAN_END; kwargs...)
"Like [`subsup`](@ref), aligned on the right, for use before a symbol."
left_subsup(sub, sup; kwargs...)::RichText = _subsup(sub, sup, SPAN_END_RIGHT; kwargs...)

Base.:*(a::RichText, b::RichText) = rich(a, b)
Base.:*(a::RichText, b::AbstractString) = rich(a, b)
Base.:*(a::AbstractString, b::RichText) = rich(a, b)
function Base.string(r::RichText)
    out = ""
    for s in r.spans
        s.kind == SPAN_OUTLINE || (out *= s.text)
    end
    return out
end
Base.print(io::IO, r::RichText) = print(io, string(r))
Base.show(io::IO, r::RichText) = print(io, "RichText: \"", string(r), "\"")

# ── Encoding in a String ─────────────────────────────────────────────────────
_code_char(v::Float64, scale::Float64)::Char =
    Char(0xF0000 + clamp(Int64(round(v * scale)) + 32768, 0, 65533))
_code_value(c::Char, scale::Float64)::Float64 = Float64(Int64(codepoint(c)) - 0xF0000 - 32768) / scale

_push_chars!(out::Vector{UInt8}, s::String) = (for b in codeunits(s); push!(out, b); end; out)
function _push_span!(out::Vector{UInt8}, s::RichSpan)
    c = isnan(s.color[1]) ? (-1.0, -1.0, -1.0, -1.0) : s.color
    push!(out, UInt8(SPAN_MARK))
    for (v, k) in (
            (Float64(s.kind), 1.0), (s.size.rel, 4096.0), (s.size.px, 32.0), (s.dx.rel, 4096.0),
            (s.dx.px, 32.0), (s.dy.rel, 4096.0), (s.dy.px, 32.0), (Float64(s.family), 1.0),
            (Float64(s.face), 1.0), (c[1], 4096.0), (c[2], 4096.0), (c[3], 4096.0), (c[4], 4096.0),
        )
        u = UInt32(codepoint(_code_char(v, k)))
        push!(out, UInt8(0xF0 | (u >> 18)))
        push!(out, UInt8(0x80 | ((u >> 12) & 0x3F)))
        push!(out, UInt8(0x80 | ((u >> 6) & 0x3F)))
        push!(out, UInt8(0x80 | (u & 0x3F)))
    end
    return _push_chars!(out, s.text)
end

"The string that text plots, labels and ticks store for any kind of text."
_text_string(s::AbstractString)::String = String(s)
_text_string(::Nothing)::String = ""
_text_string(s)::String = string(s)
function _text_string(r::RichText)::String
    out = UInt8[UInt8(RICH_MARK)]
    for s in r.spans
        _push_span!(out, s)
    end
    return String(out)
end

@inline _is_rich(s::String)::Bool = ncodeunits(s) > 0 && codeunit(s, 1) == UInt8(RICH_MARK)

function _decode_spans(s::String)::Vector{RichSpan}
    out = RichSpan[]
    v = zeros(13)
    n = 13
    buf = UInt8[]
    started = false
    finish() = RichSpan(
        Int64(v[1]), String(copy(buf)), RelLength(v[2] / 4096.0, v[3] / 32.0),
        RelLength(v[4] / 4096.0, v[5] / 32.0), RelLength(v[6] / 4096.0, v[7] / 32.0),
        Int64(v[8]), Int64(v[9]),
        v[10] < 0.0 ? _NO_COLOR : (v[10] / 4096.0, v[11] / 4096.0, v[12] / 4096.0, v[13] / 4096.0),
    )
    cu = codeunits(s)
    i = 2
    while i <= length(cu)
        b = cu[i]
        if b == UInt8(SPAN_MARK)
            started && push!(out, finish())
            started = true
            empty!(buf)
            for k in 1:n
                j = i + 4 * (k - 1)
                u = (UInt32(cu[j + 1] & 0x07) << 18) | (UInt32(cu[j + 2] & 0x3F) << 12) |
                    (UInt32(cu[j + 3] & 0x3F) << 6) | UInt32(cu[j + 4] & 0x3F)
                v[k] = Float64(Int64(u) - 0xF0000 - 32768)
            end
            i += 4 * n + 1
        else
            push!(buf, b)
            i += 1
        end
    end
    started && push!(out, finish())
    return out
end

"Lines of rich text; a span that crosses a line break continues on the next line."
function _split_rich_lines(s::String)::Vector{String}
    out = String[]
    line = UInt8[UInt8(RICH_MARK)]
    for sp in _decode_spans(s)
        parts = _split_plain_lines(sp.text)
        for (k, part) in enumerate(parts)
            if k > 1
                push!(out, String(line))
                line = UInt8[UInt8(RICH_MARK)]
            end
            kind = k > 1 ? SPAN_REST : sp.kind
            _push_span!(line, RichSpan(kind, part, sp.size, sp.dx, sp.dy, sp.family, sp.face, sp.color))
        end
    end
    push!(out, String(line))
    return out
end

# ── Layout of one line ───────────────────────────────────────────────────────
struct PlacedSpan
    span::RichSpan
    x::Float64
    y::Float64 # up from the baseline
    size::Float64
    font::FontSpec
end
"`font` is the resolved font around the text, whose family `:bold` and others keep."
function _span_fontspec(s::RichSpan, font::FontSpec)::FontSpec
    fam = s.family < 0 ? font.family : s.family
    s.face == -1 && return FontSpec(fam, font.weight, font.italic)
    return FontSpec(fam, s.face % 2 == 1 ? Int64(700) : Int64(400), s.face >= 2 ? Int64(1) : Int64(0))
end

"Positions of the spans of one line, and the line's width."
function _layout_rich(s::String, size::Float64, font::FontSpec)
    out = PlacedSpan[]
    x = 0.0
    group_x = first_end = 0.0
    group_at = second_at = 1
    for sp in _decode_spans(s)
        sp.kind == SPAN_REST || (x += _pixels(sp.dx, size))
        if sp.kind == SPAN_GROUP
            group_x = x
            group_at = length(out) + 1
        elseif sp.kind == SPAN_SECOND
            first_end = x
            x = group_x
            second_at = length(out) + 1
        elseif sp.kind == SPAN_END || sp.kind == SPAN_END_RIGHT
            if sp.kind == SPAN_END_RIGHT
                shorter = first_end < x ? (group_at:(second_at - 1)) : (second_at:length(out))
                for i in shorter
                    p = out[i]
                    out[i] = PlacedSpan(p.span, p.x + abs(x - first_end), p.y, p.size, p.font)
                end
            end
            x = max(x, first_end)
        else
            px = _pixels(sp.size, size)
            f = _span_fontspec(sp, font)
            push!(out, PlacedSpan(sp, x, _pixels(sp.dy, size), px, f))
            sp.kind <= SPAN_REST && (x += _string_advance_width(sp.text, px, f))
        end
    end
    return out, x
end

"Width of the box around a line of rich text. A fraction bar can stick out of the text itself."
function _rich_width(s::String, size::Float64, font::FontSpec)::Float64
    placed, w = _layout_rich(s, size, font)
    left = 0.0
    for p in placed
        p.span.kind == SPAN_RULE || continue
        h = 0.5 * TEX_THICKNESS * size
        left, w = min(left, p.x - h), max(w, p.x + p.size + h)
    end
    return w - left
end
"Whether the text is LaTeX, which Makie puts with its lower edge on a `:baseline` position."
function _sits_on_edge(s::String)::Bool
    _is_rich(s) || return false
    for sp in _decode_spans(s)
        sp.kind == SPAN_EXTENT && return true
    end
    return false
end

"Distance from the baseline to the top and bottom of a line of text, both positive."
function _line_extent(s::String, size::Float64, font::FontSpec)::NTuple{2, Float64}
    a, d = _font_extent(font)
    _is_rich(s) || return (a * size, d * size)
    top = bottom = -Inf
    for p in _layout_rich(s, size, font)[1]
        if p.span.kind == SPAN_EXTENT
            top, bottom = max(top, p.y), max(bottom, -p.y)
        end
        (isempty(p.span.text) || p.span.kind > SPAN_REST) && continue
        a, d = _font_extent(p.font)
        top = max(top, p.y + a * p.size)
        bottom = max(bottom, d * p.size - p.y)
    end
    return isfinite(top) ? (top, bottom) : (0.0, 0.0)
end

"Distance between lines: Makie sets rich text at 20 px whatever its size."
_line_pitch(s::String, size::Float64, font::FontSpec)::Float64 = _is_rich(s) ? 20.0 : _font_height(font) * size

function _draw_rich_line!(
    ctx, s::String, x::Float64, y::Float64, size::Float64, halign::Int64, valign::Int64,
    color::NTuple{4, Float64}, font::FontSpec,
)
    placed, w = _layout_rich(s, size, font)
    x -= 0.5 * Float64(halign) * w
    if valign != 0
        a, d = _line_extent(s, size, font)
        y += valign == 1 ? a : valign == 2 ? 0.5 * (a - d) : -d
    end
    for p in placed
        c = isnan(p.span.color[1]) ? color : p.span.color
        if p.span.kind == SPAN_RULE
            h = TEX_THICKNESS * size
            fill_rect_rgba!(ctx, x + p.x, y - p.y - 0.5 * h, p.size, h, c)
        elseif p.span.kind == SPAN_OUTLINE
            _fill_outline!(ctx, p.span.text, x + p.x, y - p.y, p.size / 1000.0, c)
        elseif !isempty(p.span.text)
            _text!(
                ctx, p.span.text, x + p.x, y - p.y, p.size, Int64(0), Int64(0), c, p.font.weight,
                p.font.family, p.font.italic,
            )
        end
    end
    return nothing
end

export rich, superscript, subscript, subsup, left_subsup, RichText
