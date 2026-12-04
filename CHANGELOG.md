# Changelog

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
