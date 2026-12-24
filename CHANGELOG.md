# Changelog

## [0.4.0]

This release takes WasmMakie from a subset of Makie to nearly all of what CairoMakie draws. The reference is Makie 0.24.17 with CairoMakie 0.15.17. What was measured, and what is missing, is in `PARITY_AUDIT.md`.

### Added
* **Themes:** every key and default of Makie's themes, `Theme(...)`, `with_theme`, `update_theme!`, `Attributes`, palettes and cycles, per-plot theme sections.
* **Blocks:** `PolarAxis`, `LScene` with its camera functions, `Slider`, `IntervalSlider`, `SliderGrid`, `Toggle`, `Button`, `Checkbox`, `Menu`, `Textbox`. `press!`, `scroll!`, `set!` and `set_close_to!` pass the reader's input to them.
* **Layout:** a port of the GridLayoutBase solver with `alignmode`, grids inside grids, side and corner positions, blocks placed by `bbox`, `trim!`, `swap!` and the other grid functions, `autolimitaspect`.
* **Plots:** `hexbin`, `tricontourf`, `triplot`, `voronoiplot`, `streamplot`, `contour3d`, `arrows3d`, `voxels`, `volumeslices`, `meshscatter`, `dendrogram`, `rainclouds`, `qqplot`, `textlabel`, `tooltip`, `annotation`, `pathtext`, and the rest of Makie's recipes, with their attributes.
* **3D:** exact lighting and clipping, settable lights, `matcap`, pictures on surfaces, spheres and boxes, `Cylinder`, `Cone`, `Pyramid`, `Tessellation`, flat plots on the planes of an `Axis3`, markers with sizes in data units, legends. Solids show through see-through ones in front of them. Lines, markers and meshes take `space`. `meshscatter!` keeps spheres round with `transform_marker = false`.
* **Text:** `L"..."` everywhere, also from LaTeXStrings, rich text, outlines and glow, wrapping, data-sized text.
* **Markers:** letters, outlines (`BezierPath`, `Polygon`) and pictures (a matrix of colors).
* **Fills:** `Pattern` and `LinePattern`. The lines are drawn as lines, so they are sharp on every screen.
* **Colors:** all 1,746 colormaps and 666 named colors of Makie, `cgrad`, `Categorical`, `colormap"name"` for the rare maps in a compiled figure.
* **Data:** dates, times, categories and `missing` on 2D and 3D axes. Numbers with units from Unitful, and periods from Dates, with `UnitfulConversion`.
* **Large data:** `datashader` counts points per pixel, and `Resampler` makes large heatmaps and images smaller. Both run once per drawing.
* **Changing plots:** `p.color = :red`, `p[2] = y`, `update!(p; ...)` and the like take the same values as the plot function.
* **Figures as values:** `SpecApi`, `plotlist` and `plot(S.GridLayout(...))`.
* **Movement:** `translate!`, `scale!`, `rotate!`, `space` and `transformation` for all plots.
* **Helpers:** `boundingbox` of plots and axes, `push_light!`, the `FastPixel` marker.
* **Settings for each part:** outlines, offsets, sizes, rotations, alignments and text colors take a list with one value per element. A number works as a color everywhere.
* **Contours:** `contourf` and `tricontourf` take `colorrange` and `colorscale`.
* **Legends:** Makie's own symbols for heatmaps, images, meshes, surfaces and mesh scatters, `label = "a" => (; markersize = 20)`, `plot => (; ...)`.

### Changed
* Live figures use exactly the device pixels they cover, and `hidpi` is on by default. PNG files have two pixels per unit.
* Live pages load Makie's font. A figure that is drawn before the font arrives is drawn once more with it.
* A compiled figure no longer stores the last figure that was drawn on the host. Large figures were several MB bigger because of it.
* `axislegend` returns the `Legend`. `framevisible = false` also hides the background of a legend, as in Makie.
* `theme_latexfonts()` draws all text in the LaTeX font. Figures that use it bring the faces they need, 23 to 30 KB each. Other figures stay the same size. Live pages ask for it with `WasmMakie.live_js_glue(; serif = true)`.
* Colors cycle per plot type, as in Makie. Filled plots use Makie's patch colors.
* `arrows2d!` follows Makie 0.24. The old `linewidth` and `arrowsize` are gone.
* `contourf!` returns one plot and has no `upsample`. `contour!` returns one plot.
* `spy!` uses matrix coordinates. `bracket!` takes `width` and `offset` in pixels.
* Equal or descending limits are an error, and reversed ones flip the axis.
* Outline widths of `poly!`, `boxplot!` and `violin!` default to 0.
* `alpha` also fades the outline of a filled shape.
* WasmTarget 0.8.1 or newer is needed.

