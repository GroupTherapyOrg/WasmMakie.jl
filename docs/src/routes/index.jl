# routes/index.jl: the home page.

() -> begin
    c(s) = Code(:class => "wm-code", s)
    ext(href, label) =
        A(:href => href, :target => "_blank", :rel => "noopener noreferrer", :class => "wm-link", label)
    page(path, label) = A(:href => docs_href(path), :class => "wm-link", label)
    prose(parts...) = P(:class => "wm-prose", parts...)

    # The part of a component file that builds the figure.
    function source(file)
        text = read(joinpath("src", "components", file * ".jl"), String)
        return Details(
            :class => "wm-source",
            Summary(Span("Julia source"), Span(:class => "text-xs wm-muted", file * ".jl")),
            CodeBlock(
                String(strip(replace(first(split(text, "@island")), r"^#.*\n+" => "")));
                lang = "julia", scroll = true,
            ),
        )
    end

    script(package, file) = """using $package

fig = Figure()
ax = Axis(fig[1, 1]; xlabel = "t", ylabel = "y")
ts = range(0, 6; length = 120)
ys = @. exp(-0.25ts) * sin(3ts)
band!(ax, ts, ys .- 0.2, ys .+ 0.2; alpha = 0.3)
lines!(ax, ts, ys; label = "model")
axislegend(ax)

save("$file", fig)"""

    return Div(
        :class => "space-y-14",
        Section(
            :class =>
                "grid grid-cols-1 lg:grid-cols-[minmax(250px,1.05fr)_minmax(0,2.95fr)] items-center gap-y-2.5 lg:gap-x-10 pt-1",
            Div(
                :class => "space-y-5 pb-6 lg:pb-0",
                H1(
                    :class => "wm-display text-3xl sm:text-[2.25rem] lg:text-[2.35rem] leading-[1.08]",
                    "Makie plots that run in the browser",
                ),
                P(
                    :class => "wm-lede text-[0.975rem] leading-relaxed",
                    "Write a figure in Julia. WasmMakie compiles it to WebAssembly, so readers can interact with it and you don't need a server.",
                ),
                Div(
                    :class => "flex flex-wrap items-center gap-2.5",
                    A(:href => docs_href("/getting-started/"), :class => "wm-btn wm-btn-primary", "Get started"),
                    A(:href => docs_href("/beautiful-makie/"), :class => "wm-btn", "See examples"),
                ),
            ),
            Div(:class => "min-w-0", Orbit3DWave()),
            # In its own row, so the text stays centered on the figure when this opens.
            Div(:class => "min-w-0 lg:col-start-2", source("Orbit3DWave")),
        ),
        Section(
            :class => "space-y-3",
            H2(:class => "wm-h2", "Every change is computed on this page"),
            HeroPlot(),
            source("HeroPlot"),
        ),
        Section(
            :class => "space-y-4",
            H2(:class => "wm-h2", "Your CairoMakie code still works"),
            prose(
                "Change the first line and save to a web page. Plot names, keywords and defaults follow Makie, so the ",
                ext("https://docs.makie.org/", "Makie docs"), " apply here too.",
            ),
            Div(
                :class => "grid grid-cols-1 lg:grid-cols-2 gap-5",
                CodePanel("CairoMakie", "saves an image", script("CairoMakie", "plot.png")),
                CodePanel("WasmMakie", "saves a web page", script("WasmMakie", "plot.html")),
            ),
        ),
        Section(
            :class => "space-y-4",
            H2(:class => "wm-h2", "Where to go next"),
            Ul(
                :class => "wm-prose list-disc pl-5 space-y-2",
                Li(page("/beautiful-makie/", "Beautiful Makie"), ": well-known Makie figures, now interactive."),
                Li(page("/gallery/", "Gallery"), ": every kind of plot, side by side."),
                Li(page("/signals/", "Signals"), ": connect a figure to sliders and buttons."),
                Li(page("/stack/", "GroupTherapy stack"), ": use WasmMakie in a website, an app or a Pluto notebook."),
            ),
        ),
    )
end
