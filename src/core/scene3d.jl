# Backend-agnostic 3D scene IR, camera math, and vertex/index buffer types.
#
# Grounded directly in Makie v0.24 (src/camera/projection_math.jl,
# src/makielayout/blocks/axis3d.jl, src/lighting.jl) and CairoMakie v0.15
# (src/mesh.jl). Concrete-typed pure Julia (Float64 / Int64 / NTuple) so
# every operation compiles cleanly to WasmGC via WasmTarget v0.7 AND keeps
# buffers/camera matrices cleanly decoupled for a future WebGL2/WebGPU backend.

const _V3 = NTuple{3, Float64}
const _V4 = NTuple{4, Float64}
# Column-major 4x4 matrix: entry (r, c) is at index (c - 1) * 4 + r
const _M4 = NTuple{16, Float64}

# Makie v0.24 default lighting (src/theming.jl + src/basic_plots.jl)
const DEFAULT_LIGHT_DIR_CAM = (-0.45679495, -0.6293204, -0.6287243)
const DEFAULT_LIGHT_COLOR = (0.5, 0.5, 0.5)
const DEFAULT_AMBIENT_COLOR = (0.45, 0.45, 0.45)
const DEFAULT_DIFFUSE = 1.0
const DEFAULT_SPECULAR = 0.2
const DEFAULT_SHININESS = 32.0

# Aspect & viewmode enums for Axis3
const ASPECT3_TUPLE = Int64(0)
const ASPECT3_DATA = Int64(1)
const ASPECT3_EQUAL = Int64(2)

const VIEWMODE_FITZOOM = Int64(0)
const VIEWMODE_FIT = Int64(1)
const VIEWMODE_STRETCH = Int64(2)
const VIEWMODE_FREE = Int64(3)

# ── Pure-Julia 3D Vector & 4x4 Matrix Math ───────────────────────────────────

@inline _v3_add(a::_V3, b::_V3)::_V3 = (a[1] + b[1], a[2] + b[2], a[3] + b[3])
@inline _v3_sub(a::_V3, b::_V3)::_V3 = (a[1] - b[1], a[2] - b[2], a[3] - b[3])
@inline _v3_scale(s::Float64, a::_V3)::_V3 = (s * a[1], s * a[2], s * a[3])
@inline _v3_dot(a::_V3, b::_V3)::Float64 = a[1] * b[1] + a[2] * b[2] + a[3] * b[3]

@inline function _v3_cross(a::_V3, b::_V3)::_V3
    return (a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1])
end

@inline function _v3_norm(a::_V3)::Float64
    return sqrt(a[1] * a[1] + a[2] * a[2] + a[3] * a[3])
end

@inline function _v3_normalize(a::_V3)::_V3
    n = _v3_norm(a)
    n > 0.0 || return (0.0, 0.0, 0.0)
    invn = 1.0 / n
    return (a[1] * invn, a[2] * invn, a[3] * invn)
end

@inline function _mat4_identity()::_M4
    return (1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0)
end

@inline function _mat4_translation(tx::Float64, ty::Float64, tz::Float64)::_M4
    return (1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, tx, ty, tz, 1.0)
end

@inline function _mat4_scale(sx::Float64, sy::Float64, sz::Float64)::_M4
    return (sx, 0.0, 0.0, 0.0, 0.0, sy, 0.0, 0.0, 0.0, 0.0, sz, 0.0, 0.0, 0.0, 0.0, 1.0)
end

@inline function _mat4_transform(t::_V3, s::_V3)::_M4
    return (
        s[1],
        0.0,
        0.0,
        0.0,
        0.0,
        s[2],
        0.0,
        0.0,
        0.0,
        0.0,
        s[3],
        0.0,
        t[1],
        t[2],
        t[3],
        1.0,
    )
end

