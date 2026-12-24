# Builds the same figures in live Makie and in WasmMakie and compares where every
# block ends up, plus the figure size after `resize_to_layout!`.
#   julia --project=<env with CairoMakie + WasmMakie> reftests/check_block_layout.jl
import CairoMakie, WasmMakie
const M, W = CairoMakie.Makie, WasmMakie

ax!(P, gp; kw...) = (a = P.Axis(gp; kw...); P.lines!(a, [1.0, 2.0, 3.0], [1.0, 5.0, 2.0]); a)
MIXED(P) = P === M ? M.GridLayoutBase.Mixed : W.Mixed
PROT(P) = P === M ? (x -> M.GridLayoutBase.Protrusion(x)) : W.Protrusion
# name => P -> figure; blocks are compared in creation order per type
CASES = [
    "title row" => P -> (f = P.Figure(size = (600, 400)); ax!(P, f[1, 1]); ax!(P, f[1, 2]);
        P.Label(f[0, :], "Super title"; fontsize = 20, font = :bold); f),
    "label beside axis" => P -> (f = P.Figure(size = (600, 400)); ax!(P, f[1, 1]);
        P.Label(f[1, 2], "side"; rotation = pi / 2); P.Label(f[2, 1], "below\ntwo"; halign = :left, padding = (3, 9, 5, 1)); f),
    "label shares axis column" => P -> (f = P.Figure(size = (600, 400)); ax!(P, f[1, 1]);
        P.Label(f[2, 1], "a wide label that tells its width"); ax!(P, f[1, 2]); f),
    "label tell off" => P -> (f = P.Figure(size = (600, 400)); ax!(P, f[1, 1]);
        P.Label(f[2, 1], "x"; tellwidth = false, tellheight = false, valign = :top, lineheight = 1.4); f),
    "colorbar" => P -> (f = P.Figure(size = (600, 400)); ax!(P, f[1, 1]); P.Colorbar(f[1, 2]; limits = (0, 10), label = "level"); f),
    "colorbar left" => P -> (f = P.Figure(size = (600, 400)); ax!(P, f[1, 2]); P.Colorbar(f[1, 1]; limits = (0, 1000), flipaxis = false, label = "l", size = 25); f),
    "colorbar horizontal" => P -> (f = P.Figure(size = (600, 400)); ax!(P, f[1, 1]); P.Colorbar(f[2, 1]; limits = (0, 10), vertical = false, flipaxis = false, label = "level"); f),
    "colorbar top" => P -> (f = P.Figure(size = (600, 400)); ax!(P, f[2, 1]); P.Colorbar(f[1, 1]; limits = (0, 10), vertical = false, ticklabelrotation = 0.6); f),
    "colorbar relative" => P -> (f = P.Figure(size = (600, 400)); ax!(P, f[1, 1]); P.Colorbar(f[1, 2]; limits = (1, 1000), scale = log10, height = P.Relative(0.5), valign = :top, minorticksvisible = true); f),
    "colorbar clips" => P -> (f = P.Figure(size = (600, 400)); ax!(P, f[1, 1]); P.Colorbar(f[1, 2]; lowclip = :red, highclip = :blue, ticks = [0, 0.25, 1], tickalign = 1, ticksize = 12); f),
    "colorbar spans" => P -> (f = P.Figure(size = (600, 400)); ax!(P, f[1, 1]); ax!(P, f[2, 1]); P.Colorbar(f[1:2, 2]); f),
    "boxes" => P -> (f = P.Figure(size = (600, 400)); P.Box(f[1, 1]; width = 80, halign = :left); P.Box(f[1, 2]); P.Box(f[2, 1:2]; height = 50, tellheight = false, valign = 0.2); f),
    "axis size" => P -> (f = P.Figure(size = (600, 400)); ax!(P, f[1, 1]; width = 200, height = 150); ax!(P, f[1, 2]; width = P.Relative(0.5), halign = :right); f),
    "gaps and sizes" => P -> (f = P.Figure(size = (700, 500)); foreach(i -> ax!(P, f[fldmod1(i, 3)...]), 1:9);
        (l = P === M ? f.layout : f; P.colgap!(l, 1, 5); P.rowgap!(l, 2, P.Relative(0.1)); P.colsize!(l, 2, P.Aspect(1, 1.5)); P.rowsize!(l, 3, P.Auto(2))); f),
    "fixed grid" => P -> (f = P.Figure(size = (900, 700)); ax!(P, f[1, 1]; width = 200, height = 150); ax!(P, f[2, 1]; width = 200, height = 100); P.Colorbar(f[1:2, 2]); f),
    "nested" => P -> (f = P.Figure(size = (700, 400)); ax!(P, f[1, 1]); g = f[1, 2] = P.GridLayout(); ax!(P, g[1, 1]; ylabel = "y"); P.Colorbar(g[1, 2]); P.Label(g[0, :], "inner"); f),
    "nested fixed" => P -> (f = P.Figure(size = (700, 400)); ax!(P, f[1, 1]); g = f[1, 2] = P.GridLayout(); P.Box(g[1, 1]; width = 60, height = 40); P.Label(g[2, 1], "caption"); f),
    "alignmode outside" => P -> (f = P.Figure(size = (600, 400)); ax!(P, f[1, 1]; ylabel = "y"); ax!(P, f[1, 2]; ylabel = "y", title = "t", alignmode = P.Outside(3, 5, 7, 9));
        P.Colorbar(f[1, 3]; label = "l", alignmode = P.Outside(4)); P.Label(f[2, 1], "x"; alignmode = P.Outside(6, 0, 8, 1)); f),
    "alignmode mixed" => P -> (f = P.Figure(size = (600, 400)); ax!(P, f[1, 1]; ylabel = "y", alignmode = MIXED(P)(left = 0)); ax!(P, f[2, 1]; ylabel = "y", width = 300, halign = :right, alignmode = MIXED(P)(bottom = 5, left = PROT(P)(80), top = 2)); f),
    "alignmode sizes" => P -> (f = P.Figure(size = (600, 400)); ax!(P, f[1, 1]; width = 200, height = P.Relative(0.6), alignmode = P.Outside(10), halign = :left); ax!(P, f[1, 2]; width = 150, tellwidth = false, alignmode = P.Outside(10)); f),
    "grid attributes" => P -> (f = P.Figure(size = (700, 500), figure_padding = (5, 10, 15, 20)); ax!(P, f[1, 1]); g = P.GridLayout(f[1, 2]; width = 150, halign = :left, alignmode = P.Outside(4)); ax!(P, g[1, 1]; ylabel = "y");
        h = P.GridLayout(f[2, 1:2]; height = 90, tellheight = false, valign = :top); ax!(P, h[1, 1]); P.Box(h[1, 2]; width = 30); f),
    "grids in grids" => P -> (f = P.Figure(size = (800, 600)); ax!(P, f[1, 1]); g = f[1, 2] = P.GridLayout(); ax!(P, g[1, 1]; xlabel = "x"); h = P.GridLayout(g[2, 1]); P.Label(h[1, 1:2], "deep"); ax!(P, h[2, 1]);
        k = h[2, 2] = P.GridLayout(alignmode = P.Outside(5)); ax!(P, k[1, 1]; ylabel = "deeper"); P.Colorbar(k[1, 2]); f),
    "word wrap" => P -> (f = P.Figure(size = (300, 400)); ax!(P, f[1, 1]); P.Label(f[2, 1], "a caption that is much too long to fit on a single line of this figure"; word_wrap = true, justification = :left); f),
]

