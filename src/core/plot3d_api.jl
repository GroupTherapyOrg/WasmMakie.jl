# 3D Plot API for Axis3 — Makie v0.24 signatures and keyword defaults:
#   surface!, wireframe!, lines!, scatter!, mesh!
#
# All methods populate backend-agnostic Scene3D buffers (MeshBuffer3D,
# LineBuffer3D, ScatterBuffer3D) with concrete types so every recipe compiles
# cleanly to WasmGC via WasmTarget v0.7.

function _next_cycle_color3(ax::Axis3)::NTuple{4, Float64}
    ax.color_cycle_idx += Int64(1)
    return cycle_color(ax.color_cycle_idx)
end

function _resolve_colors3(
    ax::Axis3,
    color,
    alpha::Real,
    cm::ColormapSpec,
    colorrange::Tuple{Real, Real},
)::Tuple{NTuple{4, Float64}, Vector{NTuple{4, Float64}}, Float64, Float64}
    a = Float64(alpha)
    if color === nothing
        c = _next_cycle_color3(ax)
        return ((c[1], c[2], c[3], c[4] * a), NTuple{4, Float64}[], NaN, NaN)
    elseif color isa AbstractVector{<:Real}
        vals = _f64vec(color)
        lo, hi = _extrema_finite(vals)
        cmin = isnan(Float64(colorrange[1])) ?
            (isfinite(lo) ? lo : 0.0) :
            Float64(colorrange[1])
        cmax = isnan(Float64(colorrange[2])) ?
            (isfinite(hi) ? hi : 1.0) :
            Float64(colorrange[2])
        n = length(vals)
        cols = Vector{NTuple{4, Float64}}(undef, n)
        for i in 1:n
            ci = sample_colormap(cm, vals[i], cmin, cmax)
            cols[i] = (ci[1], ci[2], ci[3], ci[4] * a)
        end
        first_c = n > 0 ? cols[1] : (0.0, 0.0, 0.0, a)
        return (first_c, cols, cmin, cmax)
    elseif color isa AbstractVector
        n = length(color)
        cols = Vector{NTuple{4, Float64}}(undef, n)
        for i in 1:n
            ci = _color(color[i])
            cols[i] = (ci[1], ci[2], ci[3], ci[4] * a)
        end
        first_c = n > 0 ? cols[1] : (0.0, 0.0, 0.0, a)
        return (first_c, cols, NaN, NaN)
    else
        ci = _color(color)
        return ((ci[1], ci[2], ci[3], ci[4] * a), NTuple{4, Float64}[], NaN, NaN)
    end
end

@inline function _shading_bool(shading)::Bool
    shading isa Bool && return shading
    shading === :NoShading && return false
    shading === :none && return false
    return true
end

