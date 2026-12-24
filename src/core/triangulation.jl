# Delaunay triangulation, Voronoi cells and contours on triangles.
# The triangulation is a translation of Delaunator (https://github.com/mapbox/delaunator,
# ISC license, see VENDORED.md): points are added in order of distance from a seed
# triangle and edges are flipped until every triangle is Delaunay.

"Triangles over points: `tri[3k-2 : 3k]` are the corners of triangle `k`, counterclockwise."
struct Triangulation
    x::Vector{Float64}
    y::Vector{Float64}
    tri::Vector{Int64}
    half::Vector{Int64} # opposite edge of each edge, 0 on the hull
    hull::Vector{Int64} # counterclockwise
end

# Positive if a, b, c turn clockwise in the y-up plane (Delaunator's orientation).
@inline _turn(ax, ay, bx, by, cx, cy)::Float64 = (ay - cy) * (bx - cx) - (ax - cx) * (by - cy)
@inline _next_edge(e::Int64)::Int64 = e % 3 == 0 ? e - 2 : e + 1
@inline _prev_edge(e::Int64)::Int64 = e % 3 == 1 ? e + 2 : e - 1

function _in_circle(ax, ay, bx, by, cx, cy, px, py)::Bool
    dx, dy, ex, ey, fx, fy = ax - px, ay - py, bx - px, by - py, cx - px, cy - py
    ap, bp, cp = dx * dx + dy * dy, ex * ex + ey * ey, fx * fx + fy * fy
    return dx * (ey * cp - bp * fy) - dy * (ex * cp - bp * fx) + ap * (ex * fy - ey * fx) < 0.0
end

"Center of the circle through three points."
function _circumcenter(ax, ay, bx, by, cx, cy)::NTuple{2, Float64}
    dx, dy, ex, ey = bx - ax, by - ay, cx - ax, cy - ay
    bl, cl = dx * dx + dy * dy, ex * ex + ey * ey
    d = 0.5 / (dx * ey - dy * ex)
    return (ax + (ey * bl - dy * cl) * d, ay + (dx * cl - ex * bl) * d)
end

mutable struct _Mesher
    x::Vector{Float64}
    y::Vector{Float64}
    tri::Vector{Int64}
    half::Vector{Int64}
    hprev::Vector{Int64}
    hnext::Vector{Int64}
    htri::Vector{Int64}
    hash::Vector{Int64}
    cx::Float64
    cy::Float64
    start::Int64
end

function _pair!(half::Vector{Int64}, a::Int64, b::Int64)
    half[a] = b
    b > 0 && (half[b] = a)
    return nothing
end

function _add_triangle!(m::_Mesher, i0::Int64, i1::Int64, i2::Int64, a::Int64, b::Int64, c::Int64)::Int64
    t = Int64(length(m.tri))
    push!(m.tri, i0); push!(m.tri, i1); push!(m.tri, i2)
    push!(m.half, 0); push!(m.half, 0); push!(m.half, 0)
    _pair!(m.half, t + 1, a)
    _pair!(m.half, t + 2, b)
    _pair!(m.half, t + 3, c)
    return t + 1
end

function _hash_key(m::_Mesher, x::Float64, y::Float64)::Int64
    dx, dy = x - m.cx, y - m.cy
    p = dx / (abs(dx) + abs(dy))
    angle = (dy > 0.0 ? 3.0 - p : 1.0 + p) / 4.0
    n = Int64(length(m.hash))
    return Int64(floor(angle * Float64(n))) % n + 1
end

