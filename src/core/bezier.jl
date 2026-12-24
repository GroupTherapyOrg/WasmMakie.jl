# Bezier paths, ported from Makie v0.24.17 src/bezier.jl (MIT, see VENDORED.md).
# All commands share one type, so a list of them compiles to WebAssembly.

"One step of a [`BezierPath`](@ref), made with `MoveTo`, `LineTo`, `CurveTo`, `EllipticalArc` or `ClosePath`."
struct PathCommand
    code::Int64 # see draw/scatter.jl
    v::NTuple{7, Float64}
end
_command(code::Int64, a = 0.0, b = 0.0, c = 0.0, d = 0.0, e = 0.0, f = 0.0, g = 0.0) =
    PathCommand(code, (Float64(a), Float64(b), Float64(c), Float64(d), Float64(e), Float64(f), Float64(g)))

"Start a new part of the path at a point."
MoveTo(x::Real, y::Real)::PathCommand = _command(PATH_MOVE, x, y)
MoveTo(p::_P2)::PathCommand = MoveTo(p[1], p[2])
"Straight line to a point."
LineTo(x::Real, y::Real)::PathCommand = _command(PATH_LINE, x, y)
LineTo(p::_P2)::PathCommand = LineTo(p[1], p[2])
"Cubic curve with two control points to a point."
CurveTo(c1x::Real, c1y::Real, c2x::Real, c2y::Real, x::Real, y::Real)::PathCommand =
    _command(PATH_CURVE, c1x, c1y, c2x, c2y, x, y)
CurveTo(c1::_P2, c2::_P2, p::_P2)::PathCommand = CurveTo(c1[1], c1[2], c2[1], c2[2], p[1], p[2])
"Arc of an ellipse: center, two radii, rotation, start and stop angle."
EllipticalArc(cx::Real, cy::Real, r1::Real, r2::Real, angle::Real, a1::Real, a2::Real)::PathCommand =
    _command(PATH_ARC, cx, cy, r1, r2, angle, a1, a2)
EllipticalArc(c::_P2, r1::Real, r2::Real, angle::Real, a1::Real, a2::Real)::PathCommand =
    EllipticalArc(c[1], c[2], r1, r2, angle, a1, a2)
"Line back to the start of the current part."
ClosePath()::PathCommand = _command(PATH_CLOSE)

"Arc between two points, as in SVG (`large`: over 180 degrees, `sweep`: increasing angles)."
function EllipticalArc(
    x1::Real, y1::Real, x2::Real, y2::Real, rx::Real, ry::Real, phi::Real, large::Bool, sweep::Bool,
)::PathCommand
    c, s = cos(phi), sin(phi)
    hx, hy = 0.5 * (x1 - x2), 0.5 * (y1 - y2)
    u, v = c * hx + s * hy, -s * hx + c * hy
    k = (rx^2 * ry^2 - rx^2 * v^2 - ry^2 * u^2) / (rx^2 * v^2 + ry^2 * u^2)
    m = (large == sweep ? -1.0 : 1.0) * sqrt(max(k, 0.0))
    cu, cv = m * rx * v / ry, -m * ry * u / rx
    a1 = atan((v - cv) / ry, (u - cu) / rx)
    turn = mod(atan((-v - cv) / ry, (-u - cu) / rx) - a1, 2.0 * pi)
    sweep || (turn -= 2.0 * pi)
    return EllipticalArc(
        c * cu - s * cv + 0.5 * (x1 + x2), s * cu + c * cv + 0.5 * (y1 + y2), rx, ry, phi, a1, a1 + turn,
    )
end

"""
    BezierPath(commands)
    BezierPath(svg; fit = false, bbox = nothing, flipy = false, flipx = false, keep_aspect = true)
    BezierPath(polygon)

Outline for `scatter!` markers, `lines!` and `poly!`, from path commands or an SVG path
string. `fit = true` scales the path to a unit square around zero, as markers need; SVG
paths usually need `flipy = true`.
"""
struct BezierPath
    commands::Vector{PathCommand}
    function BezierPath(commands::AbstractVector{PathCommand})
        c = PathCommand[x for x in commands]
        if !isempty(c) && c[1].code == PATH_ARC
            pushfirst!(c, MoveTo(_arc_point(c[1], c[1].v[6])))
        end
        return new(c)
    end
end
Base.:(==)(a::BezierPath, b::BezierPath) = a.commands == b.commands

function _arc_point(c::PathCommand, t::Float64)::NTuple{2, Float64}
    cx, cy, r1, r2, angle = c.v[1], c.v[2], c.v[3], c.v[4], c.v[5]
    m, n = abs(r1) * cos(t), abs(r2) * sin(t)
    return (cx + cos(angle) * m - sin(angle) * n, cy + sin(angle) * m + cos(angle) * n)
