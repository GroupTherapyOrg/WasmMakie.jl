# LaTeX text: `L"\frac{1}{x}"`. Port of MathTeXEngine.jl v0.6.9 (MIT, see VENDORED.md),
# the engine Makie uses, with nodes and boxes kept in flat lists instead of nested types.
#
# The result is ordinary rich text whose glyphs have fixed positions and carry their own
# outline, so no font has to be loaded. A literal without `%$` is laid out when the macro is
# expanded: it adds only the glyphs it uses to a wasm file, and none of this code.

# ── Tables ───────────────────────────────────────────────────────────────────
@inline _digit90(b::UInt8)::Int64 = b == 0x23 ? 0 : b < 0x5c ? Int64(b) - 36 : Int64(b) - 37
function _number90(s::String, i::Int64, n::Int64)::Int64
    v = Int64(0)
    for k in i:(i + n - 1)
        v = 90 * v + _digit90(codeunit(s, k))
    end
    return v
end
function _char_index(c::Char, s::String)::Int64
    i = Int64(0)
    for x in s
        i += 1
        x == c && return i
    end
    return Int64(0)
end
function _char_at(s::String, n::Int64)::Char
    i = Int64(0)
    for x in s
        i += 1
        i == n && return x
    end
    return '?'
end

"Kind letter and character of a command from the table, or `(' ', '?')`."
function _tex_symbol(name::String)::Tuple{Char, Char}
    t = LATEX_COMMANDS
    n, m = ncodeunits(name), ncodeunits(t)
    i = 1 # at the space before an entry; an entry is " name Kxyz "
    while i + n + 6 <= m + 1
        same = codeunit(t, i + n + 1) == 0x20
        k = 1
        while same && k <= n
            same = codeunit(t, i + k) == codeunit(name, k)
            k += 1
        end
        same && return (Char(codeunit(t, i + n + 2)), Char(_number90(t, i + n + 3, 3)))
        i += 2 # names have at least one byte
        while i <= m && codeunit(t, i) != 0x20
            i += 1
        end
        i += 5
    end
    return (' ', '?')
end
function _is_tex_symbol(c::Char)::Bool
    t = LATEX_COMMANDS
    v = Int64(codepoint(c))
    i, m = 1, ncodeunits(t)
    while i < m
        i += 2
        while i <= m && codeunit(t, i) != 0x20
            i += 1
        end
        i + 4 <= m && _number90(t, i + 2, 3) == v && return true
        i += 5
    end
    return _char_index(c, LATEX_OTHER) > 0
end

const GLYPH_HEAD = 16 # bytes of an entry before the outline
"Position of a glyph's entry in a table, or 0."
function _find_glyph(t::String, face::Int64, c::Char)::Int64
    v = Int64(codepoint(c))
    i = Int64(1)
    while i < ncodeunits(t)
        _digit90(codeunit(t, i)) == face && _number90(t, i + 1, 3) == v && return i
        i += GLYPH_HEAD + _number90(t, i + 14, 2)
    end
    return Int64(0)
end
"Advance, left, right, bottom, top of the ink at size 1, and the outline."
function _glyph_entry(t::String, i::Int64)::Tuple{NTuple{5, Float64}, String}
    u(k) = Float64(_number90(t, i + 2 + 2 * k, 2) - 4000) / 1000.0
    n = _number90(t, i + 14, 2)
    return ((u(1), u(2), u(3), u(4), u(5)), String(t[(i + GLYPH_HEAD):(i + GLYPH_HEAD + n - 1)]))
end

"Fill a glyph's outline. The pen is at `x`, `y`; `s` is the font size over 1000."
function _fill_outline!(ctx, t::String, x::Float64, y::Float64, s::Float64, color::NTuple{4, Float64})
    set_fill_rgba(ctx, 255.0 * color[1], 255.0 * color[2], 255.0 * color[3], color[4])
    begin_path(ctx)
    i, n = 1, ncodeunits(t)
    v = zeros(6)
    px = py = Int64(0)
    while i <= n
        run = _digit90(codeunit(t, i))
        i += 1
        kind = run ÷ 22
        for _ in 0:(run % 22)
            for k in 1:(kind == 2 ? 3 : 1)
                for axis in 1:2
                    d = _digit90(codeunit(t, i))
                    if d <= 72
                        d -= 36
                        i += 1
                    elseif d < 89
                        q = 90 * (d - 73) + _digit90(codeunit(t, i + 1))
                        d = isodd(q) ? -(q ÷ 2 + 37) : q ÷ 2 + 37
                        i += 2
                    else
                        d = _number90(t, i + 1, 2) - 4050
                        i += 3
                    end
                    axis == 1 ? (px += d) : (py += d)
                end
                v[2 * k - 1] = x + s * Float64(px)
                v[2 * k] = y - s * Float64(py)
            end
            kind == 0 ? line_to(ctx, v[1], v[2]) : kind == 3 ? move_to(ctx, v[1], v[2]) :
                bezier_curve_to(ctx, v[1], v[2], v[3], v[4], v[5], v[6])
        end
    end
    fill_nonzero(ctx)
    return nothing
end

# ── Parser ───────────────────────────────────────────────────────────────────
const TEX_CHAR = Int64(1)
const TEX_DIGIT = Int64(2)
const TEX_PUNCTUATION = Int64(3)
const TEX_SYMBOL = Int64(4)
const TEX_DELIMITER = Int64(5) # the kinds up to here are single characters
const TEX_SPACE = Int64(6)
const TEX_SPACED = Int64(7)
const TEX_LIMITS = Int64(8)
const TEX_INTEGRAL = Int64(9)
const TEX_ACCENT = Int64(10)
const TEX_FUNCTION = Int64(11)
const TEX_FRAC = Int64(12)
const TEX_SQRT = Int64(13)
const TEX_OVERLINE = Int64(14)
const TEX_FONT = Int64(15)
const TEX_TEXT = Int64(16)
const TEX_GROUP = Int64(17)
const TEX_MATH = Int64(18)
const TEX_LINE = Int64(19)
const TEX_LINES = Int64(20)
const TEX_DELIMITED = Int64(21)
const TEX_DECORATED = Int64(22) # core, below, above
const TEX_SUB = Int64(23)
const TEX_SUPER = Int64(24)
const TEX_PRIMES = Int64(25)
const TEX_FAMILY = Int64(26)