function labelled(P, f)
    a = P.Axis(f[1, 1])
    P.lines!(a, [1.0, 2.0], [1.0, 2.0]; label = "a line"); P.scatter!(a, [1.0, 2.0], [2.0, 1.0]; label = "dots")
    P.lines!(a, [1.0, 2.0], [2.0, 2.0]; label = "a line"); P.barplot!(a, [1.0], [1.0]; label = "a longer label")
    return a
end
elems(P) = [P.LineElement(color = :red), P.MarkerElement(marker = :rect), P.PolyElement(color = :blue), [P.LineElement(), P.MarkerElement(marker = :circle)], P.LineElement()]
names_ = ["one", "two\nlines", "three", "number four", "5"]
fig1(P, build) = (f = P.Figure(size = (700, 500)); build(f); f)
append!(CASES, [
    "legend axis" => P -> fig1(P, f -> P.Legend(f[1, 2], labelled(P, f), "Title")),
    "legend merge" => P -> fig1(P, f -> P.Legend(f[1, 2], labelled(P, f); merge = true)),
    "legend unique" => P -> fig1(P, f -> P.Legend(f[1, 2], labelled(P, f); unique = true, framevisible = false)),
    "legend banks" => P -> fig1(P, f -> (labelled(P, f); P.Legend(f[1, 2], elems(P), names_, "T"; nbanks = 2, rowgap = 7, colgap = 30, patchlabelgap = 9))),
    "legend horizontal" => P -> fig1(P, f -> (labelled(P, f); P.Legend(f[2, 1], elems(P), names_, "T"; orientation = :horizontal, titleposition = :left))),
    "legend horizontal banks" => P -> fig1(P, f -> (labelled(P, f); P.Legend(f[2, 1], elems(P), names_, "T"; orientation = :horizontal, nbanks = 2, labelhalign = :center, tellwidth = true))),
    "legend groups" => P -> fig1(P, f -> (labelled(P, f); P.Legend(f[1, 2], [elems(P)[1:2], elems(P)[3:5]], [names_[1:2], names_[3:5]], ["First", "A much longer second title"]; titlehalign = :left, gridshalign = :right, margin = (1, 2, 3, 4), padding = (10, 5, 3, 20)))),
    "legend groups left" => P -> fig1(P, f -> (labelled(P, f); P.Legend(f[1, 2], [elems(P)[1:2], elems(P)[3:5]], [names_[1:2], names_[3:5]], ["First", "2nd"]; titleposition = :left, titlegap = 13, groupgap = 21, patchsize = (35, 12)))),
    "legend groups horizontal" => P -> fig1(P, f -> (labelled(P, f); P.Legend(f[2, 1], [elems(P)[1:2], elems(P)[3:5]], [names_[1:2], names_[3:5]], ["First", "2nd"]; orientation = :horizontal, titlevalign = :bottom))),
    "legend untitled group" => P -> fig1(P, f -> (labelled(P, f); P.Legend(f[1, 2], [elems(P)[1:2], elems(P)[3:5]], [names_[1:2], names_[3:5]], ["First", nothing]; valign = :top))),
    "axislegend" => P -> fig1(P, f -> P.axislegend(labelled(P, f))),
    "axislegend options" => P -> fig1(P, f -> P.axislegend(labelled(P, f), "T"; position = :lb, nbanks = 2, margin = (20, 0, 9, 0), merge = true)),
    "axislegend tuple" => P -> fig1(P, f -> P.axislegend(labelled(P, f), elems(P), names_; position = (0.2, :top))),
])