# ── surface! on Axis3 ────────────────────────────────────────────────────────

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
            push!(faces, a, b, d)
            push!(faces, a, d, c)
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
    colormap = :viridis,
    colorrange::Tuple{Real, Real} = (NaN, NaN),
    shading = true,
    alpha::Real = 1.0,
    transparency::Bool = false,
    diffuse::Real = DEFAULT_DIFFUSE,
    specular::Real = DEFAULT_SPECULAR,
    shininess::Real = DEFAULT_SHININESS,
    label::AbstractString = "",
)::MeshBuffer3D
    n = nx * ny
    cm = to_colormap_spec(colormap)
    a_val = Float64(alpha)
    vr = Vector{Float64}(undef, n)
    vg = Vector{Float64}(undef, n)
    vb = Vector{Float64}(undef, n)
    va = Vector{Float64}(undef, n)

    cmin = Float64(colorrange[1])
    cmax = Float64(colorrange[2])
    if color === nothing
        zlo, zhi = _extrema_finite(pz)
        isnan(cmin) && (cmin = isfinite(zlo) ? zlo : 0.0)
        isnan(cmax) && (cmax = isfinite(zhi) ? zhi : 1.0)
        for k in 1:n
            ci = sample_colormap(cm, pz[k], cmin, cmax)
            vr[k] = ci[1]
            vg[k] = ci[2]
            vb[k] = ci[3]
            va[k] = ci[4] * a_val
        end
    elseif color isa AbstractMatrix{<:Real}
        flat_c = Vector{Float64}(undef, n)
        for j in 1:ny, i in 1:nx
            flat_c[i + (j - 1) * nx] = Float64(color[i, j])
        end
        clo, chi = _extrema_finite(flat_c)
        isnan(cmin) && (cmin = isfinite(clo) ? clo : 0.0)
        isnan(cmax) && (cmax = isfinite(chi) ? chi : 1.0)
        for k in 1:n
            ci = sample_colormap(cm, flat_c[k], cmin, cmax)
            vr[k] = ci[1]
            vg[k] = ci[2]
            vb[k] = ci[3]
            va[k] = ci[4] * a_val
        end
    elseif color isa AbstractVector{<:Real}
        vals = _f64vec(color)
        clo, chi = _extrema_finite(vals)
        isnan(cmin) && (cmin = isfinite(clo) ? clo : 0.0)
        isnan(cmax) && (cmax = isfinite(chi) ? chi : 1.0)
        for k in 1:n
            v = k <= length(vals) ? vals[k] : pz[k]
            ci = sample_colormap(cm, v, cmin, cmax)
            vr[k] = ci[1]
            vg[k] = ci[2]
            vb[k] = ci[3]
            va[k] = ci[4] * a_val
        end
    else
        ci = _color(color)
        for k in 1:n
            vr[k] = ci[1]
            vg[k] = ci[2]
            vb[k] = ci[3]
            va[k] = ci[4] * a_val
        end
    end

    faces = _surface_grid_faces(px, py, pz, nx, ny)
    sh = _shading_bool(shading)
    nnx, nny, nnz = sh ?
        compute_vertex_normals(px, py, pz, faces) :
        (Float64[], Float64[], Float64[])

    buf = MeshBuffer3D(
        px,
        py,
        pz,
        nnx,
        nny,
        nnz,
        vr,
        vg,
        vb,
        va,
        faces,
        sh,
        Float64(diffuse),
        Float64(specular),
        Float64(shininess),
        transparency || a_val < 1.0,
        cm,
        cmin,
        cmax,
        String(label),
    )
    push!(ax.meshes, buf)
    push!(ax.plot_order, (PLOT3D_MESH, Int64(length(ax.meshes))))
    return buf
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
    color = :black,
    linewidth::Real = 1.0,
    linestyle = :solid,
    alpha::Real = 1.0,
    label::AbstractString = "",
)::LineBuffer3D
    ci = _color(color)
    col = (ci[1], ci[2], ci[3], ci[4] * Float64(alpha))
    ls, dp = _parse_linestyle(linestyle)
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
            push!(px, gx[a], gx[b])
            push!(py, gy[a], gy[b])
            push!(pz, gz[a], gz[b])
        end
    end
    for i in 1:nx
        for j in 1:(ny - 1)
            a = i + (j - 1) * nx
            b = a + nx
            push!(px, gx[a], gx[b])
            push!(py, gy[a], gy[b])
            push!(pz, gz[a], gz[b])
        end
    end
    buf = LineBuffer3D(
        px,
        py,
        pz,
        col,
        NTuple{4, Float64}[],
        Float64(linewidth),
        ls,
        dp,
        true,
        0.012,
        to_colormap_spec(:viridis),
        NaN,
        NaN,
        String(label),
    )
    push!(ax.lines, buf)
    push!(ax.plot_order, (PLOT3D_LINES, Int64(length(ax.lines))))
    return buf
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

# ── lines! on Axis3 ──────────────────────────────────────────────────────────

