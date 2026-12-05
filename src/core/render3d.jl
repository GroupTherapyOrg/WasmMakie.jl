# Pure-Julia WasmGC z-buffered Canvas2D renderer for Axis3.
#
# Consumes the backend-agnostic Camera3D + MeshBuffer3D / LineBuffer3D /
# ScatterBuffer3D IR from scene3d.jl. Draws:
#   1. Axis3 background + back-wall panels (xypanel, yzpanel, xzpanel)
#   2. Back-wall gridlines (xgrid, ygrid, zgrid)
#   3. Back frame spines (exact Makie Axis3 view-dependent visibility)
#   4. Shared z-buffered Gouraud + Blinn-Phong triangle rasterizer (surface!, mesh!)
#      with back-to-front sorting + per-pixel depth buffer + tight bbox blit
#   5. Depth-tested / painter-sorted vector wireframes, 3D lines, and 3D scatters
#   6. Optional front spines, outward ticks, tick labels, rotated axis labels, title

# Pure-Julia in-place descending heapsort of index permutation `order` by `keys`
# (largest key first => farthest NDC depth first, back-to-front painter order).
# Zero closures / zero dynamic dispatch => 100% WasmTarget v0.7 compatible.
function _heapsort_desc_idx!(order::Vector{Int64}, keys::Vector{Float64})
    n = length(order)
    n <= 1 && return order
    # Build min-heap (smallest key at root -> placed at end -> descending result)
    start = div(n, 2)
    while start >= 1
        _sift_down_min!(order, keys, start, n)
        start -= 1
    end
    last = n
    while last > 1
        tmp = order[1]
        order[1] = order[last]
        order[last] = tmp
        last -= 1
        _sift_down_min!(order, keys, Int64(1), last)
    end
    return order
end

@inline function _sift_down_min!(
    order::Vector{Int64},
    keys::Vector{Float64},
    root_in::Int64,
    last::Int64,
)
    root = root_in
    while true
        child = root * 2
        child > last && break
        if child + 1 <= last && keys[order[child + 1]] < keys[order[child]]
            child += 1
        end
        if keys[order[child]] < keys[order[root]]
            tmp = order[root]
            order[root] = order[child]
            order[child] = tmp
            root = child
        else
            break
        end
    end
    return nothing
end

# ── Coordinate Helpers (Exact Makie axis3d.jl dimpoint / dim1 / dim2) ────────

@inline function _dimpoint3(dim::Int64, v::Float64, v1::Float64, v2::Float64)::Vec3d
    if dim == 1
        return (v, v1, v2)
    elseif dim == 2
        return (v1, v, v2)
    else
        return (v1, v2, v)
    end
end

@inline _dim1_3(dim::Int64)::Int64 = dim == 1 ? Int64(2) : Int64(1)
@inline _dim2_3(dim::Int64)::Int64 = dim == 3 ? Int64(2) : Int64(3)

@inline function _lim_min_d(res::ResolvedAxis3, d::Int64)::Float64
    return d == 1 ? res.xmin : (d == 2 ? res.ymin : res.zmin)
end

@inline function _lim_max_d(res::ResolvedAxis3, d::Int64)::Float64
    return d == 1 ? res.xmax : (d == 2 ? res.ymax : res.zmax)
end

@inline function _rev_d(ax::Axis3, d::Int64)::Bool
    return d == 1 ? ax.xreversed : (d == 2 ? ax.yreversed : ax.zreversed)
end

@inline function _draw_seg_3d!(ctx, cam::Camera3D, a::Vec3d, b::Vec3d)
    p1 = project_point_3d(cam, a[1], a[2], a[3])
    p2 = project_point_3d(cam, b[1], b[2], b[3])
    (
        isfinite(p1[1]) && isfinite(p1[2]) && isfinite(p2[1]) && isfinite(p2[2])
    ) || return nothing
    move_to(ctx, p1[1], p1[2])
    line_to(ctx, p2[1], p2[2])
    return nothing
end

# ── Back-Wall Panels ─────────────────────────────────────────────────────────

function _draw_panel_3d!(
    ctx,
    cam::Camera3D,
    p1::Vec3d,
    p2::Vec3d,
    p3::Vec3d,
    p4::Vec3d,
    col::NTuple{4, Float64},
)
    col[4] <= 0.0 && return nothing
    q1 = project_point_3d(cam, p1[1], p1[2], p1[3])
    q2 = project_point_3d(cam, p2[1], p2[2], p2[3])
    q3 = project_point_3d(cam, p3[1], p3[2], p3[3])
    q4 = project_point_3d(cam, p4[1], p4[2], p4[3])
    (
        isfinite(q1[1]) && isfinite(q2[1]) && isfinite(q3[1]) && isfinite(q4[1])
    ) || return nothing
    begin_path(ctx)
    move_to(ctx, q1[1], q1[2])
    line_to(ctx, q2[1], q2[2])
    line_to(ctx, q3[1], q3[2])
    line_to(ctx, q4[1], q4[2])
    close_path(ctx)
    set_fill_rgba(ctx, 255.0 * col[1], 255.0 * col[2], 255.0 * col[3], col[4])
    fill_nonzero(ctx)
    return nothing
