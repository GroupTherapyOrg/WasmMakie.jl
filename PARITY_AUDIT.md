# WasmMakie parity audit — 2026-07-14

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
