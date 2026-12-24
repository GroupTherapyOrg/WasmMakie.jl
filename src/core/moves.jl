# Moving plots after they are made: `translate!`, `scale!`, `rotate!`, `origin!` and `transform!`
# (Makie v0.24.17 src/layouting/transformation.jl). License: MIT (see VENDORED.md).
#
# Upstream every plot has an observable model matrix. Here the plot's style holds the four parts,
# and drawing and limits apply them. In an `Axis` z decides which plot is drawn on top.

"Modes of the functions that move plots: replace the value, or add to it."
struct Absolute end
struct Accum end

"A rotation: `Quaternion(x, y, z, w)`, see [`qrotation`](@ref)."
struct Quaternion
    data::NTuple{4, Float64}
end
Quaternion(x::Real, y::Real, z::Real, w::Real) = Quaternion((Float64(x), Float64(y), Float64(z), Float64(w)))
const Quaternionf = Quaternion
Base.getindex(q::Quaternion, i::Integer) = q.data[i]
Base.:(==)(a::Quaternion, b::Quaternion) = a.data == b.data
function Base.:*(a::Quaternion, b::Quaternion)
    x1, y1, z1, w1 = a.data
    x2, y2, z2, w2 = b.data
    return Quaternion((
        w1 * x2 + x1 * w2 + y1 * z2 - z1 * y2, w1 * y2 - x1 * z2 + y1 * w2 + z1 * x2,
        w1 * z2 + x1 * y2 - y1 * x2 + z1 * w2, w1 * w2 - x1 * x2 - y1 * y2 - z1 * z2,
    ))
end
"The rotation by `angle` radians around `axis`."
function qrotation(axis, angle::Real)::Quaternion
    a = _v3_normalize((Float64(axis[1]), Float64(axis[2]), Float64(axis[3])))
    s = sin(0.5 * Float64(angle))
    return Quaternion((a[1] * s, a[2] * s, a[3] * s, cos(0.5 * Float64(angle))))
end
"The rotation that turns direction `u` into `v`."
function _rotation_between(u::_V3, v::_V3)::Quaternion
    u, v = _v3_normalize(u), _v3_normalize(v)
    k = _v3_dot(u, v)
    if k < -1.0 + 1.0e-12 # opposite: half a turn around any axis across them
        c = abs(u[1]) < 0.9 ? (1.0, 0.0, 0.0) : (0.0, 1.0, 0.0)
        a = _v3_normalize(_v3_cross(u, c))
        return Quaternion((a[1], a[2], a[3], 0.0))
    end
    c = _v3_cross(u, v)
    n = sqrt(c[1]^2 + c[2]^2 + c[3]^2 + (1.0 + k)^2)
    return Quaternion((c[1] / n, c[2] / n, c[3] / n, (1.0 + k) / n))
end
_as_rotation(q::Quaternion)::Quaternion = q
_as_rotation(angle::Real)::Quaternion = qrotation((0.0, 0.0, 1.0), angle)
_as_rotation(v::_P3)::Quaternion =
    _rotation_between((0.0, 0.0, 1.0), (Float64(v[1]), Float64(v[2]), Float64(v[3])))
_as_rotation(t::Tuple{_P3, Real})::Quaternion = qrotation(t[1], t[2])
_as_rotation(t::Tuple{Union{Quaternion, Real, _P3}})::Quaternion = _as_rotation(t[1])
_as_rotation(t::NTuple{4, Real})::Quaternion = Quaternion(t...)

const Movable = Union{AnyPlot, Plot3D}
_move_style(p::Union{AnyPlot, MeshBuffer3D})::PlotStyle = getfield(p, :style)
_move_style(p::Union{LineBuffer3D, ScatterBuffer3D})::PlotStyle = getfield(getfield(p, :plot), :style)
_move_style(p::Arrows3D)::PlotStyle = getfield(getfield(p, :buffer), :style)

