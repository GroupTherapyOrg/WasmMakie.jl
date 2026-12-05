# GalleryGrid.jl: Renders the BeautifulMakie-inspired 2D & 3D starter cards,
# multi-panel 2D+3D topography showcase, and full 3D + 2D Canvas2D recipe grid
# at build time via WasmMakie.html_snippet (zero pre-rendered PNGs).

import WasmMakie as WM
using Therapy: RawHtml

include(normpath(joinpath(@__DIR__, "..", "..", "..", "reftests", "core_corpus.jl")))
include(normpath(joinpath(@__DIR__, "..", "..", "..", "reftests", "axis3_corpus.jl")))

const GALLERY_W = 400.0
const GALLERY_H = 300.0

function _clean_scene_title(raw::AbstractString)::String
    s = replace(raw, r"^(core|recipes|axis|legend|colorbar|layout): " => "")
    s = replace(s, "wave-1 annotations" => "reference lines, spans & segments")
    s = replace(s, "axislegend rt" => "axislegend (top-right)")
    s = replace(s, "stairs pre" => "stairs (step plot)")
    s = replace(s, "2x2 grid" => "2×2 subplot grid")
    return uppercasefirst(s)
end

function _scene_category(raw::AbstractString)::String
    if occursin(r"heatmap|contour|colorbar|surface|image"i, raw)
        return "colormaps"
    elseif occursin(r"layout:|2x2|grid"i, raw)
        return "multipanel"
    else
        return "2d"
    end
end

function _clean_axis3_title(name::AbstractString)::String
    name == "axis3_surface_sombrero" && return "3D Surface (Sombrero)"
    name == "axis3_surface_wireframe_colorbar" && return "3D Surface + Wireframe + Colorbar"
    name == "axis3_wireframe_only" && return "3D Wireframe Mesh"
    name == "axis3_lines_lorenz" && return "3D Space Curve (Lorenz)"
    name == "axis3_scatter_helix" && return "3D Scatter Helix"
    name == "axis3_mesh_octahedron" && return "3D Indexed Mesh (Octahedron)"
    name == "axis3_multipanel_2d_3d" && return "2D Contourf + 3D Surface"
    name == "axis3_perspective_alt_camera" && return "3D Perspective Camera"
    return uppercasefirst(replace(name, "_" => " "))
end

