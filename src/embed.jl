# The embedding contract (E-001) — everything a host needs to show WasmMakie
# figures, with NO host-specific code in this package (P1):
#
#   import_specs()        — the canvas2d wasm import surface   (ops.jl)
#   js_glue()             — the canonical JS import factory + font loader
#   js_specs()            — op signature table for the replayer
#   font_faces_json()     — self-contained FontFace payload     (fonts.jl)
#   replay_js()           — the command-stream replayer source
#   html_snippet(fig)     — SELF-CONTAINED static fragment: canvas + glue +
#                           fonts + recorded command stream + replay
#   wasm_html_snippet(bytes, export) — the same fragment around a
#                           HOST-COMPILED wasm module (stateless-recompute
#                           islands; WasmMakie does not compile — hosts own
#                           WasmTarget)
#   Base.show(text/html)  — Figures display inline anywhere HTML MIME works
#
# The acid test (README + suite): one plain HTML file, no framework, shows
# the plot in a browser.

const _EMBED_COUNTER = Ref(0)
const _REPLAY_JS_LOCK = ReentrantLock()
const _REPLAY_JS_CACHE = Ref{Union{Nothing, String}}(nothing)
const _HTML_SHOW_HOOKS_LOCK = ReentrantLock()
const _HTML_SHOW_HOOKS = Function[]

"""
    register_html_show_hook!(f::Function)

Register a host display hook `(io::IO, fig::Figure) -> Bool` consulted by
`Base.show(io, MIME"text/html"(), fig)` before falling back to `html_snippet`.
Hooks return `true` when they have handled `io` and `false` otherwise.
"""
function register_html_show_hook!(f::Function)
    lock(_HTML_SHOW_HOOKS_LOCK) do
        f in _HTML_SHOW_HOOKS || push!(_HTML_SHOW_HOOKS, f)
    end
    return nothing
end

# Escape `</` inside inline `<script>` JSON payloads so plot text containing
# `</script>` cannot prematurely close the script tag (valid RFC 8259 JSON).
_safe_script_json(s::AbstractString) = replace(String(s), "</" => "<\\/")

"The bundled command-stream replayer (assets/replay.js) source."
function replay_js()
    cached = _REPLAY_JS_CACHE[]
    cached !== nothing && return cached
    return lock(_REPLAY_JS_LOCK) do
        cached2 = _REPLAY_JS_CACHE[]
        cached2 !== nothing && return cached2
        out = read(joinpath(dirname(@__DIR__), "assets", "replay.js"), String)
        _REPLAY_JS_CACHE[] = out
        return out
    end
end

function _next_embed_id()
    _EMBED_COUNTER[] += 1
    return "wasmmakie-$(_EMBED_COUNTER[])"
end

function _figure_fonts(r::RecordingCtx, fonts::Union{Bool, Symbol}, full_fonts::Bool, font_urls)::String
    fonts isa Symbol && fonts !== :extra && error("html_snippet: `fonts` is true, false or :extra")
    fonts === false && return "[]"
    return font_faces_json(;
        full_fonts = full_fonts, font_urls = font_urls, serif = _serif_faces(r.commands), default = fonts === true,
    )
end

"""
    html_snippet(fig::Figure; id = <auto>, fonts = true, runtime = true, hidpi = true, full_fonts = false, font_urls = nothing) -> String

A self-contained HTML fragment displaying the figure: canvas element,
generated glue, bundled fonts (or custom `font_urls`), the recorded command
stream, and the replayer. Set `fonts = false` and `runtime = false` on
subsequent snippets within the same page to deduplicate shared helpers and
font payloads across multiple figures. Figures with `theme_latexfonts()` also
bring the faces of that font that they use; `fonts = :extra` brings only those,
for a page that already has the default fonts.
"""
function html_snippet(
    fig::Figure;
    id::AbstractString = _next_embed_id(),
    fonts::Union{Bool, Symbol} = true,
    runtime::Bool = true,
    hidpi::Bool = true,
    full_fonts::Bool = false,
    font_urls = nothing,
)
    r = RecordingCtx(; canvas_w = fig.width, canvas_h = fig.height)
    render!(fig, r)
    w = Int64(round(fig.width))
    h = Int64(round(fig.height))
    faces = _figure_fonts(r, fonts, full_fonts, font_urls)
    hidpi_setup = hidpi ? "canvas2d_setup_hidpi(__canvas, $(w), $(h));\n      " : ""
    stream = _safe_script_json(to_json(r))
    rt_block = runtime ? """
    if (!globalThis.canvas2d_imports) {
      (function (g) {
    $(js_glue())
      g.canvas2d_imports = canvas2d_imports;
      g.canvas2d_setup_hidpi = canvas2d_setup_hidpi;
      g.canvas2d_create_back_buffer = canvas2d_create_back_buffer;
      g.canvas2d_present_frame = canvas2d_present_frame;
      g.canvas2d_frame_presenter = canvas2d_frame_presenter;
      g.canvas2d_fonts_ready = canvas2d_fonts_ready;
      g.canvas2d_load_fonts = canvas2d_load_fonts;
      })(globalThis);
    }
    if (!globalThis.replayCommands) {
    $(replay_js())
    }
    if (!globalThis.__wasmmakieSpecs) {
      globalThis.__wasmmakieSpecs = $(js_specs());
    }
    """ : ""
    return """
    <div class="wasmmakie-figure">
    <canvas id="$(id)" width="$(w)" height="$(h)"></canvas>
    <script data-therapy-rerun="blocking">
    (function () {
    $(rt_block)const __prev = document.currentScript && document.currentScript.previousElementSibling;
    const __canvas = (__prev && __prev.tagName === "CANVAS") ? __prev : document.getElementById("$(id)");
    if (!__canvas) return;
    const __faces = $(faces);
    var __draw = function () {
      $(hidpi_setup)replayCommands($(stream), __canvas, canvas2d_imports, globalThis.__wasmmakieSpecs);
      __canvas.dataset.wasmmakieDone = "1";   // hosts/tests can await this
    };
    // draw synchronously once fonts are ready; otherwise await without blocking
    if (canvas2d_fonts_ready(__faces)) { __draw(); }
    else { try { canvas2d_load_fonts(__faces).then(__draw, __draw); } catch (e) { __draw(); } }
    })();
    </script>
    </div>
    """
