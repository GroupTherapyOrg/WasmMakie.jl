# Makie's geometry vocabulary: points, vectors, rectangles, circles, polygons, intervals.
# Each type is a plain tuple or a few numbers, so all of it compiles to WebAssembly.
# Arithmetic and constructors follow GeometryBasics; broadcasting treats a point as a tuple.

struct _Raw end # marks a tuple that already has the right element type
struct Point{N, T <: Real}
    data::NTuple{N, T}
    Point{N, T}(::_Raw, data::NTuple{N, T}) where {N, T <: Real} = new{N, T}(data)
end
struct Vec{N, T <: Real}
    data::NTuple{N, T}
    Vec{N, T}(::_Raw, data::NTuple{N, T}) where {N, T <: Real} = new{N, T}(data)
end
const _FixedVec{N, T} = Union{Point{N, T}, Vec{N, T}}
"Anything that can stand for a point: `Point`, `Vec` or a tuple of numbers."
const VecTypes{N, T} = Union{Point{N, T}, Vec{N, T}, NTuple{N, T}}
const _P2 = Union{Tuple{Real, Real}, Point{2}, Vec{2}}
const _P3 = Union{Tuple{Real, Real, Real}, Point{3}, Vec{3}}

for P in (:Point, :Vec)
    @eval begin
        $P{N, T}(p::_FixedVec{N}) where {N, T <: Real} = $P{N, T}(_Raw(), map(T, p.data))
        $P{N}(p::_FixedVec{N, T}) where {N, T <: Real} = $P{N, T}(_Raw(), p.data)
        $P{2, T}(p::Tuple{Real, Real}) where {T <: Real} = $P{2, T}(_Raw(), (T(p[1]), T(p[2])))
        $P{3, T}(p::Tuple{Real, Real, Real}) where {T <: Real} =
            $P{3, T}(_Raw(), (T(p[1]), T(p[2]), T(p[3])))
        $P{4, T}(p::Tuple{Real, Real, Real, Real}) where {T <: Real} =
            $P{4, T}(_Raw(), (T(p[1]), T(p[2]), T(p[3]), T(p[4])))
        $P{2, T}(x::Real, y::Real) where {T <: Real} = $P{2, T}(_Raw(), (T(x), T(y)))
        $P{3, T}(x::Real, y::Real, z::Real) where {T <: Real} = $P{3, T}(_Raw(), (T(x), T(y), T(z)))
        $P{4, T}(x::Real, y::Real, z::Real, w::Real) where {T <: Real} =
            $P{4, T}(_Raw(), (T(x), T(y), T(z), T(w)))
        $P{2, T}(x::Real) where {T <: Real} = $P{2, T}(_Raw(), (T(x), T(x)))
        $P{3, T}(x::Real) where {T <: Real} = $P{3, T}(_Raw(), (T(x), T(x), T(x)))
        $P{4, T}(x::Real) where {T <: Real} = $P{4, T}(_Raw(), (T(x), T(x), T(x), T(x)))
        # `Point3f(p2, z)`
        $P{3, T}(p::_P2, z::Real) where {T <: Real} = $P{3, T}(_Raw(), (T(p[1]), T(p[2]), T(z)))
        $P(x::Real, y::Real) = (t = promote(x, y); $P{2, typeof(t[1])}(_Raw(), t))
        $P(x::Real, y::Real, z::Real) = (t = promote(x, y, z); $P{3, typeof(t[1])}(_Raw(), t))
        $P(x::Real, y::Real, z::Real, w::Real) = (t = promote(x, y, z, w); $P{4, typeof(t[1])}(_Raw(), t))
        $P(t::Tuple{Real, Real}) = $P(t[1], t[2])
        $P(t::Tuple{Real, Real, Real}) = $P(t[1], t[2], t[3])
        $P{2}(x::Real, y::Real) = $P(x, y)
        $P{3}(x::Real, y::Real, z::Real) = $P(x, y, z)
        $P{4}(x::Real, y::Real, z::Real, w::Real) = $P(x, y, z, w)
        $P{2}(t::Tuple{Real, Real}) = $P(t[1], t[2])
        $P{3}(t::Tuple{Real, Real, Real}) = $P(t[1], t[2], t[3])
        Base.convert(::Type{$P{N, T}}, p::$P{N}) where {N, T <: Real} = $P{N, T}(p)
        Base.convert(::Type{$P{N, T}}, p::NTuple{N, Real}) where {N, T <: Real} = $P{N, T}(p)
        Base.map(f, a::$P{2}) = $P(f(a[1]), f(a[2]))
        Base.map(f, a::$P{3}) = $P(f(a[1]), f(a[2]), f(a[3]))
        Base.:*(a::$P, k::Real) = map(v -> v * k, a)
        Base.:*(k::Real, a::$P) = map(v -> k * v, a)
        Base.:/(a::$P, k::Real) = map(v -> v / k, a)
        Base.:-(a::$P) = map(-, a)
        Base.zero(::Type{$P{N, T}}) where {N, T} = $P{N, T}(zero(T))
        Base.zero(::$P{N, T}) where {N, T} = $P{N, T}(zero(T))
        Base.show(io::IO, p::$P{N, T}) where {N, T} = (print(io, $(string(P)), "{", N, ", ", T, "}"); show(io, p.data))
    end