function _set_move!(p::Movable, nt::NamedTuple)
    st = _move_style(p)
    st.move = _with_fields(st.move, nt)
    st.moved = true
    for part in st.parts
        part.move, part.moved = st.move, true
    end
    return nothing
end
_xyz(v, rest::Float64)::_V3 = (
    Float64(v[1]), length(v) > 1 ? Float64(v[2]) : rest, length(v) > 2 ? Float64(v[3]) : rest,
)

"""
    translate!([Accum], plot, x, y, z)
    scale!([Accum], plot, x, y, z)
    rotate!([Accum], plot, angle)
    rotate!([Accum], plot, axis, angle)
    origin!([Accum], plot, x, y, z)

Move, stretch or turn a plot, or set the point around which it is stretched and turned. In an
`Axis`, plots with a higher `z` are drawn on top: `translate!(plot, 0, 0, 1)`. `Accum` adds to
what is there instead of replacing it.
"""
translate!(::Type{Absolute}, p::Movable, v::VecTypes) = _set_move!(p, (; t = _xyz(v, 0.0)))
translate!(::Type{Accum}, p::Movable, v::VecTypes) =
    _set_move!(p, (; t = _v3_add(_move_style(p).move.t, _xyz(v, 0.0))))
scale!(::Type{Absolute}, p::Movable, v::VecTypes) = _set_move!(p, (; s = _xyz(v, 1.0)))
function scale!(::Type{Accum}, p::Movable, v::VecTypes)
    a, b = _move_style(p).move.s, _xyz(v, 1.0)
    return _set_move!(p, (; s = (a[1] * b[1], a[2] * b[2], a[3] * b[3])))
end
origin!(::Type{Absolute}, p::Movable, v::VecTypes) = _set_move!(p, (; o = _xyz(v, 0.0)))
origin!(::Type{Accum}, p::Movable, v::VecTypes) =
    _set_move!(p, (; o = _v3_add(_move_style(p).move.o, _xyz(v, 0.0))))
for f in (:translate!, :scale!, :origin!)
    @eval begin
        $f(::Type{T}, p::Movable, x::Real, rest::Vararg{Real, N}) where {T, N} = $f(T, p, (x, rest...))
        $f(p::Movable, v::VecTypes) = $f(Absolute, p, v)
        $f(p::Movable, x::Real, rest::Vararg{Real, N}) where {N} = $f(Absolute, p, (x, rest...))
    end
end
rotate!(::Type{Absolute}, p::Movable, r::Vararg{Any, N}) where {N} =
    _set_move!(p, (; q = _as_rotation(r).data))
rotate!(::Type{Accum}, p::Movable, r::Vararg{Any, N}) where {N} =
    _set_move!(p, (; q = (Quaternion(_move_style(p).move.q) * _as_rotation(r)).data))
rotate!(p::Movable, r::Vararg{Any, N}) where {N} = rotate!(Absolute, p, r...)

"""
    transform!(plot; translation = (0, 0, 0), scale = (1, 1, 1), rotation = 0)
    transform!(plot, (:xz, 2))

Set all parts of a plot's movement, or lay it on a plane.
"""
function transform!(p::Movable; translation = (0.0, 0.0, 0.0), scale = (1.0, 1.0, 1.0), rotation = 0.0)
    translate!(p, translation)
    scale!(p, scale)
    return rotate!(p, rotation)
end
transform!(p::Movable, nt::NamedTuple) = transform!(p; nt...)
function transform!(p::Movable, plane::Tuple{Symbol, Real})
    m = _movement(plane)[2]
    return _set_move!(p, (; t = m.t, q = m.q))
end

