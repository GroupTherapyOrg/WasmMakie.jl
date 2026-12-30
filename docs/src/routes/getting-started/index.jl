# routes/getting-started/index.jl: install, first plot, live plot, what is included.

() -> begin
    c(s) = Code(:class => "wm-code", s)
    ext(href, label) =
        A(:href => href, :target => "_blank", :rel => "noopener noreferrer", :class => "wm-link", label)
    page(path, label) = A(:href => docs_href(path), :class => "wm-link", label)
    prose(parts...) = P(:class => "wm-prose", parts...)
    section(id, title, parts...) =
        Section(:class => "space-y-4", H2(:id => id, :class => "wm-h2", title), parts...)

    sections = Tuple{String, String}[
        ("install", "Install"),
        ("first-plot", "Save a plot"),
        ("live-plot", "Make it live"),
        ("three-d", "3D"),
        ("included", "What is included"),
        ("types", "Code that compiles"),
        ("left-out", "Left out on purpose"),
    ]

    static_code = """using WasmMakie

fig = Figure()
ax = Axis(fig[1, 1]; title = "Damped sine", xlabel = "t", ylabel = "y")
ts = range(0, 10; length = 200)
lines!(ax, ts, @. exp(-0.2ts) * sin(2ts))

save("plot.html", fig)"""

    wasm_code = """using WasmMakie

function draw_wave()
    fig = Figure(size = (640, 420))
    ax = Axis(fig[1, 1]; title = "Computed in the browser")
    xs = collect(range(0.0, 2pi; length = 120))
    lines!(ax, xs, sin.(xs))
    render!(fig, WasmCtx())
    return nothing
end

wasm = compile_figure(draw_wave, ())
write("live.html", wasm_html_snippet(wasm, "draw_wave"; width = 640, height = 420))"""

    axis3_code = """fig = Figure()
ax = Axis3(fig[1, 1]; azimuth = 1.3pi, elevation = pi / 8)
xs = range(-4, 4; length = 35)
zs = [sinc(hypot(x, y) / pi) for x in xs, y in xs]
sf = surface!(ax, xs, xs, zs)
Colorbar(fig[1, 2], sf)

save("surface.html", fig)"""

    types_code = """import WasmMakie as WM

function field(freq::Int64, warm::Bool)
    xs = collect(range(0.0, 2pi; length = 60))
    zs = Float64[sin(freq * x) * cos(y) for x in xs, y in xs]
    colormap = warm ? WM.to_colormap_spec(:inferno) : WM.to_colormap_spec(:viridis)

    fig = WM.Figure()
    ax = WM.Axis(fig[1, 1])
    WM.heatmap!(ax, xs, xs, zs; colormap = colormap)
    return fig
end"""

    included = [
        ("Lines and points", "lines  scatter  scatterlines  linesegments  hlines  vlines  ablines  stairs  stem  series  errorbars  rangebars  streamplot"),
        ("Areas and bars", "barplot  band  poly  pie  waterfall  hspan  vspan  Pattern"),
        ("Statistics", "hist  stephist  density  boxplot  violin  rainclouds  ecdfplot  qqplot  qqnorm  hexbin  datashader  crossbar  dendrogram"),
        ("Fields", "heatmap  image  contour  contourf  tricontourf  triplot  voronoiplot  spy"),
        ("Annotations", "text  textlabel  tooltip  annotation  arrows2d  bracket  L\"\\frac{1}{x}\""),
        ("3D", "surface  wireframe  mesh  meshscatter  arrows3d  contour3d  voxels  volumeslices  lines  scatter"),
        ("Blocks", "Axis  Axis3  PolarAxis  LScene  GridLayout  Colorbar  Legend  Label  Box"),
        ("Controls", "Slider  IntervalSlider  SliderGrid  Toggle  Button  Checkbox  Menu  Textbox"),
        ("Data", "dates  times  categories  missing  Unitful units"),
        ("Themes", "theme_minimal  theme_light  theme_dark  theme_black  theme_ggplot2  theme_latexfonts  Theme  set_theme!  with_theme"),
    ]

    body = Div(
        :class => "space-y-12",
        Div(
            :class => "space-y-3",
            H1(:class => "wm-display text-3xl sm:text-4xl", "Getting started"),
            P(:class => "wm-lede", "If you have used CairoMakie, you already know most of WasmMakie."),
        ),
        section(
            "install", "Install",
            CodeBlock("using Pkg\nPkg.add(\"WasmMakie\")"; lang = "julia"),
        ),
        section(
            "first-plot", "Save a plot",
            CodeBlock(static_code; lang = "julia"),
            prose(
                "Open ", c("plot.html"), " in any browser. The file holds the finished drawing and its fonts, so it works offline. To put the plot inside a page you already have, use ",
                c("html_snippet(fig)"), ".",
            ),
        ),
        section(
            "live-plot", "Make it live",
            prose(
                "A saved plot is a finished drawing. To redraw it with new numbers in the browser, compile the function that builds it:",
            ),
            CodeBlock(wasm_code; lang = "julia"),
            prose(
                "Compiling happens once, on your computer. The first figure of a Julia session takes about a minute, and the next ones less. Readers of the page don't wait for it.",
            ),
            prose("To add sliders and buttons, continue with ", page("/signals/", "Signals"), "."),
        ),
        section(
            "three-d", "3D",
            prose(c("Axis3"), " works the same way, both saved and live."),
            CodeBlock(axis3_code; lang = "julia"),
        ),
        section(
            "included", "What is included",
            prose(
                "Every plot also has its ", c("!"), " form. For what each option does, see the ",
                ext("https://docs.makie.org/stable/reference/plots/overview", "Makie docs"), ".",
            ),
            Div(
                :class => "wm-table-wrap",
                Table(
                    :class => "wm-table",
                    Tbody([
                        Tr(
                            Td(:class => "w-[24%]", area),
                            Td(:class => "font-mono text-[0.8rem] leading-7", replace(names, "  " => " · ")),
                        ) for (area, names) in included
                    ]...),
                ),
            ),
        ),
        section(
            "types", "Code that compiles",
            prose(
                "Saved plots accept any Julia code. A live plot is compiled before it runs, so Julia must be able to work out every type in advance. Four habits are usually enough:",
            ),
            Ul(
                :class => "wm-prose list-disc pl-5 space-y-2",
                Li("Give the function's arguments types, such as ", c("freq::Int64"), "."),
                Li("Use arrays of one number type, such as ", c("Vector{Float64}"), "."),
                Li("When the code chooses between colormaps, wrap each one in ", c("to_colormap_spec"), "."),
                Li("The common colormaps work by name. For a rare one, write ", c("colormap\"batlow\""), ", so only that one is added to the file."),
            ),
            CodeBlock(types_code; lang = "julia"),
        ),
        section(
            "left-out", "Left out on purpose",
            prose(
                "Like CairoMakie, WasmMakie draws a figure. In the browser the page holds the state and draws the figure again, so a few parts of Makie have another form here:",
            ),
            Ul(
                :class => "wm-prose list-disc pl-5 space-y-2",
                Li(c("Observable"), " and ", c("@lift"), ". Use ", page("/signals/", "signals"), "."),
                Li(c("@recipe"), ". Write a function that calls other plots."),
                Li("Zooming and panning with the mouse. Connect a control to the limits, as in ", page("/signals/", "Signals"), "."),
                Li(c("record"), ". A live figure can move by itself."),
                Li(c("volume"), ". CairoMakie does not draw it either."),
            ),
        ),
    )
    return PageWithTOC(sections, body)
end
