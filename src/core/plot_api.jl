# The plotting API — Makie's mutating plot functions (`lines!`, `scatter!`,
# `barplot!`, `heatmap!`, `image!`, `contour!`, `contourf!`, `hist!`,
# `density!`, `boxplot!`, `violin!`, `errorbars!`, `rangebars!`, `arrows!`,
# `arrows2d!`, `text!`, `bracket!`, `spy!`, `ecdfplot!`, `series!`, etc.)
# over concrete typed structs with 100% WasmTarget v0.6 trim-verifiability.

function _tightlimits!(ax::Axis)
    ax.xautolimitmargin = 0.0
    ax.xautolimitmargin_hi = NaN
    ax.yautolimitmargin = 0.0
    ax.yautolimitmargin_hi = NaN
    return nothing
end

_limit_value(x::Real) = Float64(x)
_limit_value(::Nothing) = NaN

function xlims!(
    ax::Axis,
    low::Union{Nothing, Real} = nothing,
    high::Union{Nothing, Real} = nothing,
)
    ax.xmin = _limit_value(low)
    ax.xmax = _limit_value(high)
    return nothing
end
xlims!(ax::Axis, lims::Tuple{Union{Nothing, Real}, Union{Nothing, Real}}) = xlims!(
    ax,
    lims[1],
    lims[2],
)

function ylims!(
    ax::Axis,
    low::Union{Nothing, Real} = nothing,
    high::Union{Nothing, Real} = nothing,
)
    ax.ymin = _limit_value(low)
    ax.ymax = _limit_value(high)
    return nothing
end
ylims!(ax::Axis, lims::Tuple{Union{Nothing, Real}, Union{Nothing, Real}}) = ylims!(
    ax,
    lims[1],
    lims[2],
)

function limits!(
    ax::Axis,
    xlims::Tuple{Union{Nothing, Real}, Union{Nothing, Real}},
    ylims::Tuple{Union{Nothing, Real}, Union{Nothing, Real}},
)
    WasmMakie.xlims!(ax, xlims)
    WasmMakie.ylims!(ax, ylims)
    return nothing
end
function limits!(
    ax::Axis,
    x1::Union{Nothing, Real},
    x2::Union{Nothing, Real},
    y1::Union{Nothing, Real},
    y2::Union{Nothing, Real},
)
    WasmMakie.xlims!(ax, x1, x2)
    WasmMakie.ylims!(ax, y1, y2)
    return nothing
end

function autolimits!(ax::Axis)
    ax.xmin = NaN
    ax.xmax = NaN
    ax.ymin = NaN
    ax.ymax = NaN
    return nothing
end

_next_cycle_color(ax::Axis) = cycle_color(length(ax.plot_order) + 1)

function _push_plot!(ax::Axis, kind::Int64, idx::Int64)
    push!(ax.plot_order, (kind, idx))
    return nothing
end

function _extrema_finite(v::Vector{Float64})
    lo = Inf
    hi = -Inf
    for x in v
        isfinite(x) || continue
        x < lo && (lo = x)
        x > hi && (hi = x)
    end
    return lo, hi
end

function _max_int(v::AbstractVector{<:Integer})::Int64
    m = typemin(Int64)
    for x in v
        ix = Int64(x)
        ix > m && (m = ix)
    end
    return m
end

# Resolve scalar or per-element colors (including numeric vectors mapped through colormap + colorrange)
function _resolve_colors(
    ax::Axis,
    color,
    alpha::Real,
    cmap::ColormapSpec,
    crange::Tuple{Real, Real};
    default_alpha::Float64 = 1.0,
)
    a = Float64(alpha)
    cmin = Float64(crange[1])
    cmax = Float64(crange[2])
    if color === nothing
        cc = _next_cycle_color(ax)
        return (
            (cc[1], cc[2], cc[3], cc[4] * default_alpha * a),
            NTuple{4, Float64}[],
            cmin,
            cmax,
        )
    elseif color isa AbstractVector{<:Real}
        vals = _f64vec(color)
        lo_hi = _extrema_finite(vals)
        lo = isnan(cmin) ? (isfinite(lo_hi[1]) ? lo_hi[1] : 0.0) : cmin
        hi = isnan(cmax) ? (isfinite(lo_hi[2]) ? lo_hi[2] : 1.0) : cmax
        n = length(vals)
        cols = Vector{NTuple{4, Float64}}(undef, n)
        for i in 1:n
            c = sample_colormap(cmap, vals[i], lo, hi)
            cols[i] = (c[1], c[2], c[3], c[4] * a)
        end
        first_c = n > 0 ? cols[1] : (0.0, 0.0, 0.0, a)
        return (first_c, cols, lo, hi)
    elseif color isa AbstractVector
        n = length(color)
        cols = Vector{NTuple{4, Float64}}(undef, n)
        for i in 1:n
            c = _color(color[i])
            cols[i] = (c[1], c[2], c[3], c[4] * a)
        end
        first_c = n > 0 ? cols[1] : (0.0, 0.0, 0.0, a)
        return (first_c, cols, cmin, cmax)
    else
        c = _color(color)
        return ((c[1], c[2], c[3], c[4] * a), NTuple{4, Float64}[], cmin, cmax)
    end
end

# ── lines! ───────────────────────────────────────────────────────────────────
function lines!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    color = nothing,
    linewidth::Real = THEME_LINEWIDTH,
    linestyle = :solid,
    alpha::Real = 1.0,
    colormap = :viridis,
    colorrange::Tuple{Real, Real} = (NaN, NaN),
    label::AbstractString = "",
)
    cm = to_colormap_spec(colormap)
    c, cols, lo, hi = _resolve_colors(ax, color, alpha, cm, colorrange)
    ls, dp = _parse_linestyle(linestyle)
    push!(
        ax.lines,
        LinesPlot(
            _f64vec(x),
            _f64vec(y),
            c,
            cols,
            Float64(linewidth),
            ls,
            dp,
            cm,
            lo,
            hi,
            String(label),
        ),
    )
    _push_plot!(ax, PLOT_LINES, Int64(length(ax.lines)))
    return ax.lines[end]
end

lines!(ax::Axis, x::AbstractVector{<:Real}, f::Function; kwargs...) = lines!(
    ax,
    x,
    Float64[Float64(f(v)) for v in x];
    kwargs...,
)

function lines!(ax::Axis, y::AbstractVector{<:Real}; kwargs...)
    n = length(y)
    xs = Vector{Float64}(undef, n)
    for i in 1:n
        xs[i] = Float64(i)
    end
    return lines!(ax, xs, y; kwargs...)
end

# ── scatter! ─────────────────────────────────────────────────────────────────
function scatter!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    color = nothing,
    markersize = THEME_MARKERSIZE,
    marker = :circle,
    rotation::Real = 0.0,
    strokecolor = :black,
    strokewidth::Real = 0.0,
    alpha::Real = 1.0,
    colormap = :viridis,
    colorrange::Tuple{Real, Real} = (NaN, NaN),
    label::AbstractString = "",
)
    cm = to_colormap_spec(colormap)
    c, cols, lo, hi = _resolve_colors(ax, color, alpha, cm, colorrange)
    ms, mss = markersize isa AbstractVector{<:Real} ?
        (
            length(markersize) > 0 ? Float64(markersize[1]) : THEME_MARKERSIZE,
            _f64vec(markersize),
        ) :
        (Float64(markersize), Float64[])
    mk, mc = _marker_spec(marker)
    push!(
        ax.scatters,
        ScatterPlot(
            _f64vec(x),
            _f64vec(y),
            c,
            cols,
            ms,
            mss,
            mk,
            mc,
            Float64(rotation),
            _color(strokecolor),
            Float64(strokewidth),
            cm,
            lo,
            hi,
            String(label),
        ),
    )
    _push_plot!(ax, PLOT_SCATTER, Int64(length(ax.scatters)))
    return ax.scatters[end]
end

scatter!(ax::Axis, x::Real, y::Real; kwargs...) = scatter!(
    ax,
    Float64[Float64(x)],
    Float64[Float64(y)];
    kwargs...,
)

function scatter!(ax::Axis, y::AbstractVector{<:Real}; kwargs...)
    n = length(y)
    xs = Vector{Float64}(undef, n)
    for i in 1:n
        xs[i] = Float64(i)
    end
    return scatter!(ax, xs, y; kwargs...)
end

# ── barplot! ─────────────────────────────────────────────────────────────────
function _min_unique_step(xs::Vector{Float64})
    uniq = Float64[]
    for v in xs
        found = false
        for u in uniq
            v == u && (found = true; break)
        end
        found || push!(uniq, v)
    end
    sort!(uniq)
    length(uniq) > 1 || return 1.0
    step = Inf
    for i in 2:length(uniq)
        d = uniq[i] - uniq[i - 1]
        d > 0.0 && d < step && (step = d)
    end
    return isfinite(step) ? step : 1.0
end