function _mat4_mul(a::_M4, b::_M4)::_M4
    # Column-major product C = A * B
    a11, a21, a31, a41, a12, a22, a32, a42, a13, a23, a33, a43, a14, a24, a34, a44 = a
    b11, b21, b31, b41, b12, b22, b32, b42, b13, b23, b33, b43, b14, b24, b34, b44 = b
    return (
        a11 * b11 + a12 * b21 + a13 * b31 + a14 * b41,
        a21 * b11 + a22 * b21 + a23 * b31 + a24 * b41,
        a31 * b11 + a32 * b21 + a33 * b31 + a34 * b41,
        a41 * b11 + a42 * b21 + a43 * b31 + a44 * b41,
        a11 * b12 + a12 * b22 + a13 * b32 + a14 * b42,
        a21 * b12 + a22 * b22 + a23 * b32 + a24 * b42,
        a31 * b12 + a32 * b22 + a33 * b32 + a34 * b42,
        a41 * b12 + a42 * b22 + a43 * b32 + a44 * b42,
        a11 * b13 + a12 * b23 + a13 * b33 + a14 * b43,
        a21 * b13 + a22 * b23 + a23 * b33 + a24 * b43,
        a31 * b13 + a32 * b23 + a33 * b33 + a34 * b43,
        a41 * b13 + a42 * b23 + a43 * b33 + a44 * b43,
        a11 * b14 + a12 * b24 + a13 * b34 + a14 * b44,
        a21 * b14 + a22 * b24 + a23 * b34 + a24 * b44,
        a31 * b14 + a32 * b24 + a33 * b34 + a34 * b44,
        a41 * b14 + a42 * b24 + a43 * b34 + a44 * b44,
    )
end

@inline function _mat4_mul_point(m::_M4, x::Float64, y::Float64, z::Float64)::_V4
    return (
        m[1] * x + m[5] * y + m[9] * z + m[13],
        m[2] * x + m[6] * y + m[10] * z + m[14],
        m[3] * x + m[7] * y + m[11] * z + m[15],
        m[4] * x + m[8] * y + m[12] * z + m[16],
    )
end

# Exact port of Makie.lookat_basis + Makie.lookat (projection_math.jl)
function _makie_lookat_basis(eye::_V3, look::_V3, up::_V3)::Tuple{
    _M4,
    _V3,
    _V3,
    _V3,
}
    zaxis = _v3_normalize(_v3_sub(eye, look))
    # Guard pole degeneracy when elevation == ±pi/2
    raw_x = _v3_cross(up, zaxis)
    if _v3_norm(raw_x) < 1.0e-12
        raw_x = _v3_cross((0.0, 1.0, 0.0), zaxis)
    end
    xaxis = _v3_normalize(raw_x)
    yaxis = _v3_normalize(_v3_cross(zaxis, xaxis))
    m = (
        xaxis[1],
        yaxis[1],
        zaxis[1],
        0.0,
        xaxis[2],
        yaxis[2],
        zaxis[2],
        0.0,
        xaxis[3],
        yaxis[3],
        zaxis[3],
        0.0,
        0.0,
        0.0,
        0.0,
        1.0,
    )
    return m, xaxis, yaxis, zaxis
end

function _makie_lookat(eye::_V3, look::_V3, up::_V3)::Tuple{
    _M4,
    _V3,
    _V3,
    _V3,
}
    basis, xaxis, yaxis, zaxis = _makie_lookat_basis(eye, look, up)
    v = _mat4_mul(basis, _mat4_translation(-eye[1], -eye[2], -eye[3]))
    return v, xaxis, yaxis, zaxis
end

# Exact port of Makie.frustum + Makie.perspectiveprojection (projection_math.jl)
function _makie_frustum(
    left::Float64,
    right::Float64,
    bottom::Float64,
    top::Float64,
    znear::Float64,
    zfar::Float64,
)::_M4
    (right == left || bottom == top || znear == zfar) && return _mat4_identity()
    return (
        2.0 * znear / (right - left),
        0.0,
        0.0,
        0.0,
        0.0,
        2.0 * znear / (top - bottom),
        0.0,
        0.0,
        (right + left) / (right - left),
        (top + bottom) / (top - bottom),
        -(zfar + znear) / (zfar - znear),
        -1.0,
        0.0,
        0.0,
        (-2.0 * znear * zfar) / (zfar - znear),
        0.0,
    )
end

function _makie_perspectiveprojection(
    fovy_deg::Float64,
    aspect::Float64,
    znear::Float64,
    zfar::Float64,
)::_M4
    h = tan(fovy_deg / 360.0 * pi) * znear
    w = h * aspect
    return _makie_frustum(-w, w, -h, h, znear, zfar)
end

# ── Camera3D (Decoupled Makie Camera State) ──────────────────────────────────