mutable struct TexNode
    kind::Int64
    char::Char
    name::String
    value::Float64
    args::Vector{Int64} # positions in the list of nodes, 0 = none
    need::Int64 # number of arguments an unfinished command waits for, else -1
end
_tex!(t::Vector{TexNode}, kind::Int64, args::Vector{Int64} = Int64[])::Int64 =
    (push!(t, TexNode(kind, ' ', "", 0.0, args, -1)); length(t))
_tex!(t::Vector{TexNode}, kind::Int64, c::Char)::Int64 =
    (push!(t, TexNode(kind, c, "", 0.0, Int64[], -1)); length(t))
_tex_space!(t::Vector{TexNode}, w::Float64)::Int64 =
    (push!(t, TexNode(TEX_SPACE, ' ', "", w, Int64[], -1)); length(t))
_tex_name!(t::Vector{TexNode}, name::String)::Int64 =
    (push!(t, TexNode(TEX_FUNCTION, ' ', name, 0.0, Int64[], -1)); length(t))

@noinline _tex_error(message::String, tex::String) =
    throw(ArgumentError(string("LaTeX: ", message, " in \"", tex, "\"")))

"A character typed directly."
function _tex_char!(t::Vector{TexNode}, c::Char)::Int64
    '0' <= c <= '9' && return _tex!(t, TEX_DIGIT, c)
    c == '~' && return _tex_space!(t, 0.33333)
    (c == ',' || c == ';' || c == '.' || c == '!') && return _tex!(t, TEX_PUNCTUATION, c)
    _char_index(c, LATEX_SPACED) > 0 && return _tex!(t, TEX_SPACED, Int64[_tex!(t, TEX_SYMBOL, c)])
    _char_index(c, LATEX_LIMITS) > 0 && return _tex!(t, TEX_LIMITS, Int64[_tex!(t, TEX_SYMBOL, c), 0, 0])
    _char_index(c, LATEX_INTEGRAL) > 0 && return _tex!(t, TEX_INTEGRAL, Int64[_tex!(t, TEX_SYMBOL, c), 0, 0])
    _char_index(c, LATEX_DELIMITER) > 0 && return _tex!(t, TEX_DELIMITER, c)
    return _tex!(t, _is_tex_symbol(c) ? TEX_SYMBOL : TEX_CHAR, c)
end

_is_limit_function(s::String)::Bool =
    s == "lim" || s == "liminf" || s == "limsup" || s == "inf" || s == "sup" || s == "min" || s == "max"
function _is_function(s::String)::Bool
    names = " arccos csc ker arcsin deg lg Pr arctan det sec arg dim sin cos exp sinh cosh gcd ln cot hom log tan coth tanh "
    return occursin(string(" ", s, " "), names)
end
function _tex_space_width(s::String)::Float64
    (s == "," || s == "thinspace" || s == "/") && return 0.16667
    (s == ">" || s == ":") && return 0.22222
    s == ";" && return 0.27778
    s == " " && return 0.33333
    s == "enspace" && return 0.5
    s == "quad" && return 1.0
    s == "qquad" && return 2.0
    s == "!" && return -0.16667
    return NaN
end
"Which letters `\\mathrm` and others stand for, 0 = not a font."
function _tex_font(s::String)::Int64
    s == "rm" && return 1
    s == "it" && return 2
    s == "bf" && return 3
    s == "bb" && return 4
    (s == "cal" || s == "scr") && return 5
    s == "frak" && return 6
    return 0
end

function _tex_command!(t::Vector{TexNode}, name::String, tex::String)::Int64
    kind = name == "frac" ? TEX_FRAC : name == "sqrt" ? TEX_SQRT : name == "overline" ? TEX_OVERLINE :
        name == "text" ? TEX_TEXT : name == "fontfamily" ? TEX_FAMILY : Int64(0)
    if kind == 0
        for (prefix, k) in (("math", TEX_FONT), ("text", TEX_TEXT))
            startswith(name, prefix) || continue
            f = _tex_font(String(SubString(name, 5)))
            (f == 0 || (k == TEX_TEXT && f > 3)) && continue
            n = _tex!(t, k)
            t[n].value = Float64(f)
            t[n].need = 1
            return n
        end
    else
        n = _tex!(t, kind)
        t[n].value = 1.0
        t[n].need = kind == TEX_FRAC ? 2 : 1
        return n
    end
    _is_limit_function(name) && return _tex!(t, TEX_LIMITS, Int64[_tex_name!(t, name), 0, 0])
    _is_function(name) && return _tex_name!(t, name)
    w = _tex_space_width(name)
    isnan(w) || return _tex_space!(t, w)
    k, c = _tex_symbol(name)
    k == 'S' && return _tex!(t, TEX_SYMBOL, c)
    k == 'P' && return _tex!(t, TEX_SPACED, Int64[_tex!(t, TEX_SYMBOL, c)])
    k == 'U' && return _tex!(t, TEX_LIMITS, Int64[_tex!(t, TEX_SYMBOL, c), 0, 0])
    k == 'I' && return _tex!(t, TEX_INTEGRAL, Int64[_tex!(t, TEX_SYMBOL, c), 0, 0])
    k == 'D' && return _tex!(t, TEX_DELIMITER, c)
    if k == 'A'
        n = _tex!(t, TEX_ACCENT, Int64[_tex!(t, TEX_SYMBOL, c)])
        t[n].need = 2
        return n
    end
    return _tex_error(string("unknown command \\", name), tex)
end

"`\\mathbb` and others replace letters by other characters."
function _tex_letters!(t::Vector{TexNode}, id::Int64, letters::String)
    id == 0 && return nothing
    n = t[id]
    if n.kind <= TEX_DELIMITER
        c = n.char
        k = 'A' <= c <= 'Z' ? Int64(c - 'A') + 1 : 'a' <= c <= 'z' ? Int64(c - 'a') + 27 :
            '0' <= c <= '9' ? Int64(c - '0') + 53 : Int64(0)
        n.kind = TEX_SYMBOL
        k == 0 || (n.char = Char(_number90(letters, 3 * k - 2, 3)))
        return nothing
    end
    for a in n.args
        _tex_letters!(t, a, letters)
    end
    return nothing
