# `LScene`: a 3D scene with its own camera and Makie's plain 3D axis (Makie v0.24.17
# src/makielayout/blocks/scene.jl, src/camera/camera3d.jl, src/basic_recipes/axis.jl).
# License: MIT (see VENDORED.md).
#
# An `LScene` here is an `Axis3` whose `scene_view` is on, so every 3D plot works in both.

"""
    LScene(fig[row, col]; show_axis = true, scenekw = (;))

A 3D scene. Data keeps its proportions, and the camera looks from (1, 1, 1) at the middle of the
plots. Move the camera with `update_cam!` or `cam3d!`. `scenekw` takes `backgroundcolor` and
`limits`. For ticks with labels on a box, use [`Axis3`](@ref).
"""
struct LScene end
function LScene(gp::GridPosition; show_axis::Bool = true, scenekw::NamedTuple = NamedTuple(), kwargs...)
    ax = Axis3(gp; protrusions = 0, clip = false, kwargs...)
    v = getfield(ax, :scene_view)
    v.on = true
    v.show_axis = show_axis
    haskey(scenekw, :backgroundcolor) && (ax.backgroundcolor = scenekw.backgroundcolor)
    haskey(scenekw, :show_axis) && (v.show_axis = scenekw.show_axis)
    haskey(scenekw, :lights) && set_lights!(ax, scenekw.lights)
    haskey(scenekw, :limits) && _scene_limits!(ax, scenekw.limits)
    return ax
end
LScene(f::Figure, args::Vararg{Any, N}; bbox = nothing, kwargs...) where {N} =
    LScene(_loose(f, bbox), args...; kwargs...)
_scene_limits!(ax::Axis3, r::Rect3) =
    (o = minimum(r); m = maximum(r); limits!(ax, (o[1], m[1]), (o[2], m[2]), (o[3], m[3])))
_scene_limits!(ax::Axis3, ::Automatic) = nothing
_set_axis3!(ax::Axis3, ::Val{:show_axis}, v) = (getfield(ax, :scene_view).show_axis = v)

# ── Lights ───────────────────────────────────────────────────────────────────
"One light of a scene, made by `AmbientLight`, `DirectionalLight` and the like."
struct SceneLight
    kind::Int64 # 0 from everywhere, 1 from a direction, 2 not drawn
    color::_V3
    direction::_V3
    camera_relative::Bool
end
_rgb(c)::_V3 = (v = _color(c); (v[1], v[2], v[3]))
"    AmbientLight(color)\n\nLight that reaches every side the same."
AmbientLight(color) = SceneLight(0, _rgb(color), (0.0, 0.0, 0.0), false)
"""
    DirectionalLight(color, direction, camera_relative = false)

Light that goes along `direction` everywhere. With `camera_relative` it moves with the camera.
"""
DirectionalLight(color, direction, camera_relative::Bool = false) =
    SceneLight(1, _rgb(color), _v3(direction), camera_relative)
"Accepted but not drawn, as in CairoMakie, which only knows ambient and directional light."
PointLight(color, args::Vararg{Any, N}) where {N} = SceneLight(2, _rgb(color), (0.0, 0.0, 0.0), false)
"Accepted but not drawn, see `PointLight`."
SpotLight(color, args::Vararg{Any, N}) where {N} = PointLight(color)
"Accepted but not drawn, see `PointLight`."
RectLight(color, args::Vararg{Any, N}) where {N} = PointLight(color)

"""
    set_lights!(ax, lights)

Light a 3D axis with the first `AmbientLight` and the first `DirectionalLight` of `lights`.
"""
function set_lights!(ax::Axis3, lights::Vector{SceneLight})
    l = getfield(ax, :lights)
    l.ambient = l.color = l.direction = (0.0, 0.0, 0.0)
    for k in length(lights):-1:1
        s = lights[k]
        if s.kind == 0
            l.ambient = s.color
        elseif s.kind == 1
            l.color, l.direction, l.camera_relative = s.color, s.direction, s.camera_relative
        end
    end
    return nothing
end
"    set_ambient_light!(ax, color)\n\nSet the color of the light that reaches every side."
set_ambient_light!(ax::Axis3, color) = (getfield(ax, :lights).ambient = _rgb(color); nothing)
"    set_directional_light!(ax; color, direction, camera_relative)\n\nChange the light with a direction."
function set_directional_light!(ax::Axis3; color = nothing, direction = nothing, camera_relative = nothing)
    l = getfield(ax, :lights)
    color === nothing || (l.color = _rgb(color))
    direction === nothing || (l.direction = _v3(direction))
    camera_relative === nothing || (l.camera_relative = camera_relative)
    return nothing
