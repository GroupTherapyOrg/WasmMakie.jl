# Writes src/vendor/latex_data.jl (LaTeX commands and common glyphs) and assets/math_glyphs.txt
# (the other glyphs), from the MathTeXEngine that Makie uses.
# Run: julia --project=<env with CairoMakie> reftests/gen_math.jl   (needs python3 with fonttools)
import CairoMakie: Makie
const T = Makie.MathTeXEngine
const FT = Makie.FreeTypeAbstraction
const FAM = T.default_font_families["NewComputerModern"]
const FACES = (:math, :bold, :italic, :bolditalic) # as weight and slant count them
font(k) = T.load_font(FAM.fonts[k])
const MATH = font(:math)

# Numbers are written with 90 printable characters per digit.
const DIGITS = [Char(c) for c in 35:126 if c != 36 && c != 92]
function digits90(v::Integer, n)
    @assert 0 <= v < 90^n v
    return join(DIGITS[(v ÷ 90^(n - k)) % 90 + 1] for k in 1:n)
end

# Glyphs without a character of their own get one from the private range.
special = sort!(collect(FAM.special_chars); by = first)
private = Dict{Int, Char}() # glyph id => character, math font only
named = Tuple{Char, Char}[] # character => private character
next = Ref(0xE000)
newchar() = (c = Char(next[]); next[] += 1; c)
for (c, (path, id)) in special
    occursin("Math", path) || continue
    push!(named, (c, get!(newchar, private, id)))
end
radicals = [get!(newchar, private, Int(FT.glyph_index(MATH, "radical.v$k"))) for k in 1:4]
hbar = only(id for (c, (path, id)) in special if !occursin("Math", path))
@assert FT.glyph_index(font(:italic), 'ħ') == hbar # so the italic font needs nothing special

# ── Commands ────────────────────────────────────────────────────────────────
leaf(e) = e isa T.TeXExpr ? leaf(first(e.args)) : e
kind(e) = e.head === :symbol ? 'S' : e.head === :spaced ? 'P' : e.head === :underover ? 'U' :
    e.head === :integral ? 'I' : e.head === :delimiter ? 'D' : e.head === :combining_accent ? 'A' : ' '
drawn(c) = haskey(FAM.special_chars, c) || FT.glyph_index(MATH, c) != 0
commands = Tuple{String, Char, Char}[]
for (com, (e, _)) in T.command_definitions
    occursin(r"^\\([a-zA-Z]+|.)$", com) || continue # nothing else can be typed
    k = kind(e)
    k == ' ' && continue
    c = leaf(e)
    c isa Char || continue # a function with limits, like \max
    drawn(c) || continue
    push!(commands, (com[2:end], k, c))
end
sort!(commands)
symbols = Set(c for (_, _, c) in commands)
canonical = Dict{Char, Vector{Char}}()
other = Char[] # symbols that no command gives
for (c, e) in T.symbol_to_canonical.dict
    k = kind(e)
    if k in ('P', 'U', 'I', 'D')
        push!(get!(canonical, k, Char[]), c)
    elseif k == 'S' && !(c in symbols) && drawn(c)
        push!(other, c)
    end
end
println(length(commands), " commands; ", length(other), " symbols without a command")

# ── Glyphs ──────────────────────────────────────────────────────────────────
const TEXT = vcat(collect(' ':'~'), collect('\u00a0':'\u00ff'), ['ı', 'ȷ', 'ħ'])
alphabet(map) = join(get(map, c, c) for c in ['A':'Z'; 'a':'z'; '0':'9'])
bb, cal, frak = alphabet.((T.UnicodeFun.text_bb_map, T.UnicodeFun.text_cal_map, T.UnicodeFun.text_frak_map))
mathchars = Set{Char}(c for c in TEXT if FT.glyph_index(MATH, c) != 0)
union!(mathchars, (c for (_, _, c) in commands if FT.glyph_index(MATH, c) != 0), other, filter(c -> FT.glyph_index(MATH, c) != 0, collect(bb * cal * frak)))
union!(mathchars, (c for c in 'Α':'ω' if FT.glyph_index(MATH, c) != 0))
glyph = Dict{Char, Int}(c => Int(FT.glyph_index(MATH, c)) for c in mathchars)
for (id, c) in private
    glyph[c] = id
end
unit(v) = round(Int, 1000 * v)
"Face, character, then advance, left, right, bottom, top of the ink in 1/1000 of the size, plus 4000."
function start(face, c, id)
    e = FT.get_extent(font(FACES[face + 1]), id)
    v = (FT.hadvance(e), FT.leftinkbound(e), FT.rightinkbound(e), FT.bottominkbound(e), FT.topinkbound(e))
    return "$id:" * DIGITS[face + 1] * digits90(UInt32(c), 3) * join(digits90(unit(x) + 4000, 2) for x in v)