end

"Whether a sign after this node joins two things, so that it needs space around it."
function _joins_left(t::Vector{TexNode}, id::Int64)::Bool
    n = t[id]
    n.need >= 0 && return true
    k = n.kind
    (k == TEX_PUNCTUATION || k == TEX_SPACE || k == TEX_FUNCTION || k == TEX_INTEGRAL || k == TEX_LIMITS ||
        k == TEX_SUPER || k == TEX_SUB) && return false
    k == TEX_DELIMITER && return !_opens(n.char)
    if k == TEX_LINE || k == TEX_MATH || k == TEX_GROUP || k == TEX_DELIMITED
        return !isempty(n.args) && _joins_left(t, n.args[end])
    end
    return true
end
_opens(c::Char)::Bool = c == '(' || c == '[' || c == '⟨' || c == '{'

function _push_down!(t::Vector{TexNode}, stack::Vector{Int64}, math::Bool)
    top = pop!(stack)
    if t[top].kind == TEX_GROUP
        if isempty(t[top].args)
            top = _tex_space!(t, 0.0)
        elseif length(t[top].args) == 1
            top = t[top].args[1]
        end
    end
    if math && t[top].kind == TEX_SPACED && !_joins_left(t, stack[end])
        top = t[top].args[1]
    end
    push!(t[stack[end]].args, top)
    k = t[stack[end]].kind
    if k == TEX_SUB || k == TEX_SUPER
        script = pop!(stack)
        t[t[stack[end]].args[end]].args[k == TEX_SUB ? 2 : 3] = t[script].args[1]
    end
    return _finish_command!(t, stack, math)
end
function _finish_command!(t::Vector{TexNode}, stack::Vector{Int64}, math::Bool)
    n = t[stack[end]]
    (n.need >= 0 && length(n.args) == n.need) || return nothing
    n.need = -1
    if n.kind == TEX_FONT && n.value >= 4.0
        _tex_letters!(t, n.args[1], n.value == 4.0 ? LATEX_BB : n.value == 5.0 ? LATEX_CAL : LATEX_FRAK)
        pop!(stack)
        push!(stack, n.args[1])
    end
    return _push_down!(t, stack, math)
end

_is_letter(b::UInt8)::Bool = (0x41 <= b <= 0x5a) || (0x61 <= b <= 0x7a)
"End of the command that starts at byte `i`, or 0."
function _command_end(tex::String, i::Int64)::Int64
    n = ncodeunits(tex)
    (i < n && codeunit(tex, i) == UInt8('\\')) || return 0
    j = i + 1
    _is_letter(codeunit(tex, j)) || return j
    while j < n && _is_letter(codeunit(tex, j + 1))
        j += 1
    end
    return j
end
"Whether `word` (as `\\left`) and a delimiter start at `i`; returns the end or 0."
function _sized_end(tex::String, i::Int64, word::String)::Int64
    m, n = ncodeunits(word), ncodeunits(tex)
    i + m <= n || return 0
    for k in 1:m
        codeunit(tex, i + k - 1) == codeunit(word, k) || return 0
    end
    e = _command_end(tex, i + m)
    return e > 0 ? e : nextind(tex, i + m) - 1
end
function _tex_delimiter!(t::Vector{TexNode}, tex::String, from::Int64, to::Int64)::Int64
    codeunit(tex, from) == UInt8('\\') && to > from &&
        return _tex_command!(t, String(tex[(from + 1):to]), tex)
    c = tex[from]
    return _tex!(t, TEX_DELIMITER, c == '<' ? '⟨' : c == '>' ? '⟩' : c)
end

function _tex_script!(t::Vector{TexNode}, stack::Vector{Int64}, tex::String, side::Int64)::Int64
    args = t[stack[end]].args
    core = isempty(args) ? _tex_space!(t, 0.0) : pop!(args)
    core == 0 && _tex_error("misplaced script", tex)
    k = t[core].kind
    if !(k == TEX_DECORATED || k == TEX_LIMITS || k == TEX_INTEGRAL)
        core = _tex!(t, TEX_DECORATED, Int64[core, 0, 0])
    end
    t[core].args[side] == 0 || _tex_error(side == 2 ? "two subscripts" : "two superscripts", tex)
    push!(args, core)
    return core
end

"Parse LaTeX into `t`; returns the position of the root."
function _tex_parse!(t::Vector{TexNode}, tex::String)::Int64
    has_math = occursin('$', tex)
    math = false
    root = _tex!(t, TEX_LINES)
    stack = Int64[root, _tex!(t, TEX_LINE)]
    i, n = Int64(1), Int64(ncodeunits(tex))
    while i <= n
        b = codeunit(tex, i)
        next = Int64(nextind(tex, i))
        if b == UInt8('$')
            if t[stack[end]].kind == TEX_MATH
                math = false
                _push_down!(t, stack, true)
            else
                math = true
                push!(stack, _tex!(t, TEX_MATH))
            end
        elseif b == UInt8('\\')
            e = _command_end(tex, i)
            l, r = _sized_end(tex, i, "\\left"), _sized_end(tex, i, "\\right")
            e == 0 && _tex_error("nothing after the last \\", tex)
            if l > e
                push!(stack, _tex!(t, TEX_DELIMITED, Int64[_tex_delimiter!(t, tex, i + 5, l)]))
                next = l + 1
            elseif r > e
                d = pop!(stack)
                t[d].kind == TEX_DELIMITED || _tex_error("\\right without \\left", tex)
                a = t[d].args
                content = length(a) == 2 ? a[2] : _tex!(t, TEX_GROUP, a[2:end])
                right = _tex_delimiter!(t, tex, i + 6, r)
                push!(t[stack[end]].args, _tex!(t, TEX_DELIMITED, Int64[a[1], content, right]))
                next = r + 1
            elseif e == i + 1 && (codeunit(tex, e) == UInt8('\\') || codeunit(tex, e) == UInt8('n'))
                length(stack) > 2 && _tex_error("a new line inside math or a group", tex)
                _push_down!(t, stack, math)
                push!(stack, _tex!(t, TEX_LINE))
                next = e + 1
            else
                push!(stack, _tex_command!(t, String(tex[(i + 1):e]), tex))
                t[stack[end]].need < 0 ? _push_down!(t, stack, math) : _finish_command!(t, stack, math)
                next = e + 1
            end
        elseif b == UInt8('{')
            push!(stack, _tex!(t, TEX_GROUP))
        elseif b == UInt8('}')
            t[stack[end]].kind == TEX_GROUP || _tex_error("} without {", tex)
            _push_down!(t, stack, math)
        elseif b == UInt8('_') || b == UInt8('^')
            _tex_script!(t, stack, tex, b == UInt8('_') ? 2 : 3)
            push!(stack, _tex!(t, b == UInt8('_') ? TEX_SUB : TEX_SUPER))
        elseif b == UInt8('\'')
            while next <= n && codeunit(tex, next) == UInt8('\'')
                next += 1
            end
            core = _tex_script!(t, stack, tex, 3)
            p = _tex!(t, TEX_PRIMES)
            t[p].value = Float64(next - i)
            t[core].args[3] = p
        else
            c = tex[i]
            minus = c == '-' && (math || !has_math)
            push!(stack, minus ? _tex_char!(t, '−') : c == '-' ? _tex!(t, TEX_CHAR, c) : _tex_char!(t, c))
            _push_down!(t, stack, math)
        end
        i = next
    end
    t[stack[end]].kind == TEX_LINE && _push_down!(t, stack, math)
    length(stack) > 1 && _tex_error("an unfinished group, command or \$", tex)
    return root