end

"    push_light!(ax, light)\n\nAdd a light. Only the first `DirectionalLight` is drawn, as in CairoMakie."
function push_light!(ax::Axis3, light::SceneLight)
    light.kind == 0 && error("The ambient light should be unique and controlled by `set_ambient_light!()`")
    l = getfield(ax, :lights)
    if light.kind == 1 && l.color == (0.0, 0.0, 0.0)
        l.color, l.direction, l.camera_relative = light.color, light.direction, light.camera_relative
    end
    return nothing
end

const _VIEW_WORDS = (:Perspective, :Orthographic)
"The camera of an `LScene`; its fields can be set: `cameracontrols(ax).fov = 30`."
cameracontrols(ax::Axis3)::SceneView = getfield(ax, :scene_view)
"""
    cam3d!(ax; eyeposition, lookat, upvector, fov = 45, projectiontype = :Perspective, center = true)

Set the camera of an `LScene`. With `center = false` it stays where you put it.
"""
function cam3d!(
    ax::Axis3; eyeposition = nothing, lookat = nothing, upvector = nothing, fov = nothing,
    projectiontype::Symbol = :Perspective, center = nothing, kwargs...,
)
    v = cameracontrols(ax)
    eyeposition === nothing || (v.eyeposition = _v3(eyeposition))
    lookat === nothing || (v.lookat = _v3(lookat))
    upvector === nothing || (v.upvector = _v3(upvector))
    fov === nothing || (v.fov = Float64(fov))
    center === nothing || (v.center = center)
    v.orthographic = projectiontype === :Orthographic
    return v
end
"""
    update_cam!(ax, eyeposition, lookat, [upvector])
    update_cam!(ax, phi, theta, [radius])

Put the camera of an `LScene` at a point, or turn it around the point it looks at: `phi` is the
angle around the z axis and `theta` the height, in radians.
"""
function update_cam!(ax::Axis3, eye::_P3, lookat::_P3, up::_P3 = cameracontrols(ax).upvector)
    v = cameracontrols(ax)
    v.eyeposition, v.lookat, v.upvector, v.center = _v3(eye), _v3(lookat), _v3(up), false
    return nothing
end
function update_cam!(ax::Axis3, phi::Real, theta::Real, radius::Real = NaN)
    v = cameracontrols(ax)
    st, ct = sincos(Float64(theta))
    sp, cp = sincos(Float64(phi))
    r = isnan(radius) ? 1.0 : Float64(radius)
    v.eyeposition = _v3_add(v.lookat, _v3_scale(r, (ct * cp, ct * sp, st)))
    v.upvector = (-st * cp, -st * sp, ct)
    isnan(radius) || (v.center = false) # without a radius the distance still follows the plots
    return nothing
end
"Aim the camera at the middle of the plots again."
center!(ax::Axis3) = (v = cameracontrols(ax); v.center = true; v.zoom = 1.0; nothing)
"`zoom!(ax, 0.5)` moves the camera of an `LScene` or `Axis3` to half the distance."
function zoom!(ax::Axis3, step::Real)
    v = cameracontrols(ax)
    v.on || return (ax.zoom_mult *= Float64(step); nothing)
    v.center && return (v.zoom *= Float64(step); nothing)
    v.eyeposition = _v3_add(v.lookat, _v3_scale(Float64(step), _v3_sub(v.eyeposition, v.lookat)))
    return nothing
end
"""
    rotate_cam!(ax, (up, around, roll))
    rotate_cam!(ax, up, around, roll)

Turn the camera of an `LScene` around the point it looks at, in radians.
"""
rotate_cam!(ax::Axis3, a::_P3) = rotate_cam!(ax, a[1], a[2], a[3])
function rotate_cam!(ax::Axis3, a::Real, b::Real, c::Real)
    v = cameracontrols(ax)
    back = _v3_sub(v.eyeposition, v.lookat)
    up = v.upvector
    turn = qrotation((0.0, 0.0, up[3] < 0.0 ? -1.0 : 1.0), b) *
        qrotation(_v3_cross(_v3_scale(-1.0, back), up), a) * qrotation(back, c)
    v.upvector = _turn(turn.data, up)
    v.eyeposition = _v3_add(v.lookat, _turn(turn.data, back))
    return nothing
