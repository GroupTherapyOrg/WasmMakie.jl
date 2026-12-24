# routes/stack/index.jl: WasmMakie with WasmTarget.jl, Therapy.jl and Snapshot.jl.

() -> begin
    c(s) = Code(:class => "wm-code", s)
    ext(href, label) =
        A(:href => href, :target => "_blank", :rel => "noopener noreferrer", :class => "wm-link", label)
    page(path, label) = A(:href => docs_href(path), :class => "wm-link", label)
    prose(parts...) = P(:class => "wm-prose", parts...)
    section(id, title, parts...) =
        Section(:class => "space-y-4", H2(:id => id, :class => "wm-h2", title), parts...)

    sections = Tuple{String, String}[
        ("therapy", "Websites: Therapy.jl"),
        ("snapshot", "Notebooks: Snapshot.jl"),
        ("wasmtarget", "Your own page: WasmTarget.jl"),
        ("contract", "Function reference"),
        ("canvasmakie", "PNG files on a server"),
    ]

    static_code = """using Therapy
import WasmMakie as WM

function ChartCard()
    fig = WM.Figure()
    ax = WM.Axis(fig[1, 1])
    xs = range(0, 2pi; length = 100)
    WM.lines!(ax, xs, sin.(xs))
    return Div(:class => "card", fig)
end"""

    island_code = """function wave(freq::Int64)
    fig = WM.Figure(size = (640, 340))
    ax = WM.Axis(fig[1, 1]; xlabel = "t", ylabel = "y")
    ts = collect(range(0.0, 6.0; length = 120))
    WM.lines!(ax, ts, exp.(-0.25 .* ts) .* sin.(freq .* ts))
    return fig
end

@island hydrate = :visible function DampedWave()
    freq, set_freq = create_signal(Int64(3))
    create_effect(() -> WM.render!(wave(freq()), WM.WasmCtx()))
    return Div(
        Canvas(:width => 640, :height => 340),
        Input(:type => "range", :min => "1", :max => "8", :value => "3", :on_input => set_freq),
    )
end"""

    snapshot_code = """# one cell
@bind freq Slider(1:8)

# another cell
begin
    fig = Figure()
    ax = Axis(fig[1, 1]; title = "freq = \$freq")
    xs = range(0, 2pi; length = 140)
    lines!(ax, xs, sin.(freq .* xs))
    fig
end"""

    wasmtarget_julia = """using LinearAlgebra, Random, WasmMakie

function draw_pca(seed::Int64)
    rng = MersenneTwister(seed)
    x = randn(rng, 80)
    y = 0.75 .* x .+ 0.35 .* randn(rng, 80)
    v = svd(hcat(x, y)).Vt

    fig = Figure(size = (640, 400))
    ax = Axis(fig[1, 1]; title = "Principal direction")
    scatter!(ax, x, y)
    lines!(ax, [-3.0, 3.0] .* v[1, 1], [-3.0, 3.0] .* v[1, 2]; color = Cycled(2))
    render!(fig, WasmCtx())
    return nothing
end

write("pca.wasm", compile_figure(draw_pca, (Int64,)))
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

const { instance } = await WebAssembly.instantiateStreaming(
  fetch("pca.wasm"),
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
  instance.exports.draw_pca(BigInt(seed));
  presenter.present();
}

redraw(42);"""

    reference = [
        ("save(path, fig)", "Writes a figure to .html, .png or .json. The .json file lists the drawing commands."),
        ("html_snippet(fig; fonts = true, runtime = true)", "Returns a figure as HTML to paste into a page. After the first figure on a page, set fonts and runtime to false so they are not repeated."),
        ("compile_figure(f, argtypes; optimize = true)", "Compiles a drawing function to WebAssembly."),
        ("wasm_html_snippet(bytes, name; width, height)", "Wraps a compiled function in HTML that runs it."),
        ("js_glue()", "Returns the JavaScript that connects a compiled figure to a canvas."),
        ("font_faces_json(; full_fonts = false, font_urls = nothing)", "Returns the fonts that Makie uses, ready for canvas2d_load_fonts."),
        ("WasmMakie.live_js_glue(; serif = false)", "Returns js_glue() with the fonts included. Set serif to true when a live figure uses theme_latexfonts."),
        ("import_specs()", "Lists the canvas functions a compiled figure calls. Only needed when writing your own compiler setup."),
    ]

    body = Div(
        :class => "space-y-12",
        Div(
            :class => "space-y-3",
            H1(:class => "wm-display text-3xl sm:text-4xl", "The GroupTherapy stack"),
            P(:class => "wm-lede", "WasmMakie draws the figures. These packages put them in websites and notebooks."),
        ),
        section(
            "therapy", "Websites: Therapy.jl",
            prose(
                "Place a figure anywhere in a Therapy page. No setup is needed beyond loading both packages. The ",
                ext("https://grouptherapyorg.github.io/Therapy.jl/", "Therapy docs"), " cover the rest.",
            ),
            CodeBlock(static_code; lang = "julia"),
            prose("For a figure that reacts to controls, write an island:"),
            CodeBlock(island_code; lang = "julia"),
            prose(
                c("hydrate = :visible"), " loads the figure when someone scrolls to it. Use ", c(":eager"),
                " for a figure at the top of the page. More on this in ", page("/signals/", "Signals"), ".",
            ),
            Div(
                :class => "wm-note",
                "Therapy and WasmMakie both export ", c("Figure"), ", ", c("Label"), " and ", c("Legend"),
                ". Writing ", c("import WasmMakie as WM"), " keeps them apart.",
            ),
        ),
        section(
            "snapshot", "Notebooks: Snapshot.jl",
            prose(
                "In Pluto, end a cell with a figure and it appears, redrawing smoothly as you move a slider. ",
                ext("https://github.com/GroupTherapyOrg/Snapshot.jl", "Snapshot.jl"),
                " then exports the notebook as a web page that stays interactive without Julia.",
            ),
            CodeBlock(snapshot_code; lang = "julia"),
        ),
        section(
            "wasmtarget", "Your own page: WasmTarget.jl",
            prose(
                "WasmTarget.jl is the compiler underneath. Use it directly to add a figure to any page. The calculation and the drawing go into the same file, so this example computes its own decomposition in the browser. The ",
                ext("https://grouptherapyorg.github.io/WasmTarget.jl/", "WasmTarget docs"),
                " list what Julia code it can compile.",
            ),
            CodePanel("Julia", "compile", wasmtarget_julia; lang = "julia"),
            CodePanel("JavaScript", "load and redraw", wasmtarget_js; lang = "javascript"),
        ),
        section(
            "contract", "Function reference",
            Div(
                :class => "wm-table-wrap",
                Table(
                    :class => "wm-table wm-api",
                    Tbody([Tr(Td(c(name)), Td(text)) for (name, text) in reference]...),
                ),
            ),
        ),
        section(
            "canvasmakie", "PNG files on a server",
            prose(
                "The repository also holds CanvasMakie, a Makie backend that draws with the same code and writes PNG files. Its ",
                ext("https://github.com/GroupTherapyOrg/WasmMakie.jl/blob/main/CanvasMakie/CONFORMANCE.md", "test results"),
                " compare it with Makie's reference images.",
            ),
        ),
    )
    return PageWithTOC(sections, body)
end
