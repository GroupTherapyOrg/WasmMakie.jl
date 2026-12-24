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

@inline function _dimpoint3(dim::Int64, v::Float64, v1::Float64, v2::Float64)::_V3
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

@inline function _draw_seg_3d!(ctx, cam::Camera3D, a::_V3, b::_V3)
    p1 = project_point_3d(cam, a[1], a[2], a[3])
    p2 = project_point_3d(cam, b[1], b[2], b[3])
    (
        isfinite(p1[1]) && isfinite(p1[2]) && isfinite(p2[1]) && isfinite(p2[2])
    ) || return nothing
    move_to(ctx, p1[1], p1[2])
    line_to(ctx, p2[1], p2[2])
    return nothing
end

"Attributes of one dimension, without the `x`, `y` or `z` in front."
struct Dim3Style
    gridvisible::Bool
    gridcolor::RGBA4
    gridwidth::Float64
    spinesvisible::Bool
    spinewidth::Float64
    spinecolor_1::RGBA4
    spinecolor_2::RGBA4
    spinecolor_3::RGBA4
    spinecolor_4::RGBA4
    ticksvisible::Bool
    ticksize::Float64
    tickwidth::Float64
    tickcolor::RGBA4
    ticklabelsvisible::Bool
    ticklabelpad::Float64
    ticklabelsize::Float64
    ticklabelcolor::RGBA4
    ticklabelfont::FontSpec
    labelvisible::Bool
    label::String
    labelsize::Float64
    labelcolor::RGBA4
    labeloffset::Float64
    labelfont::FontSpec
    labelrotation::Float64
    labelalign::NTuple{2, Float64}
end
for d in (:x, :y, :z)
    args = [:(getproperty(a, $(QuoteNode(Symbol(d, f))))) for f in fieldnames(Dim3Style)]
    @eval $(Symbol(:_dim3_, d))(a::Axis3Attrs) = Dim3Style($(args...))
end

# ── Back-Wall Panels ─────────────────────────────────────────────────────────

function _draw_panel_3d!(
    ctx,
    cam::Camera3D,
    p1::_V3,
    p2::_V3,
    p3::_V3,
    p4::_V3,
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
    st::Dim3Style,
    ticks::Vector{Float64},
    min1::Bool,
    min2::Bool,
)
    spinew = st.spinewidth
    sc1, sc2, sc3 = st.spinecolor_1, st.spinecolor_2, st.spinecolor_3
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

    if st.gridvisible && st.gridcolor[4] > 0.0 && st.gridwidth > 0.0
        _set_stroke!(ctx, st.gridcolor, st.gridwidth)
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

    if st.spinesvisible && spinew > 0.0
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
    st::Dim3Style,
    min1::Bool,
    min2::Bool,
)
    spinew, sc4 = st.spinewidth, st.spinecolor_4
    (ax.front_spines && st.spinesvisible && spinew > 0.0 && sc4[4] > 0.0) || return nothing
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

"Color of a `matcap` for a normal, as seen from the camera; the last row is at the bottom."
function _matcap_color(p::Picture, cam::Camera3D, n::_V3)::RGBA4
    v, cols = cam.view, Int64(length(p.pixels)) ÷ p.rows
    x = 0.5 * (v[1] * n[1] + v[5] * n[2] + v[9] * n[3]) + 0.5
    y = 0.5 * (v[2] * n[1] + v[6] * n[2] + v[10] * n[3]) + 0.5
    at(u::Float64, m::Int64) = clamp(Int64(round(u * Float64(m - 1))) + 1, Int64(1), max(Int64(1), m - 1))
    return p.pixels[p.rows + 1 - at(y, p.rows) + (at(x, cols) - 1) * p.rows]
end