end

# ── The plain 3D axis ────────────────────────────────────────────────────────
"A text in 3D: from `at` along `ex`, with the letters standing along `ey`."
struct SceneText
    text::String
    at::_V3
    ex::_V3 # length = font size
    ey::_V3
    color::RGBA4
end
struct SceneAxis
    lines::Vector{Tuple{_V3, _V3}}
    is_spine::Vector{Bool}
    texts::Vector{SceneText}
    lo::_V3 # what the axis takes up
    hi::_V3
end
const _SCENE_GRAY = (0.5, 0.5, 0.5, 0.6)
const _SCENE_GRID = (0.5, 0.5, 0.5, 0.4)
_unit3(i::Int64)::_V3 = (i == 1 ? 1.0 : 0.0, i == 2 ? 1.0 : 0.0, i == 3 ? 1.0 : 0.0)

"Limits of the plots; a flat direction gets some width (Makie `initialize_block!(::LScene)`)."
function _scene_box(ax::Axis3)::Tuple{_V3, _V3}
    l = _plots_limits3(ax)
    all(isfinite, l) || (l = (0.0, 1.0, 0.0, 1.0, 0.0, 1.0))
    w = (l[2] - l[1], l[4] - l[3], l[6] - l[5])
    pad = 0.2 * (w[1] + w[2] + w[3])
    pad == 0.0 && (pad = 1.0)
    p, q, r = w[1] == 0.0 ? pad : 0.0, w[2] == 0.0 ? pad : 0.0, w[3] == 0.0 ? pad : 0.0
    pick(user::Float64, v::Float64) = isnan(user) ? v : user
    return (
        (pick(ax.xmin, l[1] - p), pick(ax.ymin, l[3] - q), pick(ax.zmin, l[5] - r)),
        (pick(ax.xmax, l[2] + p), pick(ax.ymax, l[4] + q), pick(ax.zmax, l[6] + r)),
    )
end

function _scene_axis(ax::Axis3, box::Tuple{_V3, _V3})::SceneAxis
    lo, hi = box
    font = _resolve_font(getfield(ax, :fonts), attr_convert(Val{:Font}(), :regular))
    ranges = Vector{Float64}[]
    labels = Vector{String}[]
    for i in 1:3
        t = optimize_ticks(lo[i], hi[i]; k_min = 4, k_max = 8)[1]
        push!(ranges, t)
        push!(labels, format_ticks_plain(t; minus_sign = false))
    end
    origin = ntuple3(
        min(lo[1] - 0.1 * (hi[1] - lo[1]), ranges[1][1]), min(lo[2] - 0.1 * (hi[2] - lo[2]), ranges[2][1]),
        min(lo[3] - 0.1 * (hi[3] - lo[3]), ranges[3][1]),
    )
    top(i::Int64) = max(ranges[i][end], hi[i] + 0.1 * (hi[i] - lo[i])) - origin[i]
    w = ntuple3(top(1), top(2), top(3))
    percent = min(w[1], w[2], w[3]) / 100.0
    lines, is_spine, texts = Tuple{_V3, _V3}[], Bool[], SceneText[]
    qz(a::Float64) = qrotation((0.0, 0.0, 1.0), a)
    turns = (qz(-1.5 * pi), qz(1.0 * pi), qrotation((1.0, 0.0, 0.0), -0.5 * pi) * qz(1.0 * pi))
    for i in 1:3
        along = _unit3(i)
        stop = _v3_add(origin, _v3_scale(w[i], along))
        push!(lines, (origin, stop)); push!(is_spine, true)
        j = i == 2 ? 1 : i % 3 + 1
        dir = _unit3(j)
        gap = 0.01 * w[j] * 3.0
        offset = _v3_scale(w[j] + gap, dir)
        ha = i == 1 ? 0.0 : 1.0
        size, name_size = 5.0 * percent, 6.0 * percent
        widest = 0.0
        for (k, t) in enumerate(ranges[i])
            at = _v3_add(_v3_add(origin, _v3_scale(t - origin[i], along)), offset)
            push!(texts, _scene_text(labels[i][k], at, size, ha, turns[i].data, font, _SCENE_GRAY))
            widest = max(widest, _string_advance_width(labels[i][k], size, font))
        end
        half = 0.5 * (ranges[i][end] - ranges[i][1])
        at = _v3_add(_v3_add(_v3_add(origin, _v3_scale(half, along)), _v3_scale(gap + widest, dir)), offset)
        name = i == 1 ? "x" : i == 2 ? "y" : "z"
        push!(texts, _scene_text(name, at, name_size, ha, turns[i].data, font, (0.0, 0.0, 0.0, 1.0)))
        for step in 1:2
            m = mod(i + step - 1, 3) + 1
            for t in ranges[m]
                shift = _v3_scale(t - origin[m], _unit3(m))
                push!(lines, (_v3_add(origin, shift), _v3_add(stop, shift))); push!(is_spine, false)
            end
        end
    end
    blo, bhi = (Inf, Inf, Inf), (-Inf, -Inf, -Inf)
    for (a, b) in lines
        blo, bhi = _grow3(blo, bhi, a)
        blo, bhi = _grow3(blo, bhi, b)
    end
    asc, desc = _font_extent(font)
    for t in texts
        n = _string_advance_width(t.text, 1.0, font)
        for x in (0.0, n), y in (-desc, asc)
            blo, bhi = _grow3(blo, bhi, _v3_add(t.at, _v3_add(_v3_scale(x, t.ex), _v3_scale(y, t.ey))))
        end
    end
    return SceneAxis(lines, is_spine, texts, blo, bhi)
