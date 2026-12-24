# Grid solver — port of GridLayoutBase (src/gridlayout.jl: compute_rowcols,
# compute_col_row_sizes, determinedirsize; src/layoutobservables.jl:
# update_computedbbox!). License: MIT (see VENDORED.md).
#
# Upstream wires content to its grid with Observables. Here a grid is a
# `GridSpec` plus one `GridItem` per block; the figure, nested grids and the
# inside of a legend all go through the same functions. y points down.

# Where an item sits: in its cells, or beside them in the space of the decorations.
const SIDE_NONE = Int64(0)
const SIDE_LEFT = Int64(1)
const SIDE_RIGHT = Int64(2)
const SIDE_TOP = Int64(3)
const SIDE_BOTTOM = Int64(4)
const SIDE_TOPLEFT = Int64(5)
const SIDE_TOPRIGHT = Int64(6)
const SIDE_BOTTOMRIGHT = Int64(7)
const SIDE_BOTTOMLEFT = Int64(8)
const SIDE_FREE = Int64(9) # anywhere in the figure, outside of the grid
_at_left(s::Int64) = s == SIDE_LEFT || s == SIDE_TOPLEFT || s == SIDE_BOTTOMLEFT
_at_right(s::Int64) = s == SIDE_RIGHT || s == SIDE_TOPRIGHT || s == SIDE_BOTTOMRIGHT
_at_top(s::Int64) = s == SIDE_TOP || s == SIDE_TOPLEFT || s == SIDE_TOPRIGHT
_at_bottom(s::Int64) = s == SIDE_BOTTOM || s == SIDE_BOTTOMLEFT || s == SIDE_BOTTOMRIGHT

"What a block reports to its grid: tracks it spans, protrusions, size (NaN = unknown)."
struct GridItem
    r1::Int64
    r2::Int64
    c1::Int64
    c2::Int64
    prot::Protrusions
    width::Float64
    height::Float64
    side::Int64
end
GridItem(r1, r2, c1, c2, prot::Protrusions, width::Float64, height::Float64) =
    GridItem(r1, r2, c1, c2, prot, width, height, SIDE_NONE)
"An item beside its cells asks for room there: its own size counts as a protrusion."
function _beside(it::GridItem, side::Int64)::GridItem
    side == SIDE_NONE && return it
    w = isnan(it.width) ? 0.0 : it.width
    h = isnan(it.height) ? 0.0 : it.height
    p = Protrusions(
        _at_left(side) ? w : 0.0, _at_right(side) ? w : 0.0, _at_top(side) ? h : 0.0,
        _at_bottom(side) ? h : 0.0,
    )
    return GridItem(it.r1, it.r2, it.c1, it.c2, p, NaN, NaN, side)
end

struct GridSpec
    nrows::Int64
    ncols::Int64
    rowsizes::Vector{SizeSpec}
    colsizes::Vector{SizeSpec}
    rowgaps::Vector{SizeSpec} # nrows - 1 entries, fixed or relative
    colgaps::Vector{SizeSpec}
    align::AlignMode
    halign::Float64
    valign::Float64
end
GridSpec(
    nrows, ncols, rowsizes, colsizes, rowgaps, colgaps, outside::Bool, padding::NTuple{4, Float64},
    halign, valign,
) = GridSpec(
    nrows, ncols, rowsizes, colsizes, rowgaps, colgaps, outside ? Outside(padding...) : Inside(),
    halign, valign,
)

"Room for the outermost decorations within the box of the grid, and the padding around them."
function _grid_room(a::AlignMode, p::NTuple{4, Float64})
    e, q = (0.0, 0.0, 0.0, 0.0), (0.0, 0.0, 0.0, 0.0)
    for i in 1:4
        a.modes[i] == SIDE_INSIDE && continue
        out = a.modes[i] == SIDE_OUTSIDE
        e = Base.setindex(e, out ? p[i] : a.values[i], i)
        out && (q = Base.setindex(q, a.values[i], i))
    end
    return e, q
end

"Solved track positions."
struct GridTracks
    x::Vector{Float64}
    w::Vector{Float64}
    y::Vector{Float64}
    h::Vector{Float64}
    # Room for decorations on both sides of the tracks.
    lefts::Vector{Float64}
    rights::Vector{Float64}
    tops::Vector{Float64}
    bottoms::Vector{Float64}
end

