# Axis3 constructors, limits/visibility helpers, Colorbar overloads, and
# resolution — full Makie v0.24 API parity (types.jl + axis3d.jl).
# (`mutable struct Axis3` and `PLOT3D_*` are defined in `core/scene3d.jl`.)

function _parse_limits3_kw(lims)::NTuple{6, Float64}
    lims === nothing && return (NaN, NaN, NaN, NaN, NaN, NaN)
    if lims isa Tuple && length(lims) == 6
        return (
            _lim_f64(lims[1]),
            _lim_f64(lims[2]),
            _lim_f64(lims[3]),
            _lim_f64(lims[4]),
            _lim_f64(lims[5]),
            _lim_f64(lims[6]),
        )
    elseif lims isa Tuple && length(lims) == 3
        x, y, z = lims
        (x === nothing || (x isa Tuple && length(x) == 2)) ||
            error("WasmMakie: unsupported x limits tuple in Axis3 limits = $lims")
        (y === nothing || (y isa Tuple && length(y) == 2)) ||
            error("WasmMakie: unsupported y limits tuple in Axis3 limits = $lims")
        (z === nothing || (z isa Tuple && length(z) == 2)) ||
            error("WasmMakie: unsupported z limits tuple in Axis3 limits = $lims")
        x1, x2 = x === nothing ? (NaN, NaN) : (_lim_f64(x[1]), _lim_f64(x[2]))
        y1, y2 = y === nothing ? (NaN, NaN) : (_lim_f64(y[1]), _lim_f64(y[2]))
        z1, z2 = z === nothing ? (NaN, NaN) : (_lim_f64(z[1]), _lim_f64(z[2]))
        return (x1, x2, y1, y2, z1, z2)
    end
    error("WasmMakie: unsupported Axis3 limits specification: $lims")
end

function _parse_aspect3(spec)::Tuple{Int64, Vec3d}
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
    error("WasmMakie: unsupported Axis3 aspect specification: $spec")
end

function _parse_viewmode(vm::Symbol)::Int64
    vm === :fitzoom && return VIEWMODE_FITZOOM
    vm === :fit && return VIEWMODE_FIT
    vm === :stretch && return VIEWMODE_STRETCH
    vm === :free && return VIEWMODE_FREE
    error(
        "WasmMakie: unsupported Axis3 viewmode :$vm (supported: :fitzoom, :fit, :stretch, :free)",
    )
end

# Makie Axis3 protrusions: single number or (left, right, bottom, top)
function _parse_protrusions3(p)::NTuple{4, Float64}
    if p isa Real
        v = Float64(p)
        return (v, v, v, v)
    elseif p isa Tuple && length(p) == 4
        return (Float64(p[1]), Float64(p[2]), Float64(p[3]), Float64(p[4]))
    end
    error("WasmMakie: unsupported Axis3 protrusions specification: $p")
end