end
_grow3(lo::_V3, hi::_V3, p::_V3)::Tuple{_V3, _V3} = (
    (min(lo[1], p[1]), min(lo[2], p[2]), min(lo[3], p[3])), (max(hi[1], p[1]), max(hi[2], p[2]), max(hi[3], p[3])),
)
"A text whose anchor is at the left or right end and halfway up."
function _scene_text(
    s::String, at::_V3, size::Float64, ha::Float64, q::NTuple{4, Float64}, font::FontSpec, color::RGBA4,
)::SceneText
    ex, ey = _v3_scale(size, _turn(q, (1.0, 0.0, 0.0))), _v3_scale(size, _turn(q, (0.0, 1.0, 0.0)))
    asc, desc = _font_extent(font)
    x, y = -ha * _string_advance_width(s, 1.0, font), -0.5 * (asc - desc)
    return SceneText(s, _v3_add(at, _v3_add(_v3_scale(x, ex), _v3_scale(y, ey))), ex, ey, color)
end

# ── Camera ───────────────────────────────────────────────────────────────────
"The camera for a scene that takes up `lo..hi` (Makie `center!` and `update_cam!`)."
function _scene_camera(v::SceneView, lo::_V3, hi::_V3, area::Rect2, lights::SceneLights)::Camera3D
    w = _v3_sub(hi, lo)
    lo, hi = _v3_sub(lo, _v3_scale(0.01, w)), _v3_add(hi, _v3_scale(0.01, w))
    w = _v3_sub(hi, lo)
    radius = 0.5 * sqrt(_v3_dot(w, w))
    t = tan(0.5 * v.fov * pi / 180.0)
    eye, look, up = v.eyeposition, v.lookat, _v3_normalize(v.upvector)
    if v.center
        dir = _v3_normalize(_v3_sub(eye, look))
        look = _v3_scale(0.5, _v3_add(lo, hi))
        eye = _v3_add(look, _v3_scale((v.orthographic ? radius : radius / t) * v.zoom, dir))
        up = _v3_normalize(_v3_cross(dir, _v3_cross(up, dir)))
    end
    away = _v3_sub(eye, look)
    dist = sqrt(_v3_dot(away, away))
    near, far = 0.1 * dist, 2.0 * max(radius / t, dist)
    view, xaxis, yaxis, zaxis = _makie_lookat(eye, look, up)
    aspect = max(1.0, area.w) / max(1.0, area.h)
    proj = if v.orthographic
        (
            1.0 / (dist * aspect), 0.0, 0.0, 0.0,
            0.0, 1.0 / dist, 0.0, 0.0,
            0.0, 0.0, -2.0 / (far - near), 0.0,
            0.0, 0.0, -(far + near) / (far - near), 1.0,
        )
    else
        _makie_perspectiveprojection(v.fov, aspect, near, far)
    end
    return Camera3D(
        _mat4_identity(), view, proj, _mat4_mul(proj, view), (1.0, 1.0, 1.0), eye, look,
        _v3_normalize(_v3_sub(look, eye)), up, near, far, area, _light_direction(lights, view), lights.color,
        lights.ambient,
    )