"""
    Camera3D

Backend-agnostic 3D camera state matching `Makie.Axis3`'s exact `calculate_matrices`
pipeline. Consumed by the Canvas2D z-buffered rasterizer today and ready to feed
WebGL2 / WebGPU uniform buffers directly.
"""
struct Camera3D
    model::_M4
    view::_M4
    projection::_M4
    projectionview::_M4 # projection * view * model (data -> clip)
    model_scales::_V3   # diagonal of model upper-3x3 (for normal matrix)
    eyeposition::_V3
    lookat::_V3
    view_direction::_V3
    upvector::_V3
    near::Float64
    far::Float64
    viewport::Rect2        # expanded scenearea in Canvas2D y-down pixels
    light_dir_world::_V3 # world-space directional light vector
    light_color::_V3
    ambient::_V3
end

"The light of a 3D axis: one color from everywhere and one from a direction."
mutable struct SceneLights
    ambient::_V3
    color::_V3
    direction::_V3 # the way the light goes
    camera_relative::Bool # the light moves with the camera
end
SceneLights() = SceneLights(DEFAULT_AMBIENT_COLOR, DEFAULT_LIGHT_COLOR, DEFAULT_LIGHT_DIR_CAM, true)

"Direction of the light among the data; `view` is the camera's own rotation."
function _light_direction(l::SceneLights, view::_M4)::_V3
    d = l.direction
    l.camera_relative || return _v3_normalize(d)
    return _v3_normalize((
        view[1] * d[1] + view[2] * d[2] + view[3] * d[3],
        view[5] * d[1] + view[6] * d[2] + view[7] * d[3],
        view[9] * d[1] + view[10] * d[2] + view[11] * d[3],
    ))
end