"Largest protrusion on the leading and trailing side of every track."
function _track_protrusions(items::Vector{GridItem}, n::Int64, cols::Bool)
    starts = zeros(Float64, n)
    stops = zeros(Float64, n)
    for it in items
        a, b = cols ? (it.c1, it.c2) : (it.r1, it.r2)
        p, q = cols ? (it.prot.l, it.prot.r) : (it.prot.t, it.prot.b)
        starts[a] = max(starts[a], p)
        stops[b] = max(stops[b], q)
    end
    return starts, stops
end

"Size of track `i` when its spec or its single-span content fixes it, else NaN."
function _determined_track(s::SizeSpec, items::Vector{GridItem}, i::Int64, cols::Bool)::Float64
    s.kind == SIZE_FIXED && return s.value
    (s.kind == SIZE_AUTO && s.index == 0) || return NaN
    best = NaN
    for it in items
        a, b = cols ? (it.c1, it.c2) : (it.r1, it.r2)
        (a == i && b == i) || continue
        v = cols ? it.width : it.height
        isnan(v) || (best = isnan(best) ? v : max(best, v))
    end
    return best
end

"Size the whole grid reports to its parent along one direction, NaN if open."
function _grid_reported_size(g::GridSpec, items::Vector{GridItem}, cols::Bool)::Float64
    n = cols ? g.ncols : g.nrows
    specs = cols ? g.colsizes : g.rowsizes
    gaps = cols ? g.colgaps : g.rowgaps
    starts, stops = _track_protrusions(items, n, cols)
    total = 0.0
    for i in 1:n
        v = _determined_track(specs[i], items, i, cols)
        isnan(v) && return NaN
        total += v
        if i < n
            gaps[i].kind == SIZE_FIXED || return NaN
            total += stops[i] + starts[i + 1] + gaps[i].value
        end
    end
    e, q = _grid_room(g.align, cols ? (starts[1], stops[n], 0.0, 0.0) : (0.0, 0.0, stops[n], starts[1]))
    return total + (cols ? e[1] + e[2] + q[1] + q[2] : e[3] + e[4] + q[3] + q[4])
end

"Protrusions the whole grid reports to its parent."
function _grid_protrusions(g::GridSpec, items::Vector{GridItem})::Protrusions
    l, r = _track_protrusions(items, g.ncols, true)
    t, b = _track_protrusions(items, g.nrows, false)
    return _outer(g.align, Protrusions(l[1], r[g.ncols], t[1], b[g.nrows]))
end

function _fill_determined!(
    out::Vector{Float64},
    known::Vector{Bool},
    specs::Vector{SizeSpec},
    items::Vector{GridItem},
    space::Float64,
    cols::Bool,
)
    for i in eachindex(specs)
        v = specs[i].kind == SIZE_RELATIVE ? specs[i].value * space :
            _determined_track(specs[i], items, i, cols)
        isnan(v) && continue
        out[i] = v
        known[i] = true
    end
    return nothing
end

"Resolve aspect tracks whose counterpart in the other direction is known."
function _fill_aspects!(
    out::Vector{Float64},
    known::Vector{Bool},
    specs::Vector{SizeSpec},
    other::Vector{Float64},
    other_known::Vector{Bool},
)
    open = false
    for i in eachindex(specs)
        (specs[i].kind == SIZE_ASPECT && !known[i]) || continue
        j = specs[i].index
        if 1 <= j <= length(other) && other_known[j]
            out[i] = specs[i].value * other[j]
            known[i] = true
        else
            open = true
        end
    end
    return open
end

"Share the space left over between undetermined auto tracks by weight."
function _fill_autos!(
    out::Vector{Float64},
    known::Vector{Bool},
    specs::Vector{SizeSpec},
    remaining::Float64,
)
    weights = 0.0
    for i in eachindex(specs)
        specs[i].kind == SIZE_AUTO && !known[i] && (weights += specs[i].value)
    end
    for i in eachindex(specs)
        (specs[i].kind == SIZE_AUTO && !known[i]) || continue
        out[i] = specs[i].value / weights * remaining
        known[i] = true
    end
    return nothing
end

