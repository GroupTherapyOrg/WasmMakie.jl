# Axis resolution — limits/autolimits, scales, axis linking, tick generation
# (auto Wilkinson, LinearTicks, log/pseudolog ticks, explicit values/labels),
# and visibility-/rotation-aware protrusions.

const AXIS_TICKSIZE = 5.0
const AXIS_XTICKLABELPAD = 2.0
const AXIS_YTICKLABELPAD = 4.0
const AXIS_LABELPADDING = 3.0
const AXIS_SPINEWIDTH = 1.0
const AXIS_TITLEGAP = 4.0
const AXIS_MINORTICKSIZE = 3.0
const MINORGRID_COLOR = (0.0, 0.0, 0.0, 0.05000000074505806)
const TEXT_HEIGHT_RATIO = 1.165

"Fully resolved axis: final data limits, transformed limits, ticks, labels, and protrusions."
struct ResolvedAxis
    xmin::Float64
    xmax::Float64
    ymin::Float64
    ymax::Float64
    sxmin::Float64 # scaled (transformed) limits
    sxmax::Float64
    symin::Float64
    symax::Float64
    xticks::Vector{Float64} # data-space tick positions
    xticklabels::Vector{TickLabel}
    yticks::Vector{Float64}
    yticklabels::Vector{TickLabel}
    prot::Protrusions
end

function _dl_primary(ax::Axis, kind::Int64, idx::Int64)
    if kind == PLOT_LINES
        return data_limits(ax.lines[idx])
    elseif kind == PLOT_SCATTER
        return data_limits(ax.scatters[idx])
    elseif kind == PLOT_BARPLOT
        return data_limits(ax.bars[idx])
    elseif kind == PLOT_HEATMAP
        return data_limits(ax.heatmaps[idx])
    else
        return data_limits(ax.images[idx])
    end
end

function _dl_extended(ax::Axis, kind::Int64, idx::Int64)
    if kind == PLOT_HVLINES
        return data_limits(ax.hvlines[idx])
    elseif kind == PLOT_HVSPAN
        return data_limits(ax.hvspans[idx])
    elseif kind == PLOT_ABLINES
        return data_limits(ax.ablines[idx])
    elseif kind == PLOT_SEGMENTS
        return data_limits(ax.segments[idx])
    elseif kind == PLOT_FILLEDCURVE
        return data_limits(ax.filledcurves[idx])
    elseif kind == PLOT_BAND
        return data_limits(ax.bands[idx])
    elseif kind == PLOT_POLY
        return data_limits(ax.polys[idx])
    elseif kind == PLOT_MESH
        return data_limits(ax.meshes[idx])
    elseif kind == PLOT_TEXT
        return data_limits(ax.texts[idx])
    else
        return data_limits(ax.arrows[idx])
    end
end

function _plots_limits(ax::Axis)
    xlo = Inf
    xhi = -Inf
    ylo = Inf
    yhi = -Inf
    for (kind, idx) in ax.plot_order
        l = kind <= PLOT_IMAGE ? _dl_primary(ax, kind, idx) : _dl_extended(ax, kind, idx)
        l[1] < xlo && (xlo = l[1])
        l[2] > xhi && (xhi = l[2])
        l[3] < ylo && (ylo = l[3])
        l[4] > yhi && (yhi = l[4])
    end
    return xlo, xhi, ylo, yhi
end

# Positive-only data limits for log scales (scans raw coordinates so zeros/negatives
# don't poison log autolimits, matching Makie's log-scale autolimit behavior)
function _positive_extrema(v::Vector{Float64})::Tuple{Float64, Float64}
    lo = Inf
    hi = -Inf
    for x in v
        (isfinite(x) && x > 0.0) || continue
        x < lo && (lo = x)
        x > hi && (hi = x)
    end
    return (lo, hi)
end

