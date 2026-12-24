# 3D Plot API for Axis3 — Makie v0.24 signatures and keyword defaults:
#   surface!, wireframe!, lines!, scatter!, mesh!
#
# All methods populate backend-agnostic Scene3D buffers (MeshBuffer3D,
# LineBuffer3D, ScatterBuffer3D) with concrete types so every recipe compiles
# cleanly to WasmGC via WasmTarget v0.7.

"One color per vertex, as separate columns."
function _rgba_columns(n::Int64, c::RGBA4, cols::Vector{RGBA4})
    r, g, b, a = Vector{Float64}(undef, n), Vector{Float64}(undef, n), Vector{Float64}(undef, n), Vector{Float64}(undef, n)
    for i in 1:n
        r[i], g[i], b[i], a[i] = isempty(cols) ? c : cols[min(i, length(cols))]
    end
    return r, g, b, a
end
_flat_colors(c) = c
_flat_colors(c::AbstractMatrix) = vec(collect(c))
_flat_colors(c::AbstractMatrix{<:Real}) = _flat(c)

function _add_mesh3!(
    ax::Axis3, px::Vector{Float64}, py::Vector{Float64}, pz::Vector{Float64}, faces::Vector{Int64},
    st::PlotStyle, c::RGBA4, cols::Vector{RGBA4}, label;
    shading = true,
    transparency::Bool = false,
    diffuse = DEFAULT_DIFFUSE,
    specular = DEFAULT_SPECULAR,
    shininess::Real = DEFAULT_SHININESS,
    backlight::Real = 0.0,
    matcap = nothing,
    invert_normals::Bool = false,
    quads::Bool = false,
    symbol::Int64 = LEGEND_ELEM_MESH,
)::MeshBuffer3D
    pic = _picture(matcap)
    r, g, b, a = _rgba_columns(Int64(length(px)), c, cols)
    sh = _shading_bool(shading)
    nx, ny, nz = sh || pic.rows > 0 ? compute_vertex_normals(px, py, pz, faces, quads) : (Float64[], Float64[], Float64[])
    if invert_normals
        nx, ny, nz = Float64[-v for v in nx], Float64[-v for v in ny], Float64[-v for v in nz]
    end
    return _push_mesh!(
        ax, MeshBuffer3D(
            px, py, pz, nx, ny, nz, r, g, b, a, faces, sh, _light3(diffuse), _light3(specular),
            Float64(shininess), transparency || st.cmap.alpha < 1.0, st, _label!(st, label), _NO_BOUNDS,
            Float64(backlight), pic, symbol,
        ),
    )
end

# Makie's names for `shading`; the last two both mean shaded.
const NoShading, FastShading, MultiLightShading = :NoShading, :FastShading, :MultiLightShading
@inline function _shading_bool(shading)::Bool
    shading isa Bool && return shading
    shading === :NoShading && return false
    shading === :none && return false
    return true
end

# ── surface! on Axis3 ────────────────────────────────────────────────────────

"""
Add several values one by one. Base's `push!(v, a, b)` and `append!(v, (a, b))` copy the
whole vector on every call once compiled to wasm.
"""
@inline function _push_all!(v::Vector{T}, values::NTuple{N, T}) where {N, T}
    for x in values
        push!(v, x)
    end
    return v
end

function _surface_grid_faces(
    px::Vector{Float64},
    py::Vector{Float64},
    pz::Vector{Float64},
    nx::Int64,
    ny::Int64,
)::Vector{Int64}
    faces = Int64[]
    sizehint!(faces, max(Int64(0), 6 * (nx - 1) * (ny - 1)))
    for j in 1:(ny - 1)
        for i in 1:(nx - 1)
            a = i + (j - 1) * nx
            b = a + 1
            c = a + nx
            d = c + 1
            # Skip quads touching a NaN vertex (matches Makie surface2mesh)
            (
                isfinite(px[a]) &&
                    isfinite(py[a]) &&
                    isfinite(pz[a]) &&
                    isfinite(px[b]) &&
                    isfinite(py[b]) &&
                    isfinite(pz[b]) &&
                    isfinite(px[c]) &&
                    isfinite(py[c]) &&
                    isfinite(pz[c]) &&
                    isfinite(px[d]) &&
                    isfinite(py[d]) &&
                    isfinite(pz[d])
            ) || continue
            _push_all!(faces, (a, b, d, a, d, c))
        end
    end
    return faces