end

# ── Boxes ────────────────────────────────────────────────────────────────────
const BOX_SPACE = Int64(0)
const BOX_CHAR = Int64(1)
const BOX_LINE = Int64(2)
const BOX_GROUP = Int64(3)
struct TexPart
    box::Int64
    x::Float64
    y::Float64
    scale::Float64
end
struct TexBox
    kind::Int64
    char::Char # character it stands for
    outline::String # empty when the tables have none
    advance::Float64
    left::Float64
    right::Float64
    bottom::Float64
    top::Float64
    ascent::Float64
    descent::Float64
    slanted::Bool
    ink::Bool
    rule::Bool # has a line in it
    parts::Vector{TexPart}
end
_height(b::TexBox)::Float64 = b.top - b.bottom
_width(b::TexBox)::Float64 = b.right - b.left
_xmid(b::TexBox)::Float64 = 0.5 * (b.left + b.right)
_ymid(b::TexBox)::Float64 = 0.5 * (b.bottom + b.top)

struct TexState
    faces::NTuple{4, Int64} # what regular, bold, italic and bold italic stand for
    math::Bool
    level::Int64 # depth of sub- and superscripts
end
const TEX_THICKNESS = 0.0375
const TEX_SLANT = tan(13 * pi / 180)
const MATH_ASCENT = 0.806
const MATH_DESCENT = -0.194
struct TexLayout
    nodes::Vector{TexNode}
    boxes::Vector{TexBox}
    xheight::Float64
    more::String # glyphs to use besides `MATH_GLYPHS`
end
_add!(L::TexLayout, b::TexBox)::Int64 = (push!(L.boxes, b); length(L.boxes))
_space!(L::TexLayout, w::Float64)::Int64 = _add!(
    L, TexBox(BOX_SPACE, ' ', "", w, 0.0, w, 0.0, 0.0, 0.0, 0.0, false, false, false, TexPart[]),
)
_rule!(L::TexLayout, w::Float64)::Int64 = _add!(
    L,
    TexBox(
        BOX_LINE, ' ', "", abs(w), min(w, 0.0), max(w, 0.0), -TEX_THICKNESS / 2, TEX_THICKNESS / 2, 0.0, 0.0,
        false, true, true, TexPart[],
    ),
)
function _glyph!(L::TexLayout, glyph::Char, char::Char, face::Int64, slanted::Bool)::Int64
    table = L.more
    i = _find_glyph(table, face, glyph)
    if i == 0
        table = MATH_GLYPHS
        i = _find_glyph(table, face, glyph)
    end
    i == 0 && face != 0 && return _glyph!(L, glyph, char, Int64(0), false)
    found = i > 0
    m, outline = _glyph_entry(table, found ? i : _find_glyph(table, Int64(0), 'o')) # the space of an "o"
    asc = char == '√' ? m[5] : max(MATH_ASCENT, m[5])
    return _add!(
        L,
        TexBox(
            BOX_CHAR, char, found ? outline : "", m[1], m[2], m[3], m[4], m[5], asc, min(MATH_DESCENT, m[4]), slanted,
            true, false, TexPart[],
        ),
    )
end
"A group of boxes with positions and scales."
function _group!(L::TexLayout, parts::Vector{TexPart}, slanted::Bool = false)::Int64
    adv = -Inf
    l = r = b = t = asc = desc = 0.0
    ink = rule = false
    for p in parts
        q = L.boxes[p.box]
        adv = max(adv, p.x + p.scale * q.advance)
        rule |= q.rule
        q.ink || continue
        ql, qr = p.x + p.scale * q.left, p.x + p.scale * q.right
        qb, qt = p.y + p.scale * q.bottom, p.y + p.scale * q.top
        l, r, b, t = ink ? (min(l, ql), max(r, qr), min(b, qb), max(t, qt)) : (ql, qr, qb, qt)
        ink = true
    end
    asc, desc = t, b
    for p in parts
        q = L.boxes[p.box]
        (q.ink && p.y == 0.0) || continue
        asc = max(asc, p.scale * q.ascent)
        desc = min(desc, p.scale * q.descent)
    end
    return _add!(L, TexBox(BOX_GROUP, ' ', "", adv, l, r, b, t, asc, desc, slanted, ink, rule, parts))
end

function _is_greek_letter(c::Char)::Bool
    return 'α' <= c <= 'ω' || c == 'ϕ' || c == 'ϵ' || c == 'ϑ' || c == 'ϰ' || c == 'ϱ' || c == 'ϖ'
