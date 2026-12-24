# 3D recipes: meshscatter!, arrows3d!, voxels!, volumeslices!, contour3d!, streamplot! and
# points as input. Ported from Makie v0.24.17 src/basic_recipes/{arrows,voxels,volumeslices,
# contours,streamplot}.jl and GeometryBasics' shapes. License: MIT (see VENDORED.md).

_v3(p)::_V3 = (Float64(p[1]), Float64(p[2]), Float64(p[3]))
_xs3(v)::Vector{Float64} = Float64[Float64(p[1]) for p in v]
_ys3(v)::Vector{Float64} = Float64[Float64(p[2]) for p in v]
_zs3(v)::Vector{Float64} = Float64[Float64(p[3]) for p in v]

# ── Clipping at the axis limits ──────────────────────────────────────────────
@inline _outside(v::Float64, lo::Float64, hi::Float64) = v < lo - 1.0e-9 * (hi - lo) || v > hi + 1.0e-9 * (hi - lo)
function _any_outside(x::Vector{Float64}, y::Vector{Float64}, z::Vector{Float64}, r::ResolvedAxis3)::Bool
    for i in eachindex(x)
        (_outside(x[i], r.xmin, r.xmax) || _outside(y[i], r.ymin, r.ymax) || _outside(z[i], r.zmin, r.zmax)) &&
            return true
    end
    return false
end
_limit3(r::ResolvedAxis3, side::Int64)::Float64 = side == 1 ? r.xmin : side == 2 ? r.xmax :
    side == 3 ? r.ymin : side == 4 ? r.ymax : side == 5 ? r.zmin : r.zmax
"Distance inside one side of the box, negative outside."
@inline function _inside3(b, i::Int64, side::Int64, limit::Float64)::Float64
    v = side <= 2 ? b.px[i] : side <= 4 ? b.py[i] : b.pz[i]
    return isodd(side) ? v - limit : limit - v
end
function _mix!(v::Vector{Float64}, i::Int64, j::Int64, t::Float64)
    isempty(v) || push!(v, v[i] + t * (v[j] - v[i]))
    return nothing
end

"A mesh cut at the sides of the axis box; the mesh itself when nothing sticks out."
function _clipped(m::MeshBuffer3D, r::ResolvedAxis3)::MeshBuffer3D
    _any_outside(m.px, m.py, m.pz, r) || return m
    b = MeshBuffer3D(
        copy(m.px), copy(m.py), copy(m.pz), copy(m.nx), copy(m.ny), copy(m.nz), copy(m.r), copy(m.g),
        copy(m.b), copy(m.a), m.faces, m.shading, m.diffuse, m.specular, m.shininess, m.transparency,
        m.style, m.label, m.bounds, m.backlight, m.matcap, m.symbol,
    )
    for side in 1:6
        limit = _limit3(r, side)
        faces = Int64[]
        for f in 1:(length(b.faces) ÷ 3)
            i = (b.faces[3f - 2], b.faces[3f - 1], b.faces[3f])
            d = (_inside3(b, i[1], side, limit), _inside3(b, i[2], side, limit), _inside3(b, i[3], side, limit))
            if d[1] >= 0.0 && d[2] >= 0.0 && d[3] >= 0.0
                push!(faces, i[1]); push!(faces, i[2]); push!(faces, i[3])
                continue
            end
            first = last = Int64(0)
            for k in 1:3
                j = k % 3 + 1
                for step in 1:2
                    corner = Int64(0)
                    if step == 1
                        d[k] >= 0.0 && (corner = i[k])
                    elseif (d[k] >= 0.0) != (d[j] >= 0.0) && isfinite(d[k]) && isfinite(d[j])
                        t = d[k] / (d[k] - d[j])
                        for v in (b.px, b.py, b.pz, b.nx, b.ny, b.nz, b.r, b.g, b.b, b.a)
                            _mix!(v, i[k], i[j], t)
                        end
                        corner = Int64(length(b.px))
                    end
                    corner == 0 && continue
                    if first == 0
                        first = corner
                    else
                        last == 0 || (push!(faces, first); push!(faces, last); push!(faces, corner))
                        last = corner
                    end
                end
            end
        end
        b.faces = faces
    end
    return b
end

"Lines cut at the sides of the axis box. Each piece is a segment of its own."
function _clipped(l::LineBuffer3D, r::ResolvedAxis3)::LineBuffer3D
    _any_outside(l.px, l.py, l.pz, r) || return l
    x, y, z, cols, lws = Float64[], Float64[], Float64[], RGBA4[], Float64[]
    n = length(l.px)
    for i in 1:(l.is_segments ? 2 : 1):(n - 1)
        a, b = (l.px[i], l.py[i], l.pz[i]), (l.px[i + 1], l.py[i + 1], l.pz[i + 1])
        isfinite(a[1] + a[2] + a[3] + b[1] + b[2] + b[3]) || continue
        t0, t1 = 0.0, 1.0
        for side in 1:6
            k = (side + 1) ÷ 2
            limit = _limit3(r, side)
            u, v = isodd(side) ? (a[k] - limit, b[k] - limit) : (limit - a[k], limit - b[k])
            u < 0.0 && v < 0.0 && (t1 = -1.0)
            u < 0.0 <= v && (t0 = max(t0, u / (u - v)))
            v < 0.0 <= u && (t1 = min(t1, u / (u - v)))
        end
        t0 < t1 || continue
        for t in (t0, t1)
            push!(x, a[1] + t * (b[1] - a[1])); push!(y, a[2] + t * (b[2] - a[2])); push!(z, a[3] + t * (b[3] - a[3]))
        end
        for t in (t0, t1)
            isempty(l.linewidths) || push!(lws, l.linewidths[min(i, length(l.linewidths))])
        end
        if !isempty(l.colors)
            c, d = l.colors[min(i, length(l.colors))], l.colors[min(i + 1, length(l.colors))]
            for t in (t0, t1)
                push!(cols, (
                    c[1] + t * (d[1] - c[1]), c[2] + t * (d[2] - c[2]), c[3] + t * (d[3] - c[3]), c[4] + t * (d[4] - c[4]),
                ))
            end
        end
    end
    plot = _with_fields(getfield(l, :plot), (; x, y, colors = cols, linewidths = lws))
    return LineBuffer3D(z, plot, true, l.depth_bias)
end

"Markers with `transform_marker = false` keep their shape and size when the axis is stretched."
function _unstretched(m::MeshBuffer3D, cam::Camera3D)::MeshBuffer3D
    isempty(m.centers) && return m
    s = cam.model_scales
    per = Int64(length(m.px)) ÷ Int64(length(m.centers))
    c(i, d) = m.centers[(i - 1) ÷ per + 1][d]
    at(v, d) = Float64[c(i, d) + (v[i] - c(i, d)) / s[d] for i in eachindex(v)]
    normals(v, d) = Float64[a * s[d] for a in v]
    return _with_fields(
        m, (;
            px = at(m.px, 1), py = at(m.py, 2), pz = at(m.pz, 3), nx = normals(m.nx, 1), ny = normals(m.ny, 2),
            nz = normals(m.nz, 3),
        ),
    )
end

"The meshes to draw: with arrows, and cut at the axis limits."
function _drawn_meshes(ax::Axis3, r::ResolvedAxis3, cam::Camera3D)::Vector{MeshBuffer3D}
    out = MeshBuffer3D[]
    for m in ax.meshes
        m.visible || continue
        q = _in_place(_unstretched(m, cam))
        push!(out, ax.clip && m.style.space == SPACE_DATA ? _clipped(q, r) : q)
    end
    for p in ax.arrows
        p.visible || continue
        m = _in_place(_arrow_mesh(p, cam))
        push!(out, ax.clip ? _clipped(m, r) : m)
    end
    return out
end

