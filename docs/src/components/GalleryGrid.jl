# GalleryGrid.jl: Renders the full 2D recipe gallery at build time via
# WasmMakie.html_snippet (Canvas2D command stream + bundled replayer, no PNGs).

import WasmMakie as WM
using Therapy: RawHtml

include(normpath(joinpath(@__DIR__, "..", "..", "..", "reftests", "core_corpus.jl")))

const GALLERY_W = 400.0
const GALLERY_H = 300.0

function _clean_scene_title(raw::AbstractString)::String
    s = replace(raw, r"^(core|recipes|axis|legend|colorbar|layout): " => "")
    s = replace(s, "wave-1 annotations" => "reference lines, spans & segments")
    s = replace(s, "axislegend rt" => "axislegend (top-right)")
    s = replace(s, "stairs pre" => "stairs (step plot)")
    s = replace(s, "2x2 grid" => "2×2 subplot grid")
    return uppercasefirst(s)
end

function GalleryGrid()
    first_snippet = true
    cells = map(CoreCorpus.CORPUS) do scene
        fig = WM.Figure(size = (GALLERY_W, GALLERY_H))
        scene.build_core(fig)
        snippet = WM.html_snippet(fig; fonts = first_snippet, hidpi = true)
        first_snippet = false
        title = _clean_scene_title(scene.name)
        Div(
            :class => "wm-stage flex flex-col",
            Div(
                :class =>
                    "px-3.5 py-2 border-b border-[var(--hairline)] bg-[var(--surface-2)]/60 flex items-center justify-between gap-2",
                Span(
                    :class => "text-xs font-mono font-medium text-[var(--text)] truncate",
                    title,
                ),
            ),
            Div(:class => "p-1.5 bg-white", RawHtml(snippet)),
        )
    end
    return Div(:class => "grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-5", cells...)
end