end

function _push_surface_mesh!(
    ax::Axis3,
    px::Vector{Float64},
    py::Vector{Float64},
    pz::Vector{Float64},
    nx::Int64,
    ny::Int64;
    color = nothing,
    shading = true,
    transparency::Bool = false,
    diffuse = DEFAULT_DIFFUSE,
    specular = DEFAULT_SPECULAR,
    shininess::Real = DEFAULT_SHININESS,
    backlight::Real = 0.0,
    interpolate::Bool = true,
    matcap = nothing,
    invert_normals::Bool = false,
    uv_transform = automatic,
    label = "",
    kwargs...,
)::MeshBuffer3D
    st = _style(ax, :Surface; kwargs...)
    _cycle!(ax.flat, :Surface, st, false)
    c, cols = _plot_colors!(ax, :Surface, false, st, color === nothing ? pz : _grid_colors(color, nx, ny, uv_transform))
    return _add_mesh3!(
        ax, px, py, pz, _surface_grid_faces(px, py, pz, nx, ny), st, c, cols, label; shading, transparency,
        diffuse, specular, shininess, backlight, matcap, invert_normals, quads = true, symbol = LEGEND_ELEM_SURFACE,
    )
end
"Colors of the grid points; a picture is spread over the surface."
_grid_colors(c, nx::Int64, ny::Int64, turns) = _flat_colors(c)
function _grid_colors(c::AbstractMatrix, nx::Int64, ny::Int64, turns)
    size(c) == (nx, ny) && turns isa Automatic && return _flat_colors(c)
    at(i::Int64, k::Int64) = k > 1 ? Float64(i - 1) / Float64(k - 1) : 0.0
    return _pick_pixels(c, _Pt[(at(i, nx), 1.0 - at(j, ny)) for j in Int64(1):ny for i in Int64(1):nx], turns, :flip_y)
end
"Nearest pixel at each place, as in CairoMakie. `usual` is the default `uv_transform` of the plot."
function _pick_pixels(c::AbstractMatrix, places::Vector{_Pt}, turns, usual::Symbol)
    flat = _flat_colors(c)
    m, n = Int64(size(c, 1)), Int64(size(c, 2))
    at(u::Float64, k::Int64) = clamp(Int64(round(u * Float64(k - 1))) + 1, Int64(1), k)
    out = similar(flat, length(places))
    for i in eachindex(places)
        q = turns isa Automatic ? _turned_place(places[i], usual) : _turned_place(places[i], turns)
        out[i] = flat[at(q[1], m) + (at(q[2], n) - 1) * m]
    end
    return out
end
_turned_place(q::_Pt, ::Nothing)::_Pt = q
function _turned_place(q::_Pt, s)::_Pt
    s === identity || hasfield(typeof(s), :λ) || throw(ArgumentError("unknown uv_transform")) # `I` or `identity`
    return q
end
_turned_place(q::_Pt, scale::Union{Vec2f, Vec2d})::_Pt = (q[1] * Float64(scale[1]), q[2] * Float64(scale[2]))
function _turned_place(q::_Pt, s::Symbol)::_Pt
    s === :rotr90 && return (1.0 - q[2], q[1])
    s === :rotl90 && return (q[2], 1.0 - q[1])
    s === :rot180 && return (1.0 - q[1], 1.0 - q[2])
    (s === :swap_xy || s === :transpose) && return (q[2], q[1])
    (s === :flip_x || s === :invert_x) && return (1.0 - q[1], q[2])
    (s === :flip_y || s === :invert_y) && return (q[1], 1.0 - q[2])
    (s === :flip_xy || s === :invert_xy) && return (1.0 - q[1], 1.0 - q[2])
    s === :identity || throw(ArgumentError("unknown uv_transform"))
    return q