# ── Lines, markers and flat plots ────────────────────────────────────────────
"""
Plane of a flat plot, from Makie's `transformation`: `(:xy, z)`, `(:xz, y)`, `(:yz, x)` or
`(; translation, scale, rotation)`.
"""
_place3(::Unset)::Place3 = Place3((0.0, 0.0, 0.0), (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), Float64[])
_place3(plane::Symbol)::Place3 = _place3((plane, 0.0))
function _place3(t::Tuple{Symbol, Real})::Place3
    v = Float64(t[2])
    x, y, z = (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0)
    t[1] in (:xy, :yx) && return Place3((0.0, 0.0, v), x, y, Float64[])
    t[1] in (:xz, :zx) && return Place3((0.0, v, 0.0), x, z, Float64[])
    t[1] in (:yz, :zy) && return Place3((v, 0.0, 0.0), y, z, Float64[])
    error("WasmMakie: the plane of `transformation` is one of :xy, :xz and :yz")
end
_place3(::NamedTuple)::Place3 = _FLOOR # its parts move the plot, see `_movement`
_own_move(t::NamedTuple) = t
_own_move(t) = automatic

function _placed_columns(place::Place3, a::Vector{Float64}, b::Vector{Float64})
    n = length(a)
    x, y, z = Vector{Float64}(undef, n), Vector{Float64}(undef, n), Vector{Float64}(undef, n)
    for i in 1:n
        x[i], y[i], z[i] = _on(place, a[i], b[i], i)
    end
    return x, y, z
end
"Turn the lines and markers that `flat` got after its first `n` plots into 3D plots."
function _lift!(ax::Axis3, n::Int64, place::Place3)
    flat = ax.flat
    for (kind, i) in flat.plot_order[(n + 1):end]
        if kind == PLOT_LINES
            p = flat.lines[i]
            x, y, z = _placed_columns(place, p.x, p.y)
            _push_lines3!(ax, LineBuffer3D(z, _with_fields(p, (; x, y)), false, 0.004))
        elseif kind == PLOT_SEGMENTS
            p = flat.segments[i]
            x, y, z = _placed_columns(place, p.x, p.y)
            m = p.style.cmap
            plot = LinesPlot(
                x, y, p.color, p.colors, p.linewidth, p.linestyle, p.dash_pattern, m.spec, m.lo, m.hi, p.label,
                p.linewidths, p.style,
            )
            _push_lines3!(ax, LineBuffer3D(z, plot, true, 0.004))
        else
            p = flat.scatters[i]
            x, y, z = _placed_columns(place, p.x, p.y)
            push!(ax.scatters, ScatterBuffer3D(z, _with_fields(p, (; x, y))))
            push!(ax.plot_order, (PLOT3D_SCATTER, Int64(length(ax.scatters))))
        end
    end
    while length(flat.plot_order) > n
        kind, _ = pop!(flat.plot_order)
        kind == PLOT_LINES ? pop!(flat.lines) : kind == PLOT_SEGMENTS ? pop!(flat.segments) : pop!(flat.scatters)
    end
    return nothing
end
_flat_count(ax::Axis3)::Int64 = Int64(length(ax.flat.plot_order))
const _FLOOR = Place3((0.0, 0.0, 0.0), (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), Float64[])
for (f, out) in (
        (:lines!, :lines), (:scatter!, :scatters), (:linesegments!, :lines), (:scatterlines!, :lines),
    )
    @eval function $f(
        ax::Axis3, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, z::AbstractVector{<:Real}; kwargs...,
    )
        n = _flat_count(ax)
        $f(ax.flat, x, y; kwargs...)
        _lift!(ax, n, Place3(_FLOOR.at, _FLOOR.ex, _FLOOR.ey, _f64vec(z)))
        return ax.$out[end]
    end
    @eval $f(ax::Axis3, p::AbstractVector{<:_P3}; kwargs...) = $f(ax, _xs3(p), _ys3(p), _zs3(p); kwargs...)
    @eval @inline function $f(ax::Axis3, args::Vararg{Any, N}; transformation = nothing, kwargs...) where {N}
        n = _flat_count(ax)
        $f(ax.flat, args...; transformation = _own_move(transformation), kwargs...)
        _lift!(ax, n, _place3(transformation))
        return ax.$out[end]
    end
end
scatter!(ax::Axis3, x::Real, y::Real, z::Real; kwargs...) =
    scatter!(ax, Float64[Float64(x)], Float64[Float64(y)], Float64[Float64(z)]; kwargs...)
scatter!(ax::Axis3, p::_P3; kwargs...) = scatter!(ax, p[1], p[2], p[3]; kwargs...)
linesegments!(ax::Axis3, p::AbstractVector{<:Tuple{<:_P3, <:_P3}}; kwargs...) =
    linesegments!(ax, _V3[_v3(q[k]) for q in p for k in 1:2]; kwargs...)

"In 3D the stems run along z, from `offset` to the point."
function stem!(
    ax::Axis3, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, z::AbstractVector{<:Real}; kwargs...,
)
    n, nl, ns = _flat_count(ax), length(ax.lines), length(ax.scatters)
    st = getfield(stem!(ax.flat, x, z; kwargs...), :style)
    _lift!(ax, n, _place3((:xz, 0.0)))
    ys = _f64vec(y)
    ax.lines[nl + 1].plot.y = ys
    ax.lines[nl + 2].plot.y = Float64[ys[(i + 1) ÷ 2] for i in 1:(2 * length(ys))]
    ax.scatters[ns + 1].plot.y = ys
    l = ax.lines[nl + 2]
    _link_styles!(_move_style(l), st)
    return l
end
stem!(ax::Axis3, p::AbstractVector{<:_P3}; kwargs...) = stem!(ax, _xs3(p), _ys3(p), _zs3(p); kwargs...)

"Give the flat plots that were added after the first `n` their place in 3D."
function _put!(ax::Axis3, n::Int64, place::Place3)
    for i in (n + 1):_flat_count(ax)
        push!(ax.places, place)
        push!(ax.plot_order, (PLOT3D_FLAT, i))
    end
    return nothing
end
function text!(
    ax::Axis3, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, z::AbstractVector{<:Real}; kwargs...,
)
    n = _flat_count(ax)
    p = text!(ax.flat, x, y; kwargs...)
    _put!(ax, n, Place3(_FLOOR.at, _FLOOR.ex, _FLOOR.ey, _f64vec(z)))
    return p
end
text!(ax::Axis3, p::AbstractVector{<:_P3}; kwargs...) = text!(ax, _xs3(p), _ys3(p), _zs3(p); kwargs...)
text!(ax::Axis3, x::Real, y::Real, z::Real; kwargs...) =
    text!(ax, Float64[Float64(x)], Float64[Float64(y)], Float64[Float64(z)]; kwargs...)
text!(ax::Axis3, p::_P3; kwargs...) = text!(ax, p[1], p[2], p[3]; kwargs...)
text!(ax::Axis3, s::_AnyText; position = (0.0, 0.0, 0.0), kwargs...) =
    text!(ax, position[1], position[2], length(position) > 2 ? position[3] : 0.0; text = s, kwargs...)

"A band between two lines in 3D, given as points."
function band!(ax::Axis3, low::AbstractVector{<:_P3}, high::AbstractVector{<:_P3}; color = nothing, kwargs...)
    n = Int64(length(low))
    faces = Int64[]
    for i in 1:(n - 1)
        _push_all!(faces, (i, i + 1, n + i + 1, i, n + i + 1, n + i))
    end
    st = PlotStyle()
    st.cycled = (_cycle_code(ax, :Band, automatic), Int64(0), Int64(0))
    _cycle!(ax.flat, :Band, st, color isa Unset)
    c = color isa Unset ? _plot_color(ax, :Band, true, st, nothing) : color
    return mesh!(
        ax, vcat(_xs3(low), _xs3(high)), vcat(_ys3(low), _ys3(high)), vcat(_zs3(low), _zs3(high)), faces;
        color = c, shading = false, kwargs...,
    )