"Flip edges around `a` until the triangles there are Delaunay."
function _legalize!(m::_Mesher, a::Int64)::Int64
    stack = Int64[]
    ar = Int64(0)
    while true
        b = m.half[a]
        ar = _prev_edge(a)
        if b == 0
            isempty(stack) && break
            a = pop!(stack)
            continue
        end
        al, bl = _next_edge(a), _prev_edge(b)
        p0, pr, pl, p1 = m.tri[ar], m.tri[a], m.tri[al], m.tri[bl]
        if _in_circle(m.x[p0], m.y[p0], m.x[pr], m.y[pr], m.x[pl], m.y[pl], m.x[p1], m.y[p1])
            m.tri[a] = p1
            m.tri[b] = p0
            hbl = m.half[bl]
            if hbl == 0 # the edge was on the hull
                e = m.start
                while true
                    if m.htri[e] == bl
                        m.htri[e] = a
                        break
                    end
                    e = m.hprev[e]
                    e == m.start && break
                end
            end
            _pair!(m.half, a, hbl)
            _pair!(m.half, b, m.half[ar])
            _pair!(m.half, ar, bl)
            push!(stack, _next_edge(b))
        else
            isempty(stack) && break
            a = pop!(stack)
        end
    end
    return ar
end

"""
    triangulate(points)
    triangulate(x, y)

Delaunay triangulation, for `triplot!`, `tricontour!`, `tricontourf!` and `voronoiplot!`.
"""
triangulate(points::AbstractVector{<:_P2})::Triangulation = triangulate(_xs(points), _ys(points))
function triangulate(px::AbstractVector{<:Real}, py::AbstractVector{<:Real})::Triangulation
    x, y = _f64vec(px), _f64vec(py)
    n = Int64(length(x))
    n >= 3 || error("a triangulation needs at least three points")
    x0, x1 = _extrema_finite(x)
    y0, y1 = _extrema_finite(y)
    cx, cy = 0.5 * (x0 + x1), 0.5 * (y0 + y1)
    # Seed: the point nearest the middle, its nearest neighbor, and the point making the
    # smallest circle with both.
    i0 = i1 = i2 = Int64(0)
    best = Inf
    for i in 1:n
        d = (x[i] - cx)^2 + (y[i] - cy)^2
        d < best && ((i0, best) = (i, d))
    end
    best = Inf
    for i in 1:n
        d = (x[i] - x[i0])^2 + (y[i] - y[i0])^2
        i != i0 && 0.0 < d < best && ((i1, best) = (i, d))
    end
    i1 == 0 && error("a triangulation needs at least three different points")
    best = Inf
    for i in 1:n
        (i == i0 || i == i1) && continue
        c = _circumcenter(x[i0], y[i0], x[i1], y[i1], x[i], y[i])
        r = (c[1] - x[i0])^2 + (c[2] - y[i0])^2
        r < best && ((i2, best) = (i, r))
    end
    (i2 == 0 || !isfinite(best)) && error("a triangulation needs points that are not on one line")
    if _turn(x[i0], y[i0], x[i1], y[i1], x[i2], y[i2]) < 0.0
        i1, i2 = i2, i1
    end
    cx, cy = _circumcenter(x[i0], y[i0], x[i1], y[i1], x[i2], y[i2])
    order = sortperm(Float64[(x[i] - cx)^2 + (y[i] - cy)^2 for i in 1:n])
    m = _Mesher(
        x, y, Int64[], Int64[], zeros(Int64, n), zeros(Int64, n), zeros(Int64, n),
        zeros(Int64, max(Int64(1), Int64(ceil(sqrt(Float64(n)))))), cx, cy, i0,
    )
    m.hnext[i0] = m.hprev[i2] = i1
    m.hnext[i1] = m.hprev[i0] = i2
    m.hnext[i2] = m.hprev[i1] = i0
    m.htri[i0], m.htri[i1], m.htri[i2] = 1, 2, 3
    for i in (i0, i1, i2)
        m.hash[_hash_key(m, x[i], y[i])] = i
    end
    _add_triangle!(m, i0, i1, i2, Int64(0), Int64(0), Int64(0))
    xp = yp = NaN
    for (k, i) in enumerate(order)
        px_, py_ = x[i], y[i]
        k > 1 && abs(px_ - xp) <= 2.0e-16 && abs(py_ - yp) <= 2.0e-16 && continue
        xp, yp = px_, py_
        (i == i0 || i == i1 || i == i2) && continue
        # A hull edge that the point can see, found near its direction.
        start = Int64(0)
        key = _hash_key(m, px_, py_)
        nh = Int64(length(m.hash))
        for j in 0:(nh - 1)
            start = m.hash[(key - 1 + j) % nh + 1]
            start != 0 && start != m.hnext[start] && break
        end
        start = m.hprev[start]
        e = start
        visible = true
        while true
            q = m.hnext[e]
            _turn(px_, py_, x[e], y[e], x[q], y[q]) < 0.0 && break
            e = q
            if e == start
                visible = false
                break
            end
        end
        visible || continue
        t = _add_triangle!(m, e, i, m.hnext[e], Int64(0), Int64(0), m.htri[e])
        m.htri[i] = _legalize!(m, t + 2)
        m.htri[e] = t
        # Walk forward and backward along the hull, adding triangles while edges are visible.
        nx = m.hnext[e]
        while true
            q = m.hnext[nx]
            _turn(px_, py_, x[nx], y[nx], x[q], y[q]) < 0.0 || break
            t = _add_triangle!(m, nx, i, q, m.htri[i], Int64(0), m.htri[nx])
            m.htri[i] = _legalize!(m, t + 2)
            m.hnext[nx] = nx # removed
            nx = q
        end
        if e == start
            while true
                q = m.hprev[e]
                _turn(px_, py_, x[q], y[q], x[e], y[e]) < 0.0 || break
                t = _add_triangle!(m, q, i, e, Int64(0), m.htri[e], m.htri[q])
                _legalize!(m, t + 2)
                m.htri[q] = t
                m.hnext[e] = e
                e = q
            end
        end
        m.start = m.hprev[i] = e
        m.hnext[e] = m.hprev[nx] = i
        m.hnext[i] = nx
        m.hash[_hash_key(m, px_, py_)] = i
        m.hash[_hash_key(m, x[e], y[e])] = e
    end
    hull = Int64[]
    e = m.start
    while true
        push!(hull, e)
        e = m.hnext[e]
        e == m.start && break
    end
    return _oriented(x, y, m.tri, m.half, hull)