function barplot!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    color = nothing,
    gap::Real = 0.2,
    width::Union{Nothing, Real} = nothing,
    strokecolor = :black,
    strokewidth::Real = 0.0,
    alpha::Real = 1.0,
    colormap = :viridis,
    colorrange::Tuple{Real, Real} = (NaN, NaN),
    label::AbstractString = "",
    direction::Symbol = :y,
    fillto::Union{Real, AbstractVector{<:Real}} = Float64[],
    dodge::AbstractVector{<:Integer} = Int64[],
    n_dodge::Integer = 0,
    dodge_gap::Real = 0.03,
    stack::AbstractVector{<:Integer} = Int64[],
)
    xs = _f64vec(x)
    ys = _f64vec(y)
    cm = to_colormap_spec(colormap)
    c, cols, _, _ = _resolve_colors(ax, color, alpha, cm, colorrange)
    step = _min_unique_step(xs)
    base_w = width === nothing ? (1.0 - Float64(gap)) * step : Float64(width)
    barw = base_w
    if !isempty(dodge)
        nd = n_dodge > 0 ? Int64(n_dodge) : _max_int(dodge)
        dg = Float64(dodge_gap)
        dw = (1.0 - (Float64(nd) - 1.0) * dg) / Float64(nd)
        for i in eachindex(xs)
            sh = (dw - 1.0) / 2.0 + (Float64(dodge[i]) - 1.0) * (dw + dg)
            xs[i] += base_w * sh
        end
        barw = base_w * dw
    end
    ft = if fillto isa Real
        fill(Float64(fillto), length(ys))
    else
        _f64vec(fillto)
    end
    if !isempty(stack)
        ft = zeros(Float64, length(ys))
        newy = Vector{Float64}(undef, length(ys))
        done = falses(length(ys))
        for i in eachindex(ys)
            done[i] && continue
            idxs = Int64[]
            for j in eachindex(ys)
                if !done[j] && xs[j] == xs[i] && (ys[j] >= 0.0) == (ys[i] >= 0.0)
                    push!(idxs, j)
                end
            end
            for a in eachindex(idxs)
                for b in (a + 1):length(idxs)
                    if stack[idxs[b]] < stack[idxs[a]]
                        idxs[a], idxs[b] = idxs[b], idxs[a]
                    end
                end
            end
            acc = 0.0
            for j in idxs
                ft[j] = acc
                acc += ys[j]
                newy[j] = acc
                done[j] = true
            end
        end
        ys = newy
    end
    horiz = direction === :x
    push!(
        ax.bars,
        BarPlotData(
            xs,
            ys,
            c,
            Float64(gap),
            _color(strokecolor),
            Float64(strokewidth),
            String(label),
            barw,
            ft,
            cols,
            horiz,
        ),
    )
    _push_plot!(ax, PLOT_BARPLOT, Int64(length(ax.bars)))
    return ax.bars[end]
end

function barplot!(ax::Axis, y::AbstractVector{<:Real}; kwargs...)
    n = length(y)
    xs = Vector{Float64}(undef, n)
    for i in 1:n
        xs[i] = Float64(i)
    end
    return barplot!(ax, xs, y; kwargs...)
end

# ── waterfall! / crossbar! / series! ─────────────────────────────────────────
function waterfall!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    color = nothing,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    xs = _f64vec(x)
    ys = _f64vec(y)
    c = color === nothing ?
        _apply_alpha(_next_cycle_color(ax), alpha) :
        _apply_alpha(_color(color), alpha)
    fillto = Vector{Float64}(undef, length(ys))
    tos = Vector{Float64}(undef, length(ys))
    acc = 0.0
    for i in eachindex(ys)
        fillto[i] = acc
        acc += ys[i]
        tos[i] = acc
    end
    step = _min_unique_step(xs)
    push!(
        ax.bars,
        BarPlotData(
            xs,
            tos,
            c,
            0.2,
            (0.0, 0.0, 0.0, 1.0),
            0.0,
            String(label),
            0.8 * step,
            fillto,
            NTuple{4, Float64}[],
            false,
        ),
    )
    _push_plot!(ax, PLOT_BARPLOT, Int64(length(ax.bars)))
    return ax.bars[end]
end

function crossbar!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real},
    ymin::AbstractVector{<:Real},
    ymax::AbstractVector{<:Real};
    color = nothing,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    xs = _f64vec(x)
    c = if color === nothing
        cc = _next_cycle_color(ax)
        (cc[1], cc[2], cc[3], 0.8 * Float64(alpha))
    else
        _apply_alpha(_color(color), alpha)
    end
    step = _min_unique_step(xs)
    halfw = 0.4 * step
    mid_x = Float64[]
    mid_y = Float64[]
    for i in eachindex(xs)
        g = xs[i]
        _push_poly!(
            ax,
            Float64[g - halfw, g + halfw, g + halfw, g - halfw],
            Float64[Float64(ymin[i]), Float64(ymin[i]), Float64(ymax[i]), Float64(ymax[i])],
            c,
            (0.0, 0.0, 0.0, 1.0),
            1.0,
            i == 1 ? String(label) : "",
        )
        push!(mid_x, g - halfw)
        push!(mid_y, Float64(y[i]))
        push!(mid_x, g + halfw)
        push!(mid_y, Float64(y[i]))
    end
    linesegments!(ax, mid_x, mid_y; color = (0.0, 0.0, 0.0, 1.0))
    return ax.polys[end]
end

function series!(
    ax::Axis,
    x::AbstractVector{<:Real},
    curves::AbstractMatrix{<:Real};
    linewidth::Real = THEME_LINEWIDTH,
    linestyle = :solid,
    solid_color = nothing,
    color = nothing,
    labels::AbstractVector{<:AbstractString} = String[],
    alpha::Real = 1.0,
)
    ns, np = size(curves)
    xv = _f64vec(x)
    for si in 1:ns
        ys = Vector{Float64}(undef, np)
        for j in 1:np
            ys[j] = Float64(curves[si, j])
        end
        c = solid_color !== nothing ?
            solid_color :
            (color isa AbstractVector ? color[mod1(si, length(color))] : color)
        lab = si <= length(labels) ? labels[si] : ""
        lines!(ax, xv, ys; color = c, linewidth, linestyle, alpha, label = lab)
    end
    return ax.lines[end]
end

function series!(ax::Axis, curves::AbstractMatrix{<:Real}; kwargs...)
    np = size(curves, 2)
    xs = Vector{Float64}(undef, np)
    for j in 1:np
        xs[j] = Float64(j)
    end
    return series!(ax, xs, curves; kwargs...)
end

function series!(
    ax::Axis,
    flat::AbstractVector{<:Real},
    nseries::Int64,
    npoints::Int64;
    linewidth::Real = THEME_LINEWIDTH,
    linestyle = :solid,
    alpha::Real = 1.0,
)
    xs = Vector{Float64}(undef, npoints)
    for j in 1:npoints
        xs[j] = Float64(j)
    end
    for si in 1:nseries
        ys = Vector{Float64}(undef, npoints)
        for j in 1:npoints
            ys[j] = Float64(flat[si + (j - 1) * nseries])
        end
        lines!(ax, xs, ys; linewidth, linestyle, alpha)
    end
    return ax.lines[end]
end

# ── heatmap! ─────────────────────────────────────────────────────────────────
function heatmap!(
    ax::Axis,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    values::AbstractMatrix{<:Real};
    colormap = :viridis,
    colorrange::Tuple{Real, Real} = (NaN, NaN),
)
    nx, ny = size(values)
    exs = _f64vec(xs)
    eys = _f64vec(ys)
    length(exs) == nx && (exs = _centers_to_edges(exs))
    length(eys) == ny && (eys = _centers_to_edges(eys))
    length(exs) == nx + 1 ||
        error("heatmap: xs must have length $(nx) (centers) or $(nx + 1) (edges)")
    length(eys) == ny + 1 ||
        error("heatmap: ys must have length $(ny) (centers) or $(ny + 1) (edges)")
    vals = Vector{Float64}(undef, nx * ny)
    for j in 1:ny, i in 1:nx
        vals[i + (j - 1) * nx] = Float64(values[i, j])
    end
    push!(
        ax.heatmaps,
        HeatmapPlot(
            exs,
            eys,
            vals,
            Int64(nx),
            Int64(ny),
            Float64(colorrange[1]),
            Float64(colorrange[2]),
            to_colormap_spec(colormap),
        ),
    )
    _tightlimits!(ax)
    _push_plot!(ax, PLOT_HEATMAP, Int64(length(ax.heatmaps)))
    return ax.heatmaps[end]
end

heatmap!(ax::Axis, values::AbstractMatrix{<:Real}; kwargs...) = heatmap!(
    ax,
    1:size(values, 1),
    1:size(values, 2),
    values;
    kwargs...,
)

function heatmap!(
    ax::Axis,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    values::AbstractVector{<:Real},
    nx::Int64,
    ny::Int64;
    colormap = :viridis,
    colorrange::Tuple{Real, Real} = (NaN, NaN),
)
    length(values) == nx * ny || error("heatmap: flat values must have length nx*ny")
    exs = _f64vec(xs)
    eys = _f64vec(ys)
    length(exs) == nx && (exs = _centers_to_edges(exs))
    length(eys) == ny && (eys = _centers_to_edges(eys))
    length(exs) == nx + 1 ||
        error("heatmap: xs must have length $(nx) (centers) or $(nx + 1) (edges)")
    length(eys) == ny + 1 ||
        error("heatmap: ys must have length $(ny) (centers) or $(ny + 1) (edges)")
    vals = Vector{Float64}(undef, nx * ny)
    for k in 1:(nx * ny)
        vals[k] = Float64(values[k])
    end
    push!(
        ax.heatmaps,
        HeatmapPlot(
            exs,
            eys,
            vals,
            nx,
            ny,
            Float64(colorrange[1]),
            Float64(colorrange[2]),
            to_colormap_spec(colormap),
        ),
    )
    _tightlimits!(ax)
    _push_plot!(ax, PLOT_HEATMAP, Int64(length(ax.heatmaps)))
    return ax.heatmaps[end]
end