end
"The box of one character; `kind` picks the font as LaTeX does."
function _char!(L::TexLayout, c::Char, kind::Int64, st::TexState)::Int64
    s = _char_index(c, LATEX_SPECIAL)
    s > 0 && return _glyph!(
        L, _char_at(LATEX_SPECIAL_TO, s), c, Int64(0), kind == TEX_SYMBOL && _is_greek_letter(c),
    )
    c == 'ħ' && return _glyph!(L, c, c, Int64(2), false)
    st.math && kind == TEX_SYMBOL && return _glyph!(L, c, c, Int64(0), false)
    face = st.faces[st.math && kind == TEX_CHAR ? 3 : 1]
    return _glyph!(L, c, c, face, face >= 2)
end

# ── Layout rules ─────────────────────────────────────────────────────────────
_script_scale(L::TexLayout, b::TexBox)::Float64 = b.rule || 0.6 * _height(b) > 1.5 * L.xheight ? 0.5 : 0.6

function _script_heights(L::TexLayout, core::TexBox, sub::TexBox, sup::TexBox, ssub::Float64, ssup::Float64)
    xh = L.xheight
    gap = 0.04
    tall = 1.5 * xh
    y1 = -0.2
    (sub.rule || _height(sub) * ssub > tall) && (y1 = min(y1, -sub.top * ssub - gap))
    y2 = xh
    (sup.rule || _height(sup) * ssup > tall) && (y2 = max(y2, -sup.bottom * ssup + xh + gap))
    y2 -= max(sup.bottom, 0.0) * ssup
    if _height(core) > 1.2
        y1 = min(y1, core.bottom + 0.65 * xh - sub.top * ssub)
        y2 = max(y2, core.top - 0.65 * xh - sup.bottom * ssup)
    end
    return y1, y2
end

_is_delimiter(c::Char)::Bool = _char_index(c, "()[]{}⟨⟩|‖") > 0
"Number of visible things other than delimiters (at most 2), and the last one's position."
function _count_visible(L::TexLayout, id::Int64)::Tuple{Int64, Int64}
    b = L.boxes[id]
    b.kind == BOX_SPACE && return (0, 0)
    if b.kind == BOX_GROUP
        n = only = Int64(0)
        for p in b.parts
            m, q = _count_visible(L, p.box)
            n += m
            m == 1 && (only = q)
            n > 1 && return (n, 0)
        end
        return (n, only)
    end
    b.kind == BOX_CHAR && _is_delimiter(b.char) && return (0, 0)
    return (1, id)
end
function _delimiter_height(L::TexLayout, id::Int64, axis::Float64, delimiter::TexBox)::Float64
    b = L.boxes[id]
    n, only = _count_visible(L, id)
    if n == 1 && only > 0
        q = L.boxes[only]
        q.kind == BOX_CHAR && (q.char == '∫' || q.char == '∑' || q.char == '∏') && return min(_height(b), 1.35)
    end
    h = _height(b)
    b.rule || return h
    around = 2.0 * max(axis - b.bottom, b.top - axis)
    delimiter.kind == BOX_CHAR && (delimiter.char == '{' || delimiter.char == '}') &&
        (around = min(around, h + 0.2 * L.xheight))
    return max(h, around)
end
"Bottom and top of what delimiters should be centered on; NaN when there is nothing."
function _visual_bounds(L::TexLayout, id::Int64)::Tuple{Float64, Float64}
    b = L.boxes[id]
    (b.kind == BOX_SPACE || b.kind == BOX_LINE) && return (NaN, NaN)
    if b.kind == BOX_CHAR
        (_is_delimiter(b.char) || _char_index(b.char, "+-−±∓×⋅=<>≤≥≠") > 0) && return (NaN, NaN)
        return (b.bottom, b.top)
    end
    lo, hi = Inf, -Inf
    for p in b.parts
        q = _visual_bounds(L, p.box)
        isnan(q[1]) && continue
        lo, hi = min(lo, p.y + p.scale * q[1]), max(hi, p.y + p.scale * q[2])
    end
    return isinf(lo) ? (NaN, NaN) : (lo, hi)
end

function _italic_offset(L::TexLayout, a::TexBox, b::TexBox)::Float64
    (a.kind == BOX_SPACE || b.kind == BOX_SPACE) && return 0.0
    lower(q) = q.kind == BOX_CHAR && 'a' <= q.char <= 'z'
    if a.slanted && b.slanted
        min(a.top, b.top) <= max(a.bottom, b.bottom) && return 0.0
        gap = a.advance + b.left - a.right
        h = min(_height(a), _height(b))
        least = 0.03 * h
        if lower(a) && lower(b)
            aim = max(least, 0.08 * h)
            gap > aim && return aim - gap
        end
        return max(0.0, min(least - gap, 2.0 * least))
    elseif a.slanted
        over = a.right - a.advance
        (a.top <= 0.0 || over <= 0.0) && return 0.0
        return a.top <= b.top ? over : over * b.top / a.top
    elseif b.slanted
        if b.left < 0.0
            da, db = _height(a) - a.top, _height(b) - b.top
            da <= 0.0 && return 0.0
            return da >= db ? -b.left : -b.left * da / db
        end
        if a.kind == BOX_CHAR
            if '0' <= a.char <= '9'
                if lower(b)
                    gap = a.advance + b.left - a.right
                    aim = 0.08 * min(_height(a), _height(b))
                    gap > aim && return aim - gap
                end
                return -0.5 * b.left
            end
            (a.char == ',' || a.char == ';' || a.char == '.' || a.char == '!') && return 0.0
        end
        return -b.left
    end
    return 0.0
end
"Boxes next to each other."
function _row!(L::TexLayout, ids::Vector{Int64}, correct::Bool)::Int64
    parts = TexPart[]
    x = 0.0
    for (i, id) in enumerate(ids)
        if correct && i > 1
            x += _italic_offset(L, L.boxes[ids[i - 1]], L.boxes[id])
        end
        push!(parts, TexPart(id, x, 0.0, 1.0))
        x += L.boxes[id].advance
    end
    return _group!(L, parts, L.boxes[ids[end]].slanted)
end

function _is_operator(L::TexLayout, id::Int64)::Bool
    id == 0 && return false
    n = L.nodes[id]
    n.kind == TEX_FUNCTION && return true
    return (n.kind == TEX_DECORATED || n.kind == TEX_LIMITS) && _is_operator(L, n.args[1])