"""
    calculate_axis3_camera(xmin, xmax, ymin, ymax, zmin, zmax, scenearea,
                           prot_l, prot_r, prot_b, prot_t,
                           elevation, azimuth, perspectiveness,
                           aspect_mode, aspect_xyz, viewmode,
                           xreversed, yreversed, zreversed,
                           zoom_mult, near_limit) -> Camera3D

Exact pure-Julia port of `Makie.calculate_matrices` + `Makie.projectionmatrix`
(`src/makielayout/blocks/axis3d.jl`).
"""
function calculate_axis3_camera(
    xmin::Float64,
    xmax::Float64,
    ymin::Float64,
    ymax::Float64,
    zmin::Float64,
    zmax::Float64,
    scenearea::Rect2,
    prot_l::Float64,
    prot_r::Float64,
    prot_b::Float64,
    prot_t::Float64,
    elevation::Float64,
    azimuth::Float64,
    perspectiveness::Float64,
    aspect_mode::Int64,
    aspect_xyz::_V3,
    viewmode::Int64,
    xreversed::Bool,
    yreversed::Bool,
    zreversed::Bool,
    zoom_mult::Float64,
    near_limit::Float64,
    offset::NTuple{2, Float64} = (0.0, 0.0),
    lights::SceneLights = SceneLights(),
)::Camera3D
    ox = xmin
    oy = ymin
    oz = zmin
    wx = xmax - xmin
    wy = ymax - ymin
    wz = zmax - zmin

    # Reversed axis limits (exact Makie logic)
    lim_ox = ox + (xreversed ? wx : 0.0)
    lim_oy = oy + (yreversed ? wy : 0.0)
    lim_oz = oz + (zreversed ? wz : 0.0)
    lim_wx = xreversed ? -wx : wx
    lim_wy = yreversed ? -wy : wy
    lim_wz = zreversed ? -wz : wz

    # Aspect scaling & bounding-sphere radius
    sx = 1.0
    sy = 1.0
    sz = 1.0
    axis_radius = sqrt(3.0)
    if aspect_mode == ASPECT3_EQUAL
        sx = lim_wx == 0.0 ? 1.0 : 2.0 / lim_wx
        sy = lim_wy == 0.0 ? 1.0 : 2.0 / lim_wy
        sz = lim_wz == 0.0 ? 1.0 : 2.0 / lim_wz
        axis_radius = sqrt(3.0)
    elseif aspect_mode == ASPECT3_DATA
        maxw = max(abs(lim_wx), max(abs(lim_wy), abs(lim_wz)))
        maxw > 0.0 || (maxw = 1.0)
        sx = (lim_wx < 0.0 ? -2.0 : 2.0) / maxw
        sy = (lim_wy < 0.0 ? -2.0 : 2.0) / maxw
        sz = (lim_wz < 0.0 ? -2.0 : 2.0) / maxw
        axis_radius = sqrt((lim_wx / maxw)^2 + (lim_wy / maxw)^2 + (lim_wz / maxw)^2)
    else
        ax, ay, az = aspect_xyz
        maxa = max(abs(ax), max(abs(ay), abs(az)))
        maxa > 0.0 || (maxa = 1.0)
        nax = ax / maxa
        nay = ay / maxa
        naz = az / maxa
        sx = lim_wx == 0.0 ? 1.0 : (2.0 / lim_wx) * nax
        sy = lim_wy == 0.0 ? 1.0 : (2.0 / lim_wy) * nay
        sz = lim_wz == 0.0 ? 1.0 : (2.0 / lim_wz) * naz
        axis_radius = sqrt(nax * nax + nay * nay + naz * naz)
    end

    # Guard degenerate scales
    abs(sx) < 1.0e-30 && (sx = sx < 0.0 ? -1.0 : 1.0)
    abs(sy) < 1.0e-30 && (sy = sy < 0.0 ? -1.0 : 1.0)
    abs(sz) < 1.0e-30 && (sz = sz < 0.0 ? -1.0 : 1.0)

    # Center and scale data bbox into [-1..1] box
    model = _mat4_mul(
        _mat4_translation(-0.5 * lim_wx * sx, -0.5 * lim_wy * sy, -0.5 * lim_wz * sz),
        _mat4_mul(_mat4_scale(sx, sy, sz), _mat4_translation(-lim_ox, -lim_oy, -lim_oz)),
    )

    p_clamped = clamp(perspectiveness, 0.0, 1.0)
    fov = 0.5 + 89.5 * p_clamped
    half_fov_rad = (0.5 * fov) * (pi / 180.0)
    zm = zoom_mult > 0.0 ? zoom_mult : 1.0
    radius = zm * axis_radius / sin(half_fov_rad)

    ce = cos(elevation)
    se = sin(elevation)
    camdir = (ce * cos(azimuth), ce * sin(azimuth), se)
    eyepos = _v3_scale(radius, camdir)
    look = (0.0, 0.0, 0.0)
    if viewmode == VIEWMODE_FREE && offset != (0.0, 0.0)
        ux = (-sin(azimuth), cos(azimuth), 0.0)
        uy = _v3_cross(camdir, ux)
        look = _v3_scale(zm * axis_radius, _v3_add(_v3_scale(offset[1], ux), _v3_scale(offset[2], uy)))
        eyepos = _v3_add(eyepos, look)
    end

    view, xaxis, yaxis, zaxis = _makie_lookat(eyepos, look, (0.0, 0.0, 1.0))

    near_val = max(near_limit > 0.0 ? near_limit : 1.0e-3, radius - axis_radius)
    far_val = max((1.0 + 1.0e-3) * near_val, radius + axis_radius)

    vw = max(1.0, scenearea.w)
    vh = max(1.0, scenearea.h)
    aspect_ratio = vw / vh
    fov_eff = vh > vw ? (fov / aspect_ratio) : fov

    pm = _makie_perspectiveprojection(fov_eff, aspect_ratio, near_val, far_val)

    dx = (prot_l - prot_r) / vw
    dy = (prot_b - prot_t) / vh
    eff_w = max(1.0, vw - prot_l - prot_r)
    eff_h = max(1.0, vh - prot_b - prot_t)

    vm = _mat4_mul(view, model)
    pvm_raw = _mat4_mul(pm, vm)

    if viewmode == VIEWMODE_FITZOOM || viewmode == VIEWMODE_STRETCH
        w_eff = eff_w / vw
        h_eff = eff_h / vh
        maxx = 0.0
        maxy = 0.0
        for ix in 0:1
            cx = ix == 0 ? xmin : xmax
            for iy in 0:1
                cy = iy == 0 ? ymin : ymax
                for iz in 0:1
                    cz = iz == 0 ? zmin : zmax
                    p4 = _mat4_mul_point(pvm_raw, cx, cy, cz)
                    w4 = abs(p4[4]) > 1.0e-30 ? p4[4] : 1.0
                    axv = abs(p4[1] / (w_eff * w4))
                    ayv = abs(p4[2] / (h_eff * w4))
                    axv > maxx && (maxx = axv)
                    ayv > maxy && (maxy = ayv)
                end
            end
        end
        ratio_x = maxx > 1.0e-12 ? 1.0 / maxx : 1.0
        ratio_y = maxy > 1.0e-12 ? 1.0 / maxy : 1.0
        if viewmode == VIEWMODE_FITZOOM
            # When zoom_mult != 1.0, allow user zoom to scale the fitted box
            s = min(ratio_x, ratio_y) / zm
            pm = _mat4_mul(_mat4_transform((dx, dy, 0.0), (s, s, 1.0)), pm)
        else
            pm = _mat4_mul(
                _mat4_transform((dx, dy, 0.0), (ratio_x / zm, ratio_y / zm, 1.0)),
                pm,
            )
        end
    else
        wh = min(eff_w, eff_h) / min(vw, vh)
        pm = _mat4_mul(_mat4_transform((dx, dy, 0.0), (wh, wh, 1.0)), pm)
    end

    pv = _mat4_mul(pm, vm)

    view_dir = _v3_normalize(_v3_sub(look, eyepos))

    return Camera3D(
        model,
        view,
        pm,
        pv,
        (sx, sy, sz),
        eyepos,
        look,
        view_dir,
        yaxis,
        near_val,
        far_val,
        scenearea,
        _light_direction(lights, view),
        lights.color,
        lights.ambient,
    )