end

"Store triangles and hull counterclockwise."
function _oriented(x, y, tri::Vector{Int64}, half::Vector{Int64}, hull::Vector{Int64})::Triangulation
    area = 0.0
    for k in 1:3:length(tri)
        area += _turn(x[tri[k]], y[tri[k]], x[tri[k + 1]], y[tri[k + 1]], x[tri[k + 2]], y[tri[k + 2]])
    end
    area < 0.0 && return Triangulation(x, y, tri, half, hull)
    # Swap corners 2 and 3 of every triangle: edges (1,2,3) become (3,2,1).
    t2, h2 = copy(tri), copy(half)
    moved(e) = e == 0 ? Int64(0) : (r = (e - 1) % 3; e - r + 2 - r)
    for k in 1:3:length(tri)
        t2[k + 1], t2[k + 2] = tri[k + 2], tri[k + 1]
        for r in 0:2
            h2[k + 2 - r] = moved(half[k + r])
        end
    end
    return Triangulation(x, y, t2, h2, reverse(hull))
end

"Wrap triangles given as a 3 x n matrix of point numbers."
function triangulate(x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, tri::AbstractMatrix{<:Integer})
    m = size(tri, 1) == 3 ? tri : permutedims(tri)
    ids = Int64[Int64(i) for i in vec(m)]
    xs, ys = _f64vec(x), _f64vec(y)
    for k in 1:3:length(ids)
        a, b, c = ids[k], ids[k + 1], ids[k + 2]
        _turn(xs[a], ys[a], xs[b], ys[b], xs[c], ys[c]) > 0.0 && ((ids[k + 1], ids[k + 2]) = (c, b))
    end
    return Triangulation(xs, ys, ids, Int64[], Int64[])
