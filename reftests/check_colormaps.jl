# Compares every named colormap with Makie's: same number of colors, each within one level of 255.
# Run: julia --project=<env with CairoMakie and WasmMakie> reftests/check_colormaps.jl
import CairoMakie, WasmMakie
const Makie = CairoMakie.Makie
using .Makie.Colors
function check()
    names = sort(unique(string.(collect(Makie.all_gradient_names))))
    bad = 0
    for name in names
        a = Makie.to_colormap(Symbol(name))
        b = WasmMakie.to_colormap(Symbol(name))
        off = length(a) == length(b) ? maximum(
            maximum(abs.(clamp.((red(x), green(x), blue(x)), 0, 1) .- y[1:3])) for (x, y) in zip(a, b)
        ) : Inf
        off <= 1.51 / 255 && continue
        bad += 1
        println(name, ": ", length(a), " and ", length(b), " colors, difference ", 255 * off)
    end
    println(length(names), " colormaps, ", bad, " differ")
    return bad
end
exit(check() == 0 ? 0 : 1)
