# Builds the same axes in live Makie and in WasmMakie, then compares limits,
# tick values, tick labels, minor ticks and layout protrusions.
#   julia --project=<env with CairoMakie + WasmMakie> reftests/check_axis_layout.jl [part] [nparts]
import CairoMakie, WasmMakie
const M, W = CairoMakie.Makie, WasmMakie
const PART, NPARTS = length(ARGS) == 2 ? parse.(Int, ARGS) : (1, 1)

plain(x) = String(x)
plain(x::M.RichText) = join(plain.(x.children))
near(a, b; tol = 1.0e-6) = length(a) == length(b) &&
    all(isapprox.(a, b; rtol = 1.0e-5, atol = tol))

xs = [1.0, 2.0, 3.0, 4.0]
# name => P -> (kwargs, xdata, ydata); P is the package (Makie or WasmMakie)
CASES = [
    "default" => P -> ((;), xs, [2.0, 5.0, 3.0, 9.0]),
    "empty" => P -> ((;), nothing, nothing),
    "flat y=3" => P -> ((;), xs, fill(3.0, 4)),
    "flat y=0" => P -> ((;), xs, fill(0.0, 4)),
    "titles" => P -> ((; title = "T", subtitle = "S", xlabel = "x", ylabel = "y", titlegap = 9, subtitlegap = 3), xs, xs),
    "multiline title" => P -> ((; title = "A\nB", titlelineheight = 1.3), xs, xs),
    "sizes" => P -> ((; xticksize = 9, yticksize = 2, xticklabelpad = 6, ylabelpadding = 11, xlabel = "x", ylabel = "y", xticklabelsize = 20), xs, xs),
    "tickalign" => P -> ((; xtickalign = 1, ytickalign = 0.5), xs, xs),
    "hidden" => P -> ((; xticksvisible = false, yticklabelsvisible = false, ylabel = "y"), xs, xs),
    "rot small" => P -> ((; xticklabelrotation = 0.5, yticklabelrotation = -0.4), xs, 1000 .* xs),
    "rot 90" => P -> ((; xticklabelrotation = pi / 2, yticklabelrotation = pi / 2), xs, 1000 .* xs),
    "label rotation" => P -> ((; xlabel = "long label", ylabel = "long label", ylabelrotation = 0, xlabelrotation = 0.3), xs, xs),
    "positions" => P -> ((; xaxisposition = :top, yaxisposition = :right, title = "T", xlabel = "x", ylabel = "y"), xs, xs),
    "ticklabelspace" => P -> ((; yticklabelspace = 60.0, xticklabelspace = 40.0), xs, xs),
    "spinewidth" => P -> ((; spinewidth = 5), xs, xs),
    "minor 5" => P -> ((; xminorticks = P.IntervalsBetween(5), xminorticksvisible = true, yminorticksvisible = true, yminorticks = P.IntervalsBetween(3, false)), xs, xs),
    "minor values" => P -> ((; xminorticks = [1.1, 1.7, 9.0], xminorticksvisible = true), xs, xs),
    "log10" => P -> ((; yscale = log10, yminorticksvisible = true, yminorticks = P.IntervalsBetween(9)), xs, [1.0, 10.0, 1.0e3, 1.0e5]),
    "log10 narrow" => P -> ((; yscale = log10), xs, [1.0, 2.0, 3.0, 5.0]),
    "log2" => P -> ((; xscale = log2), [1.0, 8.0, 64.0, 1024.0], xs),
    "ln" => P -> ((; xscale = log), [1.0, 8.0, 64.0, 1024.0], xs),
    "log empty" => P -> ((; xscale = log10, yscale = log2), nothing, nothing),
    "sqrt" => P -> ((; yscale = sqrt), xs, [0.5, 4.0, 9.0, 30.0]),
    "sqrt empty" => P -> ((; yscale = sqrt), nothing, nothing),
    "pseudolog10" => P -> ((; yscale = P.pseudolog10), xs, [-1000.0, 0.0, 10.0, 1.0e4]),
    "pseudolog10 one sided" => P -> ((; yscale = P.pseudolog10), xs, [20.0, 200.0, 3000.0, 1.0e6]),
    "symlog" => P -> ((; yscale = P.Symlog10(1.0)), xs, [-1.0e4, -1.0, 5.0, 1.0e5]),
    "symlog asym" => P -> ((; yscale = P.Symlog10(-10.0, 1.0; linscale = 2)), xs, [-1.0e4, -1.0, 5.0, 1.0e5]),
    "symlog linear" => P -> ((; yscale = P.Symlog10(100.0)), xs, xs),
    "logit" => P -> ((; yscale = P.logit), xs, [0.05, 0.4, 0.6, 0.95]),
    "asinh" => P -> ((; yscale = P.AsinhScale(0.5)), xs, xs),
    "linear ticks" => P -> ((; xticks = P.LinearTicks(7), yticks = P.LinearTicks(3)), xs, 37 .* xs),
    "wilkinson" => P -> ((; xticks = P.WilkinsonTicks(8), yticks = P.WilkinsonTicks(3; k_min = 2, k_max = 4)), xs, 37 .* xs),
    "multiples" => P -> ((; xticks = P.MultiplesTicks(5, pi, "π"), yticks = P.MultiplesTicks(4, 2.0, "u"; strip_zero = true)), [0.0, 5.0, 12.0, 14.0], xs .- 2),
    "angular" => P -> ((; xticks = P.AngularTicks(180 / pi, "°"), yticks = P.AngularTicks(1, " rad")), [0.0, 1.0, 5.0, 6.2], 0.01 .* xs),
    "logticks" => P -> ((; yscale = log10, yticks = P.LogTicks(P.LinearTicks(4))), xs, [1.0, 10.0, 1.0e3, 1.0e5]),
    "values" => P -> ((; xticks = [1, 2.5, 90], yticks = ([1, 3], ["one", "three"])), xs, xs),
    "tickformat" => P -> ((; xtickformat = "{:.2f} ms", ytickformat = "<{:.0f}>"), xs, xs),
    "margins" => P -> ((; xautolimitmargin = (0.0, 0.3), yautolimitmargin = (0.2, 0.1)), xs, xs),
    "limits" => P -> ((; limits = (0, nothing, nothing, 7)), xs, xs),
    "limits pair" => P -> ((; limits = ((-2, 5), nothing)), xs, xs),
    "large values" => P -> ((;), xs, 1.0e7 .* xs),
    "small values" => P -> ((;), 1.0e-7 .* xs, 1.0e-4 .* xs),
    "negative" => P -> ((;), -1 .* xs, [-0.5, 0.25, 0.125, 0.0]),
]