end

# ── Regions and contours ─────────────────────────────────────────────────────
"""
Join directed edges `from -> to` into rings (`closed`) or chains. Corners are numbered by
arbitrary keys; an edge and its reverse cancel.
"""
function _link_edges(
    from::Vector{Int64}, to::Vector{Int64}, fx::Vector{Float64}, fy::Vector{Float64},
    tx::Vector{Float64}, ty::Vector{Float64}, cancel::Bool,
)::Vector{Vector{NTuple{2, Float64}}}
    out = Vector{Vector{NTuple{2, Float64}}}()
    n = length(from)
    n == 0 && return out
    keep = fill(true, n)
    if cancel
        ids = sort(vcat(from, to))
        k = 0
        for i in eachindex(ids)
            (k == 0 || ids[i] != ids[k]) && (ids[k += 1] = ids[i])
        end
        resize!(ids, k)
        pair = Vector{Int64}(undef, n)
        for i in 1:n
            a, b = searchsortedfirst(ids, from[i]), searchsortedfirst(ids, to[i])
            pair[i] = min(a, b) * Int64(k + 1) + max(a, b)
        end
        p = sortperm(pair)
        i = 1
        while i < n
            if pair[p[i]] == pair[p[i + 1]]
                keep[p[i]] = keep[p[i + 1]] = false
                i += 2
            else
                i += 1
            end
        end
    end
    order = sortperm(from)
    sorted = from[order]
    # `next_of(key)`: an unused edge that starts at `key`
    function next_of(key::Int64)::Int64
        j = searchsortedfirst(sorted, key)
        while j <= n && sorted[j] == key
            keep[order[j]] && return order[j]
            j += 1
        end
        return Int64(0)
    end
    ends = sort(to[keep])
    for pass in 1:2, s in 1:n # open chains first, from the edges nothing leads to
        keep[s] || continue
        if pass == 1
            j = searchsortedfirst(ends, from[s])
            j <= length(ends) && ends[j] == from[s] && continue
        end
        line = NTuple{2, Float64}[(fx[s], fy[s])]
        e = Int64(s)
        while e != 0
            keep[e] = false
            push!(line, (tx[e], ty[e]))
            e = next_of(to[e])
        end
        push!(out, line)
    end
    return out
end

"Edges of the part of every triangle where `z >= level`; with `only_level`, just the contour."
function _level_edges(t::Triangulation, z::Vector{Float64}, level::Float64, only_level::Bool)
    from, to = Int64[], Int64[]
    fx, fy, tx, ty = Float64[], Float64[], Float64[], Float64[]
    n = Int64(length(t.x))
    ids = zeros(Int64, 6)
    px, py = zeros(6), zeros(6)
    cut = fill(false, 6)
    for k in 1:3:length(t.tri)
        m = 0
        ok = true
        for r in 0:2
            i, j = t.tri[k + r], t.tri[k + (r + 1) % 3]
            isfinite(z[i]) || (ok = false)
            above, next = z[i] >= level, z[j] >= level
            if above
                m += 1
                ids[m], px[m], py[m], cut[m] = i, t.x[i], t.y[i], false
            end
            if above != next
                a, b = min(i, j), max(i, j) # the same numbers from both sides
                s = (level - z[a]) / (z[b] - z[a])
                m += 1
                ids[m] = n + (a - 1) * n + b
                px[m] = t.x[a] + s * (t.x[b] - t.x[a])
                py[m] = t.y[a] + s * (t.y[b] - t.y[a])
                cut[m] = true
            end
        end
        (ok && m >= 2) || continue
        for r in 1:m
            q = r % m + 1
            only_level && !(cut[r] && cut[q]) && continue
            # Of two cut points the contour runs from the one leaving the region.
            only_level && m > 2 && !cut[r] && continue
            push!(from, ids[r]); push!(to, ids[q])
            push!(fx, px[r]); push!(fy, py[r])
            push!(tx, px[q]); push!(ty, py[q])
        end
    end
    return from, to, fx, fy, tx, ty