function _plots_limits_scaled(ax::Axis)
    xlo, xhi, ylo, yhi = _plots_limits(ax)
    if (ax.xscale == SCALE_LOG10 || ax.xscale == SCALE_LOG2 || ax.xscale == SCALE_LOG) &&
            xlo <= 0.0
        pxlo = Inf
        pxhi = -Inf
        for p in ax.lines
            a, b = _positive_extrema(p.x)
            a < pxlo && (pxlo = a)
            b > pxhi && (pxhi = b)
        end
        for p in ax.scatters
            a, b = _positive_extrema(p.x)
            a < pxlo && (pxlo = a)
            b > pxhi && (pxhi = b)
        end
        for p in ax.bars
            a, b = _positive_extrema(p.x)
            a < pxlo && (pxlo = a)
            b > pxhi && (pxhi = b)
        end
        isfinite(pxlo) && (xlo = pxlo; xhi = pxhi)
    end
    if (ax.yscale == SCALE_LOG10 || ax.yscale == SCALE_LOG2 || ax.yscale == SCALE_LOG) &&
            ylo <= 0.0
        pylo = Inf
        pyhi = -Inf
        for p in ax.lines
            a, b = _positive_extrema(p.y)
            a < pylo && (pylo = a)
            b > pyhi && (pyhi = b)
        end
        for p in ax.scatters
            a, b = _positive_extrema(p.y)
            a < pylo && (pylo = a)
            b > pyhi && (pyhi = b)
        end
        for p in ax.bars
            a, b = _positive_extrema(p.y)
            a < pylo && (pylo = a)
            b > pyhi && (pyhi = b)
        end
        isfinite(pylo) && (ylo = pylo; yhi = pyhi)
    end
    return xlo, xhi, ylo, yhi
end

function _final_1d_scaled(
    lo::Float64,
    hi::Float64,
    user_lo::Float64,
    user_hi::Float64,
    margin_lo::Float64,
    margin_hi::Float64,
    scale::Int64,
)
    mhi = isnan(margin_hi) ? margin_lo : margin_hi
    if scale == SCALE_IDENTITY
        if !isfinite(lo) || !isfinite(hi) || lo == hi
            lo, hi = 0.0, 10.0
        else
            span = hi - lo
            lo -= margin_lo * span
            hi += mhi * span
        end
        isnan(user_lo) || (lo = user_lo)
        isnan(user_hi) || (hi = user_hi)
        return lo, hi, lo, hi
    end
    slo = isfinite(lo) ? _apply_scale(scale, lo) : NaN
    shi = isfinite(hi) ? _apply_scale(scale, hi) : NaN
    if !isfinite(slo) || !isfinite(shi) || slo == shi
        if scale == SCALE_LOG10
            slo, shi = 0.0, 1.0
        elseif scale == SCALE_LOG2
            slo, shi = 0.0, 4.0
        elseif scale == SCALE_LOG
            slo, shi = 0.0, 2.302585092994046
        else
            slo, shi = 0.0, 3.0
        end
    else
        span = shi - slo
        slo -= margin_lo * span
        shi += mhi * span
    end
    if !isnan(user_lo)
        uslo = _apply_scale(scale, user_lo)
        isfinite(uslo) && (slo = uslo)
    end
    if !isnan(user_hi)
        ushi = _apply_scale(scale, user_hi)
        isfinite(ushi) && (shi = ushi)
    end
    dlo = isnan(user_lo) ? _inv_scale(scale, slo) : user_lo
    dhi = isnan(user_hi) ? _inv_scale(scale, shi) : user_hi
    return dlo, dhi, slo, shi
end

_final_1d_scaled(
    lo::Float64,
    hi::Float64,
    user_lo::Float64,
    user_hi::Float64,
    margin::Float64,
    scale::Int64,
) = _final_1d_scaled(lo, hi, user_lo, user_hi, margin, NaN, scale)

"""
    final_limits(ax) -> (xmin, xmax, ymin, ymax)

Makie's autolimits: 5% margins around the plots' data union; (0, 10) when
empty/degenerate; user-set Axis limits override per side.
"""
function final_limits(ax::Axis)
    xlo, xhi, ylo, yhi = _plots_limits_scaled(ax)
    xmin, xmax, _, _ = _final_1d_scaled(
        xlo,
        xhi,
        ax.xmin,
        ax.xmax,
        ax.xautolimitmargin,
        ax.xautolimitmargin_hi,
        ax.xscale,
    )
    ymin, ymax, _, _ = _final_1d_scaled(
        ylo,
        yhi,
        ax.ymin,
        ax.ymax,
        ax.yautolimitmargin,
        ax.yautolimitmargin_hi,
        ax.yscale,
    )
    return xmin, xmax, ymin, ymax
end

function _label_advance_width(l::TickLabel, size::Float64)
    w = _string_advance_width(l.text, size)
    !isempty(l.sup) && (w += _string_advance_width(l.sup, 0.7 * size))
    return w
