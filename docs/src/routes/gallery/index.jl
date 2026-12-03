# routes/gallery/index.jl: BeautifulMakie-inspired interactive 2D & 3D gallery.

() -> begin
    c(s) = Code(:class => "wm-code", s)

    sections = Tuple{
        String,
        String,
    }[
        ("simple-starters", "Simple 5-Line Starters"),
        ("interactive-3d", "Interactive 3D Axis3"),
        ("multipanel-layouts", "Multi-Panel 2D + 3D Layouts"),
        ("recipe-gallery", "Full 2D & 3D Recipe Gallery"),
    ]

    wave3d_source = """using WasmMakie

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

    lorenz3d_source = """using WasmMakie

sigma, rho, beta, dt = 10.0, 28.0, 8.0 / 3.0, 0.0085
n = 1400
xs, ys, zs, speed = Float64[], Float64[], Float64[], Float64[]
x, y, z = 1.0, 1.0, 1.0
for _ in 1:n
    push!(xs, x); push!(ys, y); push!(zs, z)
    dx, dy, dz = sigma * (y - x), x * (rho - z) - y, x * y - beta * z
    push!(speed, sqrt(dx^2 + dy^2 + dz^2))
    x += dt * dx; y += dt * dy; z += dt * dz
end

fig = Figure(size = (880, 480))
ax = Axis3(fig[1, 1]; title = "Lorenz Strange Attractor", perspectiveness = 0.3)
ln = lines!(ax, xs, ys, zs; color = speed, colormap = :plasma, linewidth = 1.7)
scatter!(ax, [xs[1], xs[end]], [ys[1], ys[end]], [zs[1], zs[end]]; color = [speed[1], speed[end]], colormap = :plasma, markersize = 10)
Colorbar(fig[1, 2], ln; label = "Speed ||v||")

save("lorenz3d.html", fig)"""

    volcano_source = """using WasmMakie

xs = collect(range(-3.0, 3.0; length = 31))
ys = collect(range(-3.0, 3.0; length = 31))
zs = [
    1.8 * exp(-0.45 * ((x - 0.6)^2 + (y - 0.4)^2)) -
    1.1 * exp(-0.65 * ((x + 1.0)^2 + (y + 0.8)^2)) +
    0.25 * sin(1.5 * x) * cos(1.5 * y)
    for x in xs, y in ys
]

fig = Figure(size = (920, 420))
ax2 = Axis(fig[1, 1]; title = "2D Topographic Contours", xlabel = "x (km)", ylabel = "y (km)")
cf = contourf!(ax2, xs, ys, zs; colormap = :viridis, levels = 12)
contour!(ax2, xs, ys, zs; color = (:black, 0.25), levels = 12, linewidth = 0.7)

ax3 = Axis3(fig[1, 2]; title = "3D Surface Elevation", zlabel = "elevation", perspectiveness = 0.2, protrusions = (54, 26, 30, 30))
surface!(ax3, xs, ys, zs; colormap = :viridis)
wireframe!(ax3, xs, ys, zs; color = (:black, 0.16), linewidth = 0.5)
Colorbar(fig[1, 3], cf; label = "Elevation")

save("topography_2d_3d.html", fig)"""

    dashboard_source = """import WasmMakie as WM
using WasmMakie: band!, barplot!, heatmap!, lines!, scatter!

@island hydrate = :visible function LiveDashboard()
    freq, set_freq = create_signal(Int64(3))
    n_pts, set_n_pts = create_signal(Int64(16))
    shift, set_shift = create_signal(Int64(0))

    create_effect(
        () -> begin
            fig = _build_dashboard_figure(freq(), n_pts(), shift())
            WM.render!(fig, WM.WasmCtx())
        end,
    )
    ...