end

function _draw_axis3_panels!(ctx, ax::Axis3, res::ResolvedAxis3, cam::Camera3D)
    if ax.xypanelvisible && ax.xypanelcolor[4] > 0.0
        z = (res.mi3 ⊻ ax.zreversed) ? res.zmin : res.zmax
        _draw_panel_3d!(
            ctx,
            cam,
            (res.xmin, res.ymin, z),
            (res.xmax, res.ymin, z),
            (res.xmax, res.ymax, z),
            (res.xmin, res.ymax, z),
            ax.xypanelcolor,
        )
    end
    if ax.yzpanelvisible && ax.yzpanelcolor[4] > 0.0
        x = (res.mi1 ⊻ ax.xreversed) ? res.xmin : res.xmax
        _draw_panel_3d!(
            ctx,
            cam,
            (x, res.ymin, res.zmin),
            (x, res.ymax, res.zmin),
            (x, res.ymax, res.zmax),
            (x, res.ymin, res.zmax),
            ax.yzpanelcolor,
        )
    end
    if ax.xzpanelvisible && ax.xzpanelcolor[4] > 0.0
        y = (res.mi2 ⊻ ax.yreversed) ? res.ymin : res.ymax
        _draw_panel_3d!(
            ctx,
            cam,
            (res.xmin, y, res.zmin),
            (res.xmax, y, res.zmin),
            (res.xmax, y, res.zmax),
            (res.xmin, y, res.zmax),
            ax.xzpanelcolor,
        )
    end
    return nothing
end

# ── Back-Wall Gridlines & Spines ─────────────────────────────────────────────

function _draw_dim_grid_and_spines!(
    ctx,
    ax::Axis3,
    res::ResolvedAxis3,
    cam::Camera3D,
    dim::Int64,
    ticks::Vector{Float64},
    min1::Bool,
    min2::Bool,
    gridvis::Bool,
    gridcol::NTuple{4, Float64},
    gridw::Float64,
    spinevis::Bool,
    spinew::Float64,
    sc1::NTuple{4, Float64},
    sc2::NTuple{4, Float64},
    sc3::NTuple{4, Float64},
)
    d1 = _dim1_3(dim)
    d2 = _dim2_3(dim)
    rev1 = _rev_d(ax, d1)
    rev2 = _rev_d(ax, d2)
    m1 = min1 ⊻ rev1
    m2 = min2 ⊻ rev2
    lo = _lim_min_d(res, dim)
    hi = _lim_max_d(res, dim)
    lo1 = _lim_min_d(res, d1)
    hi1 = _lim_max_d(res, d1)
    lo2 = _lim_min_d(res, d2)
    hi2 = _lim_max_d(res, d2)
    f1 = m1 ? lo1 : hi1
    f2 = m2 ? lo2 : hi2
    f1_opp = m1 ? hi1 : lo1
    f2_opp = m2 ? hi2 : lo2
    eps_tol = 1.0e-7 * max(1.0, abs(hi - lo))

    if gridvis && gridcol[4] > 0.0 && gridw > 0.0
        _set_stroke!(ctx, gridcol, gridw)
        set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
        begin_path(ctx)
        for t in ticks
            (abs(t - lo) <= eps_tol || abs(t - hi) <= eps_tol) && continue
            (t < lo || t > hi) && continue
            _draw_seg_3d!(
                ctx,
                cam,
                _dimpoint3(dim, t, f1, lo2),
                _dimpoint3(dim, t, f1, hi2),
            )
            _draw_seg_3d!(
                ctx,
                cam,
                _dimpoint3(dim, t, lo1, f2),
                _dimpoint3(dim, t, hi1, f2),
            )
        end
        stroke(ctx)
    end

    if spinevis && spinew > 0.0
        set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
        # Spine 1: where ticks live
        if sc1[4] > 0.0
            _set_stroke!(ctx, sc1, spinew)
            begin_path(ctx)
            _draw_seg_3d!(
                ctx,
                cam,
                _dimpoint3(dim, lo, f1_opp, f2),
                _dimpoint3(dim, hi, f1_opp, f2),
            )
            stroke(ctx)
        end
        # Spine 2: inner corner between back walls
        if sc2[4] > 0.0
            _set_stroke!(ctx, sc2, spinew)
            begin_path(ctx)
            _draw_seg_3d!(
                ctx,
                cam,
                _dimpoint3(dim, lo, f1, f2),
                _dimpoint3(dim, hi, f1, f2),
            )
            stroke(ctx)
        end
        # Spine 3: opposite outer edge
        if sc3[4] > 0.0
            _set_stroke!(ctx, sc3, spinew)
            begin_path(ctx)
            _draw_seg_3d!(
                ctx,
                cam,
                _dimpoint3(dim, lo, f1, f2_opp),
                _dimpoint3(dim, hi, f1, f2_opp),
            )
            stroke(ctx)
        end
    end
    return nothing
