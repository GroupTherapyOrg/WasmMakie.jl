# Compares LaTeX layout with MathTeXEngine: same glyphs, positions and scales.
# Run: julia --project=<env with CairoMakie and WasmMakie> reftests/check_latex.jl
import CairoMakie: Makie
import WasmMakie as W
const T = Makie.MathTeXEngine
const FT = Makie.FreeTypeAbstraction
const FAM = T.default_font_families["NewComputerModern"]
fonts = [T.load_font(FAM.fonts[k]) for k in (:math, :bold, :italic, :bolditalic)]
special = Dict(id => c for (c, (path, id)) in FAM.special_chars if occursin("Math", path))

const RARE = read(W.RARE_GLYPHS_FILE, String)
"(what, x, y, scale) of everything drawn; a glyph counts by its sizes."
function theirs(s)
    out = []
    for (e, p, k) in T.generate_tex_elements(s)
        what = e isa T.HLine ? (:line, round(Float64(e.width); digits = 3)) :
            (e.represented_char, round(Float64(T.hadvance(e)); digits = 3), round(Float64(T.topinkbound(e)); digits = 3))
        push!(out, (what, Float64(p[1]), Float64(p[2]), Float64(k)))
    end
    return out
end
function ours(s)
    L, parts = W._tex_parts(String(s), RARE)
    return map(parts) do p
        b = L.boxes[p.box]
        what = b.kind == W.BOX_LINE ? (:line, round(b.right; digits = 3)) :
            (b.char, round(b.advance; digits = 3), round(b.top; digits = 3))
        (what, p.x, p.y, p.scale)
    end