function sample(P, kw, x, y)
    fig = P.Figure(; size = (600, 450))
    ax = P.Axis(fig[1, 1]; kw...)
    x === nothing || P.lines!(ax, x, y)
    return fig, ax
end

# Makie keeps out-of-range minor values here and drops them when positioning.
shown(v, lo, hi) = sort(filter(x -> lo <= x <= hi, Float64.(v)))

function compare()
    checked = 0
    bad = 0
    for (i, (name, case)) in enumerate(CASES)
        mod1(i, NPARTS) == PART || continue
        checked += 1
        fig, m = sample(M, case(M)...)
        M.update_state_before_display!(fig)
        r = W.resolve_axis(sample(W, case(W)...)[2])
        lims = m.finallimits[]
        mlims = (lims.origin[1], lims.origin[1] + lims.widths[1], lims.origin[2], lims.origin[2] + lims.widths[2])
        p = m.layoutobservables.protrusions[]
        rows = [
            ("limits", mlims, (r.xmin, r.xmax, r.ymin, r.ymax), 1.0e-9),
            ("xticks", m.xaxis.tickvalues[], r.xticks, 1.0e-9),
            ("yticks", m.yaxis.tickvalues[], r.yticks, 1.0e-9),
            ("protrusions l,r,b,t", (p.left, p.right, p.bottom, p.top), (r.prot.l, r.prot.r, r.prot.b, r.prot.t), 0.01),
        ]
        m.xminorticksvisible[] && push!(rows, ("xminor", shown(m.xaxis.minortickvalues[], mlims[1], mlims[2]), sort(r.x.minor), 1.0e-6))
        m.yminorticksvisible[] && push!(rows, ("yminor", shown(m.yaxis.minortickvalues[], mlims[3], mlims[4]), sort(r.y.minor), 1.0e-6))
        problems = String[]
        for (what, a, b, tol) in rows
            near(a, b; tol) || push!(problems, "$what\n      Makie $(round.(collect(a); sigdigits = 7))\n      ours  $(round.(collect(b); sigdigits = 7))")
        end
        for (what, a, b) in (("xlabels", m.xaxis.ticklabels[], r.xticklabels), ("ylabels", m.yaxis.ticklabels[], r.yticklabels))
            ma, wb = plain.(a), [l.text * l.sup for l in b]
            ma == wb || push!(problems, "$what\n      Makie $ma\n      ours  $wb")
        end
        isempty(problems) || (bad += 1; println("DIFFERS $name\n    ", join(problems, "\n    ")))
    end
    println(bad == 0 ? "OK" : "FAILED", ": $checked axis configurations compared, $bad differ")
    return bad
end
exit(compare() == 0 ? 0 : 1)