end

function _draw_dim_front_spine!(
    ctx,
    ax::Axis3,
    res::ResolvedAxis3,
    cam::Camera3D,
    dim::Int64,
    min1::Bool,
    min2::Bool,
    spinevis::Bool,
    spinew::Float64,
    sc4::NTuple{4, Float64},
)
    (ax.front_spines && spinevis && spinew > 0.0 && sc4[4] > 0.0) || return nothing
    d1 = _dim1_3(dim)
    d2 = _dim2_3(dim)
    m1 = min1 ⊻ _rev_d(ax, d1)
    m2 = min2 ⊻ _rev_d(ax, d2)
    lo = _lim_min_d(res, dim)
    hi = _lim_max_d(res, dim)
    f1_opp = m1 ? _lim_max_d(res, d1) : _lim_min_d(res, d1)
    f2_opp = m2 ? _lim_max_d(res, d2) : _lim_min_d(res, d2)
    _set_stroke!(ctx, sc4, spinew)
    set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
    begin_path(ctx)
    _draw_seg_3d!(
        ctx,
        cam,
        _dimpoint3(dim, lo, f1_opp, f2_opp),
        _dimpoint3(dim, hi, f1_opp, f2_opp),
    )
    stroke(ctx)
    return nothing
end

# ── Shared Z-Buffered 3D Triangle Mesh Rasterization ─────────────────────────