flip(r, h) = (r.origin[1], h - r.origin[2] - r.widths[2], r.widths[1], r.widths[2])
computed(b) = b.layoutobservables.computedbbox[]
"Legend box, titles, then patch and label of every entry."
function makie_legend(l, h)
    out = [flip(computed(l), h)]
    grids = [c.content for c in l.grid.content if c.content isa M.GridLayout]
    append!(out, [flip(computed(c.content), h) for c in l.grid.content if c.content isa M.Label])
    # Every entry adds patch, label and two shades to its grid.
    for g in grids, i in 1:4:length(g.content), j in 0:1
        push!(out, flip(computed(g.content[i + j].content), h))
    end
    return out
end
box4(r) = (r.x, r.y, r.w, r.h)
function wasm_legend(l, groups, rect)
    lay = W._legend_layout(l, groups, W._legend_frame(l, rect))
    return [box4(rect); box4.(lay.titles); vcat([[box4(p), box4(q)] for (p, q) in zip(lay.patches, lay.labels)]...)]
end
function wasm_legends(f)
    s = W._measure_grid(f)
    first_ = length(f.axes) + length(f.axes3) + length(f.polars) + length(f.widgets) + length(f.colorbars)
    rects = W._solve_blocks(s, W.Rect2(0.0, 0.0, f.width, f.height), f)
    out = [wasm_legend(l, l.groups, rects[first_ + i]) for (i, l) in enumerate(f.legends)]
    for (i, a) in enumerate(f.axes), l in a.legends
        g = W._axis_legend_groups(a, l)
        push!(out, wasm_legend(l, g, W._place(rects[i], W.BlockPlace(l.width, l.height, W._legend_autosize(l, g)..., l.halign, l.valign))))
    end
    return out
