# WasmMakie parity audit, 2026-12-24

The reference is Makie 0.24.17 with CairoMakie 0.15.17. "Matches" means: compared by a script in
`reftests/`, within the limit written there. Anything not listed was not compared.

## What was compared

| Check | Result |
|---|---|
| `check_plots.jl`: figures drawn by both packages | 340 of 340 within their limits. Cases with a wider limit are in `LOOSE`, each with its reason |
| `check_values.jl`: every setting of every plot with many kinds of values | 7,661 of 8,114 match. The other 453 are in `values_known.txt`, each with its limit and reason |
| `run_refsuite.jl`: Makie's own reference pictures, drawn by CanvasMakie | 149 of 166 pass |
| `run_core_corpus.jl`: older set of figures | 32 of 32 within the limit |
| wasm against Julia: 40 figures that use every part of the package | the same drawing commands |
| `check_block_defaults.jl`: default attributes of blocks | 618, all the same |
| `check_themes.jl`: values in Makie's 7 themes | 224, all the same |
| `check_axis_layout.jl`: axis settings | 44, all the same |
| `check_block_layout.jl`: block positions | 222 in 36 figures, all the same |
| `check_grid_solver.jl`: random grids | 400, all the same |
| `check_colormaps.jl` | 1,746, all the same |
| `check_dates.jl`: ticks for random date ranges | 20,000, all the same |
| `check_latex.jl`: characters of LaTeX text | 2,279, all the same |

## What is missing

| Part of Makie | Why |
|---|---|
| `volume` | CairoMakie cannot draw it either |
| `Observable`, `@lift`, `on`, `events`, `record` | the page holds the state and draws the figure again |
| zoom and pan with the mouse, `DataInspector`, key and mouse helpers | belong to a window; CairoMakie does not have them either |
| `@recipe` | needs types that are only known while the program runs; a function does the same |
| `PointLight`, `SpotLight`, `RectLight` | accepted and not drawn, as in CairoMakie |
| `snap` of sliders, `restriction` of `Textbox`, `fixrmin` and `normalize_theta_ticks` of `PolarAxis` | accepted, not used: they only change how the mouse and keyboard behave in a window |
| `boundingbox` of text and of plots in a `PolarAxis` in pixels | `boundingbox` gives data units; `string_extent!` measures text |
| `gridnest!`, `labelslider!`, `labelslidergrid!`, `axis3d!`, the `old_cam3d` cameras | undocumented, deprecated or old in Makie; use `GridLayout`, `SliderGrid`, `Axis3` and `cam3d!` |
| affine units such as °C | drawn on their own; they cannot share an axis with K |

## What differs on purpose

See "Different from Makie on purpose" in `CHANGELOG.md`.

---

The rest of this file is the audit of 2026-07-14. Its numbers are for CanvasMakie and for the
older subset. The reference pictures and the older set were measured again on 2026-12-24, see above.
The one new failure, "Heatmap Shader", also fails with version 0.3.3.

## Audit of 2026-07-14

This audit separates two products that share the draw layer:

- **CanvasMakie** is a real `MakieScreen` and is measured against Makie's 2D
  reference images.
- **WasmMakie's static core** is the host-agnostic, concrete-typed API that
  WasmTarget compiles. It intentionally does not embed Makie's Observable or
  window-event runtime; Therapy and Snapshot schedule complete recomputations.

“Parity” below therefore means useful source/API compatibility and equivalent
2D output, not an unsupported claim that every Makie program compiles unchanged.

## Current evidence

| Gate | Current evidence |
|---|---|
| Makie 2D references | 150/166 (90.4%) |
| static-core corpus vs real Makie | 32/32 within its recorded threshold |
| wasm vs host command streams | 14/14 bit-identical |
| static-core test scaffold | 137/137 before this audit; new limit/poly cases added |
| redraw budget | about 1.8 ms median in the committed budget ledger |
| module budget | about 189 KB gzip in the committed budget ledger |

The 16 reference misses are explicit, not hidden:

- contour level/color rendering (1);
- subpixel scatter, marker offsets/rotation, and image-marker billboard behavior (4);
- LaTeX-after-construction and wrapped labels (2);
- nonlinear triplot/Voronoi transforms, transformed arrows, arrow z-order, and
  quiver (5);
- one pie case errors loudly because CanvasMakie does not implement pattern
  fills;
- three cases are recorded unsupported: streamplot animation, line-color
  animation, and scatter glow without a reference image for this backend pin.

Authoritative details are in `reftests/scores_*.tsv`; regeneration is documented
in `CanvasMakie/CONFORMANCE.md`.

## High-value static-core surface

Supported families include lines/scatter, bars, heatmap/image, contours,
polygons and bands, hist/density, error/range bars, stairs/stem, pie/box/violin,
series/waterfall, 2D mesh/surface/meshscatter, legends, colorbars, grids, axis
decorations, spans/segments, and labels/titles configured through `Axis`.

This audit closes two common source-compatibility gaps using the existing typed
model and renderer:

- `limits!`, `xlims!`, `ylims!`, and `autolimits!`, including one-sided
  automatic limits (`nothing`) and reversed axes;
- public `poly!` for Makie-style vectors of 2-tuples and x/y vectors.

## Prioritized remaining work

1. `text!` annotations and 2D `arrows!`/quiver are the largest ordinary plotting
   gaps. They should reuse the existing text layout and segment/poly draw paths,
   then enter both the real-Makie and wasm differential corpora.
2. Scatter marker offsets/rotation are the largest primitive reference delta;
   fix the shared draw transform rather than tuning reference images.
3. Nonlinear plot transforms need one typed transformation contract shared by
   limits and drawing; recipe-specific coordinate rewrites would be brittle.
4. Pattern fills are lower priority but must remain a loud error until a
   Canvas2D pattern resource contract exists.
5. Picking, camera controls, and Makie's in-process Observable/event loop are not
   implied by the static core. Hosts provide reactive scheduling; a future input
   protocol should be designed at the backend boundary rather than copied into
   individual plots.

## Interactive-frame contract

WasmMakie owns detached-buffer creation and atomic presentation into one stable
front canvas. Hosts own logical update boundaries. Therapy uses the presenter
for ordinary islands; Snapshot adds notebook-wide latest-wins dependency
scheduling and consumes the same presenter. The browser tests require stable DOM
identity, no sampled blank frame, and one front-buffer commit for a same-task
update burst.

The implementation is based on WHATWG Canvas/OffscreenCanvas and
`requestAnimationFrame`; it does not serialize plots to images or replace the
visible canvas between updates.