end
_region_rings(t::Triangulation, z::Vector{Float64}, level::Float64) =
    _link_edges(_level_edges(t, z, level, false)..., true)
_level_lines(t::Triangulation, z::Vector{Float64}, level::Float64) =
    _link_edges(_level_edges(t, z, level, true)..., false)

"The hull from its lowest point number, toward the lower of the two neighbors, and closed."
function _hull_line(hull::Vector{Int64})::Vector{Int64}
    n = Int64(length(hull))
    k = Int64(argmin(hull))
    step = hull[mod1(k + 1, n)] < hull[mod1(k - 1, n)] ? Int64(1) : Int64(-1)
    return Int64[hull[mod1(k + step * i, n)] for i in 0:n]
end

# ── Voronoi cells ────────────────────────────────────────────────────────────
"Cut a convex polygon with the half plane `nx * x + ny * y <= c`."
function _cut_polygon(poly::Vector{NTuple{2, Float64}}, nx::Float64, ny::Float64, c::Float64)
    out = NTuple{2, Float64}[]
    n = length(poly)
    for i in 1:n
        p, q = poly[i], poly[i % n + 1]
        dp, dq = nx * p[1] + ny * p[2] - c, nx * q[1] + ny * q[2] - c
        dp <= 0.0 && push!(out, p)
        if (dp < 0.0 && dq > 0.0) || (dp > 0.0 && dq < 0.0)
            s = dp / (dp - dq)
            push!(out, (p[1] + s * (q[1] - p[1]), p[2] + s * (q[2] - p[2])))
        end
    end
    return out
end
function _cut_to_box(poly::Vector{NTuple{2, Float64}}, box::NTuple{4, Float64})
    p = _cut_polygon(poly, 1.0, 0.0, box[2])
    p = _cut_polygon(p, -1.0, 0.0, -box[1])
    p = _cut_polygon(p, 0.0, 1.0, box[4])
    return _cut_polygon(p, 0.0, -1.0, -box[3])
end

"Centers of the circles through the corners of each triangle: the corners of the cells."
_cell_corners(t::Triangulation) = NTuple{2, Float64}[
    _circumcenter(
        t.x[t.tri[k]], t.y[t.tri[k]], t.x[t.tri[k + 1]], t.y[t.tri[k + 1]], t.x[t.tri[k + 2]],
        t.y[t.tri[k + 2]],
    ) for k in 1:3:length(t.tri)
]

"Voronoi cell of every point; cells on the outside reach `far` beyond the points."
function _voronoi_cells(t::Triangulation, far::Float64)::Vector{Vector{NTuple{2, Float64}}}
    n, m = length(t.x), length(t.tri)
    center = _cell_corners(t)
    # An edge leaving each point; on the hull the one without a triangle to its right.
    first_edge = zeros(Int64, n)
    for e in 1:m
        p = t.tri[e]
        (first_edge[p] == 0 || t.half[e] == 0) && (first_edge[p] = e)
    end
    cells = Vector{Vector{NTuple{2, Float64}}}(undef, n)
    outward(a, b) = (d = hypot(t.x[b] - t.x[a], t.y[b] - t.y[a]);
        ((t.y[b] - t.y[a]) / d, -(t.x[b] - t.x[a]) / d))
    for p in 1:n
        cell = NTuple{2, Float64}[]
        start = first_edge[p]
        e = start
        while e != 0
            k = (e - 1) ÷ 3
            c = center[k + 1]
            if e == start && t.half[e] == 0
                o = outward(p, t.tri[_next_edge(e)])
                push!(cell, (c[1] + far * o[1], c[2] + far * o[2]))
            end
            push!(cell, c)
            back = _prev_edge(e) # comes into p; its other side leaves p in the next triangle
            next = t.half[back]
            if next == 0
                o = outward(t.tri[back], p)
                push!(cell, (c[1] + far * o[1], c[2] + far * o[2]))
                s = outward(p, t.tri[_next_edge(start)])
                b = (o[1] + s[1], o[2] + s[2])
                d = hypot(b[1], b[2])
                d > 1.0e-9 && push!(cell, (t.x[p] + 2.0 * far * b[1] / d, t.y[p] + 2.0 * far * b[2] / d))
                break
            end
            e = next == start ? Int64(0) : next
        end
        cells[p] = cell
    end
    return cells