end

function _string_advance_width(s::String, size::Float64)
    t = TableExtents()
    w = 0.0
    for c in s
        w += glyph_extent!(
            t,
            nothing,
            Int64(codepoint(c)),
            Int64(0),
            Int64(400),
            Int64(0),
        ).hadvance
    end
    return w * size
end

function _max_label_width(labels::Vector{TickLabel}, size::Float64)
    w = 0.0
    for l in labels
        lw = _label_advance_width(l, size)
        lw > w && (w = lw)
    end
    return w
end

"Minor tick positions: `n` intervals between adjacent majors (Makie IntervalsBetween)."
function _minor_positions(majors::Vector{Float64}, n::Int64, scale::Int64 = SCALE_IDENTITY)
    out = Float64[]
    n >= 2 || return out
    if scale == SCALE_LOG10
        # Standard logarithmic minor ticks: 2..9 * 10^k between decade majors
        for i in 1:(length(majors) - 1)
            a = majors[i]
            b = majors[i + 1]
            if a > 0.0 && b > a
                ratio = b / a
                if ratio > 9.5 && ratio < 10.5
                    for k in 2:9
                        push!(out, a * Float64(k))
                    end
                    continue
                end
            end
            step = (b - a) / Float64(n)
            for k in 1:(n - 1)
                push!(out, a + step * Float64(k))
            end
        end
        return out
    end
    for i in 1:(length(majors) - 1)
        step = (majors[i + 1] - majors[i]) / Float64(n)
        for k in 1:(n - 1)
            push!(out, majors[i] + step * Float64(k))
        end
    end
    return out
end

function _log_ticks(dmin::Float64, dmax::Float64, scale::Int64)::Vector{Float64}
    out = Float64[]
    if scale == SCALE_LOG10
        e0 = Int64(ceil(log10(max(dmin, 1.0e-300))))
        e1 = Int64(floor(log10(max(dmax, 1.0e-300))))
        if e1 >= e0
            step = max(Int64(1), Int64(cld(e1 - e0 + 1, 6)))
            e = e0
            while e <= e1
                push!(out, 10.0^Float64(e))
                e += step
            end
        end
        if length(out) < 2
            return wilkinson_ticks_default(dmin, dmax)
        end
        return out
    elseif scale == SCALE_LOG2
        e0 = Int64(ceil(log2(max(dmin, 1.0e-300))))
        e1 = Int64(floor(log2(max(dmax, 1.0e-300))))
        if e1 >= e0
            step = max(Int64(1), Int64(cld(e1 - e0 + 1, 6)))
            e = e0
            while e <= e1
                push!(out, 2.0^Float64(e))
                e += step
            end
        end
        length(out) < 2 && return wilkinson_ticks_default(dmin, dmax)
        return out
    elseif scale == SCALE_LOG
        e0 = Int64(ceil(log(max(dmin, 1.0e-300))))
        e1 = Int64(floor(log(max(dmax, 1.0e-300))))
        if e1 >= e0
            step = max(Int64(1), Int64(cld(e1 - e0 + 1, 6)))
            e = e0
            while e <= e1
                push!(out, exp(Float64(e)))
                e += step
            end
        end
        length(out) < 2 && return wilkinson_ticks_default(dmin, dmax)
        return out
    elseif scale == SCALE_PSEUDOLOG10
        # Include 0 and ±10^k within [dmin, dmax]
        cands = Float64[
            -1.0e6,
            -1.0e5,
            -1.0e4,
            -1.0e3,
            -1.0e2,
            -10.0,
            -1.0,
            0.0,
            1.0,
            10.0,
            1.0e2,
            1.0e3,
            1.0e4,
            1.0e5,
            1.0e6,
        ]
        for c in cands
            if dmin <= c <= dmax
                push!(out, c)
            end
        end
        length(out) < 2 && return wilkinson_ticks_default(dmin, dmax)
        return out
    end
    return wilkinson_ticks_default(dmin, dmax)
end