end

# Everything else is flat: it lies on the floor, or on the plane given by `transformation`.
const _NOT_FLAT = (
    :lines!, :scatter!, :linesegments!, :scatterlines!, :stem!, :hlines!, :vlines!, :hspan!, :vspan!, :ablines!,
    :plot!, :surface!, :wireframe!, :meshscatter!, :arrows!, :arrows3d!, :voxels!, :volumeslices!, :contour3d!,
    :pathtext!,
)
for (_, f) in _NONMUTATING_PLOTS
    f in _NOT_FLAT && continue
    @eval @inline function $f(ax::Axis3, args::Vararg{Any, N}; transformation = nothing, kwargs...) where {N}
        n = _flat_count(ax)
        p = $f(ax.flat, args...; transformation = _own_move(transformation), kwargs...)
        _put!(ax, n, _place3(transformation))
        return p
    end
end

# ── Solid shapes ─────────────────────────────────────────────────────────────
"""
    Cylinder(from, to, radius)
    Cone(from, tip, radius)

Solid shapes for `mesh!`, and as a `marker` of `meshscatter!`.
"""
struct Cylinder
    origin::_V3
    extremity::_V3
    r::Float64
    Cylinder(a::_P3, b::_P3, r::Real) = new(_v3(a), _v3(b), Float64(r))
end
struct Cone
    origin::_V3
    tip::_V3
    r::Float64
    Cone(a::_P3, b::_P3, r::Real) = new(_v3(a), _v3(b), Float64(r))
end
"A square pyramid that stands on `middle`."
struct Pyramid
    middle::_V3
    length::Float64
    width::Float64
    Pyramid(m::_P3, l::Real, w::Real) = new(_v3(m), Float64(l), Float64(w))
end
"A shape with `n` corners along each direction: `mesh!(ax, Tessellation(Sphere(Point3f(0), 1), 64))`."
struct Tessellation{S}
    shape::S
    n::Int64
end
Tessellation(shape, n::Integer) = Tessellation(shape, Int64(n))
const Solid = Union{Sphere, Rect3, Cylinder, Cone, Pyramid, Tessellation, SolidMesh}
"Corners along each direction, as in Makie."
_corners(::Any)::Int64 = Int64(24)
_corners(::Union{Cylinder, Cone})::Int64 = Int64(30)
"The shape itself; `mesh!` works out normals and texture coordinates."
normal_mesh(s::Solid) = s
uv_normal_mesh(s::Solid) = s
uv_mesh(s::Solid) = s

function _quad!(m::SolidMesh, a::Int64, b::Int64, c::Int64, d::Int64)
    for i in (a, b, c, a, c, d)
        push!(m.faces, i)
    end
    return nothing
end
_corner!(m::SolidMesh, p::_V3, n::_V3)::Int64 =
    (push!(m.points, p); push!(m.normals, n); Int64(length(m.points)))
_empty_solid() = SolidMesh(_V3[], _V3[], Int64[])

"Sphere from `n` by `n` points; Makie uses 24."
function _solid(s::Sphere, n::Int64)::SolidMesh
    m = _empty_solid()
    for j in 0:(n - 1), i in 0:(n - 1)
        t, p = pi * Float64(i) / Float64(n - 1), 2.0 * pi * Float64(j) / Float64(n - 1)
        d = (cos(p) * sin(t), sin(p) * sin(t), cos(t))
        _corner!(m, (s.center[1] + s.r * d[1], s.center[2] + s.r * d[2], s.center[3] + s.r * d[3]), d)
    end
    for j in 0:(n - 2), i in 1:(n - 1)
        a = i + j * n
        _quad!(m, a, a + 1, a + n + 1, a + n)
    end
    return m
end
function _solid(r::Rect3, ::Int64)::SolidMesh
    m = _empty_solid()
    o, w = _v3(r.origin), _v3(r.widths)
    for side in 1:6
        _box_side!(m, o, w, Int64(side))
    end
    return m
end
"Side 1 to 3 faces negative x, y, z; side 4 to 6 positive."
function _box_side!(m::SolidMesh, o::_V3, w::_V3, side::Int64)
    d = (side - 1) % 3 + 1
    up = side > 3
    s = up ? 1.0 : -1.0
    n = (d == 1 ? s : 0.0, d == 2 ? s : 0.0, d == 3 ? s : 0.0)
    e = up ? 1.0 : 0.0
    first = Int64(length(m.points) + 1)
    for (u, v) in ((0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0))
        q = d == 1 ? (e, u, v) : d == 2 ? (u, e, v) : (u, v, e)
        _corner!(m, (o[1] + q[1] * w[1], o[2] + q[2] * w[2], o[3] + q[3] * w[3]), n)
    end
    _quad!(m, first, first + 1, first + 2, first + 3)
    return nothing
end
"Cylinder (`tip = 1`) or cone (`tip = 0`) of radius 0.5 from z = 0 to z = 1."
function _round_solid(n::Int64, tip::Float64)::SolidMesh
    m = _empty_solid()
    slope = 0.5 * (1.0 - tip)
    l = hypot(1.0, slope)
    for k in 0:n
        c, s = cos(2.0 * pi * Float64(k) / Float64(n)), sin(2.0 * pi * Float64(k) / Float64(n))
        nn = (c / l, s / l, slope / l)
        _corner!(m, (0.5 * c, 0.5 * s, 0.0), nn)
        _corner!(m, (0.5 * tip * c, 0.5 * tip * s, 1.0), nn)
    end
    for k in 0:(n - 1)
        a = 2k + 1
        _quad!(m, a, a + 2, a + 3, a + 1)
    end
    for (z, r) in ((0.0, 0.5), (1.0, 0.5 * tip)) # end caps
        r == 0.0 && continue
        nn = (0.0, 0.0, z == 0.0 ? -1.0 : 1.0)
        mid = _corner!(m, (0.0, 0.0, z), nn)
        for k in 0:n
            a = 2.0 * pi * Float64(k) / Float64(n)
            i = _corner!(m, (r * cos(a), r * sin(a), z), nn)
            k > 0 && (push!(m.faces, mid); push!(m.faces, i - 1); push!(m.faces, i))
        end
    end
    return m
end
_solid(m::SolidMesh, ::Int64)::SolidMesh = m
_solid(t::Tessellation, ::Int64)::SolidMesh = _solid(t.shape, t.n)
_solid(c::Cylinder, n::Int64)::SolidMesh = _between(_round_solid(max(Int64(3), (n + 1) ÷ 2), 1.0), c.origin, c.extremity, c.r)
_solid(c::Cone, n::Int64)::SolidMesh = _between(_round_solid(max(Int64(3), (n + 1) ÷ 2), 0.0), c.origin, c.tip, c.r)
function _solid(p::Pyramid, ::Int64)::SolidMesh
    m, h = _empty_solid(), 0.5 * p.width
    top = (p.middle[1], p.middle[2], p.middle[3] + p.length)
    at(x::Float64, y::Float64) = (p.middle[1] + h * x, p.middle[2] + h * y, p.middle[3])
    ring = (at(1.0, -1.0), at(1.0, 1.0), at(-1.0, 1.0), at(-1.0, -1.0))
    for (k, d) in enumerate(((1.0, 0.0), (0.0, 1.0), (-1.0, 0.0), (0.0, -1.0)))
        n = _v3_normalize((d[1] * p.length, d[2] * p.length, p.width))
        for q in (top, ring[k], ring[k % 4 + 1])
            push!(m.faces, _corner!(m, q, n))
        end
    end
    first = Int64(length(m.points) + 1)
    for q in ring
        _corner!(m, q, (0.0, 0.0, -1.0))
    end
    _quad!(m, first, first + 1, first + 2, first + 3)
    return m