"Where a point of a plot lands on the canvas; `space` tells what its numbers mean."
@inline function _project_in(cam::Camera3D, space::Int64, x::Float64, y::Float64, z::Float64)::_V3
    space == SPACE_DATA && return project_point_3d(cam, x, y, z)
    v = cam.viewport
    space == SPACE_PIXEL && return (v.x + x, v.y + v.h - y, -1.0e-4 * z)
    space == SPACE_CLIP && ((x, y) = (0.5 * (x + 1.0), 0.5 * (y + 1.0)))
    return (v.x + x * v.w, v.y + v.h * (1.0 - y), z)
end

function _render_axis3_meshes!(ctx, meshes::Vector{MeshBuffer3D}, cam::Camera3D)::Tuple{
    Bool,
    Vector{Float64},
    Int64,
    Int64,
    Int64,
    Int64,
    Float64,
}
    isempty(meshes) && return (false, Float64[], Int64(0), Int64(0), Int64(0), Int64(0), 1.0)

    # Count total vertices and faces across all meshes
    total_verts = Int64(0)
    total_faces = Int64(0)
    for m in meshes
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
        1.0,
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

    for m in meshes
        nv = Int64(length(m.px))
        has_n = m.shading && length(m.nx) == nv
        capped = m.matcap.rows > 0 && length(m.nx) == nv
        for i in 1:nv
            vi = v_off + i
            px = m.px[i]
            py = m.py[i]
            pz = m.pz[i]
            if isfinite(px) && isfinite(py) && isfinite(pz)
                q = _project_in(cam, m.style.space, px, py, pz)
                sx[vi] = q[1]
                sy[vi] = q[2]
                sz[vi] = q[3]
                if isfinite(q[1]) && isfinite(q[2])
                    q[1] < min_px && (min_px = q[1])
                    q[1] > max_px && (max_px = q[1])
                    q[2] < min_py && (min_py = q[2])
                    q[2] > max_py && (max_py = q[2])
                end
                c = (m.r[i], m.g[i], m.b[i], m.a[i])
                nw = has_n || capped ?
                    _v3_normalize((m.nx[i] * inv_msx, m.ny[i] * inv_msy, m.nz[i] * inv_msz)) : (0.0, 0.0, 1.0)
                capped && (c = _matcap_color(m.matcap, cam, nw))
                if has_n
                    wp = model_point_3d(cam, px, py, pz)
                    vdir = _v3_normalize(_v3_sub(wp, cam.eyeposition))
                    sc = shade_vertex_blinn_phong(
                        nw,
                        vdir,
                        c[1],
                        c[2],
                        c[3],
                        c[4],
                        cam,
                        m.diffuse,
                        m.specular,
                        m.shininess,
                        m.backlight,
                    )
                    sr[vi] = sc[1]
                    sg[vi] = sc[2]
                    sb[vi] = sc[3]
                    sa[vi] = sc[4]
                else
                    sr[vi], sg[vi], sb[vi], sa[vi] = c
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
        1.0,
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
        1.0,
    )

    # Vertex screen coords relative to the tight bbox origin, in raster pixels
    rs = _raster_scale(ctx)
    pw, ph = Int64(ceil(bw * rs)), Int64(ceil(bh * rs))
    ox = Float64(bx0)
    oy = Float64(by0)
    for i in 1:total_verts
        if isfinite(sx[i])
            sx[i] = (sx[i] - ox) * rs
            sy[i] = (sy[i] - oy) * rs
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

    npix = pw * ph
    pix = Vector{UInt32}(undef, npix)
    depthbuf = Vector{Float64}(undef, npix)
    for k in 1:npix
        pix[k] = UInt32(0)
        depthbuf[k] = Inf
    end

    rasterize_mesh!(pix, depthbuf, pw, ph, sx, sy, sz, sr, sg, sb, sa, sorted_faces)
    draw_image_scaled!(ctx, pix, pw, ph, ox, oy, pw / rs, ph / rs, false)
    return (true, depthbuf, bx0, by0, pw, ph, rs)
end

