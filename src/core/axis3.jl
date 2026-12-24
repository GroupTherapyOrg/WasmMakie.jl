# Axis3 constructors, limits/visibility helpers, Colorbar overloads, and
# resolution — full Makie v0.24 API parity (types.jl + axis3d.jl).
# (`mutable struct Axis3` and `PLOT3D_*` are defined in `core/scene3d.jl`.)

function _parse_limits3_kw(lims)::NTuple{6, Float64}
    lims === nothing && return (NaN, NaN, NaN, NaN, NaN, NaN)
    if lims isa Tuple && length(lims) == 6
        return (
            _ascending(lims[1], lims[2])..., _ascending(lims[3], lims[4])..., _ascending(lims[5], lims[6])...,
        )
    elseif lims isa Tuple && length(lims) == 3
        x, y, z = map(_ends_pair, lims)
        (x === nothing || (x isa Tuple && length(x) == 2)) ||
            error("WasmMakie: unsupported x limits tuple")
        (y === nothing || (y isa Tuple && length(y) == 2)) ||
            error("WasmMakie: unsupported y limits tuple")
        (z === nothing || (z isa Tuple && length(z) == 2)) ||
            error("WasmMakie: unsupported z limits tuple")
        x1, x2 = x === nothing ? (NaN, NaN) : _ascending(x[1], x[2])
        y1, y2 = y === nothing ? (NaN, NaN) : _ascending(y[1], y[2])
        z1, z2 = z === nothing ? (NaN, NaN) : _ascending(z[1], z[2])
        return (x1, x2, y1, y2, z1, z2)
    end
    error("WasmMakie: unsupported Axis3 limits specification")
end

function _parse_aspect3(spec)::Tuple{Int64, _V3}
    if spec === nothing
        return (ASPECT3_TUPLE, (1.0, 1.0, 2.0 / 3.0))
    elseif spec === :equal
        return (ASPECT3_EQUAL, (1.0, 1.0, 1.0))
    elseif spec === :data
        return (ASPECT3_DATA, (1.0, 1.0, 1.0))
    elseif spec isa Tuple && length(spec) == 3 &&
            spec[1] isa Real && spec[2] isa Real && spec[3] isa Real
        return (ASPECT3_TUPLE, (Float64(spec[1]), Float64(spec[2]), Float64(spec[3])))
    end
    error("WasmMakie: unsupported Axis3 aspect specification")
end

"`textcolor` and `spinecolor` set all texts or all spines at once."
function _expand_axis3_kwargs(nt::NamedTuple)
    if haskey(nt, :textcolor)
        c = nt.textcolor
        nt = merge(
            (;
                titlecolor = c, xlabelcolor = c, ylabelcolor = c, zlabelcolor = c, xticklabelcolor = c,
                yticklabelcolor = c, zticklabelcolor = c,
            ), Base.structdiff(nt, NamedTuple{(:textcolor,)}),
        )
    end
    if haskey(nt, :spinecolor)
        c = nt.spinecolor
        nt = merge(
            (;
                xspinecolor_1 = c, xspinecolor_2 = c, xspinecolor_3 = c, xspinecolor_4 = c, yspinecolor_1 = c,
                yspinecolor_2 = c, yspinecolor_3 = c, yspinecolor_4 = c, zspinecolor_1 = c, zspinecolor_2 = c,
                zspinecolor_3 = c, zspinecolor_4 = c,
            ), Base.structdiff(nt, NamedTuple{(:spinecolor,)}),
        )
    end
    return nt
end

function _theme_lights(th::Theme)::SceneLights
    g = getfield(th, :globals)
    a, c = g.ambient, g.light_color
    return SceneLights((a[1], a[2], a[3]), (c[1], c[2], c[3]), g.light_direction, g.camera_relative_light)
end

function _build_axis3(
    th::Theme; limits = nothing, aspect = (1.0, 1.0, 2.0 / 3.0), zoom_mult::Real = 1.0,
    dim1_conversion = nothing, dim2_conversion = nothing, dim3_conversion = nothing, kwargs...,
)
    attrs = _setattrs!(_axis3_attrs(th), _expand_axis3_kwargs(values(kwargs)))
    x1, x2, y1, y2, z1, z2 = _parse_limits3_kw(limits)
    amode, axyz = _parse_aspect3(aspect)
    return Axis3(
        Int64(1), Int64(1), Int64(1), Int64(1), attrs, _theme_fonts(th), th, Float64(zoom_mult),
        (0.0, 0.0), amode, axyz, x1, x2, y1, y2, z1, z2, MeshBuffer3D[], LineBuffer3D[],
        ScatterBuffer3D[], Arrows3D[], Tuple{Int64, Int64}[], _build_axis(th), Place3[],
        SceneView(),
        _theme_lights(th), _start_dim(dim1_conversion), _start_dim(dim2_conversion), _start_dim(dim3_conversion),
    )
