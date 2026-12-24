# VENDORED (translated) from Makie v0.24.11 — src/jl_rasterizer/main.jl
# (the rasterizer inner loop: edge functions, bounding-box scan, barycentric
# interpolation `w / area`, depth test `<=`, standard_transparency blend).
# License: MIT (see VENDORED.md).
#
# WASM-DIVERGENCE (typed translation, semantics preserved):
#   - shader/uniform machinery (@nospecialize Functions — banned P5) dropped:
#     the only fragment program the 2D core needs is Gouraud vertex color
#   - Colorant framebuffers → flat Vector{NTuple{4,Float64}} RGBA buffer
#   - arbitrary winding accepted (negative-area faces are vertex-swapped;
#     upstream's geometry stage guarantees CCW before the loop)
#   - coverage-based edge antialiasing (signed pixel distance per edge,
#     clamped to [0,1], multiplied): upstream jl_rasterizer is hard-edged,
#     but the rendering ORACLE here is Cairo's antialiased mesh patterns —
#     hard edges score outside the reference threshold on band tests
#   - compositing replaces standard_transparency: the per-mesh buffer is
#     non-premultiplied RGBA (ImageData blit); same-color fragments keep the
#     higher coverage (surface continuation — shared-edge feathers must not
#     double-cover translucent fills), different-color fragments source-over
#     in painter's order (distinct surfaces in one mesh, e.g. arrow overlaps
#     — Cairo composites successive patches the same way)

@inline _edge_function(
    ax::Float64,
    ay::Float64,
    bx::Float64,
    by::Float64,
    cx::Float64,
    cy::Float64,
) = (cx - ax) * (by - ay) - (cy - ay) * (bx - ax)

"A color channel from 0 to 1 as a byte. Runs several times per pixel, so it skips range checks."
@inline function _byte8(v::Float64)::UInt32
    v > 0.0 || return UInt32(0)
    v < 1.0 || return UInt32(255)
    return unsafe_trunc(UInt32, 255.0 * v + 0.5)
end

@inline _mesh_read_rgba(pix::Vector{NTuple{4, Float64}}, k::Int64) = pix[k]

@inline function _mesh_read_rgba(pix::Vector{UInt32}, k::Int64)::NTuple{4, Float64}
    p = pix[k]
    inv255 = 1.0 / 255.0
    return (
        Float64((p >> 16) & UInt32(0xff)) * inv255,
        Float64((p >> 8) & UInt32(0xff)) * inv255,
        Float64(p & UInt32(0xff)) * inv255,
        Float64((p >> 24) & UInt32(0xff)) * inv255,
    )
end

@inline function _mesh_write_rgba!(
    pix::Vector{NTuple{4, Float64}},
    k::Int64,
    r::Float64,
    g::Float64,
    b::Float64,
    a::Float64,
)
    pix[k] = (r, g, b, a)
    return nothing
end

@inline function _mesh_write_rgba!(
    pix::Vector{UInt32},
    k::Int64,
    r::Float64,
    g::Float64,
    b::Float64,
    a::Float64,
)
    pix[k] = (_byte8(a) << 24) | (_byte8(r) << 16) | (_byte8(g) << 8) | _byte8(b)
    return nothing
end

"Shrink the row `lo:hi` to where `slope * x + offset` can be positive."
@inline function _row_span(lo::Float64, hi::Float64, slope::Float64, offset::Float64)
    if slope > 0.0
        x = -offset / slope
        return (x > lo ? x : lo), hi
    elseif slope < 0.0
        x = -offset / slope
        return lo, (x < hi ? x : hi)
    end
    return offset > 0.0 ? (lo, hi) : (1.0, 0.0)
end

# Two faces at one pixel are separate surfaces when their depths differ by more than this.
const DEPTH_GAP = 1.0e-7
"Add a color behind what pixel `k` already shows."
function _blend_under!(pix, k::Int64, r::Float64, g::Float64, b::Float64, a::Float64)
    dst = _mesh_read_rgba(pix, k)
    da = dst[4]
    da < 0.996 || return nothing
    rest = a * (1.0 - da)
    out = da + rest
    out > 0.0 && _mesh_write_rgba!(
        pix, k, (da * dst[1] + rest * r) / out, (da * dst[2] + rest * g) / out, (da * dst[3] + rest * b) / out, out,
    )
    return nothing
end

