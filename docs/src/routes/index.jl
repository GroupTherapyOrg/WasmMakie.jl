# routes/index.jl: WasmMakie.jl landing page.

() -> begin
    c(s) = Code(:class => "wm-code", s)

    cairo_swap_code = """using CairoMakie

fig = Figure(size = (720, 420))
ax = Axis(fig[1, 1]; title = "Damped Response", xlabel = "t", ylabel = "y")
ts = collect(range(0.0, 6.0; length = 120))
ys = exp.(-0.25 .* ts) .* sin.(3.0 .* ts)
err = 0.12 .+ 0.14 .* exp.(-0.25 .* ts)

band!(ax, ts, ys .- err, ys .+ err; color = (Cycled(1), 0.22))
lines!(ax, ts, ys; linewidth = 2.2, color = Cycled(1), label = "model")
hlines!(ax, [0.0]; color = (:gray, 0.65), linestyle = :dash)
axislegend(ax; position = :rt)

save("plot.png", fig)"""

    wasm_swap_code = """using WasmMakie

fig = Figure(size = (720, 420))
ax = Axis(fig[1, 1]; title = "Damped Response", xlabel = "t", ylabel = "y")
ts = collect(range(0.0, 6.0; length = 120))
ys = exp.(-0.25 .* ts) .* sin.(3.0 .* ts)
err = 0.12 .+ 0.14 .* exp.(-0.25 .* ts)

band!(ax, ts, ys .- err, ys .+ err; color = (Cycled(1), 0.22))
lines!(ax, ts, ys; linewidth = 2.2, color = Cycled(1), label = "model")
hlines!(ax, [0.0]; color = (:gray, 0.65), linestyle = :dash)
axislegend(ax; position = :rt)

save("plot.html", fig)"""

    hero_source = """import WasmMakie as WM
using WasmMakie: band!, heatmap!, hlines!, lines!, scatter!

function _select_hero_colormap(idx::Int64)::WM.ColormapSpec
    if idx == Int64(2)
        return WM.to_colormap_spec(:plasma)
    elseif idx == Int64(3)
        return WM.to_colormap_spec(:inferno)
    elseif idx == Int64(4)
        return WM.to_colormap_spec(:coolwarm)
    end
    return WM.to_colormap_spec(:viridis)
end

function _build_hero_figure(freq_i::Int64, damp_pct::Int64, cmap_i::Int64)
    freq = Float64(freq_i)
    damp = Float64(damp_pct) / 100.0
    cmap = _select_hero_colormap(cmap_i)

    fig = WM.Figure(size = (960.0, 380.0))

    ax1 = WM.Axis(
        fig[1, 1];
        title = "Damped Signal & Confidence Band",
        xlabel = "t",
        ylabel = "Response",
    )

    n = Int64(120)
    ts = Float64[]
    ys = Float64[]
    lo = Float64[]
    hi = Float64[]
    i = Int64(0)
    while i < n
        t = Float64(i) / Float64(n - Int64(1)) * 6.0
        env = exp(-damp * t)
        y = env * sin(freq * t)
        err = 0.12 + 0.14 * env
        push!(ts, t)
        push!(ys, y)
        push!(lo, y - err)
        push!(hi, y + err)
        i = i + Int64(1)
    end

    sx = Float64[]
    sy = Float64[]
    ns = Int64(14)
    j = Int64(0)
    while j < ns
        t = 0.25 + Float64(j) / Float64(ns - Int64(1)) * 5.5
        y = exp(-damp * t) * sin(freq * t)
        push!(sx, t)
        push!(sy, y)
        j = j + Int64(1)
    end

    band!(ax1, ts, lo, hi; color = (WM.Cycled(1), 0.22))
    lines!(ax1, ts, ys; linewidth = 2.2, color = WM.Cycled(1), label = "model")
    scatter!(ax1, sx, sy; markersize = 7.0, color = WM.Cycled(2), label = "samples")
    hlines!(ax1, [0.0]; color = (:gray, 0.65), linestyle = :dash)
    WM.axislegend(ax1; position = :rt)

    ax2 = WM.Axis(fig[1, 2]; title = "2D Interference Field", xlabel = "x", ylabel = "y")

    nx = Int64(28)
    ny = Int64(20)
    xh = Float64[]
    ex = Int64(0)
    while ex <= nx
        push!(xh, Float64(ex) / Float64(nx) * 6.283185307179586)
        ex = ex + Int64(1)
    end
    yh = Float64[]
    ey = Int64(0)
    while ey <= ny
        push!(yh, Float64(ey) / Float64(ny) * 3.141592653589793)
        ey = ey + Int64(1)
    end

    vals = Float64[]
    cy = Int64(0)
    while cy < ny
        y = (Float64(cy) + 0.5) / Float64(ny) * 3.141592653589793
        cx = Int64(0)
        while cx < nx
            x = (Float64(cx) + 0.5) / Float64(nx) * 6.283185307179586
            r = sqrt((x - 3.141592653589793)^2 + (y - 1.5707963267948966)^2)
            push!(vals, exp(-damp * 0.45 * r) * sin(freq * 0.5 * x) * cos(freq * 0.5 * y))
            cx = cx + Int64(1)
        end
        cy = cy + Int64(1)
    end

    hm = heatmap!(ax2, xh, yh, vals, nx, ny; colormap = cmap)
    WM.Colorbar(fig[1, 3], hm; label = "Field")

    return fig
end

@island hydrate = :eager function HeroPlot()
    freq, set_freq = create_signal(Int64(3))
    damp_pct, set_damp_pct = create_signal(Int64(25))
    cmap_idx, set_cmap_idx = create_signal(Int64(1))

    create_effect(
        () -> begin
            fig = _build_hero_figure(freq(), damp_pct(), cmap_idx())
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    return Div(
        Canvas(:width => 960, :height => 380),
        Button(:on_click => () -> set_freq(max(Int64(1), freq() - Int64(1))), "-"),
        Span(freq),
        Button(:on_click => () -> set_freq(min(Int64(8), freq() + Int64(1))), "+"),
        Button(:on_click => () -> set_damp_pct(max(Int64(5), damp_pct() - Int64(10))), "-"),
        Span(damp_pct),
        Button(
            :on_click => () -> set_damp_pct(min(Int64(75), damp_pct() + Int64(10))),
            "+",
        ),
        Button(:on_click => () -> set_cmap_idx(Int64(1)), "viridis"),
        Button(:on_click => () -> set_cmap_idx(Int64(2)), "plasma"),
        Button(:on_click => () -> set_cmap_idx(Int64(3)), "inferno"),
        Button(:on_click => () -> set_cmap_idx(Int64(4)), "coolwarm"),
    )
end"""

    orbit3d_source = """using WasmMakie

fig = Figure(size = (880, 480))
ax = Axis3(
    fig[1, 1];
    title = "Interactive 3D Wave Surface",
    xlabel = "x",
    ylabel = "y",
    zlabel = "sinc(r)",
    azimuth = 1.275 * pi,
    elevation = pi / 8,
    perspectiveness = 0.25,
)

xs = collect(range(-6.0, 6.0; length = 25))
ys = collect(range(-6.0, 6.0; length = 25))
zs = [let r = sqrt(x^2 + y^2); r == 0.0 ? 1.0 : sin(r) / r end for x in xs, y in ys]

sf = surface!(ax, xs, ys, zs; colormap = :viridis)
wireframe!(ax, xs, ys, zs; color = (:black, 0.22), linewidth = 0.6)
Colorbar(fig[1, 2], sf; label = "Amplitude")

save("sombrero3d.html", fig)"""

    return Div(
        :class => "space-y-16",
        # Hero
        Section(
            :class => "space-y-6 pt-2 max-w-3xl",
            Div(
                :class => "flex flex-wrap items-center gap-2",
                Span(:class => "wm-badge wm-badge-accent", "v0.3.0"),
                Span(:class => "wm-badge wm-badge-accent", "3D Axis3"),
                Span(:class => "wm-badge", "WasmTarget v0.7"),
                Span(:class => "wm-badge", "Julia 1.12 / 1.13"),
            ),
            H1(
                :class => "wm-display text-4xl sm:text-5xl lg:text-[3.35rem]",
                "CairoMakie 2D & 3D plots, compiled to WebAssembly.",
            ),
            P(
                :class => "wm-lede max-w-2xl",
                "WasmMakie.jl implements Makie's 2D ",
                c("Axis"),
                " and 3D ",
                c("Axis3"),
                " plotting APIs in pure Julia and compiles directly to WasmGC and HTML Canvas2D. Swap one import line, keep your ",
                c("Figure"),
                ", recipes, colormaps, legends, and ",
                c("Colorbar"),
                " code, and run interactive 2D and drag-to-orbit 3D plots in any browser with no Julia server and no Three.js.",
            ),
            Div(
                :class => "flex flex-wrap items-center gap-3 pt-1",
                A(
                    :href => docs_href("/getting-started/"),
                    :class => "wm-btn wm-btn-primary",
                    "Get Started",
                ),
                A(
                    :href => docs_href("/gallery/"),
                    :class => "wm-btn",
                    "Interactive Gallery",
                ),
                A(
                    :href => "https://docs.makie.org/",
                    :target => "_blank",
                    :rel => "noopener noreferrer",
                    :class => "wm-btn",
                    "CairoMakie / Makie Docs ↗",
                ),
            ),
        ),
        # Live WasmGC Hero Plot (2D)
        Section(
            :class => "space-y-3",
            Div(
                :class => "flex flex-wrap items-baseline justify-between gap-2",
                P(
                    :class => "text-xs font-mono uppercase tracking-wider wm-muted",
                    "Live WasmGC Canvas2D (compiled Julia, zero server)",
                ),
                P(
                    :class => "text-xs wm-muted",
                    "Click any control to recompute layout, ticks, colormap LUTs, and Canvas2D draw calls in the browser.",
                ),
            ),
            HeroPlot(),
            Details(
                :class => "wm-source",
                Summary(
                    Span("View Julia source for this live plot"),
                    Span(:class => "text-xs wm-muted", "HeroPlot.jl"),
                ),
                CodeBlock(hero_source; lang = "julia", scroll = true),
            ),
        ),
        # Live Interactive 3D Axis3 Spotlight
        Section(
            :class => "space-y-3",
            Div(
                :class => "flex flex-wrap items-baseline justify-between gap-2",
                P(
                    :class => "text-xs font-mono uppercase tracking-wider wm-muted",
                    "New in v0.3.0 · Interactive 3D Axis3 in Pure Julia WasmGC (zero Three.js)",
                ),
                P(
                    :class => "text-xs wm-muted",
                    "Drag directly on the canvas to orbit in 3D, scroll to zoom, or toggle the wireframe overlay.",
                ),
            ),
            Orbit3DWave(),
            Details(
                :class => "wm-source",
                Summary(
                    Span("View Julia source for this 3D surface"),
                    Span(:class => "text-xs wm-muted", "Orbit3DWave.jl"),
                ),
                CodeBlock(orbit3d_source; lang = "julia"),
            ),
        ),
        # Drop-in Swap from CairoMakie
        Section(
            :class => "space-y-5",
            Div(
                :class => "space-y-2 max-w-3xl",
                H2(:class => "wm-h2", "Drop-in swap from CairoMakie"),
                P(
                    :class => "wm-prose",
                    "WasmMakie follows Makie's 2D and 3D APIs closely so you do not need to learn a new plotting library. For general plotting syntax, layout guides, and attribute reference, read the official ",
                    A(
                        :href => "https://docs.makie.org/",
                        :target => "_blank",
                        :rel => "noopener noreferrer",
                        :class => "wm-link",
                        "Makie documentation",
                    ),
                    ". These docs focus strictly on what is specific to compiling and embedding plots with WasmMakie.",
                ),
            ),
            Div(
                :class => "grid grid-cols-1 lg:grid-cols-2 gap-5",
                CodePanel("CairoMakie.jl", "Desktop / PNG / PDF", cairo_swap_code),
                CodePanel("WasmMakie.jl", "Browser Canvas2D / WasmGC", wasm_swap_code),
            ),
        ),
        # Two Output Modes
        Section(
            :class => "space-y-5",
            Div(
                :class => "space-y-2 max-w-3xl",
                H2(:class => "wm-h2", "Two ways to ship a figure"),
                P(
                    :class => "wm-prose",
                    "Use the same ",
                    c("Figure"),
                    " code for both static documents and reactive browser apps.",
                ),
            ),
            Div(
                :class => "grid grid-cols-1 md:grid-cols-2 gap-5",
                Div(
                    :class => "wm-card p-6 space-y-3",
                    Div(
                        :class => "flex items-center justify-between gap-2",
                        H3(:class => "wm-h3", "1. Static HTML Replay"),
                        Span(:class => "wm-badge", "Zero Wasm"),
                    ),
                    P(
                        :class => "wm-prose text-sm",
                        "Call ",
                        c("save(\"plot.html\", fig)"),
                        " or ",
                        c("html_snippet(fig; hidpi = true)"),
                        " to record the Canvas2D command stream and bundle the lightweight replayer and fonts into one self-contained HTML fragment. Ideal for reports, static docs, and ",
                        c("MIME\"text/html\""),
                        " display.",
                    ),
                ),
                Div(
                    :class => "wm-card p-6 space-y-3",
                    Div(
                        :class => "flex items-center justify-between gap-2",
                        H3(:class => "wm-h3", "2. Live Compiled WasmGC"),
                        Span(:class => "wm-badge wm-badge-accent", "Interactive"),
                    ),
                    P(
                        :class => "wm-prose text-sm",
                        "Compile any plotting function with ",
                        c("compile_figure"),
                        " or a Therapy ",
                        c("@island"),
                        " using ",
                        c("render!(fig, WasmCtx())"),
                        ". Data computation, tick finding, layout solving, and all 72 Canvas2D calls execute client-side inside WasmGC.",
                    ),
                ),
            ),
        ),
        # GroupTherapy Stack Overview
        Section(
            :class => "space-y-5",
            Div(
                :class => "flex flex-wrap items-end justify-between gap-3",
                Div(
                    :class => "space-y-2 max-w-2xl",
                    H2(:class => "wm-h2", "Built for the GroupTherapy stack"),
                    P(
                        :class => "wm-prose",
                        "WasmMakie stays host-agnostic (depending only on ",
                        c("WasmTarget"),
                        " v0.7 and ",
                        c("Base64"),
                        ") and plugs cleanly into every layer of the stack.",
                    ),
                ),
                A(
                    :href => docs_href("/stack/"),
                    :class => "wm-btn wm-btn-sm",
                    "Read Stack Guide →",
                ),
            ),
            Div(
                :class => "grid grid-cols-1 md:grid-cols-3 gap-5",
                Div(
                    :class => "wm-card p-6 space-y-2.5",
                    Div(
                        :class => "flex items-center justify-between gap-2",
                        H3(:class => "wm-h3", "WasmTarget.jl"),
                        Span(:class => "wm-badge", "v0.7.0"),
                    ),
                    P(
                        :class => "wm-prose text-sm",
                        "Compiles plotting kernels plus pure-Julia ",
                        c("LinearAlgebra"),
                        ", ",
                        c("Random"),
                        ", and ",
                        c("StatsBase"),
                        " directly to WasmGC with passive ",
                        c("array.new_data"),
                        " LUTs and ",
                        c("WasmMakie.js_glue()"),
                        ".",
                    ),
                ),
                Div(
                    :class => "wm-card p-6 space-y-2.5",
                    Div(
                        :class => "flex items-center justify-between gap-2",
                        H3(:class => "wm-h3", "Therapy.jl"),
                        Span(:class => "wm-badge", "v0.4.0"),
                    ),
                    P(
                        :class => "wm-prose text-sm",
                        "Reactive ",
                        c("@island"),
                        " plots driven by ",
                        c("create_signal"),
                        " and ",
                        c("create_effect"),
                        ", streaming external ",
                        c(".wasm"),
                        " modules, and lazy ",
                        c("hydrate = :visible"),
                        " loading.",
                    ),
                ),
                Div(
                    :class => "wm-card p-6 space-y-2.5",
                    Div(
                        :class => "flex items-center justify-between gap-2",
                        H3(:class => "wm-h3", "Snapshot.jl"),
                        Span(:class => "wm-badge", "Notebooks"),
                    ),
                    P(
                        :class => "wm-prose text-sm",
                        "Exports interactive Pluto notebook plots into standalone, zero-server client-side WasmGC bundles using the same flicker-free ",
                        c("OffscreenCanvas"),
                        " presenter.",
                    ),
                ),
            ),
        ),
    )
end