end

makie_box(b, h) = (r = b.layoutobservables.computedbbox[]; (r.origin[1], h - r.origin[2] - r.widths[2], r.widths[1], r.widths[2]))
function makie_boxes(f)
    h = M.widths(f.scene.viewport[])[2]
    M.update_state_before_display!(f)
    return Dict(k => [makie_box(b, h) for b in M.contents(f) if b isa T] for (k, T) in KINDS), h
end
const KINDS = [:axes => M.Axis, :colorbars => M.Colorbar, :labels => M.Label, :boxes => M.Box]
M.contents(f::M.Figure) = filter(b -> true, f.content)

function wasm_boxes(f)
    out = Dict(k => Tuple[] for (k, _) in KINDS)
    collect_boxes!(out, f, W._measure_grid(f), W.Rect2(0.0, 0.0, f.width, f.height))
    return out
end
function collect_boxes!(out, g, s, r)
    rects = W._solve_blocks(s, r, g)
    i = 0
    for k in (:axes, :axes3, :polars, :widgets, :colorbars, :legends, :labels, :boxes), _ in getfield(g, k)
        i += 1
        haskey(out, k) && push!(out[k], (rects[i].x, rects[i].y, rects[i].w, rects[i].h))
    end
    for (j, q) in enumerate(g.subgrids)
        collect_boxes!(out, q, s.subs[j], rects[i + j])
    end
end

function compare()
    bad = checked = 0
    for (name, build) in CASES
        fm, fw = build(M), build(W)
        m, w = makie_boxes(fm)[1], wasm_boxes(fw)
        for (k, _) in KINDS, (i, (a, b)) in enumerate(zip(m[k], w[k]))
            checked += 1
            all(isapprox.(a, b; atol = 0.05)) && continue
            bad += 1
            println("$name: $k $i\n   Makie $(round.(a; digits = 2))\n   ours  $(round.(b; digits = 2))")
        end
        for (k, _) in KINDS
            length(m[k]) == length(w[k]) || (bad += 1; println("$name: $k count $(length(m[k])) vs $(length(w[k]))"))
        end
        ml = [makie_legend(b, M.widths(fm.scene.viewport[])[2]) for b in fm.content if b isa M.Legend]
        wl = wasm_legends(fw)
        for (a, b) in zip(ml, wl)
            checked += length(a)
            length(a) == length(b) && all(all(isapprox.(p, q; atol = 1.01)) for (p, q) in zip(a, b)) && continue
            bad += 1
            println("$name: legend")
            foreach((p, q) -> println("   Makie $(round.(p; digits = 1))  ours $(round.(q; digits = 1))"), a, b)
        end
        length(ml) == length(wl) || (bad += 1; println("$name: $(length(ml)) legends vs $(length(wl))"))
        name in ("fixed grid", "axis size") || continue
        M.resize_to_layout!(fm); W.resize_to_layout!(fw)
        a, b = Float64.(Tuple(M.widths(fm.scene.viewport[]))), (fw.width, fw.height)
        all(isapprox.(a, b; atol = 1.0)) || (bad += 1; println("$name: resized $a vs $b"))
    end
    println(bad == 0 ? "OK" : "FAILED", ": $(length(CASES)) figures, $checked block positions, $bad differ")
    return bad
end
exit(compare() == 0 ? 0 : 1)