end
_set_axis3!(ax::Axis3, ::Val{:aspect}, v) =
    ((m, xyz) = _parse_aspect3(v); setfield!(ax, :aspect_mode, m); setfield!(ax, :aspect_xyz, xyz); v)
_set_axis3!(ax::Axis3, ::Val{:dim1_conversion}, v) = (setfield!(ax, :xdim, _start_dim(v)); v)
_set_axis3!(ax::Axis3, ::Val{:dim2_conversion}, v) = (setfield!(ax, :ydim, _start_dim(v)); v)
_set_axis3!(ax::Axis3, ::Val{:dim3_conversion}, v) = (setfield!(ax, :zdim, _start_dim(v)); v)
function _set_axis3!(ax::Axis3, ::Val{:limits}, v)
    x1, x2, y1, y2, z1, z2 = _parse_limits3_kw(v)
    ax.xmin, ax.xmax, ax.ymin, ax.ymax, ax.zmin, ax.zmax = x1, x2, y1, y2, z1, z2
    return v
end

Axis3(; kwargs...) = _build_axis3(current_theme(); kwargs...)

function _attach_axis3!(gp::GridPosition, ax::Axis3)
    empty!(_axis_now())
    empty!(_polar_now())
    _set_current!(_axis3_now(), ax)
    ax.row = gp.row
    ax.col = gp.col
    ax.row2 = gp.row2
    ax.col2 = gp.col2
    if gp.subgrid === nothing
        push!(gp.figure.axes3, ax)
    else
        push!(gp.subgrid.axes3, ax)
    end
    return ax
end

function Axis3(gp::GridPosition; kwargs...)
    th = gp.subgrid === nothing ? gp.figure.theme : gp.subgrid.theme
    ax = _build_axis3(th; kwargs...)
    return _attach_axis3!(gp, ax)
end

# ── Limits & Visibility Helpers for Axis3 ────────────────────────────────────

function xlims!(ax::Axis3, lo::Union{Nothing, Real}, hi::Union{Nothing, Real})
    a, b, rev = _ordered_limits(lo, hi)
    ax.xmin, ax.xmax, ax.xreversed = a, b, rev
    return ax
end
xlims!(ax::Axis3, t::Tuple{Any, Any}) = xlims!(ax, t[1], t[2])

function ylims!(ax::Axis3, lo::Union{Nothing, Real}, hi::Union{Nothing, Real})
    a, b, rev = _ordered_limits(lo, hi)
    ax.ymin, ax.ymax, ax.yreversed = a, b, rev
    return ax
end
ylims!(ax::Axis3, t::Tuple{Any, Any}) = ylims!(ax, t[1], t[2])

function zlims!(ax::Axis3, lo::Union{Nothing, Real}, hi::Union{Nothing, Real})
    a, b, rev = _ordered_limits(lo, hi)
    ax.zmin, ax.zmax, ax.zreversed = a, b, rev
    return ax
end
zlims!(ax::Axis3, t::Tuple{Any, Any}) = zlims!(ax, t[1], t[2])

function limits!(
    ax::Axis3,
    xlo::Union{Nothing, Real},
    xhi::Union{Nothing, Real},
    ylo::Union{Nothing, Real},
    yhi::Union{Nothing, Real},
    zlo::Union{Nothing, Real},
    zhi::Union{Nothing, Real},
)
    xlims!(ax, xlo, xhi)
    ylims!(ax, ylo, yhi)
    zlims!(ax, zlo, zhi)
    return ax
end

function limits!(ax::Axis3, xlims_t, ylims_t, zlims_t)
    xlims_t === nothing ? xlims!(ax, nothing, nothing) : xlims!(ax, xlims_t[1], xlims_t[2])
    ylims_t === nothing ? ylims!(ax, nothing, nothing) : ylims!(ax, ylims_t[1], ylims_t[2])
    zlims_t === nothing ? zlims!(ax, nothing, nothing) : zlims!(ax, zlims_t[1], zlims_t[2])
    return ax
end

function autolimits!(ax::Axis3)
    ax.xmin = NaN
    ax.xmax = NaN
    ax.ymin = NaN
    ax.ymax = NaN
    ax.zmin = NaN
    ax.zmax = NaN
    return ax
end

"Hide the label, tick labels, ticks and grid of the x axis; `grid = false` etc. keeps a part."
function hidexdecorations!(
    ax::Axis3; label::Bool = true, ticklabels::Bool = true, ticks::Bool = true, grid::Bool = true,
)
    label && (ax.xlabelvisible = false)
    ticklabels && (ax.xticklabelsvisible = false)
    ticks && (ax.xticksvisible = false)
    grid && (ax.xgridvisible = false)
    return ax