function _render_axis3_meshes!(ctx, ax::Axis3, cam::Camera3D)::Tuple{
    Bool,
    Vector{Float64},
    Int64,
    Int64,
    Int64,
    Int64,
}
    isempty(ax.meshes) && return (false, Float64[], Int64(0), Int64(0), Int64(0), Int64(0))

    # Count total vertices and faces across all meshes
    total_verts = Int64(0)
    total_faces = Int64(0)
    for m in ax.meshes
        total_verts += Int64(length(m.px))
        total_faces += div(Int64(length(m.faces)), Int64(3))
    end
    (total_verts == 0 || total_faces == 0) && return (
        false,
        Float64[],
        Int64(0),
        Int64(0),
        Int64(0),
        Int64(0),
    )

    # Project and shade every vertex into flat arrays
    sx = Vector{Float64}(undef, total_verts)
    sy = Vector{Float64}(undef, total_verts)
    sz = Vector{Float64}(undef, total_verts)
    sr = Vector{Float64}(undef, total_verts)
    sg = Vector{Float64}(undef, total_verts)
    sb = Vector{Float64}(undef, total_verts)
    sa = Vector{Float64}(undef, total_verts)
    all_faces = Vector{Int64}(undef, 3 * total_faces)
    face_z = Vector{Float64}(undef, total_faces)

    # Normal matrix for diagonal model scale is diag(1/sx, 1/sy, 1/sz)
    inv_msx = 1.0 / cam.model_scales[1]
    inv_msy = 1.0 / cam.model_scales[2]
    inv_msz = 1.0 / cam.model_scales[3]

    v_off = Int64(0)
    f_off = Int64(0)
    min_px = Inf
    max_px = -Inf
    min_py = Inf
    max_py = -Inf

    for m in ax.meshes
        nv = Int64(length(m.px))
        has_n = m.shading && length(m.nx) == nv
        for i in 1:nv
            vi = v_off + i
            px = m.px[i]
            py = m.py[i]
            pz = m.pz[i]
            if isfinite(px) && isfinite(py) && isfinite(pz)
                q = project_point_3d(cam, px, py, pz)
                sx[vi] = q[1]
                sy[vi] = q[2]
                sz[vi] = q[3]
                if isfinite(q[1]) && isfinite(q[2])
                    q[1] < min_px && (min_px = q[1])
                    q[1] > max_px && (max_px = q[1])
                    q[2] < min_py && (min_py = q[2])
                    q[2] > max_py && (max_py = q[2])
                end
                if has_n
                    nw = _v3_normalize((
                        m.nx[i] * inv_msx,
                        m.ny[i] * inv_msy,
                        m.nz[i] * inv_msz,
                    ))
                    wp = model_point_3d(cam, px, py, pz)
                    vdir = _v3_normalize(_v3_sub(wp, cam.eyeposition))
                    sc = shade_vertex_blinn_phong(
                        nw,
                        vdir,
                        m.r[i],
                        m.g[i],
                        m.b[i],
                        m.a[i],
                        cam,
                        m.diffuse,
                        m.specular,
                        m.shininess,
                    )
                    sr[vi] = sc[1]
                    sg[vi] = sc[2]
                    sb[vi] = sc[3]
                    sa[vi] = sc[4]
                else
                    sr[vi] = m.r[i]
                    sg[vi] = m.g[i]
                    sb[vi] = m.b[i]
                    sa[vi] = m.a[i]
                end
            else
                sx[vi] = NaN
                sy[vi] = NaN
                sz[vi] = Inf
                sr[vi] = 0.0
                sg[vi] = 0.0
                sb[vi] = 0.0
                sa[vi] = 0.0
            end
        end

        nf = div(Int64(length(m.faces)), Int64(3))
        for fi in 1:nf
            i1 = m.faces[3 * fi - 2] + v_off
            i2 = m.faces[3 * fi - 1] + v_off
            i3 = m.faces[3 * fi] + v_off
            fk = f_off + fi
            all_faces[3 * fk - 2] = i1
            all_faces[3 * fk - 1] = i2
            all_faces[3 * fk] = i3
            z1 = sz[i1]
            z2 = sz[i2]
            z3 = sz[i3]
            face_z[fk] = (isfinite(z1) && isfinite(z2) && isfinite(z3)) ?
                (z1 + z2 + z3) / 3.0 :
                Inf
        end
        v_off += nv
        f_off += nf
    end

    (!isfinite(min_px) || !isfinite(min_py)) && return (
        false,
        Float64[],
        Int64(0),
        Int64(0),
        Int64(0),
        Int64(0),
    )

    # Tight bounding box clamped to scenearea + 2px AA padding
    vp = cam.viewport
    vp_x0 = Int64(floor(vp.x))
    vp_y0 = Int64(floor(vp.y))
    vp_x1 = Int64(ceil(vp.x + vp.w))
    vp_y1 = Int64(ceil(vp.y + vp.h))

    bx0 = max(vp_x0, Int64(floor(min_px)) - Int64(2))
    by0 = max(vp_y0, Int64(floor(min_py)) - Int64(2))
    bx1 = min(vp_x1, Int64(ceil(max_px)) + Int64(2))
    by1 = min(vp_y1, Int64(ceil(max_py)) + Int64(2))
    bw = bx1 - bx0
    bh = by1 - by0
    (bw <= 0 || bh <= 0) && return (
        false,
        Float64[],
        Int64(0),
        Int64(0),
        Int64(0),
        Int64(0),
    )

    # Shift vertex screen coords relative to tight bbox origin
    ox = Float64(bx0)
    oy = Float64(by0)
    for i in 1:total_verts
        if isfinite(sx[i])
            sx[i] -= ox
            sy[i] -= oy
        end
    end

    # Back-to-front painter sort of all faces BEFORE z-buffer rasterization:
    # ensures translucent meshes blend in true back-to-front order AND feathered
    # antialiased silhouette edges composite cleanly over background faces.
    order = Vector{Int64}(undef, total_faces)
    for i in 1:total_faces
        order[i] = i
    end
    _heapsort_desc_idx!(order, face_z)

    sorted_faces = Vector{Int64}(undef, 3 * total_faces)
    for k in 1:total_faces
        fk = order[k]
        sorted_faces[3 * k - 2] = all_faces[3 * fk - 2]
        sorted_faces[3 * k - 1] = all_faces[3 * fk - 1]
        sorted_faces[3 * k] = all_faces[3 * fk]
    end

    npix = bw * bh
    pix = Vector{UInt32}(undef, npix)
    depthbuf = Vector{Float64}(undef, npix)
    for k in 1:npix
        pix[k] = UInt32(0)
        depthbuf[k] = Inf
    end

    rasterize_mesh!(pix, depthbuf, bw, bh, sx, sy, sz, sr, sg, sb, sa, sorted_faces)
    draw_image_scaled!(ctx, pix, bw, bh, ox, oy, Float64(bw), Float64(bh), false)
    return (true, depthbuf, bx0, by0, bw, bh)
end

# ── Depth-Buffer Visibility Test for Crisp Vector Overlays ───────────────────

@inline function _depth_visible(
    depthbuf::Vector{Float64},
    bx0::Int64,
    by0::Int64,
    bw::Int64,
    bh::Int64,
    px::Float64,
    py::Float64,
    z::Float64,
    bias::Float64,
)::Bool
    ix = Int64(round(px)) - bx0
    iy = Int64(round(py)) - by0
    (ix < 1 || ix > bw || iy < 1 || iy > bh) && return true
    d = depthbuf[ix + (iy - 1) * bw]
    return z <= d + bias
end

# ── 3D Lines & Wireframes (Vector Canvas2D + Optional Depth Testing) ─────────