end

"Area center of a polygon."
function _centroid(poly::Vector{NTuple{2, Float64}})::NTuple{2, Float64}
    a = cx = cy = 0.0
    o = poly[1]
    for i in 2:(length(poly) - 1)
        p, q = poly[i], poly[i + 1]
        w = (p[1] - o[1]) * (q[2] - o[2]) - (q[1] - o[1]) * (p[2] - o[2])
        a += w
        cx += w * (p[1] + q[1] - 2.0 * o[1])
        cy += w * (p[2] + q[2] - 2.0 * o[2])
    end
    return (o[1] + cx / (3.0 * a), o[2] + cy / (3.0 * a))
end

"""
Move the inner points to the centers of their cells until they rest (Lloyd's method). The
points on the hull stay, and cells end at the hull.
"""
function _smooth_cells(t::Triangulation)
    hull = NTuple{2, Float64}[(t.x[i], t.y[i]) for i in t.hull]
    x0, x1 = _extrema_finite(t.x)
    y0, y1 = _extrema_finite(t.y)
    size = max(x1 - x0, y1 - y0)
    function inside_hull(cell::Vector{NTuple{2, Float64}})
        for i in eachindex(hull)
            a, b = hull[i], hull[i % length(hull) + 1]
            nx, ny = b[2] - a[2], a[1] - b[1]
            cell = _cut_polygon(cell, nx, ny, nx * a[1] + ny * a[2])
        end
        return cell
    end
    cells = Vector{NTuple{2, Float64}}[inside_hull(c) for c in _voronoi_cells(t, 10.0 * size)]
    # DelaunayTriangulation.jl's stopping rule, which counts cell corners outside the hull too.
    for c in _cell_corners(t)
        x0, x1, y0, y1 = min(x0, c[1]), max(x1, c[1]), min(y0, c[2]), max(y1, c[2])
    end
    tol = max(x1 - x0, y1 - y0) / 1.0e4
    fixed = fill(false, length(t.x))
    for i in t.hull
        fixed[i] = true
    end
    for _ in 1:1000
        moved = 0.0
        x, y = copy(t.x), copy(t.y)
        for i in eachindex(cells)
            (fixed[i] || length(cells[i]) <= 2) && continue
            c = _centroid(cells[i])
            moved = max(moved, hypot(c[1] - x[i], c[2] - y[i]))
            x[i], y[i] = c
        end
        t = triangulate(x, y)
        cells = Vector{NTuple{2, Float64}}[inside_hull(c) for c in _voronoi_cells(t, 10.0 * size)]
        moved <= tol && break
    end
    return t, cells
end

"Distance from a point to a polygon's edge, negative outside."
function _edge_distance(poly::Vector{NTuple{2, Float64}}, x::Float64, y::Float64)::Float64
    best = Inf
    inside = false
    n = length(poly)
    for i in 1:n
        a, b = poly[i], poly[i % n + 1]
        if (a[2] > y) != (b[2] > y) && x < (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2]) + a[1]
            inside = !inside
        end
        dx, dy = b[1] - a[1], b[2] - a[2]
        l = dx * dx + dy * dy
        s = l == 0.0 ? 0.0 : clamp(((x - a[1]) * dx + (y - a[2]) * dy) / l, 0.0, 1.0)
        best = min(best, hypot(x - a[1] - s * dx, y - a[2] - s * dy))
    end
    return inside ? best : -best