end
"Hide the label, tick labels, ticks and grid of the y axis; `grid = false` etc. keeps a part."
function hideydecorations!(
    ax::Axis3; label::Bool = true, ticklabels::Bool = true, ticks::Bool = true, grid::Bool = true,
)
    label && (ax.ylabelvisible = false)
    ticklabels && (ax.yticklabelsvisible = false)
    ticks && (ax.yticksvisible = false)
    grid && (ax.ygridvisible = false)
    return ax
end
"Hide the label, tick labels, ticks and grid of the z axis; `grid = false` etc. keeps a part."
function hidezdecorations!(
    ax::Axis3; label::Bool = true, ticklabels::Bool = true, ticks::Bool = true, grid::Bool = true,
)
    label && (ax.zlabelvisible = false)
    ticklabels && (ax.zticklabelsvisible = false)
    ticks && (ax.zticksvisible = false)
    grid && (ax.zgridvisible = false)
    return ax
end
function hidedecorations!(
    ax::Axis3; label::Bool = true, ticklabels::Bool = true, ticks::Bool = true, grid::Bool = true,
)
    hidexdecorations!(ax; label, ticklabels, ticks, grid)
    hideydecorations!(ax; label, ticklabels, ticks, grid)
    hidezdecorations!(ax; label, ticklabels, ticks, grid)
    return ax
end

function hidespines!(ax::Axis3)
    ax.xspinesvisible = false
    ax.yspinesvisible = false
    ax.zspinesvisible = false
    return ax
end

# ── Axis3 Resolution (Limits, Ticks, Protrusions) ────────────────────────────

struct ResolvedAxis3
    xmin::Float64
    xmax::Float64
    ymin::Float64
    ymax::Float64
    zmin::Float64
    zmax::Float64
    xticks::Vector{Float64}
    xticklabels::Vector{TickLabel}
    yticks::Vector{Float64}
    yticklabels::Vector{TickLabel}
    zticks::Vector{Float64}
    zticklabels::Vector{TickLabel}
    mi1::Bool
    mi2::Bool
    mi3::Bool
    prot::Protrusions
end

function _update_3d_extrema(
    xlo::Float64,
    xhi::Float64,
    ylo::Float64,
    yhi::Float64,
    zlo::Float64,
    zhi::Float64,
    xs::Vector{Float64},
    ys::Vector{Float64},
    zs::Vector{Float64},
)
    n = min(length(xs), min(length(ys), length(zs)))
    for i in 1:n
        x = xs[i]
        y = ys[i]
        z = zs[i]
        if isfinite(x)
            x < xlo && (xlo = x)
            x > xhi && (xhi = x)
        end
        if isfinite(y)
            y < ylo && (ylo = y)
            y > yhi && (yhi = y)
        end
        if isfinite(z)
            z < zlo && (zlo = z)
            z > zhi && (zhi = z)
        end
    end
    return xlo, xhi, ylo, yhi, zlo, zhi
end

_with_bounds(a, b, c, d, e, f, q::NTuple{6, Float64}) =
    (min(a, q[1]), max(b, q[2]), min(c, q[3]), max(d, q[4]), min(e, q[5]), max(f, q[6]))
function _plots_limits3(ax::Axis3)
    xlo = Inf
    xhi = -Inf
    ylo = Inf
    yhi = -Inf
    zlo = Inf
    zhi = -Inf
    for p in ax.arrows
        p.visible && _move_style(getfield(p, :buffer)).space == SPACE_DATA || continue
        xlo, xhi, ylo, yhi, zlo, zhi = _with_bounds(xlo, xhi, ylo, yhi, zlo, zhi, _in_place(getfield(p, :buffer)).bounds)
    end
    for whole in ax.meshes
        whole.visible && _move_style(whole).space == SPACE_DATA || continue
        m = _in_place(whole)
        if !isnan(m.bounds[1])
            xlo, xhi, ylo, yhi, zlo, zhi = _with_bounds(xlo, xhi, ylo, yhi, zlo, zhi, m.bounds)
            continue
        end
        xlo, xhi, ylo, yhi, zlo, zhi = _update_3d_extrema(xlo, xhi, ylo, yhi, zlo, zhi, m.px, m.py, m.pz)
    end
    for whole in ax.lines
        whole.visible && _move_style(whole).space == SPACE_DATA || continue
        p = _in_place(whole)
        xlo, xhi, ylo, yhi, zlo, zhi = _update_3d_extrema(xlo, xhi, ylo, yhi, zlo, zhi, p.px, p.py, p.pz)
    end
    for whole in ax.scatters
        whole.visible && _move_style(whole).space == SPACE_DATA || continue
        p = _in_place(whole)
        if p.data_space # Makie counts the box of the marker, flat in x and y
            l = data_limits(getfield(p, :plot))
            z = _extrema_finite(p.pz)
            isfinite(l[1] + l[2] + l[3] + l[4] + z[1] + z[2]) && (
                (xlo, xhi, ylo, yhi, zlo, zhi) = _with_bounds(xlo, xhi, ylo, yhi, zlo, zhi, (l..., z...))
            )
            continue
        end
        xlo, xhi, ylo, yhi, zlo, zhi = _update_3d_extrema(xlo, xhi, ylo, yhi, zlo, zhi, p.px, p.py, p.pz)
    end
    flat = getfield(ax, :flat)
    for (k, (kind, idx)) in enumerate(flat.plot_order)
        st = _plot_style(flat, kind, idx)
        st.visible && st.space == SPACE_DATA || continue
        l = kind <= PLOT_IMAGE ? _dl_primary(flat, kind, idx) : _dl_extended(flat, kind, idx)
        isfinite(l[1] + l[2] + l[3] + l[4]) || continue
        place = _in_place(getfield(ax, :places)[k], st)
        dz = isempty(place.z) ? (0.0, 0.0) : _extrema_finite(place.z)
        for a in (l[1], l[2]), b in (l[3], l[4])
            q = _on(place, a, b)
            xlo, xhi, ylo, yhi, zlo, zhi = _with_bounds(
                xlo, xhi, ylo, yhi, zlo, zhi, (q[1], q[1], q[2], q[2], q[3] + dz[1], q[3] + dz[2]),
            )
        end
    end
    return xlo, xhi, ylo, yhi, zlo, zhi