end
"Whether a function name at `i` is followed by something other than an opening bracket."
function _spaced_operator(L::TexLayout, args::Vector{Int64}, i::Int64)::Bool
    _is_operator(L, args[i]) || return false
    for j in (i + 1):length(args)
        n = L.nodes[args[j]]
        n.kind == TEX_CHAR && n.char == ' ' && continue
        return !(n.kind == TEX_DELIMITER && _opens(n.char))
    end
    return false
end

"Position of the root sign and its scale for content of the given height."
function _root_sign!(L::TexLayout, height::Float64, content::TexBox, tall::Bool)::Tuple{Int64, Float64}
    ids = Int64[]
    content.rule || tall || push!(ids, _glyph!(L, '√', '√', Int64(0), false))
    for c in LATEX_RADICALS
        id = _glyph!(L, c, '√', Int64(0), false)
        !content.rule && tall && _height(L.boxes[id]) <= 1.0 && continue
        push!(ids, id)
    end
    for i in 1:length(ids)
        _height(L.boxes[ids[i]]) >= height || continue
        if i > 1
            stretch = height / _height(L.boxes[ids[i - 1]])
            stretch <= 1.25 && return (ids[i - 1], stretch)
        end
        return (ids[i], 1.0)
    end
    return (ids[end], max(1.0, height / _height(L.boxes[ids[end]])))
end
function _root!(L::TexLayout, inner::Int64)::Int64
    c = L.boxes[inner]
    xh = L.xheight
    clear = max(TEX_THICKNESS, xh / 2)
    tall = c.top > 1.75 * xh
    line = c.top + clear
    height = c.rule || tall ? max(_height(c), line - (c.bottom - 0.25 * xh)) : _height(c)
    id, scale = _root_sign!(L, height, c, tall)
    r = L.boxes[id]
    rh = _height(r)
    simple(s) = max(c.top + clear, c.bottom + s * rh - max((s * rh - 1.05 * _height(c)) / 2, 0.0))
    if c.rule
        line = max(line, c.bottom - 0.25 * xh + scale * rh)
    elseif !tall
        h = _height(c)
        if h > 0.0 && h <= 1.15 * xh && c.bottom - (simple(scale) - scale * rh) > 0.45 * xh
            deepest = 0.45 * xh
            scale = min(scale, min(2.0 * deepest + 1.05 * h, deepest + h + clear) / rh)
        end
        line = simple(scale)
    end
    w = max(c.right, xh / 2) + 0.12 * xh + TEX_THICKNESS
    right = scale * r.right
    x = right - TEX_THICKNESS / 2
    edge = x + w + 0.06 * xh
    at = min(c.right, edge)
    return _group!(
        L,
        TexPart[
            TexPart(id, 0.0, line - scale * r.top, scale),
            TexPart(_rule!(L, w), x, line - TEX_THICKNESS / 2, 1.0),
            TexPart(inner, right, 0.0, 1.0), TexPart(_space!(L, edge - at), at, 0.0, 1.0),
        ],
    )
end

function _fraction!(L::TexLayout, a::Int64, b::Int64, level::Int64)::Int64
    n, d = L.boxes[a], L.boxes[b]
    xh = L.xheight
    l, r = min(n.left, d.left), max(n.right, d.right)
    w = level > 0 ? 0.45 * (r - l) : r - l + 0.65 * xh
    mid = (l + r) / 2
    y = xh / 2 - TEX_THICKNESS / 2
    x = mid - w / 2 - (level > 0 ? 0.18 * (r - l) : 0.0)
    xn, xd = mid - _xmid(n), mid - _xmid(d)
    shift = max(0.0, -min(x, xn + n.left, xd + d.left))
    return _group!(
        L,
        TexPart[
            TexPart(_rule!(L, w), x + shift, y, 1.0), TexPart(a, xn + shift, y + xh / 2 - n.bottom, 1.0),
            TexPart(b, xd + shift, y - xh / 2 - d.top, 1.0),
        ], n.slanted || d.slanted,
    )
end

function _delimited!(L::TexLayout, a::Int64, inner::Int64, z::Int64)::Int64
    l, c, r = L.boxes[a], L.boxes[inner], L.boxes[z]
    axis = max(_ymid(c), L.xheight / 2)
    if !c.rule
        q = _visual_bounds(L, inner)
        isnan(q[1]) || (axis = max(axis, (q[1] + q[2]) / 2))
    end
    sl = max(1.0, _delimiter_height(L, inner, axis, l) / _height(l))
    sr = max(1.0, _delimiter_height(L, inner, axis, r) / _height(r))
    return _group!(
        L,
        TexPart[
            TexPart(a, 0.0, axis - _ymid(l) * sl, sl), TexPart(inner, l.advance * sl, 0.0, 1.0),
            TexPart(z, l.advance * sl + c.advance, axis - _ymid(r) * sr, sr),
        ], r.slanted,
    )
end

function _decorated!(L::TexLayout, a::Int64, b::Int64, c::Int64, primes::Bool)::Int64
    core, sub, sup = L.boxes[a], L.boxes[b], L.boxes[c]
    ssub, ssup = _script_scale(L, sub), _script_scale(L, sup)
    y1, y2 = _script_heights(L, core, sub, sup, ssub, ssup)
    inset = _height(core) > 1.2 ? 0.3 * L.xheight : 0.0
    edge = max(core.advance, core.right)
    x1 = (core.slanted ? core.advance : edge) - inset
    x2 = edge - inset
    if primes
        x2, y2, ssup = min(core.advance, core.right) - 0.1, 0.1, 1.0
    end
    return _group!(
        L, TexPart[TexPart(a, 0.0, 0.0, 1.0), TexPart(b, x1, y1, ssub), TexPart(c, x2, y2, ssup)],
        core.slanted || sup.slanted,
    )
end