function lines!(
    ax::Axis3,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    zs::AbstractVector{<:Real};
    color = nothing,
    colormap = :viridis,
    colorrange::Tuple{Real, Real} = (NaN, NaN),
    linewidth::Real = THEME_LINEWIDTH,
    linestyle = :solid,
    alpha::Real = 1.0,
    label::AbstractString = "",
)::LineBuffer3D
    cm = to_colormap_spec(colormap)
    c, cols, cmin, cmax = _resolve_colors3(ax, color, alpha, cm, colorrange)
    ls, dp = _parse_linestyle(linestyle)
    buf = LineBuffer3D(
        _f64vec(xs),
        _f64vec(ys),
        _f64vec(zs),
        c,
        cols,
        Float64(linewidth),
        ls,
        dp,
        false,
        0.004,
        cm,
        cmin,
        cmax,
        String(label),
    )
    push!(ax.lines, buf)
    push!(ax.plot_order, (PLOT3D_LINES, Int64(length(ax.lines))))
    return buf
end

# ── scatter! on Axis3 ────────────────────────────────────────────────────────

function scatter!(
    ax::Axis3,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    zs::AbstractVector{<:Real};
    color = nothing,
    colormap = :viridis,
    colorrange::Tuple{Real, Real} = (NaN, NaN),
    markersize = THEME_MARKERSIZE,
    marker = :circle,
    strokecolor = :black,
    strokewidth::Real = 0.0,
    alpha::Real = 1.0,
    label::AbstractString = "",
)::ScatterBuffer3D
    cm = to_colormap_spec(colormap)
    c, cols, cmin, cmax = _resolve_colors3(ax, color, alpha, cm, colorrange)
    ms, mss = if markersize isa AbstractVector{<:Real}
        v = _f64vec(markersize)
        (isempty(v) ? THEME_MARKERSIZE : v[1], v)
    else
        (Float64(markersize), Float64[])
    end
    mk, mc = _marker_spec(marker)
    buf = ScatterBuffer3D(
        _f64vec(xs),
        _f64vec(ys),
        _f64vec(zs),
        c,
        cols,
        ms,
        mss,
        mk,
        mc,
        _color(strokecolor),
        Float64(strokewidth),
        cm,
        cmin,
        cmax,
        String(label),
    )
    push!(ax.scatters, buf)
    push!(ax.plot_order, (PLOT3D_SCATTER, Int64(length(ax.scatters))))
    return buf
end

# ── mesh! on Axis3 ───────────────────────────────────────────────────────────

function mesh!(
    ax::Axis3,
    vx::AbstractVector{<:Real},
    vy::AbstractVector{<:Real},
    vz::AbstractVector{<:Real},
    faces::AbstractVector{<:Integer};
    color = nothing,
    colormap = :viridis,
    colorrange::Tuple{Real, Real} = (NaN, NaN),
    shading = true,
    alpha::Real = 1.0,
    transparency::Bool = false,
    diffuse::Real = DEFAULT_DIFFUSE,
    specular::Real = DEFAULT_SPECULAR,
    shininess::Real = DEFAULT_SHININESS,
    label::AbstractString = "",
)::MeshBuffer3D
    px = _f64vec(vx)
    py = _f64vec(vy)
    pz = _f64vec(vz)
    n = length(px)
    cm = to_colormap_spec(colormap)
    a_val = Float64(alpha)
    c, cols, cmin, cmax = _resolve_colors3(ax, color, a_val, cm, colorrange)
    vr = Vector{Float64}(undef, n)
    vg = Vector{Float64}(undef, n)
    vb = Vector{Float64}(undef, n)
    va = Vector{Float64}(undef, n)
    if !isempty(cols)
        for i in 1:n
            ci = cols[i]
            vr[i] = ci[1]
            vg[i] = ci[2]
            vb[i] = ci[3]
            va[i] = ci[4]
        end
    else
        for i in 1:n
            vr[i] = c[1]
            vg[i] = c[2]
            vb[i] = c[3]
            va[i] = c[4]
        end
    end
    fc = Vector{Int64}(undef, length(faces))
    for i in eachindex(faces)
        fc[i] = Int64(faces[i])
    end
    sh = _shading_bool(shading)
    nnx, nny, nnz = sh ?
        compute_vertex_normals(px, py, pz, fc) :
        (Float64[], Float64[], Float64[])
    buf = MeshBuffer3D(
        px,
        py,
        pz,
        nnx,
        nny,
        nnz,
        vr,
        vg,
        vb,
        va,
        fc,
        sh,
        Float64(diffuse),
        Float64(specular),
        Float64(shininess),
        transparency || a_val < 1.0,
        cm,
        cmin,
        cmax,
        String(label),
    )
    push!(ax.meshes, buf)
    push!(ax.plot_order, (PLOT3D_MESH, Int64(length(ax.meshes))))
    return buf
