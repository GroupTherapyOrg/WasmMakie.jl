# The figures of `plot_cases.jl` and how to build them. Used by `check_plots.jl`, which compares them
# with CairoMakie, and by the tests, which draw them without it. Needs a `LOOSE` dictionary.
module W; using WasmMakie, Dates, Unitful; import LaTeXStrings; import WasmMakie.SpecApi as S; const GeometryBasics = WasmMakie; end

const SETUP = quote
    CLOUD = [Point2f(sqrt(-2 * log(mod(0.5 + k * 0.7548776662, 1))) * cospi(2 * mod(0.5 + k * 0.5698402910, 1)) * (1 + k % 2),
        sqrt(-2 * log(mod(0.5 + k * 0.7548776662, 1))) * sinpi(2 * mod(0.5 + k * 0.5698402910, 1))) for k in 1:20000]
    x = collect(0.0:0.5:5.0)
    y = sin.(x)
    g = [1, 1, 1, 1, 2, 2, 2, 2, 2]
    v = [1.0, 2, 3, 9, 2, 3, 4, 5, 2.5]
    u1 = [mod(0.5 + k * 0.7548776662, 1) for k in 1:60]
    u2 = [mod(0.5 + k * 0.5698402910, 1) for k in 1:60]
    z = [sin(a) * cos(b) for a in 0:0.3:3, b in 0:0.4:3]
end
const CASES = Pair{String, Expr}[]
macro case(name, ex)
    return :(push!(CASES, $name => $(QuoteNode(ex))))
end
"A case drawn in a 3D axis. Triangles are drawn in a different way, so these allow more."
macro case3(name, ex)
    get!(LOOSE, name, 0.02)
    return :(push!(CASES, $name => $(QuoteNode(:(delete!(ax); ax = Axis3(f[1, 1]); $ex)))))
end
"A case drawn in a `PolarAxis` with the given attributes."
macro casep(name, attrs, ex)
    return :(push!(CASES, $name => $(QuoteNode(:(delete!(ax); ax = PolarAxis(f[1, 1]; $attrs...); $ex)))))
end
include("plot_cases.jl")

function figure(mod, ex)
    # Every case gets fresh data, a figure `f` and an axis `ax`.
    return Core.eval(mod, quote
        let
            $SETUP
            f = Figure(size = (400, 300))
            ax = Axis(f[1, 1])
            $ex
            f
        end
    end)
end