end
"The shape of radius 0.5 along z from 0 to 1, put between `a` and `b`."
function _between(m::SolidMesh, a::_V3, b::_V3, r::Float64)::SolidMesh
    d = _v3_sub(b, a)
    l = _v3_norm(d)
    w = _v3_normalize(d)
    u = w[1] != 0.0 || w[2] != 0.0 ? _v3_normalize((w[2], -w[1], 0.0)) : _v3_normalize((0.0, -w[3], w[2]))
    v = (w[2] * u[3] - w[3] * u[2], w[3] * u[1] - w[1] * u[3], w[1] * u[2] - w[2] * u[1])
    turn(x::Float64, y::Float64, z::Float64) =
        _v3_add(_v3_scale(x, u), _v3_add(_v3_scale(y, v), _v3_scale(z, w)))
    k = 2.0 * r
    return SolidMesh(
        _V3[_v3_add(a, turn(k * p[1], k * p[2], l * p[3])) for p in m.points],
        _V3[_v3_normalize(turn(n[1] / k, n[2] / k, n[3] / l)) for n in m.normals], m.faces,
    )
end
"Where on a picture each corner of a shape lies, from 0 to 1 (`texturecoordinates` in GeometryBasics)."
_picture_places(::Sphere, ::SolidMesh, n::Int64)::Vector{_Pt} = _Pt[
    (Float64(j) / Float64(n - 1), 1.0 - Float64(i) / Float64(n - 1)) for j in 0:(n - 1) for i in 0:(n - 1)
]
_picture_places(t::Tessellation, m::SolidMesh, ::Int64)::Vector{_Pt} = _picture_places(t.shape, m, t.n)
_picture_places(r::Rect3, m::SolidMesh, ::Int64)::Vector{_Pt} = _Pt[
    ((p[1] - r.origin[1]) / r.widths[1], (p[2] - r.origin[2]) / r.widths[2]) for p in m.points
]
_picture_places(shape, ::SolidMesh, ::Int64)::Vector{_Pt} =
    error("only a Sphere and a Rect3 can take a picture as `color`")

"A 3D shape as a mesh: `mesh!(ax, Rect3f(0, 0, 0, 1, 1, 1))`, `mesh!(ax, Sphere(Point3f(0), 1))`."
function mesh!(ax::Axis3, shape::Solid; color = nothing, uv_transform = automatic, kwargs...)::MeshBuffer3D
    m = _solid(shape, _corners(shape))
    b = mesh!(
        ax, Float64[p[1] for p in m.points], Float64[p[2] for p in m.points], Float64[p[3] for p in m.points],
        m.faces; color = _shape_color(shape, m, color, uv_transform), kwargs...,
    )
    b.nx, b.ny, b.nz = Float64[n[1] for n in m.normals], Float64[n[2] for n in m.normals], Float64[n[3] for n in m.normals]
    return b
end
_shape_color(shape, m, c, turns) = c
_shape_color(shape, m, c::AbstractMatrix, turns) =
    _pick_pixels(c, _picture_places(shape, m, _corners(shape)), turns, :rotr90)
"Many spheres are small on screen, so they get fewer corners."
_sphere_corners(count::Int64)::Int64 = count > 400 ? 8 : count > 60 ? 12 : 24
_marker_solid(s::Symbol, count::Int64)::SolidMesh = s === :Sphere ?
    _solid(Sphere((0.0, 0.0, 0.0), 1.0), _sphere_corners(count)) :
    error("meshscatter: marker must be :Sphere, a Sphere, a Rect3 or a SolidMesh")
_marker_solid(s::Solid, count::Int64)::SolidMesh = _solid(s, min(_corners(s), _sphere_corners(count) + 6))
_marker_solid(s::Sphere, count::Int64)::SolidMesh = _solid(s, _sphere_corners(count))

"Rotation that takes the z axis to the direction `d`."
function _z_rotation(d::_V3)::NTuple{3, _V3}
    l = sqrt(d[1]^2 + d[2]^2 + d[3]^2)
    l == 0.0 && return ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0))
    x, y, z = d[1] / l, d[2] / l, d[3] / l
    z < -0.9999999 && return ((1.0, 0.0, 0.0), (0.0, -1.0, 0.0), (0.0, 0.0, -1.0))
    k = 1.0 / (1.0 + z)
    return ((1.0 - k * x * x, -k * x * y, -x), (-k * x * y, 1.0 - k * y * y, -y), (x, y, z)) # columns
end
_turn3(a::Real)::NTuple{3, _V3} =
    (c = cos(Float64(a)); s = sin(Float64(a)); ((c, s, 0.0), (-s, c, 0.0), (0.0, 0.0, 1.0)))
_turn3(d::_P3)::NTuple{3, _V3} = _z_rotation(_v3(d))
_nth3(v::AbstractVector, i::Integer) = v[min(i, length(v))]
_nth3(v, i::Integer) = v
_size3(v::Real)::_V3 = (Float64(v), Float64(v), Float64(v))
_size3(v::_P3)::_V3 = _v3(v)
_size3(v::_P2)::_V3 = (Float64(v[1]), Float64(v[2]), 1.0) # as in Makie

_turned(R::NTuple{3, _V3}, p::_V3)::_V3 = (
    R[1][1] * p[1] + R[2][1] * p[2] + R[3][1] * p[3], R[1][2] * p[1] + R[2][2] * p[2] + R[3][2] * p[3],
    R[1][3] * p[1] + R[2][3] * p[2] + R[3][3] * p[3],
)

_empty_buffer(shading::Bool, diffuse, specular, shininess, transparent::Bool, st::PlotStyle, label) =
    MeshBuffer3D(
        Float64[], Float64[], Float64[], Float64[], Float64[], Float64[], Float64[], Float64[], Float64[],
        Float64[], Int64[], shading, _light3(diffuse), _light3(specular), Float64(shininess), transparent,
        st, _label!(st, label),
    )

"Add a copy of `m`, scaled, turned and moved, to a mesh."
function _add_solid!(b::MeshBuffer3D, m::SolidMesh, at::_V3, s::_V3, R::NTuple{3, _V3}, c::RGBA4)
    first = Int64(length(b.px))
    one(v) = (v < 0.0 ? -1.0 : 1.0) / max(abs(v), 1.0e-6)
    inv = (one(s[1]), one(s[2]), one(s[3]))
    for i in eachindex(m.points)
        p, n = m.points[i], m.normals[i]
        q = _turned(R, (p[1] * s[1], p[2] * s[2], p[3] * s[3]))
        o = _v3_normalize(_turned(R, (n[1] * inv[1], n[2] * inv[2], n[3] * inv[3])))
        push!(b.px, at[1] + q[1]); push!(b.py, at[2] + q[2]); push!(b.pz, at[3] + q[3])
        push!(b.nx, o[1]); push!(b.ny, o[2]); push!(b.nz, o[3])
        push!(b.r, c[1]); push!(b.g, c[2]); push!(b.b, c[3]); push!(b.a, c[4])
    end
    for f in m.faces
        push!(b.faces, first + f)
    end
    return nothing
end
function _push_mesh!(ax::Axis3, b::MeshBuffer3D)::MeshBuffer3D
    push!(ax.meshes, b)
    push!(ax.plot_order, (PLOT3D_MESH, Int64(length(ax.meshes))))
    return b
end

# ── meshscatter! ─────────────────────────────────────────────────────────────
"""
    meshscatter!(ax3, x, y, z; marker = :Sphere, markersize = 0.1, rotation = 0, color, ...)
    meshscatter!(ax3, points; ...)

A shaded 3D shape at every point. `marker` is `:Sphere`, a `Sphere`, a `Rect3` or a
`SolidMesh`; sizes are in data units, one number or three, for all points or for each. With
`transform_marker = false` the axis does not stretch the shapes, so spheres stay round.
"""
meshscatter!(ax::Axis3, p::AbstractVector{<:_P3}; kwargs...) =
    meshscatter!(ax, _xs3(p), _ys3(p), _zs3(p); kwargs...)