### Fixed
* Round line caps and joins, dash gaps, box plot caps, limits of contour plots, quantiles of `qqplot!`, widths of accented and Greek letters.
* `contourf!` leaves cells next to a missing value empty.
* The outline of a marker is no longer dashed when a dashed line was drawn before it.
* Letters used as markers get their outline.
* Stretched markers have an outline of even width.
* Plots in an `Axis3` end at the edge of the axis, and its ticks are behind them.
* `density!` and `violin!` stop at the given `boundary`.
* Overlapping triangles of opposite direction no longer cancel out in a mesh of one color.

### Different from Makie on purpose
* Where solids and lines overlap in 3D, the nearer one is in front. CairoMakie paints them in the order they were added.
* The automatic limits of an `Axis3` include plots that were moved or turned.
* A menu opens at its first entry.
* Categories that a later plot brings are put at the end, not sorted in.
* Log axes with units show powers of ten, and `vlines!` takes units.
* `linkxaxes!` between axes in a nested `SpecApi` grid stays in place.
* A `Colorbar` for `datashader!` needs its `limits`, because the counts are only known while drawing.
* `Resampler` samples the data when the plot is made, not on every zoom.
* Pictures used as markers have sharp edges. CairoMakie fades them.
* `:bold_italic` is in the LaTeX font under `theme_latexfonts()`. Makie falls back to its default font there.

## [0.3.2]

### First-Class Notebook Dev & Build Polish (`Pluto.jl`, `Snapshot.jl`, `Therapy.jl`)
* **Zero-Config `Pluto.jl` Extension (`WasmMakiePlutoExt`):** Added an optional `[weakdeps]` extension on `AbstractPlutoDingetjes` that automatically activates in Pluto notebooks (e.g. whenever `PlutoUI` or `AbstractPlutoDingetjes` is loaded). Deduplicates the ~1.9 MB bundled Makie font atlas across cells and reactive `@bind` ticks via `published_to_js` using a singleton object identity (~60× smaller per slider tick), reuses the existing `<canvas>` element in place via Pluto's `this` + deterministic per-cell script IDs for zero-flicker updates, and preserves full compatibility with Pluto Static HTML export and `Snapshot.jl`'s static exporter and differential oracle.
* **Responsive HiDPI Notebook Display:** `Base.show(::IO, ::MIME"text/html", ::Figure)` and `::FigureAxisPlot` now default to `hidpi = true` for crisp Retina rendering and responsive cell-width scaling across Pluto, Jupyter, VS Code, Quarto, and Documenter.
* **Race-Free, Deduplicated Font Loader (`canvas2d_load_fonts` / `canvas2d_fonts_ready`):** Shared global in-flight and settled font state across figures on the same page, fixing the multi-figure SSR race condition where subsequent `fonts = false` figures could draw before the first figure finished loading Makie fonts, and enabling synchronous drawing with zero flash once fonts are cached.
* **Performance & Safety:** Cached `font_faces_json()`, `_font_faces_data()`, `js_glue()`, `js_specs()`, and `replay_js()` thread-safely in Julia; added `</` script-tag escaping in embedded JSON command streams; and made canvas resolution safe for both duplicated inline HTML fragments and SPA `<head>` script re-execution.
* **Non-Mutating Constructors in WasmGC:** Marked generated non-mutating plot wrappers (`lines(xs, ys; ...)`, `scatter(...)`, `wireframe(...)`, etc.) and `Colorbar` forwarders `@inline` with `Vararg{Any, N}` specialization so `FigureAxisPlot` / `AxisPlot` calls compile cleanly through `WasmTarget` without uninlined `Base.Pairs` or `Core._apply_iterate` invokes.

## [0.3.1]

* Widened `Therapy` and `WasmTarget` compat bounds and cleaned up README copy.