function _centers_to_edges(cs::Vector{Float64})
    n = length(cs)
    n == 1 && return Float64[cs[1] - 0.5, cs[1] + 0.5]
    edges = Vector{Float64}(undef, n + 1)
    for i in 2:n
        edges[i] = 0.5 * (cs[i - 1] + cs[i])
    end
    edges[1] = cs[1] - 0.5 * (cs[2] - cs[1])
    edges[n + 1] = cs[n] + 0.5 * (cs[n] - cs[n - 1])
    return edges
end

# ── image! ───────────────────────────────────────────────────────────────────
function image!(
    ax::Axis,
    xspan::Tuple{Real, Real},
    yspan::Tuple{Real, Real},
    pixels::AbstractMatrix{NTuple{4, Float64}};
    interpolate::Bool = true,
)
    ni, nj = size(pixels)
    flat = Vector{NTuple{4, Float64}}(undef, ni * nj)
    for j in 1:nj, i in 1:ni
        flat[i + (j - 1) * ni] = pixels[i, j]
    end
    push!(
        ax.images,
        ImagePlot(
            Float64(xspan[1]),
            Float64(xspan[2]),
            Float64(yspan[1]),
            Float64(yspan[2]),
            flat,
            Int64(ni),
            Int64(nj),
            interpolate,
        ),
    )
    _tightlimits!(ax)
    _push_plot!(ax, PLOT_IMAGE, Int64(length(ax.images)))
    return ax.images[end]
end

image!(ax::Axis, pixels::AbstractMatrix{NTuple{4, Float64}}; kwargs...) = image!(
    ax,
    (0.0, Float64(size(pixels, 1))),
    (0.0, Float64(size(pixels, 2))),
    pixels;
    kwargs...,
)

function image!(
    ax::Axis,
    xspan::Tuple{Real, Real},
    yspan::Tuple{Real, Real},
    pixels::AbstractVector{NTuple{4, Float64}},
    ni::Int64,
    nj::Int64;
    interpolate::Bool = true,
)
    length(pixels) == ni * nj || error("image: flat pixels must have length ni*nj")
    flat = Vector{NTuple{4, Float64}}(undef, ni * nj)
    for k in 1:(ni * nj)
        flat[k] = pixels[k]
    end
    push!(
        ax.images,
        ImagePlot(
            Float64(xspan[1]),
            Float64(xspan[2]),
            Float64(yspan[1]),
            Float64(yspan[2]),
            flat,
            ni,
            nj,
            interpolate,
        ),
    )
    _tightlimits!(ax)
    _push_plot!(ax, PLOT_IMAGE, Int64(length(ax.images)))
    return ax.images[end]
end