"The `transformation` attribute: whether there is one, and which."
_movement(::Unset)::Tuple{Bool, Movement} = (false, UNMOVED)
_movement(plane::Symbol)::Tuple{Bool, Movement} = _movement((plane, 0.0))
function _movement(plane::Tuple{Symbol, Real})::Tuple{Bool, Movement}
    k, v = plane[1], Float64(plane[2])
    k === :xy || k === :yx || k === :xz || k === :zx || k === :yz || k === :zy ||
        error("the plane is one of :xy, :xz and :yz")
    one3, zero3 = (1.0, 1.0, 1.0), (0.0, 0.0, 0.0)
    (k === :xy || k === :yx) && return (true, Movement((0.0, 0.0, v), one3, UNMOVED.q, zero3))
    up = qrotation((1.0, 0.0, 0.0), 0.5 * pi)
    (k === :xz || k === :zx) && return (true, Movement((0.0, v, 0.0), one3, up.data, zero3))
    return (true, Movement((v, 0.0, 0.0), one3, (up * qrotation((0.0, 1.0, 0.0), 0.5 * pi)).data, zero3))
end
_movement(nt::NamedTuple)::Tuple{Bool, Movement} = (
    true, Movement(
        _xyz(get(nt, :translation, (0.0, 0.0, 0.0)), 0.0), _xyz(get(nt, :scale, (1.0, 1.0, 1.0)), 1.0),
        _as_rotation(get(nt, :rotation, 0.0)).data, _xyz(get(nt, :origin, (0.0, 0.0, 0.0)), 0.0),
    ),
)

# ── Applying a movement ──────────────────────────────────────────────────────
function _turn(q::NTuple{4, Float64}, v::_V3)::_V3
    u = (q[1], q[2], q[3])
    c = _v3_cross(u, v)
    d = _v3_cross(u, _v3_add(c, _v3_scale(q[4], v)))
    return _v3_add(v, _v3_scale(2.0, d))
end
"`t + o + s * (rotated (p - o))`, Makie's order."
function _moved(m::Movement, x::Float64, y::Float64, z::Float64)::_V3
    r = _turn(m.q, (x - m.o[1], y - m.o[2], z - m.o[3]))
    return (
        m.t[1] + m.o[1] + m.s[1] * r[1], m.t[2] + m.o[2] + m.s[2] * r[2], m.t[3] + m.o[3] + m.s[3] * r[3],
    )
end
_turned(m::Movement)::Bool = m.q[1] != 0.0 || m.q[2] != 0.0 || m.q[3] != 0.0

"Order of drawing: by z, otherwise as added."
function _draw_order(ax::Axis)::Vector{Tuple{Int64, Int64}}
    list = ax.plot_order
    z = Float64[]
    same = true
    for (kind, i) in list
        st = _plot_style(ax, kind, i)
        push!(z, st.moved ? _moved(st.move, 0.0, 0.0, 0.0)[3] : 0.0)
        same &= z[end] == 0.0
    end
    same && return list
    out = copy(list)
    for i in 2:length(out) # insertion keeps the order of equal ones
        v, a, j = out[i], z[i], i - 1
        while j >= 1 && z[j] > a
            out[j + 1], z[j + 1] = out[j], z[j]
            j -= 1
        end
        out[j + 1], z[j + 1] = v, a
    end
    return out
end

"Data limits of a moved plot in an `Axis`; the movement happens after the axis scales."
function _moved_limits(ax::Axis, m::Movement, l::NTuple{4, Float64})::NTuple{4, Float64}
    a, b = _apply_scale(ax.xscale, l[1]), _apply_scale(ax.xscale, l[2])
    c, d = _apply_scale(ax.yscale, l[3]), _apply_scale(ax.yscale, l[4])
    xlo, xhi, ylo, yhi = Inf, -Inf, Inf, -Inf
    for x in (a, b), y in (c, d)
        p = _moved(m, x, y, 0.0)
        xlo, xhi, ylo, yhi = min(xlo, p[1]), max(xhi, p[1]), min(ylo, p[2]), max(yhi, p[2])
    end
    return (
        _inv_scale(ax.xscale, xlo), _inv_scale(ax.xscale, xhi), _inv_scale(ax.yscale, ylo),
        _inv_scale(ax.yscale, yhi),
    )