end

"""
    project_point_3d(cam::Camera3D, x, y, z) -> (px, py, ndc_z)

Project a 3D data point `(x, y, z)` to Canvas2D y-down pixel coordinates `(px, py)`
and NDC depth `ndc_z` (smaller = nearer camera, matching the z-buffer convention).
"""
@inline function project_point_3d(
    cam::Camera3D,
    x::Float64,
    y::Float64,
    z::Float64,
)::NTuple{3, Float64}
    c = _mat4_mul_point(cam.projectionview, x, y, z)
    w = c[4]
    if abs(w) < 1.0e-30
        return (NaN, NaN, Inf)
    end
    invw = 1.0 / w
    nx = c[1] * invw
    ny = c[2] * invw
    nz = c[3] * invw
    vp = cam.viewport
    px = vp.x + 0.5 * (nx + 1.0) * vp.w
    py = vp.y + 0.5 * (1.0 - ny) * vp.h
    return (px, py, nz)
end

@inline function model_point_3d(cam::Camera3D, x::Float64, y::Float64, z::Float64)::_V3
    p = _mat4_mul_point(cam.model, x, y, z)
    return (p[1], p[2], p[3])
end

# ── Backend-Agnostic 3D Geometry Buffer IR ───────────────────────────────────
# Clean GPU/CPU buffer layouts: Canvas2D rasterizer reads them directly today,
# and a future WebGL2 / WebGPU host backend uploads the exact same flat arrays.

const _Pt = NTuple{2, Float64}

"Colors by row and column: a picture, or a `matcap`."
struct Picture
    rows::Int64
    pixels::Vector{NTuple{4, Float64}}
end
const NO_PICTURE = Picture(Int64(0), NTuple{4, Float64}[])
_picture(::Unset)::Picture = NO_PICTURE
_picture(m::AbstractMatrix)::Picture = Picture(Int64(size(m, 1)), NTuple{4, Float64}[_color(c) for c in vec(collect(m))])

"A closed shape with one normal per corner, for `meshscatter!` and `arrows3d!`."
struct SolidMesh
    points::Vector{_V3}
    normals::Vector{_V3}
    faces::Vector{Int64} # three per triangle
end

