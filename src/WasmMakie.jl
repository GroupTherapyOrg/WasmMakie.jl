"""
    WasmMakie

Makie's 2D (`Axis`) and 3D (`Axis3`) plotting API rendered through HTML Canvas2D
and compiled natively to WebAssembly GC (WasmGC) via `WasmTarget.jl`.

WasmMakie is a standalone, host-agnostic plotting backend designed for near
1-to-1 drop-in parity with `CairoMakie.jl`:
  - `import_specs()` — the `canvas2d` Wasm import surface
  - `js_glue()`      — the canonical JS import-object factory + font loader
  - `compile_figure` — compiles any WasmMakie drawing kernel via `WasmTarget.compile`
  - `html_snippet` / `wasm_html_snippet` / `save` / `show(MIME"text/html")`
"""
module WasmMakie

import Base64
import WasmTarget

include("ops.jl")
include("fonts.jl")
include("ctx.jl")
include("draw/lines.jl")
include("draw/scatter.jl")
include("draw/image.jl")
include("draw/poly.jl")
include("draw/mesh.jl")
include("vendor/colormap_viridis.jl")
include("vendor/colors.jl")
include("vendor/colormaps.jl")
include("core/theme.jl")
include("core/plots.jl")
include("core/geometry.jl")
include("core/layout.jl")
include("core/scene3d.jl")
include("core/figure.jl")
include("core/plot_api.jl")
include("core/nonmutating.jl")
include("vendor/ticks.jl")
include("vendor/tick_format.jl")
include("vendor/linear_ticks.jl")
include("vendor/contour.jl")
include("core/text_extents.jl")
include("vendor/text_layouting.jl")
include("vendor/font_metrics.jl")
include("core/axis.jl")
include("core/axis3.jl")
include("core/plot3d_api.jl")
include("core/render.jl")
include("core/render3d.jl")
include("embed.jl")

# Runtime / embedding / compilation contract
export CANVAS_OPS, WASMTARGET_V2, import_specs, js_glue, font_faces_json, FONT_FACES
export AbstractCtx, WasmCtx, RecordingCtx, Command, to_json
export html_snippet, wasm_html_snippet, replay_js, js_specs
export compile_figure, activate!, save

# Colors, colormaps & themes
export wong_colors, cycle_color, to_color, Cycled
export ColormapSpec, Reverse, to_colormap, sample_colormap
export Theme, default_theme, current_theme, set_theme!, with_theme
export theme_minimal, theme_dark, theme_black, theme_light, theme_ggplot2, theme_latexfonts

# Layout, blocks, scales, ticks & aspect
export Figure, Axis, Axis3, GridPosition, GridLayout, FigureAxisPlot, AxisPlot
export Legend, LineElement, MarkerElement, PolyElement, axislegend
export Colorbar, Label, Box
export colsize!, rowsize!, colgap!, rowgap!, resize_to_layout!, Relative, Fixed, Auto
export DataAspect, AxisAspect, LinearTicks, WilkinsonTicks, IntervalsBetween, pseudolog10
export limits!, xlims!, ylims!, zlims!, autolimits!
export linkxaxes!, linkyaxes!, linkaxes!
export hidedecorations!, hidexdecorations!, hideydecorations!, hidespines!
export render!, Rect2, screen_to_data
export Camera3D, MeshBuffer3D, LineBuffer3D, ScatterBuffer3D

# Text & layout utilities
export GlyphExtent, ExtentProvider, glyph_extent!, text_advance!, string_extent!
export GlyphCollection, glyph_collection!, halign2num, valign2num
export TableExtents

# Mutating 2D & 3D plot primitives & recipes
export lines!, scatter!, scatterlines!, barplot!, stairs!, stem!, band!
export hlines!, vlines!, ablines!, hspan!, vspan!, linesegments!
export poly!, mesh!, surface!, wireframe!, meshscatter!
export heatmap!, image!, contour!, contourf!
export hist!, density!, boxplot!, violin!
export errorbars!, rangebars!, arrows!, arrows2d!
export text!, bracket!, spy!, ecdfplot!
export series!, crossbar!, waterfall!, pie!

# Non-mutating 2D & 3D plot primitives & recipes (returning FigureAxisPlot / AxisPlot)
export lines, scatter, scatterlines, barplot, stairs, stem, band
export hlines, vlines, ablines, hspan, vspan, linesegments
export poly, mesh, surface, wireframe, meshscatter
export heatmap, image, contour, contourf
export hist, density, boxplot, violin
export errorbars, rangebars, arrows, arrows2d
export text, bracket, spy, ecdfplot
export series, crossbar, waterfall, pie

end # module
