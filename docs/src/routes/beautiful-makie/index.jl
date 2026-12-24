# routes/beautiful-makie/index.jl: interactive ports of figures from beautiful.makie.org.

() -> begin
    ext(href, label) =
        A(:href => href, :target => "_blank", :rel => "noopener noreferrer", :class => "wm-link", label)
    repo = "https://github.com/MakieOrg/BeautifulMakie/blob/main/examples/"

    # One figure: title, live island, link to the original, source.
    function port(id, title, blurb, island, original, file)
        source = read(joinpath("src", "components", file * ".jl"), String)
        builder = strip(replace(first(split(source, "@island")), r"^#.*\n\nimport WasmMakie as WM\n"m => ""))
        return Section(
            :class => "space-y-3",
            H2(:id => id, :class => "wm-h2", title),
            P(:class => "wm-prose", blurb, " ", ext(repo * original, "Original"), "."),
            island,
            Details(
                :class => "wm-source",
                Summary(Span("Julia source"), Span(:class => "text-xs wm-muted", file * ".jl")),
                CodeBlock(String(builder); lang = "julia", scroll = true),
            ),
        )
    end

    sections = Tuple{String, String}[
        ("attractors", "Strange attractors"),
        ("filled-sides", "Filled sides"),
        ("flow", "A complex flow"),
        ("julia-set", "Julia set"),
        ("cube", "Color cube"),
        ("harmonics", "Spherical harmonics"),
        ("gradient", "Surface and gradient"),
        ("klein", "Klein bottle"),
        ("rings", "Linked rings"),
        ("boxes", "Boxes on a bell curve"),
        ("epicycloids", "Epicycloids"),
        ("polygons", "Nested polygons"),
        ("spirals", "Spirals"),
        ("numbers", "Heatmap with numbers"),
        ("stripes", "Striped bars"),
        ("histograms", "Side histograms"),
        ("falling", "Falling bodies"),
        ("stems", "Stems"),
    ]

    body = Div(
        :class => "space-y-14",
        Div(
            :class => "space-y-4",
            H1(:class => "wm-display text-3xl sm:text-4xl", "Beautiful Makie, live"),
            P(
                :class => "wm-lede",
                "Figures from ", ext("https://beautiful.makie.org/dev/", "Beautiful Makie"),
                ", redrawn live in your browser. Every one has controls.",
            ),
            P(
                :class => "wm-prose",
                "The originals are by Lazaro Alonso and contributors (MIT license). Figures with random data show different points than the originals. For what each option does, see the ",
                ext("https://docs.makie.org/", "Makie docs"), ".",
            ),
        ),
        port("attractors", "Strange attractors",
            "Twelve versions of one equation. A small nudge to its parameters changes them all.",
            PortAttractors(), "datavis/strange_attractors.jl", "PortAttractors"),
        port("filled-sides", "Filled sides",
            "A surface colored by height, with its four sides filled in. Drag to rotate.",
            PortSides(), "3d/surfaces/surface_filled_sides.jl", "PortSides"),
        port("flow", "A complex flow",
            "The flow of 1 / (z (z² - z - c)), with the angle of the function on the right.",
            PortPolya(), "2d/streamplot/complex_polya_field.jl", "PortPolya"),
        port("julia-set", "Julia set",
            "Move c around the complex plane. Every pixel is computed again on each change.",
            PortJulia(), "datavis/fractals.jl", "PortJulia"),
        port("cube", "Color cube",
            "Every box has the color of its position. Drag to rotate.",
            PortCube(), "3d/mscatters/RGBAcube.jl", "PortCube"),
        port("harmonics", "Spherical harmonics",
            "Choose l and m, and drag to rotate.",
            PortHarmonics(), "3d/surfaces/tesseralSphericalH.jl", "PortHarmonics"),
        port("gradient", "Surface and gradient",
            "Contour lines on a surface, and its gradient below and beside it, under theme_dark.",
            PortFlow(), "themes/dark_surface_contour3d_streamplot.jl", "PortFlow"),
        port("klein", "Klein bottle",
            "A parametric surface. Drag to rotate.",
            PortKlein(), "3d/surfaces/klein_bottle.jl", "PortKlein"),
        port("rings", "Linked rings",
            "Two surfaces that cut through each other. Drag to rotate.",
            PortTorus(), "3d/surfaces/torus.jl", "PortTorus"),
        port("boxes", "Boxes on a bell curve",
            "1,250 boxes and spheres placed by one formula.",
            PortGauss(), "3d/mscatters/gauss2d.jl", "PortGauss"),
        port("epicycloids", "Epicycloids",
            "Seven curves under theme_black.",
            PortEpicycloid(), "themes/black_epicycloid.jl", "PortEpicycloid"),
        port("polygons", "Nested polygons",
            "Regular polygons from three sides upward.",
            PortNgon(), "2d/poly/poly_ngon.jl", "PortNgon"),
        port("spirals", "Spirals",
            "Up to 300 curves colored from inferno, under theme_minimal.",
            PortSpirals(), "themes/minimal_series.jl", "PortSpirals"),
        port("numbers", "Heatmap with numbers",
            "Every cell shows its value. The labels can turn.",
            PortTextMap(), "2d/heatmaps/text_heatmap.jl", "PortTextMap"),
        port("stripes", "Striped bars",
            "Six patterns, drawn as sharp lines.",
            PortStripes(), "2d/bars/stripped_bars.jl", "PortStripes"),
        port("histograms", "Side histograms",
            "A scatter plot with its two marginal histograms.",
            PortHists(), "2d/histogram/hists_on_the_sides.jl", "PortHists"),
        port("falling", "Falling bodies",
            "Drop a ball on ten worlds. The original is an animation; here time is a slider.",
            PortFalling(), "animations/gravities.jl", "PortFalling"),
        port("stems", "Stems",
            "Two stem plots under theme_ggplot2.",
            PortStem(), "themes/ggplot2_stem.jl", "PortStem"),
    )
    return PageWithTOC(sections, body)
end