function _render_axis3_lines!(
    ctx,
    ax::Axis3,
    cam::Camera3D,
    has_depth::Bool,
    depthbuf::Vector{Float64},
    bx0::Int64,
    by0::Int64,
    bw::Int64,
    bh::Int64,
)
    isempty(ax.lines) && return nothing
    for ln in ax.lines
        n = min(length(ln.px), min(length(ln.py), length(ln.pz)))
        n < 2 && continue
        # Project all vertices
        qx = Vector{Float64}(undef, n)
        qy = Vector{Float64}(undef, n)
        qz = Vector{Float64}(undef, n)
        for i in 1:n
            if isfinite(ln.px[i]) && isfinite(ln.py[i]) && isfinite(ln.pz[i])
                p = project_point_3d(cam, ln.px[i], ln.py[i], ln.pz[i])
                qx[i] = p[1]
                qy[i] = p[2]
                qz[i] = p[3]
            else
                qx[i] = NaN
                qy[i] = NaN
                qz[i] = Inf
            end
        end

        # Build segment index list
        step = ln.is_segments ? Int64(2) : Int64(1)
        max_segs = ln.is_segments ? div(n, 2) : (n - 1)
        seg_a = Int64[]
        seg_b = Int64[]
        seg_z = Float64[]
        sizehint!(seg_a, max_segs)
        sizehint!(seg_b, max_segs)
        sizehint!(seg_z, max_segs)

        i = Int64(1)
        while i <= n - 1
            j = i + 1
            if isfinite(qx[i]) && isfinite(qy[i]) && isfinite(qx[j]) && isfinite(qy[j])
                zm = 0.5 * (qz[i] + qz[j])
                vis = true
                if has_depth
                    xm = 0.5 * (qx[i] + qx[j])
                    ym = 0.5 * (qy[i] + qy[j])
                    vis = _depth_visible(
                        depthbuf,
                        bx0,
                        by0,
                        bw,
                        bh,
                        xm,
                        ym,
                        zm,
                        ln.depth_bias,
                    ) ||
                        (
                            _depth_visible(
                                depthbuf,
                                bx0,
                                by0,
                                bw,
                                bh,
                                qx[i],
                                qy[i],
                                qz[i],
                                ln.depth_bias,
                            ) &&
                                _depth_visible(
                                    depthbuf,
                                    bx0,
                                    by0,
                                    bw,
                                    bh,
                                    qx[j],
                                    qy[j],
                                    qz[j],
                                    ln.depth_bias,
                                )
                        )
                end
                if vis
                    push!(seg_a, i)
                    push!(seg_b, j)
                    push!(seg_z, zm)
                end
            end
            i += step
        end

        nsegs = length(seg_a)
        nsegs == 0 && continue

        dash = _linestyle_pattern(ln.linestyle, ln.dash_pattern, ln.linewidth)
        set_line_style!(
            ctx,
            dash,
            Int64(2),
            Int64(2),
            1.0 / sin(THEME_MITER_LIMIT_ANGLE / 2.0),
        )
        set_line_width(ctx, ln.linewidth)

        if isempty(ln.colors)
            # Fast batched path for uniform-color wireframes and curves
            c = ln.color
            set_stroke_rgba(ctx, 255.0 * c[1], 255.0 * c[2], 255.0 * c[3], c[4])
            begin_path(ctx)
            for s in 1:nsegs
                a = seg_a[s]
                b = seg_b[s]
                move_to(ctx, qx[a], qy[a])
                line_to(ctx, qx[b], qy[b])
            end
            stroke(ctx)
        else
            # Back-to-front painter-sorted per-vertex colored 3D curves (e.g. Lorenz)
            order = Vector{Int64}(undef, nsegs)
            for s in 1:nsegs
                order[s] = s
            end
            _heapsort_desc_idx!(order, seg_z)
            ncols = length(ln.colors)
            for k in 1:nsegs
                s = order[k]
                a = seg_a[s]
                b = seg_b[s]
                c1 = ln.colors[min(a, ncols)]
                c2 = ln.colors[min(b, ncols)]
                r = 0.5 * (c1[1] + c2[1])
                g = 0.5 * (c1[2] + c2[2])
                bl = 0.5 * (c1[3] + c2[3])
                al = 0.5 * (c1[4] + c2[4])
                set_stroke_rgba(ctx, 255.0 * r, 255.0 * g, 255.0 * bl, al)
                begin_path(ctx)
                move_to(ctx, qx[a], qy[a])
                line_to(ctx, qx[b], qy[b])
                stroke(ctx)
            end
        end
        set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
        set_line_cap(ctx, Int64(0))
        set_line_join(ctx, Int64(0))
    end
    return nothing
end

# ── 3D Scatter Markers (Back-to-Front Depth Sorted) ──────────────────────────

