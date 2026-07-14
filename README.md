# WasmMakie.jl

**Makie's plotting API, rendered through HTML Canvas2D, compiled to WebAssembly.**

WasmMakie provides a focused, Makie-compatible 2D API — `Figure`, `Axis`, `lines!`, `scatter!`,
`heatmap!`, themes, layouts — with all plotting logic (tick finding, layout solving, color
mapping, text layout, rendering) running as a WasmGC module in the browser, compiled from
Julia by [WasmTarget.jl](https://github.com/GroupTherapyOrg/WasmTarget.jl). No Julia server,
no precomputed state.

**Docs: [grouptherapyorg.github.io/WasmMakie.jl](https://grouptherapyorg.github.io/WasmMakie.jl/)** —
every plot on the site, including the live wasm dashboard and the 32-scene gallery, is rendered
by WasmMakie itself.

## The acid test

A plain HTML file with a `<canvas>`, the compiled wasm module, and the glue JS shows a plot.
No framework anywhere. That is the standing definition of "self-contained" for this package —
any notebook system or web framework that can render `text/html` (or wire wasm imports) gets
working plots, but none of them are referenced by this package.

```julia
using WasmMakie

fig = Figure(size = (400, 300))
ax = Axis(fig[1, 1]; title = "sine")
lines!(ax, collect(0:0.1:10), sin)
fig   # show(io, MIME"text/html", fig) → SELF-CONTAINED fragment: canvas +
      # glue + bundled fonts + recorded command stream + replayer. Works in
      # any notebook/docs system that honors the HTML MIME. Or explicitly:

write("plot.html", "<!doctype html><html><body>" * html_snippet(fig) * "</body></html>")
# → open plot.html in any browser. No server, no framework, no requests.
```

For interactive islands (stateless recompute), the HOST compiles a figure
kernel with WasmTarget and wraps the module:

```julia
# host side (e.g. Therapy/Snapshot.jl build step) — WasmMakie itself never compiles
bytes = WasmTarget.compile_multi([(my_figure_kernel, (), "show")]; ...)  # + import_specs()
write("island.html", "<!doctype html><html><body>" *
      wasm_html_snippet(bytes, "show"; width = 400, height = 300) * "</body></html>")
```

Both forms are verified end-to-end in headless Chromium by the E-001 suite gate
(`embedding contract GA` testset).

The full contract surface a host consumes: `import_specs()`, `js_glue()`
(includes the FontFace loader and buffered frame presenter), `js_specs()`,
`replay_js()`, `font_faces_json()`, `html_snippet(fig)`,
`wasm_html_snippet(bytes, export)`. Completion signal: the canvas gets
`data-wasmmakie-done="1"` once drawn.

### Flicker-free reactive frames

`js_glue()` implements the browser-standard front/back-buffer model. Hosts use
`canvas2d_frame_presenter(front)` to bind wasm imports to a detached
`OffscreenCanvas`; `present()` coalesces rapid updates and copies the newest
complete frame into the same visible canvas during `requestAnimationFrame`.
The front canvas is never removed, resized unnecessarily, or replaced by a
serialized image. Therapy uses this contract for ordinary `@island` apps, and
Snapshot uses the same primitives with notebook-wide bond scheduling.

The design follows the [WHATWG Canvas and OffscreenCanvas](https://html.spec.whatwg.org/multipage/canvas.html)
and [animation-frame](https://html.spec.whatwg.org/multipage/imagebitmap-and-animations.html#animation-frames)
standards. The host decides when a logical update is complete; WasmMakie owns
how that complete frame is buffered and presented.

## Architecture: two tracks, one draw layer

```
                 ┌────────────────────────────────────────────┐
                 │            src/draw/  (shared)             │
                 │  pure fns: (plain data, ctx) → canvas ops  │
                 └────────────▲───────────────▲───────────────┘
                              │               │
        ┌─────────────────────┴───┐       ┌───┴──────────────────────────┐
        │ CanvasMakie/  (Track A) │       │ src/core/  (Track B)         │
        │ true Makie.MakieScreen  │       │ static typed Makie API,      │
        │ backend on REAL Makie,  │       │ no reactive spine, compiled  │
        │ native Julia,           │       │ by WasmTarget; islands are   │
        │ RecordingCtx → replay   │       │ stateless recompute          │
        │ → headless-browser PNG  │       │ WasmCtx → wasm imports       │
        └─────────────────────────┘       └──────────────────────────────┘
          the translation oracle            the wasm product
          + the upstream candidate
```

- **`ops.jl`** is the single source of truth for the Canvas2D surface: every op's Julia stub,
  wasm signature, and JS body live in one table; the import specs and the JS glue are generated
  from it. Hosts never hand-copy the import list.
- **Verification** is differential, in the WasmTarget tradition: CanvasMakie is scored against
  CairoMakie's reference images (Makie's own ~372-test suite, tile-max-RMSE); the wasm build is
  gated on **command-stream equality** with the host-side run of the same program — a
  pixel-flake-free oracle.
- **Vendored, not invented**: Makie's pure-Julia leaf algorithms (PlotUtils ticks, GridLayoutBase
  solver, colormaps, text layouting, the `jl_rasterizer` software rasterizer) are vendored
  verbatim with provenance headers — see [VENDORED.md](VENDORED.md). Divergences exist only for
  demonstrable target constraints and are marked `# WASM-DIVERGENCE:`.

## Gallery — what works today

<!-- GALLERY:BEGIN — generated by reftests/gen_readme_gallery.jl, do not edit by hand -->
Every image below is rendered by the **static core itself** — the typed
`Figure`/`Axis` API producing a Canvas2D command stream, replayed by the
bundled JS replayer (the same pipeline a compiled wasm module drives).
These are the plot types that work TODAY; the parity corpus
(`reftests/scores_core_corpus.tsv`, scored against real Makie) is a ratchet,
so this gallery only grows. Regenerate with
`julia +1.12 --project=CanvasMakie/test reftests/gen_readme_gallery.jl`.

| | | |
|---|---|---|
| **single line**<br><img src="assets/gallery/single-line.png" width="260"> | **two lines cycle**<br><img src="assets/gallery/two-lines-cycle.png" width="260"> | **thick red line**<br><img src="assets/gallery/thick-red-line.png" width="260"> |
| **dashed line**<br><img src="assets/gallery/dashed-line.png" width="260"> | **scatter default**<br><img src="assets/gallery/scatter-default.png" width="260"> | **scatter sized rect**<br><img src="assets/gallery/scatter-sized-rect.png" width="260"> |
| **lines + scatter**<br><img src="assets/gallery/lines-scatter.png" width="260"> | **barplot**<br><img src="assets/gallery/barplot.png" width="260"> | **barplot negative**<br><img src="assets/gallery/barplot-negative.png" width="260"> |
| **heatmap viridis**<br><img src="assets/gallery/heatmap-viridis.png" width="260"> | **image primaries**<br><img src="assets/gallery/image-primaries.png" width="260"> | **titles and labels**<br><img src="assets/gallery/titles-and-labels.png" width="260"> |
| **2x2 grid**<br><img src="assets/gallery/2x2-grid.png" width="260"> | **axis: hidden decorations + spines**<br><img src="assets/gallery/axis-hidden-decorations-spines.png" width="260"> | **axis: minorgrid + bold title + subtitle**<br><img src="assets/gallery/axis-minorgrid-bold-title-subtitle.png" width="260"> |
| **legend: axislegend rt**<br><img src="assets/gallery/legend-axislegend-rt.png" width="260"> | **colorbar: heatmap-linked vertical**<br><img src="assets/gallery/colorbar-heatmap-linked-vertical.png" width="260"> | **layout: span + relative colsize**<br><img src="assets/gallery/layout-span-relative-colsize.png" width="260"> |
| **wave-1 annotations**<br><img src="assets/gallery/wave-1-annotations.png" width="260"> | **scatterlines**<br><img src="assets/gallery/scatterlines.png" width="260"> | **stairs pre**<br><img src="assets/gallery/stairs-pre.png" width="260"> |
| **hist 8 bins**<br><img src="assets/gallery/hist-8-bins.png" width="260"> | **stem + errorbars**<br><img src="assets/gallery/stem-errorbars.png" width="260"> | **pie**<br><img src="assets/gallery/pie.png" width="260"> |
| **boxplot**<br><img src="assets/gallery/boxplot.png" width="260"> | **violin**<br><img src="assets/gallery/violin.png" width="260"> | **grouped + stacked bars**<br><img src="assets/gallery/grouped-stacked-bars.png" width="260"> |
| **crossbar + waterfall**<br><img src="assets/gallery/crossbar-waterfall.png" width="260"> | **series**<br><img src="assets/gallery/series.png" width="260"> | **contour**<br><img src="assets/gallery/contour.png" width="260"> |
| **band**<br><img src="assets/gallery/band.png" width="260"> | **density**<br><img src="assets/gallery/density.png" width="260"> |  |
<!-- GALLERY:END -->

## Backend conformance

CanvasMakie (the true-Makie-backend twin in this repo) is audited against
Makie's backend interface with cross-backend reference scores — see
[CanvasMakie/CONFORMANCE.md](CanvasMakie/CONFORMANCE.md). Current 2D
reference pass rate: **150/166 (90.4%)** against the CairoMakie reference
set.

The dated, scope-separated [parity audit](PARITY_AUDIT.md) records the exact
remaining reference misses, the static-core compatibility surface, and the
priority order for the next high-value Makie features.

## Status

Pre-alpha, under active construction. The build plan and story ledger live in the parent
workspace (`WASMMAKIE_PLAN.md`). Makie pin: 0.24.11 / CairoMakie 0.15.11.

## Packages

| package | what | depends on |
|---|---|---|
| `WasmMakie` (root) | wasm-compilable core + draw layer + embedding contract | stdlib only |
| `CanvasMakie/` | true Makie backend (host-side), reference-suite runner | Makie, WasmMakie |

## License

MIT. Vendored code is from MIT-licensed sources (Makie.jl and its ecosystem); see VENDORED.md.