end

"Draw one plot of an `Axis` that was moved."
function _draw_moved!(ctx, ax::Axis, t::AxisTransform, m::Movement, kind::Int64, idx::Int64)
    if !_turned(m) # shift and stretch the axis instead of the data
        (m.s[1] == 0.0 || m.s[2] == 0.0) && return nothing
        c = _moved(m, 0.0, 0.0, 0.0)
        t2 = AxisTransform(
            t.rx, t.ry, t.rw, t.rh, (t.xmin - c[1]) / m.s[1], t.xspan / m.s[1], (t.ymin - c[2]) / m.s[2],
            t.yspan / m.s[2], t.xscale, t.yscale, t.xreversed, t.yreversed,
        )
        return _draw_plot!(ctx, ax, t2, kind, idx)
    end
    t.xscale == SCALE_IDENTITY && t.yscale == SCALE_IDENTITY ||
        error("rotate!: a turned plot needs an axis with linear scales")
    # As on a plane in 3D: this camera maps turned data to pixels.
    o, ex, ey = _moved(m, 0.0, 0.0, 0.0), _moved(m, 1.0, 0.0, 0.0), _moved(m, 0.0, 1.0, 0.0)
    kx, ky = (t.xreversed ? -1.0 : 1.0) * t.rw / t.xspan, (t.yreversed ? -1.0 : 1.0) * t.rh / t.yspan
    bx = t.xreversed ? t.rx + t.rw - kx * t.xmin : t.rx - kx * t.xmin
    by = t.yreversed ? t.ry + ky * t.ymin : t.ry + t.rh + ky * t.ymin
    I4 = _mat4_identity()
    # With a 2 by 2 viewport at the origin, x pixel = 1 + clip x and y pixel = 1 - clip y.
    view = (
        kx, 0.0, 0.0, 0.0,
        0.0, ky, 0.0, 0.0,
        0.0, 0.0, 1.0, 0.0,
        bx - 1.0, 1.0 - by, 0.0, 1.0,
    )
    v0 = (0.0, 0.0, 0.0)
    cam = Camera3D(
        I4, I4, I4, view, (1.0, 1.0, 1.0), v0, v0, v0, v0, 0.0, 1.0, Rect2(0.0, 0.0, 2.0, 2.0), v0, v0, v0,
    )
    place = Place3(o, _v3_sub(ex, o), _v3_sub(ey, o), Float64[])
    pixels = AxisTransform(
        t.rx, t.ry, t.rw, t.rh, t.rx, t.rw, -(t.ry + t.rh), t.rh, IDENTITY_SCALE, IDENTITY_SCALE, false, false,
    )
    return _draw_polar_plot!(ctx, ax, pixels, PlaneMap(cam, place), kind, idx)
end

# In an `Axis3` the points themselves are moved.
function _moved_columns(m::Movement, x::Vector{Float64}, y::Vector{Float64}, z::Vector{Float64})
    n = min(length(x), length(y), length(z))
    a, b, c = Vector{Float64}(undef, n), Vector{Float64}(undef, n), Vector{Float64}(undef, n)
    for i in 1:n
        a[i], b[i], c[i] = _moved(m, x[i], y[i], z[i])
    end
    return a, b, c
end
function _in_place(b::MeshBuffer3D)::MeshBuffer3D
    st = getfield(b, :style)
    st.moved || return b
    m = st.move
    x, y, z = _moved_columns(m, b.px, b.py, b.pz)
    nx, ny, nz = copy(b.nx), copy(b.ny), copy(b.nz)
    for i in eachindex(nx)
        n = _turn(m.q, (nx[i], ny[i], nz[i]))
        nx[i], ny[i], nz[i] = _v3_normalize((n[1] / m.s[1], n[2] / m.s[2], n[3] / m.s[3]))
    end
    return _with_fields(b, (; px = x, py = y, pz = z, nx, ny, nz, bounds = _moved_bounds(m, b.bounds)))