function _resolve_1d_ticks(
    dmin::Float64,
    dmax::Float64,
    scale::Int64,
    mode::Int64,
    n_ideal::Int64,
    explicit_pos::Vector{Float64},
    explicit_labels::Vector{String},
)
    if mode == TICKS_VALUES_LABELS
        n = min(length(explicit_pos), length(explicit_labels))
        pos = Vector{Float64}(undef, n)
        labs = Vector{TickLabel}(undef, n)
        for i in 1:n
            pos[i] = explicit_pos[i]
            labs[i] = TickLabel(explicit_labels[i], "")
        end
        return pos, labs
    elseif mode == TICKS_VALUES
        return explicit_pos, format_ticks_auto(explicit_pos)
    elseif mode == TICKS_LINEAR
        pos = locateticks(dmin, dmax, n_ideal)
        return pos, format_ticks_auto(pos)
    elseif mode == TICKS_WILKINSON
        k = max(Int64(2), n_ideal)
        kmin = min(Int64(3), k)
        kmax = max(Int64(10), Int64(2) * k)
        pos = scale == SCALE_IDENTITY ?
            optimize_ticks(
                dmin,
                dmax;
                k_min = kmin,
                k_max = kmax,
                k_ideal = k,
                extend_ticks = false,
                strict_span = true,
            )[1] :
            scale == SCALE_SQRT ?
                optimize_ticks(
                    max(0.0, dmin),
                    max(0.0, dmax);
                    k_min = kmin,
                    k_max = kmax,
                    k_ideal = k,
                    extend_ticks = false,
                    strict_span = true,
                )[1] :
                _log_ticks(dmin, dmax, scale)
        return pos, format_ticks_auto(pos)
    else
        pos = scale == SCALE_IDENTITY ?
            wilkinson_ticks_default(dmin, dmax) :
            scale == SCALE_SQRT ?
                wilkinson_ticks_default(max(0.0, dmin), max(0.0, dmax)) :
                _log_ticks(dmin, dmax, scale)
        return pos, format_ticks_auto(pos)
    end
end

function _resolve_axis_with_limits(
    ax::Axis,
    xmin::Float64,
    xmax::Float64,
    sxmin::Float64,
    sxmax::Float64,
    ymin::Float64,
    ymax::Float64,
    symin::Float64,
    symax::Float64,
)::ResolvedAxis
    xticks, xlabels = _resolve_1d_ticks(
        xmin,
        xmax,
        ax.xscale,
        ax.xticks_mode,
        ax.xticks_n,
        ax.xticks_pos,
        ax.xticks_labels,
    )
    yticks, ylabels = _resolve_1d_ticks(
        ymin,
        ymax,
        ax.yscale,
        ax.yticks_mode,
        ax.yticks_n,
        ax.yticks_pos,
        ax.yticks_labels,
    )

    xtlsize = ax.xticklabelsize
    ytlsize = ax.yticklabelsize
    xlabel_h = TEXT_HEIGHT_RATIO * xtlsize
    ylabel_h = TEXT_HEIGHT_RATIO * ytlsize

    # Account for ticklabel rotation in protrusion heights/widths
    xrot = abs(ax.xticklabelrotation)
    x_box_h = xrot > 1.0e-6 ?
        abs(sin(xrot)) * _max_label_width(xlabels, xtlsize) + abs(cos(xrot)) * xlabel_h :
        xlabel_h

    bottom = ax.xticksvisible ? ax.xticksize : 0.0
    if ax.xticklabelsvisible
        bottom += x_box_h + AXIS_XTICKLABELPAD
    end
    if ax.xlabelvisible && !isempty(ax.xlabel)
        bottom += AXIS_LABELPADDING + TEXT_HEIGHT_RATIO * ax.xlabelsize
    end

    yrot = abs(ax.yticklabelrotation)
    y_max_w = _max_label_width(ylabels, ytlsize)
    y_box_w = yrot > 1.0e-6 ? abs(cos(yrot)) * y_max_w + abs(sin(yrot)) * ylabel_h : y_max_w

    left = ax.yticksvisible ? ax.yticksize : 0.0
    if ax.yticklabelsvisible
        left += y_box_w + AXIS_YTICKLABELPAD
    end
    if ax.ylabelvisible && !isempty(ax.ylabel)
        left += AXIS_LABELPADDING + TEXT_HEIGHT_RATIO * ax.ylabelsize
    end

    top = 0.0
    if ax.titlevisible && !isempty(ax.title)
        top += TEXT_HEIGHT_RATIO * ax.titlesize + ax.titlegap
    end
    if ax.subtitlevisible && !isempty(ax.subtitle)
        top += TEXT_HEIGHT_RATIO * ax.subtitlesize + ax.subtitlegap
    end

    return ResolvedAxis(
        xmin,
        xmax,
        ymin,
        ymax,
        sxmin,
        sxmax,
        symin,
        symax,
        xticks,
        xlabels,
        yticks,
        ylabels,
        Protrusions(left, 0.0, top, bottom),
    )