function _build_axis3(
    th::Theme;
    title::AbstractString = "",
    xlabel::AbstractString = "x",
    ylabel::AbstractString = "y",
    zlabel::AbstractString = "z",
    titlevisible::Bool = true,
    xlabelvisible::Bool = true,
    ylabelvisible::Bool = true,
    zlabelvisible::Bool = true,
    titlesize::Real = th.fontsize,
    xlabelsize::Real = th.fontsize,
    ylabelsize::Real = th.fontsize,
    zlabelsize::Real = th.fontsize,
    titlegap::Real = 4.0,
    titlealign::Symbol = :center,
    xlabeloffset::Real = 40.0,
    ylabeloffset::Real = 40.0,
    zlabeloffset::Real = 50.0,
    azimuth::Real = 1.275 * pi,
    elevation::Real = pi / 8,
    perspectiveness::Real = 0.0,
    near::Real = 1.0e-3,
    zoom_mult::Real = 1.0,
    aspect = (1.0, 1.0, 2.0 / 3.0),
    viewmode::Symbol = :fitzoom,
    protrusions = 30.0,
    limits = nothing,
    xautolimitmargin = 0.05,
    yautolimitmargin = 0.05,
    zautolimitmargin = 0.05,
    xreversed::Bool = false,
    yreversed::Bool = false,
    zreversed::Bool = false,
    xspinesvisible::Bool = true,
    yspinesvisible::Bool = true,
    zspinesvisible::Bool = true,
    front_spines::Bool = false,
    xgridvisible::Bool = true,
    ygridvisible::Bool = true,
    zgridvisible::Bool = true,
    xypanelvisible::Bool = true,
    yzpanelvisible::Bool = true,
    xzpanelvisible::Bool = true,
    xticksvisible::Bool = true,
    yticksvisible::Bool = true,
    zticksvisible::Bool = true,
    xticklabelsvisible::Bool = true,
    yticklabelsvisible::Bool = true,
    zticklabelsvisible::Bool = true,
    xticks = nothing,
    yticks = nothing,
    zticks = nothing,
    backgroundcolor = :transparent,
    textcolor = th.textcolor,
    titlecolor = nothing,
    xlabelcolor = nothing,
    ylabelcolor = nothing,
    zlabelcolor = nothing,
    xticklabelsize::Real = th.fontsize,
    yticklabelsize::Real = th.fontsize,
    zticklabelsize::Real = th.fontsize,
    xticklabelcolor = nothing,
    yticklabelcolor = nothing,
    zticklabelcolor = nothing,
    xticklabelpad::Real = 5.0,
    yticklabelpad::Real = 5.0,
    zticklabelpad::Real = 10.0,
    xtickcolor = th.xtickcolor,
    ytickcolor = th.ytickcolor,
    ztickcolor = th.xtickcolor,
    xticksize::Real = 6.0,
    yticksize::Real = 6.0,
    zticksize::Real = 6.0,
    xtickwidth::Real = 1.0,
    ytickwidth::Real = 1.0,
    ztickwidth::Real = 1.0,
    xgridcolor = th.xgridcolor,
    ygridcolor = th.ygridcolor,
    zgridcolor = th.xgridcolor,
    xgridwidth::Real = 1.0,
    ygridwidth::Real = 1.0,
    zgridwidth::Real = 1.0,
    xypanelcolor = :transparent,
    yzpanelcolor = :transparent,
    xzpanelcolor = :transparent,
    xspinewidth::Real = 1.0,
    yspinewidth::Real = 1.0,
    zspinewidth::Real = 1.0,
    spinecolor = th.spinecolor,
    xspinecolor_1 = nothing,
    xspinecolor_2 = nothing,
    xspinecolor_3 = nothing,
    xspinecolor_4 = nothing,
    yspinecolor_1 = nothing,
    yspinecolor_2 = nothing,
    yspinecolor_3 = nothing,
    yspinecolor_4 = nothing,
    zspinecolor_1 = nothing,
    zspinecolor_2 = nothing,
    zspinecolor_3 = nothing,
    zspinecolor_4 = nothing,
)
    x1, x2, y1, y2, z1, z2 = _parse_limits3_kw(limits)
    amode, axyz = _parse_aspect3(aspect)
    vm = _parse_viewmode(viewmode)
    pl, pr, pb, pt = _parse_protrusions3(protrusions)
    xtm, xtn, xtp, xtl = _parse_ticks(xticks)
    ytm, ytn, ytp, ytl = _parse_ticks(yticks)
    ztm, ztn, ztp, ztl = _parse_ticks(zticks)
    xmg_lo, xmg_hi = _parse_margin_pair(xautolimitmargin)
    ymg_lo, ymg_hi = _parse_margin_pair(yautolimitmargin)
    zmg_lo, zmg_hi = _parse_margin_pair(zautolimitmargin)
    tc = _color(textcolor)
    spc = _color(spinecolor)
    return Axis3(
        Int64(1),
        Int64(1),
        Int64(1),
        Int64(1),
        String(title),
        String(xlabel),
        String(ylabel),
        String(zlabel),
        titlevisible,
        xlabelvisible,
        ylabelvisible,
        zlabelvisible,
        Float64(titlesize),
        Float64(xlabelsize),
        Float64(ylabelsize),
        Float64(zlabelsize),
        Float64(titlegap),
        _titlealign_code(titlealign),
        Float64(xlabeloffset),
        Float64(ylabeloffset),
        Float64(zlabeloffset),
        Float64(azimuth),
        Float64(elevation),
        Float64(perspectiveness),
        Float64(near),
        Float64(zoom_mult),
        amode,
        axyz,
        vm,
        pl,
        pr,
        pb,
        pt,
        x1,
        x2,
        y1,
        y2,
        z1,
        z2,
        xmg_lo,
        xmg_hi,
        ymg_lo,
        ymg_hi,
        zmg_lo,
        zmg_hi,
        xreversed,
        yreversed,
        zreversed,
        xspinesvisible,
        yspinesvisible,
        zspinesvisible,
        front_spines,
        xgridvisible,
        ygridvisible,
        zgridvisible,
        xypanelvisible,
        yzpanelvisible,
        xzpanelvisible,
        xticksvisible,
        yticksvisible,
        zticksvisible,
        xticklabelsvisible,
        yticklabelsvisible,
        zticklabelsvisible,
        xtm,
        xtn,
        xtp,
        xtl,
        ytm,
        ytn,
        ytp,
        ytl,
        ztm,
        ztn,
        ztp,
        ztl,
        _color(backgroundcolor),
        titlecolor === nothing ? tc : _color(titlecolor),
        xlabelcolor === nothing ? tc : _color(xlabelcolor),
        ylabelcolor === nothing ? tc : _color(ylabelcolor),
        zlabelcolor === nothing ? tc : _color(zlabelcolor),
        th.font_family,
        Float64(xticklabelsize),
        Float64(yticklabelsize),
        Float64(zticklabelsize),
        xticklabelcolor === nothing ? tc : _color(xticklabelcolor),
        yticklabelcolor === nothing ? tc : _color(yticklabelcolor),
        zticklabelcolor === nothing ? tc : _color(zticklabelcolor),
        Float64(xticklabelpad),
        Float64(yticklabelpad),
        Float64(zticklabelpad),
        _color(xtickcolor),
        _color(ytickcolor),
        _color(ztickcolor),
        Float64(xticksize),
        Float64(yticksize),
        Float64(zticksize),
        Float64(xtickwidth),
        Float64(ytickwidth),
        Float64(ztickwidth),
        _color(xgridcolor),
        _color(ygridcolor),
        _color(zgridcolor),
        Float64(xgridwidth),
        Float64(ygridwidth),
        Float64(zgridwidth),
        _color(xypanelcolor),
        _color(yzpanelcolor),
        _color(xzpanelcolor),
        Float64(xspinewidth),
        Float64(yspinewidth),
        Float64(zspinewidth),
        xspinecolor_1 === nothing ? spc : _color(xspinecolor_1),
        xspinecolor_2 === nothing ? spc : _color(xspinecolor_2),
        xspinecolor_3 === nothing ? spc : _color(xspinecolor_3),
        xspinecolor_4 === nothing ? spc : _color(xspinecolor_4),
        yspinecolor_1 === nothing ? spc : _color(yspinecolor_1),
        yspinecolor_2 === nothing ? spc : _color(yspinecolor_2),
        yspinecolor_3 === nothing ? spc : _color(yspinecolor_3),
        yspinecolor_4 === nothing ? spc : _color(yspinecolor_4),
        zspinecolor_1 === nothing ? spc : _color(zspinecolor_1),
        zspinecolor_2 === nothing ? spc : _color(zspinecolor_2),
        zspinecolor_3 === nothing ? spc : _color(zspinecolor_3),
        zspinecolor_4 === nothing ? spc : _color(zspinecolor_4),
        MeshBuffer3D[],
        LineBuffer3D[],
        ScatterBuffer3D[],
        Tuple{Int64, Int64}[],
        Int64(0),
    )