end
"Where a command ends; `start` is where the current part began."
function _path_end(c::PathCommand, start::NTuple{2, Float64})::NTuple{2, Float64}
    c.code == PATH_CURVE && return (c.v[5], c.v[6])
    c.code == PATH_ARC && return _arc_point(c, c.v[7])
    c.code == PATH_CLOSE && return start
    return (c.v[1], c.v[2])
end

"The path with arcs as curves and closing steps as lines."
function _plain_path(p::BezierPath)::Vector{PathCommand}
    out = PathCommand[]
    start = (0.0, 0.0)
    for c in p.commands
        if c.code == PATH_ARC
            a1, a2 = c.v[6], c.v[7]
            n = max(1, Int64(ceil(abs(a2 - a1) / (0.5 * pi))))
            push!(out, LineTo(_arc_point(c, a1)))
            cx, cy, r1, r2, angle = c.v[1], c.v[2], c.v[3], c.v[4], c.v[5]
            place(x, y) = (
                cx + cos(angle) * r1 * x - sin(angle) * r2 * y,
                cy + sin(angle) * r1 * x + cos(angle) * r2 * y,
            )
            for k in 1:n
                s = a1 + (a2 - a1) * Float64(k - 1) / Float64(n)
                e = a1 + (a2 - a1) * Float64(k) / Float64(n)
                q = 4.0 / 3.0 * tan((e - s) / 4.0)
                push!(out, CurveTo(
                    place(cos(s) - q * sin(s), sin(s) + q * cos(s)),
                    place(cos(e) + q * sin(e), sin(e) - q * cos(e)), place(cos(e), sin(e)),
                ))
            end
        elseif c.code == PATH_CLOSE
            push!(out, LineTo(start))
        else
            c.code == PATH_MOVE && (start = (c.v[1], c.v[2]))
            push!(out, c)
        end
    end
    return out
end

@inline _cubic(t::Float64, a::Float64, b::Float64, c::Float64, d::Float64)::Float64 =
    (1.0 - t)^3 * a + 3.0 * t * (1.0 - t)^2 * b + 3.0 * (1.0 - t) * t^2 * c + t^3 * d

"Points along the path, 30 per curve as in Makie, with NaN between parts."
function _path_points(p::BezierPath, n::Int64 = 29)
    x, y = Float64[], Float64[]
    lx = ly = NaN
    moved = false
    for c in _plain_path(p)
        if c.code == PATH_MOVE
            lx, ly = c.v[1], c.v[2]
            moved = true
            continue
        end
        if moved
            isempty(x) || (push!(x, NaN); push!(y, NaN))
            push!(x, lx); push!(y, ly)
            moved = false
        end
        if c.code == PATH_LINE
            lx, ly = c.v[1], c.v[2]
            push!(x, lx); push!(y, ly)
        else
            for k in 1:n
                t = Float64(k) / Float64(n)
                push!(x, _cubic(t, lx, c.v[1], c.v[3], c.v[5]))
                push!(y, _cubic(t, ly, c.v[2], c.v[4], c.v[6]))
            end
            lx, ly = c.v[5], c.v[6]
        end
    end
    return x, y
end

_widened(b::NTuple{4, Float64}, x::Float64, y::Float64)::NTuple{4, Float64} =
    (min(b[1], x), max(b[2], x), min(b[3], y), max(b[4], y))

"Exact bounds (x0, x1, y0, y1) of a path."
function _path_bounds(p::BezierPath)::NTuple{4, Float64}
    b = (Inf, -Inf, Inf, -Inf)
    lx = ly = 0.0
    seen = false
    for c in _plain_path(p)
        if c.code == PATH_MOVE
            lx, ly = c.v[1], c.v[2]
            continue
        end
        b = _widened(b, lx, ly)
        seen = true
        if c.code == PATH_CURVE
            for (p0, p1, p2, p3) in ((lx, c.v[1], c.v[3], c.v[5]), (ly, c.v[2], c.v[4], c.v[6]))
                # Turning points of the curve in this direction
                A, B, C = -p0 + 3.0 * p1 - 3.0 * p2 + p3, 2.0 * (p0 - 2.0 * p1 + p2), p1 - p0
                D = B * B - 4.0 * A * C
                for sign in (-1.0, 1.0)
                    t = abs(A) < 1.0e-12 ? (B == 0.0 ? NaN : -C / B) :
                        D < 0.0 ? NaN : (-B + sign * sqrt(D)) / (2.0 * A)
                    0.0 < t < 1.0 && (b = _widened(
                        b, _cubic(t, lx, c.v[1], c.v[3], c.v[5]), _cubic(t, ly, c.v[2], c.v[4], c.v[6]),
                    ))
                end
            end
        end
        lx, ly = _path_end(c, (lx, ly))
        b = _widened(b, lx, ly)
    end
    return seen ? b : (lx, lx, ly, ly)
