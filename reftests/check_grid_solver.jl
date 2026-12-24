# Solves random grids with live GridLayoutBase and with WasmMakie's port, then
# compares every content box and the size and protrusions the grid reports.
#   julia --project=<env with CairoMakie + WasmMakie> reftests/check_grid_solver.jl [count]
import CairoMakie, WasmMakie, Random
const W = WasmMakie
const G = CairoMakie.Makie.GridLayoutBase
const Obs = CairoMakie.Makie.Observables.Observable

mutable struct Content
    layoutobservables::G.LayoutObservables
end
G.layoutobservables(c::Content) = c.layoutobservables
function Content(w, h, tw, th, ha, va, prot)
    o(T, x) = Obs{T}(x)
    lo = G.LayoutObservables(
        o(Any, w), o(Any, h), o(Any, tw), o(Any, th), o(Any, ha), o(Any, va),
        Obs{G.AlignMode}(G.Inside()); protrusions = Obs(G.RectSides{Float32}(prot...)),
    )
    return Content(lo)
end

function random_case(rng)
    nr, nc = rand(rng, 1:4), rand(rng, 1:4)
    px() = Float64(rand(rng, 10:60))
    size(cross) = (k = rand(rng, 1:10);
        k <= 5 ? (:auto, 1.0) : k == 6 ? (:auto, 2.5) : k == 7 ? (:fixed, px()) :
        k == 8 ? (:relative, 0.2) : k == 9 ? (:greedy, 1.5) : (:aspect, 0.8, rand(rng, 1:cross)))
    rows = [size(nc) for _ in 1:nr]
    # Aspect sizes in both directions can be unsolvable, so only one gets them.
    any(s -> s[1] === :aspect, rows) || return nr, nc, rows, [size(nr) for _ in 1:nc], px
    return nr, nc, rows, [(s = size(nr); s[1] === :aspect ? (:auto, 1.0) : s) for _ in 1:nc], px
end
gsize(s) = s[1] === :auto ? G.Auto(true, s[2]) : s[1] === :greedy ? G.Auto(false, s[2]) :
    s[1] === :fixed ? G.Fixed(s[2]) : s[1] === :relative ? G.Relative(s[2]) : G.Aspect(s[3], s[2])
wsize(s) = s[1] === :auto ? W.SizeSpec(W.SIZE_AUTO, s[2]) :
    s[1] === :greedy ? W.SizeSpec(W.SIZE_AUTO, s[2], 1) :
    s[1] === :fixed ? W.fixed_size(s[2]) : s[1] === :relative ? W.relative_size(s[2]) :
    W.SizeSpec(W.SIZE_ASPECT, s[2], s[3])

function run(count)
    rng = Random.MersenneTwister(1)
    bad = boxes = determined = skipped = 0
    for case in 1:count
        nr, nc, rows, cols, px = random_case(rng)
        outside = rand(rng, Bool)
        pad = (px(), px(), px(), px()) ./ 4
        ha, va = rand(rng, (0.0, 0.3, 0.5, 1.0)), rand(rng, (0.0, 0.5, 0.8, 1.0))
        gap() = rand(rng) < 0.85 ? (:fixed, px() / 3) : (:relative, 0.05)
        rgap, cgap = [gap() for _ in 2:nr], [gap() for _ in 2:nc]
        gl = G.GridLayout(
            nr, nc; bbox = G.BBox(20, 820, 30, 630), halign = ha, valign = va,
            alignmode = outside ? G.Outside(pad...) : G.Inside(), rowsizes = G.ContentSize[gsize.(rows)...],
            colsizes = G.ContentSize[gsize.(cols)...], addedrowgaps = G.GapSize[gsize.(rgap)...],
            addedcolgaps = G.GapSize[gsize.(cgap)...],
        )
        items, contents, aligns = W.GridItem[], Content[], []
        for _ in 1:rand(rng, 1:(nr * nc + 1))
            r1, c1 = rand(rng, 1:nr), rand(rng, 1:nc)
            r2, c2 = rand(rng) < 0.8 ? r1 : rand(rng, r1:nr), rand(rng) < 0.8 ? c1 : rand(rng, c1:nc)
            w, h = rand(rng, (nothing, px())), rand(rng, (nothing, px()))
            tw, th = rand(rng, Bool), rand(rng, Bool)
            a = (rand(rng, (0.0, 0.5, 1.0)), rand(rng, (0.0, 0.25, 1.0)))
            l, r, b, t = px(), px(), px(), px()
            content = Content(w, h, tw, th, a..., (l, r, b, t))
            try
                gl[r1:r2, c1:c2] = content
            catch e # upstream can't size relative gaps once every track is known
                occursin("relative gaps", sprint(showerror, e)) || rethrow()
                skipped += 1
                @goto next_case
            end
            push!(contents, content)
            n(x, tell) = x === nothing || !tell ? NaN : x
            push!(items, W.GridItem(r1, r2, c1, c2, W.Protrusions(l, r, t, b), n(w, tw), n(h, th)))
            push!(aligns, (something(w, NaN), something(h, NaN), a...))
        end
        spec = W.GridSpec(nr, nc, wsize.(rows), wsize.(cols), wsize.(rgap), wsize.(cgap), outside, pad, ha, va)
        tracks = W.solve_tracks(spec, items, W.Rect2(20.0, -630.0, 800.0, 600.0)) # y mirrored
        for (c, it, a) in zip(contents, items, aligns)
            boxes += 1
            bb = c.layoutobservables.computedbbox[]
            m = (bb.origin[1], -bb.origin[2] - bb.widths[2], bb.widths[1], bb.widths[2])
            q = W._align_in_cell(W._item_cell(tracks, it), a...)
            all(isapprox.(m, (q.x, q.y, q.w, q.h); atol = 0.01)) && continue
            bad += 1
            bad <= 5 && println("case $case: Makie $m\n        ours  $((q.x, q.y, q.w, q.h))\n        rows $rows cols $cols outside $outside")
        end
        relative = any(g -> g[1] === :relative, [rgap; cgap]) # upstream throws on these
        relative && continue
        for (cw, dir) in ((true, G.Col()), (false, G.Row()))
            m, q = G.determinedirsize(gl, dir), W._grid_reported_size(spec, items, cw)
            m === nothing || (determined += 1)
            (m === nothing ? isnan(q) : isapprox(m, q; atol = 0.01)) || (bad += 1; println("case $case: reported size $m vs $q"))
        end
        p = W._grid_protrusions(spec, items)
        mp = [G.protrusion(gl, s) for s in (G.Left(), G.Right(), G.Top(), G.Bottom())]
        all(isapprox.(mp, (p.l, p.r, p.t, p.b); atol = 0.01)) || (bad += 1; println("case $case: protrusions $mp vs $p"))
        @label next_case
    end
    println(bad == 0 ? "OK" : "FAILED", ": $count random grids, $boxes boxes, $determined determined grid sizes, $skipped grids Makie rejects, $bad mismatches")
    return bad
end
exit(run(isempty(ARGS) ? 400 : parse(Int, ARGS[1])) == 0 ? 0 : 1)