function StarterExamplesGrid()
    starters = [
        (
            title = "5-Line 2D Curve & Scatter",
            badge = "2D Starter",
            cat = "starters",
            code = """using WasmMakie

xs = collect(range(0.0, 2pi; length = 80))
fig, ax, _ = lines(xs, sin.(xs); linewidth = 2.4, label = "sin(x)")
scatter!(ax, xs[1:8:end], sin.(xs[1:8:end]); color = Cycled(2), markersize = 8)
save("wave.html", fig)""",
            build = (fig) -> begin
                ax = WM.Axis(fig[1, 1]; title = "Sine Wave", xlabel = "x", ylabel = "y")
                xs = collect(range(0.0, 2.0 * pi; length = 80))
                ys = sin.(xs)
                WM.lines!(
                    ax,
                    xs,
                    ys;
                    linewidth = 2.4,
                    color = WM.Cycled(1),
                    label = "sin(x)",
                )
                WM.scatter!(
                    ax,
                    xs[1:8:end],
                    ys[1:8:end];
                    color = WM.Cycled(2),
                    markersize = 8.0,
                    label = "samples",
                )
                WM.axislegend(ax; position = :rt)
            end,
        ),
        (
            title = "6-Line 3D Axis3 Surface",
            badge = "3D Starter",
            cat = "starters",
            code = """using WasmMakie

fig = Figure(size = (520, 380))
ax = Axis3(fig[1, 1]; title = "Paraboloid", xlabel = "x", ylabel = "y", zlabel = "z")
xs = ys = collect(range(-2.0, 2.0; length = 25))
surface!(ax, xs, ys, [x^2 - y^2 for x in xs, y in ys]; colormap = :plasma)
save("saddle3d.html", fig)""",
            build = (fig) -> begin
                ax = WM.Axis3(
                    fig[1, 1];
                    title = "Hyperbolic Saddle",
                    xlabel = "x",
                    ylabel = "y",
                    zlabel = "z",
                )
                xs = collect(range(-2.0, 2.0; length = 23))
                ys = collect(range(-2.0, 2.0; length = 23))
                zs = [x * x - y * y for x in xs, y in ys]
                WM.surface!(ax, xs, ys, zs; colormap = :plasma)
                WM.wireframe!(ax, xs, ys, zs; color = (:black, 0.18), linewidth = 0.5)
            end,
        ),
        (
            title = "5-Line Heatmap + Colorbar",
            badge = "Colormap",
            cat = "starters",
            code = """using WasmMakie

fig = Figure(size = (520, 360))
ax = Axis(fig[1, 1]; title = "Gaussian Field", xlabel = "x", ylabel = "y")
xs = ys = collect(range(-2.5, 2.5; length = 30))
hm = heatmap!(ax, xs, ys, [exp(-(x^2 + y^2)) for x in xs, y in ys]; colormap = :viridis)
Colorbar(fig[1, 2], hm)""",
            build = (fig) -> begin
                ax = WM.Axis(
                    fig[1, 1];
                    title = "Gaussian Field",
                    xlabel = "x",
                    ylabel = "y",
                )
                xs = collect(range(-2.5, 2.5; length = 30))
                ys = collect(range(-2.5, 2.5; length = 30))
                zs = [exp(-(x * x + y * y)) for x in xs, y in ys]
                hm = WM.heatmap!(ax, xs, ys, zs; colormap = :viridis)
                WM.Colorbar(fig[1, 2], hm)
            end,
        ),
        (
            title = "5-Line 3D Spiral Scatter",
            badge = "3D Starter",
            cat = "starters",
            code = """using WasmMakie

fig = Figure(size = (520, 380))
ax = Axis3(fig[1, 1]; title = "3D Helix", xlabel = "x", ylabel = "y", zlabel = "z")
ts = collect(range(0.0, 6pi; length = 75))
scatter!(ax, cos.(ts), sin.(ts), ts ./ 2pi; color = ts, colormap = :turbo, markersize = 9)""",
            build = (fig) -> begin
                ax = WM.Axis3(
                    fig[1, 1];
                    title = "3D Helix",
                    xlabel = "x",
                    ylabel = "y",
                    zlabel = "z",
                )
                ts = collect(range(0.0, 6.0 * pi; length = 75))
                WM.lines!(
                    ax,
                    cos.(ts),
                    sin.(ts),
                    ts ./ (2.0 * pi);
                    color = (:gray, 0.45),
                    linewidth = 1.1,
                )
                WM.scatter!(
                    ax,
                    cos.(ts),
                    sin.(ts),
                    ts ./ (2.0 * pi);
                    color = ts,
                    colormap = :turbo,
                    markersize = 8.5,
                )
            end,
        ),
    ]

    first_snip = true
    cards = map(starters) do ex
        fig = WM.Figure(size = (460.0, 340.0))
        ex.build(fig)
        snippet = WM.html_snippet(fig; fonts = first_snip, runtime = first_snip, hidpi = true)
        first_snip = false
        Div(
            Symbol("data-gallery-card") => "1",
            Symbol("data-gallery-cat") => ex.cat,
            :class => "flex flex-col",
            Div(
                :class => "wm-stage flex flex-col",
                Div(
                    :class =>
                        "px-3.5 py-2.5 border-b border-[var(--hairline)] bg-[var(--surface-2)]/60 flex items-center justify-between gap-2",
                    Span(
                        :class =>
                            "text-xs font-mono font-semibold text-[var(--text)] truncate",
                        ex.title,
                    ),
                    Span(:class => "wm-badge", ex.badge),
                ),
                Div(:class => "p-2 bg-white", RawHtml(snippet)),
            ),
            Details(
                :class => "wm-source",
                Summary(
                    Span("View Julia snippet"),
                    Span(:class => "text-xs wm-muted", ex.badge),
                ),
                CodeBlock(ex.code; lang = "julia"),
            ),
        )
    end
    return Div(:class => "grid grid-cols-1 lg:grid-cols-2 gap-6", cards...)
end