"""
    rasterize_mesh!(pix, depth, w, h, fx, fy, fz, fr, fg, fb, fa, faces)

Gouraud-rasterize triangles into the RGBA buffer `pix` (row-major flat,
index = x + (y−1)·w) with depth buffer `depth`. Vertex positions are PIXEL
coords (fx/fy), `fz` the per-vertex depth (smaller = nearer, jl_rasterizer's
`<=` test), `faces` flat vertex-index triples (1-based). Supports both
`Vector{NTuple{4,Float64}}` and compact packed `0xAARRGGBB` `Vector{UInt32}`.
"""
function rasterize_mesh!(
    pix::Vector{P},
    depthbuf::Vector{Float64},
    w::Int64,
    h::Int64,
    fx::Vector{Float64},
    fy::Vector{Float64},
    fz::Vector{Float64},
    fr::Vector{Float64},
    fg::Vector{Float64},
    fb::Vector{Float64},
    fa::Vector{Float64},
    faces::Vector{Int64},
) where {P <: Union{NTuple{4, Float64}, UInt32}}
    nfaces = div(length(faces), 3)
    for fi in 1:nfaces
        i1 = faces[3 * fi - 2]
        i2 = faces[3 * fi - 1]
        i3 = faces[3 * fi]
        # faces touching a NaN vertex draw nothing (Band-with-NaN gaps —
        # matches Cairo, which skips mesh patches with non-finite corners)
        (
            isfinite(fx[i1]) &&
                isfinite(fy[i1]) &&
                isfinite(fx[i2]) &&
                isfinite(fy[i2]) &&
                isfinite(fx[i3]) &&
                isfinite(fy[i3])
        ) || continue
        # accept either winding: swap to positive area (upstream guarantees CCW)
        area = _edge_function(fx[i1], fy[i1], fx[i2], fy[i2], fx[i3], fy[i3])
        if area < 0.0
            i2, i3 = i3, i2
            area = -area
        end
        area == 0.0 && continue
        x1 = fx[i1]
        y1 = fy[i1]
        x2 = fx[i2]
        y2 = fy[i2]
        x3 = fx[i3]
        y3 = fy[i3]
        xmin = max(Int64(floor(min(x1, min(x2, x3)))), 1)
        xmax = min(Int64(ceil(max(x1, max(x2, x3)))), w)
        ymin = max(Int64(floor(min(y1, min(y2, y3)))), 1)
        ymax = min(Int64(ceil(max(y1, max(y2, y3)))), h)
        # per-edge gradient magnitudes (edge-fn change per pixel step) for
        # the signed-distance coverage term
        g1 = sqrt((y3 - y2)^2 + (x3 - x2)^2)
        g2 = sqrt((y1 - y3)^2 + (x1 - x3)^2)
        g3 = sqrt((y2 - y1)^2 + (x2 - x1)^2)
        (g1 == 0.0 || g2 == 0.0 || g3 == 0.0) && continue
        # beyond half a pixel outside an edge nothing is covered
        t1, t2, t3 = -0.5 * g1, -0.5 * g2, -0.5 * g3
        opaque = fa[i1] == 1.0 && fa[i2] == 1.0 && fa[i3] == 1.0
        # each edge function is linear along a row: slope * x + offset
        a1, a2, a3 = y3 - y2, y1 - y3, y2 - y1
        for py in ymin:ymax
            cy = Float64(py)
            o1 = -x2 * a1 - (cy - y2) * (x3 - x2)
            o2 = -x3 * a2 - (cy - y3) * (x1 - x3)
            o3 = -x1 * a3 - (cy - y1) * (x2 - x1)
            lo, hi = Float64(xmin), Float64(xmax)
            lo, hi = _row_span(lo, hi, a1, o1 - t1)
            lo, hi = _row_span(lo, hi, a2, o2 - t2)
            lo, hi = _row_span(lo, hi, a3, o3 - t3)
            lo <= hi || continue
            for px in Int64(floor(lo)):Int64(ceil(hi))
                cx = Float64(px)
                w1 = a1 * cx + o1
                w2 = a2 * cx + o2
                w3 = a3 * cx + o3
                (w1 <= t1 || w2 <= t2 || w3 <= t3) && continue
                if opaque && w1 >= 0.0 && w2 >= 0.0 && w3 >= 0.0
                    # Solid pixel of an opaque face: it replaces what is there.
                    f = 1.0 / (w1 + w2 + w3)
                    b1, b2, b3 = f * w1, f * w2, f * w3
                    d = b1 * fz[i1] + b2 * fz[i2] + b3 * fz[i3]
                    k = px + (py - 1) * w
                    if d <= depthbuf[k]
                        depthbuf[k] = d
                        _mesh_write_rgba!(
                            pix, k, b1 * fr[i1] + b2 * fr[i2] + b3 * fr[i3],
                            b1 * fg[i1] + b2 * fg[i2] + b3 * fg[i3],
                            b1 * fb[i1] + b2 * fb[i2] + b3 * fb[i3], 1.0,
                        )
                    elseif d > depthbuf[k] + DEPTH_GAP
                        _blend_under!(
                            pix, k, b1 * fr[i1] + b2 * fr[i2] + b3 * fr[i3],
                            b1 * fg[i1] + b2 * fg[i2] + b3 * fg[i3],
                            b1 * fb[i1] + b2 * fb[i2] + b3 * fb[i3], 1.0,
                        )
                    end
                    continue
                end
                # coverage: pixels INSIDE stay exactly solid (shared interior
                # edges must not seam — each center is inside one triangle);
                # only the outside of an edge is feathered by signed distance
                c1 = w1 >= 0.0 ? 1.0 : clamp(w1 / g1 + 0.5, 0.0, 1.0)
                c2 = w2 >= 0.0 ? 1.0 : clamp(w2 / g2 + 0.5, 0.0, 1.0)
                c3 = w3 >= 0.0 ? 1.0 : clamp(w3 / g3 + 0.5, 0.0, 1.0)
                cov = c1 * c2 * c3
                cov <= 0.0 && continue
                b1 = max(w1, 0.0) / area
                b2 = max(w2, 0.0) / area
                b3 = max(w3, 0.0) / area
                bs = b1 + b2 + b3
                bs == 0.0 && continue
                b1 /= bs
                b2 /= bs
                b3 /= bs
                d = b1 * fz[i1] + b2 * fz[i2] + b3 * fz[i3]
                k = px + (py - 1) * w
                solid = w1 >= 0.0 && w2 >= 0.0 && w3 >= 0.0
                if d > depthbuf[k]
                    # Behind what is there: it shows through a see-through face.
                    solid && d > depthbuf[k] + DEPTH_GAP && _blend_under!(
                        pix, k, b1 * fr[i1] + b2 * fr[i2] + b3 * fr[i3], b1 * fg[i1] + b2 * fg[i2] + b3 * fg[i3],
                        b1 * fb[i1] + b2 * fb[i2] + b3 * fb[i3], b1 * fa[i1] + b2 * fa[i2] + b3 * fa[i3],
                    )
                    continue
                end
                another = solid && isfinite(depthbuf[k]) && depthbuf[k] > d + DEPTH_GAP
                cov >= 0.5 && (depthbuf[k] = d) # only solid pixels occlude
                sr = b1 * fr[i1] + b2 * fr[i2] + b3 * fr[i3]
                sg = b1 * fg[i1] + b2 * fg[i2] + b3 * fg[i3]
                sb = b1 * fb[i1] + b2 * fb[i2] + b3 * fb[i3]
                sa = cov * (b1 * fa[i1] + b2 * fa[i2] + b3 * fa[i3])
                # Compositing (buffer is NON-premultiplied for the ImageData
                # blit; the canvas applies source-over against the scene):
                # same-color fragments are surface CONTINUATION — keep the
                # higher coverage so shared-edge feathers never double-cover
                # a translucent fill (Cairo composites each patch once);
                # different-color fragments are distinct surfaces meeting in
                # one mesh (e.g. overlapping arrows) — correct source-over
                # in painter's order, like Cairo's successive patches.
                dst = _mesh_read_rgba(pix, k)
                if !another && abs(sr - dst[1]) < 0.004 &&
                        abs(sg - dst[2]) < 0.004 &&
                        abs(sb - dst[3]) < 0.004
                    sa > dst[4] && _mesh_write_rgba!(pix, k, sr, sg, sb, sa)
                else
                    da = dst[4]
                    outa = sa + da * (1.0 - sa)
                    if outa > 0.0
                        _mesh_write_rgba!(
                            pix,
                            k,
                            (sa * sr + da * dst[1] * (1.0 - sa)) / outa,
                            (sa * sg + da * dst[2] * (1.0 - sa)) / outa,
                            (sa * sb + da * dst[3] * (1.0 - sa)) / outa,
                            outa,
                        )
                    end
                end
            end
        end
    end
    return nothing