end

"""
    resolve_axis(ax) -> ResolvedAxis

Limits → ticks → labels → protrusions (visibility- and rotation-aware).
"""
function resolve_axis(ax::Axis)::ResolvedAxis
    xlo, xhi, ylo, yhi = _plots_limits_scaled(ax)
    xmin, xmax, sxmin, sxmax = _final_1d_scaled(
        xlo,
        xhi,
        ax.xmin,
        ax.xmax,
        ax.xautolimitmargin,
        ax.xautolimitmargin_hi,
        ax.xscale,
    )
    ymin, ymax, symin, symax = _final_1d_scaled(
        ylo,
        yhi,
        ax.ymin,
        ax.ymax,
        ax.yautolimitmargin,
        ax.yautolimitmargin_hi,
        ax.yscale,
    )
    return _resolve_axis_with_limits(ax, xmin, xmax, sxmin, sxmax, ymin, ymax, symin, symax)
end

"Resolve all axes in a list, harmonizing limits for any linked x/y groups."
function resolve_axes(axes::Vector{Axis})::Vector{ResolvedAxis}
    n = length(axes)
    xmins = Vector{Float64}(undef, n)
    xmaxs = Vector{Float64}(undef, n)
    sxmins = Vector{Float64}(undef, n)
    sxmaxs = Vector{Float64}(undef, n)
    ymins = Vector{Float64}(undef, n)
    ymaxs = Vector{Float64}(undef, n)
    symins = Vector{Float64}(undef, n)
    symaxs = Vector{Float64}(undef, n)
    for i in 1:n
        ax = axes[i]
        xlo, xhi, ylo, yhi = _plots_limits_scaled(ax)
        xmins[i], xmaxs[i], sxmins[i], sxmaxs[i] = _final_1d_scaled(
            xlo,
            xhi,
            ax.xmin,
            ax.xmax,
            ax.xautolimitmargin,
            ax.xautolimitmargin_hi,
            ax.xscale,
        )
        ymins[i], ymaxs[i], symins[i], symaxs[i] = _final_1d_scaled(
            ylo,
            yhi,
            ax.ymin,
            ax.ymax,
            ax.yautolimitmargin,
            ax.yautolimitmargin_hi,
            ax.yscale,
        )
    end
    # Harmonize linked X groups
    for i in 1:n
        gx = axes[i].link_x_group
        gx == 0 && continue
        lo = xmins[i]
        hi = xmaxs[i]
        slo = sxmins[i]
        shi = sxmaxs[i]
        for j in 1:n
            axes[j].link_x_group == gx || continue
            xmins[j] < lo && (lo = xmins[j])
            xmaxs[j] > hi && (hi = xmaxs[j])
            sxmins[j] < slo && (slo = sxmins[j])
            sxmaxs[j] > shi && (shi = sxmaxs[j])
        end
        for j in 1:n
            axes[j].link_x_group == gx || continue
            xmins[j] = lo
            xmaxs[j] = hi
            sxmins[j] = slo
            sxmaxs[j] = shi
        end
    end
    # Harmonize linked Y groups
    for i in 1:n
        gy = axes[i].link_y_group
        gy == 0 && continue
        lo = ymins[i]
        hi = ymaxs[i]
        slo = symins[i]
        shi = symaxs[i]
        for j in 1:n
            axes[j].link_y_group == gy || continue
            ymins[j] < lo && (lo = ymins[j])
            ymaxs[j] > hi && (hi = ymaxs[j])
            symins[j] < slo && (slo = symins[j])
            symaxs[j] > shi && (shi = symaxs[j])
        end
        for j in 1:n
            axes[j].link_y_group == gy || continue
            ymins[j] = lo
            ymaxs[j] = hi
            symins[j] = slo
            symaxs[j] = shi
        end
    end
    out = Vector{ResolvedAxis}(undef, n)
    for i in 1:n
        out[i] = _resolve_axis_with_limits(
            axes[i],
            xmins[i],
            xmaxs[i],
            sxmins[i],
            sxmaxs[i],
            ymins[i],
            ymaxs[i],
            symins[i],
            symaxs[i],
        )
    end
    return out
end