end
function _turned_place(q::_Pt, steps::Tuple)::_Pt # the last step comes first, as in Makie
    for s in reverse(steps)
        q = _turned_place(q, s)
    end
    return q
end

"""
    surface!(ax::Axis3, xs, ys, z_flat, nx, ny; colormap = :viridis, shading = true, alpha = 1.0, ...)

WasmGC-friendly flat column-major overload (`z_flat[i + (j - 1) * nx]`).
"""
function surface!(
    ax::Axis3,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    z::AbstractVector{<:Real},
    nx::Int64,
    ny::Int64;
    kwargs...,
)::MeshBuffer3D
    xv = _f64vec(xs)
    yv = _f64vec(ys)
    zv = _f64vec(z)
    n = nx * ny
    px = Vector{Float64}(undef, n)
    py = Vector{Float64}(undef, n)
    pz = Vector{Float64}(undef, n)
    for j in 1:ny
        yj = yv[j]
        for i in 1:nx
            k = i + (j - 1) * nx
            px[k] = xv[i]
            py[k] = yj
            pz[k] = zv[k]
        end
    end
    return _push_surface_mesh!(ax, px, py, pz, nx, ny; kwargs...)
end

function surface!(
    ax::Axis3,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    z::AbstractMatrix{<:Real};
    kwargs...,
)::MeshBuffer3D
    nx, ny = size(z)
    flat = Vector{Float64}(undef, nx * ny)
    for j in 1:ny, i in 1:nx
        flat[i + (j - 1) * nx] = Float64(z[i, j])
    end
    return surface!(ax, xs, ys, flat, Int64(nx), Int64(ny); kwargs...)
end

function surface!(ax::Axis3, z::AbstractMatrix{<:Real}; kwargs...)::MeshBuffer3D
    nx, ny = size(z)
    xs = collect(1.0:1.0:Float64(nx))
    ys = collect(1.0:1.0:Float64(ny))
    return surface!(ax, xs, ys, z; kwargs...)
end

# Parametric 3D surfaces: surface!(ax3, X::Matrix, Y::Matrix, Z::Matrix)
function surface!(
    ax::Axis3,
    X::AbstractMatrix{<:Real},
    Y::AbstractMatrix{<:Real},
    Z::AbstractMatrix{<:Real};
    kwargs...,
)::MeshBuffer3D
    nx, ny = size(Z)
    n = nx * ny
    px = Vector{Float64}(undef, n)
    py = Vector{Float64}(undef, n)
    pz = Vector{Float64}(undef, n)
    for j in 1:ny, i in 1:nx
        k = i + (j - 1) * nx
        px[k] = Float64(X[i, j])
        py[k] = Float64(Y[i, j])
        pz[k] = Float64(Z[i, j])
    end
    return _push_surface_mesh!(ax, px, py, pz, Int64(nx), Int64(ny); kwargs...)
end

# ── wireframe! on Axis3 ──────────────────────────────────────────────────────

function _push_wireframe_grid!(
    ax::Axis3,
    gx::Vector{Float64},
    gy::Vector{Float64},
    gz::Vector{Float64},
    nx::Int64,
    ny::Int64;
    color = nothing,
    linewidth = nothing,
    linestyle = automatic,
    label = "",
    kwargs...,
)::LineBuffer3D
    # Build segment pairs along both grid directions (i-lines and j-lines)
    n_segs = (nx - 1) * ny + nx * (ny - 1)
    px = Float64[]
    py = Float64[]
    pz = Float64[]
    sizehint!(px, max(Int64(0), 2 * n_segs))
    sizehint!(py, max(Int64(0), 2 * n_segs))
    sizehint!(pz, max(Int64(0), 2 * n_segs))
    for j in 1:ny
        for i in 1:(nx - 1)
            a = i + (j - 1) * nx
            b = a + 1
            _push_all!(px, (gx[a], gx[b]))
            _push_all!(py, (gy[a], gy[b]))
            _push_all!(pz, (gz[a], gz[b]))
        end
    end
    for i in 1:nx
        for j in 1:(ny - 1)
            a = i + (j - 1) * nx
            b = a + nx
            _push_all!(px, (gx[a], gx[b]))
            _push_all!(py, (gy[a], gy[b]))
            _push_all!(pz, (gz[a], gz[b]))
        end
    end
    st = _style(ax, :Wireframe; kwargs...)
    _cycle!(ax.flat, :Wireframe, st, color isa Unset, linestyle isa Automatic)
    c, cols = _plot_colors!(ax, :Wireframe, false, st, _flat_colors(color))
    lw, lws = _scalar_or_each(linewidth, _linewidth(ax, :Wireframe, nothing))
    dash = _dash(ax, :Wireframe, st, linestyle)
    plot = LinesPlot(
        px, py, c, cols, lw, dash.code, dash.pattern, st.cmap.spec, st.cmap.lo, st.cmap.hi,
        _label!(st, label), lws, st,
    )
    return _push_lines3!(ax, LineBuffer3D(pz, plot, true, 0.012))