end

function _final_1d_3d(
    lo::Float64,
    hi::Float64,
    user_lo::Float64,
    user_hi::Float64,
    margin_lo::Float64,
    margin_hi::Float64 = NaN,
)::Tuple{Float64, Float64}
    mhi = isnan(margin_hi) ? margin_lo : margin_hi
    if !isfinite(lo) || !isfinite(hi)
        lo, hi = 0.0, 1.0
    elseif lo == hi
        lo -= 0.5
        hi += 0.5
    else
        span = hi - lo
        lo -= margin_lo * span
        hi += mhi * span
    end
    isnan(user_lo) || (lo = user_lo)
    isnan(user_hi) || (hi = user_hi)
    return lo, hi
end

function resolve_axis3(ax::Axis3)::ResolvedAxis3
    xlo, xhi, ylo, yhi, zlo, zhi = _plots_limits3(ax)
    xmin, xmax = _final_1d_3d(
        xlo,
        xhi,
        _from_shown(ax.xdim.unit, ax.xmin),
        _from_shown(ax.xdim.unit, ax.xmax),
        ax.xautolimitmargin[1],
        ax.xautolimitmargin[2],
    )
    ymin, ymax = _final_1d_3d(
        ylo,
        yhi,
        _from_shown(ax.ydim.unit, ax.ymin),
        _from_shown(ax.ydim.unit, ax.ymax),
        ax.yautolimitmargin[1],
        ax.yautolimitmargin[2],
    )
    zmin, zmax = _final_1d_3d(
        zlo,
        zhi,
        _from_shown(ax.zdim.unit, ax.zmin),
        _from_shown(ax.zdim.unit, ax.zmax),
        ax.zautolimitmargin[1],
        ax.zautolimitmargin[2],
    )

    xticks, xlabels = _axis_ticks(_dim_ticks(ax.xticks, ax.xdim), ax.xtickformat, IDENTITY_SCALE, xmin, xmax)
    yticks, ylabels = _axis_ticks(_dim_ticks(ax.yticks, ax.ydim), ax.ytickformat, IDENTITY_SCALE, ymin, ymax)
    zticks, zlabels = _axis_ticks(_dim_ticks(ax.zticks, ax.zdim), ax.ztickformat, IDENTITY_SCALE, zmin, zmax)

    # Exact Makie Axis3 view-dependent back-face booleans (axis3d.jl:53-55)
    twopi = 2.0 * pi
    az = mod(ax.azimuth, twopi)
    az1 = az == 0.0 ? twopi : az
    mi1 = !(0.5 * pi <= az1 < 1.5 * pi)
    mi2 = (0.0 <= az1 < Float64(pi))
    mi3 = ax.elevation > 0.0

    pl, pr, pb, pt = ax.protrusions
    prot = Protrusions(pl, pr, pt, pb)

    return ResolvedAxis3(
        xmin,
        xmax,
        ymin,
        ymax,
        zmin,
        zmax,
        xticks,
        xlabels,
        yticks,
        ylabels,
        zticks,
        zlabels,
        mi1,
        mi2,
        mi3,
        prot,
    )
end

function resolve_axes3(axes3::Vector{Axis3})::Vector{ResolvedAxis3}
    n = length(axes3)
    out = Vector{ResolvedAxis3}(undef, n)
    for i in 1:n
        out[i] = resolve_axis3(axes3[i])
    end
    return out
end