end

"""
    wasm_html_snippet(wasm_bytes, export_name; width, height, id, fonts, hidpi, full_fonts, serif, font_urls) -> String

The same self-contained fragment around a HOST-COMPILED wasm module: the
canvas, glue, fonts, the module (base64), instantiation against the
`canvas2d` imports, and one call of `export_name` (the stateless-recompute
entry). Hosts that re-render on state changes keep the instance and call the
export again. Set `serif = true` when the module draws with `theme_latexfonts()`.
"""
function wasm_html_snippet(
    wasm_bytes::Vector{UInt8},
    export_name::AbstractString;
    width::Integer,
    height::Integer,
    id::AbstractString = _next_embed_id(),
    fonts::Bool = true,
    hidpi::Bool = true,
    full_fonts::Bool = false,
    serif::Bool = false,
    font_urls = nothing,
)
    b64 = _base64encode(wasm_bytes)
    faces = fonts ? font_faces_json(; full_fonts = full_fonts, serif = serif, font_urls = font_urls) : "[]"
    w = Int(width)
    h = Int(height)
    hidpi_setup = hidpi ? "canvas2d_setup_hidpi(__canvas, $(w), $(h));\n      " : ""
    return """
    <div class="wasmmakie-figure">
    <canvas id="$(id)" width="$(w)" height="$(h)"></canvas>
    <script data-therapy-rerun="blocking">
    (function () {
    $(js_glue())
    const __prev = document.currentScript && document.currentScript.previousElementSibling;
    const __canvas = (__prev && __prev.tagName === "CANVAS") ? __prev : document.getElementById("$(id)");
    if (!__canvas) return;
    const __bytes = Uint8Array.from(atob("$(b64)"), function (c) { return c.charCodeAt(0); });
    const __faces = $(faces);
    var __fonts = canvas2d_fonts_ready(__faces) ? Promise.resolve() : (function () {
      try { return canvas2d_load_fonts(__faces).catch(function () {}); }
      catch (e) { return Promise.resolve(); }
    })();
    __fonts.then(function () {
      $(hidpi_setup)var __dart = {
        stackTraceGetCurrent: function () { return new Error().stack || ""; },
        stackTraceToString: function (t) { return String(t); },
        print: function (s) { console.log(s); },
        stringFromAsciiBytes: function () { return ""; },
        stringFromCharCodeArray: function () { return ""; },
      };
      return WebAssembly.instantiate(__bytes, {
        canvas2d: canvas2d_imports(__canvas),
        dart: __dart,
        Math: { pow: Math.pow },
        io: new Proxy({}, { get: function () { return function () {}; } }),
      }, { builtins: ["js-string"] });
    }).then(function (mod) {
      __canvas.wasmmakie = mod.instance;
      mod.instance.exports["$(export_name)"]();
      __canvas.dataset.wasmmakieDone = "1";   // hosts/tests can await this
    });
    })();
    </script>
    </div>
    """
end