end

"Raster pixels per figure unit: the screen's density, at most 3."
_raster_scale(ctx)::Float64 = min(max(pixel_scale(ctx), 0.5), 3.0)

"""
    draw_mesh!(ctx, fx, fy, fz, fr, fg, fb, fa, faces, x, y, w, h)

Draw the mesh (pixel-space vertices relative to the (x, y) origin).
UNIFORM-color meshes (bands, violins, solid arrow groups) become ONE canvas
path filled once: native antialiasing, no shared-edge seams, and a stream of
3 coords per vertex instead of w·h pixels — Cairo renders solid geometry
through exact-coverage paths the same way. Gouraud/multi-color meshes go
through the rasterizer + buffered-image blit.
"""
function draw_mesh!(
    ctx,
    fx::Vector{Float64},
    fy::Vector{Float64},
    fz::Vector{Float64},
    fr::Vector{Float64},
    fg::Vector{Float64},
    fb::Vector{Float64},
    fa::Vector{Float64},
    faces::Vector{Int64},
    x::Float64,
    y::Float64,
    w::Int64,
    h::Int64,
)
    (w <= 0 || h <= 0) && return nothing
    uniform = true
    for i in 2:length(fr)
        if fr[i] != fr[1] || fg[i] != fg[1] || fb[i] != fb[1] || fa[i] != fa[1]
            uniform = false
            break
        end
    end
    if uniform && length(fr) > 0
        draw_mesh_solid!(ctx, fx, fy, faces, x, y, fr[1], fg[1], fb[1], fa[1])
        return nothing
    end
    # Rasterize at the resolution of the screen.
    s = _raster_scale(ctx)
    pw, ph = Int64(ceil(w * s)), Int64(ceil(h * s))
    pix = Vector{UInt32}(undef, pw * ph)
    depthbuf = Vector{Float64}(undef, pw * ph)
    for k in 1:(pw * ph)
        pix[k] = UInt32(0)
        depthbuf[k] = Inf
    end
    rasterize_mesh!(
        pix, depthbuf, pw, ph, s == 1.0 ? fx : Float64[v * s for v in fx],
        s == 1.0 ? fy : Float64[v * s for v in fy], fz, fr, fg, fb, fa, faces,
    )
    # buffered image is column-major flat (i + (j-1)*ni) with ni = w — the
    # rasterizer's row-major x + (y-1)*w is the SAME linear layout
    draw_image_scaled!(ctx, pix, pw, ph, x, y, pw / s, ph / s, false)
    return nothing