"""
    MeshBuffer3D

Indexed triangle mesh in 3D data space with optional smooth per-vertex normals,
per-vertex RGBA colors, and Blinn-Phong material parameters.
"""
mutable struct MeshBuffer3D
    px::Vector{Float64}
    py::Vector{Float64}
    pz::Vector{Float64}
    nx::Vector{Float64} # empty => auto-computed on render or flat
    ny::Vector{Float64}
    nz::Vector{Float64}
    r::Vector{Float64}
    g::Vector{Float64}
    b::Vector{Float64}
    a::Vector{Float64}
    faces::Vector{Int64} # 1-based flat triangle triples
    shading::Bool
    diffuse::_V3 # shares of red, green and blue
    specular::_V3
    shininess::Float64
    transparency::Bool
    style::PlotStyle
    label::String
    bounds::NTuple{6, Float64} # what counts for the limits (NaN = the corners)
    backlight::Float64 # share of light from behind
    matcap::Picture
    symbol::Int64 # kind of legend symbol
    centers::Vector{_V3} # of markers that do not stretch with the axis, each with as many corners
end
MeshBuffer3D(a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p, q, r, s, t, u, v) =
    MeshBuffer3D(a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p, q, r, s, t, u, v, _V3[])
_light3(v::Real)::_V3 = (Float64(v), Float64(v), Float64(v))
_light3(v)::_V3 = (Float64(v[1]), Float64(v[2]), Float64(v[3]))
const _NO_BOUNDS = (NaN, NaN, NaN, NaN, NaN, NaN)
MeshBuffer3D(a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p, q, r) =
    MeshBuffer3D(a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p, q, r, _NO_BOUNDS, 0.0, NO_PICTURE, LEGEND_ELEM_MESH)

"Lines or separate segments in 3D: a 2D line plot, which holds x, y and all attributes, and z."
mutable struct LineBuffer3D
    pz::Vector{Float64}
    plot::LinesPlot
    is_segments::Bool
    depth_bias::Float64 # keeps a wireframe on a surface visible
    labels::Vector{LineLabels} # of contour lines; empty or one entry
end
LineBuffer3D(z, plot, segments, bias) = LineBuffer3D(z, plot, segments, bias, LineLabels[])

"Markers in 3D: a 2D scatter plot, which holds x, y and all attributes, and z."
mutable struct ScatterBuffer3D
    pz::Vector{Float64}
    plot::ScatterPlot
end

"""
Arrows in a 3D axis. Their shapes are built while drawing; `buffer` holds what they share
with meshes (light, colormap, limits, label).
"""
mutable struct Arrows3D
    from::Vector{_V3}
    dir::Vector{_V3}
    tailcolors::Vector{NTuple{4, Float64}}
    shaftcolors::Vector{NTuple{4, Float64}}
    tipcolors::Vector{NTuple{4, Float64}}
    tailradius::Float64
    taillength::Float64
    shaftradius::Float64
    shaftlength::Float64 # NaN = what is left of the length
    minshaft::Float64
    maxshaft::Float64
    tipradius::Float64
    tiplength::Float64
    markerscale::Float64 # NaN = from the size of the data
    quality::Int64
    tail::SolidMesh # own shapes of the parts, without corners = default
    shaft::SolidMesh
    tip::SolidMesh
    buffer::MeshBuffer3D
end

# Attributes that a 3D plot does not hold itself come from the 2D plot or the style behind it.
const Plot3D = Union{MeshBuffer3D, LineBuffer3D, ScatterBuffer3D, Arrows3D}
_behind(p::Arrows3D, s::Symbol) = getproperty(getfield(p, :buffer), s)
function _behind(p::MeshBuffer3D, s::Symbol)
    st = getfield(p, :style)
    s === :colormap && return st.cmap.spec
    s === :colorrange_min && return st.cmap.lo
    s === :colorrange_max && return st.cmap.hi
    return getfield(st, s)
end
_behind(p::Union{LineBuffer3D, ScatterBuffer3D}, s::Symbol) = s === :px ? getfield(p, :plot).x :
    s === :py ? getfield(p, :plot).y : getproperty(getfield(p, :plot), s)
@inline Base.getproperty(p::T, s::Symbol) where {T <: Plot3D} =
    hasfield(T, s) ? getfield(p, s) : _behind(p, s)
@inline function Base.setproperty!(p::T, s::Symbol, v) where {T <: Plot3D}
    hasfield(T, s) && return setfield!(p, s, _as_field(fieldtype(T, s), v))
    p isa MeshBuffer3D && s === :color && return _paint!(p, v)
    p isa MeshBuffer3D && s === :visible && return _set_visible!(getfield(p, :style), v)
    p isa MeshBuffer3D && (s === :alpha || Val{s}() isa _MapSetting) && return _mesh_change!(p, Val{s}(), v)
    p isa MeshBuffer3D && !hasfield(PlotStyle, s) && error("this cannot be changed after the plot is made")
    p isa MeshBuffer3D && return setfield!(getfield(p, :style), s, convert(fieldtype(PlotStyle, s), v))
    return setproperty!(p isa Arrows3D ? getfield(p, :buffer) : getfield(p, :plot), s, v)