"""
    compile_figure(
        f,
        argtypes = ();
        optimize = true,
        opt_level = :Os,
        exception_mode = :values,
        world = Base.get_world_counter(),
    ) -> Vector{UInt8}

Compile a WasmMakie drawing function `f` to a WasmGC module via
`WasmTarget.compile`. The compiled module imports Canvas2D operations from
`"canvas2d"` (provided by `js_glue()`'s `canvas2d_imports(canvas)`).
`opt_level` and `exception_mode` are forwarded to `WasmTarget.Config` on
WasmTarget >= 0.8 (and `opt_level` to `WasmTarget.compile` on 0.7).
"""
function compile_figure(
    @nospecialize(f),
    argtypes::Tuple = ();
    optimize::Bool = true,
    opt_level::Symbol = :Os,
    exception_mode::Symbol = :values,
    world::UInt = Base.get_world_counter(),
)::Vector{UInt8}
    if isdefined(WasmTarget, :Config)
        cfg = WasmTarget.Config(;
            optimize = optimize,
            opt_level = opt_level,
            exception_mode = exception_mode,
            world = world,
            host_modules = ["canvas2d"],
            ir_cache = true,
        )
        return WasmTarget.compile(WasmTarget.Entry(f, argtypes); config = cfg)
    end
    return WasmTarget.compile(
        f,
        argtypes;
        optimize = optimize,
        opt_level = opt_level,
        world = world,
        host_modules = ["canvas2d"],
    )
end

"""
    activate!(; kwargs...)

No-op backend activation for drop-in compatibility with `CairoMakie.activate!()`.
"""
activate!(; kwargs...) = nothing

"""
    save(path::AbstractString, fig::Figure; fonts = true, hidpi = true, full_fonts = false, font_urls = nothing) -> String

Save a `Figure` to disk:
- `.html` / `.htm`: writes a standalone HTML document embedding `html_snippet(fig)`.
- `.json`: writes the recorded Canvas2D JSON command stream.
- `.png`: renders via Playwright/Chromium if available.
"""
function save(
    path::AbstractString,
    fig::Figure;
    fonts::Bool = true,
    hidpi::Bool = true,
    full_fonts::Bool = false,
    font_urls = nothing,
)
    lower = lowercase(path)
    if endswith(lower, ".html") || endswith(lower, ".htm")
        html = """<!doctype html>
<html><head><meta charset="utf-8"><title>WasmMakie Figure</title></head>
<body style="margin:0;padding:16px;background:#fff;">
$(html_snippet(fig; fonts = fonts, hidpi = hidpi, full_fonts = full_fonts, font_urls = font_urls))
</body></html>
"""
        write(path, html)
        return String(path)
    elseif endswith(lower, ".json")
        r = RecordingCtx(; canvas_w = fig.width, canvas_h = fig.height)
        render!(fig, r)
        write(path, to_json(r))
        return String(path)
    elseif endswith(lower, ".png")
        render_script = joinpath(dirname(@__DIR__), "assets", "render_page.mjs")
        isfile(render_script) || error("WasmMakie.save(.png): render_page.mjs not found")
        r = RecordingCtx(; canvas_w = fig.width, canvas_h = fig.height)
        render!(fig, r)
        w = Int64(round(fig.width))
        h = Int64(round(fig.height))
        faces = _figure_fonts(r, fonts, full_fonts, font_urls)
        hidpi_setup = hidpi ? "canvas2d_setup_hidpi(__canvas, $(w), $(h), 2);\n      " : ""
        stream = _safe_script_json(to_json(r))
        out_path = abspath(String(path))
        mkpath(dirname(out_path))
        mktempdir() do dir
            page_path = joinpath(dir, "render.html")
            page_html = """<!doctype html>
<html><head><meta charset="utf-8"></head>
<body style="margin:0;padding:0;background:#fff;">
<canvas id="c" width="$(w)" height="$(h)"></canvas>
<script>
window.onerror = function (msg) { window.__error = String(msg); };
(function () {
$(js_glue())
$(replay_js())
const __canvas = document.getElementById("c");
var __draw = function () {
  try {
    $(hidpi_setup)replayCommands($(stream), __canvas, canvas2d_imports, $(js_specs()));
    window.__done = true;
  } catch (e) {
    window.__error = String(e && e.stack ? e.stack : e);
  }
};
try { canvas2d_load_fonts($(faces)).then(__draw, __draw); } catch (e) { __draw(); }
})();
</script>
</body></html>
"""
            write(page_path, page_html)
            run(`node $render_script $page_path $out_path`)
        end
        return String(path)
    else
        error(
            "WasmMakie.save: unsupported extension for $(path) (supported: .html, .json, .png)",
        )
    end
end

"Figures display inline wherever the HTML MIME is honored (notebooks, docs)."
function Base.show(io::IO, ::MIME"text/html", fig::Figure)
    hooks = lock(_HTML_SHOW_HOOKS_LOCK) do
        copy(_HTML_SHOW_HOOKS)
    end
    for hook in hooks
        hook(io, fig) === true && return nothing
    end
    print(io, html_snippet(fig; hidpi = true))
    return nothing
end
Base.show(io::IO, m::MIME"text/html", fap::FigureAxisPlot) = show(io, m, fap.figure)
html_snippet(fap::FigureAxisPlot; kwargs...) = html_snippet(fap.figure; kwargs...)
save(path::AbstractString, fap::FigureAxisPlot; kwargs...) = save(
    path,
    fap.figure;
    kwargs...,
)