end

Axis3(; kwargs...) = _build_axis3(current_theme(); kwargs...)

function _attach_axis3!(gp::GridPosition, ax::Axis3)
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
    ax.xmin = lo === nothing ? NaN : Float64(lo)
    ax.xmax = hi === nothing ? NaN : Float64(hi)
    return ax
end
xlims!(ax::Axis3, t::Tuple{Any, Any}) = xlims!(ax, t[1], t[2])

function ylims!(ax::Axis3, lo::Union{Nothing, Real}, hi::Union{Nothing, Real})
    ax.ymin = lo === nothing ? NaN : Float64(lo)
    ax.ymax = hi === nothing ? NaN : Float64(hi)
    return ax
end
ylims!(ax::Axis3, t::Tuple{Any, Any}) = ylims!(ax, t[1], t[2])

function zlims!(ax::Axis3, lo::Union{Nothing, Real}, hi::Union{Nothing, Real})
    ax.zmin = lo === nothing ? NaN : Float64(lo)
    ax.zmax = hi === nothing ? NaN : Float64(hi)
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

function hidedecorations!(
    ax::Axis3;
    label::Bool = true,
    ticklabels::Bool = true,
    ticks::Bool = true,
    grid::Bool = true,
)
    if label
        ax.xlabelvisible = false
        ax.ylabelvisible = false
        ax.zlabelvisible = false
    end
    if ticklabels
        ax.xticklabelsvisible = false
        ax.yticklabelsvisible = false
        ax.zticklabelsvisible = false
    end
    if ticks
        ax.xticksvisible = false
        ax.yticksvisible = false
        ax.zticksvisible = false
    end
    if grid
        ax.xgridvisible = false
        ax.ygridvisible = false
        ax.zgridvisible = false
    end
    return ax
end

function hidespines!(ax::Axis3)
    ax.xspinesvisible = false
    ax.yspinesvisible = false
    ax.zspinesvisible = false
    return ax
