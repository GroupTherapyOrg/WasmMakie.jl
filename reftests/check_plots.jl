# Draws the same figure with CairoMakie and WasmMakie and compares the pixels.
#
#   julia --project=<env with CairoMakie and WasmMakie> reftests/check_plots.jl [filter] [part nparts]
#
# WasmMakie's canvas commands are replayed on a Cairo surface with Makie's fonts. A case
# passes when at most `LIMIT` of the pixels differ visibly. Images go to ENV["OUT"].

include("cairo_replay.jl")
import WasmMakie
const LIMIT = 0.0015
const LOOSE = Dict(
    # Makie sizes the end triangles before the layout is final, so its bar starts 1.6 px late.
    "contourf_colorbar_ends" => 0.004,
    # Same limits and triangles; faint edge smoothing adds up over 300 thin edges and dots.
    "triplot_all" => 0.002,
    # Outlines and font glyphs have slightly different edges.
    "latex_labels" => 0.003, "latex_text" => 0.009, "latex_blocks" => 0.002, "latex_mixed" => 0.002,
    # Our triangles have slightly smoother edges.
    "polar_surface" => 0.003,
    # CairoMakie leaves out cells that stick out of a 3D axis; ours are cut at its sides.
    "d3_volumeslices" => 0.13,
    "d3_clip" => 0.04,
    # CairoMakie draws thin lines where see-through triangles meet, and between turned pictures.
    "see_through" => 0.02, "image_turns" => 0.003, "colors_at_corners" => 0.003,
    # CairoMakie fades the edges of small pictures.
    "image_markers" => 0.06,
    # A hairline at the edge of a dark heatmap.
    "plot_changes_colors" => 0.002,
    # The comparison's own font drawing has no raised minus; the places are the same.
    "units_several" => 0.012,
    # Edges of triangles; Makie also draws lines behind a solid on top of it.
    "d3_shapes" => 0.003, "move_3d" => 0.003,
    "scene_solids" => 0.003, "scene_matcap" => 0.003, "scene_picture" => 0.003, "scene_inverted" => 0.003,
    "scene_picture_turned" => 0.004, "arrow_solids" => 0.003, "scene_faces" => 0.003,
    "scene_lights" => 0.003, "scene_lights_changed" => 0.003, "theme_lights" => 0.003,
    "latex_theme_3d" => 0.003,
    # A mesh with a color per corner has a smoothed edge.
    "mesh_faces" => 0.003,
    # Highlights in legends depend on the place in the figure in Makie; ours have none.
    "legend_solids" => 0.006,
    # CairoMakie draws patterns as small pictures, which blur on dense screens; ours are sharp
    # lines at the same places (in legends they start at the patch, not at the figure).
    "patterns" => 0.105, "pattern_kinds" => 0.115,
)
module M; using CairoMakie, Dates, Unitful; import LaTeXStrings; import CairoMakie.Makie.SpecApi as S; using CairoMakie.Makie: GeometryBasics; using CairoMakie.Makie: ImageElement, LinePattern, AggAny, AggMean, Resampler, set_ambient_light!, set_directional_light!; using .GeometryBasics: TriangleFace, QuadFace, Polygon, Cylinder, Cone; end
include("plot_setup.jl")

filter_ = length(ARGS) > 0 ? Regex(ARGS[1]) : r""
part, nparts = length(ARGS) > 2 ? parse.(Int, ARGS[2:3]) : (1, 1)
out = get(ENV, "OUT", "")
bad = String[]
ran = 0
for (k, (name, ex)) in enumerate(CASES)
    (mod1(k, nparts) == part && occursin(filter_, name)) || continue
    global ran += 1
    try
        a = MK.RGBf.(Base.invokelatest(CairoMakie.colorbuffer, figure(M, ex); px_per_unit = 2))
        fig = figure(W, ex)
        r = WasmMakie.RecordingCtx()
        r.dpr = 2.0 # images are drawn for the screen density
        Base.invokelatest(WasmMakie.render!, fig, r)
        b = replay(r.commands, fig.width, fig.height)
        share, d = image_difference(a, b)
        ok = share <= get(LOOSE, name, LIMIT)
        ok || push!(bad, name)
        println(rpad(name, 22), ok ? "ok    " : "DIFFERS ", round(100 * share, digits = 3), "%")
        if !isempty(out)
            mkpath(out)
            gap = fill(MK.RGBf(1, 0, 1), size(a, 1), 6)
            diff = d === nothing ? b : [MK.RGBf(1 - e, 1 - e, 1 - e) for e in d]
            size(a) == size(b) && MK.FileIO.save(joinpath(out, "$name.png"), hcat(a, gap, b, gap, diff))
        end
    catch e
        push!(bad, name)
        println(rpad(name, 22), "ERROR ", first(sprint(showerror, e), 300))
    end
end
println(isempty(bad) ? "OK" : "FAILED", ": $ran figures, $(length(bad)) differ: ", join(bad, " "))
exit(isempty(bad) ? 0 : 1)