end"""

    filter_pills = [
        ("all", "All Examples"),
        ("starters", "Simple Starters"),
        ("3d", "Interactive 3D"),
        ("2d", "2D Scientific"),
        ("multipanel", "Multi-Panel Layouts"),
        ("colormaps", "Colormaps & Contours"),
    ]

    body = Div(
        :class => "space-y-12",
        Div(
            :class => "space-y-4",
            Div(
                :class => "flex flex-wrap items-center gap-2",
                Span(:class => "wm-badge wm-badge-accent", "v0.3.0 Showcase"),
                Span(:class => "wm-badge", "Zero PNGs"),
                Span(:class => "wm-badge", "Pure Julia WasmGC + Canvas2D"),
            ),
            H1(:class => "wm-display text-3xl sm:text-4xl", "Interactive 2D & 3D Gallery"),
            P(
                :class => "wm-lede",
                "Every figure on this page is rendered live onto HTML Canvas2D by WasmMakie. Start with a 5-line snippet, drag the interactive 3D Axis3 scenes directly in WasmGC, or filter the full recipe catalog below.",
            ),
            # BeautifulMakie-inspired category filter pills
            Div(
                :id => "wm-gallery-filters",
                :class => "flex flex-wrap items-center gap-2 pt-1",
                Symbol("role") => "tablist",
                Symbol("aria-label") => "Gallery category filters",
                [
                    Button(
                        :type => "button",
                        :class => "wm-filter-pill",
                        Symbol("data-filter-cat") => key,
                        Symbol("data-active") => (key == "all" ? "true" : "false"),
                        label,
                    )
                    for (key, label) in filter_pills
                ]...,
            ),
        ),
        # 1. Simple 5-Line Starters
        Section(
            Symbol("data-gallery-section") => "starters",
            :class => "space-y-4",
            H2(:id => "simple-starters", :class => "wm-h2", "Simple 5-Line Starters"),
            P(
                :class => "wm-prose",
                "Minimal copy-and-run examples in both 2D ",
                c("Axis"),
                " and 3D ",
                c("Axis3"),
                ". Expand any card below to copy the exact Julia snippet.",
            ),
            StarterExamplesGrid(),
        ),
        # 2. Interactive 3D Axis3
        Section(
            Symbol("data-gallery-section") => "3d",
            :class => "space-y-6",
            Div(
                :class => "space-y-2",
                H2(:id => "interactive-3d", :class => "wm-h2", "Interactive 3D Axis3"),
                P(
                    :class => "wm-prose",
                    "Real 3D camera projection, Blinn-Phong lighting, and z-buffered surface rasterization compiled from pure Julia to WasmGC with zero Three.js and zero Julia server. Drag directly on either canvas to orbit or scroll to zoom.",
                ),
            ),
            Div(
                :class => "space-y-3",
                Orbit3DWave(),
                Details(
                    :class => "wm-source",
                    Summary(
                        Span("View Julia source for 3D Wave Surface"),
                        Span(:class => "text-xs wm-muted", "Axis3 + surface! + wireframe!"),
                    ),
                    CodeBlock(wave3d_source; lang = "julia"),
                ),
            ),
            Div(
                :class => "space-y-3",
                Orbit3DLorenz(),
                Details(
                    :class => "wm-source",
                    Summary(
                        Span("View Julia source for Lorenz Strange Attractor"),
                        Span(:class => "text-xs wm-muted", "Axis3 + lines! + scatter!"),
                    ),
                    CodeBlock(lorenz3d_source; lang = "julia"),
                ),
            ),
        ),
        # 3. Multi-Panel Layouts (2D + 3D Topography & Live 2x2 Dashboard)
        Section(
            Symbol("data-gallery-section") => "multipanel",
            :class => "space-y-6",
            Div(
                :class => "space-y-2",
                H2(
                    :id => "multipanel-layouts",
                    :class => "wm-h2",
                    "Multi-Panel 2D + 3D Layouts",
                ),
                P(
                    :class => "wm-prose",
                    "Combine 2D ",
                    c("Axis"),
                    ", 3D ",
                    c("Axis3"),
                    ", and shared ",
                    c("Colorbar"),
                    " blocks inside a single Makie ",
                    c("GridLayout"),
                    ", or drive four linked panels reactively from WasmGC signals.",
                ),
            ),
            Div(
                :class => "space-y-3",
                MultiPanelVolcanoShowcase(),
                Details(
                    :class => "wm-source",
                    Summary(
                        Span("View Julia source for 2D Contourf + 3D Surface"),
                        Span(:class => "text-xs wm-muted", "Axis + Axis3 + Colorbar"),
                    ),
                    CodeBlock(volcano_source; lang = "julia"),
                ),
            ),
            Div(
                :class => "space-y-3",
                LiveDashboard(),
                Details(
                    :class => "wm-source",
                    Summary(
                        Span("View Julia source for LiveDashboard"),
                        Span(:class => "text-xs wm-muted", "LiveDashboard.jl"),
                    ),
                    CodeBlock(dashboard_source; lang = "julia"),
                ),
            ),
        ),
        # 4. Full 2D & 3D Recipe Gallery
        Section(
            Symbol("data-gallery-section") => "grid",
            :class => "space-y-4",
            H2(:id => "recipe-gallery", :class => "wm-h2", "Full 2D & 3D Recipe Gallery"),
            P(
                :class => "wm-prose",
                "All 39 live Canvas2D figures below (7 3D ",
                c("Axis3"),
                " scenes and 32 2D recipes) are generated at build time through ",
                c("html_snippet(fig; hidpi = true)"),
                " with bundled fonts. For full attribute reference, see ",
                A(
                    :href => "https://docs.makie.org/",
                    :target => "_blank",
                    :rel => "noopener noreferrer",
                    :class => "wm-link",
                    "docs.makie.org",
                ),
                ".",
            ),
            GalleryGrid(),
        ),
        RawHtml(
            """<script>(function(){
var bar=document.getElementById('wm-gallery-filters');
if(!bar)return;
bar.addEventListener('click',function(e){
  var btn=e.target.closest('[data-filter-cat]');
  if(!btn)return;
  var cat=btn.getAttribute('data-filter-cat');
  bar.querySelectorAll('[data-filter-cat]').forEach(function(b){
    b.setAttribute('data-active',b===btn?'true':'false');
  });
  document.querySelectorAll('[data-gallery-section]').forEach(function(sec){
    var sc=sec.getAttribute('data-gallery-section');
    if(cat==='all'){sec.style.display='';return;}
    if(sc==='grid'){
      sec.style.display=(cat==='starters')?'none':'';
    }else{
      sec.style.display=(sc===cat)?'':'none';
    }
  });
  var grid=document.getElementById('wm-recipe-grid');
  if(grid){
    grid.querySelectorAll('[data-gallery-card]').forEach(function(card){
      var cc=card.getAttribute('data-gallery-cat');
      card.style.display=(cat==='all'||cc===cat)?'':'none';
    });
  }
});
})();</script>""",
        ),
    )

    return PageWithTOC(sections, body)
end