function _render_axis3_scatters!(
    ctx,
    ax::Axis3,
    cam::Camera3D,
    has_depth::Bool,
    depthbuf::Vector{Float64},
    bx0::Int64,
    by0::Int64,
    bw::Int64,
    bh::Int64,
)
    isempty(ax.scatters) && return nothing
    for sc in ax.scatters
        n = min(length(sc.px), min(length(sc.py), length(sc.pz)))
        n == 0 && continue
        qx = Float64[]
        qy = Float64[]
        qz = Float64[]
        orig = Int64[]
        sizehint!(qx, n)
        sizehint!(qy, n)
        sizehint!(qz, n)
        sizehint!(orig, n)
        for i in 1:n
            if isfinite(sc.px[i]) && isfinite(sc.py[i]) && isfinite(sc.pz[i])
                p = project_point_3d(cam, sc.px[i], sc.py[i], sc.pz[i])
                if isfinite(p[1]) && isfinite(p[2])
                    if !has_depth ||
                            _depth_visible(
                                depthbuf,
                                bx0,
                                by0,
                                bw,
                                bh,
                                p[1],
                                p[2],
                                p[3],
                                0.02,
                            )
                        push!(qx, p[1])
                        push!(qy, p[2])
                        push!(qz, p[3])
                        push!(orig, i)
                    end
                end
            end
        end
        m = length(qx)
        m == 0 && continue
        order = Vector{Int64}(undef, m)
        for i in 1:m
            order[i] = i
        end
        _heapsort_desc_idx!(order, qz)
        has_cols = !isempty(sc.colors)
        has_sz = !isempty(sc.markersizes)
        for k in 1:m
            idx = order[k]
            oi = orig[idx]
            col = has_cols ? sc.colors[min(oi, length(sc.colors))] : sc.color
            ms = has_sz ? sc.markersizes[min(oi, length(sc.markersizes))] : sc.markersize
            _draw_single_marker!(
                ctx,
                sc.marker,
                sc.marker_char,
                qx[idx],
                qy[idx],
                ms,
                0.0,
                col,
                sc.strokecolor,
                sc.strokewidth,
                ax.font_family,
            )
        end
    end
    return nothing
end

# ── Ticks, Tick Labels & Rotated Axis Labels (Exact Makie axis3d.jl) ─────────

function _draw_dim_ticks_and_labels!(
    ctx,
    ax::Axis3,
    res::ResolvedAxis3,
    cam::Camera3D,
    dim::Int64,
    ticks::Vector{Float64},
    labels::Vector{TickLabel},
    miv::Bool,
    min1::Bool,
    min2::Bool,
    tickvis::Bool,
    ticklabelvis::Bool,
    labelvis::Bool,
    axis_label::String,
    ticksize::Float64,
    tickwidth::Float64,
    tickcol::NTuple{4, Float64},
    ticklabelpad::Float64,
    ticklabelsize::Float64,
    ticklabelcol::NTuple{4, Float64},
    labelsize::Float64,
    labelcol::NTuple{4, Float64},
    labeloffset::Float64,
)
    d1 = _dim1_3(dim)
    d2 = _dim2_3(dim)
    revdim = _rev_d(ax, dim)
    rev1 = _rev_d(ax, d1)
    rev2 = _rev_d(ax, d2)

    lo1 = _lim_min_d(res, d1)
    hi1 = _lim_max_d(res, d1)
    lo2 = _lim_min_d(res, d2)
    hi2 = _lim_max_d(res, d2)

    f1 = !(min1 ⊻ rev1) ? lo1 : hi1
    f2 = (min2 ⊻ rev2) ? lo2 : hi2
    f1_oppo = (min1 ⊻ rev1) ? lo1 : hi1
    f2_oppo = !(min2 ⊻ rev2) ? lo2 : hi2
    diff_f1 = f1 - f1_oppo
    diff_f2 = f2 - f2_oppo

    # Tick label alignment (exact Makie axis3d.jl:666-674)
    ha = Int64(1)
    va = Int64(2)
    if dim == 1
        ha = (miv ⊻ min1) ? Int64(2) : Int64(0)
        va = min2 ? Int64(1) : Int64(3)
    elseif dim == 2
        ha = (miv ⊻ min1) ? Int64(0) : Int64(2)
        va = min2 ? Int64(1) : Int64(3)
    else
        ha = (min1 ⊻ min2) ? Int64(0) : Int64(2)
        va = Int64(2)
    end

    az_deg = mod(ax.azimuth * (180.0 / pi), 180.0)
    az_deg == 0.0 && (az_deg = 180.0)
    z_use_f1 = (45.0 <= az_deg <= 135.0)

    nt = min(length(ticks), length(labels))
    if tickvis && tickwidth > 0.0 && tickcol[4] > 0.0 && nt > 0
        _set_stroke!(ctx, tickcol, tickwidth)
        set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
        begin_path(ctx)
        for i in 1:nt
            t = ticks[i]
            p1 = _dimpoint3(dim, t, f1, f2)
            p2 = (dim == 3 && !z_use_f1) ?
                _dimpoint3(dim, t, f1, f2 + diff_f2) :
                _dimpoint3(dim, t, f1 + diff_f1, f2)
            q1 = project_point_3d(cam, p1[1], p1[2], p1[3])
            q2 = project_point_3d(cam, p2[1], p2[2], p2[3])
            dx = q2[1] - q1[1]
            dy = q2[2] - q1[2]
            len = sqrt(dx * dx + dy * dy)
            (isfinite(len) && len > 1.0e-9) || continue
            ux = dx / len
            uy = dy / len
            move_to(ctx, q1[1], q1[2])
            line_to(ctx, q1[1] + ticksize * ux, q1[2] + ticksize * uy)
        end
        stroke(ctx)
    end

    if ticklabelvis && nt > 0
        for i in 1:nt
            t = ticks[i]
            p1 = _dimpoint3(dim, t, f1, f2)
            p2 = (dim == 3 && !z_use_f1) ?
                _dimpoint3(dim, t, f1, f2 + diff_f2) :
                _dimpoint3(dim, t, f1 + diff_f1, f2)
            q1 = project_point_3d(cam, p1[1], p1[2], p1[3])
            q2 = project_point_3d(cam, p2[1], p2[2], p2[3])
            dx = q2[1] - q1[1]
            dy = q2[2] - q1[2]
            len = sqrt(dx * dx + dy * dy)
            (isfinite(len) && len > 1.0e-9) || continue
            ux = dx / len
            uy = dy / len
            dist = (tickvis ? ticksize : 0.0) + ticklabelpad
            lx = q1[1] + dist * ux
            ly = q1[2] + dist * uy
            lab = labels[i]
            _draw_tick_label!(
                ctx,
                lab,
                lx,
                ly,
                ticklabelsize,
                ha,
                va,
                ticklabelcol,
                Int64(400),
                ax.font_family,
            )
        end
    end

    if labelvis && !isempty(axis_label)
        lo = _lim_min_d(res, dim)
        hi = _lim_max_d(res, dim)
        p1 = _dimpoint3(dim, lo, f1, f2)
        p2 = _dimpoint3(dim, hi, f1, f2)
        q1 = project_point_3d(cam, p1[1], p1[2], p1[3])
        q2 = project_point_3d(cam, p2[1], p2[2], p2[3])
        mx = 0.5 * (q1[1] + q2[1])
        my = 0.5 * (q1[2] + q2[2])
        # Compute Makie's exact outward normal & always-upright rotation in y-up space
        dx_up = q2[1] - q1[1]
        dy_up = -(q2[2] - q1[2])
        dlen = sqrt(dx_up * dx_up + dy_up * dy_up)
        if isfinite(dlen) && dlen > 1.0e-6
            dsign = if dim == 1 || dim == 3
                !(min1 ⊻ min2 ⊻ revdim) ? 1.0 : -1.0
            else
                (min1 ⊻ min2 ⊻ revdim) ? 1.0 : -1.0
            end
            ux = (dsign * dx_up) / dlen
            uy = (dsign * dy_up) / dlen
            # +90 deg CCW rotation in y-up: (-uy, ux)
            ovx = -uy
            ovy = ux
            lx = mx + labeloffset * ovx
            ly = my - labeloffset * ovy
            offset_ang = atan(ovy, ovx)
            ang_up = mod(offset_ang + pi, pi) - 0.5 * pi
            slight_flip = ang_up < -(88.0 * pi / 180.0)
            slight_flip && (ang_up += pi)
            lva = (ovy > 0.0 || slight_flip) ? Int64(3) : Int64(1)
            save(ctx)
            translate(ctx, lx, ly)
            rotate(ctx, -ang_up)
            _text!(
                ctx,
                axis_label,
                0.0,
                0.0,
                labelsize,
                Int64(1),
                lva,
                labelcol,
                Int64(400),
                ax.font_family,
            )
            restore(ctx)
        end
    end
    return nothing