function meshscatter!(
    ax::Axis3, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, z::AbstractVector{<:Real};
    marker = :Sphere,
    markersize = 0.1,
    rotation = 0.0,
    color = nothing,
    shading = true,
    diffuse = DEFAULT_DIFFUSE,
    specular = DEFAULT_SPECULAR,
    shininess::Real = DEFAULT_SHININESS,
    backlight::Real = 0.0,
    transparency::Bool = false,
    matcap = nothing,
    interpolate = nothing,
    transform_marker::Bool = true,
    uv_transform = automatic,
    label = "",
    kwargs...,
)::MeshBuffer3D
    st = _style(ax, :MeshScatter; kwargs...)
    picture = color isa AbstractMatrix && !(marker isa Symbol)
    _cycle!(ax.flat, :MeshScatter, st, color isa Unset)
    c, cols = _plot_colors!(ax, :MeshScatter, false, st, picture ? nothing : color)
    b = _empty_buffer(
        _shading_bool(shading), diffuse, specular, shininess, transparency || st.cmap.alpha < 1.0, st, label,
    )
    b.backlight, b.matcap = Float64(backlight), _picture(matcap)
    b.symbol = LEGEND_ELEM_MESHSCATTER
    m = _marker_solid(marker, Int64(length(x)))
    for i in eachindex(x)
        p = (Float64(x[i]), Float64(y[i]), Float64(z[i]))
        isfinite(p[1] + p[2] + p[3]) || continue
        _add_solid!(b, m, p, _size3(_nth3(markersize, i)), _turn3(_nth3(rotation, i)), _each_or(cols, i, c))
        transform_marker || push!(b.centers, p)
    end
    if picture
        _, own = _plot_colors!(ax, :MeshScatter, false, st, _shape_color(marker, m, color, uv_transform))
        for i in eachindex(b.r)
            b.r[i], b.g[i], b.b[i], b.a[i] = own[(i - 1) % length(own) + 1]
        end
    end
    return _push_mesh!(ax, b)
end

# ── arrows3d! ────────────────────────────────────────────────────────────────
"""
    arrows3d!(ax3, points, directions; shaftradius = 0.05, tipradius = 0.15, tiplength = 0.4,
              lengthscale = 1, normalize = false, align = :tail, color = :black, tipcolor, shaftcolor, ...)
    arrows3d!(ax3, x, y, z, u, v, w; ...)

Arrows made of a cylinder and a cone. Radii and lengths are fractions of the size of the
data, unless `markerscale` is given.
"""
arrows3d!(ax::Axis3, p::AbstractVector{<:_P3}, d::AbstractVector{<:_P3}; kwargs...) =
    arrows3d!(ax, _xs3(p), _ys3(p), _zs3(p), _xs3(d), _ys3(d), _zs3(d); kwargs...)
function arrows3d!(
    ax::Axis3, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, z::AbstractVector{<:Real},
    u::AbstractVector{<:Real}, v::AbstractVector{<:Real}, w::AbstractVector{<:Real};
    color = :black,
    tailcolor = nothing,
    shaftcolor = nothing,
    tipcolor = nothing,
    tailradius::Real = 0.15,
    taillength::Real = 0.0,
    shaftradius::Real = 0.05,
    shaftlength = automatic,
    minshaftlength::Real = 0.6,
    maxshaftlength::Real = Inf,
    tipradius::Real = 0.15,
    tiplength::Real = 0.4,
    markerscale = automatic,
    quality::Integer = 32,
    lengthscale = 1.0,
    normalize::Bool = false,
    align = :tail,
    argmode::Symbol = :direction,
    shading = true,
    diffuse = DEFAULT_DIFFUSE,
    specular = DEFAULT_SPECULAR,
    shininess::Real = DEFAULT_SHININESS,
    backlight::Real = 0.0,
    transparency::Bool = false,
    tail = nothing,
    shaft = nothing,
    tip = nothing,
    matcap = nothing,
    label = "",
    kwargs...,
)::Arrows3D
    from, dir = _V3[], _V3[]
    lo, hi = (Inf, Inf, Inf), (-Inf, -Inf, -Inf)
    shift = align === :center ? 0.5 : (align === :tip || align === :head) ? 1.0 :
        align isa Real ? Float64(align) : 0.0
    for i in eachindex(x)
        p = (Float64(x[i]), Float64(y[i]), Float64(z[i]))
        d = (Float64(u[i]), Float64(v[i]), Float64(w[i]))
        argmode === :endpoint && (d = _v3_sub(d, p))
        l = _v3_norm(d)
        s = _nth3(lengthscale, i) / (normalize && l > 0.0 ? l : 1.0)
        d = (s * d[1], s * d[2], s * d[3])
        argmode === :endpoint ||
            (p = (p[1] - shift * d[1], p[2] - shift * d[2], p[3] - shift * d[3]))
        push!(from, p)
        push!(dir, d)
        q = _v3_add(p, d)
        lo = (min(lo[1], p[1], q[1]), min(lo[2], p[2], q[2]), min(lo[3], p[3], q[3]))
        hi = (max(hi[1], p[1], q[1]), max(hi[2], p[2], q[2]), max(hi[3], p[3], q[3]))
    end
    st = _style(ax, :Arrows3D; kwargs...)
    _cycle!(ax.flat, :Arrows3D, st, false)
    c, cols = _plot_colors!(ax, :Arrows3D, false, st, color)
    each = isempty(cols) ? fill(c, length(from)) : cols
    part(o) = o === nothing ? each :
        (r = _plot_colors!(ax, :Arrows3D, false, copy_style(st), o); isempty(r[2]) ? fill(r[1], length(from)) : r[2])
    b = _empty_buffer(
        _shading_bool(shading), diffuse, specular, shininess, transparency || st.cmap.alpha < 1.0, st, label,
    )
    b.backlight, b.matcap = Float64(backlight), _picture(matcap)
    b.bounds = (lo[1], hi[1], lo[2], hi[2], lo[3], hi[3]) # the ends count, not the shapes
    p = Arrows3D(
        from, dir, part(tailcolor), part(shaftcolor), part(tipcolor), Float64(tailradius),
        Float64(taillength), Float64(shaftradius), _or(shaftlength, NaN), Float64(minshaftlength),
        Float64(maxshaftlength), Float64(tipradius), Float64(tiplength), _or(markerscale, NaN),
        Int64(quality), _part_solid(tail), _part_solid(shaft), _part_solid(tip), b,
    )
    push!(ax.arrows, p)
    push!(ax.plot_order, (PLOT3D_ARROWS, Int64(length(ax.arrows))))
    return p
end

