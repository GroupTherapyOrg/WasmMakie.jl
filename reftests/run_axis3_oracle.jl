# Real CairoMakie 3D Axis3 Oracle Suite
#
# Renders every scene in Axis3Corpus through BOTH:
#   1. Real CairoMakie (px_per_unit = 1)
#   2. WasmMakie (RecordingCtx -> headless Chromium Canvas2D)
#
# Scores every pair with Makie's vendored tile scorer (RefScorer.compare_media),
# writes side-by-side comparison PNGs into `reftests/recorded/axis3_oracle/`,
# and writes `reftests/scores_axis3_oracle.tsv`.

using CairoMakie
import WasmMakie
import PNGFiles
using ColorTypes
using FixedPointNumbers

include(joinpath(@__DIR__, "scorer.jl"))
include(joinpath(@__DIR__, "harness.jl"))
include(joinpath(@__DIR__, "axis3_corpus.jl"))

CairoMakie.activate!(; type = "png", px_per_unit = 1)

out_dir = joinpath(@__DIR__, "recorded", "axis3_oracle")
mkpath(out_dir)

function _save_side_by_side(cairo_path::String, wasm_path::String, out_path::String)
    img_c = convert(Matrix{RGBA{N0f8}}, PNGFiles.load(cairo_path))
    img_w = convert(Matrix{RGBA{N0f8}}, PNGFiles.load(wasm_path))
    h = max(size(img_c, 1), size(img_w, 1))
    wc = size(img_c, 2)
    ww = size(img_w, 2)
    gap = 6
    sep_col = RGBA{N0f8}(0.82, 0.84, 0.88, 1.0)
    combined = fill(sep_col, h, wc + gap + ww)
    combined[1:size(img_c, 1), 1:wc] = img_c
    combined[1:size(img_w, 1), (wc + gap + 1):(wc + gap + ww)] = img_w
    PNGFiles.save(out_path, combined)
end

results = Tuple{String, Float64}[]

for scene in Axis3Corpus.CORPUS
    println("Rendering ", scene.name, " (", scene.width, "x", scene.height, ")...")

    # 1. Real CairoMakie oracle
    cfig = CairoMakie.Figure(size = (scene.width, scene.height))
    scene.build(CairoMakie, cfig)
    cpath = joinpath(out_dir, "cairo_" * scene.name * ".png")
    CairoMakie.save(cpath, cfig; px_per_unit = 1)

    # 2. WasmMakie Canvas2D
    wfig = WasmMakie.Figure(size = (scene.width, scene.height))
    scene.build(WasmMakie, wfig)
    rctx = WasmMakie.RecordingCtx()
    WasmMakie.render!(wfig, rctx)
    res = Harness.render_commands(
        WasmMakie.to_json(rctx);
        width = scene.width,
        height = scene.height,
    )
    res === nothing && error("Playwright/Chromium unavailable for Harness.render_commands")
    wpath = joinpath(out_dir, "wasm_" * scene.name * ".png")
    write(wpath, res.png)

    # 3. Side-by-side & score
    spath = joinpath(out_dir, "compare_" * scene.name * ".png")
    _save_side_by_side(cpath, wpath, spath)

    score = Float64(RefScorer.compare_media(wpath, cpath))
    push!(results, (scene.name, score))
    println("  -> ", rpad(scene.name, 34), " tile_score=", round(score, digits = 4))
end

open(joinpath(@__DIR__, "scores_axis3_oracle.tsv"), "w") do io
    println(io, "# score\tscene  (WasmMakie Axis3 vs real CairoMakie Axis3)")
    for (name, score) in sort(results; by = last, rev = true)
        println(io, round(score, digits = 4), '\t', name)
    end
end

println("\n=== AXIS3 CAIROMAKIE ORACLE SUMMARY ===")
for (name, score) in results
    println("  ", rpad(name, 34), " ", round(score, digits = 4))
end
println("Mean score: ", round(sum(last.(results)) / length(results), digits = 4))
println("Max score:  ", round(maximum(last.(results)), digits = 4))