"The box of a node."
function _layout!(L::TexLayout, id::Int64, st::TexState)::Int64
    id == 0 && return _space!(L, 0.0)
    n = L.nodes[id]
    k, args = n.kind, n.args
    if k <= TEX_DELIMITER
        n.char == ' ' && st.math && return _space!(L, 0.0)
        k == TEX_DELIMITER && _is_delimiter(n.char) && return _glyph!(L, n.char, n.char, Int64(0), false)
        return _char!(L, n.char, k, st)
    elseif k == TEX_SPACE
        return _space!(L, n.value)
    elseif k == TEX_FAMILY
        return _space!(L, 0.0)
    elseif k == TEX_FUNCTION
        ids = Int64[]
        for c in n.name
            push!(ids, _char!(L, c, k, st))
        end
        return _row!(L, ids, st.math)
    elseif k == TEX_PRIMES
        ids = Int64[]
        for _ in 1:Int64(n.value)
            push!(ids, _char!(L, '\'', TEX_CHAR, st))
        end
        return _row!(L, ids, st.math)
    elseif k == TEX_SPACED
        w = st.level > 0 ? 0.08 : 0.2
        return _row!(L, Int64[_space!(L, w), _layout!(L, args[1], st), _space!(L, w)], st.math)
    elseif k == TEX_FONT || k == TEX_TEXT
        f = st.faces
        m = n.value == 1.0 ? (Int64(0), Int64(1), Int64(0), Int64(1)) :
            n.value == 2.0 ? (Int64(2), Int64(3), Int64(2), Int64(3)) : (Int64(1), Int64(1), Int64(3), Int64(3))
        g = (m[f[1] + 1], m[f[2] + 1], m[f[3] + 1], m[f[4] + 1])
        return _layout!(L, args[1], TexState(g, st.math && k == TEX_FONT, st.level))
    elseif k == TEX_GROUP || k == TEX_MATH || k == TEX_LINE
        isempty(args) && return _space!(L, 0.0)
        s = TexState(st.faces, st.math || k == TEX_MATH, st.level)
        ids = Int64[]
        for i in 1:length(args)
            push!(ids, _layout!(L, args[i], s))
            s.math && _spaced_operator(L, args, Int64(i)) && push!(ids, _space!(L, 1.0 / 6.0))
        end
        return _row!(L, ids, s.math)
    elseif k == TEX_LINES
        length(args) == 1 && return _layout!(L, args[1], st)
        parts = TexPart[]
        for (i, a) in enumerate(args)
            b = _layout!(L, a, st)
            push!(parts, TexPart(b, -_width(L.boxes[b]) / 2, 1.3 * Float64(1 - i), 1.0))
        end
        return _group!(L, parts)
    elseif k == TEX_FRAC
        return _fraction!(L, _layout!(L, args[1], st), _layout!(L, args[2], st), st.level)
    elseif k == TEX_SQRT
        return _root!(L, _layout!(L, args[1], st))
    elseif k == TEX_DELIMITED
        return _delimited!(L, _layout!(L, args[1], st), _layout!(L, args[2], st), _layout!(L, args[3], st))
    elseif k == TEX_OVERLINE
        a = _layout!(L, args[1], st)
        c = L.boxes[a]
        return _group!(
            L,
            TexPart[
                TexPart(_rule!(L, _width(c) - 0.15), 0.25, c.top - TEX_THICKNESS / 2 + 0.2, 1.0),
                TexPart(a, 0.0, 0.0, 1.0),
            ], c.slanted,
        )
    elseif k == TEX_ACCENT
        a, b = _layout!(L, args[1], st), _layout!(L, args[2], st)
        accent, core = L.boxes[a], L.boxes[b]
        y = core.top - L.xheight
        x = core.slanted ? (y + accent.bottom) * TEX_SLANT / 2 : 0.0
        return _group!(
            L, TexPart[TexPart(b, 0.0, 0.0, 1.0), TexPart(a, x + _xmid(core) - _xmid(accent), y, 1.0)],
            core.slanted,
        )
    end
    # a core with something below and above
    script = k == TEX_DECORATED ? TexState(st.faces, st.math, st.level + 1) : st
    a, b, c = _layout!(L, args[1], st), _layout!(L, args[2], script), _layout!(L, args[3], script)
    k == TEX_DECORATED &&
        return _decorated!(L, a, b, c, args[3] > 0 && L.nodes[args[3]].kind == TEX_PRIMES)
    core, sub, sup = L.boxes[a], L.boxes[b], L.boxes[c]
    k == TEX_INTEGRAL && return _group!(
        L,
        TexPart[
            TexPart(a, 0.0, 0.0, 1.0),
            TexPart(b, 0.15 - 0.3 * _width(sub), core.bottom - 0.6 * sub.top - 0.1, 0.6),
            TexPart(c, 0.85 - 0.3 * _width(sup), core.top + 0.1, 0.6),
        ], core.slanted,
    )
    x1, x2 = _xmid(core) - 0.6 * _xmid(sub), _xmid(core) - 0.6 * _xmid(sup)
    x = -min(0.0, min(x1, x2))
    return _group!(
        L,
        TexPart[
            TexPart(a, x, 0.0, 1.0), TexPart(b, x + x1, core.bottom - 0.1 - 0.6 * sub.ascent, 0.6),
            TexPart(c, x + x2, core.top - sup.descent, 0.6),
        ], core.slanted,
    )
end

# ── From boxes to rich text ──────────────────────────────────────────────────
"All characters and lines of a box with their final position and scale."
function _flatten!(out::Vector{TexPart}, L::TexLayout, id::Int64, x::Float64, y::Float64, scale::Float64)
    b = L.boxes[id]
    if b.kind == BOX_GROUP
        for p in b.parts
            _flatten!(out, L, p.box, x + scale * p.x, y + scale * p.y, scale * p.scale)
        end
    elseif b.kind != BOX_SPACE
        push!(out, TexPart(id, x, y, scale))
    end
    return nothing
end

"The characters and lines of LaTeX source, with positions relative to the font size."
function _tex_parts(tex::String, more::String = "")::Tuple{TexLayout, Vector{TexPart}}
    nodes = TexNode[]
    root = _tex_parse!(nodes, tex)
    x = _glyph_entry(MATH_GLYPHS, _find_glyph(MATH_GLYPHS, Int64(0), 'x'))[1]
    L = TexLayout(nodes, TexBox[], x[5] - x[4], more)
    out = TexPart[]
    _flatten!(out, L, _layout!(L, root, TexState((0, 1, 2, 3), false, 0)), 0.0, 0.0, 1.0)
    return L, out