end

"""
Where a flat plot lies in a 3D axis: its point (a, b) is drawn at `at + a * ex + b * ey`.
Points with their own height keep it in `z`.
"""
struct Place3
    at::_V3
    ex::_V3
    ey::_V3
    z::Vector{Float64} # one per point (empty = flat)
end
_on(p::Place3, a::Float64, b::Float64, i::Integer = 0)::_V3 = (
    p.at[1] + a * p.ex[1] + b * p.ey[1], p.at[2] + a * p.ex[2] + b * p.ey[2],
    p.at[3] + a * p.ex[3] + b * p.ey[3] + (isempty(p.z) || i == 0 ? 0.0 : p.z[min(i, length(p.z))]),
)

# ── Vertex Normals & Blinn-Phong Shading (Exact CairoMakie Parity) ───────────

"""
    compute_vertex_normals!(nx, ny, nz, px, py, pz, faces)

Accumulate area-weighted smooth vertex normals for an indexed triangle mesh
(NaN-safe, matching `Makie.nan_aware_normals`).
"""
function compute_vertex_normals(
    px::Vector{Float64},
    py::Vector{Float64},
    pz::Vector{Float64},
    faces::Vector{Int64},
    quads::Bool = false, # two triangles (a, b, c), (a, c, d) count once, with the first as normal
)::Tuple{Vector{Float64}, Vector{Float64}, Vector{Float64}}
    nv = length(px)
    nx = zeros(Float64, nv)
    ny = zeros(Float64, nv)
    nz = zeros(Float64, nv)
    nfaces = div(length(faces), 3)
    for fi in 1:nfaces
        quads && iseven(fi) && continue
        i1 = faces[3 * fi - 2]
        i2 = faces[3 * fi - 1]
        i3 = faces[3 * fi]
        x1 = px[i1]
        y1 = py[i1]
        z1 = pz[i1]
        x2 = px[i2]
        y2 = py[i2]
        z2 = pz[i2]
        x3 = px[i3]
        y3 = py[i3]
        z3 = pz[i3]
        (
            isfinite(x1) &&
                isfinite(y1) &&
                isfinite(z1) &&
                isfinite(x2) &&
                isfinite(y2) &&
                isfinite(z2) &&
                isfinite(x3) &&
                isfinite(y3) &&
                isfinite(z3)
        ) || continue
        e1x = x2 - x1
        e1y = y2 - y1
        e1z = z2 - z1
        e2x = x3 - x1
        e2y = y3 - y1
        e2z = z3 - z1
        fx = e1y * e2z - e1z * e2y
        fy = e1z * e2x - e1x * e2z
        fz = e1x * e2y - e1y * e2x
        nx[i1] += fx
        ny[i1] += fy
        nz[i1] += fz
        nx[i2] += fx
        ny[i2] += fy
        nz[i2] += fz
        nx[i3] += fx
        ny[i3] += fy
        nz[i3] += fz
        if quads
            i4 = faces[3 * fi + 3]
            nx[i4] += fx
            ny[i4] += fy
            nz[i4] += fz
        end
    end
    for i in 1:nv
        len = sqrt(nx[i] * nx[i] + ny[i] * ny[i] + nz[i] * nz[i])
        if len > 1.0e-20
            invl = 1.0 / len
            nx[i] *= invl
            ny[i] *= invl
            nz[i] *= invl
        end
    end
    return nx, ny, nz
end

