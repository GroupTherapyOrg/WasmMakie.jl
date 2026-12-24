module WasmMakieTherapyExt

import Therapy
import WasmMakie

const _SSR_ASSETS_LOCK = ReentrantLock()
const _RENDERED_SSR_CTXS = WeakKeyDict{Therapy.SSRContext, Bool}()

function _needs_shared_assets!(ctx::Therapy.SSRContext)::Bool
    lock(_SSR_ASSETS_LOCK) do
        if haskey(_RENDERED_SSR_CTXS, ctx)
            return false
        end
        _RENDERED_SSR_CTXS[ctx] = true
        return true
    end
end

"""
Auto-register WasmMakie as Therapy.jl's Canvas2D WasmGC provider whenever both
packages are loaded in the same Julia session (in either load order).

Users can still call `Therapy.register_canvas_provider!(...)` explicitly to
override the active provider.
"""
function __init__()
    if Therapy.active_canvas_provider() === nothing
        Therapy.register_canvas_provider!(
            name = "WasmMakie",
            import_specs = WasmMakie.import_specs,
            js_glue = WasmMakie.live_js_glue,
        )
    end
end

"""
Render a `WasmMakie.Figure` directly inside any Therapy.jl VNode tree (e.g.
`Div(:class => "card", fig)`).

Uses responsive HiDPI Canvas2D rendering and automatically deduplicates both
the JS runtime/specs and the bundled Makie fonts across multiple figures within
the same SSR pass.
"""
function Therapy.render_html!(io::IO, fig::WasmMakie.Figure, ctx::Therapy.SSRContext)
    first = _needs_shared_assets!(ctx)
    print(
        io,
        WasmMakie.html_snippet(fig; fonts = first || :extra, runtime = first, hidpi = true),
    )
    return nothing
end

"""
Render a non-mutating `WasmMakie.FigureAxisPlot` (e.g. `lines(xs, ys)` or
`wireframe(xs, ys, zs)`) directly inside any Therapy.jl VNode tree.
"""
function Therapy.render_html!(
    io::IO,
    fap::WasmMakie.FigureAxisPlot,
    ctx::Therapy.SSRContext,
)
    return Therapy.render_html!(io, fap.figure, ctx)
end

end # module WasmMakieTherapyExt
