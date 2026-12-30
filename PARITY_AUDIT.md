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

## What is left out on purpose

WasmMakie follows CairoMakie: it draws a figure. In a web page, the page holds the state and calls the
figure's function again, so the parts of Makie that keep a figure alive in a window have no place here.

| Part of Makie | Instead |
|---|---|
| `Observable`, `@lift`, `on`, `events` | signals: the page holds the value and draws the figure again |
| `record` | a live figure can move by itself |
| `@recipe` | a function that calls other plots |
| zoom and pan with the mouse, `DataInspector`, key and mouse helpers | controls on the page, connected to the limits. CairoMakie does not have these either |
| `volume` | CairoMakie cannot draw it either |
| `PointLight`, `SpotLight`, `RectLight` | accepted and not drawn, as in CairoMakie |
| `snap` of sliders, `restriction` of `Textbox`, `fixrmin` and `normalize_theta_ticks` of `PolarAxis` | accepted, not used: they only change how the mouse and keyboard behave in a window |
| `gridnest!`, `labelslider!`, `labelslidergrid!`, `axis3d!`, the `old_cam3d` cameras | undocumented, deprecated or old in Makie; use `GridLayout`, `SliderGrid`, `Axis3` and `cam3d!` |

## What is missing

| Part of Makie | What works |
|---|---|
| `boundingbox` in pixels, of text and of plots in a `PolarAxis` | `boundingbox` gives data units; `string_extent!` measures text |
| affine units such as °C on one axis with K | each on an axis of its own |

## What differs on purpose

See "Different from Makie on purpose" in `CHANGELOG.md`.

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