# ── Depth-Buffer Visibility Test for Crisp Vector Overlays ───────────────────

@inline function _depth_visible(
    depthbuf::Vector{Float64},
    bx0::Int64,
    by0::Int64,
    bw::Int64,
    bh::Int64,
    rs::Float64,
    px::Float64,
    py::Float64,
    z::Float64,
    bias::Float64,
)::Bool
    ix = Int64(round(px * rs)) - Int64(round(bx0 * rs))
    iy = Int64(round(py * rs)) - Int64(round(by0 * rs))
    (ix < 1 || ix > bw || iy < 1 || iy > bh) && return true
    d = depthbuf[ix + (iy - 1) * bw]
    return z <= d + bias
end

# ── 3D Lines & Wireframes (Vector Canvas2D + Optional Depth Testing) ─────────

"Contour lines with labels on them; the parts outside the axis are left out."
function _draw_labelled_lines3!(ctx, ax::Axis3, res::ResolvedAxis3, cam::Camera3D, l::LineBuffer3D)
    p, labels = getfield(l, :plot), getfield(l, :labels)[1]
    pts, starts = _Pt[], Int64[]
    texts, colors, places = String[], RGBA4[], Float64[]
    cols, widths = RGBA4[], Float64[]
    k, run = Int64(0), Int64(0)
    for i in eachindex(p.x)
        k < length(labels.starts) && labels.starts[k + 1] == i && (k += 1; run = Int64(0))
        q = (p.x[i], p.y[i], l.pz[i])
        shown = isfinite(q[1] + q[2] + q[3]) && !(ax.clip && _any_outside([q[1]], [q[2]], [q[3]], res))
        if shown && run == 0
            push!(starts, Int64(length(pts) + 1))
            push!(texts, labels.texts[k]); push!(colors, labels.colors[k]); push!(places, labels.positions[k])
        end
        if shown || run > 0
            at = shown ? project_point_3d(cam, q[1], q[2], q[3]) : (NaN, NaN, NaN)
            push!(pts, (at[1], at[2]))
            isempty(p.colors) || push!(cols, p.colors[i])
            isempty(p.linewidths) || push!(widths, p.linewidths[i])
        end
        run = shown ? run + 1 : Int64(0)
    end
    isempty(pts) && return nothing
    _draw_labelled_lines!(
        ctx, _with_fields(p, (; colors = cols, linewidths = widths)),
        LineLabels(Int64(1), starts, texts, colors, labels.fontsize, labels.font, labels.padding, places), pts,
    )
    return nothing
end