end

# ── Colorbar Overloads for 3D Plots ──────────────────────────────────────────

function Colorbar(gp::GridPosition, m::MeshBuffer3D; colormap = nothing, kwargs...)
    lo = isnan(m.colorrange_min) ? 0.0 : m.colorrange_min
    hi = isnan(m.colorrange_max) ? 1.0 : m.colorrange_max
    cm = colormap === nothing ? m.colormap : to_colormap_spec(colormap)
    return _build_colorbar(gp, lo, hi, cm; kwargs...)
end

function Colorbar(gp::GridPosition, ln::LineBuffer3D; colormap = nothing, kwargs...)
    lo = isnan(ln.colorrange_min) ? 0.0 : ln.colorrange_min
    hi = isnan(ln.colorrange_max) ? 1.0 : ln.colorrange_max
    cm = colormap === nothing ? ln.colormap : to_colormap_spec(colormap)
    return _build_colorbar(gp, lo, hi, cm; kwargs...)
end

function Colorbar(gp::GridPosition, sc::ScatterBuffer3D; colormap = nothing, kwargs...)
    lo = isnan(sc.colorrange_min) ? 0.0 : sc.colorrange_min
    hi = isnan(sc.colorrange_max) ? 1.0 : sc.colorrange_max
    cm = colormap === nothing ? sc.colormap : to_colormap_spec(colormap)
    return _build_colorbar(gp, lo, hi, cm; kwargs...)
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

function _plots_limits3(ax::Axis3)
    xlo = Inf
    xhi = -Inf
    ylo = Inf
    yhi = -Inf
    zlo = Inf
    zhi = -Inf
    for m in ax.meshes
        xlo, xhi, ylo, yhi, zlo, zhi = _update_3d_extrema(
            xlo,
            xhi,
            ylo,
            yhi,
            zlo,
            zhi,
            m.px,
            m.py,
            m.pz,
        )
    end
    for ln in ax.lines
        xlo, xhi, ylo, yhi, zlo, zhi = _update_3d_extrema(
            xlo,
            xhi,
            ylo,
            yhi,
            zlo,
            zhi,
            ln.px,
            ln.py,
            ln.pz,
        )
    end
    for sc in ax.scatters
        xlo, xhi, ylo, yhi, zlo, zhi = _update_3d_extrema(
            xlo,
            xhi,
            ylo,
            yhi,
            zlo,
            zhi,
            sc.px,
            sc.py,
            sc.pz,
        )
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
        ax.xmin,
        ax.xmax,
        ax.xautolimitmargin,
        ax.xautolimitmargin_hi,
    )
    ymin, ymax = _final_1d_3d(
        ylo,
        yhi,
        ax.ymin,
        ax.ymax,
        ax.yautolimitmargin,
        ax.yautolimitmargin_hi,
    )
    zmin, zmax = _final_1d_3d(
        zlo,
        zhi,
        ax.zmin,
        ax.zmax,
        ax.zautolimitmargin,
        ax.zautolimitmargin_hi,
    )

    xticks, xlabels = _resolve_1d_ticks(
        xmin,
        xmax,
        SCALE_IDENTITY,
        ax.xticks_mode,
        ax.xticks_n,
        ax.xticks_pos,
        ax.xticks_labels,
    )
    yticks, ylabels = _resolve_1d_ticks(
        ymin,
        ymax,
        SCALE_IDENTITY,
        ax.yticks_mode,
        ax.yticks_n,
        ax.yticks_pos,
        ax.yticks_labels,
    )
    zticks, zlabels = _resolve_1d_ticks(
        zmin,
        zmax,
        SCALE_IDENTITY,
        ax.zticks_mode,
        ax.zticks_n,
        ax.zticks_pos,
        ax.zticks_labels,
    )

    # Exact Makie Axis3 view-dependent back-face booleans (axis3d.jl:53-55)
    twopi = 2.0 * pi
    az = mod(ax.azimuth, twopi)
    az1 = az == 0.0 ? twopi : az
    mi1 = !(0.5 * pi <= az1 < 1.5 * pi)
    mi2 = (0.0 <= az1 < Float64(pi))
    mi3 = ax.elevation > 0.0

    # GridLayout Protrusions: (l, r, t, b); include title height in top protrusion
    title_extra = (ax.titlevisible && !isempty(ax.title)) ?
        (TEXT_HEIGHT_RATIO * ax.titlesize + ax.titlegap) :
        0.0
    prot = Protrusions(ax.prot_l, ax.prot_r, max(ax.prot_t, title_extra), ax.prot_b)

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