## [0.3.0]

### Full 3D `Axis3` Engine (Makie v0.24 / CairoMakie Parity, Pure Julia → WasmGC + Canvas2D)
* **Makie v0.24 `Axis3` Block & Camera:** Added `Axis3(fig[r, c]; kwargs...)` with Makie v0.24 exact defaults (`azimuth = 1.275π`, `elevation = π/8`, `perspectiveness = 0.0`, `aspect = (1, 1, 1)`, `viewmode = :fitzoom`, `protrusions`, view-dependent back-wall panels/grids/spines/ticks/labels, `zlims!`, 6-tuple `limits!`, and full `GridLayout` + `Colorbar` integration).
* **Backend-Agnostic 3D IR:** Decoupled `Camera3D` (`view`, `projection`, `projectionview`) and geometry buffers (`MeshBuffer3D`, `LineBuffer3D`, `ScatterBuffer3D`) from the rasterizer so the pure-Julia z-buffered Canvas2D backend works today with zero external JS libraries while future WebGL2/WebGPU host backends plug cleanly into the same scene IR.
* **3D Recipes:** Added `surface!` (with Phong shading, colormap/colorrange, `transparency`, `shading`), `wireframe!`, 3D `lines!` (depth-sorted + per-vertex colormapping), 3D `scatter!` (depth-sorted markers + per-point colormapping), and 3D `mesh!` (`shading`, `color`, `colormap`).
* **CairoMakie 3D Oracle Suite:** Added `reftests/axis3_corpus.jl` and `reftests/run_axis3_oracle.jl` comparing 8 identical 3D `Axis3` scenes pixel-for-pixel against real `CairoMakie`.
* **Zero-Config `Therapy.jl` Extension (`WasmMakieTherapyExt`):** Added an optional `[weakdeps]` package extension for `Therapy.jl` (`>= 0.4`) that automatically registers WasmMakie as Therapy's Canvas2D provider on load (in either load order) and enables dropping `WasmMakie.Figure` / `FigureAxisPlot` directly into Therapy VNode trees (`Div(fig)`) with responsive HiDPI rendering and automatic per-page font deduplication — while keeping `WasmMakie.jl` 100% host-agnostic with zero hard web-framework dependencies.
* **Docs Showcase & Interactive 3D Orbit:** Upgraded the docs site with a visual-first side-by-side 3D hero, drag-to-orbit + scroll-zoom WasmGC 3D islands (`Orbit3DWave`, `Orbit3DLorenz`), categorized gallery with SPA-safe filter pills, 5-line 2D/3D starters, 2D+3D multi-panel Volcano showcase, and polished external `Makie Docs ↗` navbar link.
* **Canvas2D Runtime & Export Fixes:** Made `canvas2d_setup_hidpi` preserve CSS aspect ratio (`maxWidth: 100%; height: auto`) inside responsive containers, fixed `canvas2d_frame_presenter` to resize its `OffscreenCanvas` back-buffer in place without orphaning the bound 2D context, and fixed `save("out.png", fig; hidpi = true)` to invoke `assets/render_page.mjs` cleanly.
* **Compat & CI:** Bumped `WasmTarget` compat floor to `0.7.1` across `Project.toml`, `test/Project.toml`, and `docs/Project.toml` and expanded CI to test both Julia 1.12 and 1.13 across Linux, macOS, and Windows.

## [0.2.0]

### WasmTarget v0.6 (WasmGC) Upgrade
* Migrated all 72 Canvas2D host ops (`src/ops.jl`) to native WasmTarget v0.6 `ccall((:op, "canvas2d"), ...)` imports overlaid on `WasmTarget.METHOD_TABLE`, keeping native host execution safe (zero `dlopen` failures during host-side reactive signal analysis) while lowering directly to WasmGC host imports via `WasmTarget.compile(...; host_modules=["canvas2d"])`.
* Added native `WasmTarget.WasmExternRef` + `WasmTarget.to_js_string` string ops (`fill_text_str`, `stroke_text_str`, `measure_text_str_width`, `set_font_str`, `set_fill_str`, `set_stroke_str`, `set_shadow_color_str`) using `{ builtins: ["js-string"] }`.
* Added `compile_figure`, `WASMTARGET_V2 = true`, and standalone `"dart"` embedder shim in `wasm_html_snippet` and test runners.

