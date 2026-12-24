# routes/gallery/index.jl: every figure on this page is a live wasm island.

() -> begin
    c(s) = Code(:class => "wm-code", s)
    ext(href, label) =
        A(:href => href, :target => "_blank", :rel => "noopener noreferrer", :class => "wm-link", label)
    makie(name) = ext("https://docs.makie.org/stable/reference/plots/$name", name)

    # One section: heading, sentence, live sheet, links to Makie's reference, source.
    function sheet(id, title, blurb, island, plots, file)
        links = Any[]
        for (k, p) in enumerate(plots)
            k > 1 && push!(links, " · ")
            push!(links, makie(p))
        end
        source = read(joinpath("src", "components", file * ".jl"), String)
        builder = first(split(source, "@island"))
        return Section(
            :class => "space-y-3",
            H2(:id => id, :class => "wm-h2", title),
            P(:class => "wm-prose", blurb),
            island,
            isempty(plots) ? nothing :
                P(:class => "text-sm wm-muted", "Every option, in the Makie docs: ", links...),
            Details(
                :class => "wm-source",
                Summary(Span("Julia source"), Span(:class => "text-xs wm-muted", file * ".jl")),
                CodeBlock(String(strip(builder)); lang = "julia", scroll = true),
            ),
        )
    end

    sections = Tuple{String, String}[
        ("basics", "Lines, points, bars"),
        ("statistics", "Statistics"),
        ("fields", "Fields and colormaps"),
        ("annotations", "Vectors and annotations"),
        ("three-d", "3D"),
        ("themes", "Themes"),
    ]

    body = Div(
        :class => "space-y-12",
        Div(
            :class => "space-y-4",
            H1(:class => "wm-display text-3xl sm:text-4xl", "Gallery"),
            P(
                :class => "wm-lede",
                "Move a slider and the figures are computed again in your browser.",
            ),
            P(
                :class => "wm-prose",
                "For what each option does, follow the links to the ",
                ext("https://docs.makie.org/", "Makie docs"),
                ". To connect your own controls, read ",
                A(:href => docs_href("/signals/"), :class => "wm-link", "Signals"),
                ".",
            ),
        ),
        sheet(
            "basics", "Lines, points, bars",
            "Three signals drive all six plots.",
            SheetBasics(), ["lines", "scatter", "scatterlines", "band", "stem", "stairs", "barplot"], "SheetBasics",
        ),
        sheet(
            "statistics", "Statistics",
            "Every bin, density and box is computed again on each change.",
            SheetStats(), ["hist", "density", "boxplot", "violin", "ecdf", "qqnorm"], "SheetStats",
        ),
        sheet(
            "fields", "Fields and colormaps",
            "Contours are traced again each time the frequency or the number of levels changes.",
            SheetFields(), ["heatmap", "contourf", "contour"], "SheetFields",
        ),
        sheet(
            "annotations", "Vectors and annotations",
            "The angle turns the vector field and shifts the phase of the curves.",
            SheetNotes(), ["arrows", "pie", "bracket", "text", "errorbars", "waterfall", "spy"], "SheetNotes",
        ),
        Section(
            :class => "space-y-6",
            H2(:id => "three-d", :class => "wm-h2", "3D"),
            P(:class => "wm-prose", "Drag to rotate. Both scenes use ", c("Axis3"), "."),
            Orbit3DWave(),
            Orbit3DLorenz(),
            P(
                :class => "text-sm wm-muted",
                "Every option, in the Makie docs: ",
                makie("surface"), " · ", makie("wireframe"), " · ",
                ext("https://docs.makie.org/stable/reference/blocks/axis3", "Axis3"),
            ),
        ),
        sheet(
            "themes", "Themes",
            "The figure code stays the same. Only the theme changes.",
            SheetThemes(), String[], "SheetThemes",
        ),
    )
    return PageWithTOC(sections, body)
end