end

# ── Drawing ──────────────────────────────────────────────────────────────────
const _SCENE_FONT_PX = 64.0
function _draw_scene_text!(ctx, cam::Camera3D, t::SceneText, font::FontSpec)
    set_font(ctx, font.family, _SCENE_FONT_PX, font.weight, font.italic)
    set_text_align(ctx, Int64(0))
    set_text_baseline(ctx, Int64(0))
    c = t.color
    set_fill_rgba(ctx, 255.0 * c[1], 255.0 * c[2], 255.0 * c[3], c[4])
    pen = 0.0
    for ch in t.text # every letter gets its own perspective, as in CairoMakie
        s = string(ch)
        o = _v3_add(t.at, _v3_scale(pen, t.ex))
        x, y = _v3_add(o, t.ex), _v3_sub(o, t.ey)
        p = project_point_3d(cam, o[1], o[2], o[3])
        a = project_point_3d(cam, x[1], x[2], x[3])
        b = project_point_3d(cam, y[1], y[2], y[3])
        save(ctx)
        translate(ctx, p[1], p[2])
        k = 1.0 / _SCENE_FONT_PX
        transform(ctx, k * (a[1] - p[1]), k * (a[2] - p[2]), k * (b[1] - p[1]), k * (b[2] - p[2]), 0.0, 0.0)
        fill_text_str(ctx, s, 0.0, 0.0)
        restore(ctx)
        pen += _string_advance_width(s, 1.0, font)
    end
    return nothing
end

function draw_scene_axis!(ctx, ax::Axis3, res::ResolvedAxis3, irect::Rect2)
    v = getfield(ax, :scene_view)
    area = _round_corners(irect)
    save(ctx)
    begin_path(ctx)
    rect(ctx, area.x, area.y, area.w, area.h)
    clip_nonzero(ctx)
    bg = ax.backgroundcolor
    if bg[4] > 0.0
        set_fill_rgba(ctx, 255.0 * bg[1], 255.0 * bg[2], 255.0 * bg[3], bg[4])
        fill_rect(ctx, area.x, area.y, area.w, area.h)
    end
    box = _scene_box(ax)
    lo, hi = box
    axis = SceneAxis(Tuple{_V3, _V3}[], Bool[], SceneText[], lo, hi)
    if v.show_axis
        axis = _scene_axis(ax, box)
        lo, hi = axis.lo, axis.hi
    end
    l = _with_arrow_shapes(_plots_limits3(ax), ax, _scene_camera(v, lo, hi, area, getfield(ax, :lights)))
    if all(isfinite, l)
        lo, hi = v.show_axis ? _grow3(lo, hi, (l[1], l[3], l[5])) : ((l[1], l[3], l[5]), (l[2], l[4], l[6]))
        lo, hi = _grow3(lo, hi, (l[2], l[4], l[6]))
    end
    cam = _scene_camera(v, lo, hi, area, getfield(ax, :lights))
    font = _resolve_font(getfield(ax, :fonts), attr_convert(Val{:Font}(), :regular))
    for t in axis.texts
        _draw_scene_text!(ctx, cam, t, font)
    end
    set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
    for (k, (a, b)) in enumerate(axis.lines)
        p, q = project_point_3d(cam, a[1], a[2], a[3]), project_point_3d(cam, b[1], b[2], b[3])
        axis.is_spine[k] ? _set_stroke!(ctx, (0.0, 0.0, 0.0, 1.0), 1.5) : _set_stroke!(ctx, _SCENE_GRID, 1.0)
        begin_path(ctx)
        move_to(ctx, p[1], p[2])
        line_to(ctx, q[1], q[2])
        stroke(ctx)
    end
    t = AxisTransform(
        irect.x, irect.y, irect.w, irect.h, irect.x, irect.w, -(irect.y + irect.h), irect.h, IDENTITY_SCALE,
        IDENTITY_SCALE, false, false,
    )
    _draw_axis3_plots!(ctx, ax, res, cam, t)
    restore(ctx)
    _draw_axis_legends!(ctx, ax, area)
    return nothing
end