"""
The shapes of the arrows. Makie sizes them in the drawn box, where the axis has its final
proportions, so this needs the camera. The result is in data units like any other mesh.
"""
function _arrow_mesh(p::Arrows3D, cam::Camera3D)::MeshBuffer3D
    o, m = p.buffer, cam.model_scales
    b = MeshBuffer3D(
        Float64[], Float64[], Float64[], Float64[], Float64[], Float64[], Float64[], Float64[], Float64[],
        Float64[], Int64[], o.shading, o.diffuse, o.specular, o.shininess, o.transparency, o.style,
        o.label, o.bounds, o.backlight, o.matcap, o.symbol,
    )
    size = _v3_norm((
        m[1] * (o.bounds[2] - o.bounds[1]), m[2] * (o.bounds[4] - o.bounds[3]),
        m[3] * (o.bounds[6] - o.bounds[5]),
    ))
    k = isnan(p.markerscale) ? (size > 0.0 ? size : 1.0) : p.markerscale
    rod, cone = _round_solid(p.quality, 1.0), _round_solid(p.quality, 0.0)
    fixed = k * (p.taillength + p.tiplength)
    start = model_point_3d(cam, 0.0, 0.0, 0.0)
    for i in eachindex(p.from)
        d = (m[1] * p.dir[i][1], m[2] * p.dir[i][2], m[3] * p.dir[i][3])
        l = _v3_norm(d)
        (l > 0.0 && isfinite(l)) || continue
        shaft = isnan(p.shaftlength) ? clamp(l - fixed, k * p.minshaft, k * p.maxshaft) : k * p.shaftlength
        s = l / (shaft + fixed)
        n = (d[1] / l, d[2] / l, d[3] / l)
        R = _z_rotation(n)
        q = model_point_3d(cam, p.from[i][1], p.from[i][2], p.from[i][3])
        at = 0.0
        for part in 1:3
            len = s * (part == 1 ? k * p.taillength : part == 2 ? shaft : k * p.tiplength)
            r = s * k * (part == 1 ? p.tailradius : part == 2 ? p.shaftradius : p.tipradius)
            c = part == 1 ? p.tailcolors : part == 2 ? p.shaftcolors : p.tipcolors
            len > 0.0 || continue
            own = part == 1 ? p.tail : part == 2 ? p.shaft : p.tip
            _add_solid!(
                b, !isempty(own.points) ? own : part == 3 ? cone : rod, (q[1] + at * n[1], q[2] + at * n[2], q[3] + at * n[3]),
                (2.0 * r, 2.0 * r, len), R, c[min(i, length(c))],
            )
            at += len
        end
    end
    for i in eachindex(b.px)
        b.px[i], b.nx[i] = (b.px[i] - start[1]) / m[1], b.nx[i] * m[1]
        b.py[i], b.ny[i] = (b.py[i] - start[2]) / m[2], b.ny[i] * m[2]
        b.pz[i], b.nz[i] = (b.pz[i] - start[3]) / m[3], b.nz[i] * m[3]
    end
    return b
end
attr_convert(::Val{:Shape}, s::Solid)::ShapeMesh =
    (m = _solid(s, _corners(s)); ShapeMesh(m.points, m.normals, m.faces, Float64[]))
"The eight corners of the box around a shape."
function _box_solid(m::SolidMesh)::SolidMesh
    x = isempty(m.points) ? (-0.5, 0.5, -0.5, 0.5, 0.0, 1.0) : _with_points((Inf, -Inf, Inf, -Inf, Inf, -Inf), m.points)
    pts = _V3[(a, b, c) for a in (x[1], x[2]) for b in (x[3], x[4]) for c in (x[5], x[6])]
    return SolidMesh(pts, copy(pts), Int64[])
end
function _with_points(b::NTuple{6, Float64}, pts::Vector{_V3})::NTuple{6, Float64}
    for p in pts
        b = _with_bounds(b..., (p[1], p[1], p[2], p[2], p[3], p[3]))
    end
    return b
end
"Limits with the shapes of the arrows, as `boundingbox` counts them for the camera of an `LScene`."
function _with_arrow_shapes(l::NTuple{6, Float64}, ax::Axis3, cam::Camera3D)::NTuple{6, Float64}
    for a in ax.arrows
        a.visible || continue
        b = _in_place(_arrow_mesh(
            Arrows3D(
                a.from, a.dir, a.tailcolors, a.shaftcolors, a.tipcolors, a.tailradius, a.taillength, a.shaftradius,
                a.shaftlength, a.minshaft, a.maxshaft, a.tipradius, a.tiplength, a.markerscale, a.quality,
                _box_solid(a.tail), _box_solid(a.shaft), _box_solid(a.tip), getfield(a, :buffer),
            ), cam,
        ))
        l = _update_3d_extrema(l..., b.px, b.py, b.pz)
    end
    return l
end
_part_solid(::Unset)::SolidMesh = _empty_solid()
_part_solid(s)::SolidMesh = _solid(s, _corners(s))
"Old name; draws `arrows3d!` in a 3D axis."
arrows!(ax::Axis3, args::Vararg{Any, N}; kwargs...) where {N} = arrows3d!(ax, args...; kwargs...)

# ── voxels! ──────────────────────────────────────────────────────────────────
_ends(v::ClosedInterval, ::Int64) = (Float64(v.left), Float64(v.right))
_ends(v::Tuple{Real, Real}, ::Int64) = (Float64(v[1]), Float64(v[2]))
_ends(v::AbstractVector{<:Real}, ::Int64) = (Float64(v[1]), Float64(v[end]))
_ends(::Nothing, n::Int64) = (-0.5 * Float64(n), 0.5 * Float64(n))

"""
    voxels!(ax3, [x, y, z,] values; is_air = isnan, gap = 0, colormap, colorrange, color, ...)

One colored cube per entry of a 3D array. Entries for which `is_air` is true stay empty.
"""
voxels!(ax::Axis3, v::AbstractArray{<:Real, 3}; is_air::F = isnan, kwargs...) where {F <: Function} =
    _voxels!(ax, nothing, nothing, nothing, v, is_air; kwargs...)
voxels!(ax::Axis3, x, y, z, v::AbstractArray{<:Real, 3}; is_air::F = isnan, kwargs...) where {F <: Function} =
    _voxels!(ax, x, y, z, v, is_air; kwargs...)
function _voxels!(
    ax::Axis3, x, y, z, v::AbstractArray{<:Real, 3}, is_air::F;
    gap::Real = 0.0,
    color = nothing,
    shading = true,
    diffuse = DEFAULT_DIFFUSE,
    specular = DEFAULT_SPECULAR,
    shininess::Real = DEFAULT_SHININESS,
    backlight::Real = 0.0,
    transparency::Bool = false,
    label = "",
    interpolate = nothing,
    uvmap = nothing,
    uv_transform = nothing,
    kwargs...,
)::MeshBuffer3D where {F <: Function}
    uvmap === nothing || # `uv_transform` only turns such pictures
        error("voxels: pictures on the cubes are not supported")
    nx, ny, nz = Int64(size(v, 1)), Int64(size(v, 2)), Int64(size(v, 3))
    ex, ey, ez = _ends(x, nx), _ends(y, ny), _ends(z, nz)
    values = Vector{Float64}(undef, nx * ny * nz)
    solid = fill(false, nx * ny * nz)
    lo, hi = Inf, -Inf
    for i in 1:(nx * ny * nz)
        values[i] = Float64(v[i])
        solid[i] = !is_air(v[i])
        solid[i] && isfinite(values[i]) && ((lo, hi) = (min(lo, values[i]), max(hi, values[i])))
    end
    ids = eltype(v) === UInt8
    ids && ((lo, hi) = (1.0, 255.0))
    st = _style(ax, :Voxels; kwargs...)
    _cycle!(ax.flat, :Voxels, st, false)
    st.cmap = _with_range(st.cmap, Float64[lo, hi])
    lo, hi, alpha = st.cmap.lo, st.cmap.hi, st.cmap.alpha
    c, cols = _plot_colors!(ax, :Voxels, false, copy_style(st), color === nothing ? :black : color)
    b = _empty_buffer(
        _shading_bool(shading), diffuse, specular, shininess, transparency || alpha < 1.0, st, label,
    )
    b.backlight = Float64(backlight)
    step = ((ex[2] - ex[1]) / nx, (ey[2] - ey[1]) / ny, (ez[2] - ez[1]) / nz)
    g = Float64(gap)
    w = (step[1] - g, step[2] - g, step[3] - g)
    slo, shi = _apply_scale(st.cmap.scale, lo), _apply_scale(st.cmap.scale, hi)
    colors = fill(CLEAR, nx * ny * nz)
    for i in 1:(nx * ny * nz)
        solid[i] || continue
        # Makie sorts values into 253 steps
        id = ids ? values[i] : floor(clamp(
            2.0 + 252.99998 * (_apply_scale(st.cmap.scale, values[i]) - slo) / max(shi - slo, 1.0e-300), 1.0, 255.0,
        ))
        colors[i] = color === nothing ? _voxel_color(st.cmap, id, values[i]) :
            isempty(cols) ? c : Int64(id) <= length(cols) ? cols[Int64(id)] : CLEAR
    end
    hide = g == 0.0 && alpha >= 1 && !transparency
    off = (Int64(1), nx, nx * ny)
    one_side = _empty_solid()
    R = _turn3(0.0)
    for kz in 1:nz, ky in 1:ny, kx in 1:nx
        i = kx + (ky - 1) * nx + (kz - 1) * nx * ny
        solid[i] || continue
        col = colors[i]
        at = (
            ex[1] + step[1] * (kx - 0.5) - 0.5 * w[1], ey[1] + step[2] * (ky - 0.5) - 0.5 * w[2],
            ez[1] + step[3] * (kz - 0.5) - 0.5 * w[3],
        )
        here, count = (kx, ky, kz), (nx, ny, nz)
        empty!(one_side.points); empty!(one_side.normals); empty!(one_side.faces)
        for side in 1:6
            d = (side - 1) % 3 + 1
            next = here[d] + (side > 3 ? 1 : -1)
            if hide && col[4] == 1.0 && 1 <= next <= count[d] # nobody sees a side between two solid cubes
                colors[i + (side > 3 ? off[d] : -off[d])][4] == 1.0 && continue
            end
            _box_side!(one_side, (0.0, 0.0, 0.0), (1.0, 1.0, 1.0), Int64(side))
        end
        isempty(one_side.faces) || _add_solid!(b, one_side, at, w, R, col)
    end
    b.bounds = (min(ex...), max(ex...), min(ey...), max(ey...), min(ez...), max(ez...))
    return _push_mesh!(ax, b)