# ── hlines! / vlines! / hspan! / vspan! / ablines! / linesegments! ───────────
function hlines!(
    ax::Axis,
    ys::AbstractVector{<:Real};
    color = nothing,
    linewidth::Real = THEME_LINEWIDTH,
    linestyle = :solid,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    c = color === nothing ?
        _apply_alpha(_next_cycle_color(ax), alpha) :
        _apply_alpha(_color(color), alpha)
    ls, dp = _parse_linestyle(linestyle)
    push!(
        ax.hvlines,
        HVLines(true, _f64vec(ys), c, Float64(linewidth), ls, dp, String(label)),
    )
    _push_plot!(ax, PLOT_HVLINES, Int64(length(ax.hvlines)))
    return ax.hvlines[end]
end
hlines!(ax::Axis, y::Real; kwargs...) = hlines!(ax, Float64[Float64(y)]; kwargs...)

function vlines!(
    ax::Axis,
    xs::AbstractVector{<:Real};
    color = nothing,
    linewidth::Real = THEME_LINEWIDTH,
    linestyle = :solid,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    c = color === nothing ?
        _apply_alpha(_next_cycle_color(ax), alpha) :
        _apply_alpha(_color(color), alpha)
    ls, dp = _parse_linestyle(linestyle)
    push!(
        ax.hvlines,
        HVLines(false, _f64vec(xs), c, Float64(linewidth), ls, dp, String(label)),
    )
    _push_plot!(ax, PLOT_HVLINES, Int64(length(ax.hvlines)))
    return ax.hvlines[end]
end
vlines!(ax::Axis, x::Real; kwargs...) = vlines!(ax, Float64[Float64(x)]; kwargs...)

function hspan!(
    ax::Axis,
    los::AbstractVector{<:Real},
    his::AbstractVector{<:Real};
    color = nothing,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    c = color === nothing ?
        _apply_alpha(_next_cycle_color(ax), alpha) :
        _apply_alpha(_color(color), alpha)
    push!(ax.hvspans, HVSpan(true, _f64vec(los), _f64vec(his), c, String(label)))
    _push_plot!(ax, PLOT_HVSPAN, Int64(length(ax.hvspans)))
    return ax.hvspans[end]
end
hspan!(ax::Axis, lo::Real, hi::Real; kwargs...) = hspan!(
    ax,
    Float64[Float64(lo)],
    Float64[Float64(hi)];
    kwargs...,
)

function vspan!(
    ax::Axis,
    los::AbstractVector{<:Real},
    his::AbstractVector{<:Real};
    color = nothing,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    c = color === nothing ?
        _apply_alpha(_next_cycle_color(ax), alpha) :
        _apply_alpha(_color(color), alpha)
    push!(ax.hvspans, HVSpan(false, _f64vec(los), _f64vec(his), c, String(label)))
    _push_plot!(ax, PLOT_HVSPAN, Int64(length(ax.hvspans)))
    return ax.hvspans[end]
end
vspan!(ax::Axis, lo::Real, hi::Real; kwargs...) = vspan!(
    ax,
    Float64[Float64(lo)],
    Float64[Float64(hi)];
    kwargs...,
)

function ablines!(
    ax::Axis,
    intercepts::AbstractVector{<:Real},
    slopes::AbstractVector{<:Real};
    color = nothing,
    linewidth::Real = THEME_LINEWIDTH,
    linestyle = :solid,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    c = color === nothing ?
        _apply_alpha(_next_cycle_color(ax), alpha) :
        _apply_alpha(_color(color), alpha)
    ls, dp = _parse_linestyle(linestyle)
    push!(
        ax.ablines,
        ABLines(
            _f64vec(intercepts),
            _f64vec(slopes),
            c,
            Float64(linewidth),
            ls,
            dp,
            String(label),
        ),
    )
    _push_plot!(ax, PLOT_ABLINES, Int64(length(ax.ablines)))
    return ax.ablines[end]
end
ablines!(ax::Axis, a::Real, b::Real; kwargs...) = ablines!(
    ax,
    Float64[Float64(a)],
    Float64[Float64(b)];
    kwargs...,
)

function linesegments!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    color = nothing,
    linewidth::Real = THEME_LINEWIDTH,
    linestyle = :solid,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    c = color === nothing ?
        _apply_alpha(_next_cycle_color(ax), alpha) :
        _apply_alpha(_color(color), alpha)
    ls, dp = _parse_linestyle(linestyle)
    push!(
        ax.segments,
        SegmentsPlot(_f64vec(x), _f64vec(y), c, Float64(linewidth), ls, dp, String(label)),
    )
    _push_plot!(ax, PLOT_SEGMENTS, Int64(length(ax.segments)))
    return ax.segments[end]
end

# ── scatterlines! ────────────────────────────────────────────────────────────
function scatterlines!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    color = nothing,
    linewidth::Real = THEME_LINEWIDTH,
    linestyle = :solid,
    markersize = THEME_MARKERSIZE,
    marker = :circle,
    strokecolor = :black,
    strokewidth::Real = 0.0,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    c = color === nothing ?
        _apply_alpha(_next_cycle_color(ax), alpha) :
        _apply_alpha(_color(color), alpha)
    l = lines!(ax, x, y; color = c, linewidth, linestyle, label)
    scatter!(ax, x, y; color = c, markersize, marker, strokecolor, strokewidth)
    return l
end

# ── stairs! ──────────────────────────────────────────────────────────────────
function stairs!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    step::Symbol = :pre,
    color = nothing,
    linewidth::Real = THEME_LINEWIDTH,
    linestyle = :solid,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    xs = _f64vec(x)
    ys = _f64vec(y)
    n = length(xs)
    sx = Float64[]
    sy = Float64[]
    if n > 0
        push!(sx, xs[1])
        push!(sy, ys[1])
        if step === :pre
            for i in 1:(n - 1)
                push!(sx, xs[i])
                push!(sy, ys[i + 1])
                push!(sx, xs[i + 1])
                push!(sy, ys[i + 1])
            end
        elseif step === :post
            for i in 1:(n - 1)
                push!(sx, xs[i + 1])
                push!(sy, ys[i])
                push!(sx, xs[i + 1])
                push!(sy, ys[i + 1])
            end
        else
            # :center
            for i in 1:(n - 1)
                halfx = 0.5 * (xs[i] + xs[i + 1])
                push!(sx, halfx)
                push!(sy, ys[i])
                push!(sx, halfx)
                push!(sy, ys[i + 1])
            end
            push!(sx, xs[n])
            push!(sy, ys[n])
        end
    end
    return lines!(ax, sx, sy; color, linewidth, linestyle, alpha, label)
end

# ── hist! ────────────────────────────────────────────────────────────────────
function hist!(
    ax::Axis,
    values::AbstractVector{<:Real};
    bins::Union{Integer, AbstractVector{<:Real}} = 15,
    normalization::Symbol = :none,
    direction::Symbol = :y,
    color = nothing,
    strokecolor = :black,
    strokewidth::Real = 0.0,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    vals = _f64vec(values)
    c = if color === nothing
        cc = _next_cycle_color(ax)
        (cc[1], cc[2], cc[3], 0.8 * Float64(alpha))
    else
        _apply_alpha(_color(color), alpha)
    end
    edges = Float64[]
    if bins isa AbstractVector{<:Real}
        edges = _f64vec(bins)
    else
        lo, hi = _extrema_finite(vals)
        if !isfinite(lo) || !isfinite(hi)
            lo = 0.0
            hi = 1.0
        elseif lo == hi
            lo -= 0.5
            hi += 0.5
        else
            hi = nextfloat(hi)
        end
        nb_i = Int64(bins)
        edges = Vector{Float64}(undef, nb_i + 1)
        for k in 1:(nb_i + 1)
            edges[k] = lo + (hi - lo) * Float64(k - 1) / Float64(nb_i)
        end
    end
    nb = length(edges) - 1
    counts = zeros(Float64, nb)
    total = 0.0
    for v in vals
        isfinite(v) || continue
        k = 1
        while k < nb && v >= edges[k + 1]
            k += 1
        end
        if edges[k] <= v < edges[k + 1]
            counts[k] += 1.0
            total += 1.0
        end
    end
    binw = nb > 0 ? (edges[2] - edges[1]) : 1.0
    if normalization === :pdf
        denom = total > 0.0 ? total : 1.0
        for k in 1:nb
            w = edges[k + 1] - edges[k]
            counts[k] /= (denom * (w > 0.0 ? w : 1.0))
        end
    elseif normalization === :density
        for k in 1:nb
            w = edges[k + 1] - edges[k]
            counts[k] /= (w > 0.0 ? w : 1.0)
        end
    elseif normalization === :probability
        denom = total > 0.0 ? total : 1.0
        for k in 1:nb
            counts[k] /= denom
        end
    end
    centers = Vector{Float64}(undef, nb)
    for k in 1:nb
        centers[k] = 0.5 * (edges[k] + edges[k + 1])
    end
    push!(
        ax.bars,
        BarPlotData(
            centers,
            counts,
            c,
            0.0,
            _color(strokecolor),
            Float64(strokewidth),
            String(label),
            binw,
            Float64[],
            NTuple{4, Float64}[],
            direction === :x,
        ),
    )
    _push_plot!(ax, PLOT_BARPLOT, Int64(length(ax.bars)))
    return ax.bars[end]
end

# ── errorbars! & rangebars! ──────────────────────────────────────────────────
function _push_bars_segments!(
    ax::Axis,
    pos::Vector{Float64},
    lo::Vector{Float64},
    hi::Vector{Float64},
    horizontal::Bool,
    whisker::Float64,
    color,
    linewidth::Real,
    alpha::Real,
    label::AbstractString,
)
    sx = Float64[]
    sy = Float64[]
    hw = 0.5 * whisker
    for i in eachindex(pos)
        if horizontal
            push!(sx, lo[i])
            push!(sy, pos[i])
            push!(sx, hi[i])
            push!(sy, pos[i])
            if hw > 0.0
                push!(sx, lo[i])
                push!(sy, pos[i] - hw)
                push!(sx, lo[i])
                push!(sy, pos[i] + hw)
                push!(sx, hi[i])
                push!(sy, pos[i] - hw)
                push!(sx, hi[i])
                push!(sy, pos[i] + hw)
            end
        else
            push!(sx, pos[i])
            push!(sy, lo[i])
            push!(sx, pos[i])
            push!(sy, hi[i])
            if hw > 0.0
                push!(sx, pos[i] - hw)
                push!(sy, lo[i])
                push!(sx, pos[i] + hw)
                push!(sy, lo[i])
                push!(sx, pos[i] - hw)
                push!(sy, hi[i])
                push!(sx, pos[i] + hw)
                push!(sy, hi[i])
            end
        end
    end
    return linesegments!(ax, sx, sy; color, linewidth, alpha, label)
end

function errorbars!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real},
    err::AbstractVector{<:Real};
    direction::Symbol = :y,
    whiskerwidth::Real = 0.0,
    color = nothing,
    linewidth::Real = THEME_LINEWIDTH,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    xs = _f64vec(x)
    ys = _f64vec(y)
    es = _f64vec(err)
    n = length(xs)
    horiz = direction === :x
    pos = horiz ? ys : xs
    mid = horiz ? xs : ys
    lo = Vector{Float64}(undef, n)
    hi = Vector{Float64}(undef, n)
    for i in 1:n
        lo[i] = mid[i] - es[i]
        hi[i] = mid[i] + es[i]
    end
    # Convert pixel-like whiskerwidth to a modest data-space cap width
    wdata = Float64(whiskerwidth) > 0.0 ?
        Float64(whiskerwidth) * 0.02 * _min_unique_step(pos) :
        0.0
    return _push_bars_segments!(
        ax,
        pos,
        lo,
        hi,
        horiz,
        wdata,
        color,
        linewidth,
        alpha,
        label,
    )
end

function errorbars!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real},
    low::AbstractVector{<:Real},
    high::AbstractVector{<:Real};
    direction::Symbol = :y,
    whiskerwidth::Real = 0.0,
    color = nothing,
    linewidth::Real = THEME_LINEWIDTH,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    xs = _f64vec(x)
    ys = _f64vec(y)
    ls = _f64vec(low)
    hs = _f64vec(high)
    n = length(xs)
    horiz = direction === :x
    pos = horiz ? ys : xs
    mid = horiz ? xs : ys
    lo = Vector{Float64}(undef, n)
    hi = Vector{Float64}(undef, n)
    for i in 1:n
        lo[i] = mid[i] - ls[i]
        hi[i] = mid[i] + hs[i]
    end
    wdata = Float64(whiskerwidth) > 0.0 ?
        Float64(whiskerwidth) * 0.02 * _min_unique_step(pos) :
        0.0
    return _push_bars_segments!(
        ax,
        pos,
        lo,
        hi,
        horiz,
        wdata,
        color,
        linewidth,
        alpha,
        label,
    )
end

function rangebars!(
    ax::Axis,
    val::AbstractVector{<:Real},
    lo::AbstractVector{<:Real},
    hi::AbstractVector{<:Real};
    direction::Symbol = :y,
    whiskerwidth::Real = 0.0,
    color = nothing,
    linewidth::Real = THEME_LINEWIDTH,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    vs = _f64vec(val)
    ls = _f64vec(lo)
    hs = _f64vec(hi)
    horiz = direction === :x
    wdata = Float64(whiskerwidth) > 0.0 ?
        Float64(whiskerwidth) * 0.02 * _min_unique_step(vs) :
        0.0
    return _push_bars_segments!(
        ax,
        vs,
        ls,
        hs,
        horiz,
        wdata,
        color,
        linewidth,
        alpha,
        label,
    )
end

# ── stem! ────────────────────────────────────────────────────────────────────
function stem!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    offset::Real = 0,
    color = nothing,
    trunkcolor = :black,
    linewidth::Real = THEME_LINEWIDTH,
    markersize::Real = THEME_MARKERSIZE,
    marker = :circle,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    xs = _f64vec(x)
    ys = _f64vec(y)
    c = color === nothing ?
        _apply_alpha(_next_cycle_color(ax), alpha) :
        _apply_alpha(_color(color), alpha)
    off = Float64(offset)
    xlo, xhi = _extrema_finite(xs)
    if isfinite(xlo) && isfinite(xhi)
        lines!(ax, Float64[xlo, xhi], Float64[off, off]; color = trunkcolor, linewidth)
    end
    sx = Float64[]
    sy = Float64[]
    for i in eachindex(xs)
        push!(sx, xs[i])
        push!(sy, off)
        push!(sx, xs[i])
        push!(sy, ys[i])
    end
    linesegments!(ax, sx, sy; color = c, linewidth, label)
    scatter!(ax, xs, ys; color = c, markersize, marker)
    return ax.segments[end]
end

# ── density! ─────────────────────────────────────────────────────────────────
function density!(
    ax::Axis,
    values::AbstractVector{<:Real};
    npoints::Integer = 200,
    color = nothing,
    strokecolor = :black,
    strokewidth::Real = 0.0,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    vals = _f64vec(values)
    c = color === nothing ?
        _apply_alpha(_next_cycle_color(ax), alpha) :
        _apply_alpha(_color(color), alpha)
    n = length(vals)
    bw = _silverman_bandwidth(vals)
    vlo, vhi = _extrema_finite(vals)
    lo = vlo - 4.0 * bw
    hi = vhi + 4.0 * bw
    np = Int64(npoints)
    gx = Vector{Float64}(undef, np)
    gy = Vector{Float64}(undef, np)
    stepw = (hi - lo) / Float64(np - 1)
    inv2bw2 = 1.0 / (2.0 * bw * bw)
    norm = 1.0 / (Float64(n) * bw * sqrt(2.0 * pi))
    for k in 1:np
        gx[k] = lo + Float64(k - 1) * stepw
        acc = 0.0
        for v in vals
            d = gx[k] - v
            acc += exp(-d * d * inv2bw2)
        end
        gy[k] = acc * norm
    end
    push!(
        ax.filledcurves,
        FilledCurve(
            gx,
            gy,
            0.0,
            c,
            _color(strokecolor),
            Float64(strokewidth),
            String(label),
        ),
    )
    _push_plot!(ax, PLOT_FILLEDCURVE, Int64(length(ax.filledcurves)))
    return ax.filledcurves[end]
end

function _silverman_bandwidth(vals::Vector{Float64})
    n = length(vals)
    n <= 1 && return 0.9
    m = 0.0
    for v in vals
        m += v
    end
    m /= Float64(n)
    ss = 0.0
    for v in vals
        ss += (v - m) * (v - m)
    end
    sd = sqrt(ss / Float64(n - 1))
    q25 = _quantile7(vals, 0.25)
    q75 = _quantile7(vals, 0.75)
    width = min(sd, (q75 - q25) / 1.34)
    width == 0.0 && (width = sd == 0.0 ? 1.0 : sd)
    return 0.9 * width * Float64(n)^(-0.2)
end

function _quantile7(vals::Vector{Float64}, p::Float64)
    n = length(vals)
    sorted = Vector{Float64}(undef, n)
    for i in 1:n
        sorted[i] = vals[i]
    end
    sort!(sorted)
    h = (Float64(n) - 1.0) * p + 1.0
    fl = floor(h)
    i = Int64(fl)
    i >= n && return sorted[n]
    return sorted[i] + (h - fl) * (sorted[i + 1] - sorted[i])
end

# ── band! ────────────────────────────────────────────────────────────────────
function band!(
    ax::Axis,
    x::AbstractVector{<:Real},
    ylow::AbstractVector{<:Real},
    yhigh::AbstractVector{<:Real};
    color = nothing,
    alpha::Real = 1.0,
    strokecolor = :transparent,
    strokewidth::Real = 0.0,
    label::AbstractString = "",
)
    c = if color === nothing
        cc = _next_cycle_color(ax)
        (cc[1], cc[2], cc[3], 0.8 * Float64(alpha))
    else
        _apply_alpha(_color(color), alpha)
    end
    push!(
        ax.bands,
        BandPlot(
            _f64vec(x),
            _f64vec(ylow),
            _f64vec(yhigh),
            c,
            _color(strokecolor),
            Float64(strokewidth),
            String(label),
        ),
    )
    _push_plot!(ax, PLOT_BAND, Int64(length(ax.bands)))
    return ax.bands[end]
end

# ── poly! / pie! ─────────────────────────────────────────────────────────────
function _push_poly!(
    ax::Axis,
    xs::Vector{Float64},
    ys::Vector{Float64},
    color::NTuple{4, Float64},
    strokecolor::NTuple{4, Float64},
    strokewidth::Float64,
    label::String,
)
    push!(ax.polys, PolyPlot(Int64[1], xs, ys, color, strokecolor, strokewidth, label))
    _push_plot!(ax, PLOT_POLY, Int64(length(ax.polys)))
    return ax.polys[end]
end

function poly!(
    ax::Axis,
    points::AbstractVector{<:Tuple{<:Real, <:Real}};
    color = nothing,
    strokecolor = :black,
    strokewidth::Real = 1.0,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    xs = Float64[]
    ys = Float64[]
    for p in points
        push!(xs, Float64(p[1]))
        push!(ys, Float64(p[2]))
    end
    c = color === nothing ?
        _apply_alpha(_next_cycle_color(ax), alpha) :
        _apply_alpha(_color(color), alpha)
    return _push_poly!(
        ax,
        xs,
        ys,
        c,
        _color(strokecolor),
        Float64(strokewidth),
        String(label),
    )
end

function poly!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    color = nothing,
    strokecolor = :black,
    strokewidth::Real = 1.0,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    c = color === nothing ?
        _apply_alpha(_next_cycle_color(ax), alpha) :
        _apply_alpha(_color(color), alpha)
    return _push_poly!(
        ax,
        _f64vec(x),
        _f64vec(y),
        c,
        _color(strokecolor),
        Float64(strokewidth),
        String(label),
    )
end

function poly!(
    ax::Axis,
    r::Rect2;
    color = nothing,
    strokecolor = :black,
    strokewidth::Real = 1.0,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    xs = Float64[r.x, r.x + r.w, r.x + r.w, r.x]
    ys = Float64[r.y, r.y, r.y + r.h, r.y + r.h]
    return poly!(ax, xs, ys; color, strokecolor, strokewidth, alpha, label)
end

function pie!(
    ax::Axis,
    values::AbstractVector{<:Real};
    colors = nothing,
    radius::Real = 1.0,
    strokecolor = :black,
    strokewidth::Real = 1.0,
    vertex_per_deg::Real = 1.0,
    alpha::Real = 1.0,
)
    vals = _f64vec(values)
    total = 0.0
    for v in vals
        total += v
    end
    r = Float64(radius)
    sc = _color(strokecolor)
    a0 = 0.0
    for (i, v) in enumerate(vals)
        frac = total == 0.0 ? 0.0 : v / total
        a1 = a0 + frac * 2.0 * pi
        nseg = max(Int64(2), Int64(ceil((a1 - a0) * 180.0 / pi * Float64(vertex_per_deg))))
        xs = Float64[0.0]
        ys = Float64[0.0]
        for k in 0:nseg
            ang = a0 + (a1 - a0) * Float64(k) / Float64(nseg)
            push!(xs, r * cos(ang))
            push!(ys, r * sin(ang))
        end
        c = colors === nothing ?
            _apply_alpha(cycle_color(i), alpha) :
            _apply_alpha(_color(colors[i]), alpha)
        _push_poly!(ax, xs, ys, c, sc, Float64(strokewidth), "")
        a0 = a1
    end
    return ax.polys[end]
end

# ── boxplot! & violin! ───────────────────────────────────────────────────────
function boxplot!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    color = nothing,
    range::Real = 1.5,
    width::Union{Nothing, Real} = nothing,
    orientation::Symbol = :vertical,
    show_outliers::Bool = true,
    show_median::Bool = true,
    strokecolor = :black,
    strokewidth::Real = 1.0,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    xs = _f64vec(x)
    ys = _f64vec(y)
    c = if color === nothing
        cc = _next_cycle_color(ax)
        (cc[1], cc[2], cc[3], 0.8 * Float64(alpha))
    else
        _apply_alpha(_color(color), alpha)
    end
    groups = Float64[]
    for v in xs
        found = false
        for g in groups
            v == g && (found = true; break)
        end
        found || push!(groups, v)
    end
    sort!(groups)
    step = _min_unique_step(groups)
    boxw = width === nothing ? 0.8 * step : Float64(width)
    horiz = orientation === :horizontal
    sc = _color(strokecolor)
    whisk_x = Float64[]
    whisk_y = Float64[]
    out_x = Float64[]
    out_y = Float64[]
    first_g = true
    for g in groups
        gy = Float64[]
        for i in eachindex(xs)
            xs[i] == g && push!(gy, ys[i])
        end
        isempty(gy) && continue
        q1 = _quantile7(gy, 0.25)
        q2 = _quantile7(gy, 0.5)
        q3 = _quantile7(gy, 0.75)
        iqr = q3 - q1
        fence_lo = q1 - Float64(range) * iqr
        fence_hi = q3 + Float64(range) * iqr
        wlo = Inf
        whi = -Inf
        for v in gy
            if fence_lo <= v <= fence_hi
                v < wlo && (wlo = v)
                v > whi && (whi = v)
            elseif show_outliers
                if horiz
                    push!(out_x, v)
                    push!(out_y, g)
                else
                    push!(out_x, g)
                    push!(out_y, v)
                end
            end
        end
        lab = first_g ? String(label) : ""
        first_g = false
        if horiz
            _push_poly!(
                ax,
                Float64[q1, q3, q3, q1],
                Float64[g - 0.5 * boxw, g - 0.5 * boxw, g + 0.5 * boxw, g + 0.5 * boxw],
                c,
                sc,
                Float64(strokewidth),
                lab,
            )
            if show_median
                push!(whisk_x, q2)
                push!(whisk_y, g - 0.5 * boxw)
                push!(whisk_x, q2)
                push!(whisk_y, g + 0.5 * boxw)
            end
            push!(whisk_x, q3)
            push!(whisk_y, g)
            push!(whisk_x, whi)
            push!(whisk_y, g)
            push!(whisk_x, q1)
            push!(whisk_y, g)
            push!(whisk_x, wlo)
            push!(whisk_y, g)
        else
            _push_poly!(
                ax,
                Float64[g - 0.5 * boxw, g + 0.5 * boxw, g + 0.5 * boxw, g - 0.5 * boxw],
                Float64[q1, q1, q3, q3],
                c,
                sc,
                Float64(strokewidth),
                lab,
            )
            if show_median
                push!(whisk_x, g - 0.5 * boxw)
                push!(whisk_y, q2)
                push!(whisk_x, g + 0.5 * boxw)
                push!(whisk_y, q2)
            end
            push!(whisk_x, g)
            push!(whisk_y, q3)
            push!(whisk_x, g)
            push!(whisk_y, whi)
            push!(whisk_x, g)
            push!(whisk_y, q1)
            push!(whisk_x, g)
            push!(whisk_y, wlo)
        end
    end
    isempty(whisk_x) || linesegments!(ax, whisk_x, whisk_y; color = sc)
    show_outliers &&
        !isempty(out_x) &&
        scatter!(ax, out_x, out_y; color = sc, markersize = 6.0)
    return ax.polys[end]
end

function violin!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    color = nothing,
    npoints::Integer = 200,
    width::Union{Nothing, Real} = nothing,
    orientation::Symbol = :vertical,
    strokecolor = :black,
    strokewidth::Real = 1.0,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    xs = _f64vec(x)
    ys = _f64vec(y)
    c = if color === nothing
        cc = _next_cycle_color(ax)
        (cc[1], cc[2], cc[3], 0.8 * Float64(alpha))
    else
        _apply_alpha(_color(color), alpha)
    end
    groups = Float64[]
    for v in xs
        found = false
        for g in groups
            v == g && (found = true; break)
        end
        found || push!(groups, v)
    end
    sort!(groups)
    step = _min_unique_step(groups)
    halfw = width === nothing ? 0.4 * step : 0.5 * Float64(width)
    horiz = orientation === :horizontal
    sc = _color(strokecolor)
    np = Int64(npoints)
    grids = Vector{Vector{Float64}}()
    denss = Vector{Vector{Float64}}()
    gcs = Float64[]
    gmax = 0.0
    for g in groups
        gy = Float64[]
        for i in eachindex(xs)
            xs[i] == g && push!(gy, ys[i])
        end
        length(gy) > 1 || continue
        bw = _silverman_bandwidth(gy)
        glo, ghi = _extrema_finite(gy)
        lo = glo - 4.0 * bw
        hi = ghi + 4.0 * bw
        stepw = (hi - lo) / Float64(np - 1)
        dens = Vector{Float64}(undef, np)
        grid = Vector{Float64}(undef, np)
        inv2bw2 = 1.0 / (2.0 * bw * bw)
        norm = 1.0 / (Float64(length(gy)) * bw * sqrt(2.0 * pi))
        for k in 1:np
            grid[k] = lo + Float64(k - 1) * stepw
            acc = 0.0
            for v in gy
                d = grid[k] - v
                acc += exp(-d * d * inv2bw2)
            end
            dens[k] = acc * norm
            dens[k] > gmax && (gmax = dens[k])
        end
        push!(grids, grid)
        push!(denss, dens)
        push!(gcs, g)
    end
    gmax == 0.0 && (gmax = 1.0)
    for gi in eachindex(gcs)
        g = gcs[gi]
        grid = grids[gi]
        dens = denss[gi]
        rx = Float64[]
        ry = Float64[]
        for k in 1:np
            if horiz
                push!(rx, grid[k])
                push!(ry, g + halfw * dens[k] / gmax)
            else
                push!(rx, g + halfw * dens[k] / gmax)
                push!(ry, grid[k])
            end
        end
        for k in np:-1:1
            if horiz
                push!(rx, grid[k])
                push!(ry, g - halfw * dens[k] / gmax)
            else
                push!(rx, g - halfw * dens[k] / gmax)
                push!(ry, grid[k])
            end
        end
        _push_poly!(ax, rx, ry, c, sc, Float64(strokewidth), gi == 1 ? String(label) : "")
    end
    return ax.polys[end]
end

# ── contour! & contourf! ─────────────────────────────────────────────────────
function contour!(
    ax::Axis,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    z::AbstractMatrix{<:Real};
    levels::Union{Integer, AbstractVector{<:Real}} = 5,
    linewidth::Real = 1.0,
    colormap = :viridis,
    colorrange::Tuple{Real, Real} = (NaN, NaN),
    color = nothing,
)
    nx, ny = size(z)
    flat = Vector{Float64}(undef, nx * ny)
    for j in 1:ny, i in 1:nx
        flat[i + (j - 1) * nx] = Float64(z[i, j])
    end
    return contour!(
        ax,
        xs,
        ys,
        flat,
        Int64(nx),
        Int64(ny);
        levels,
        linewidth,
        colormap,
        colorrange,
        color,
    )
end

function contour!(
    ax::Axis,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    z::AbstractVector{<:Real},
    nx::Int64,
    ny::Int64;
    levels::Union{Integer, AbstractVector{<:Real}} = 5,
    linewidth::Real = 1.0,
    colormap = :viridis,
    colorrange::Tuple{Real, Real} = (NaN, NaN),
    color = nothing,
)
    xv = _f64vec(xs)
    yv = _f64vec(ys)
    zv = _f64vec(z)
    zmin, zmax = _extrema_finite(zv)
    cmin = isnan(Float64(colorrange[1])) ? zmin : Float64(colorrange[1])
    cmax = isnan(Float64(colorrange[2])) ? zmax : Float64(colorrange[2])
    cm = to_colormap_spec(colormap)
    hs = levels isa AbstractVector{<:Real} ?
        _f64vec(levels) :
        contourlevels(zmin, zmax, Int64(levels))
    for h in hs
        c = color === nothing ? sample_colormap(cm, h, cmin, cmax) : _color(color)
        for line in contour_lines(xv, yv, zv, nx, ny, h)
            lx = Vector{Float64}(undef, length(line))
            ly = Vector{Float64}(undef, length(line))
            for i in eachindex(line)
                lx[i] = line[i][1]
                ly[i] = line[i][2]
            end
            lines!(ax, lx, ly; color = c, linewidth = Float64(linewidth))
        end
    end
    return isempty(ax.lines) ? lines!(ax, Float64[], Float64[]) : ax.lines[end]
end

function contourf!(
    ax::Axis,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    z::AbstractMatrix{<:Real};
    levels::Union{Integer, AbstractVector{<:Real}} = 10,
    upsample::Integer = 8,
    colormap = :viridis,
    colorrange::Tuple{Real, Real} = (NaN, NaN),
)
    nx, ny = size(z)
    flat = Vector{Float64}(undef, nx * ny)
    for j in 1:ny, i in 1:nx
        flat[i + (j - 1) * nx] = Float64(z[i, j])
    end
    return contourf!(
        ax,
        xs,
        ys,
        flat,
        Int64(nx),
        Int64(ny);
        levels,
        upsample,
        colormap,
        colorrange,
    )
end

function contourf!(
    ax::Axis,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    z::AbstractVector{<:Real},
    nx::Int64,
    ny::Int64;
    levels::Union{Integer, AbstractVector{<:Real}} = 10,
    upsample::Integer = 8,
    colormap = :viridis,
    colorrange::Tuple{Real, Real} = (NaN, NaN),
)
    xv = _f64vec(xs)
    yv = _f64vec(ys)
    zv = _f64vec(z)
    zmin, zmax = _extrema_finite(zv)
    has_levels_vec = levels isa AbstractVector{<:Real}
    lv = has_levels_vec ? sort(_f64vec(levels)) : Float64[]
    if has_levels_vec
        length(lv) >= 2 ||
            error("WasmMakie: contourf levels vector must have at least 2 thresholds")
        cmin = isnan(Float64(colorrange[1])) ? lv[1] : Float64(colorrange[1])
        cmax = isnan(Float64(colorrange[2])) ? lv[end] : Float64(colorrange[2])
    else
        Int64(levels) >= 1 || error("WasmMakie: contourf levels must be >= 1")
        fmin = isfinite(zmin) ? zmin : 0.0
        fmax = isfinite(zmax) ? zmax : 0.0
        cmin = isnan(Float64(colorrange[1])) ? fmin : Float64(colorrange[1])
        cmax = isnan(Float64(colorrange[2])) ? fmax : Float64(colorrange[2])
    end
    nb = has_levels_vec ? Int64(length(lv) - 1) : Int64(levels)
    bw = (cmax - cmin) / Float64(nb)
    u = Int64(upsample)
    fx = (nx - 1) * u + 1
    fy = (ny - 1) * u + 1
    fine = Vector{Float64}(undef, fx * fy)
    for j in 1:fy
        gy = 1.0 + Float64(j - 1) / Float64(u)
        j0 = Int64(floor(gy))
        j0 >= ny && (j0 = ny - 1)
        ty = gy - Float64(j0)
        for i in 1:fx
            gx = 1.0 + Float64(i - 1) / Float64(u)
            i0 = Int64(floor(gx))
            i0 >= nx && (i0 = nx - 1)
            tx = gx - Float64(i0)
            v00 = zv[i0 + (j0 - 1) * nx]
            v10 = zv[i0 + 1 + (j0 - 1) * nx]
            v01 = zv[i0 + j0 * nx]
            v11 = zv[i0 + 1 + j0 * nx]
            v = (1.0 - tx) * (1.0 - ty) * v00 +
                tx * (1.0 - ty) * v10 +
                (1.0 - tx) * ty * v01 +
                tx * ty * v11
            if !isfinite(v)
                fine[i + (j - 1) * fx] = NaN
            elseif has_levels_vec
                if v < lv[1] || v > lv[end]
                    fine[i + (j - 1) * fx] = NaN
                elseif v == lv[end]
                    fine[i + (j - 1) * fx] = 0.5 * (lv[nb] + lv[nb + 1])
                else
                    lo = Int64(1)
                    hi = nb
                    while lo < hi
                        mid = (lo + hi + Int64(1)) >> 1
                        if v >= lv[mid]
                            lo = mid
                        else
                            hi = mid - Int64(1)
                        end
                    end
                    fine[i + (j - 1) * fx] = 0.5 * (lv[lo] + lv[lo + 1])
                end
            elseif bw == 0.0
                fine[i + (j - 1) * fx] = cmin
            else
                band = Int64(floor((v - cmin) / bw))
                band < 0 && (band = Int64(0))
                band >= nb && (band = nb - Int64(1))
                fine[i + (j - 1) * fx] = cmin + (Float64(band) + 0.5) * bw
            end
        end
    end
    fxs = Vector{Float64}(undef, fx)
    for i in 1:fx
        fxs[i] = xv[1] + (xv[end] - xv[1]) * Float64(i - 1) / Float64(fx - 1)
    end
    fys = Vector{Float64}(undef, fy)
    for j in 1:fy
        fys[j] = yv[1] + (yv[end] - yv[1]) * Float64(j - 1) / Float64(fy - 1)
    end
    return heatmap!(ax, fxs, fys, fine, fx, fy; colormap, colorrange = (cmin, cmax))
end

# ── mesh! / surface! / meshscatter! ──────────────────────────────────────────
function mesh!(
    ax::Axis,
    vx::AbstractVector{<:Real},
    vy::AbstractVector{<:Real},
    faces::AbstractVector{<:Integer};
    color = nothing,
    alpha::Real = 1.0,
    colormap = :viridis,
    colorrange::Tuple{Real, Real} = (NaN, NaN),
    label::AbstractString = "",
)
    n = length(vx)
    vr = Vector{Float64}(undef, n)
    vg = Vector{Float64}(undef, n)
    vb = Vector{Float64}(undef, n)
    va = Vector{Float64}(undef, n)
    cm = to_colormap_spec(colormap)
    c, cols, _, _ = _resolve_colors(ax, color, alpha, cm, colorrange)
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
    push!(
        ax.meshes,
        MeshPlot(
            _f64vec(vx),
            _f64vec(vy),
            zeros(Float64, n),
            vr,
            vg,
            vb,
            va,
            fc,
            String(label),
        ),
    )
    _push_plot!(ax, PLOT_MESH, Int64(length(ax.meshes)))
    return ax.meshes[end]
end

function surface!(
    ax::Axis,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    z::AbstractMatrix{<:Real};
    azimuth::Real = 1.275 * pi,
    elevation::Real = pi / 8,
    colormap = :viridis,
)
    nx, ny = size(z)
    flat = Vector{Float64}(undef, nx * ny)
    for j in 1:ny, i in 1:nx
        flat[i + (j - 1) * nx] = Float64(z[i, j])
    end
    return surface!(ax, xs, ys, flat, Int64(nx), Int64(ny); azimuth, elevation, colormap)
end

function surface!(
    ax::Axis,
    xs::AbstractVector{<:Real},
    ys::AbstractVector{<:Real},
    z::AbstractVector{<:Real},
    nx::Int64,
    ny::Int64;
    azimuth::Real = 1.275 * pi,
    elevation::Real = pi / 8,
    colormap = :viridis,
)
    xv = _f64vec(xs)
    yv = _f64vec(ys)
    zv = _f64vec(z)
    zmin, zmax = _extrema_finite(zv)
    zspan = zmax == zmin ? 1.0 : zmax - zmin
    xspan = xv[end] == xv[1] ? 1.0 : xv[end] - xv[1]
    yspan = yv[end] == yv[1] ? 1.0 : yv[end] - yv[1]
    ca = cos(Float64(azimuth))
    sa = sin(Float64(azimuth))
    ce = cos(Float64(elevation))
    se = sin(Float64(elevation))
    cm = to_colormap_spec(colormap)
    n = nx * ny
    px = Vector{Float64}(undef, n)
    py = Vector{Float64}(undef, n)
    pd = Vector{Float64}(undef, n)
    vr = Vector{Float64}(undef, n)
    vg = Vector{Float64}(undef, n)
    vb = Vector{Float64}(undef, n)
    va = Vector{Float64}(undef, n)
    for j in 1:ny
        for i in 1:nx
            k = i + (j - 1) * nx
            u = (xv[i] - xv[1]) / xspan - 0.5
            v = (yv[j] - yv[1]) / yspan - 0.5
            zn = (zv[k] - zmin) / zspan - 0.5
            rx = ca * u - sa * v
            ry = sa * u + ca * v
            px[k] = rx
            py[k] = se * ry + ce * zn
            pd[k] = ce * ry - se * zn
            c = sample_colormap(cm, zv[k], zmin, zmax)
            vr[k] = c[1]
            vg[k] = c[2]
            vb[k] = c[3]
            va[k] = c[4]
        end
    end
    faces = Int64[]
    for j in 1:(ny - 1)
        for i in 1:(nx - 1)
            a = i + (j - 1) * nx
            b = a + 1
            cidx = a + nx
            d = b + nx
            push!(faces, a)
            push!(faces, b)
            push!(faces, d)
            push!(faces, a)
            push!(faces, d)
            push!(faces, cidx)
        end
    end
    push!(ax.meshes, MeshPlot(px, py, pd, vr, vg, vb, va, faces, ""))
    _push_plot!(ax, PLOT_MESH, Int64(length(ax.meshes)))
    return ax.meshes[end]
end

meshscatter!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    kwargs...,
) = scatter!(ax, x, y; kwargs...)

# ── NEW RECIPES: text!, arrows!/arrows2d!, bracket!, spy!, ecdfplot! ─────────

"""
    text!(ax, x, y; text, fontsize, color, align, rotation, offset, space, font)
    text!(ax, str; position = (x, y), ...)
    text!(ax, x, y, str; ...)

Draw text annotations in data or relative (`space = :relative`) coordinates
(Makie `text!` parity).
"""
function text!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real};
    text::Union{AbstractString, AbstractVector{<:AbstractString}} = "",
    fontsize::Real = ax.xticklabelsize,
    color = ax.textcolor,
    font = :regular,
    align = (:left, :bottom),
    rotation::Real = 0.0,
    offset::Tuple{Real, Real} = (0.0, 0.0),
    space::Symbol = :data,
    label::AbstractString = "",
)
    xs = _f64vec(x)
    ys = _f64vec(y)
    n = length(xs)
    strs = if text isa AbstractVector
        String[String(s) for s in text]
    else
        fill(String(text), n)
    end
    fw = (font === :bold || font === :bolditalic) ? Int64(700) : Int64(400)
    fi = (font === :italic || font === :bolditalic) ? Int64(1) : Int64(0)
    ha, va = _align_codes(align)
    push!(
        ax.texts,
        TextPlot(
            xs,
            ys,
            strs,
            _color(color),
            Float64(fontsize),
            fw,
            ax.font_family,
            fi,
            ha,
            va,
            Float64(rotation),
            Float64(offset[1]),
            Float64(offset[2]),
            space === :relative,
            String(label),
        ),
    )
    _push_plot!(ax, PLOT_TEXT, Int64(length(ax.texts)))
    return ax.texts[end]
end

text!(ax::Axis, x::Real, y::Real; kwargs...) = text!(
    ax,
    Float64[Float64(x)],
    Float64[Float64(y)];
    kwargs...,
)

text!(ax::Axis, x::Real, y::Real, s::AbstractString; kwargs...) = text!(
    ax,
    Float64[Float64(x)],
    Float64[Float64(y)];
    text = s,
    kwargs...,
)

text!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real},
    s::AbstractVector{<:AbstractString};
    kwargs...,
) = text!(ax, x, y; text = s, kwargs...)

function text!(
    ax::Axis,
    s::AbstractString;
    position::Tuple{Real, Real} = (0.0, 0.0),
    kwargs...,
)
    return text!(
        ax,
        Float64[Float64(position[1])],
        Float64[Float64(position[2])];
        text = s,
        kwargs...,
    )
end

function text!(
    ax::Axis,
    s::AbstractVector{<:AbstractString};
    position::AbstractVector{<:Tuple{<:Real, <:Real}},
    kwargs...,
)
    n = length(position)
    xs = Vector{Float64}(undef, n)
    ys = Vector{Float64}(undef, n)
    for i in 1:n
        xs[i] = Float64(position[i][1])
        ys[i] = Float64(position[i][2])
    end
    return text!(ax, xs, ys; text = s, kwargs...)
end

"""
    arrows!(ax, x, y, u, v; color, colormap, linewidth, arrowsize, lengthscale, align)
    arrows2d!(ax, x, y, u, v; ...)

2D vector field / quiver arrows with triangular arrowheads (Makie `arrows!` / `arrows2d!` parity).
"""
function arrows!(
    ax::Axis,
    x::AbstractVector{<:Real},
    y::AbstractVector{<:Real},
    u::AbstractVector{<:Real},
    v::AbstractVector{<:Real};
    color = nothing,
    alpha::Real = 1.0,
    colormap = :viridis,
    colorrange::Tuple{Real, Real} = (NaN, NaN),
    linewidth::Real = THEME_LINEWIDTH,
    arrowsize::Real = 10.0,
    lengthscale::Real = 1.0,
    align::Symbol = :origin,
    label::AbstractString = "",
)
    cm = to_colormap_spec(colormap)
    c, cols, lo, hi = _resolve_colors(ax, color, alpha, cm, colorrange)
    push!(
        ax.arrows,
        ArrowsPlot(
            _f64vec(x),
            _f64vec(y),
            _f64vec(u),
            _f64vec(v),
            c,
            cols,
            Float64(linewidth),
            Float64(arrowsize),
            Float64(lengthscale),
            align === :center,
            cm,
            lo,
            hi,
            String(label),
        ),
    )
    _push_plot!(ax, PLOT_ARROWS, Int64(length(ax.arrows)))
    return ax.arrows[end]
end

arrows2d!(ax::Axis, args...; kwargs...) = arrows!(ax, args...; kwargs...)

"""
    bracket!(ax, x1, y1, x2, y2; text = "", offset = 0, width = 15, orientation = :up,
             style = :curly, color = :black, linewidth = 1.5, fontsize = 14)

Draw an annotation bracket (curly or square) between `(x1, y1)` and `(x2, y2)`
with optional centered text label (Makie `bracket!` parity).
"""
function bracket!(
    ax::Axis,
    x1::Real,
    y1::Real,
    x2::Real,
    y2::Real;
    text::AbstractString = "",
    offset::Real = 0.0,
    width::Real = 0.15,
    orientation::Symbol = :up,
    style::Symbol = :curly,
    color = :black,
    textcolor = nothing,
    linewidth::Real = THEME_LINEWIDTH,
    fontsize::Real = ax.xticklabelsize,
    label::AbstractString = "",
)
    ax1 = Float64(x1)
    ay1 = Float64(y1)
    ax2 = Float64(x2)
    ay2 = Float64(y2)
    dx = ax2 - ax1
    dy = ay2 - ay1
    len = hypot(dx, dy)
    len == 0.0 && return lines!(ax, Float64[ax1], Float64[ay1]; color, linewidth)
    # Unit normal pointing :up (left of vector) or :down
    sgn = orientation === :down ? -1.0 : 1.0
    nx = -dy / len * sgn
    ny = dx / len * sgn
    off = Float64(offset)
    # Keep bracket depth proportional when width is large pixel-style vs small data-style
    w = Float64(width)
    depth = w > 1.0 ? 0.08 * len : w * len
    p1x = ax1 + nx * off
    p1y = ay1 + ny * off
    p2x = ax2 + nx * off
    p2y = ay2 + ny * off
    midx = 0.5 * (p1x + p2x) + nx * depth
    midy = 0.5 * (p1y + p2y) + ny * depth
    if style === :square
        bx = Float64[p1x, p1x + nx * depth, p2x + nx * depth, p2x]
        by = Float64[p1y, p1y + ny * depth, p2y + ny * depth, p2y]
    else
        # Smooth curly brace polyline in data space
        q1x = p1x + 0.06 * dx + nx * 0.55 * depth
        q1y = p1y + 0.06 * dy + ny * 0.55 * depth
        q2x = p1x + 0.44 * dx + nx * 0.55 * depth
        q2y = p1y + 0.44 * dy + ny * 0.55 * depth
        q3x = p1x + 0.56 * dx + nx * 0.55 * depth
        q3y = p1y + 0.56 * dy + ny * 0.55 * depth
        q4x = p1x + 0.94 * dx + nx * 0.55 * depth
        q4y = p1y + 0.94 * dy + ny * 0.55 * depth
        bx = Float64[p1x, q1x, q2x, midx, q3x, q4x, p2x]
        by = Float64[p1y, q1y, q2y, midy, q3y, q4y, p2y]
    end
    plt = lines!(ax, bx, by; color, linewidth, label)
    if !isempty(text)
        tc = textcolor === nothing ? color : textcolor
        tx = midx + nx * (0.25 * depth)
        ty = midy + ny * (0.25 * depth)
        va = orientation === :down ? :top : :bottom
        text!(ax, tx, ty, String(text); color = tc, fontsize, align = (:center, va))
    end
    return plt
end

"""
    spy!(ax, M; marker = :rect, markersize = 5, color = nothing, colormap = :viridis)

Sparsity pattern plot of non-zero entries of matrix `M` (Makie `spy!` parity).
"""
function spy!(
    ax::Axis,
    M::AbstractMatrix{<:Real};
    marker = :rect,
    markersize::Real = 5.0,
    color = nothing,
    colormap = :viridis,
    colorrange::Tuple{Real, Real} = (NaN, NaN),
    label::AbstractString = "",
)
    m, n = size(M)
    xs = Float64[]
    ys = Float64[]
    vs = Float64[]
    for j in 1:n
        for i in 1:m
            v = Float64(M[i, j])
            if v != 0.0 && isfinite(v)
                push!(xs, Float64(j))
                push!(ys, Float64(i))
                push!(vs, v)
            end
        end
    end
    ax.yreversed = true
    col_arg = color === nothing ? (isempty(vs) ? :black : vs) : color
    return scatter!(
        ax,
        xs,
        ys;
        color = col_arg,
        marker,
        markersize,
        colormap,
        colorrange,
        label,
    )
end

function spy!(
    ax::Axis,
    flat::AbstractVector{<:Real},
    m::Int64,
    n::Int64;
    marker = :rect,
    markersize::Real = 5.0,
    color = nothing,
    colormap = :viridis,
    colorrange::Tuple{Real, Real} = (NaN, NaN),
    label::AbstractString = "",
)
    xs = Float64[]
    ys = Float64[]
    vs = Float64[]
    for j in 1:n
        for i in 1:m
            v = Float64(flat[i + (j - 1) * m])
            if v != 0.0 && isfinite(v)
                push!(xs, Float64(j))
                push!(ys, Float64(i))
                push!(vs, v)
            end
        end
    end
    ax.yreversed = true
    col_arg = color === nothing ? (isempty(vs) ? :black : vs) : color
    return scatter!(
        ax,
        xs,
        ys;
        color = col_arg,
        marker,
        markersize,
        colormap,
        colorrange,
        label,
    )
end

"""
    ecdfplot!(ax, values; color, linewidth, linestyle, alpha, label)

Empirical cumulative distribution function step plot (Makie `ecdfplot!` parity).
"""
function ecdfplot!(
    ax::Axis,
    values::AbstractVector{<:Real};
    color = nothing,
    linewidth::Real = THEME_LINEWIDTH,
    linestyle = :solid,
    alpha::Real = 1.0,
    label::AbstractString = "",
)
    raw = _f64vec(values)
    sorted = Float64[]
    for v in raw
        isfinite(v) && push!(sorted, v)
    end
    sort!(sorted)
    n = length(sorted)
    n == 0 && return lines!(
        ax,
        Float64[],
        Float64[];
        color,
        linewidth,
        linestyle,
        alpha,
        label,
    )
    xs = Vector{Float64}(undef, n + 1)
    ys = Vector{Float64}(undef, n + 1)
    xs[1] = sorted[1]
    ys[1] = 0.0
    for i in 1:n
        xs[i + 1] = sorted[i]
        ys[i + 1] = Float64(i) / Float64(n)
    end
    return stairs!(ax, xs, ys; step = :post, color, linewidth, linestyle, alpha, label)
end

# ── data_limits (consumed by axis.jl autolimits) ─────────────────────────────
data_limits(p::LinesPlot) = (_extrema_finite(p.x)..., _extrema_finite(p.y)...)
data_limits(p::ScatterPlot) = (_extrema_finite(p.x)..., _extrema_finite(p.y)...)

function data_limits(p::BarPlotData)
    xlo, xhi = _extrema_finite(p.x)
    ylo, yhi = _extrema_finite(p.y)
    blo = 0.0
    bhi = 0.0
    if !isempty(p.fillto)
        ft = _extrema_finite(p.fillto)
        blo = ft[1]
        bhi = ft[2]
    end
    if p.horizontal
        return (min(ylo, blo), max(yhi, bhi), xlo - 0.5 * p.width, xhi + 0.5 * p.width)
    end
    return (xlo - 0.5 * p.width, xhi + 0.5 * p.width, min(ylo, blo), max(yhi, bhi))
end

data_limits(p::HeatmapPlot) = (p.xs[1], p.xs[end], p.ys[1], p.ys[end])
data_limits(p::ImagePlot) = (p.x0, p.x1, p.y0, p.y1)

function data_limits(p::HVLines)
    lo, hi = _extrema_finite(p.values)
    return p.horizontal ? (Inf, -Inf, lo, hi) : (lo, hi, Inf, -Inf)
end

function data_limits(p::HVSpan)
    lo, _ = _extrema_finite(p.los)
    _, hi = _extrema_finite(p.his)
    return p.horizontal ? (Inf, -Inf, lo, hi) : (lo, hi, Inf, -Inf)
end

data_limits(::ABLines) = (Inf, -Inf, Inf, -Inf)

function data_limits(p::BandPlot)
    xlo, xhi = _extrema_finite(p.x)
    llo, lhi = _extrema_finite(p.ylow)
    hlo, hhi = _extrema_finite(p.yhigh)
    return (xlo, xhi, min(llo, hlo), max(lhi, hhi))
end

function data_limits(p::MeshPlot)
    xlo, xhi = _extrema_finite(p.vx)
    ylo, yhi = _extrema_finite(p.vy)
    return (xlo, xhi, ylo, yhi)
end

function data_limits(p::PolyPlot)
    xlo, xhi = _extrema_finite(p.xs)
    ylo, yhi = _extrema_finite(p.ys)
    return (xlo, xhi, ylo, yhi)
end

function data_limits(p::FilledCurve)
    xlo, xhi = _extrema_finite(p.x)
    ylo, yhi = _extrema_finite(p.y)
    return (xlo, xhi, min(ylo, p.baseline), max(yhi, p.baseline))
end

data_limits(p::SegmentsPlot) = (_extrema_finite(p.x)..., _extrema_finite(p.y)...)

function data_limits(p::TextPlot)
    p.space_relative && return (Inf, -Inf, Inf, -Inf)
    return (_extrema_finite(p.x)..., _extrema_finite(p.y)...)
end

function data_limits(p::ArrowsPlot)
    xlo = Inf
    xhi = -Inf
    ylo = Inf
    yhi = -Inf
    sc = p.lengthscale
    for i in eachindex(p.x)
        x0 = p.x[i]
        y0 = p.y[i]
        dx = p.u[i] * sc
        dy = p.v[i] * sc
        if p.align_center
            x1 = x0 - 0.5 * dx
            y1 = y0 - 0.5 * dy
            x2 = x0 + 0.5 * dx
            y2 = y0 + 0.5 * dy
        else
            x1 = x0
            y1 = y0
            x2 = x0 + dx
            y2 = y0 + dy
        end
        for xv in (x1, x2)
            isfinite(xv) || continue
            xv < xlo && (xlo = xv)
            xv > xhi && (xhi = xv)
        end
        for yv in (y1, y2)
            isfinite(yv) || continue
            yv < ylo && (ylo = yv)
            yv > yhi && (yhi = yv)
        end
    end
    return (xlo, xhi, ylo, yhi)
end