end
# Vec ± Vec is a Vec, everything else a Point.
_sum_type(::Vec, ::Vec) = Vec
_sum_type(a, b) = Point
Base.:+(a::_FixedVec{2}, b::VecTypes{2}) = _sum_type(a, b)(a[1] + b[1], a[2] + b[2])
Base.:-(a::_FixedVec{2}, b::VecTypes{2}) = _sum_type(a, b)(a[1] - b[1], a[2] - b[2])
Base.:+(a::_FixedVec{3}, b::VecTypes{3}) = _sum_type(a, b)(a[1] + b[1], a[2] + b[2], a[3] + b[3])
Base.:-(a::_FixedVec{3}, b::VecTypes{3}) = _sum_type(a, b)(a[1] - b[1], a[2] - b[2], a[3] - b[3])
Base.getindex(p::_FixedVec, i::Integer) = p.data[i]
Base.length(::_FixedVec{N}) where {N} = N
@inline Base.getproperty(p::_FixedVec, s::Symbol) =
    s === :x ? getfield(p, :data)[1] : s === :y ? getfield(p, :data)[2] :
    s === :z ? getfield(p, :data)[3] : s === :w ? getfield(p, :data)[4] : getfield(p, s)
Base.firstindex(::_FixedVec) = 1
Base.lastindex(::_FixedVec{N}) where {N} = N
Base.eltype(::Type{<:_FixedVec{N, T}}) where {N, T} = T
Base.iterate(p::_FixedVec, i::Int = 1) = i > length(p) ? nothing : (p.data[i], i + 1)
Base.Tuple(p::_FixedVec) = p.data
Base.broadcastable(p::_FixedVec) = p.data
Base.:(==)(a::_FixedVec{N}, b::VecTypes{N}) where {N} = Tuple(a) == Tuple(b)
Base.:(==)(a::Tuple, b::_FixedVec) = a == b.data
Base.isapprox(a::_FixedVec{N}, b::VecTypes{N}; kw...) where {N} =
    all(i -> isapprox(a[i], b[i]; kw...), 1:N)
Base.isnan(p::_FixedVec) = any(isnan, p.data)
Base.isfinite(p::_FixedVec) = all(isfinite, p.data)
Base.isless(a::_FixedVec{N}, b::_FixedVec{N}) where {N} = isless(a.data, b.data)

# LinearAlgebra names Makie code uses on points
norm(p::Union{_P2, Tuple{Real, Real}}) = hypot(p[1], p[2])
norm(p::_P3) = sqrt(p[1]^2 + p[2]^2 + p[3]^2)
normalize(p::_FixedVec) = p / norm(p)
dot(a::VecTypes{2}, b::VecTypes{2}) = a[1] * b[1] + a[2] * b[2]
dot(a::VecTypes{3}, b::VecTypes{3}) = a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
cross(a::VecTypes{2}, b::VecTypes{2}) = a[1] * b[2] - a[2] * b[1]
cross(a::VecTypes{3}, b::VecTypes{3}) =
    Vec(a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1])

for P in (:Point, :Vec), N in (2, 3, 4)
    @eval const $(Symbol(P, N)) = $P{$N}
    for (suffix, T) in ((:f, Float32), (:d, Float64), (:i, Int64))
        @eval const $(Symbol(P, N, suffix)) = $P{$N, $T}
        @eval export $(Symbol(P, N, suffix))
    end
    @eval export $(Symbol(P, N))
end

# ── Rectangles ───────────────────────────────────────────────────────────────
struct Rect2
    x::Float64
    y::Float64
    w::Float64
    h::Float64
end
Rect2(o::_P2, w::_P2) = Rect2(o[1], o[2], w[1], w[2])
"Bounding box of points."
function Rect2(points::AbstractVector{<:_P2})
    x0, x1, y0, y1 = Inf, -Inf, Inf, -Inf
    for p in points
        x, y = Float64(p[1]), Float64(p[2])
        isfinite(x) && ((x0, x1) = (min(x0, x), max(x1, x)))
        isfinite(y) && ((y0, y1) = (min(y0, y), max(y1, y)))
    end
    return Rect2(x0, y0, x1 - x0, y1 - y0)
end
const Rect2f = Rect2
const Rect2d = Rect2
const Rect2i = Rect2

struct Rect3
    origin::Vec{3, Float64}
    widths::Vec{3, Float64}
end
Rect3(o::_P3, w::_P3) = Rect3(Vec3d(o[1], o[2], o[3]), Vec3d(w[1], w[2], w[3]))
Rect3(x::Real, y::Real, z::Real, w::Real, h::Real, d::Real) =
    Rect3(Vec3d(x, y, z), Vec3d(w, h, d))
const Rect3f = Rect3
const Rect3d = Rect3
const Rect3i = Rect3