end

"Values outside the limits get the clip colors, if there are any."
function _voxel_color(m::ColorMap, id::Float64, v::Float64)::RGBA4
    m.has_lowclip && v < m.lo && return m.lowclip
    m.has_highclip && v > m.hi && return m.highclip
    return _faded(sample_colormap(m.spec, (id - 1.0) / 254.0, 0.0, 1.0), m.alpha)
end

# ── volumeslices! ────────────────────────────────────────────────────────────
"""
    volumeslices!(ax3, x, y, z, volume; xy_index = 1, xz_index = 1, yz_index = 1,
                  bbox_visible = true, bbox_color, colormap, colorrange, ...)

Three heatmaps through a 3D array, one for each pair of axes.
"""
volumeslices!(ax::Axis3, v::AbstractArray{<:Real, 3}; kwargs...) =
    volumeslices!(ax, 1:size(v, 1), 1:size(v, 2), 1:size(v, 3), v; kwargs...)
function volumeslices!(
    ax::Axis3, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, z::AbstractVector{<:Real},
    v::AbstractArray{<:Real, 3};
    xy_index::Integer = 1,
    xz_index::Integer = 1,
    yz_index::Integer = 1,
    bbox_visible::Bool = true,
    bbox_color = (0.5, 0.5, 0.5, 0.5),
    interpolate = nothing,
    label = "",
    kwargs...,
)::MeshBuffer3D
    nx, ny, nz = Int64(size(v, 1)), Int64(size(v, 2)), Int64(size(v, 3))
    (length(x) == nx && length(y) == ny && length(z) == nz) ||
        error("volumeslices: x, y and z need one value per entry of the volume")
    lo, hi = Inf, -Inf
    for q in v
        isfinite(q) && ((lo, hi) = (min(lo, Float64(q)), max(hi, Float64(q))))
    end
    st = _style(ax, :VolumeSlices; kwargs...)
    _cycle!(ax.flat, :VolumeSlices, st, false)
    st.cmap = _with_range(st.cmap, Float64[lo, hi])
    b = _empty_buffer(false, 1.0, 0.0, 1.0, st.cmap.alpha < 1.0, st, label)
    c1, c2, c3 = _f64vec(x), _f64vec(y), _f64vec(z)
    e1, e2, e3 = _cell_edges(c1), _cell_edges(c2), _cell_edges(c3)
    for plane in 1:3
        p, q = plane == 1 ? (e2, e3) : plane == 2 ? (e1, e3) : (e1, e2)
        k = Int64(plane == 1 ? yz_index : plane == 2 ? xz_index : xy_index)
        level = (plane == 1 ? c1 : plane == 2 ? c2 : c3)[k]
        for j in 1:(length(q) - 1), i in 1:(length(p) - 1)
            value = Float64(plane == 1 ? v[k, i, j] : plane == 2 ? v[i, k, j] : v[i, j, k])
            c = map_color(st.cmap, value)
            c[4] > 0.0 || continue
            first = Int64(length(b.px))
            for (s, t) in ((p[i], q[j]), (p[i + 1], q[j]), (p[i + 1], q[j + 1]), (p[i], q[j + 1]))
                r = plane == 1 ? (level, s, t) : plane == 2 ? (s, level, t) : (s, t, level)
                push!(b.px, r[1]); push!(b.py, r[2]); push!(b.pz, r[3])
                push!(b.r, c[1]); push!(b.g, c[2]); push!(b.b, c[3]); push!(b.a, c[4])
            end
            for o in (1, 2, 3, 1, 3, 4)
                push!(b.faces, first + o)
            end
        end
    end
    b.bounds = (_extrema_finite(c1)..., _extrema_finite(c2)..., _extrema_finite(c3)...) # as in Makie
    _push_mesh!(ax, b)
    bbox_visible && _box_lines!(ax, c1, c2, c3, _color(bbox_color))
    return b
end
function _cell_edges(c::Vector{Float64})::Vector{Float64}
    n = length(c)
    n == 1 && return Float64[c[1] - 0.5, c[1] + 0.5]
    out = Vector{Float64}(undef, n + 1)
    for i in 2:n
        out[i] = 0.5 * (c[i - 1] + c[i])
    end
    out[1], out[n + 1] = 2.0 * c[1] - out[2], 2.0 * c[n] - out[n]
    return out
end
function _box_lines!(ax::Axis3, x::Vector{Float64}, y::Vector{Float64}, z::Vector{Float64}, c::RGBA4)
    lx, ly, lz = Float64[], Float64[], Float64[]
    a, b = (x[1], y[1], z[1]), (x[end], y[end], z[end])
    for d in 1:3, s in (false, true), t in (false, true)
        for e in (false, true)
            q = d == 1 ? (e, s, t) : d == 2 ? (s, e, t) : (s, t, e)
            push!(lx, q[1] ? b[1] : a[1]); push!(ly, q[2] ? b[2] : a[2]); push!(lz, q[3] ? b[3] : a[3])
        end
        push!(lx, NaN); push!(ly, NaN); push!(lz, NaN)
    end
    return lines!(ax, lx, ly, lz; color = c)
end

# ── contour3d! ───────────────────────────────────────────────────────────────
"""
    contour3d!(ax3, x, y, z; levels = 5, color, colormap, linewidth = 1, ...)

Contour lines of a surface, each drawn at its own height.
"""
contour3d!(ax::Axis3, z::AbstractMatrix{<:Real}; kwargs...) =
    contour3d!(ax, 1:size(z, 1), 1:size(z, 2), z; kwargs...)