end
function _push_lines3!(ax::Axis3, b::LineBuffer3D)::LineBuffer3D
    push!(ax.lines, b)
    push!(ax.plot_order, (PLOT3D_LINES, Int64(length(ax.lines))))
    return b
end

function wireframe!(
    ax::Axis3,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    z::AbstractVector{<:Real},
    nx::Int64,
    ny::Int64;
    kwargs...,
)::LineBuffer3D
    xv = _f64vec(xs)
    yv = _f64vec(ys)
    zv = _f64vec(z)
    n = nx * ny
    gx = Vector{Float64}(undef, n)
    gy = Vector{Float64}(undef, n)
    gz = Vector{Float64}(undef, n)
    for j in 1:ny
        yj = yv[j]
        for i in 1:nx
            k = i + (j - 1) * nx
            gx[k] = xv[i]
            gy[k] = yj
            gz[k] = zv[k]
        end
    end
    return _push_wireframe_grid!(ax, gx, gy, gz, nx, ny; kwargs...)
end

function wireframe!(
    ax::Axis3,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    z::AbstractMatrix{<:Real};
    kwargs...,
)::LineBuffer3D
    nx, ny = size(z)
    flat = Vector{Float64}(undef, nx * ny)
    for j in 1:ny, i in 1:nx
        flat[i + (j - 1) * nx] = Float64(z[i, j])
    end
    return wireframe!(ax, xs, ys, flat, Int64(nx), Int64(ny); kwargs...)
end

function wireframe!(ax::Axis3, z::AbstractMatrix{<:Real}; kwargs...)::LineBuffer3D
    nx, ny = size(z)
    xs = collect(1.0:1.0:Float64(nx))
    ys = collect(1.0:1.0:Float64(ny))
    return wireframe!(ax, xs, ys, z; kwargs...)
end

function wireframe!(
    ax::Axis3,
    X::AbstractMatrix{<:Real},
    Y::AbstractMatrix{<:Real},
    Z::AbstractMatrix{<:Real};
    kwargs...,
)::LineBuffer3D
    nx, ny = size(Z)
    n = nx * ny
    gx = Vector{Float64}(undef, n)
    gy = Vector{Float64}(undef, n)
    gz = Vector{Float64}(undef, n)
    for j in 1:ny, i in 1:nx
        k = i + (j - 1) * nx
        gx[k] = Float64(X[i, j])
        gy[k] = Float64(Y[i, j])
        gz[k] = Float64(Z[i, j])
    end
    return _push_wireframe_grid!(ax, gx, gy, gz, Int64(nx), Int64(ny); kwargs...)
end

# ── mesh! on Axis3 ───────────────────────────────────────────────────────────

function mesh!(
    ax::Axis3,
    vx::AbstractVector{<:Real},
    vy::AbstractVector{<:Real},
    vz::AbstractVector{<:Real},
    faces::AbstractVector{<:Integer};
    color = nothing,
    shading = true,
    transparency::Bool = false,
    diffuse = DEFAULT_DIFFUSE,
    specular = DEFAULT_SPECULAR,
    shininess::Real = DEFAULT_SHININESS,
    backlight::Real = 0.0,
    interpolate::Bool = true,
    matcap = nothing,
    label = "",
    kwargs...,
)::MeshBuffer3D
    st = _style(ax, :Mesh; kwargs...)
    _cycle!(ax.flat, :Mesh, st, color isa Unset)
    c, cols = _plot_colors!(ax, :Mesh, true, st, color)
    return _add_mesh3!(
        ax, _f64vec(vx), _f64vec(vy), _f64vec(vz), Int64[Int64(f) for f in faces], st, c, cols, label;
        shading, transparency, diffuse, specular, shininess, backlight, matcap,
    )