"`Rect(x, y, w, h)`, `Rect(origin, widths)` or the six numbers of a box."
Rect(x::Real, y::Real, w::Real, h::Real) = Rect2(x, y, w, h)
Rect(o::_P2, w::_P2) = Rect2(o, w)
Rect(o::_P3, w::_P3) = Rect3(o, w)
Rect(x::Real, y::Real, z::Real, w::Real, h::Real, d::Real) = Rect3(x, y, z, w, h, d)
const Rectf = Rect
const Rectd = Rect
const Recti = Rect
"`BBox(left, right, bottom, top)`"
BBox(l::Real, r::Real, b::Real, t::Real) = Rect2(l, b, r - l, t - b)

origin(r::Rect2) = Vec2d(r.x, r.y)
widths(r::Rect2) = Vec2d(r.w, r.h)
origin(r::Rect3) = r.origin
widths(r::Rect3) = r.widths
Base.minimum(r::Rect2) = Vec2d(r.x, r.y)
Base.maximum(r::Rect2) = Vec2d(r.x + r.w, r.y + r.h)
Base.minimum(r::Rect3) = r.origin
Base.maximum(r::Rect3) = r.origin + r.widths
left(r::Rect2) = r.x
right(r::Rect2) = r.x + r.w
bottom(r::Rect2) = r.y
top(r::Rect2) = r.y + r.h
Base.in(p::_P2, r::Rect2) = r.x <= p[1] <= r.x + r.w && r.y <= p[2] <= r.y + r.h
Base.in(p::_P3, r::Rect3) = all(i -> r.origin[i] <= p[i] <= r.origin[i] + r.widths[i], 1:3)

# ── Circles, polygons, intervals ─────────────────────────────────────────────
struct Circle
    center::Point{2, Float64}
    r::Float64
end
Circle(c::_P2, r::Real) = Circle(Point2d(c[1], c[2]), Float64(r))
struct Sphere
    center::Point{3, Float64}
    r::Float64
end
Sphere(c::_P3, r::Real) = Sphere(Point3d(c[1], c[2], c[3]), Float64(r))
const _Round = Union{Circle, Sphere}
origin(c::_Round) = c.center
radius(c::_Round) = c.r

"Outline of points, with optional holes."
struct Polygon
    exterior::Vector{Point{2, Float64}}
    interiors::Vector{Vector{Point{2, Float64}}}
end
_points2(v::AbstractVector{<:_P2})::Vector{Point{2, Float64}} =
    Point{2, Float64}[Point2d(p[1], p[2]) for p in v]
Polygon(points::AbstractVector{<:_P2}) = Polygon(_points2(points), Vector{Point{2, Float64}}[])
Polygon(points::AbstractVector{<:_P2}, holes::AbstractVector{<:AbstractVector{<:_P2}}) =
    Polygon(_points2(points), Vector{Point{2, Float64}}[_points2(h) for h in holes])

"Closed interval `a .. b`, a range that plots may sample as finely as they need."
struct ClosedInterval
    left::Float64
    right::Float64
end
_ends2(v::ClosedInterval) = (Float64(v.left), Float64(v.right))
..(a::Real, b::Real) = ClosedInterval(Float64(a), Float64(b))
Base.getindex(i::ClosedInterval, k::Integer) = k == 1 ? i.left : i.right
Base.firstindex(::ClosedInterval) = 1
Base.lastindex(::ClosedInterval) = 2
Base.extrema(i::ClosedInterval) = (i.left, i.right)
Base.minimum(i::ClosedInterval) = i.left
Base.maximum(i::ClosedInterval) = i.right
Base.in(x::Real, i::ClosedInterval) = i.left <= x <= i.right

"Outline of a shape as a ring of points."
_ring(r::Rect2)::Vector{Point{2, Float64}} = Point{2, Float64}[
    Point2d(r.x, r.y), Point2d(r.x + r.w, r.y), Point2d(r.x + r.w, r.y + r.h), Point2d(r.x, r.y + r.h),
]
function _ring(c::Circle)::Vector{Point{2, Float64}} # 64 points, as GeometryBasics decomposes one
    out = Vector{Point{2, Float64}}(undef, 64)
    for k in 1:64
        a = 2.0 * pi * Float64(k - 1) / 63.0
        out[k] = Point2d(c.center[1] + c.r * cos(a), c.center[2] + c.r * sin(a))
    end
    return out
end
_ring(v::AbstractVector{<:_P2})::Vector{Point{2, Float64}} = _points2(v)

_xs(v)::Vector{Float64} = Float64[Float64(p[1]) for p in v]
_ys(v)::Vector{Float64} = Float64[Float64(p[2]) for p in v]
_zs(v)::Vector{Float64} = Float64[Float64(p[3]) for p in v]

export Point, Vec, VecTypes, Rect, Rect2, Rect2f, Rect2d, Rect2i, Rect3, Rect3f, Rect3d, Rect3i
export Rectf, Rectd, Recti, BBox, Circle, Sphere, Polygon, ClosedInterval, ..
export origin, widths, radius, left, right, bottom, top, norm, normalize, dot, cross