end

# ── Top-Level Axis3 Draw Entry Point ─────────────────────────────────────────

function draw_axis3!(ctx, ax::Axis3, res::ResolvedAxis3, irect::Rect2)
    # Scenearea expands outward from computedbbox (irect) by protrusions — exact Makie Axis3
    sa = Rect2(
        irect.x - ax.prot_l,
        irect.y - ax.prot_t,
        irect.w + ax.prot_l + ax.prot_r,
        irect.h + ax.prot_t + ax.prot_b,
    )

    if ax.backgroundcolor[4] > 0.0
        bg = ax.backgroundcolor
        set_fill_rgba(ctx, 255.0 * bg[1], 255.0 * bg[2], 255.0 * bg[3], bg[4])
        fill_rect(ctx, sa.x, sa.y, sa.w, sa.h)
    end

    cam = calculate_axis3_camera(
        res.xmin,
        res.xmax,
        res.ymin,
        res.ymax,
        res.zmin,
        res.zmax,
        sa,
        ax.prot_l,
        ax.prot_r,
        ax.prot_b,
        ax.prot_t,
        ax.elevation,
        ax.azimuth,
        ax.perspectiveness,
        ax.aspect_mode,
        ax.aspect_xyz,
        ax.viewmode,
        ax.xreversed,
        ax.yreversed,
        ax.zreversed,
        ax.zoom_mult,
        ax.near,
    )

    # 1. Back-wall panels
    _draw_axis3_panels!(ctx, ax, res, cam)

    # 2. Back-wall grids & back spines (dimensions 1, 2, 3)
    _draw_dim_grid_and_spines!(
        ctx,
        ax,
        res,
        cam,
        Int64(1),
        res.xticks,
        res.mi2,
        res.mi3,
        ax.xgridvisible,
        ax.xgridcolor,
        ax.xgridwidth,
        ax.xspinesvisible,
        ax.xspinewidth,
        ax.xspinecolor_1,
        ax.xspinecolor_2,
        ax.xspinecolor_3,
    )
    _draw_dim_grid_and_spines!(
        ctx,
        ax,
        res,
        cam,
        Int64(2),
        res.yticks,
        res.mi1,
        res.mi3,
        ax.ygridvisible,
        ax.ygridcolor,
        ax.ygridwidth,
        ax.yspinesvisible,
        ax.yspinewidth,
        ax.yspinecolor_1,
        ax.yspinecolor_2,
        ax.yspinecolor_3,
    )
    _draw_dim_grid_and_spines!(
        ctx,
        ax,
        res,
        cam,
        Int64(3),
        res.zticks,
        res.mi1,
        res.mi2,
        ax.zgridvisible,
        ax.zgridcolor,
        ax.zgridwidth,
        ax.zspinesvisible,
        ax.zspinewidth,
        ax.zspinecolor_1,
        ax.zspinecolor_2,
        ax.zspinecolor_3,
    )

    # 3. 3D Surfaces & Meshes (z-buffered Gouraud + Blinn-Phong)
    has_depth, depthbuf, bx0, by0, bw, bh = _render_axis3_meshes!(ctx, ax, cam)

    # 4. 3D Wireframes & Space Curves (depth-tested vector Canvas2D)
    _render_axis3_lines!(ctx, ax, cam, has_depth, depthbuf, bx0, by0, bw, bh)

    # 5. 3D Scatter Markers (back-to-front depth-sorted vector Canvas2D)
    _render_axis3_scatters!(ctx, ax, cam, has_depth, depthbuf, bx0, by0, bw, bh)

    # 6. Optional Front Spines
    _draw_dim_front_spine!(
        ctx,
        ax,
        res,
        cam,
        Int64(1),
        res.mi2,
        res.mi3,
        ax.xspinesvisible,
        ax.xspinewidth,
        ax.xspinecolor_4,
    )
    _draw_dim_front_spine!(
        ctx,
        ax,
        res,
        cam,
        Int64(2),
        res.mi1,
        res.mi3,
        ax.yspinesvisible,
        ax.yspinewidth,
        ax.yspinecolor_4,
    )
    _draw_dim_front_spine!(
        ctx,
        ax,
        res,
        cam,
        Int64(3),
        res.mi1,
        res.mi2,
        ax.zspinesvisible,
        ax.zspinewidth,
        ax.zspinecolor_4,
    )

    # 7. Ticks, Tick Labels & Axis Labels
    _draw_dim_ticks_and_labels!(
        ctx,
        ax,
        res,
        cam,
        Int64(1),
        res.xticks,
        res.xticklabels,
        res.mi1,
        res.mi2,
        res.mi3,
        ax.xticksvisible,
        ax.xticklabelsvisible,
        ax.xlabelvisible,
        ax.xlabel,
        ax.xticksize,
        ax.xtickwidth,
        ax.xtickcolor,
        ax.xticklabelpad,
        ax.xticklabelsize,
        ax.xticklabelcolor,
        ax.xlabelsize,
        ax.xlabelcolor,
        ax.xlabeloffset,
    )
    _draw_dim_ticks_and_labels!(
        ctx,
        ax,
        res,
        cam,
        Int64(2),
        res.yticks,
        res.yticklabels,
        res.mi2,
        res.mi1,
        res.mi3,
        ax.yticksvisible,
        ax.yticklabelsvisible,
        ax.ylabelvisible,
        ax.ylabel,
        ax.yticksize,
        ax.ytickwidth,
        ax.ytickcolor,
        ax.yticklabelpad,
        ax.yticklabelsize,
        ax.yticklabelcolor,
        ax.ylabelsize,
        ax.ylabelcolor,
        ax.ylabeloffset,
    )
    _draw_dim_ticks_and_labels!(
        ctx,
        ax,
        res,
        cam,
        Int64(3),
        res.zticks,
        res.zticklabels,
        res.mi3,
        res.mi1,
        res.mi2,
        ax.zticksvisible,
        ax.zticklabelsvisible,
        ax.zlabelvisible,
        ax.zlabel,
        ax.zticksize,
        ax.ztickwidth,
        ax.ztickcolor,
        ax.zticklabelpad,
        ax.zticklabelsize,
        ax.zticklabelcolor,
        ax.zlabelsize,
        ax.zlabelcolor,
        ax.zlabeloffset,
    )

    # 8. Title (above computedbbox top edge, exact Makie axis3d.jl:179-198)
    if ax.titlevisible && !isempty(ax.title)
        tx = ax.titlealign == 0 ?
            irect.x :
            ax.titlealign == 2 ? (irect.x + irect.w) : (irect.x + 0.5 * irect.w)
        ty = irect.y - ax.titlegap
        _text!(
            ctx,
            ax.title,
            tx,
            ty,
            ax.titlesize,
            ax.titlealign,
            Int64(3),
            ax.titlecolor,
            Int64(700),
            ax.font_family,
        )
    end
    return nothing
end