function _render_axis3_lines!(
    ctx,
    ax::Axis3,
    res::ResolvedAxis3,
    cam::Camera3D,
    has_depth::Bool,
    depthbuf::Vector{Float64},
    bx0::Int64,
    by0::Int64,
    bw::Int64,
    bh::Int64,
    rs::Float64,
)
    isempty(ax.lines) && return nothing
    for whole in ax.lines
        whole.visible || continue
        joined = !whole.is_segments
        if !isempty(getfield(whole, :labels))
            _draw_labelled_lines3!(ctx, ax, res, cam, _in_place(whole))
            continue
        end
        space = _move_style(whole).space
        ln = ax.clip && space == SPACE_DATA ? _clipped(_in_place(whole), res) : _in_place(whole)
        n = min(length(ln.px), min(length(ln.py), length(ln.pz)))
        n < 2 && continue
        # Project all vertices
        qx = Vector{Float64}(undef, n)
        qy = Vector{Float64}(undef, n)
        qz = Vector{Float64}(undef, n)
        for i in 1:n
            if isfinite(ln.px[i]) && isfinite(ln.py[i]) && isfinite(ln.pz[i])
                p = _project_in(cam, space, ln.px[i], ln.py[i], ln.pz[i])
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
                        rs,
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
                                rs,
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
                                    rs,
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

        p = getfield(ln, :plot)
        if isempty(ln.colors) && isempty(ln.linewidths)
            # One stroke; pieces that meet are joined, so corners and dashes run through.
            pts = NTuple{2, Float64}[]
            for k in 1:nsegs
                a, b = (qx[seg_a[k]], qy[seg_a[k]]), (qx[seg_b[k]], qy[seg_b[k]])
                if !(joined && !isempty(pts) && pts[end] == a)
                    isempty(pts) || push!(pts, (NaN, NaN))
                    push!(pts, a)
                end
                push!(pts, b)
            end
            ln.linewidth > 0.0 && _stroke_points!(
                ctx, p, pts, ln.color, ln.linewidth,
                _linestyle_pattern(ln.linestyle, ln.dash_pattern, ln.linewidth),
            )
        else
            set_line_style!(
                ctx, _linestyle_pattern(ln.linestyle, ln.dash_pattern, ln.linewidth), p.linecap, p.joinstyle,
                _miter(p),
            )
            set_line_width(ctx, ln.linewidth)
            # Back-to-front painter-sorted per-vertex colored 3D curves (e.g. Lorenz)
            order = Vector{Int64}(undef, nsegs)
            for s in 1:nsegs
                order[s] = s
            end
            _heapsort_desc_idx!(order, seg_z)
            for k in 1:nsegs
                s = order[k]
                a = seg_a[s]
                b = seg_b[s]
                c1 = _each_or(ln.colors, a, ln.color)
                c2 = _each_or(ln.colors, b, ln.color)
                isempty(ln.linewidths) || set_line_width(
                    ctx, 0.5 * (_each_or(ln.linewidths, a, 0.0) + _each_or(ln.linewidths, b, 0.0)),
                )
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
    res::ResolvedAxis3,
    cam::Camera3D,
    t::AxisTransform,
    has_depth::Bool,
    depthbuf::Vector{Float64},
    bx0::Int64,
    by0::Int64,
    bw::Int64,
    bh::Int64,
    rs::Float64,
)
    isempty(ax.scatters) && return nothing
    for whole in ax.scatters
        whole.visible || continue
        sc, space = _in_place(whole), _move_style(whole).space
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
            ax.clip && space == SPACE_DATA && (
                _outside(sc.px[i], res.xmin, res.xmax) || _outside(sc.py[i], res.ymin, res.ymax) ||
                _outside(sc.pz[i], res.zmin, res.zmax)
            ) && continue
            if isfinite(sc.px[i]) && isfinite(sc.py[i]) && isfinite(sc.pz[i])
                p = _project_in(cam, space, sc.px[i], sc.py[i], sc.pz[i])
                if isfinite(p[1]) && isfinite(p[2])
                    if !has_depth ||
                            _depth_visible(
                                depthbuf,
                                bx0,
                                by0,
                                bw,
                                bh,
                                rs,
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
        at = Int64[orig[k] for k in order]
        p = getfield(sc, :plot)
        x, y = Float64[qx[k] for k in order], Float64[-qy[k] for k in order]
        if p.transform_marker # sizes grow and shrink with the axis
            fx, fy = cam.model_scales[1], cam.model_scales[2]
            p = _with_fields(
                p, (;
                    markersize = fx * p.markersize, markersizes = Float64[fx * s for s in p.markersizes],
                    sizes_y = isempty(p.sizes_y) ? Float64[fy * s for s in (isempty(p.markersizes) ? [p.markersize] : p.markersizes)] :
                        Float64[fy * s for s in p.sizes_y],
                ),
            )
        end
        p.data_space && (p = _pixel_markers(cam, p, sc.pz))
        _draw_scatter_plot!(
            ctx, ax.flat, t, _with_fields(
                p, (;
                    x, y, colors = _picked(p.colors, at), markersizes = _picked(p.markersizes, at),
                    sizes_y = _picked(p.sizes_y, at), rotations = _picked(p.rotations, at),
                    markers = _picked(p.markers, at), style = _picked_style(getfield(p, :style), at),
                ),
            ),
        )
    end
    return nothing
end

"""
A scatter with sizes in data units, turned into one with sizes in pixels. The markers face the
viewer and shrink with distance (Makie `project_marker`).
"""
function _pixel_markers(cam::Camera3D, p::ScatterPlot, z::Vector{Float64})::ScatterPlot
    n = length(p.x)
    w, h = Vector{Float64}(undef, n), Vector{Float64}(undef, n)
    for i in 1:n
        depth = _mat4_mul_point(cam.projectionview, p.x[i], p.y[i], z[i])[4]
        a = _each_or(p.markersizes, i, p.markersize)
        b = isempty(p.sizes_y) ? a : p.sizes_y[min(i, length(p.sizes_y))]
        w[i] = 0.5 * a * abs(cam.projection[1] / depth) * cam.viewport.w
        h[i] = 0.5 * b * abs(cam.projection[6] / depth) * cam.viewport.h
    end
    return _with_fields(p, (; markersizes = w, sizes_y = h, data_space = false, transform_marker = false))
end

function _picked_style(s::PlotStyle, at::Vector{Int64})::PlotStyle
    isempty(s.outlines) && isempty(s.outline_widths) && isempty(s.offsets) && return s
    c = copy_style(s)
    c.outlines, c.outline_widths = _picked(s.outlines, at), _picked(s.outline_widths, at)
    c.offsets = _picked(s.offsets, at)
    return c
end
"Values of a per-point attribute for the points `at`; a shared value stays as it is."
_picked(v::Vector{T}, at::Vector{Int64}) where {T} =
    length(v) <= 1 ? v : T[v[min(i, length(v))] for i in at]

# ── Flat plots and text ──────────────────────────────────────────────────────
"The map from a plane in the box to the picture, for `_draw_polar_plot!`."
struct PlaneMap
    cam::Camera3D
    place::Place3
end
_polar_px(m::PlaneMap, a::Float64, b::Float64, i::Integer = 0)::NTuple{2, Float64} =
    (p = _on(m.place, a, b, i); q = project_point_3d(m.cam, p[1], p[2], p[3]); (q[1], q[2]))
_polar_xy(m::PlaneMap, a::Float64, b::Float64)::NTuple{2, Float64} = (q = _polar_px(m, a, b); (q[1], -q[2]))
function _polar_columns(m::PlaneMap, a::Vector{Float64}, b::Vector{Float64})
    x, y = Vector{Float64}(undef, length(a)), Vector{Float64}(undef, length(a))
    for i in eachindex(a)
        q = _polar_px(m, a[i], b[i], i)
        x[i], y[i] = q[1], -q[2]
    end
    return x, y
end
_polar_box(m::PlaneMap, x1::Float64, x2::Float64, y1::Float64, y2::Float64) = NTuple{2, Float64}[
    _polar_px(m, x1, y1), _polar_px(m, x2, y1), _polar_px(m, x2, y2), _polar_px(m, x1, y2),
]
function _draw_polar_cells!(
    ctx, m::PlaneMap, xs::Vector{Float64}, ys::Vector{Float64}, nx::Int64, ny::Int64, pixels::Vector{RGBA4},
)
    corners = NTuple{2, Float64}[_polar_px(m, x, y) for y in ys for x in xs]
    draw_rect_heatmap!(ctx, corners, nx, ny, pixels)
    return nothing
end

"Corners of the part of a plane inside the axis limits; empty when the plane is outside or tilted."
function _plane_corners(p::Place3, r::ResolvedAxis3)::Vector{_V3}
    lo, hi = (r.xmin, r.ymin, r.zmin), (r.xmax, r.ymax, r.zmax)
    i = p.ex[1] != 0.0 ? 1 : 2
    j = p.ey[3] != 0.0 ? 3 : 2
    k = 6 - i - j
    _outside(p.at[k], lo[k], hi[k]) && return _V3[]
    out = _V3[]
    for (u, v) in ((false, false), (true, false), (true, true), (false, true))
        push!(out, ntuple3(
            i == 1 ? (u ? hi[1] : lo[1]) : p.at[1],
            i == 2 ? (u ? hi[2] : lo[2]) : j == 2 ? (v ? hi[2] : lo[2]) : p.at[2],
            j == 3 ? (v ? hi[3] : lo[3]) : p.at[3],
        ))
    end
    return out
end
ntuple3(a::Float64, b::Float64, c::Float64)::_V3 = (a, b, c)

_is_text_kind(kind::Int64) = kind == PLOT_TEXT || kind == PLOT_LABEL || kind == PLOT_ANNOTATION
"""
Draw the flat plots of an axis: with `pass` 1 those behind the middle of the box, with 2
those in front, with 3 the texts, which nothing covers.
"""
function _draw_flat_plots!(ctx, ax::Axis3, r::ResolvedAxis3, cam::Camera3D, t, pass::Int64)
    flat = ax.flat
    isempty(flat.plot_order) && return nothing
    middle = project_point_3d(cam, 0.5 * (r.xmin + r.xmax), 0.5 * (r.ymin + r.ymax), 0.5 * (r.zmin + r.zmax))[3]
    for (k, (kind, idx)) in enumerate(flat.plot_order)
        st = _plot_style(flat, kind, idx)
        if st.space != SPACE_DATA
            v = cam.viewport
            box = AxisTransform(v.x, v.y, v.w, v.h, 0.0, 1.0, 0.0, 1.0, IDENTITY_SCALE, IDENTITY_SCALE, false, false)
            pass == 3 && _draw_plot!(ctx, flat, _space_axes(box, st.space), kind, idx)
            continue
        end
        place = _in_place(ax.places[k], st)
        m = PlaneMap(cam, place)
        if _is_text_kind(kind)
            pass == 3 || continue
            _draw_polar_plot!(ctx, flat, t, m, kind, idx)
            kind == PLOT_LABEL && flat.labels[idx].on_top &&
                _draw_labels!(ctx, t, _polar_label(m, flat.labels[idx]))
            continue
        end
        pass == 3 && continue
        along = _along_axes(place)
        corners = along ? _plane_corners(place, r) :
            _V3[_on(place, a, b) for (a, b) in ((0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0))]
        isempty(corners) && continue
        depth = 0.0
        for q in corners
            depth += 0.25 * project_point_3d(cam, q[1], q[2], q[3])[3]
        end
        (depth > middle) == (pass == 1) || continue
        if ax.clip && along
            save(ctx)
            begin_path(ctx)
            for (i, q) in enumerate(corners)
                px = project_point_3d(cam, q[1], q[2], q[3])
                i == 1 ? move_to(ctx, px[1], px[2]) : line_to(ctx, px[1], px[2])
            end
            close_path(ctx)
            clip_nonzero(ctx)
        end
        _draw_polar_plot!(ctx, flat, t, m, kind, idx)
        ax.clip && along && restore(ctx)
    end
    return nothing
end

# ── Ticks, Tick Labels & Rotated Axis Labels (Exact Makie axis3d.jl) ─────────

function _draw_dim_ticks!(
    ctx,
    ax::Axis3,
    res::ResolvedAxis3,
    cam::Camera3D,
    dim::Int64,
    st::Dim3Style,
    ticks::Vector{Float64},
    labels::Vector{TickLabel},
    miv::Bool,
    min1::Bool,
    min2::Bool,
)
    fonts = getfield(ax, :fonts)
    ticksize = st.ticksize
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

    az_deg = mod(ax.azimuth * (180.0 / pi), 180.0)
    az_deg == 0.0 && (az_deg = 180.0)
    z_use_f1 = (45.0 <= az_deg <= 135.0)

    nt = min(length(ticks), length(labels))
    if st.ticksvisible && st.tickwidth > 0.0 && st.tickcolor[4] > 0.0 && nt > 0
        _set_stroke!(ctx, st.tickcolor, st.tickwidth)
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
    return nothing
end

function _draw_dim_labels!(
    ctx,
    ax::Axis3,
    res::ResolvedAxis3,
    cam::Camera3D,
    dim::Int64,
    st::Dim3Style,
    ticks::Vector{Float64},
    labels::Vector{TickLabel},
    miv::Bool,
    min1::Bool,
    min2::Bool,
)
    fonts = getfield(ax, :fonts)
    ticksize = st.ticksize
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
    if st.ticklabelsvisible && nt > 0
        font = _resolve_font(fonts, st.ticklabelfont)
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
            dist = ticksize + st.ticklabelpad
            lx = q1[1] + dist * ux
            ly = q1[2] + dist * uy
            lab = labels[i]
            _draw_tick_label!(
                ctx,
                lab,
                lx,
                ly,
                st.ticklabelsize,
                ha,
                va,
                st.ticklabelcolor,
                font.weight,
                font.family,
                font.italic,
            )
        end
    end

    if st.labelvisible && !isempty(st.label)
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
            lx = mx + st.labeloffset * ovx
            ly = my - st.labeloffset * ovy
            offset_ang = atan(ovy, ovx)
            ang_up = mod(offset_ang + pi, pi) - 0.5 * pi
            slight_flip = ang_up < -(88.0 * pi / 180.0)
            slight_flip && (ang_up += pi)
            turn = isnan(st.labelrotation) ? ang_up : st.labelrotation
            auto = isnan(st.labelalign[1])
            va3 = ovy > 0.0 || slight_flip ? 0.0 : 1.0
            _draw_text_at!(
                ctx, st.label, lx, ly, st.labelsize, auto ? 0.5 : st.labelalign[1], auto ? va3 : st.labelalign[2],
                turn, st.labelcolor, _resolve_font(fonts, st.labelfont),
            )
        end
    end
    return nothing
end

# ── Top-Level Axis3 Draw Entry Point ─────────────────────────────────────────

"All plots of a 3D axis. Flat ones behind the middle come first, texts last."
function _draw_axis3_plots!(ctx, ax::Axis3, res::ResolvedAxis3, cam::Camera3D, t::AxisTransform)
    _draw_flat_plots!(ctx, ax, res, cam, t, Int64(1))
    # Surfaces first; lines and markers are then hidden where a surface is in front of them.
    has_depth, depthbuf, bx0, by0, bw, bh, rs = _render_axis3_meshes!(ctx, _drawn_meshes(ax, res, cam), cam)
    _render_axis3_lines!(ctx, ax, res, cam, has_depth, depthbuf, bx0, by0, bw, bh, rs)
    _render_axis3_scatters!(ctx, ax, res, cam, t, has_depth, depthbuf, bx0, by0, bw, bh, rs)
    _draw_flat_plots!(ctx, ax, res, cam, t, Int64(2))
    _draw_flat_plots!(ctx, ax, res, cam, t, Int64(3))
    return nothing
end

function draw_axis3!(ctx, ax::Axis3, res::ResolvedAxis3, irect::Rect2)
    getfield(ax, :scene_view).on && return draw_scene_axis!(ctx, ax, res, irect)
    # The scene reaches into the protrusions around the frame of the block.
    pl, pr, pb, pt = ax.protrusions
    sa = _round_corners(Rect2(irect.x - pl, irect.y - pt, irect.w + pl + pr, irect.h + pt + pb))
    if ax.clip_decorations
        save(ctx)
        begin_path(ctx)
        rect(ctx, sa.x, sa.y, sa.w, sa.h)
        clip_nonzero(ctx)
    end
    bg = ax.backgroundcolor
    if bg[4] > 0.0
        set_fill_rgba(ctx, 255.0 * bg[1], 255.0 * bg[2], 255.0 * bg[3], bg[4])
        fill_rect(ctx, sa.x, sa.y, sa.w, sa.h)
    end
    cam = calculate_axis3_camera(
        res.xmin, res.xmax, res.ymin, res.ymax, res.zmin, res.zmax, sa, pl, pr, pb, pt, ax.elevation,
        ax.azimuth, ax.perspectiveness, ax.aspect_mode, ax.aspect_xyz, ax.viewmode, ax.xreversed,
        ax.yreversed, ax.zreversed, ax.zoom_mult, ax.near, ax.axis_offset,
        getfield(ax, :lights),
    )
    a = getfield(ax, :attrs)
    sx, sy, sz = _dim3_x(a), _dim3_y(a), _dim3_z(a)
    d1, d2, d3 = Int64(1), Int64(2), Int64(3)

    # Behind the plots: ticks, panels, grids and spines.
    _draw_dim_ticks!(ctx, ax, res, cam, d1, sx, res.xticks, res.xticklabels, res.mi1, res.mi2, res.mi3)
    _draw_dim_ticks!(ctx, ax, res, cam, d2, sy, res.yticks, res.yticklabels, res.mi2, res.mi1, res.mi3)
    _draw_dim_ticks!(ctx, ax, res, cam, d3, sz, res.zticks, res.zticklabels, res.mi3, res.mi1, res.mi2)
    _draw_axis3_panels!(ctx, ax, res, cam)
    _draw_dim_grid_and_spines!(ctx, ax, res, cam, d1, sx, res.xticks, res.mi2, res.mi3)
    _draw_dim_grid_and_spines!(ctx, ax, res, cam, d2, sy, res.yticks, res.mi1, res.mi3)
    _draw_dim_grid_and_spines!(ctx, ax, res, cam, d3, sz, res.zticks, res.mi1, res.mi2)

    # Pixels in, pixels out: the plots below are projected before they are drawn.
    t = AxisTransform(
        irect.x, irect.y, irect.w, irect.h, irect.x, irect.w, -(irect.y + irect.h), irect.h, IDENTITY_SCALE,
        IDENTITY_SCALE, false, false,
    )
    save(ctx)
    begin_path(ctx)
    rect(ctx, sa.x, sa.y, sa.w, sa.h)
    clip_nonzero(ctx)
    _draw_axis3_plots!(ctx, ax, res, cam, t)
    restore(ctx)

    _draw_dim_front_spine!(ctx, ax, res, cam, d1, sx, res.mi2, res.mi3)
    _draw_dim_front_spine!(ctx, ax, res, cam, d2, sy, res.mi1, res.mi3)
    _draw_dim_front_spine!(ctx, ax, res, cam, d3, sz, res.mi1, res.mi2)

    _draw_dim_labels!(ctx, ax, res, cam, d1, sx, res.xticks, res.xticklabels, res.mi1, res.mi2, res.mi3)
    _draw_dim_labels!(ctx, ax, res, cam, d2, sy, res.yticks, res.yticklabels, res.mi2, res.mi1, res.mi3)
    _draw_dim_labels!(ctx, ax, res, cam, d3, sz, res.zticks, res.zticklabels, res.mi3, res.mi1, res.mi2)

    if ax.titlevisible && !isempty(ax.title)
        _draw_text_at!(
            ctx, ax.title, irect.x + ax.titlealign * irect.w, irect.y - ax.titlegap, ax.titlesize,
            ax.titlealign, 0.0, 0.0, ax.titlecolor, _resolve_font(getfield(ax, :fonts), ax.titlefont),
        )
    end
    ax.clip_decorations && restore(ctx)
    _draw_axis_legends!(ctx, ax, sa)
    return nothing
end