end

"LaTeX as rich text, in the form that labels store."
function _tex_text(tex::String, more::String = "")::String
    L, parts = _tex_parts(tex, more)
    left, right, low, high = Inf, -Inf, Inf, -Inf
    for p in parts
        b = L.boxes[p.box]
        b.kind == BOX_CHAR || continue
        left, right = min(left, p.x), max(right, p.x + p.scale * b.advance)
        low, high = min(low, p.y + p.scale * b.descent), max(high, p.y + p.scale * b.ascent)
    end
    isfinite(left) || ((left, right, low, high) = (0.0, 0.0, 0.0, 0.0))
    out = UInt8[UInt8(RICH_MARK)]
    pen = Int64(0) # in 1/4096, so that rounding never adds up
    for p in parts
        b = L.boxes[p.box]
        pen = _move_pen!(out, pen, p.x - left)
        rule = b.kind == BOX_LINE
        kind = rule ? SPAN_RULE : isempty(b.outline) ? SPAN_GLYPH : SPAN_OUTLINE
        _push_span!(
            out,
            RichSpan(
                kind, rule ? "" : kind == SPAN_GLYPH ? string(b.char) : b.outline,
                RelLength(rule ? b.right : p.scale, 0.0), _NO_LENGTH, RelLength(p.y, 0.0), -2, -1, _NO_COLOR,
            ),
        )
    end
    _move_pen!(out, pen, right - left)
    for y in (high, low)
        _push_span!(out, RichSpan(SPAN_EXTENT, "", _SAME_SIZE, _NO_LENGTH, RelLength(y, 0.0), -2, -1, _NO_COLOR))
    end
    return String(out)
end
function _move_pen!(out::Vector{UInt8}, pen::Int64, x::Float64)::Int64
    to = Int64(round(4096.0 * x))
    while pen != to
        step = clamp(to - pen, -28672, 28672) # a stored length reaches 8 sizes
        _push_span!(
            out,
            RichSpan(SPAN_GLYPH, "", _SAME_SIZE, RelLength(Float64(step) / 4096.0, 0.0), _NO_LENGTH, -2, -1, _NO_COLOR),
        )
        pen += step
    end
    return pen
end

# ── LaTeXString ──────────────────────────────────────────────────────────────
"""
    LaTeXString(s)

LaTeX source to show as text, with math between `\$` signs. Usually written `L"..."`.
"""
struct LaTeXString <: AbstractString
    s::String
    laid::String # as rich text
end
LaTeXString(s::AbstractString) = LaTeXString(String(s), _tex_text(String(s)))
_latex(more::String, parts::Vararg{Any, N}) where {N} =
    (s = _tex_source(string(parts...)); LaTeXString(s, _tex_text(s, more)))
Base.ncodeunits(l::LaTeXString) = ncodeunits(l.s)
Base.codeunit(l::LaTeXString) = codeunit(l.s)
Base.codeunit(l::LaTeXString, i::Integer) = codeunit(l.s, i)
Base.isvalid(l::LaTeXString, i::Integer) = isvalid(l.s, i)
Base.iterate(l::LaTeXString, i::Integer = 1) = iterate(l.s, i)
Base.length(l::LaTeXString) = length(l.s)
Base.String(l::LaTeXString) = l.s
Base.show(io::IO, l::LaTeXString) = print(io, "L\"", l.s, "\"")
_text_string(l::LaTeXString)::String = l.laid
_spans(l::LaTeXString)::Vector{RichSpan} = _decode_spans(l.laid)

"Source with `\$` around it unless it has some already."
function _tex_source(s::String)::String
    before = UInt8(' ')
    for (i, b) in enumerate(codeunits(s))
        b == UInt8('$') && (i == 1 || (before != UInt8('\\') && before != UInt8('%'))) && return s
        before = b
    end
    return string("\$", s, "\$")
end
"""
    latexstring(parts...)

Join `parts` into a [`LaTeXString`](@ref): `latexstring("x = ", 2)`.
"""
latexstring(s::AbstractString) = LaTeXString(_tex_source(String(s)))
latexstring(parts::Vararg{Any, N}) where {N} = LaTeXString(_tex_source(string(parts...)))

const RARE_GLYPHS_FILE = joinpath(dirname(dirname(@__DIR__)), "assets", "math_glyphs.txt")
"The glyphs of `s` that are not in `MATH_GLYPHS`, as a table."
function _rare_glyphs(s::String)::String
    all = read(RARE_GLYPHS_FILE, String)
    L, parts = _tex_parts(s, all)
    out = ""
    for p in parts
        c = L.boxes[p.box].char
        i = _find_glyph(all, Int64(0), c)
        (i == 0 || _find_glyph(out, Int64(0), c) > 0) && continue
        out *= all[i:(i + GLYPH_HEAD - 1 + _number90(all, i + 14, 2))]
    end
    return out
end

"""
    L"..."

LaTeX text for any label: `L"\\frac{1}{x^2}"`. Insert values with `%\$x` or `%\$(x + 1)`.

A few rare symbols are only available when they are written in the literal itself, not when
they come from a value or from [`latexstring`](@ref).
"""
macro L_str(s::String)
    parts = Any[]
    text = IOBuffer()
    i = firstindex(s)
    while i <= ncodeunits(s)
        c = s[i]
        i = nextind(s, i)
        if c == '%' && i <= ncodeunits(s) && s[i] == '$'
            position(text) > 0 && push!(parts, String(take!(text)))
            value, i = Meta.parseatom(s, nextind(s, i); filename = string(__source__.file))
            Meta.isexpr(value, :incomplete) && error(value.args[1])
            value === nothing || push!(parts, esc(value))
        else
            print(text, c)
        end
    end
    position(text) > 0 && push!(parts, String(take!(text)))
    source = _tex_source(join(p isa String ? p : "0" for p in parts))
    if all(p -> p isa String, parts)
        return :(LaTeXString($source, $(_tex_text(source, _rare_glyphs(source)))))
    end
    more = try
        _rare_glyphs(source)
    catch e
        e isa ArgumentError || rethrow()
        "" # only complete together with its values
    end
    return :(_latex($more, $(parts...)))
end

export LaTeXString, latexstring, @L_str