end

function _scaled(c::PathCommand, sx::Float64, sy::Float64)::PathCommand
    v = c.v
    if c.code == PATH_ARC
        abs(sx) == abs(sy) || error("an EllipticalArc can only be scaled by the same amount in x and y")
        angle, a1, a2 = v[5], v[6], v[7]
        if sx < 0.0 && sy < 0.0
            angle += pi
        elseif sx < 0.0
            angle, a1, a2 = pi - angle, -a1, -a2
        elseif sy < 0.0
            angle, a1, a2 = pi - angle, pi - a1, pi - a2
        end
        return EllipticalArc(v[1] * sx, v[2] * sy, v[3] * abs(sx), v[4] * abs(sy), angle, a1, a2)
    end
    return PathCommand(c.code, (v[1] * sx, v[2] * sy, v[3] * sx, v[4] * sy, v[5] * sx, v[6] * sy, 0.0))
end
function _moved(c::PathCommand, dx::Float64, dy::Float64)::PathCommand
    v = c.v
    c.code == PATH_CLOSE && return c
    c.code == PATH_CURVE &&
        return CurveTo(v[1] + dx, v[2] + dy, v[3] + dx, v[4] + dy, v[5] + dx, v[6] + dy)
    return PathCommand(c.code, (v[1] + dx, v[2] + dy, v[3], v[4], v[5], v[6], v[7]))
end
scale(p::BezierPath, sx::Real, sy::Real = sx) =
    BezierPath(PathCommand[_scaled(c, Float64(sx), Float64(sy)) for c in p.commands])
translate(p::BezierPath, d::_P2) =
    BezierPath(PathCommand[_moved(c, Float64(d[1]), Float64(d[2])) for c in p.commands])

"Scale and move a path into `target`."
function fit_to_bbox(p::BezierPath, target::Rect2; keep_aspect::Bool = true)::BezierPath
    x0, x1, y0, y1 = _path_bounds(p)
    sx, sy = target.w / (x1 - x0), target.h / (y1 - y0)
    keep_aspect && (sx = sy = min(sx, sy))
    q = scale(translate(p, (-0.5 * (x0 + x1), -0.5 * (y0 + y1))), sx, sy)
    return translate(q, (target.x + 0.5 * target.w, target.y + 0.5 * target.h))
end

function BezierPath(p::Polygon)
    out = PathCommand[]
    direction = _ring_area(p.exterior) > 0.0
    for i in 0:length(p.interiors)
        ring = i == 0 ? p.exterior : p.interiors[i]
        flip = i > 0 && (_ring_area(ring) > 0.0) == direction # holes turn the other way
        n = length(ring)
        for k in 1:n
            q = ring[flip ? n + 1 - k : k]
            push!(out, k == 1 ? MoveTo(q) : LineTo(q))
        end
    end
    push!(out, ClosePath())
    return BezierPath(out)
end
function _ring_area(r)::Float64
    a = 0.0
    for i in eachindex(r)
        p, q = r[i], r[i % length(r) + 1]
        a += Float64(p[1]) * Float64(q[2]) - Float64(q[1]) * Float64(p[2])
    end
    return 0.5 * a
end

function BezierPath(
    svg::AbstractString; fit::Bool = false, bbox = nothing, flipy::Bool = false, flipx::Bool = false,
    keep_aspect::Bool = true,
)
    p = BezierPath(_parse_svg(String(svg)))
    (flipx || flipy) && (p = scale(p, flipx ? -1.0 : 1.0, flipy ? -1.0 : 1.0))
    fit || return p
    target = bbox === nothing ? Rect2(-0.5, -0.5, 1.0, 1.0) : bbox
    return fit_to_bbox(p, target; keep_aspect)
end

"Number starting at byte `i` of an SVG path (value, next byte), or NaN."
function _svg_number(s::String, i::Int64)::Tuple{Float64, Int64}
    n = Int64(ncodeunits(s))
    b(k) = k <= n ? codeunit(s, k) : 0x00
    while b(i) == UInt8(' ') || b(i) == UInt8(',') || b(i) == UInt8('\n') || b(i) == UInt8('\t')
        i += 1
    end
    sign = 1.0
    if b(i) == UInt8('-') || b(i) == UInt8('+')
        sign = b(i) == UInt8('-') ? -1.0 : 1.0
        i += 1
    end
    digit(c) = UInt8('0') <= c <= UInt8('9')
    v, seen = 0.0, false
    while digit(b(i))
        v, seen, i = 10.0 * v + Float64(b(i) - UInt8('0')), true, i + 1
    end
    if b(i) == UInt8('.')
        i += 1
        place = 1.0
        while digit(b(i))
            v, place, seen, i = 10.0 * v + Float64(b(i) - UInt8('0')), place * 10.0, true, i + 1
        end
        v /= place
    end
    if seen && (b(i) == UInt8('e') || b(i) == UInt8('E')) && (digit(b(i + 1)) || digit(b(i + 2)))
        i += 1
        down = b(i) == UInt8('-')
        (down || b(i) == UInt8('+')) && (i += 1)
        e = 0
        while digit(b(i))
            e, i = 10 * e + Int64(b(i) - UInt8('0')), i + 1
        end
        v *= down ? 1.0 / 10.0^e : 10.0^e
    end
    return (seen ? sign * v : NaN, i)
