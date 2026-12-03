# routes/getting-started/index.jl: Install, CairoMakie 2D parity, concrete-type tips, and scope.

() -> begin
    c(s) = Code(:class => "wm-code", s)

    sections = Tuple{
        String,
        String,
    }[
        ("install", "Install"),
        ("cairo-drop-in", "Drop-in from CairoMakie"),
        ("static-and-wasm", "Static HTML vs WasmGC"),
        ("axis3-3d", "3D Axis3 Engine"),
        ("parity-surface", "CairoMakie 2D & 3D Parity"),
        ("concrete-types", "Concrete-Type Tips"),
        ("out-of-scope", "Out of Scope"),
    ]

    install_code = """using Pkg
Pkg.add("WasmMakie")"""

    static_code = """using WasmMakie

fig = Figure(size = (640, 420))
ax = Axis(fig[1, 1]; title = "Damped Sine", xlabel = "t", ylabel = "y")
xs = collect(range(0.0, 10.0; length = 200))
ys = exp.(-0.2 .* xs) .* sin.(2.0 .* xs)
lines!(ax, xs, ys; linewidth = 2.2)

# Save a standalone HTML page
save("plot.html", fig)

# Or generate an embeddable HTML fragment (set fonts = false after the first plot on a page)
snippet = html_snippet(fig; hidpi = true)"""

    axis3_code = """using WasmMakie

fig = Figure(size = (640, 460))
ax = Axis3(fig[1, 1]; title = "Sombrero Wave", xlabel = "x", ylabel = "y", zlabel = "z")
xs = collect(range(-4.0, 4.0; length = 35))
ys = collect(range(-4.0, 4.0; length = 35))
zs = [let r = sqrt(x^2 + y^2); r == 0.0 ? 1.0 : sin(r) / r end for x in xs, y in ys]

sf = surface!(ax, xs, ys, zs; colormap = :viridis)
wireframe!(ax, xs, ys, zs; color = (:black, 0.22), linewidth = 0.6)
Colorbar(fig[1, 2], sf; label = "sinc(r)")

save("sombrero3d.html", fig)"""

    wasm_code = """using WasmMakie

function draw_wave()
    fig = Figure(size = (640.0, 420.0))
    ax = Axis(fig[1, 1]; title = "Live WasmGC Plot", xlabel = "x", ylabel = "sin(x)")
    xs = collect(range(0.0, 2pi; length = 120))
    lines!(ax, xs, sin.(xs); color = :steelblue, linewidth = 2.5)
    render!(fig, WasmCtx())
    return nothing
end

wasm_bytes = compile_figure(draw_wave, ())
html = "<!doctype html><html><body>" *
    wasm_html_snippet(wasm_bytes, "draw_wave"; width = 640, height = 420) *
    "</body></html>"
write("live_plot.html", html)"""

    concrete_code = """import WasmMakie as WM
using WasmMakie: heatmap!, lines!

function draw_field(freq::Int64)
    f = Float64(freq)
    fig = WM.Figure(size = (640.0, 360.0))

    ax1 = WM.Axis(fig[1, 1]; title = "Wave", xlabel = "x", ylabel = "y")
    xs = Float64[]
    ys = Float64[]
    n = Int64(100)
    i = Int64(0)
    while i < n
        x = Float64(i) / Float64(n - Int64(1)) * 6.283185307179586
        push!(xs, x)
        push!(ys, sin(f * x))
        i = i + Int64(1)
    end
    lines!(ax1, xs, ys; color = WM.Cycled(1), linewidth = 2.0)

    ax2 = WM.Axis(fig[1, 2]; title = "Field", xlabel = "x", ylabel = "y")
    nx = Int64(24)
    ny = Int64(16)
    ex = collect(range(0.0, 6.283185307179586; length = nx + Int64(1)))
    ey = collect(range(0.0, 3.141592653589793; length = ny + Int64(1)))
    vals = Float64[]
    col = Int64(0)
    while col < ny
        row = Int64(0)
        while row < nx
            push!(
                vals,
                sin(f * Float64(row) / Float64(nx)) * cos(Float64(col) / Float64(ny)),
            )
            row = row + Int64(1)
        end
        col = col + Int64(1)
    end
    hm = heatmap!(ax2, ex, ey, vals, nx, ny; colormap = :viridis)
    WM.Colorbar(fig[1, 3], hm)

    WM.render!(fig, WM.WasmCtx())
    return nothing
end"""

    body = Div(
        :class => "space-y-12",
        # Header
        Div(
            :class => "space-y-3",
            H1(:class => "wm-display text-3xl sm:text-4xl", "Getting Started & Parity"),
            P(
                :class => "wm-lede",
                "Install WasmMakie, swap over from CairoMakie for both 2D Axis and 3D Axis3 scenes, check supported recipes, and keep compiled browser plots concretely typed.",
            ),
        ),
        # 1. Install
        Section(
            :class => "space-y-4",
            H2(:id => "install", :class => "wm-h2", "Install"),
            P(
                :class => "wm-prose",
                "WasmMakie.jl is registered in Julia's General registry. It requires Julia 1.12 or 1.13 and depends only on ",
                c("WasmTarget"),
                " v0.7 and ",
                c("Base64"),
                ".",
            ),
            CodeBlock(install_code; lang = "julia"),
        ),
        # 2. Drop-in from CairoMakie
        Section(
            :class => "space-y-4",
            H2(:id => "cairo-drop-in", :class => "wm-h2", "Drop-in from CairoMakie"),
            P(
                :class => "wm-prose",
                "Replace ",
                c("using CairoMakie"),
                " with ",
                c("using WasmMakie"),
                ". Your ",
                c("Figure"),
                ", ",
                c("Axis"),
                ", ",
                c("Axis3"),
                ", nested ",
                c("GridLayout"),
                ", ",
                c("Colorbar"),
                ", ",
                c("Legend"),
                ", ",
                c("axislegend"),
                ", ",
                c("Label"),
                ", ",
                c("Theme"),
                ", and 2D / 3D plot recipes use the same names, defaults, and keyword arguments.",
            ),
            Div(
                :class => "wm-note",
                Strong(
                    :class => "text-[var(--text)]",
                    "Looking for general Makie plotting docs? ",
                ),
                "WasmMakie intentionally does not duplicate Makie's full reference manual. For layout tutorials, axis attributes, tick formatting, themes, and recipe arguments, refer directly to ",
                A(
                    :href => "https://docs.makie.org/",
                    :target => "_blank",
                    :rel => "noopener noreferrer",
                    :class => "wm-link",
                    "docs.makie.org (CairoMakie / Makie)",
                ),
                ".",
            ),
        ),
        # 3. Static HTML vs WasmGC
        Section(
            :class => "space-y-5",
            H2(:id => "static-and-wasm", :class => "wm-h2", "Static HTML vs WasmGC"),
            P(
                :class => "wm-prose",
                "For static pages, reports, or notebooks, ",
                c("save(\"plot.html\", fig)"),
                " and ",
                c("html_snippet(fig; hidpi = true)"),
                " record the Canvas2D draw stream on the host and bundle the small JS replayer and fonts into plain HTML:",
            ),
            CodeBlock(static_code; lang = "julia"),
            P(
                :class => "wm-prose",
                "For client-side recomputation in the browser, compile your plotting function with ",
                c("compile_figure"),
                " and embed the resulting WasmGC bytes with ",
                c("wasm_html_snippet"),
                ":",
            ),
            CodeBlock(wasm_code; lang = "julia"),
        ),
        # 4. 3D Axis3 Engine
        Section(
            :class => "space-y-4",
            H2(:id => "axis3-3d", :class => "wm-h2", "3D Axis3 Engine"),
            P(
                :class => "wm-prose",
                "Starting in v0.3.0, ",
                c("Axis3"),
                " is a first-class pure-Julia 3D engine compiled directly to WasmGC and HTML Canvas2D with zero external 3D JavaScript libraries. It follows Makie v0.24's exact ",
                c("azimuth"),
                ", ",
                c("elevation"),
                ", ",
                c("perspectiveness"),
                ", ",
                c("aspect"),
                ", and ",
                c("viewmode"),
                " projection math, with z-buffered Blinn-Phong surface shading, depth-tested vector wireframes, 3D curves, 3D scatter markers, indexed meshes, and full ",
                c("GridLayout"),
                " + ",
                c("Colorbar"),
                " integration:",
            ),
            CodeBlock(axis3_code; lang = "julia"),
        ),
        # 5. CairoMakie 2D & 3D Parity
        Section(
            :class => "space-y-4",
            H2(:id => "parity-surface", :class => "wm-h2", "CairoMakie 2D & 3D Parity"),
            P(
                :class => "wm-prose",
                "WasmMakie targets near 1-to-1 visual and API parity with CairoMakie across both 2D ",
                c("Axis"),
                " and 3D ",
                c("Axis3"),
                " scenes. Every category below runs in pure Julia and compiles to WasmGC Canvas2D:",
            ),
            Div(
                :class => "wm-table-wrap",
                Table(
                    :class => "wm-table",
                    Thead(Tr(Th("Area"), Th("Supported 2D & 3D Surface"))),
                    Tbody(
                        Tr(
                            Td("Layout & Blocks"),
                            Td(
                                c("Figure"),
                                ", ",
                                c("Axis"),
                                ", ",
                                c("Axis3"),
                                ", nested ",
                                c("GridLayout"),
                                ", ",
                                c("Colorbar"),
                                ", ",
                                c("Legend"),
                                " (",
                                c("LineElement"),
                                ", ",
                                c("MarkerElement"),
                                ", ",
                                c("PolyElement"),
                                "), ",
                                c("axislegend"),
                                ", ",
                                c("Label"),
                                ", ",
                                c("Box"),
                                ", ",
                                c("colsize!"),
                                ", ",
                                c("rowsize!"),
                                ", ",
                                c("colgap!"),
                                ", ",
                                c("rowgap!"),
                                ", ",
                                c("Relative"),
                                ", ",
                                c("Fixed"),
                                ", ",
                                c("Auto"),
                                ", ",
                                c("resize_to_layout!"),
                            ),
                        ),
                        Tr(
                            Td("3D Axis3 & Recipes"),
                            Td(
                                c("Axis3"),
                                " (",
                                c("azimuth"),
                                ", ",
                                c("elevation"),
                                ", ",
                                c("perspectiveness"),
                                ", ",
                                c("aspect"),
                                ", ",
                                c("viewmode"),
                                ", ",
                                c("protrusions"),
                                ", ",
                                c("limits!"),
                                ", ",
                                c("zlims!"),
                                "), ",
                                c("surface!"),
                                " (z-buffered Blinn-Phong shading), ",
                                c("wireframe!"),
                                " / ",
                                c("wireframe"),
                                ", 3D ",
                                c("lines!"),
                                ", 3D ",
                                c("scatter!"),
                                ", 3D ",
                                c("mesh!"),
                                ", linked ",
                                c("Colorbar"),
                                ", interactive pointer drag-to-orbit and wheel zoom",
                            ),
                        ),
                        Tr(
                            Td("Axes, Scales & Ticks"),
                            Td(
                                c("identity"),
                                ", ",
                                c("log10"),
                                ", ",
                                c("log2"),
                                ", ",
                                c("log"),
                                ", ",
                                c("sqrt"),
                                ", ",
                                c("pseudolog10"),
                                ", ",
                                c("DataAspect"),
                                ", ",
                                c("AxisAspect"),
                                ", ",
                                c("xreversed"),
                                " / ",
                                c("yreversed"),
                                ", ",
                                c("LinearTicks"),
                                ", ",
                                c("WilkinsonTicks"),
                                ", ",
                                c("limits!"),
                                ", ",
                                c("xlims!"),
                                ", ",
                                c("ylims!"),
                                ", ",
                                c("linkxaxes!"),
                                " / ",
                                c("linkyaxes!"),
                                " / ",
                                c("linkaxes!"),
                                ", ",
                                c("hidedecorations!"),
                                ", ",
                                c("hidespines!"),
                            ),
                        ),
                        Tr(
                            Td("2D Primitives"),
                            Td(
                                c("lines!"),
                                ", ",
                                c("scatter!"),
                                ", ",
                                c("scatterlines!"),
                                ", ",
                                c("linesegments!"),
                                ", ",
                                c("poly!"),
                                ", ",
                                c("band!"),
                                " (NaN-splitting), ",
                                c("heatmap!"),
                                ", ",
                                c("image!"),
                                ", ",
                                c("mesh!"),
                                ", ",
                                c("text!"),
                                ", ",
                                c("arrows!"),
                                " / ",
                                c("arrows2d!"),
                                ", ",
                                c("bracket!"),
                                ", all 16 markers plus ",
                                c("Char"),
                                " markers, custom dash patterns",
                            ),
                        ),
                        Tr(
                            Td("Statistical & Field Recipes"),
                            Td(
                                c("barplot!"),
                                " (",
                                c("dodge"),
                                ", ",
                                c("stack"),
                                ", horizontal), ",
                                c("stairs!"),
                                ", ",
                                c("stem!"),
                                ", ",
                                c("hist!"),
                                ", ",
                                c("density!"),
                                ", ",
                                c("boxplot!"),
                                ", ",
                                c("violin!"),
                                ", ",
                                c("crossbar!"),
                                ", ",
                                c("waterfall!"),
                                ", ",
                                c("pie!"),
                                ", ",
                                c("series!"),
                                ", ",
                                c("errorbars!"),
                                ", ",
                                c("rangebars!"),
                                ", ",
                                c("hlines!"),
                                ", ",
                                c("vlines!"),
                                ", ",
                                c("hspan!"),
                                ", ",
                                c("vspan!"),
                                ", ",
                                c("ablines!"),
                                ", ",
                                c("contour!"),
                                ", ",
                                c("contourf!"),
                                ", ",
                                c("spy!"),
                                ", ",
                                c("ecdfplot!"),
                                ", plus non-mutating ",
                                c("lines"),
                                ", ",
                                c("scatter"),
                                ", ... variants",
                            ),
                        ),
                        Tr(
                            Td("Colors, Colormaps & Themes"),
                            Td(
                                c("wong_colors()"),
                                ", ",
                                c("Cycled"),
                                ", hex and CSS color names, ",
                                c("(color, alpha)"),
                                ", 25 built-in colormaps (",
                                c(":viridis"),
                                ", ",
                                c(":plasma"),
                                ", ",
                                c(":inferno"),
                                ", ",
                                c(":magma"),
                                ", ",
                                c(":cividis"),
                                ", ",
                                c(":turbo"),
                                ", ",
                                c(":RdBu"),
                                ", ",
                                c(":coolwarm"),
                                ", ",
                                c(":roma"),
                                ", ",
                                c(":vik"),
                                ", ...) with ",
                                c("Reverse"),
                                " and alpha; ",
                                c("Theme"),
                                ", ",
                                c("set_theme!"),
                                ", ",
                                c("with_theme"),
                                ", ",
                                c("theme_minimal"),
                                ", ",
                                c("theme_dark"),
                                ", ",
                                c("theme_black"),
                                ", ",
                                c("theme_light"),
                                ", ",
                                c("theme_ggplot2"),
                                ", ",
                                c("theme_latexfonts"),
                            ),
                        ),
                    ),
                ),
            ),
        ),
        # 5. Concrete-Type Tips for WasmGC
        Section(
            :class => "space-y-4",
            H2(:id => "concrete-types", :class => "wm-h2", "Concrete-Type Tips for WasmGC"),
            P(
                :class => "wm-prose",
                "Static HTML replay runs in regular Julia, so any ordinary Makie code works. When you compile a plotting function or Therapy ",
                c("@island"),
                " to WasmGC, keep types concrete so ",
                c("WasmTarget.jl"),
                " compiles cleanly without dynamic dispatch:",
            ),
            Ul(
                :class => "list-disc pl-6 space-y-2.5 wm-prose",
                Li(
                    Strong(
                        :class => "text-[var(--text)]",
                        "Use Float64 tuples and vectors: ",
                    ),
                    "pass ",
                    c("size = (640.0, 360.0)"),
                    " and ",
                    c("Vector{Float64}"),
                    " data arrays (avoid heterogeneous ",
                    c("Vector{Any}"),
                    ").",
                ),
                Li(
                    Strong(
                        :class => "text-[var(--text)]",
                        "Use the flat heatmap overload in WasmGC kernels: ",
                    ),
                    c("heatmap!(ax, xs, ys, values, nx, ny)"),
                    " takes flat column-major ",
                    c("Vector{Float64}"),
                    " values and explicit ",
                    c("Int64"),
                    " dimensions for minimal generated code.",
                ),
                Li(
                    Strong(
                        :class => "text-[var(--text)]",
                        "Keep colormap switches concrete: ",
                    ),
                    "return ",
                    c("WasmMakie.ColormapSpec"),
                    " (via ",
                    c("WasmMakie.to_colormap_spec(:viridis)"),
                    ") when switching colormaps dynamically from a reactive signal.",
                ),
                Li(
                    Strong(
                        :class => "text-[var(--text)]",
                        "Qualify Figure alongside HTML libraries: ",
                    ),
                    "when pairing with Therapy.jl (which exports HTML's ",
                    c("Figure"),
                    " element), use ",
                    c("import WasmMakie as WM"),
                    " and call ",
                    c("WM.Figure"),
                    " / ",
                    c("WM.Axis"),
                    ".",
                ),
            ),
            CodeBlock(concrete_code; lang = "julia"),
        ),
        # 6. Intentionally Out of Scope
        Section(
            :class => "space-y-4",
            H2(:id => "out-of-scope", :class => "wm-h2", "Intentionally Out of Scope"),
            P(
                :class => "wm-prose",
                "WasmMakie stays fast and lightweight by targeting zero-dependency HTML Canvas2D from pure Julia. While both 2D ",
                c("Axis"),
                " and 3D ",
                c("Axis3"),
                " scenes are first-class supported, the following Makie features remain outside scope:",
            ),
            Ul(
                :class => "list-disc pl-6 space-y-2.5 wm-prose",
                Li(
                    Strong(
                        :class => "text-[var(--text)]",
                        "GPU volumetric & custom-shader pipelines: ",
                    ),
                    c("LScene"),
                    ", ",
                    c("volume!"),
                    ", ",
                    c("volumeslices!"),
                    ", ray-marched shaders, and multi-million-triangle scenes belong to GPU backends (GLMakie / WGLMakie).",
                ),
                Li(
                    Strong(
                        :class => "text-[var(--text)]",
                        "Makie's Observable & window-event runtime: ",
                    ),
                    "WasmMakie does not ship Makie's in-process ",
                    c("Observable"),
                    " graph or desktop event loop. Instead, hosts like Therapy.jl and Snapshot.jl own reactive state and trigger clean recomputations into the canvas.",
                ),
                Li(
                    Strong(
                        :class => "text-[var(--text)]",
                        "Canvas2D pattern fills and runtime LaTeX parsing: ",
                    ),
                    "hatch/pattern fills and dynamic LaTeX-after-construction are not implemented on the Canvas2D surface.",
                ),
            ),
            Div(
                :class => "pt-2 flex flex-wrap gap-3",
                A(
                    :href => docs_href("/gallery/"),
                    :class => "wm-btn wm-btn-primary",
                    "Explore Live Gallery →",
                ),
                A(
                    :href => docs_href("/stack/"),
                    :class => "wm-btn",
                    "GroupTherapy Stack Guide →",
                ),
            ),
        ),
    )

    return PageWithTOC(sections, body)
end