end
function _in_place(l::LineBuffer3D)::LineBuffer3D
    p = getfield(l, :plot)
    getfield(p, :style).moved || return l
    x, y, z = _moved_columns(getfield(p, :style).move, p.x, p.y, l.pz)
    return LineBuffer3D(z, _with_fields(p, (; x, y)), l.is_segments, l.depth_bias, getfield(l, :labels))
end
function _in_place(s::ScatterBuffer3D)::ScatterBuffer3D
    p = getfield(s, :plot)
    getfield(p, :style).moved || return s
    x, y, z = _moved_columns(getfield(p, :style).move, p.x, p.y, s.pz)
    return ScatterBuffer3D(z, _with_fields(p, (; x, y)))
end
function _moved_bounds(m::Movement, b::NTuple{6, Float64})::NTuple{6, Float64}
    isnan(b[1]) && return b
    out = (Inf, -Inf, Inf, -Inf, Inf, -Inf)
    for x in (b[1], b[2]), y in (b[3], b[4]), z in (b[5], b[6])
        p = _moved(m, x, y, z)
        out = _with_bounds(out..., (p[1], p[1], p[2], p[2], p[3], p[3]))
    end
    return out
end
function _in_place(p::Place3, st::PlotStyle)::Place3
    st.moved || return p
    m = st.move
    o = _moved(m, p.at[1], p.at[2], p.at[3])
    e(v::_V3) = _v3_sub(_moved(m, p.at[1] + v[1], p.at[2] + v[2], p.at[3] + v[3]), o)
    return Place3(o, e(p.ex), e(p.ey), Float64[m.s[3] * z for z in p.z])
end
"Whether a plane runs along two axes of the box."
_along_axes(p::Place3)::Bool = count(!=(0.0), p.ex) == 1 && count(!=(0.0), p.ey) == 1

# ── Boxes around plots (Makie src/layouting/boundingbox.jl) ──────────────────
_box3(b::NTuple{6, Float64})::Rect3 = Rect3(b[1], b[3], b[5], b[2] - b[1], b[4] - b[3], b[6] - b[5])
"""
    boundingbox(plot)
    boundingbox(ax)

The box in data units around a plot, or around all visible plots of an axis, after `translate!` and
the like. `boundingbox(p).widths` is its size. Directions a plot has no data in are `NaN`.
"""
function boundingbox(p::AnyPlot)::Rect3
    l = data_limits(p)
    has_x, has_y = l[1] <= l[2], l[3] <= l[4]
    x, y = has_x ? (l[1], l[2]) : (0.0, 0.0), has_y ? (l[3], l[4]) : (0.0, 0.0)
    out = (x[1], x[2], y[1], y[2], 0.0, 0.0)
    st = _move_style(p)
    st.moved && (out = _moved_bounds(st.move, out))
    a, b = has_x ? (out[1], out[2]) : (NaN, NaN), has_y ? (out[3], out[4]) : (NaN, NaN)
    return _box3((a[1], a[2], b[1], b[2], out[5], out[6]))
end
function boundingbox(whole::Union{LineBuffer3D, ScatterBuffer3D})::Rect3
    p = _in_place(whole)
    return _box3(_update_3d_extrema(Inf, -Inf, Inf, -Inf, Inf, -Inf, p.px, p.py, p.pz))
end
function boundingbox(whole::MeshBuffer3D)::Rect3
    m = _in_place(whole)
    isnan(m.bounds[1]) || return _box3(m.bounds)
    return _box3(_update_3d_extrema(Inf, -Inf, Inf, -Inf, Inf, -Inf, m.px, m.py, m.pz))
end
boundingbox(p::Arrows3D)::Rect3 = boundingbox(getfield(p, :buffer))
boundingbox(ax::Axis)::Rect3 = _box3((_plots_limits(ax)..., 0.0, 0.0))
boundingbox(ax::Axis3)::Rect3 = _box3(_plots_limits3(ax))