end

"One path, one fill: every finite face as a closed subpath, nonzero winding."
function draw_mesh_solid!(
    ctx,
    fx::Vector{Float64},
    fy::Vector{Float64},
    faces::Vector{Int64},
    x::Float64,
    y::Float64,
    r::Float64,
    g::Float64,
    b::Float64,
    a::Float64,
)
    a <= 0.0 && return nothing
    begin_path(ctx)
    nfaces = div(length(faces), 3)
    for fi in 1:nfaces
        i1 = faces[3 * fi - 2]
        i2 = faces[3 * fi - 1]
        i3 = faces[3 * fi]
        (
            isfinite(fx[i1]) &&
                isfinite(fy[i1]) &&
                isfinite(fx[i2]) &&
                isfinite(fy[i2]) &&
                isfinite(fx[i3]) &&
                isfinite(fy[i3])
        ) || continue
        # Same direction for all, or faces on top of each other would cancel out.
        turn = (fx[i2] - fx[i1]) * (fy[i3] - fy[i1]) - (fy[i2] - fy[i1]) * (fx[i3] - fx[i1])
        turn < 0.0 && ((i2, i3) = (i3, i2))
        move_to(ctx, x + fx[i1], y + fy[i1])
        line_to(ctx, x + fx[i2], y + fy[i2])
        line_to(ctx, x + fx[i3], y + fy[i3])
        close_path(ctx)
    end
    set_fill_rgba(ctx, 255.0 * r, 255.0 * g, 255.0 * b, a)
    fill_nonzero(ctx)
    return nothing
end
