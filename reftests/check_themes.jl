# Compares every leaf of Makie's built-in themes with ours:
#   julia --project=<env with CairoMakie + WasmMakie> reftests/check_themes.jl
import CairoMakie, WasmMakie
const M, W = CairoMakie.Makie, WasmMakie
rgba(c) = (x = M.to_color(c); Float64.((M.red(x), M.green(x), M.blue(x), M.alpha(x))))
near(a, b) = length(a) == length(b) && all(isapprox.(a, b; atol = 2e-3)) # 8-bit named colors
const SECTIONS = Dict(:Axis => :axis, :Axis3 => :axis3, :Legend => :legend, :Colorbar => :colorbar)
const BACKENDS = (:CairoMakie, :GLMakie, :WGLMakie, :RPRMakie, :SSAO)
kindname(::Val{K}) where {K} = K
same(K, w, m) = K === :Col ? near(w, rgba(m)) :
    K === :Sides ? near(w, m isa Real ? ntuple(_ -> Float64(m), 4) : Float64.(Tuple(m))) :
    K in (:Pair, :Direction) ? near(w, Float64.(Tuple(m))) : m isa Real ? isapprox(w, m; atol = 1e-6) :
    K === :Font ? (w.weight, w.italic) == (W.attr_convert(Val(K), m).weight, W.attr_convert(Val(K), m).italic) :
    K === :Dash ? w.code == W.attr_convert(Val(K), m).code : isequal(w, W.attr_convert(Val(K), m)) ||
    (w isa W.MarkerSpec && w.code == W.attr_convert(Val(K), m).code)
bad = 0; n = 0; unmapped = String[]
for t in (:MAKIE_DEFAULT_THEME, :theme_minimal, :theme_dark, :theme_black, :theme_light, :theme_ggplot2, :theme_latexfonts)
    mt = getfield(M, t); mt = mt isa M.Attributes ? mt : mt()
    ours = t === :MAKIE_DEFAULT_THEME ? W.default_theme() : getfield(W, t)()
    chk(name, K, w, m) = (global n += 1; same(K, w, m) || (global bad += 1; println("DIFFERS $t.$name Makie=$m ours=$w")))
    for (k, v0) in mt
        v = M.to_value(v0)
        if k in BACKENDS || k === :fonts; continue
        elseif k === :palette
            p = getfield(ours, :palette)
            for f in (:color, :patchcolor); global n += 1
                all(near.(getfield(p, f), rgba.(M.to_value(v[f])))) || (global bad += 1; println("DIFFERS $t.palette.$f")); end
        elseif haskey(SECTIONS, k) && v isa M.Attributes
            tab = getfield(ours, SECTIONS[k]); T = typeof(tab)
            for (a, x) in v
                x = M.to_value(x)
                if hasfield(T, a); chk("$k.$a", kindname(W.attr_kind(T, Val(a))), getfield(tab, a), x)
                elseif k === :Colorbar && a === :spinecolor; chk("$k.$a", :Col, tab.topspinecolor, x)
                else push!(unmapped, "$t.$k.$a"); end
            end
        elseif hasfield(W.ThemeGlobals, k); chk(k, kindname(W.attr_kind(W.ThemeGlobals, Val(k))), getfield(getfield(ours, :globals), k), v)
        else push!(unmapped, "$t.$k"); end
    end
end
println(bad == 0 ? "OK" : "FAILED", ": $n theme leaves compared, $bad differ"); println("NOT MODELLED: ", join(unmapped, " "))
exit(bad == 0 ? 0 : 1)