end
path(face) = joinpath(string(T.FONTS), FAM.fonts[FACES[face + 1]])
line(face, list) = path(face) * "|" * join((start(face, c, id) for (c, id) in list), " ")
function outlines(lines)
    job = joinpath(mktempdir(), "glyphs.txt")
    write(job, join(lines, "\n"))
    return replace(read(`python3 -I $(joinpath(@__DIR__, "gen_math_outlines.py")) $job`, String), "\n" => "")
end

# Common glyphs: what the parser gives a role, letters, digits, and usual signs.
base = Set{Char}(TEXT)
for v in values(canonical); union!(base, v); end
union!(base, 'Α':'Ω', values(private), '∀':'⋿', '←':'↙', "ℂℍℕℙℚℝℤℓℏℜℑ℘ℵ†‡…′″‴√∞∅°")
union!(base, (c for (_, k, c) in commands if k != 'S'), first(bb, 26), first(cal, 26))
small = sort!([c for c in base if haskey(glyph, c)])
large = sort!([c for c in keys(glyph) if !(c in base)])
textfaces = [(k, [(c, Int(FT.glyph_index(font(FACES[k + 1]), c))) for c in TEXT if FT.glyph_index(font(FACES[k + 1]), c) != 0]) for k in 1:3]
common = outlines([line(0, [(c, glyph[c]) for c in small]); [line(k, l) for (k, l) in textfaces]])
rare = outlines([line(0, [(c, glyph[c]) for c in large])])
println(length(small), " common glyphs of the math font, ", length(large), " others; ", length(common), " and ", length(rare), " bytes")

quoted(s) = replace(s, "\\" => "\\\\", "\"" => "\\\"", "\$" => "\\\$")
function writetext(io, name, s)
    println(io, "const ", name, " = \"\"\"")
    chars = collect(s)
    i = 1
    while i <= length(chars)
        j = min(i + 97, length(chars))
        while j < length(chars) && chars[j + 1] == ' ' # Julia drops spaces at the start of a line
            j += 1
        end
        text = quoted(join(chars[i:j]))
        i == 1 && startswith(text, " ") && (text = "\\x20" * text[2:end]) # nor there
        println(io, text, j == length(chars) ? "\"\"\"" : "\\")
        i = j + 1
    end
end
root = joinpath(@__DIR__, "..")
open(joinpath(root, "src", "vendor", "latex_data.jl"), "w") do io
    println(io, "# GENERATED by reftests/gen_math.jl from MathTeXEngine.jl v", pkgversion(T), " (MIT) and the")
    println(io, "# New Computer Modern fonts (GUST Font License); see VENDORED.md.")
    println(io, "\n# `name kind char` per command. S symbol, P with space around, U limits above and below,")
    println(io, "# I integral, D delimiter, A accent. Characters are 3 digits of base 90 (`_digit90`).")
    writetext(io, "LATEX_COMMANDS", " " * join(n * "\x20" * k * digits90(UInt32(c), 3) * " " for (n, k, c) in commands))
    println(io, "\n# Characters with a role when typed directly.")
    for (k, name) in (('P', "SPACED"), ('U', "LIMITS"), ('I', "INTEGRAL"), ('D', "DELIMITER"))
        println(io, "const LATEX_", name, " = ", repr(join(sort(canonical[k]))))
    end
    println(io, "const LATEX_OTHER = ", repr(join(sort(other))))
    println(io, "\n# A-Z, a-z, 0-9 in other alphabets, 3 digits per character.")
    for (name, letters) in (("BB", bb), ("CAL", cal), ("FRAK", frak))
        writetext(io, "LATEX_" * name, join(digits90(UInt32(c), 3) for c in letters))
    end
    println(io, "\n# Glyphs of the math font under private characters: 0xE000 + position.")
    println(io, "const LATEX_SPECIAL = ", repr(join(first.(named))))
    println(io, "const LATEX_SPECIAL_TO = ", repr(join(last.(named))))
    println(io, "const LATEX_RADICALS = ", repr(join(radicals)))
    println(io, "\n# Per glyph: face (1 digit), character (3), advance, left, right, bottom, top of the ink")
    println(io, "# (2 each, in 1/1000 of the size, plus 4000), length of the outline (2), outline.")
    writetext(io, "MATH_GLYPHS", common)
end
write(joinpath(root, "assets", "math_glyphs.txt"), rare)
