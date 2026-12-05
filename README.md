<div align="center">

<h1 align="center">
<img src="docs/assets/wasmmakie.svg" width="32" alt="">
&nbsp;WasmMakie.jl
</h1>

<p><strong>CairoMakie's 2D and 3D plotting API compiled to WebAssembly (WasmGC) and HTML Canvas2D.</strong></p>

<p>
<a href="https://github.com/GroupTherapyOrg/WasmMakie.jl/actions/workflows/CI.yml"><img src="https://github.com/GroupTherapyOrg/WasmMakie.jl/actions/workflows/CI.yml/badge.svg" alt="CI"></a>
<a href="https://grouptherapyorg.github.io/WasmMakie.jl/"><img src="https://img.shields.io/badge/docs-live-blue.svg" alt="Docs"></a>
<a href="LICENSE.md"><img src="https://img.shields.io/badge/license-MIT-green.svg" alt="License: MIT"></a>
</p>

</div>

**WasmMakie.jl** brings near 1-to-1 `CairoMakie.jl` 2D (`Axis`) and 3D (`Axis3`) drop-in parity to the browser. Tick finding, layout solving, 3D camera projection and z-buffered software rasterization, color mapping, text measurement, and Canvas2D drawing all run in pure Julia and compile directly to WasmGC via [WasmTarget.jl](https://github.com/GroupTherapyOrg/WasmTarget.jl). No Julia server, no Three.js, no precomputed screenshots, and zero web-framework lock-in.

- **Live docs and interactive 2D & 3D gallery:** [grouptherapyorg.github.io/WasmMakie.jl](https://grouptherapyorg.github.io/WasmMakie.jl/)
- **Minimal dependencies:** `WasmTarget.jl` and `Base64` (100% host-agnostic, plus optional zero-config `Therapy.jl` and `Pluto.jl` package extensions).

## Example gallery

Every image below is rendered directly by `WasmMakie.save(path, fig; hidpi = true)` on HTML Canvas2D with bundled fonts.

| | |
| :---: | :---: |
| <img src="docs/assets/examples/surface3d_wave.png" alt="3D Wave Surface and Wireframe" width="440"><br><strong>3D `Axis3` Surface + Wireframe + Colorbar</strong> | <img src="docs/assets/examples/volcano_2d_3d.png" alt="2D Contours and 3D Terrain Surface" width="440"><br><strong>Combined 2D `contourf!` + 3D `Axis3` Surface</strong> |
| <img src="docs/assets/examples/dashboard.png" alt="Multi-panel Dashboard" width="440"><br><strong>Multi-panel Dashboard</strong> | <img src="docs/assets/examples/lines_bands_legend.png" alt="Lines, Bands & Legend" width="440"><br><strong>Lines, Bands & Legend</strong> |
| <img src="docs/assets/examples/heatmap_colorbar.png" alt="Heatmap + Colorbar" width="440"><br><strong>Heatmap + Colorbar</strong> | <img src="docs/assets/examples/contourf_density.png" alt="Contourf, Density & Distributions" width="440"><br><strong>Contourf, Density & Distributions</strong> |
| <img src="docs/assets/examples/bars_stairs_errors.png" alt="Barplot, Stairs & Errorbars" width="440"><br><strong>Barplot, Stairs & Errorbars</strong> | <img src="docs/assets/examples/dark_theme_scales.png" alt="Dark Theme & Log Scales" width="440"><br><strong>Dark Theme & Log Scales</strong> |

## Drop-in swap from CairoMakie

Swap one import line. The exact same `Figure`, `Axis`, `Axis3`, plot recipes, colormaps, legends, and layouts render identically through `WasmMakie` and compile cleanly to WasmGC Canvas2D.

<table>
<tr>
<th>CairoMakie.jl</th>
<th>WasmMakie.jl (WasmGC / Canvas2D)</th>
</tr>
<tr>
<td>

```julia
using CairoMakie:
    Figure, Axis, Axis3, Label, Colorbar,
    lines!, scatter!, barplot!, heatmap!,
    band!, hlines!, surface!, wireframe!,
    axislegend, Cycled
```

</td>
<td>

```julia
using WasmMakie:
    Figure, Axis, Axis3, Label, Colorbar,
    lines!, scatter!, barplot!, heatmap!,
    band!, hlines!, surface!, wireframe!,
    axislegend, Cycled
```

</td>
</tr>
</table>

```julia
fig = Figure(size = (720, 480))
Label(fig[0, :], "WasmMakie Multi-Panel Dashboard"; fontsize = 16, font = :bold)

xs = collect(range(0.0, 2pi; length = 120))
ax1 = Axis(fig[1, 1]; title = "Signal & Samples", xlabel = "x", ylabel = "y")
lines!(ax1, xs, sin.(xs); linewidth = 2.2, label = "sin(x)")
lines!(ax1, xs, cos.(xs); linewidth = 2.0, linestyle = :dash, label = "cos(x)")
sx = collect(range(0.0, 2pi; length = 14))
scatter!(ax1, sx, sin.(sx); markersize = 7.0, color = Cycled(3), label = "samples")
axislegend(ax1; position = :rt)

ax2 = Axis(fig[1, 2]; title = "Quarterly Metrics", xlabel = "Quarter", ylabel = "Score")
barplot!(ax2, [1.0, 2.0, 3.0, 4.0], [4.2, 6.8, 5.5, 8.1]; color = Cycled(1))

ax3 = Axis(fig[2, 1]; title = "2D Field (Viridis)", xlabel = "x", ylabel = "y")
nx, ny = 36, 24
xh = collect(range(0.0, 2pi; length = nx + 1))
yh = collect(range(0.0, pi; length = ny + 1))
zh = [sin(x) * cos(y) for y in range(0.0, pi; length = ny), x in range(0.0, 2pi; length = nx)]
heatmap!(ax3, xh, yh, vec(permutedims(zh)), Int64(nx), Int64(ny); colormap = :viridis)

ax4 = Axis(fig[2, 2]; title = "Confidence Band", xlabel = "t", ylabel = "Response")
t = collect(range(0.0, 6.0; length = 80))
y = exp.(-0.25 .* t) .* sin.(2.0 .* t)
err = 0.14 .+ 0.08 .* exp.(-0.3 .* t)
band!(ax4, t, y .- err, y .+ err; color = (Cycled(1), 0.25))
lines!(ax4, t, y; linewidth = 2.2, color = Cycled(1))
hlines!(ax4, [0.0]; color = (:gray, 0.7), linestyle = :dot)
```

## Quickstart

### Installation

```julia
using Pkg
Pkg.add("WasmMakie")
```

Depends only on `WasmTarget.jl` and `Base64`.

### 1. Build-time HTML replay (2D & 3D, zero Wasm)

For static docs, notebooks, and reports, `html_snippet(fig; hidpi = true)` records the Canvas2D command stream and bundles the lightweight replayer and fonts into a single self-contained HTML fragment with no external requests:

```julia
using WasmMakie

fig = Figure(size = (640, 440))
ax = Axis3(fig[1, 1]; title = "3D Wave Surface", xlabel = "x", ylabel = "y", zlabel = "sinc(r)")
xs = collect(range(-6.0, 6.0; length = 33))
ys = collect(range(-6.0, 6.0; length = 33))
zs = [let r = sqrt(x^2 + y^2); r == 0.0 ? 1.0 : sin(r) / r end for x in xs, y in ys]

sf = surface!(ax, xs, ys, zs; colormap = :viridis)
wireframe!(ax, xs, ys, zs; color = (:black, 0.2), linewidth = 0.55)
Colorbar(fig[1, 2], sf; label = "Amplitude")

# Save standalone HTML, recorded JSON command stream, or Chromium-rendered PNG
save("wave3d.html", fig; hidpi = true)
save("wave3d.png", fig; hidpi = true)

# Or embed the self-contained HTML fragment directly
snippet = html_snippet(fig; hidpi = true)
```

### 2. Live WasmGC module in the browser

For interactive client-side recomputation, compile a Julia plotting kernel directly to WasmGC with `compile_figure` and embed it with `wasm_html_snippet`. All 72 Canvas2D host ops lower to native `ccall((:op, "canvas2d"), ...)` imports and `wasm:js-string` builtins via `WasmTarget.jl`:

```julia
using WasmMakie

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
write("live_plot.html", html)
```

### 3. Direct integration with Therapy.jl (zero-config)

When `Therapy` and `WasmMakie` are loaded together in the same Julia session, the built-in `WasmMakieTherapyExt` package extension activates automatically (with zero hard dependency on `Therapy` for standalone users):

- **Auto-registers Canvas2D provider:** `Therapy.register_canvas_provider!` is wired automatically for all 72 `canvas2d` WasmGC imports and `OffscreenCanvas` double-buffered presentation — no manual registration boilerplate in `app.jl`.
- **Direct VNode rendering:** Drop any `WasmMakie.Figure` or non-mutating `FigureAxisPlot` directly into Therapy components (`Div(:class => "card", fig)`). Figures render at responsive HiDPI with automatic font deduplication across each page render pass and full SPA client-router support.
- **Namespace tip:** Both `Therapy` and `WasmMakie` export `Figure`, `Label`, and `Legend`, so use `import WasmMakie as WM` alongside `using Therapy`.

```julia
using Therapy
import WasmMakie as WM
using WasmMakie: lines!

# Static / SSR Therapy component — drop `fig` directly into VNodes:
function ChartCard()
    fig = WM.Figure(size = (640, 360))
    ax = WM.Axis(fig[1, 1]; title = "Direct Therapy Figure", xlabel = "x", ylabel = "y")
    xs = collect(range(0.0, 2pi; length = 120))
    lines!(ax, xs, sin.(xs); linewidth = 2.2)
    return Div(:class => "rounded-xl border p-4", fig)
end

# Interactive client-side @island — compiles pure Julia to WasmGC:
@island hydrate = :visible function WaveIsland()
    freq, set_freq = create_signal(Int64(3))

    create_effect(() -> begin
        f = Float64(freq())
        fig = WM.Figure(size = (640.0, 360.0))
        ax = WM.Axis(fig[1, 1]; title = "Reactive WasmGC Island", xlabel = "x", ylabel = "y")
        xs = collect(range(0.0, 6.283185307179586; length = 120))
        ys = Float64[sin(f * x) for x in xs]
        lines!(ax, xs, ys; linewidth = 2.2)
        WM.render!(fig, WM.WasmCtx())
    end)

    return Div(
        Canvas(:width => 640, :height => 360, :style => "display:block;width:100%;height:auto;"),
        Button(:on_click => () -> set_freq(max(Int64(1), freq() - Int64(1))), "-"),
        Span(freq),
        Button(:on_click => () -> set_freq(min(Int64(8), freq() + Int64(1))), "+"),
    )
end
```

### 4. Pluto.jl notebooks and Snapshot.jl export (dev and build)

Returning any `Figure` or `FigureAxisPlot` in a Pluto.jl cell renders crisp responsive HiDPI plots inline via `MIME"text/html"`, so the exact same notebook code runs in live Pluto development and exports to client-side WasmGC via [Snapshot.jl](https://github.com/GroupTherapyOrg/Snapshot.jl).

When `AbstractPlutoDingetjes` is loaded (including automatically via `PlutoUI`), the built-in `WasmMakiePlutoExt` package extension activates with zero configuration:

- **One-time font transfer:** Deduplicates the bundled Makie font atlas via `published_to_js` so `@bind` slider ticks transfer only the lightweight command stream instead of re-sending fonts, while staying compatible with Pluto Static HTML export and `Snapshot.jl`.
- **Flicker-free `@bind` updates:** Reuses the existing `<canvas>` element in place across reactive cell re-runs and draws synchronously once fonts are cached.

## Supported API (2D & 3D)

| Category | Highlights |
| :--- | :--- |
| **Layout & Blocks** | `Figure` (`size`, `resolution`, `backgroundcolor`, `figure_padding`, `fontsize`, `fonts`), `Axis`, `Axis3`, nested `GridLayout` (`fig[r, c] = GridLayout()`), `Colorbar`, `Legend` (`LineElement`, `MarkerElement`, `PolyElement`), `axislegend`, `Label` (including `fig[0, :]`), `Box`, `colsize!`, `rowsize!`, `colgap!`, `rowgap!`, `resize_to_layout!` |
| **3D `Axis3` & Recipes** | Makie `Axis3` camera (`azimuth`, `elevation`, `perspectiveness`, `aspect`, `viewmode`, `protrusions`, view-dependent back panels/grids/spines/ticks/labels), pure-Julia z-buffered triangle rasterizer with Blinn-Phong shading, backend-agnostic `Camera3D`/`MeshBuffer3D`/`LineBuffer3D`/`ScatterBuffer3D` IR, `surface!`, `wireframe!`, 3D `lines!`, 3D `scatter!`, 3D `mesh!`, `zlims!`, `limits!`, and `Colorbar` integration |
| **2D Axes & Scales** | `identity`, `log10`, `log2`, `log`, `sqrt`, `pseudolog10`, `DataAspect`, `AxisAspect`, `xreversed`/`yreversed`, `xticklabelrotation`/`yticklabelrotation`, `LinearTicks`/`WilkinsonTicks`/explicit ticks, `linkxaxes!`/`linkyaxes!`/`linkaxes!`, `limits!`, `xlims!`, `ylims!`, `hidedecorations!`, `hidespines!` |
| **Colors, Colormaps & Themes** | Exact `wong_colors()`, `Cycled`, hex (`#RGB`/`#RGBA`/`#RRGGBB`/`#RRGGBBAA`) and CSS named colors, `(color, alpha)`, 34 built-in colormaps (`:viridis`, `:plasma`, `:inferno`, `:magma`, `:cividis`, `:turbo`, `:RdBu`, `:coolwarm`, etc.) with `Reverse` and alpha, `Theme`, `set_theme!`, `with_theme`, `theme_minimal`, `theme_dark`, `theme_black`, `theme_light`, `theme_ggplot2`, `theme_latexfonts` |
| **2D Primitives & Recipes** | `lines!`, `scatter!`, `scatterlines!`, `barplot!` (grouped `dodge`, `stack`, horizontal `direction = :x`), `heatmap!`, `image!`, `poly!`, `mesh!`, `contour!`, `contourf!`, `band!` (`NaN`-splitting), `stairs!`, `stem!`, `hist!` (`:none`/`:pdf`/`:density`/`:probability` + edge vectors), `density!`, `boxplot!`, `violin!`, `crossbar!`, `waterfall!`, `pie!`, `series!`, `errorbars!`, `rangebars!`, `hlines!`, `vlines!`, `hspan!`, `vspan!`, `ablines!`, `linesegments!`, `text!`, `arrows!`/`arrows2d!`, `bracket!`, `spy!`, `ecdfplot!`, all 16 markers + `Char` markers, custom dash patterns, and non-mutating `FigureAxisPlot`/`AxisPlot` constructors |
| **Embedding & Host Contract** | `html_snippet`, `wasm_html_snippet`, `compile_figure`, `save` (`.html`, `.json`, `.png`), `import_specs`, `js_glue` (including `OffscreenCanvas` front/back-buffer `canvas2d_frame_presenter`, responsive `canvas2d_setup_hidpi`, and deduplicated `canvas2d_load_fonts`), `js_specs`, `replay_js`, `font_faces_json`, plus zero-config `WasmMakieTherapyExt` (`Therapy.jl`) and `WasmMakiePlutoExt` (`Pluto.jl`) |

## Documentation & License

- Full documentation and interactive 2D & 3D examples: [grouptherapyorg.github.io/WasmMakie.jl](https://grouptherapyorg.github.io/WasmMakie.jl/)
- Vendored pure-Julia algorithms and attribution: [VENDORED.md](VENDORED.md)
- License: MIT. See [LICENSE.md](LICENSE.md).