end
const CASES = [
    raw"$x$", raw"$x^2$", raw"$x_1^2$", raw"$\frac{1}{2}$", raw"$\frac{a+b}{c-d}$", raw"$\sqrt{x}$", raw"$\sqrt{x^2 + y^2}$",
    raw"$\sqrt{\frac{a}{b}}$", raw"$\sum_{i=0}^{n} i^2$", raw"$\int_0^\infty e^{-x^2} dx$", raw"$\left(\frac{a}{b}\right)$",
    raw"$\left[\sum_i x_i\right]$", raw"$\left\{ \frac{x}{y} \right\}$", raw"$\sin(x) + \cos\theta$", raw"$\lim_{x\to 0} f(x)$",
    raw"$\alpha\beta\gamma\delta\epsilon\varepsilon\phi\varphi\omega$", raw"$\Gamma\Delta\Theta\Omega$", raw"$\hat{x}\bar{y}\vec{v}\dot{q}\ddot{q}\tilde{n}$",
    raw"$\mathbb{R}^n \to \mathbb{C}$", raw"$\mathcal{L}\mathfrak{g}\mathscr{F}$", raw"$\mathbf{A}\mathrm{d}\mathit{x1}$", raw"$\text{if } x > 0$",
    raw"$\textbf{bold} \textit{it}$", raw"text only", raw"The value $x = 3$ is - small", raw"$f'(x) = f''(x)$", raw"$a, b; c. d!$",
    raw"$-1 - 2$", raw"$(-1)$", raw"$\overline{AB}$", raw"$\overline{x+y}$", raw"$x \leq y \geq z \neq w$", raw"$a \quad b \, c \! d$",
    raw"$\hbar\omega = E$", raw"$\partial_t u = \nabla^2 u$", raw"$e^{\frac{x}{2}}$", raw"$x^{y^{z}}$", raw"$x_{a_b}$", raw"$\frac{\frac{a}{b}}{c}$",
    raw"$\prod_{k=1}^{n}$", raw"$\oint_C$", raw"$\left|x\right|$", raw"$\left\| v \right\|$", raw"$\left\langle \psi \right\rangle$", raw"$\left<x\right>$",
    raw"one \\ two $x$", raw"$10^{3}$", raw"$10^{-3}$", raw"$2.5 \times 10^{4}$", raw"$\sqrt{2}$", raw"$\sqrt{gy}$", raw"$\sqrt{\sum_i^n x}$",
    raw"$\max_i x_i$", raw"$\log_{10} x$", raw"$\exp\left(-\frac{(x-\mu)^2}{2\sigma^2}\right)$", raw"$|x|$", raw"$\{a\}$", raw"$\Re z$", raw"$\infty$",
    raw"$x~y$", raw"$\frac{1}{\sqrt{2\pi}}$", raw"$\vec{F} = m\vec{a}$", raw"$A_{ij}^{kl}$", raw"$\hat{\theta}$", raw"$\sigma_x^2$", raw"$1/2$",
    raw"$\bigcup_{i} A_i \cap B$", raw"$n \in \mathbb{N}$", raw"$\pm\mp\cdot\times\div$", raw"$\rightarrow \Rightarrow \mapsto$", raw"$\_ \% \$ \# \&$",
    raw"$\unknownness$", raw"$\frac{x$", raw"$x}$", raw"$x^2^3$", raw"$\left(x$", raw"${}^{14}C$", raw"$f_{\text{max}}$", raw"$\text{α β}$", "\$α + β ≤ ∑\$",
    raw"$\sin^2 x$", raw"$\sin^2(x)$", raw"$\frac{dy}{dx}$", raw"$gjpqy$", raw"$fff$", raw"$ABCDEFGHIJKLMNOPQRSTUVWXYZ$", raw"$abcdefghijklmnopqrstuvwxyz$",
    raw"$\int\int f$", raw"$\int_{a}^{b}\frac{1}{x}dx$", raw"$x_{n+1} = r x_n (1 - x_n)$", raw"$\mathbf{x}_i^\top$", raw"$\left(\sum\right)$",
    raw"$\sqrt{abc}$", raw"$\sqrt{A}$", raw"$\sqrt{\sqrt{x}}$", raw"$a:b$", raw"$x=1$", raw"$ $", raw"$$",
]
bad = 0
function check(s; quiet = false)
    a = try; theirs(s); catch; nothing; end
    b = try; ours(s); catch e; e isa ArgumentError ? nothing : (println("ERROR ", repr(s), " ", e); 0); end
    same = a === nothing ? b === nothing : b isa Vector && length(a) == length(b) && all(zip(a, b)) do (p, q)
        p[1] == q[1] && all(abs(p[i] - q[i]) < 2.0e-3 for i in 2:4)
    end
    same && return true
    quiet || println("DIFFERS ", s, "\n   Makie ", a === nothing ? "error" : first([(p, q) for (p, q) in Iterators.zip(a, b isa Vector ? b : a) if p[1] != q[1] || any(abs(p[i] - q[i]) >= 2.0e-3 for i in 2:4)], 2), " n=", a === nothing ? 0 : length(a), "/", b isa Vector ? length(b) : b)
    return false
end
bad = count(!check, CASES)
println("cases: ", length(CASES) - bad, " of ", length(CASES), " match")

# Every command and character on its own, except those Makie's font has no glyph for.
hasglyph(c) = haskey(FAM.special_chars, c) || FT.glyph_index(fonts[1], c) != 0
char(e) = e isa T.TeXExpr ? (isempty(e.args) ? 'x' : char(first(e.args))) : e isa Char ? e : 'x'
missed = String[]
for (com, (e, n)) in T.command_definitions
    occursin(r"^\\([a-zA-Z]+|.)$", com) && !(com in ("\\glyph", "\\unicode", "\\fontfamily")) && hasglyph(char(e)) || continue
    s = "\$a" * com * (n == 0 ? " b\$" : "{x}"^n * "\$")
    check(s; quiet = true) || push!(missed, com)
end
println("commands: ", length(missed), " differ: ", first(join(sort(missed), " "), 1500))
chars = [c for c in keys(T.symbol_to_canonical.dict) if hasglyph(c) && !(c in "\\{}\$_^'%")]
odd = [c for c in chars if !check("\$a$(c)b\$"; quiet = true)]
println("characters: ", length(odd), " of ", length(chars), " differ: ", first(join(sort(odd)), 300))
exit(bad > 0)