function contour3d!(
    ax::Axis3, xs::AbstractVector{<:Real}, ys::AbstractVector{<:Real}, z::AbstractMatrix{<:Real};
    levels::Union{Integer, AbstractVector{<:Real}} = 5,
    color = nothing,
    linewidth::_RealOrVec = 1.0,
    linestyle = automatic,
    labels::Bool = false,
    labelposition = 0.0,
    labelsize::Real = 10.0,
    labelcolor = nothing,
    labelfont = :regular,
    labelformatter = contour_label_formatter,
    labelpadding::Real = 5.0,
    isorange = nothing,
    label = "",
    kwargs...,
)::LineBuffer3D
    xv, yv, zv = _f64vec(xs), _f64vec(ys), _flat(z)
    nx, ny = Int64(size(z, 1)), Int64(size(z, 2))
    lo, hi = _extrema_finite(zv)
    hs = _levels(levels, lo, hi)
    st = _style(ax, :Contour3d; kwargs...)
    st.cmap = _with_range(st.cmap, zv)
    each = _level_colors(ax, :Contour3d, st, color, hs)
    lx, ly, lz, cols = Float64[], Float64[], Float64[], RGBA4[]
    widths, each_width = Float64[], _each(linewidth)
    starts, texts, tcols, places = Int64[], String[], RGBA4[], Float64[]
    for (k, h) in enumerate(hs)
        c = each[k]
        lines = contour_lines(xv, yv, zv, nx, ny, h)
        labels && _line_positions!(places, labelposition, k, length(hs), lines)
        for line in lines
            push!(starts, Int64(length(lx) + 1))
            for p in line
                push!(lx, p[1]); push!(ly, p[2]); push!(lz, h); push!(cols, c)
            end
            push!(lx, NaN); push!(ly, NaN); push!(lz, NaN); push!(cols, c)
            if labels
                push!(texts, String(labelformatter(h)))
                push!(tcols, labelcolor isa Unset ? c : _part_color(ax, :Contour3d, :labelcolor, st, labelcolor, c))
            end
        end
        length(each_width) > 1 && while length(widths) < length(lx)
            push!(widths, each_width[k])
        end
    end
    p = lines!(ax, lx, ly, lz; color = cols, linewidth = each_width[1], linestyle, label)
    p.plot.linewidths = widths
    p.plot.style = st
    p.plot.colormap, p.plot.colorrange_min, p.plot.colorrange_max = st.cmap.spec, st.cmap.lo, st.cmap.hi
    labels && push!(getfield(p, :labels), LineLabels(
        Int64(1), starts, texts, tcols, Float64(labelsize), _text_font(ax, labelfont), Float64(labelpadding), places,
    ))
    return p
end

# ── streamplot! in 3D ────────────────────────────────────────────────────────
_at_point3(f::F, p::_V3) where {F <: Function} =
    applicable(f, Point3f(0, 0, 0)) ? f(Point3d(p[1], p[2], p[3])) : f(p[1], p[2], p[3])

"""
    streamplot!(ax3, f, xspan, yspan, zspan; gridsize = (32, 32, 32), stepsize = 0.01,
                maxsteps = 500, density = 1, arrow_size, ...)

Stream lines of a 3D vector field; `f` takes a point or three numbers and returns a `Point3`.
"""
streamplot!(ax::Axis3, f::F, x, y, z; kwargs...) where {F <: Function} =
    _streamplot3!(ax, f, _ends(x, Int64(0)), _ends(y, Int64(0)), _ends(z, Int64(0)); kwargs...)
streamplot!(ax::Axis3, f::F, r::Rect3; kwargs...) where {F <: Function} = _streamplot3!(
    ax, f, _span3(r, 1), _span3(r, 2), _span3(r, 3); kwargs...,
)
_span3(r::Rect3, d::Int64) = (r.origin[d], r.origin[d] + r.widths[d])
function _streamplot3!(
    ax::Axis3, f::F, ex::NTuple{2, Float64}, ey::NTuple{2, Float64}, ez::NTuple{2, Float64};
    stepsize::Real = 0.01,
    gridsize = (32, 32, 32),
    maxsteps::Integer = 500,
    density::Real = 1.0,
    arrow_size = automatic,
    quality::Integer = 16,
    color = nothing,
    linewidth = nothing,
    label = "",
    kwargs...,
)::LineBuffer3D where {F <: Function}
    n = length(gridsize) == 3 ? (Int64(gridsize[1]), Int64(gridsize[2]), Int64(gridsize[3])) :
        (Int64(gridsize[1]), Int64(gridsize[2]), Int64(gridsize[1]))
    lo, hi = (ex[1], ey[1], ez[1]), (ex[2], ey[2], ez[2])
    s = ((hi[1] - lo[1]) / n[1], (hi[2] - lo[2]) / n[2], (hi[3] - lo[3]) / n[3])
    free = fill(true, n[1] * n[2] * n[3])
    cell(i::NTuple{3, Int64}) = i[1] + (i[2] - 1) * n[1] + (i[3] - 1) * n[1] * n[2]
    lx, ly, lz, lv = Float64[], Float64[], Float64[], Float64[]
    at, dir, av = _V3[], _V3[], Float64[]
    phi = 1.2207440846057596
    visited, k = 0, 0
    wanted = Float64(length(free)) * min(1.0, Float64(density))
    while Float64(visited) < wanted
        t = (
            (0.5 + Float64(k) / phi) % 1.0, (0.5 + Float64(k) / phi^2) % 1.0, (0.5 + Float64(k) / phi^3) % 1.0,
        )
        start = (
            clamp(Int64(ceil(t[1] * n[1])), Int64(1), n[1]), clamp(Int64(ceil(t[2] * n[2])), Int64(1), n[2]),
            clamp(Int64(ceil(t[3] * n[3])), Int64(1), n[3]),
        )
        k += 1
        free[cell(start)] || continue
        p0 = (lo[1] + (start[1] - 0.5) * s[1], lo[2] + (start[2] - 0.5) * s[2], lo[3] + (start[3] - 0.5) * s[3])
        q = _v3(_at_point3(f, p0))
        l = _v3_norm(q)
        push!(at, p0); push!(dir, q); push!(av, l)
        free[cell(start)] = false
        visited += 1
        for d in (-1.0, 1.0)
            p, here = p0, start
            push!(lx, NaN); push!(ly, NaN); push!(lz, NaN); push!(lv, l)
            push!(lx, p[1]); push!(ly, p[2]); push!(lz, p[3]); push!(lv, l)
            steps = 1
            while steps < maxsteps
                g = _v3(_at_point3(f, p))
                m = _v3_norm(g)
                h = d * Float64(stepsize) / m
                p = (p[1] + h * g[1], p[2] + h * g[2], p[3] + h * g[3])
                (lo[1] <= p[1] <= hi[1] && lo[2] <= p[2] <= hi[2] && lo[3] <= p[3] <= hi[3]) || break
                next = (
                    min(Int64(floor((p[1] - lo[1]) / s[1])) + 1, n[1]),
                    min(Int64(floor((p[2] - lo[2]) / s[2])) + 1, n[2]),
                    min(Int64(floor((p[3] - lo[3]) / s[3])) + 1, n[3]),
                )
                if next != here
                    free[cell(next)] || break
                    free[cell(next)] = false
                    visited += 1
                    here = next
                end
                push!(lx, p[1]); push!(ly, p[2]); push!(lz, p[3]); push!(lv, m)
                steps += 1
            end
        end
    end
    size = arrow_size isa Unset ?
        0.2 * min(hi[1] - lo[1], hi[2] - lo[2], hi[3] - lo[3]) / Float64(min(n[1], n[2], n[3])) : arrow_size
    cone = _round_solid(Int64(quality), 0.0)
    if color === nothing
        cones = meshscatter!(ax, at; marker = cone, markersize = size, rotation = dir, color = av, kwargs...)
        l = lines!(ax, lx, ly, lz; color = lv, linewidth, label, kwargs...)
        push!(_move_style(l).parts, _move_style(cones))
        return l
    end
    cones = meshscatter!(ax, at; marker = cone, markersize = size, rotation = dir, color, kwargs...)
    l = lines!(ax, lx, ly, lz; color, linewidth, label, kwargs...)
    push!(_move_style(l).parts, _move_style(cones))
    return l
end

export SolidMesh, arrows3d!, voxels!, volumeslices!, contour3d!, meshscatter!
