# routes/stack/index.jl: Pairing WasmMakie.jl with WasmTarget.jl, Therapy.jl, and Snapshot.jl.

() -> begin
    c(s) = Code(:class => "wm-code", s)

    sections = Tuple{
        String,
        String,
    }[
        ("wasmtarget", "With WasmTarget.jl"),
        ("therapy", "With Therapy.jl"),
        ("snapshot", "With Snapshot.jl"),
        ("contract", "Embedding Contract"),
        ("canvasmakie", "CanvasMakie (Server Twin)"),
    ]

    wasmtarget_julia = """using LinearAlgebra
using Random
using WasmMakie

function draw_pca_projection(seed_i::Int64)
    rng = MersenneTwister(Int(seed_i))
    n = Int64(80)
    X = Matrix{Float64}(undef, n, 2)
    i = Int64(1)
    while i <= n
        z1 = randn(rng)
        z2 = 0.35 * randn(rng)
        X[i, 1] = z1
        X[i, 2] = 0.75 * z1 + z2
        i = i + Int64(1)
    end

    # Compute SVD in pure Julia inside the exact same WasmGC module
    F = svd(X)
    u1 = F.Vt[1, 1]
    u2 = F.Vt[1, 2]

    xs = Vector{Float64}(undef, n)
    ys = Vector{Float64}(undef, n)
    k = Int64(1)
    while k <= n
        xs[k] = X[k, 1]
        ys[k] = X[k, 2]
        k = k + Int64(1)
    end

    fig = Figure(size = (640.0, 400.0))
    ax = Axis(fig[1, 1]; title = "Pure-Julia SVD + WasmMakie", xlabel = "x1", ylabel = "x2")
    scatter!(ax, xs, ys; color = (Cycled(1), 0.75), markersize = 7.0, label = "samples")
    lines!(
        ax,
        [-3.0 * u1, 3.0 * u1],
        [-3.0 * u2, 3.0 * u2];
        color = Cycled(2),
        linewidth = 2.5,
        label = "PC1",
    )
    axislegend(ax; position = :lt)
    render!(fig, WasmCtx())
    return nothing
end

wasm_bytes = compile_figure(draw_pca_projection, (Int64,))
write("pca_plot.wasm", wasm_bytes)
write("wasmmakie_glue.js", js_glue())"""

    wasmtarget_js = """const canvas = document.getElementById("plot");
const presenter = canvas2d_frame_presenter(canvas);
const faces = [
  {
    family: "WasmMakie Heros",
    weight: 400,
    style: "normal",
    url: "/fonts/WasmMakieHeros-Regular.woff2",
  },
];
await canvas2d_load_fonts(faces);
canvas2d_setup_hidpi(presenter.target, 640, 400);

const { instance } = await WebAssembly.instantiateStreaming(
  fetch("pca_plot.wasm"),
  {
    canvas2d: canvas2d_imports(presenter.target),
    dart: {
      stackTraceGetCurrent: () => new Error().stack || "",
      stackTraceToString: (t) => String(t),
      print: (s) => console.log(s),
      stringFromAsciiBytes: () => "",
      stringFromCharCodeArray: () => "",
    },
    io: new Proxy({}, { get: () => () => 0 }),
    Math: { pow: Math.pow },
  },
  { builtins: ["js-string"] }
);

function redraw(seed) {
  canvas2d_setup_hidpi(presenter.target, 640, 400);
  instance.exports.draw_pca_projection(BigInt(seed));
  presenter.present();
}

redraw(42);"""

    therapy_code = """using Therapy
import WasmMakie as WM
using WasmMakie: band!, lines!

# Zero-config setup: loading Therapy + WasmMakie automatically registers
# WasmMakie as Therapy's Canvas2D provider (via WasmMakieTherapyExt).
# Tip: use `import WasmMakie as WM` so `Figure`, `Label`, and `Legend`
# never collide with Therapy's HTML elements of the same name.

# 1. Static / SSR routes — drop any WasmMakie Figure directly into VNodes:
function StaticChartCard()
    fig = WM.Figure(size = (640, 360))
    ax = WM.Axis(fig[1, 1]; title = "Direct SSR Figure", xlabel = "x", ylabel = "y")
    xs = collect(range(0.0, 2pi; length = 120))
    lines!(ax, xs, sin.(xs); linewidth = 2.2)
    return Div(:class => "rounded-xl border p-4", fig)
end

# 2. Interactive client-side @island — compiles pure Julia to WasmGC:
@island hydrate = :visible function DampedWavePlot()
    freq, set_freq = create_signal(Int64(3))

    create_effect(
        () -> begin
            f = Float64(freq())
            fig = WM.Figure(size = (640.0, 340.0))
            ax = WM.Axis(
                fig[1, 1];
                title = "Reactive Therapy Island",
                xlabel = "t",
                ylabel = "y",
            )

            n = Int64(120)
            ts = Float64[]
            ys = Float64[]
            lo = Float64[]
            hi = Float64[]
            i = Int64(0)
            while i < n
                t = Float64(i) / Float64(n - Int64(1)) * 6.0
                y = exp(-0.25 * t) * sin(f * t)
                push!(ts, t)
                push!(ys, y)
                push!(lo, y - 0.16)
                push!(hi, y + 0.16)
                i = i + Int64(1)
            end

            band!(ax, ts, lo, hi; color = (WM.Cycled(1), 0.22))
            lines!(ax, ts, ys; color = WM.Cycled(1), linewidth = 2.2)
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    return Div(
        Canvas(:width => 640, :height => 340, :style => "display:block;width:100%;height:auto;"),
        Button(:on_click => () -> set_freq(max(Int64(1), freq() - Int64(1))), "-"),
        Span(freq),
        Button(:on_click => () -> set_freq(min(Int64(8), freq() + Int64(1))), "+"),
    )
end"""

    snapshot_code = """# Inside a Pluto.jl notebook cell:
using WasmMakie

begin
    f = Float64(freq_slider)
    fig = Figure(size = (640.0, 380.0))
    ax = Axis(fig[1, 1]; title = "Notebook Parameter Sweep", xlabel = "x", ylabel = "y")
    xs = collect(range(0.0, 2pi; length = 140))
    lines!(ax, xs, sin.(f .* xs); color = Cycled(1), linewidth = 2.2)
    fig
end"""

    body = Div(
        :class => "space-y-12",
        Div(
            :class => "space-y-3",
            H1(:class => "wm-display text-3xl sm:text-4xl", "The GroupTherapy Stack"),
            P(
                :class => "wm-lede",
                "WasmMakie.jl is host-agnostic. It compiles cleanly on top of WasmTarget.jl and integrates directly with Therapy.jl, Snapshot.jl, or any custom web page.",
            ),
        ),
        # 1. WasmTarget.jl
        Section(
            :class => "space-y-4",
            Div(
                :class => "flex flex-wrap items-center justify-between gap-2",
                H2(
                    :id => "wasmtarget",
                    :class => "wm-h2 flex-1",
                    "With WasmTarget.jl",
                ),
                A(
                    :href => "https://grouptherapyorg.github.io/WasmTarget.jl/",
                    :target => "_blank",
                    :rel => "noopener noreferrer",
                    :class => "wm-link text-sm",
                    "WasmTarget.jl Docs ↗",
                ),
            ),
            P(
                :class => "wm-prose",
                "WasmMakie compiles plotting functions directly to standalone WasmGC binaries through ",
                c("WasmTarget.jl"),
                ". All 72 Canvas2D operations lower to native ",
                c("\"canvas2d\""),
                " host imports and standard ",
                c("wasm:js-string"),
                " builtins.",
            ),
            Ul(
                :class => "list-disc pl-6 space-y-2 wm-prose",
                Li(
                    Strong(:class => "text-[var(--text)]", "Standalone WasmGC + JS glue: "),
                    c("compile_figure(fn, argtypes)"),
                    " emits the ",
                    c(".wasm"),
                    " binary, and ",
                    c("WasmMakie.js_glue()"),
                    " provides ",
                    c("canvas2d_imports(canvas)"),
                    " plus the double-buffered ",
                    c("OffscreenCanvas"),
                    " ",
                    c("canvas2d_frame_presenter"),
                    ".",
                ),
                Li(
                    Strong(
                        :class => "text-[var(--text)]",
                        "Compact passive array.new_data LUTs: ",
                    ),
                    "WasmTarget emits constant arrays via passive data segments (",
                    c("array.new_data"),
                    "), keeping all 25 colormap LUTs and bundled font metrics compact inside the compiled module.",
                ),
                Li(
                    Strong(
                        :class => "text-[var(--text)]",
                        "Compute and plot in one binary: ",
                    ),
                    "pure-Julia ",
                    c("LinearAlgebra"),
                    ", ",
                    c("Random"),
                    ", ",
                    c("Statistics"),
                    ", and ",
                    c("StatsBase"),
                    " code compiles into the exact same WasmGC module as your figure, so numerical updates never cross a JS serialization boundary.",
                ),
            ),
            CodePanel(
                "Julia",
                "Compile standalone .wasm + JS glue",
                wasmtarget_julia;
                lang = "julia",
            ),
            CodePanel(
                "JavaScript",
                "Stream, instantiate, and redraw with zero flicker",
                wasmtarget_js;
                lang = "javascript",
            ),
        ),
        # 2. Therapy.jl
        Section(
            :class => "space-y-4",
            Div(
                :class => "flex flex-wrap items-center justify-between gap-2",
                H2(:id => "therapy", :class => "wm-h2 flex-1", "With Therapy.jl"),
                A(
                    :href => "https://grouptherapyorg.github.io/Therapy.jl/",
                    :target => "_blank",
                    :rel => "noopener noreferrer",
                    :class => "wm-link text-sm",
                    "Therapy.jl Docs ↗",
                ),
            ),
            P(
                :class => "wm-prose",
                "Loading ",
                c("Therapy"),
                " and ",
                c("WasmMakie"),
                " together activates the built-in ",
                c("WasmMakieTherapyExt"),
                " package extension automatically — registering WasmMakie as Therapy's Canvas2D provider with zero boilerplate and letting you drop any ",
                c("WasmMakie.Figure"),
                " directly into VNode trees (responsive HiDPI with automatic font deduplication). For interactive client-side plots, write reactive ",
                c("@island"),
                " components driven by ",
                c("create_signal"),
                " and ",
                c("create_effect"),
                " — Therapy emits each island as a streaming external ",
                c(".wasm"),
                " asset and supports lazy viewport hydration via ",
                c("hydrate = :visible"),
                ".",
            ),
            CodeBlock(therapy_code; lang = "julia"),
            Div(
                :class => "wm-note",
                Strong(:class => "text-[var(--text)]", "Hydration strategies: "),
                "Use ",
                c("@island hydrate = :eager"),
                " for above-the-fold hero figures so they draw immediately on page load, and ",
                c("@island hydrate = :visible"),
                " for below-the-fold charts so browsers defer fetching and instantiating their ",
                c(".wasm"),
                " until scrolled into view.",
            ),
        ),
        # 3. Snapshot.jl
        Section(
            :class => "space-y-4",
            Div(
                :class => "flex flex-wrap items-center justify-between gap-2",
                H2(:id => "snapshot", :class => "wm-h2 flex-1", "With Snapshot.jl"),
                A(
                    :href => "https://github.com/GroupTherapyOrg/Snapshot.jl",
                    :target => "_blank",
                    :rel => "noopener noreferrer",
                    :class => "wm-link text-sm",
                    "Snapshot.jl on GitHub ↗",
                ),
            ),
            P(
                :class => "wm-prose",
                "During live Pluto development, ",
                c("WasmMakiePlutoExt"),
                " activates automatically when ",
                c("AbstractPlutoDingetjes"),
                " (including via ",
                c("PlutoUI"),
                ") is loaded: it transfers the bundled Makie font atlas once via ",
                c("published_to_js"),
                " and reuses the existing ",
                c("<canvas>"),
                " in place across ",
                c("@bind"),
                " updates for crisp, flicker-free interactive editing. On export, ",
                "Snapshot.jl compiles those same reactive Pluto.jl cells into standalone HTML and client-side WasmGC bundles that run with no Julia server.",
            ),
            P(
                :class => "wm-prose",
                "Because WasmMakie owns the detached ",
                c("OffscreenCanvas"),
                " presenter (",
                c("canvas2d_frame_presenter"),
                "), rapid slider drags coalesce onto ",
                c("requestAnimationFrame"),
                " and swap only complete frames onto the visible canvas, eliminating flicker during continuous updates.",
            ),
            CodeBlock(snapshot_code; lang = "julia"),
        ),
        # 4. Embedding Contract Reference
        Section(
            :class => "space-y-4",
            H2(:id => "contract", :class => "wm-h2", "Embedding Contract"),
            P(
                :class => "wm-prose",
                "Every host framework and standalone page talks to WasmMakie through the same small public contract:",
            ),
            Div(
                :class => "wm-table-wrap",
                Table(
                    :class => "wm-table",
                    Thead(Tr(Th("Function"), Th("Purpose"))),
                    Tbody(
                        Tr(
                            Td(c("html_snippet(fig; fonts = true, runtime = true, hidpi = false)")),
                            Td(
                                "Self-contained HTML fragment with canvas, bundled fonts, recorded Canvas2D stream, and JS replayer (set ",
                                c("fonts = false, runtime = false"),
                                " on subsequent figures).",
                            ),
                        ),
                        Tr(
                            Td(c("save(path, fig; fonts = true, hidpi = false)")),
                            Td(
                                "Write a figure directly to ",
                                c(".html"),
                                ", ",
                                c(".json"),
                                " (recorded command stream), or ",
                                c(".png"),
                                ".",
                            ),
                        ),
                        Tr(
                            Td(c("compile_figure(fn, argtypes; optimize = true, opt_level = :Os, exception_mode = :values)")),
                            Td(
                                "Compile a WasmMakie plotting function to WasmGC bytes against the ",
                                c("\"canvas2d\""),
                                " host module.",
                            ),
                        ),
                        Tr(
                            Td(c("wasm_html_snippet(bytes, export; width, height)")),
                            Td(
                                "Wrap a compiled WasmGC module in a one-call standalone HTML fragment.",
                            ),
                        ),
                        Tr(
                            Td(c("import_specs()")),
                            Td(
                                "Return the 72-op ",
                                c("\"canvas2d\""),
                                " import metadata table used by host compilers such as Therapy.jl.",
                            ),
                        ),
                        Tr(
                            Td(c("js_glue()")),
                            Td(
                                "Generate the canonical JS host module (",
                                c("canvas2d_imports"),
                                ", ",
                                c("canvas2d_frame_presenter"),
                                ", ",
                                c("canvas2d_load_fonts"),
                                ").",
                            ),
                        ),
                        Tr(
                            Td(c("font_faces_json(; full_fonts = false, font_urls = nothing)")),
                            Td(
                                "Bundled WOFF2 Makie font payloads (74 KB default, or external ",
                                c("font_urls"),
                                ") for crisp, reproducible Canvas2D text metrics across browsers.",
                            ),
                        ),
                    ),
                ),
            ),
        ),
        # 5. CanvasMakie
        Section(
            :class => "space-y-4",
            H2(:id => "canvasmakie", :class => "wm-h2", "CanvasMakie (Server-Side Twin)"),
            P(
                :class => "wm-prose",
                "The same repository also includes ",
                c("CanvasMakie"),
                ", a full Makie backend over the shared Canvas2D draw layer (",
                c("CanvasMakie.activate!()"),
                ", ",
                c("colorbuffer"),
                ", ",
                c("backend_show"),
                ") for server-side PNG rendering and Makie 2D reference testing. See ",
                A(
                    :href =>
                        "https://github.com/GroupTherapyOrg/WasmMakie.jl/blob/main/CanvasMakie/CONFORMANCE.md",
                    :target => "_blank",
                    :rel => "noopener noreferrer",
                    :class => "wm-link",
                    "CanvasMakie/CONFORMANCE.md",
                ),
                " for the backend conformance matrix.",
            ),
        ),
    )

    return PageWithTOC(sections, body)
end
