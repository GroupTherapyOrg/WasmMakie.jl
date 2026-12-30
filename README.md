<div align="center">

<h1 align="center">
<img src="docs/assets/wasmmakie.svg" width="32" alt="">
&nbsp;WasmMakie.jl
</h1>

<p><strong>Makie plots that run in the browser.</strong></p>

<p>
<a href="https://github.com/GroupTherapyOrg/WasmMakie.jl/actions/workflows/CI.yml"><img src="https://github.com/GroupTherapyOrg/WasmMakie.jl/actions/workflows/CI.yml/badge.svg" alt="CI"></a>
<a href="https://grouptherapyorg.github.io/WasmMakie.jl/"><img src="https://img.shields.io/badge/docs-live-blue.svg" alt="Docs"></a>
<a href="LICENSE.md"><img src="https://img.shields.io/badge/license-MIT-green.svg" alt="License: MIT"></a>
</p>

</div>

Write a figure in Julia with the Makie commands you already know. WasmMakie saves it as a web page, or compiles it to WebAssembly so readers can interact with it. Neither needs a server.

**[Documentation and live examples](https://grouptherapyorg.github.io/WasmMakie.jl/)**

| | |
| :---: | :---: |
| <img src="docs/assets/examples/attractors.png" alt="Strange attractors" width="440"><br>Strange attractors | <img src="docs/assets/examples/color_cube.png" alt="Color cube" width="440"><br>Color cube |
| <img src="docs/assets/examples/spherical_harmonics.png" alt="Spherical harmonics" width="440"><br>Spherical harmonics | <img src="docs/assets/examples/surface_and_gradient.png" alt="Surface and gradient" width="440"><br>Surface and gradient |
| <img src="docs/assets/examples/linked_rings.png" alt="Linked rings" width="440"><br>Linked rings | <img src="docs/assets/examples/filled_sides.png" alt="Filled sides" width="440"><br>Filled sides |
| <img src="docs/assets/examples/basics.png" alt="Lines, points and bars" width="440"><br>Lines, points and bars | <img src="docs/assets/examples/statistics.png" alt="Statistics" width="440"><br>Statistics |

Every picture is a live figure in the docs. The first six follow [Beautiful Makie](https://beautiful.makie.org/) by Lazaro Alonso and contributors. [Try them](https://grouptherapyorg.github.io/WasmMakie.jl/beautiful-makie/).

## Install

```julia
using Pkg
Pkg.add("WasmMakie")
```

## Save a plot

Change `using CairoMakie` to `using WasmMakie` and save to a web page. Plot names, keywords and defaults follow Makie, so the [Makie docs](https://docs.makie.org/) apply here too.

```julia
using WasmMakie

fig = Figure()
ax = Axis(fig[1, 1]; title = "Damped sine", xlabel = "t", ylabel = "y")
ts = range(0, 10; length = 200)
lines!(ax, ts, @. exp(-0.2ts) * sin(2ts))

save("plot.html", fig)
```

The file holds the finished drawing and its fonts, so it works offline. `html_snippet(fig)` returns the same thing to paste into a page.

## Make it live

To redraw a plot with new numbers in the browser, compile the function that builds it:

```julia
using WasmMakie

function draw_wave()
    fig = Figure(size = (640, 420))
    ax = Axis(fig[1, 1]; title = "Computed in the browser")
    xs = collect(range(0.0, 2pi; length = 120))
    lines!(ax, xs, sin.(xs))
    render!(fig, WasmCtx())
    return nothing
end

wasm = compile_figure(draw_wave, ())
write("live.html", wasm_html_snippet(wasm, "draw_wave"; width = 640, height = 420))
```

Compiling happens once, on your computer. The first figure of a Julia session takes about a minute, and the next ones less. Readers of the page don't wait for it.

## Add sliders and buttons

With [Therapy.jl](https://github.com/GroupTherapyOrg/Therapy.jl), a slider sets a signal and the figure is drawn again. This is `src/components/Wave.jl` of an app; `Wave()` puts it on a page. [Getting started with Therapy](https://grouptherapyorg.github.io/Therapy.jl/getting-started/) shows the other two files.

```julia
using Therapy
import WasmMakie as WM

function wave(freq::Int64)
    fig = WM.Figure(size = (640, 340))
    ax = WM.Axis(fig[1, 1])
    ts = collect(range(0.0, 6.0; length = 120))
    WM.lines!(ax, ts, sin.(freq .* ts))
    return fig
end

@island function Wave()
    freq, set_freq = create_signal(Int64(3))
    create_effect(() -> WM.render!(wave(freq()), WM.WasmCtx()))
    return Div(
        Canvas(:width => 640, :height => 340),
        Input(:type => "range", :min => "1", :max => "8", :value => "3", :on_input => set_freq),
    )
end
```

Figures also appear in Pluto notebooks, and [Snapshot.jl](https://github.com/GroupTherapyOrg/Snapshot.jl) exports those notebooks as interactive web pages.

## What is included

WasmMakie draws nearly everything CairoMakie does: 2D and 3D plots, themes, colormaps, layouts, legends, LaTeX, dates and units. More than 300 figures and 8,000 settings were compared with CairoMakie. [The audit](PARITY_AUDIT.md) lists the results.

Some parts of Makie are left out on purpose, because in a browser the page holds the state. Use [signals](https://grouptherapyorg.github.io/WasmMakie.jl/signals/) for `Observable` and `@lift`, a function for `@recipe`, and a figure that moves by itself for `record`.

A live figure is small: the ones on the Beautiful Makie page are 65 to 145 KB each, compressed.

## More

- [Getting started](https://grouptherapyorg.github.io/WasmMakie.jl/getting-started/)
- [Gallery of plot types](https://grouptherapyorg.github.io/WasmMakie.jl/gallery/)
- [What changed in each version](CHANGELOG.md)
- [From Observables to signals](https://grouptherapyorg.github.io/WasmMakie.jl/signals/)
- [Code adapted from other packages](VENDORED.md)
- [MIT license](LICENSE.md)