function _track_sizes(g::GridSpec, items::Vector{GridItem}, wspace::Float64, hspace::Float64)
    w = zeros(Float64, g.ncols)
    h = zeros(Float64, g.nrows)
    wk = fill(false, g.ncols)
    hk = fill(false, g.nrows)
    _fill_determined!(w, wk, g.colsizes, items, wspace, true)
    _fill_determined!(h, hk, g.rowsizes, items, hspace, false)
    copen = _fill_aspects!(w, wk, g.colsizes, h, hk)
    ropen = _fill_aspects!(h, hk, g.rowsizes, w, wk)
    # The leftovers of both directions are fixed before autos are shared out.
    wleft = wspace - sum(w)
    hleft = hspace - sum(h)
    copen || _fill_autos!(w, wk, g.colsizes, wleft)
    ropen || _fill_autos!(h, hk, g.rowsizes, hleft)
    if _fill_aspects!(w, wk, g.colsizes, h, hk) || _fill_aspects!(h, hk, g.rowsizes, w, wk)
        error("Aspect sizes of rows and columns depend on each other and can't be resolved.")
    end
    # Autos that had to wait for aspect tracks share what those left over.
    copen && _fill_autos!(w, wk, g.colsizes, wspace - sum(w))
    ropen && _fill_autos!(h, hk, g.rowsizes, hspace - sum(h))
    return w, h
end

"Gaps between tracks: added gap plus the protrusions that stick into it."
function _track_gaps(
    gaps::Vector{SizeSpec},
    starts::Vector{Float64},
    stops::Vector{Float64},
    space::Float64,
)
    out = zeros(Float64, length(gaps))
    prot = 0.0
    for i in eachindex(gaps)
        prot += stops[i] + starts[i + 1]
    end
    inner = space - prot
    for i in eachindex(gaps)
        added = gaps[i].kind == SIZE_RELATIVE ? gaps[i].value * inner : gaps[i].value
        out[i] = stops[i] + starts[i + 1] + added
    end
    return out
end

"Solve all tracks of a grid inside the box `r`."
function solve_tracks(g::GridSpec, items::Vector{GridItem}, r::Rect2)::GridTracks
    l, rr = _track_protrusions(items, g.ncols, true)
    t, b = _track_protrusions(items, g.nrows, false)
    # `Inside` grids let their outermost protrusions overflow the box.
    room, pad = _grid_room(g.align, (l[1], rr[g.ncols], b[g.nrows], t[1]))
    el, er, eb, et = room
    pl, pr, pb, pt = pad
    cw = r.w - pl - pr
    ch = r.h - pb - pt
    cgaps = _track_gaps(g.colgaps, l, rr, cw - el - er)
    rgaps = _track_gaps(g.rowgaps, t, b, ch - et - eb)
    w, h = _track_sizes(g, items, cw - el - er - sum(cgaps), ch - et - eb - sum(rgaps))
    for i in eachindex(w)
        w[i] = max(w[i], 1.0)
    end
    for i in eachindex(h)
        h[i] = max(h[i], 1.0)
    end
    x = zeros(Float64, g.ncols)
    y = zeros(Float64, g.nrows)
    x[1] = r.x + pl + el + g.halign * (cw - sum(w) - sum(cgaps) - el - er)
    for i in 2:g.ncols
        x[i] = x[i - 1] + w[i - 1] + cgaps[i - 1]
    end
    y[1] = r.y + pt + et + (1.0 - g.valign) * (ch - sum(h) - sum(rgaps) - et - eb)
    for i in 2:g.nrows
        y[i] = y[i - 1] + h[i - 1] + rgaps[i - 1]
    end
    return GridTracks(x, w, y, h, l, rr, t, b)
end

"Box spanned by an item's tracks."
function _item_cell(t::GridTracks, it::GridItem)::Rect2
    x, y = t.x[it.c1], t.y[it.r1]
    w, h = t.x[it.c2] + t.w[it.c2] - x, t.y[it.r2] + t.h[it.r2] - y
    s = it.side
    s == SIDE_NONE && return Rect2(x, y, w, h)
    if _at_left(s)
        w = t.lefts[it.c1]
        x -= w
    elseif _at_right(s)
        x += w
        w = t.rights[it.c2]
    end
    if _at_top(s)
        h = t.tops[it.r1]
        y -= h
    elseif _at_bottom(s)
        y += h
        h = t.bottoms[it.r2]
    end
    return Rect2(x, y, w, h)
end

"Place a block of size `w` x `h` (NaN = fill) inside its cell."
function _align_in_cell(c::Rect2, w::Float64, h::Float64, halign::Float64, valign::Float64)::Rect2
    bw = isnan(w) ? c.w : w
    bh = isnan(h) ? c.h : h
    return Rect2(c.x + halign * (c.w - bw), c.y + (1.0 - valign) * (c.h - bh), bw, bh)
end