end

"""
The point of a polygon farthest from its edge, to within 1 data unit (polylabel, as
DelaunayTriangulation.jl uses it for the center that ghost edges point away from).
"""
function _inner_center(poly::Vector{NTuple{2, Float64}})::NTuple{2, Float64}
    x0 = y0 = Inf
    x1 = y1 = -Inf
    for q in poly
        x0, x1, y0, y1 = min(x0, q[1]), max(x1, q[1]), min(y0, q[2]), max(y1, q[2])
    end
    ext = min(x1 - x0, y1 - y0)
    ext > 0.0 || return (0.5 * (x0 + x1), 0.5 * (y0 + y1))
    h = 0.5 * ext
    c = _centroid(poly)
    m = (x0 + 0.5 * (x1 - x0), y0 + 0.5 * (y1 - y0))
    dc, dm = _edge_distance(poly, c[1], c[2]), _edge_distance(poly, m[1], m[2])
    best, bd = dc > dm ? (c, dc) : (m, dm)
    qx, qy, qh, qd = Float64[], Float64[], Float64[], Float64[]
    function add(x::Float64, y::Float64, w::Float64)
        push!(qx, x); push!(qy, y); push!(qh, w)
        push!(qd, _edge_distance(poly, x, y))
        return nothing
    end
    x = x0
    while x < x1
        y = y0
        while y < y1
            add(x + h, y + h, h)
            y += ext
        end
        x += ext
    end
    while !isempty(qx)
        k = 1 # the cell that could hold the farthest point
        for i in eachindex(qx)
            qd[i] + qh[i] * sqrt(2.0) > qd[k] + qh[k] * sqrt(2.0) && (k = i)
        end
        cx, cy, w, d = qx[k], qy[k], qh[k], qd[k]
        deleteat!(qx, k); deleteat!(qy, k); deleteat!(qh, k); deleteat!(qd, k)
        d > bd && ((best, bd) = ((cx, cy), d))
        d + w * sqrt(2.0) - bd <= 1.0 && continue
        w *= 0.5
        add(cx - w, cy - w, w)
        add(cx + w, cy - w, w)
        add(cx - w, cy + w, w)
        add(cx + w, cy + w, w)
    end
    return best
end

"Cut a cell with a circle, joining the cut points by straight lines as Makie does."
function _cut_to_circle(poly::Vector{NTuple{2, Float64}}, c::Circle)
    out = NTuple{2, Float64}[]
    ox, oy = Float64(c.center[1]), Float64(c.center[2])
    r2 = Float64(c.r)^2
    n = length(poly)
    function cut(a::NTuple{2, Float64}, b::NTuple{2, Float64}) # `a` inside, `b` outside
        cx, cy, dx, dy = a[1] - ox, a[2] - oy, b[1] - a[1], b[2] - a[2]
        A, B = dx * dx + dy * dy, 2.0 * (cx * dx + cy * dy)
        s = (sqrt(B * B - 4.0 * A * (cx * cx + cy * cy - r2)) - B) / (2.0 * A)
        return (a[1] + s * dx, a[2] + s * dy)
    end
    for i in 1:n
        p, q = poly[i == 1 ? n : i - 1], poly[i]
        dp = (p[1] - ox)^2 + (p[2] - oy)^2
        dq = (q[1] - ox)^2 + (q[2] - oy)^2
        if dp < r2
            push!(out, dq > r2 ? cut(p, q) : q)
        elseif dq < r2
            push!(out, cut(q, p))
            push!(out, q)
        end
    end
    return out
end

export Triangulation, triangulate