function MultiPanelVolcanoShowcase()
    fig = WM.Figure(size = (920.0, 420.0))
    xs, ys, zs = Axis3Corpus._volcano_saddle_grid(31)

    ax2 = WM.Axis(
        fig[1, 1];
        title = "2D Topographic Contours",
        xlabel = "x (km)",
        ylabel = "y (km)",
    )
    cf = WM.contourf!(ax2, xs, ys, zs; colormap = :viridis, levels = 12)
    WM.contour!(ax2, xs, ys, zs; color = (:black, 0.25), levels = 12, linewidth = 0.7)

    ax3 = WM.Axis3(
        fig[1, 2];
        title = "3D Surface Elevation",
        xlabel = "x",
        ylabel = "y",
        zlabel = "elevation",
        azimuth = 1.275 * pi,
        elevation = pi / 7,
        perspectiveness = 0.2,
        protrusions = (54.0, 26.0, 30.0, 30.0),
    )
    WM.surface!(ax3, xs, ys, zs; colormap = :viridis)
    WM.wireframe!(ax3, xs, ys, zs; color = (:black, 0.16), linewidth = 0.5)
    WM.Colorbar(fig[1, 3], cf; label = "Elevation")

    snippet = WM.html_snippet(fig; fonts = false, runtime = false, hidpi = true)
    return Div(
        :class => "wm-stage w-full",
        Div(
            :class =>
                "px-4 py-2.5 border-b border-[var(--hairline)] bg-[var(--surface-2)]/60 flex items-center justify-between gap-2",
            Span(
                :class => "text-xs font-mono font-semibold text-[var(--text)]",
                "Axis + Axis3 + Shared Colorbar in One GridLayout",
            ),
            Span(:class => "wm-badge wm-badge-accent", "2D + 3D Layout"),
        ),
        Div(:class => "p-2 sm:p-3 bg-white", RawHtml(snippet)),
    )
end

function GalleryGrid()
    # Curated 3D Axis3 recipe cards first, followed by all 32 2D CoreCorpus recipes
    cells = Any[]
    for scene in Axis3Corpus.CORPUS
        scene.name == "axis3_multipanel_2d_3d" && continue
        fig = WM.Figure(size = (GALLERY_W, GALLERY_H))
        scene.build(WM, fig)
        snippet = WM.html_snippet(fig; fonts = false, runtime = false, hidpi = true)
        title = _clean_axis3_title(scene.name)
        push!(
            cells,
            Div(
                Symbol("data-gallery-card") => "1",
                Symbol("data-gallery-cat") => "3d",
                :class => "wm-stage flex flex-col",
                Div(
                    :class =>
                        "px-3.5 py-2 border-b border-[var(--hairline)] bg-[var(--surface-2)]/60 flex items-center justify-between gap-2",
                    Span(
                        :class =>
                            "text-xs font-mono font-medium text-[var(--text)] truncate",
                        title,
                    ),
                    Span(:class => "wm-badge wm-badge-accent", "3D"),
                ),
                Div(:class => "p-1.5 bg-white", RawHtml(snippet)),
            ),
        )
    end

    for scene in CoreCorpus.CORPUS
        fig = WM.Figure(size = (GALLERY_W, GALLERY_H))
        scene.build_core(fig)
        snippet = WM.html_snippet(fig; fonts = false, runtime = false, hidpi = true)
        title = _clean_scene_title(scene.name)
        cat = _scene_category(scene.name)
        badge = cat == "colormaps" ? "Colormap" : cat == "multipanel" ? "Layout" : "2D"
        push!(
            cells,
            Div(
                Symbol("data-gallery-card") => "1",
                Symbol("data-gallery-cat") => cat,
                :class => "wm-stage flex flex-col",
                Div(
                    :class =>
                        "px-3.5 py-2 border-b border-[var(--hairline)] bg-[var(--surface-2)]/60 flex items-center justify-between gap-2",
                    Span(
                        :class =>
                            "text-xs font-mono font-medium text-[var(--text)] truncate",
                        title,
                    ),
                    Span(:class => "wm-badge", badge),
                ),
                Div(:class => "p-1.5 bg-white", RawHtml(snippet)),
            ),
        )
    end
    return Div(
        :id => "wm-recipe-grid",
        :class => "grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-5",
        cells...,
    )
end