end

# Makie standard mesh!(ax3, vertices::Matrix{N×3}, faces::Matrix{M×3})
function mesh!(
    ax::Axis3,
    vertices::AbstractMatrix{<:Real},
    faces::AbstractMatrix{<:Integer};
    kwargs...,
)::MeshBuffer3D
    nv = size(vertices, 1)
    vx = Vector{Float64}(undef, nv)
    vy = Vector{Float64}(undef, nv)
    vz = Vector{Float64}(undef, nv)
    for i in 1:nv
        vx[i] = Float64(vertices[i, 1])
        vy[i] = Float64(vertices[i, 2])
        vz[i] = Float64(vertices[i, 3])
    end
    nf = size(faces, 1)
    fc = Vector{Int64}(undef, 3 * nf)
    for fi in 1:nf
        fc[3 * fi - 2] = Int64(faces[fi, 1])
        fc[3 * fi - 1] = Int64(faces[fi, 2])
        fc[3 * fi] = Int64(faces[fi, 3])
    end
    return mesh!(ax, vx, vy, vz, fc; kwargs...)
end

function mesh!(
    ax::Axis3,
    vertices::AbstractVector{<:NTuple{3, Real}},
    faces::AbstractVector{<:NTuple{3, Integer}};
    kwargs...,
)::MeshBuffer3D
    nv = length(vertices)
    vx = Vector{Float64}(undef, nv)
    vy = Vector{Float64}(undef, nv)
    vz = Vector{Float64}(undef, nv)
    for i in 1:nv
        vx[i] = Float64(vertices[i][1])
        vy[i] = Float64(vertices[i][2])
        vz[i] = Float64(vertices[i][3])
    end
    nf = length(faces)
    fc = Vector{Int64}(undef, 3 * nf)
    for fi in 1:nf
        fc[3 * fi - 2] = Int64(faces[fi][1])
        fc[3 * fi - 1] = Int64(faces[fi][2])
        fc[3 * fi] = Int64(faces[fi][3])
    end
    return mesh!(ax, vx, vy, vz, fc; kwargs...)
end

# ── Non-mutating 3D Constructors (wireframe, plus 3D surface) ────────────────

@inline function wireframe(
    gp::GridPosition,
    args::Vararg{Any, N};
    axis::NamedTuple = NamedTuple(),
    kwargs...,
) where {N}
    ax = Axis3(gp; axis...)
    plt = wireframe!(ax, args...; kwargs...)
    return AxisPlot(ax, plt)
end

@inline function wireframe(
    args::Vararg{Any, N};
    figure::NamedTuple = NamedTuple(),
    axis::NamedTuple = NamedTuple(),
    kwargs...,
) where {N}
    fig = Figure(; figure...)
    ax = Axis3(fig[1, 1]; axis...)
    plt = wireframe!(ax, args...; kwargs...)
    return FigureAxisPlot(fig, ax, plt)
end