"""
Color of a corner under the light of the scene. Port of `CairoMakie._calculate_shaded_vertexcolors`
(`src/mesh.jl:204`), with the `backlight` that GLMakie adds for the side facing away.
"""
@inline function shade_vertex_blinn_phong(
    N::_V3, view::_V3, r::Float64, g::Float64, b::Float64, a::Float64, cam::Camera3D,
    diffuse::_V3, specular::_V3, shininess::Float64, backlight::Float64 = 0.0,
)::NTuple{4, Float64}
    L, lc, amb = cam.light_dir_world, cam.light_color, cam.ambient
    d = -_v3_dot(L, N)
    h = -_v3_dot(_v3_normalize(_v3_add(L, view)), N)
    diff = d > 0.0 ? d : -backlight * d
    spec = h > 0.0 ? h^shininess : backlight > 0.0 && h < 0.0 ? backlight * (-h)^shininess : 0.0
    return (
        clamp((amb[1] + lc[1] * diff * diffuse[1]) * r + lc[1] * specular[1] * spec, 0.0, 1.0),
        clamp((amb[2] + lc[2] * diff * diffuse[2]) * g + lc[2] * specular[2] * spec, 0.0, 1.0),
        clamp((amb[3] + lc[3] * diff * diffuse[3]) * b + lc[3] * specular[3] * spec, 0.0, 1.0), a,
    )
end

# ── Axis3 Block Struct (defined here so Figure / NestedGrid can hold Vector{Axis3}) ──

const PLOT3D_MESH = Int64(1)
const PLOT3D_LINES = Int64(2)
const PLOT3D_SCATTER = Int64(3)
const PLOT3D_ARROWS = Int64(4)
const PLOT3D_FLAT = Int64(5)

"The camera of an `LScene`, see `scene_axis.jl`. An `Axis3` has its own and leaves this off."
mutable struct SceneView
    on::Bool
    show_axis::Bool
    center::Bool # aim at the middle of the plots
    eyeposition::_V3
    lookat::_V3
    upvector::_V3
    fov::Float64 # degrees
    orthographic::Bool
    zoom::Float64 # of the distance from the plots, with `center`
end
SceneView() = SceneView(false, true, true, (3.0, 3.0, 3.0), (0.0, 0.0, 0.0), (0.0, 0.0, 1.0), 45.0, false, 1.0)

"""
    Axis3(figure_position; title = "", xlabel = "x", ylabel = "y", zlabel = "z",
          azimuth = 1.275π, elevation = π/8, perspectiveness = 0.0,
          aspect = (1.0, 1.0, 2/3), viewmode = :fitzoom, protrusions = 30, ...)

A 3D axis matching `Makie.Axis3` v0.24 defaults, camera projection math,
back-wall grids, spines, ticks, and labels. Compiles natively to WasmGC.
"""
mutable struct Axis3
    row::Int64
    col::Int64
    row2::Int64
    col2::Int64
    attrs::Axis3Attrs
    fonts::ThemeFonts
    theme::Theme
    zoom_mult::Float64 # above 1 = further away
    axis_offset::NTuple{2, Float64} # shift of the view to the right and up (`viewmode = :free`)
    aspect_mode::Int64
    aspect_xyz::_V3
    # Limits (NaN = automatic)
    xmin::Float64
    xmax::Float64
    ymin::Float64
    ymax::Float64
    zmin::Float64
    zmax::Float64
    # Backend-agnostic 3D geometry buffers
    meshes::Vector{MeshBuffer3D}
    lines::Vector{LineBuffer3D}
    scatters::Vector{ScatterBuffer3D}
    arrows::Vector{Arrows3D}
    plot_order::Vector{Tuple{Int64, Int64}}
    flat::Axis # flat plots and text, drawn at `places`
    places::Vector{Place3} # one per entry of `flat.plot_order`
    scene_view::SceneView
    lights::SceneLights
    xdim::DimSpec
    ydim::DimSpec
    zdim::DimSpec
end

# Own state first, then the attribute table, as for `Axis`.
@inline function Base.getproperty(ax::Axis3, s::Symbol)
    hasfield(Axis3, s) && return getfield(ax, s)
    s === :scene && return ax # Makie keeps the plots in a scene; here the axis itself holds them
    s === :font_family && return getfield(getfield(ax, :fonts), :regular).family
    return getproperty(getfield(ax, :attrs), s)
end
@inline Base.setproperty!(ax::Axis3, s::Symbol, v) = _set_axis3!(ax, Val{s}(), v)
function _set_axis3!(ax::Axis3, ::Val{S}, v) where {S}
    if hasfield(Axis3, S)
        setfield!(ax, S, convert(fieldtype(Axis3, S), v))
    else
        _setattrs!(getfield(ax, :attrs), NamedTuple{(S,)}((v,)))
    end
    return v
end