end

"""
    mesh!(ax, vertices, faces; color, ...)

Triangles. `vertices` is a vector of points or an N×2 or N×3 matrix. `faces` holds the numbers of
the corners: a matrix with three columns, or a vector of `TriangleFace(1, 2, 3)`, `QuadFace` or tuples.
"""
function mesh!(ax::Axis3, vertices, faces; kwargs...)::MeshBuffer3D
    x, y, z = _corner_columns(vertices)
    return mesh!(ax, x, y, z, _face_list(faces); kwargs...)
end
mesh!(ax::Axis3, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, z::AbstractVector{<:Real}, faces; kwargs...) =
    mesh!(ax, x, y, z, _face_list(faces); kwargs...)
"Three points after each other make a triangle."
mesh!(ax::Axis3, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, z::AbstractVector{<:Real}; kwargs...) =
    mesh!(ax, x, y, z, collect(Int64, 1:length(x)); kwargs...)
mesh!(ax::Axis3, points::AbstractVector{<:_P3}; kwargs...) = mesh!(ax, _xs3(points), _ys3(points), _zs3(points); kwargs...)
function mesh!(ax::Axis, vertices, faces; kwargs...)
    x, y, _ = _corner_columns(vertices)
    return mesh!(ax, x, y, _face_list(faces); kwargs...)
end
"A flat shape or outline in one color."
mesh!(ax::Axis, shape; kwargs...) = poly!(ax, shape; strokewidth = 0.0, kwargs...)

"Numbers of the corners of a face: `TriangleFace(1, 2, 3)`, `QuadFace(1, 2, 3, 4)`."
struct NgonFace{N}
    corners::NTuple{N, Int64}
end
const TriangleFace = NgonFace{3}
const GLTriangleFace = TriangleFace
const QuadFace = NgonFace{4}
TriangleFace(a::Integer, b::Integer, c::Integer) = TriangleFace((Int64(a), Int64(b), Int64(c)))
QuadFace(a::Integer, b::Integer, c::Integer, d::Integer) = QuadFace((Int64(a), Int64(b), Int64(c), Int64(d)))
Base.getindex(f::NgonFace, i::Integer) = f.corners[i]
Base.length(::NgonFace{N}) where {N} = N

function _corner_columns(v::AbstractMatrix{<:Real})::NTuple{3, Vector{Float64}}
    by_column = size(v, 1) in (2, 3) # one point per column, as in Makie
    n, d = by_column ? (size(v, 2), size(v, 1)) : (size(v, 1), size(v, 2))
    at(i, k) = k > d ? 0.0 : Float64(by_column ? v[k, i] : v[i, k])
    return Float64[at(i, 1) for i in 1:n], Float64[at(i, 2) for i in 1:n], Float64[at(i, 3) for i in 1:n]
end
_corner_columns(v::AbstractVector) = (
    Float64[Float64(p[1]) for p in v], Float64[Float64(p[2]) for p in v],
    Float64[length(p) > 2 ? Float64(p[3]) : 0.0 for p in v],
)
_face_list(f::AbstractVector{<:Integer})::Vector{Int64} = Int64[Int64(i) for i in f]
_face_list(m::AbstractMatrix{<:Integer})::Vector{Int64} = Int64[Int64(m[i, k]) for i in 1:size(m, 1) for k in 1:3]
function _face_list(v::AbstractVector)::Vector{Int64}
    out = Int64[]
    for f in v, k in 2:(length(f) - 1)
        push!(out, Int64(f[1])); push!(out, Int64(f[k])); push!(out, Int64(f[k + 1]))
    end
    return out
end
