module WasmMakiePlutoExt

import AbstractPlutoDingetjes
import WasmMakie

const _CELL_RENDER_LOCK = ReentrantLock()
const _CELL_RENDER_COUNTS = WeakKeyDict{Any, Int}()

_root_io(io::IOContext) = _root_io(io.io)
_root_io(io::IO) = io

function _next_pluto_script_id(io::IO)::String
    idx = try
        root = _root_io(io)
        lock(_CELL_RENDER_LOCK) do
            n = get(_CELL_RENDER_COUNTS, root, 0) + 1
            _CELL_RENDER_COUNTS[root] = n
            n
        end
    catch
        1
    end
    cell_id = get(io, :pluto_cell_id, nothing)
    if cell_id !== nothing
        raw = replace(string(cell_id), r"[^A-Za-z0-9_-]" => "")
        prefix = isempty(raw) ? "" : first(raw, 8) * "-"
        return "wasmmakie-pluto-$(prefix)$(idx)"
    end
    return "wasmmakie-pluto-$(idx)"
end

"""
First-class Pluto.jl HTML display hook registered via
`WasmMakie.register_html_show_hook!`:

- Deduplicates the ~1.9 MB Makie font atlas across cells and reactive `@bind`
  slider ticks via `AbstractPlutoDingetjes.Display.published_to_js` using a
  singleton object identity (transferred once per session; preserved on reload,
  Pluto Static HTML export, and Snapshot.jl export).
- Reuses the existing `<div class="wasmmakie-figure"><canvas>` DOM element in
  place via Pluto's `this` + stable `<script id="...">` protocol, drawing
  synchronously once fonts are cached for zero-flicker `@bind` updates.
- Preserves the exact `replayCommands([...], __canvas, canvas2d_imports, ...)`
  call shape required by Snapshot.jl's differential oracle.
"""
function _pluto_show_html(io::IO, fig::WasmMakie.Figure)::Bool
    has_pub = AbstractPlutoDingetjes.is_supported_by_display(
        io,
        AbstractPlutoDingetjes.Display.published_to_js,
    )
    in_pluto = has_pub || AbstractPlutoDingetjes.is_inside_pluto(io)
    in_pluto || return false

    r = WasmMakie.RecordingCtx(; canvas_w = fig.width, canvas_h = fig.height)
    WasmMakie.render!(fig, r)
    w = Int64(round(fig.width))
    h = Int64(round(fig.height))
    stream = WasmMakie._safe_script_json(WasmMakie.to_json(r))
    serif = WasmMakie._serif_faces(r.commands)
    script_id = _next_pluto_script_id(io)

    faces_expr = if has_pub
        repr(
            MIME"text/javascript"(),
            AbstractPlutoDingetjes.Display.published_to_js(WasmMakie._font_faces_data(; serif = serif));
            context = io,
        )
    else
        WasmMakie.font_faces_json(; serif = serif)
    end

    print(
        io,
        """
        <script id="$(script_id)">
        $(WasmMakie.js_glue())
        $(WasmMakie.replay_js())
        let __root = (this && this.classList && this.classList.contains("wasmmakie-figure")) ? this : null;
        let __canvas = __root ? __root.querySelector("canvas") : null;
        if (!__canvas) {
          __root = document.createElement("div");
          __root.className = "wasmmakie-figure";
          __canvas = document.createElement("canvas");
          __root.appendChild(__canvas);
        }
        const __faces = (function () {
          try { return $(faces_expr) || []; } catch (e) { return []; }
        })();
        var __draw = function () {
          const __ctx = __canvas.getContext("2d");
          if (__ctx) { __ctx.setTransform(1, 0, 0, 1, 0, 0); __ctx.clearRect(0, 0, __canvas.width, __canvas.height); }
          canvas2d_setup_hidpi(__canvas, $(w), $(h));
          replayCommands($(stream), __canvas, canvas2d_imports, $(WasmMakie.js_specs()));
          __canvas.dataset.wasmmakieDone = "1";
        };
        if (!canvas2d_fonts_ready(__faces)) {
          try { await canvas2d_load_fonts(__faces); } catch (e) {}
        }
        __draw();
        return __root;
        </script>
        """,
    )
    return true
end

function __init__()
    WasmMakie.register_html_show_hook!(_pluto_show_html)
    return nothing
end

end # module WasmMakiePlutoExt