end

function _parse_svg(s::String)::Vector{PathCommand}
    out = PathCommand[]
    n = Int64(ncodeunits(s))
    i = Int64(1)
    start = here = (0.0, 0.0)
    cmd = UInt8('M')
    v = zeros(7)
    while i <= n
        c = codeunit(s, i)
        if c == UInt8(' ') || c == UInt8(',') || c == UInt8('\n') || c == UInt8('\t')
            i += 1
            continue
        end
        if UInt8('A') <= c <= UInt8('Z') || UInt8('a') <= c <= UInt8('z')
            cmd = c
            i += 1
        end
        low = cmd | 0x20 # lower case letters are relative
        rel = cmd == low
        if low == UInt8('z')
            push!(out, ClosePath())
            here = start
            continue
        end
        count = low == UInt8('m') || low == UInt8('l') ? 2 : low == UInt8('h') || low == UInt8('v') ? 1 :
            low == UInt8('c') ? 6 : low == UInt8('s') || low == UInt8('q') ? 4 : low == UInt8('a') ? 7 : 0
        count == 0 && error("BezierPath: unknown SVG path command")
        for k in 1:count
            if low == UInt8('a') && (k == 4 || k == 5) # flags may be written without spaces
                while codeunit(s, i) == UInt8(' ') || codeunit(s, i) == UInt8(',')
                    i += 1
                end
                v[k] = Float64(codeunit(s, i) - UInt8('0'))
                i += 1
            else
                v[k], i = _svg_number(s, i)
            end
            isnan(v[k]) && error("BezierPath: expected a number in the SVG path")
        end
        ox, oy = rel ? here : (0.0, 0.0)
        if low == UInt8('m')
            here = start = (ox + v[1], oy + v[2])
            push!(out, MoveTo(here))
            cmd = rel ? UInt8('l') : UInt8('L') # further pairs are lines
        elseif low == UInt8('l')
            here = (ox + v[1], oy + v[2])
            push!(out, LineTo(here))
        elseif low == UInt8('h')
            here = (ox + v[1], here[2])
            push!(out, LineTo(here))
        elseif low == UInt8('v')
            here = (here[1], oy + v[1])
            push!(out, LineTo(here))
        elseif low == UInt8('c')
            push!(out, CurveTo(ox + v[1], oy + v[2], ox + v[3], oy + v[4], ox + v[5], oy + v[6]))
            here = (ox + v[5], oy + v[6])
        elseif low == UInt8('s')
            p = out[end]
            rx, ry = p.code == PATH_CURVE ?
                (2.0 * p.v[5] - p.v[3], 2.0 * p.v[6] - p.v[4]) : here
            push!(out, CurveTo(rx, ry, ox + v[1], oy + v[2], ox + v[3], oy + v[4]))
            here = (ox + v[3], oy + v[4])
        elseif low == UInt8('q')
            qx, qy, x, y = ox + v[1], oy + v[2], ox + v[3], oy + v[4]
            push!(out, CurveTo(
                here[1] + 2 / 3 * (qx - here[1]), here[2] + 2 / 3 * (qy - here[2]),
                x + 2 / 3 * (qx - x), y + 2 / 3 * (qy - y), x, y,
            ))
            here = (x, y)
        else
            to = (ox + v[6], oy + v[7])
            push!(out, EllipticalArc(here[1], here[2], to[1], to[2], v[1], v[2], v[3], v[4] != 0.0, v[5] != 0.0))
            here = to
        end
    end
    return out
end

"Codes and coordinates for `draw_path!`."
function _path_arrays(commands::Vector{PathCommand})
    codes, coords = Int64[], Float64[]
    for c in commands
        push!(codes, c.code)
        for k in 1:(c.code == PATH_CURVE ? 6 : c.code == PATH_ARC ? 7 : c.code == PATH_CLOSE ? 0 : 2)
            push!(coords, c.v[k])
        end
    end
    return codes, coords
end

export BezierPath, PathCommand, MoveTo, LineTo, CurveTo, EllipticalArc, ClosePath