### Near 1-to-1 `CairoMakie.jl` 2D Drop-In Parity
* **Colors, Colormaps & Themes:** Exact `Makie.wong_colors()` cycle, `Cycled`, hex (`#RGB`/`#RGBA`/`#RRGGBB`/`#RRGGBBAA`) & CSS named color parsing, `(color, alpha)` tuples, 25 built-in colormaps (`:viridis`, `:plasma`, `:inferno`, `:magma`, `:cividis`, `:turbo`, `:RdBu`, `:coolwarm`, etc.) with `Reverse` & alpha, and full `Theme` / `set_theme!` / `with_theme` + `theme_minimal()`, `theme_dark()`, `theme_black()`, `theme_light()`, `theme_ggplot2()`, `theme_latexfonts()`.
* **Layout, Scales & Blocks:** `Figure` (`resolution` compat, `fontsize`, `fonts`), `Axis` scales (`identity`, `log10`, `log2`, `log`, `sqrt`, `pseudolog10`), `DataAspect`/`AxisAspect`, `xreversed`/`yreversed`, `xticklabelrotation`/`yticklabelrotation`, `LinearTicks`/`WilkinsonTicks`/explicit ticks, `linkxaxes!`/`linkyaxes!`/`linkaxes!`, standalone `Legend` (`LineElement`/`MarkerElement`/`PolyElement`), `Label` (incl. `fig[0, :]`), `Box`, nested `GridLayout` (`gl = fig[r, c] = GridLayout()` & `GridLayout(fig[r, c])`), `colgap!`/`rowgap!`/`resize_to_layout!`.
* **2D Primitives & Recipes:** All 16 markers + `Char` markers, custom dash patterns & `:dashdotdot`, horizontal `direction = :x` for `barplot!`/`errorbars!`/`rangebars!`/`hist!`, `hist!` normalizations (`:none`, `:pdf`, `:density`, `:probability`) & edge vectors, `NaN`-splitting `band!`, per-point colormapped `scatter!`/`lines!`, plus new recipes `text!`, `arrows!`/`arrows2d!`, `bracket!`, `spy!`, `ecdfplot!`, and full non-mutating `FigureAxisPlot` / `AxisPlot` constructors.

## [0.1.2](https://github.com/GroupTherapyOrg/WasmMakie.jl/compare/v0.1.1...v0.1.2) (2026-06-16)


### Bug Fixes

* make dashed lines + browser embed work on current WasmTarget ([0a45f08](https://github.com/GroupTherapyOrg/WasmMakie.jl/commit/0a45f08d444cb8ead57753599a63ab8f26488d1d))

## [0.1.1](https://github.com/GroupTherapyOrg/WasmMakie.jl/compare/v0.1.0...v0.1.1) (2026-06-15)


### Features

* coalesce img_buf_push_rgba runs to base64 in recorded streams ([b0dd18a](https://github.com/GroupTherapyOrg/WasmMakie.jl/commit/b0dd18ae9ceb9e983157bdb7d5edbb2bbed081d2))
* docs site rendered by WasmMakie itself (WASMMAKIE-U-004) ([06ec3e9](https://github.com/GroupTherapyOrg/WasmMakie.jl/commit/06ec3e9944ade6ad2bbadfb0caf253e74e9b658b))


### Bug Fixes

* Cairo-exact nearest-neighbor blits + vendored ticks OOB — 90.4% refpass (WASMMAKIE-R-006) ([9306c80](https://github.com/GroupTherapyOrg/WasmMakie.jl/commit/9306c8015a0826b0361f6fa979b67977d58ec02f))
* font loading must never block drawing (WASMMAKIE-E-001) ([cd9f0ad](https://github.com/GroupTherapyOrg/WasmMakie.jl/commit/cd9f0ad3d081687056013ddf9019fbf6d4922e19))

## Changelog

Releases are managed by release-please from [Conventional
Commits](https://www.conventionalcommits.org) (`feat:` / `fix:` / `docs:` …);
entries below this line are generated. Campaign story ids appear in
parentheses, e.g. `feat: embedding contract (WASMMAKIE-E-001)`.
