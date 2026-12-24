# Bars, statistics and distribution recipes, ported from Makie v0.24.17
# src/basic_recipes/{barplot,waterfall}.jl and src/stats/*.jl. License: MIT (see
# VENDORED.md). Grouping uses sorted vectors instead of `Dict`/`StructArrays`.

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

# ── Shared helpers ───────────────────────────────────────────────────────────
"Positions and width of dodged elements (`compute_x_and_width`)."
function _dodged(
    x::Vector{Float64}, width::Float64, gap::Float64, dodge::Vector{Int64}, n_dodge::Int64,
    dodge_gap::Float64,
)
    w = width * (1.0 - gap)
    isempty(dodge) && return (copy(x), w)
    n = Float64(n_dodge > 0 ? n_dodge : _max_int(dodge))
    dw = (1.0 - (n - 1.0) * dodge_gap) / n
    out = Vector{Float64}(undef, length(x))
    for i in eachindex(x)
        out[i] = x[i] + w * ((dw - 1.0) / 2.0 + (Float64(dodge[i]) - 1.0) * (dw + dodge_gap))
    end
    return (out, w * dw)
end
_ints(::Unset)::Vector{Int64} = Int64[]
_ints(v::AbstractVector{<:Integer})::Vector{Int64} = Int64[Int64(i) for i in v]
_int_or_zero(::Unset)::Int64 = Int64(0)
_int_or_zero(n::Integer)::Int64 = Int64(n)
_or(::Unset, default::Float64)::Float64 = default
_or(v::Real, default::Float64)::Float64 = Float64(v)
_weights(::Unset)::Vector{Float64} = Float64[]
_weights(v::AbstractVector{<:Real})::Vector{Float64} = _f64vec(v)
_is_vertical(orientation::Symbol)::Bool =
    orientation === :vertical ? true : orientation === :horizontal ? false :
    error(_msg("Invalid orientation ", orientation, ". Valid options: :horizontal or :vertical."))
_is_y_direction(direction::Symbol)::Bool =
    direction === :y ? true : direction === :x ? false :
    error(_msg("Invalid direction ", direction, ". Options are :x and :y."))

"Sorted distinct values."
function _sorted_unique(v::Vector{Float64})::Vector{Float64}
    s = sort(v)
    out = Float64[]
    for x in s
        (isempty(out) || out[end] != x) && push!(out, x)
    end
    return out
end
function _members(x::Vector{Float64}, g::Float64)::Vector{Int64}
    out = Int64[]
    for i in eachindex(x)
        x[i] == g && push!(out, Int64(i))
    end
    return out
end
_pick(v::Vector{T}, idx::Vector{Int64}) where {T} = isempty(v) ? T[] : T[v[i] for i in idx]

"Type-7 quantile; with weights, the interpolation StatsBase uses."
function _quantile(vals::Vector{Float64}, w::Vector{Float64}, p::Float64)::Float64
    isempty(w) && return _quantile7(vals, p)
    order = sortperm(vals)
    filter!(i -> w[i] > 0.0, order)
    isempty(order) && return NaN
    wsum = 0.0
    for i in order
        wsum += w[i]
    end
    h = p * (wsum - w[order[1]]) + w[order[1]]
    s = 0.0
    prev = vals[order[1]]
    for i in order
        s0 = s
        s += w[i]
        s > h && return prev + (h - s0) / w[i] * (vals[i] - prev)
        prev = vals[i]
    end
    return vals[order[end]]
end

"Gaussian kernel density on `npoints` between the boundaries."
function _kde(
    vals::Vector{Float64}, w::Vector{Float64}, npoints::Int64, boundary::NTuple{2, Float64},
    bandwidth::Float64,
)
    bw = isnan(bandwidth) ? _silverman_bandwidth(vals) : bandwidth
    lo, hi = boundary
    if isnan(lo)
        a, b = _extrema_finite(vals)
        lo = a - 4.0 * bw
        hi = b + 4.0 * bw
    end
    x = Vector{Float64}(undef, npoints)
    d = Vector{Float64}(undef, npoints)
    wsum = isempty(w) ? Float64(length(vals)) : 0.0
    for v in w
        wsum += v
    end
    # Makie computes this with a Fourier transform, which wraps around at the given ends.
    turn = isnan(boundary[1]) ? 0.0 : (hi - lo) * Float64(npoints) / Float64(npoints - 1)
    keep = Int64[]
    for i in eachindex(vals)
        (turn == 0.0 || lo < vals[i] <= hi) && push!(keep, i)
    end
    norm = 1.0 / (wsum * bw * sqrt(2.0 * pi))
    for k in 1:npoints
        x[k] = lo + (hi - lo) * Float64(k - 1) / Float64(npoints - 1)
        acc = 0.0
        for i in keep
            for shift in (turn == 0.0 ? 0 : -1):(turn == 0.0 ? 0 : 1)
                z = (x[k] - vals[i] + turn * Float64(shift)) / bw
                z * z < 80.0 || continue
                acc += (isempty(w) ? 1.0 : w[i]) * exp(-0.5 * z * z)
            end
        end
        d[k] = acc * norm
    end
    return (x, d)
end
_boundary(::Unset)::NTuple{2, Float64} = (NaN, NaN)
_boundary(t)::NTuple{2, Float64} = (Float64(t[1]), Float64(t[2]))

# ── barplot! ─────────────────────────────────────────────────────────────────
"Stack boundaries per bar: values of one position and sign pile up in `stack` order."
function _stacked(x::Vector{Float64}, y::Vector{Float64}, stack::Vector{Int64})
    from = zeros(Float64, length(y))
    to = zeros(Float64, length(y))
    for g in _sorted_unique(x)
        idx = _members(x, g)
        anypos = false
        allzero = true
        for i in idx
            y[i] > 0.0 && (anypos = true)
            y[i] != 0.0 && (allzero = false)
        end
        last_pos = anypos || allzero
        order = idx[sortperm(stack[idx])]
        for positive in (false, true)
            acc = 0.0
            for i in order
                (y[i] == 0.0 ? last_pos : y[i] > 0.0) == positive || continue
                from[i] = acc
                acc += y[i]
                to[i] = acc
            end
        end
    end
    return (from, to)
end

"Half the smallest positive value: the baseline of bars on a log axis."
function _log_fillto(ys::Vector{Float64})::Float64
    lo = Inf
    for y in ys
        y > 0.0 && y < lo && (lo = y)
    end
    return lo / 2.0
end

function _clamp_stack!(from::Vector{Float64}, to::Vector{Float64}, base::Float64)
    for i in eachindex(from)
        if from[i] == 0.0 || (from[i] < 0.0 ? from[i] > base : from[i] < base)
            from[i] = base
            to[i] = to[i] < 0.0 ? min(base, to[i]) : max(base, to[i])
        end
    end
    return nothing
end

function _add_bars!(
    ax, st::PlotStyle, x::Vector{Float64}, y::Vector{Float64}, width::Float64,
    widths::Vector{Float64}, fillto::Vector{Float64}, color::RGBA4, colors::Vector{RGBA4},
    gap::Float64, strokecolor::RGBA4, strokewidth::Float64, horizontal::Bool, label::String,
)
    push!(
        ax.bars,
        BarPlotData(
            x, y, color, gap, strokecolor, strokewidth, label, width, fillto, colors, horizontal,
            widths, st,
        ),
    )
    _push_plot!(ax, PLOT_BARPLOT, Int64(length(ax.bars)))
    return ax.bars[end]
end

bar_label_formatter(v::Real)::String = string(round(Float64(v); digits = 3))
bar_label_formatter(s::_AnyText)::String = _text_string(s)

_bar_label_strings(fmt, spec::Symbol, x::Vector{Float64}, y::Vector{Float64})::Vector{String} =
    String[string(fmt(v)) for v in (spec === :x ? x : y)]
_bar_label_strings(fmt, v::AbstractVector, x, y)::Vector{String} = String[string(fmt(l)) for l in v]

"Alignment of a label that leaves its anchor at angle `a` (`angle2align`)."
function _angle_align(a::Float64)::NTuple{2, Float64}
    s, c = sincos(a)
    r = 1.0 / max(abs(s), abs(c))
    snap(v) = abs(v) < 1.0e-12 ? 0.0 : v
    return ((1.0 + snap(c) * r) / 2.0, (1.0 + snap(s) * r) / 2.0)
end

"""
    barplot!(ax, [x], y; dodge, stack, fillto, offset, gap, width, direction, bar_labels, ...)

Bars of height `y` at `x`. `dodge` places bars side by side, `stack` on top of each
other; `bar_labels = :y` (or `:x`, or a vector) writes labels at the bar ends.
"""
function barplot!(ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}; kwargs...)
    return _barplot!(ax, :BarPlot, _f64vec(x), _f64vec(y); kwargs...)
end
barplot!(ax::Axis, y::AbstractVector{<:Real}; kwargs...) = barplot!(ax, _indices(y), y; kwargs...)

function _barplot!(
    ax, plot::Symbol, x::Vector{Float64}, y::Vector{Float64};
    color = nothing,
    gap::Real = 0.2,
    width = automatic,
    strokecolor = nothing,
    strokewidth = nothing,
    direction::Symbol = :y,
    fillto = automatic,
    offset = 0.0,
    dodge = automatic,
    n_dodge = automatic,
    dodge_gap::Real = 0.03,
    stack = automatic,
    bar_labels = nothing,
    flip_labels_at = Inf,
    label_rotation::Real = 0.0,
    label_color = nothing,
    color_over_background = automatic,
    color_over_bar = automatic,
    label_offset = 5.0,
    label_font = nothing,
    label_size = nothing,
    label_formatter = bar_label_formatter,
    label_align = automatic,
    label_position::Symbol = :end,
    label = "",
    kwargs...,
)
    parts = Int64(length(ax.plot_order))
    st = _style(ax, plot; kwargs...)
    _cycle!(ax, plot, st, color isa Unset)
    vertical = _is_y_direction(direction)
    c, cols = _plot_colors!(ax, plot, true, st, color)
    step = _min_unique_step(x)
    one_width = width isa AbstractVector ? 1.0 : _or(width, step)
    xs, barw = _dodged(x, one_width, Float64(gap), _ints(dodge), _int_or_zero(n_dodge), Float64(dodge_gap))
    widths = width isa AbstractVector ? Float64[abs(Float64(w)) * barw for w in width] : Float64[]
    off = _each(offset)
    logscale = _is_log(vertical ? ax.yscale : ax.xscale)
    ys = copy(y)
    from = fillto isa Unset ? Float64[] : _each(fillto)
    st_order = _ints(stack)
    if !isempty(st_order)
        base = isempty(from) ? 0.0 : from[1]
        from, ys = _stacked(xs, ys, st_order)
        if fillto isa Unset && logscale
            base = _log_fillto(ys)
            isfinite(base) || (base = 0.0)
        end
        base == 0.0 || _clamp_stack!(from, ys, base)
        off = Float64[0.0]
    elseif fillto isa Unset
        if logscale
            base = _log_fillto(ys)
            for i in eachindex(ys)
                ys[i] = max(ys[i], base)
            end
            from = Float64[base]
        else
            from = off
        end
    end
    n = length(ys)
    from = Float64[_nth(from, i) for i in 1:n]
    tops = Float64[ys[i] + _nth(off, i) for i in 1:n]
    bars = _add_bars!(
        ax, st, xs, tops, barw, widths, from, c, cols, Float64(gap),
        _outline!(ax, plot, st, strokecolor, strokewidth)..., !vertical,
        _label!(st, label),
    )
    bar_labels === nothing && return bars
    texts = _bar_label_strings(label_formatter, bar_labels, xs, ys)
    length(texts) == n || error("Labels and bars need to have same length.")
    th = getfield(ax, :theme)
    # Each color is one for all labels or a list.
    plain, plains = _part_colors(ax, plot, :label_color, st, label_color, th.textcolor)
    outside, outsides = _part_colors(ax, plot, :color_over_background, st, color_over_background, plain)
    inside, insides = _part_colors(ax, plot, :color_over_bar, st, color_over_bar, plain)
    color_over_background isa Unset && outside == plain && (outsides = plains)
    color_over_bar isa Unset && inside == plain && (insides = plains)
    size, sizes = _text_sizes(ax, plot, label_size)
    label_size isa Unset && (size = _num(ax, plot, :label_size, nothing, th.fontsize))
    rot, gaps = Float64(label_rotation), _each(label_offset)
    px, py = Vector{Float64}(undef, n), Vector{Float64}(undef, n)
    aligns, offsets = NTuple{2, Float64}[], NTuple{2, Float64}[]
    tcols = RGBA4[]
    center = label_position === :center
    lo_flip, hi_flip = _flip_limits(flip_labels_at)
    for i in 1:n
        flipped = (ys[i] > hi_flip || ys[i] < 0.0) && ys[i] > lo_flip
        v = center ? 0.5 * (ys[i] + from[i]) + _nth(off, i) : tops[i]
        px[i], py[i] = vertical ? (xs[i], v) : (v, xs[i])
        if center
            push!(aligns, label_align isa Unset ? (0.5, 0.5) : _align_fractions(label_align))
            push!(offsets, (0.0, 0.0))
        else
            auto = _angle_align(-rot - (flipped ? 0.0 : pi) + (vertical ? pi / 2 : 0.0))
            push!(aligns, label_align isa Unset ? auto : _align_fractions(label_align))
            d = (flipped ? -1.0 : 1.0) * _nth(gaps, i)
            push!(offsets, vertical ? (0.0, d) : (d, 0.0))
        end
        push!(tcols, center || flipped ? _each_or(insides, i, inside) : _each_or(outsides, i, outside))
    end
    t = text!(
        ax, px, py; text = texts, color = plain, rotation = rot, visible = st.visible,
        fontsize = size,
        font = label_font === nothing ? :regular : label_font,
    )
    t.colors = tcols
    t.aligns = aligns
    t.offsets = offsets
    t.fontsizes = sizes
    getfield(t, :style).space = st.space
    return _link!(ax, parts, bars)
end
_flip_limits(v::Real)::NTuple{2, Float64} = (-Inf, Float64(v))
_flip_limits(t::Tuple{Real, Real})::NTuple{2, Float64} = (Float64(t[1]), Float64(t[2]))

# ── waterfall! ───────────────────────────────────────────────────────────────
"""
    waterfall!(ax, x, y; dodge, stack, show_direction = false, show_final = false, ...)

Bars that each start where the previous one ended.
"""
function waterfall!(
    ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real};
    dodge = automatic,
    n_dodge = automatic,
    dodge_gap::Real = 0.03,
    gap::Real = 0.2,
    width = automatic,
    stack = automatic,
    show_direction::Bool = false,
    marker_pos = :utriangle,
    marker_neg = :dtriangle,
    direction_color = nothing,
    show_final::Bool = false,
    final_color = (0.8980392156862745, 0.8980392156862745, 0.8980392156862745, 0.5),
    final_gap = automatic,
    final_dodge_gap::Real = 0.0,
    kwargs...,
)
    parts = Int64(length(ax.plot_order))
    xs = _f64vec(x)
    ys = _f64vec(y)
    dg = _ints(dodge)
    # Bars follow each other along x, or along the dodge index within one position.
    by_dodge = stack === :dodge || (stack isa Unset && !isempty(dg))
    slot = isempty(dg) ? ones(Float64, length(xs)) : Float64[Float64(d) for d in dg]
    along, group = by_dodge ? (slot, xs) : (xs, slot)
    from, to = zeros(Float64, length(xs)), zeros(Float64, length(xs))
    final = zeros(Float64, length(xs))
    for g in _sorted_unique(group)
        idx = _members(group, g)
        acc = 0.0
        for i in idx[sortperm(along[idx])]
            from[i] = acc
            acc += ys[i]
            to[i] = acc
        end
        for i in idx
            final[i] = acc
        end
    end
    common = (; dodge, n_dodge, width)
    if show_final
        fgap = final_gap isa Unset ? (isempty(dg) ? 0.0 : Float64(gap)) : Float64(final_gap)
        _barplot!(
            ax, :BarPlot, xs, final; dodge, color = final_color, gap = fgap, dodge_gap = final_dodge_gap,
        )
    end
    p = _barplot!(ax, :Waterfall, xs, to; common..., gap, dodge_gap, fillto = from, kwargs...)
    if show_direction
        mx, my, marks = Float64[], Float64[], MarkerSpec[]
        for i in eachindex(xs)
            from[i] == to[i] && continue
            push!(mx, p.x[i])
            push!(my, 0.5 * (from[i] + to[i]))
            up = from[i] < to[i]
            push!(marks, attr_convert(Val{:Marker}(), up ? marker_pos : marker_neg))
        end
        th = getfield(ax, :theme)
        c, cs = _part_colors(ax, :Waterfall, :direction_color, getfield(p, :style), direction_color, th.backgroundcolor)
        if !isempty(mx)
            dirs = scatter!(ax, mx, my; color = c, marker = marks)
            dirs.colors = cs
            getfield(dirs, :style).space = getfield(p, :style).space
        end
    end
    return _link!(ax, parts, p)
end

# ── hist! / stephist! ────────────────────────────────────────────────────────
function _hist_edges(vals::Vector{Float64}, bins::Integer)::Vector{Float64}
    lo, hi = _extrema_finite(vals)
    isfinite(lo) && isfinite(hi) || return Float64[]
    lo == hi && return Float64[lo - 0.5, hi + 0.5]
    hi = nextfloat(hi)
    n = Int64(bins)
    return Float64[lo + (hi - lo) * Float64(k) / Float64(n) for k in 0:n]
end
function _hist_edges(vals::Vector{Float64}, bins::AbstractVector{<:Real})::Vector{Float64}
    issorted(bins) || error("Histogram bins are not sorted.")
    return _f64vec(bins)
end

"Bin index of `v` in half-open bins, 0 outside."
function _bin(edges::Vector{Float64}, v::Float64)::Int64
    n = length(edges)
    (n > 1 && v >= edges[1] && v < edges[n]) || return Int64(0)
    lo, hi = 1, n - 1
    while lo < hi
        mid = (lo + hi + 1) >> 1
        v >= edges[mid] ? (lo = mid) : (hi = mid - 1)
    end
    return Int64(lo)
end

function _hist_heights(
    vals::Vector{Float64}, edges::Vector{Float64}, w::Vector{Float64}, normalization::Symbol,
    scale_to,
)::Vector{Float64}
    nb = max(0, length(edges) - 1)
    h = zeros(Float64, nb)
    total = 0.0
    for i in eachindex(vals)
        b = _bin(edges, vals[i])
        b == 0 && continue
        wi = isempty(w) ? 1.0 : w[i]
        h[b] += wi
        total += wi
    end
    normalization === :none || normalization === :pdf || normalization === :density ||
        normalization === :probability ||
        error(_msg("Unknown normalization ", normalization, ". Use :none, :pdf, :density or :probability."))
    for k in 1:nb
        dx = edges[k + 1] - edges[k]
        (normalization === :pdf || normalization === :density) && (h[k] /= dx)
        (normalization === :pdf || normalization === :probability) && total > 0.0 && (h[k] /= total)
    end
    return _rescaled(h, scale_to)
end
_rescaled(h::Vector{Float64}, ::Nothing)::Vector{Float64} = h
_rescaled(h::Vector{Float64}, s::Symbol)::Vector{Float64} =
    s === :flip ? Float64[-v for v in h] : error("scale_to must be a number, :flip or nothing")
function _rescaled(h::Vector{Float64}, s::Real)::Vector{Float64}
    m = 0.0
    for v in h
        m = max(m, v)
    end
    return Float64[v / m * Float64(s) for v in h]
end

"""
    hist!(ax, values; bins = 15, normalization = :none, weights, scale_to, direction = :y, ...)

Histogram drawn with [`barplot!`](@ref), whose attributes it takes. `stack` and `dodge`
(one integer per value) split the values into groups; `color = :values` colors by height.
"""
function hist!(
    ax::Axis, values::AbstractVector{<:Real};
    bins = 15,
    normalization::Symbol = :none,
    weights = automatic,
    scale_to = nothing,
    color = nothing,
    gap::Real = 0.0,
    stack = automatic,
    dodge = automatic,
    bar_labels = nothing,
    over_background_color = automatic,
    over_bar_color = automatic,
    kwargs...,
)
    vals = _f64vec(values)
    edges = _hist_edges(vals, bins)
    w = _weights(weights)
    nb = max(0, length(edges) - 1)
    mids = Float64[0.5 * (edges[k] + edges[k + 1]) for k in 1:nb]
    widths = Float64[edges[k + 1] - edges[k] for k in 1:nb]
    labels = bar_labels === :values ? :y : bar_labels
    common = (;
        gap, bar_labels = labels, color_over_background = over_background_color,
        color_over_bar = over_bar_color,
    )
    if stack isa Unset && dodge isa Unset
        h = _hist_heights(vals, edges, w, normalization, scale_to)
        return _barplot!(
            ax, :Hist, mids, h; common..., width = widths, color = _hist_colors(color, h, 0),
            kwargs...,
        )
    end
    dg = dodge isa Unset ? ones(Int64, length(vals)) : _ints(dodge)
    sk = stack isa Unset ? ones(Int64, length(vals)) : _ints(stack)
    x, y, ws = Float64[], Float64[], Float64[]
    bdodge, bstack = Int64[], Int64[]
    nd, ns = _max_int(dg), _max_int(sk)
    for d in 1:nd, s in 1:ns
        idx = Int64[i for i in eachindex(vals) if dg[i] == d && sk[i] == s]
        isempty(idx) && continue
        append!(x, mids)
        append!(y, _hist_heights(_pick(vals, idx), edges, _pick(w, idx), normalization, scale_to))
        append!(ws, widths)
        append!(bdodge, fill(Int64(d), nb))
        append!(bstack, fill(Int64(s), nb))
    end
    return _barplot!(
        ax, :Hist, x, y; common..., width = ws, dodge = bdodge, stack = bstack,
        color = _hist_group_colors(color, y, bdodge, bstack, Int64(max(nd, ns))), kwargs...,
    )
end
_hist_colors(c, h::Vector{Float64}, ::Integer) = c
_hist_colors(c::Symbol, h::Vector{Float64}, ::Integer) = c === :values ? h : RGBA4[_color(c)]
_hist_group_colors(c, h, d, s, n::Int64) = c
_hist_group_colors(c::Symbol, h, d, s, n::Int64) =
    c === :values ? h : c === :stack ? Float64[Float64(i) for i in s] :
    c === :dodge ? Float64[Float64(i) for i in d] : fill(0.0, 0)
_hist_group_colors(c::AbstractVector, h, d, s, n::Int64) =
    length(c) == n ? RGBA4[_color(c[max(d[i], s[i])]) for i in eachindex(h)] : c

"Outline of a histogram, drawn as steps."
function stephist!(
    ax::Axis, values::AbstractVector{<:Real};
    bins = 15, normalization::Symbol = :none, weights = automatic, scale_to = nothing,
    color = nothing, kwargs...,
)
    vals = _f64vec(values)
    edges = _hist_edges(vals, bins)
    h = _hist_heights(vals, edges, _weights(weights), normalization, scale_to)
    x, y = Float64[], Float64[]
    if !isempty(edges)
        append!(x, edges)
        push!(x, edges[end])
        push!(y, 0.0)
        append!(y, h)
        push!(y, 0.0)
    end
    return _stairs!(ax, :StepHist, x, y; color = color === :values ? y : color, kwargs...)
end

# ── density! ─────────────────────────────────────────────────────────────────
"""
    density!(ax, values; npoints = 200, bandwidth, boundary, weights, offset, direction = :x, ...)

Kernel density estimate. `color = :x` or `:y` colors along that direction;
`strokearound` closes the outline.
"""
function density!(
    ax::Axis, values::AbstractVector{<:Real};
    npoints::Integer = 200,
    bandwidth = automatic,
    boundary = automatic,
    weights = automatic,
    offset::Real = 0.0,
    direction::Symbol = :x,
    color = nothing,
    strokecolor = nothing,
    strokewidth = nothing,
    strokearound::Bool = false,
    linestyle = automatic,
    label = "",
    kwargs...,
)
    st = _style(ax, :Density; kwargs...)
    along = color === :x || color === :y
    _cycle!(ax, :Density, st, color isa Unset)
    horizontal = _is_y_direction(direction)
    gx, d = _kde(_f64vec(values), _weights(weights), Int64(npoints), _boundary(boundary), _or(bandwidth, NaN))
    off = Float64(offset)
    gy = Float64[off + v for v in d]
    sc = _faded(_strokecolor(ax, :Density, st, strokecolor), st.cmap.alpha)
    sw = _strokewidth(ax, :Density, strokewidth)
    dash = _dash(ax, :Density, st, linestyle)
    if along
        # Colors vary over the surface: a band with one value per vertex.
        across = (color === :y) != horizontal
        zs = across ? vcat(zeros(Float64, length(d)), d) : gx
        base = fill(off, length(gx))
        c, cols = _plot_colors!(ax, :Density, true, st, zs)
        p = _add_band!(ax, st, gx, base, gy, c, cols, CLEAR, 0.0, horizontal, _label!(st, label))
        sw > 0.0 && _add_lines!(
            ax, horizontal ? gy : gx, horizontal ? gx : gy, copy_style(st), sc, RGBA4[], sw, dash, "",
        )
        return p
    end
    c = _plot_colors!(ax, :Density, true, st, _or_clear(color))[1]
    push!(
        ax.filledcurves,
        FilledCurve(gx, gy, off, c, sc, sw, _label!(st, label), horizontal, strokearound, dash, st),
    )
    _push_plot!(ax, PLOT_FILLEDCURVE, Int64(length(ax.filledcurves)))
    return ax.filledcurves[end]
end
_or_clear(c) = c
_or_clear(c::AbstractVector) = first(c)

# ── crossbar! ────────────────────────────────────────────────────────────────
function _add_crossbars!(
    ax, st::PlotStyle, x::Vector{Float64}, w::Float64, y::Vector{Float64}, lo::Vector{Float64},
    hi::Vector{Float64}, nlo::Vector{Float64}, nhi::Vector{Float64}, notchwidth::Float64,
    vertical::Bool, color::RGBA4, colors::Vector{RGBA4}, sc::RGBA4, sw::Float64,
    sdash::DashSpec, show_mid::Bool, midcolor::RGBA4, midwidth::Float64, middash::DashSpec,
    label::String, midcap::Int64 = Int64(-1), midcolors::Vector{RGBA4} = RGBA4[],
)
    parts = Int64(length(ax.plot_order))
    starts, xs, ys = Int64[], Float64[], Float64[]
    mx, my = Float64[], Float64[]
    h = 0.5 * w
    notch = !isempty(nlo)
    for i in eachindex(x)
        m = notch ? h * notchwidth : h
        if notch
            push!(starts, Int64(length(xs) + 1))
            for (dx, v) in (
                    (-h, lo[i]), (h, lo[i]), (h, nlo[i]), (m, y[i]), (h, nhi[i]), (h, hi[i]),
                    (-h, hi[i]), (-h, nhi[i]), (-m, y[i]), (-h, nlo[i]),
                )
                push!(xs, vertical ? x[i] + dx : v)
                push!(ys, vertical ? v : x[i] + dx)
            end
        else
            _push_box!(starts, xs, ys, x[i] - h, x[i] + h, lo[i], hi[i], !vertical)
        end
        for dx in (-m, m)
            push!(mx, vertical ? x[i] + dx : y[i])
            push!(my, vertical ? y[i] : x[i] + dx)
        end
    end
    p = _add_poly!(ax, starts, xs, ys, st, color, colors, sc, sw, sdash, label, true)
    if show_mid
        mid = copy_style(st)
        midcap < 0 || (mid.linecap = midcap)
        _add_segments!(ax, mx, my, mid, midcolor, _per_segment(midcolors, 2 * length(x)), midwidth, middash, "")
    end
    return _link!(ax, parts, p)
end

"""
    crossbar!(ax, x, y, ymin, ymax; notchmin, notchmax, show_notch, width, dodge, ...)

Boxes from `ymin` to `ymax` with a line at `y`.
"""
function crossbar!(
    ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real},
    ymin::AbstractVector{<:Real}, ymax::AbstractVector{<:Real};
    color = nothing,
    width = automatic,
    gap::Real = 0.2,
    dodge = automatic,
    n_dodge = automatic,
    dodge_gap::Real = 0.03,
    orientation::Symbol = :vertical,
    show_notch::Bool = false,
    notchmin = automatic,
    notchmax = automatic,
    notchwidth::Real = 0.5,
    strokecolor = nothing,
    strokewidth = nothing,
    strokestyle = automatic,
    show_midline::Bool = true,
    midlinecolor = automatic,
    midlinewidth = nothing,
    midlinestyle = automatic,
    midlinecap = nothing,
    strokejoinstyle = nothing,
    strokemiterlimit = nothing,
    label = "",
    kwargs...,
)
    st = _style(ax, :CrossBar; joinstyle = strokejoinstyle, miter_limit = strokemiterlimit, kwargs...)
    _cycle!(ax, :CrossBar, st, color isa Unset)
    c, cols = _plot_colors!(ax, :CrossBar, true, st, color)
    xs, w = _dodged(
        _f64vec(x), _or(width, 1.0), Float64(gap), _ints(dodge), _int_or_zero(n_dodge),
        Float64(dodge_gap),
    )
    notched = show_notch && !(notchmin isa Unset) && !(notchmax isa Unset)
    sc, sw = _outline!(ax, :CrossBar, st, strokecolor, strokewidth)
    # The middle line takes the color of the outline, but does not fade with it.
    mc, mcs = midlinecolor isa Unset ?
        _part_colors(ax, :CrossBar, :strokecolor, st, strokecolor, getfield(ax, :theme).patchstrokecolor) :
        _part_colors(ax, :CrossBar, :midlinecolor, st, midlinecolor, sc)
    return _add_crossbars!(
        ax, st, xs, w, _f64vec(y), _f64vec(ymin), _f64vec(ymax),
        notched ? _weights(notchmin) : Float64[], notched ? _weights(notchmax) : Float64[],
        Float64(notchwidth), _is_vertical(orientation), c, cols, sc, sw, _dash(ax, :CrossBar, st, strokestyle),
        show_midline, mc,
        _num(ax, :CrossBar, :midlinewidth, midlinewidth, getfield(ax, :theme).linewidth),
        _dash(ax, :CrossBar, st, midlinestyle), _label!(st, label), _cap_or(midlinecap, -1),
        mcs,
    )
end

# ── boxplot! ─────────────────────────────────────────────────────────────────
_cap_or(::Unset, default::Integer)::Int64 = Int64(default)
_cap_or(v, default::Integer)::Int64 = attr_convert(Val{:Count2}(), v)
"Colors per group from one color per value."
_group_colors(cols::Vector{RGBA4}, groups::Vector{Vector{Int64}})::Vector{RGBA4} =
    isempty(cols) ? RGBA4[] : RGBA4[cols[g[1]] for g in groups]

"""
    boxplot!(ax, categories, values; range = 1.5, show_notch, weights, dodge, whiskerwidth, ...)

Boxes from the first to the third quartile with the median; whiskers reach the most
extreme values within `range` box lengths and the rest is drawn as outliers.
"""
function boxplot!(
    ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real};
    color = nothing,
    weights = automatic,
    range::Real = 1.5,
    width = automatic,
    gap::Real = 0.2,
    dodge = automatic,
    n_dodge = automatic,
    dodge_gap::Real = 0.03,
    orientation::Symbol = :vertical,
    show_notch::Bool = false,
    notchwidth::Real = 0.5,
    show_outliers::Bool = true,
    marker = nothing,
    markersize = nothing,
    outliercolor = automatic,
    outlierstrokecolor = nothing,
    outlierstrokewidth = nothing,
    show_median::Bool = true,
    mediancolor = nothing,
    medianlinewidth = nothing,
    medianlinestyle = automatic,
    whiskerwidth = 0.0,
    whiskercolor = nothing,
    whiskerlinewidth = nothing,
    whiskerlinestyle = automatic,
    whiskerlinecap = nothing,
    medianlinecap = nothing,
    midlinestyle = nothing, # listed by Makie, but it draws `medianlinestyle`
    midlinecap = nothing,
    strokejoinstyle = nothing,
    strokemiterlimit = nothing,
    strokecolor = nothing,
    strokewidth = nothing,
    strokestyle = automatic,
    label = "",
    kwargs...,
)
    parts = Int64(length(ax.plot_order))
    st = _style(ax, :BoxPlot; joinstyle = strokejoinstyle, miter_limit = strokemiterlimit, kwargs...)
    _cycle!(ax, :BoxPlot, st, color isa Unset)
    c, cols = _plot_colors!(ax, :BoxPlot, true, st, color)
    ys = _f64vec(y)
    ws = _weights(weights)
    xs, w = _dodged(
        _f64vec(x), _or(width, 1.0), Float64(gap), _ints(dodge), _int_or_zero(n_dodge),
        Float64(dodge_gap),
    )
    vertical = _is_vertical(orientation)
    centers = _sorted_unique(xs)
    groups = Vector{Int64}[_members(xs, g) for g in centers]
    ww = (whiskerwidth === :match ? 1.0 : Float64(whiskerwidth)) * w
    med, q1s, q3s = Float64[], Float64[], Float64[]
    nlo, nhi = Float64[], Float64[]
    ox, oy, ocols = Float64[], Float64[], RGBA4[]
    full = copy_style(st) # Makie does not fade the outliers
    full.cmap = _with_fields(st.cmap, (; alpha = 1.0))
    dot, dots_each = _plot_colors!(ax, :BoxPlot, true, full, color)
    sx, sy = Float64[], Float64[]
    function seg!(a, b, u, v)
        push!(sx, vertical ? a : b)
        push!(sy, vertical ? b : a)
        push!(sx, vertical ? u : v)
        push!(sy, vertical ? v : u)
        return nothing
    end
    for (k, idx) in enumerate(groups)
        g = centers[k]
        vals = _pick(ys, idx)
        wi = _pick(ws, idx)
        q1, q2, q3 = _quantile(vals, wi, 0.25), _quantile(vals, wi, 0.5), _quantile(vals, wi, 0.75)
        push!(med, q2)
        push!(q1s, q1)
        push!(q3s, q3)
        lo, hi = _extrema_finite(vals)
        if range != 0
            limit = Float64(range) * (q3 - q1)
            lo, hi = Inf, -Inf
            for i in idx
                v = ys[i]
                if v < q1 - limit || v > q3 + limit
                    show_outliers || continue
                    push!(ox, vertical ? g : v)
                    push!(oy, vertical ? v : g)
                    isempty(dots_each) || push!(ocols, dots_each[i])
                else
                    lo = min(lo, v)
                    hi = max(hi, v)
                end
            end
        end
        if show_notch
            nh = 1.58 * (q3 - q1) / sqrt(Float64(length(vals)))
            push!(nlo, q2 - nh)
            push!(nhi, q2 + nh)
        end
        seg!(g, q1, g, lo)
        seg!(g - 0.5 * ww, lo, g + 0.5 * ww, lo)
        seg!(g, q3, g, hi)
        seg!(g + 0.5 * ww, hi, g - 0.5 * ww, hi)
    end
    th = getfield(ax, :theme)
    dots = copy_style(st)
    if outliercolor isa Unset
        oc = dot
    else
        oc, ocols = _part_colors(ax, :BoxPlot, :outliercolor, st, outliercolor, c)
    end
    ms, mss, msy = _marker_sizes(ax, :BoxPlot, markersize)
    if !isempty(ox)
        d = _add_scatter!(
            ax, ox, oy, dots, oc, ocols, ms, mss, _mark(ax, :BoxPlot, st, marker),
            _marker_outline!(ax, :BoxPlot, dots, outlierstrokecolor, outlierstrokewidth, :outlierstrokecolor, :outlierstrokewidth)...,
            "",
        )
        d.sizes_y = msy
    end
    whiskers = copy_style(st)
    whiskers.linecap = _cap_or(whiskerlinecap, st.linecap)
    _add_segments!(
        ax, sx, sy, whiskers, _part_color(ax, :BoxPlot, :whiskercolor, st, whiskercolor, th.linecolor),
        RGBA4[], _num(ax, :BoxPlot, :whiskerlinewidth, whiskerlinewidth, th.linewidth),
        _dash(ax, :BoxPlot, st, whiskerlinestyle), "",
    )
    mc, mcs = _part_colors(ax, :BoxPlot, :mediancolor, st, mediancolor, th.linecolor)
    p = _add_crossbars!(
        ax, st, centers, w, med, q1s, q3s, nlo, nhi, Float64(notchwidth), vertical, c,
        _group_colors(cols, groups), _outline!(ax, :BoxPlot, st, strokecolor, strokewidth)...,
        _dash(ax, :BoxPlot, st, strokestyle), show_median, mc,
        _num(ax, :BoxPlot, :medianlinewidth, medianlinewidth, th.linewidth),
        _dash(ax, :BoxPlot, st, medianlinestyle), _label!(st, label), _cap_or(medianlinecap, -1), mcs,
    )
    return _link!(ax, parts, p)
end

# ── violin! ──────────────────────────────────────────────────────────────────
_side_codes(s::Symbol, n::Integer)::Vector{Int64} = fill(_side_code(s), n)
_side_codes(v::AbstractVector{Symbol}, ::Integer)::Vector{Int64} = Int64[_side_code(s) for s in v]
_side_code(s::Symbol)::Int64 =
    s === :left ? Int64(-1) : s === :right ? Int64(1) : s === :both ? Int64(0) :
    error(_msg("Invalid side :", s, ", only :left, :right or :both are allowed."))

"""
    violin!(ax, categories, values; side = :both, scale = :area, show_median, dodge, ...)

Mirrored density curves per category. `scale` is `:area`, `:count` or `:width`.
"""
function violin!(
    ax::Axis, x::AbstractVector{<:Real}, y::AbstractVector{<:Real};
    color = nothing,
    npoints::Integer = 200,
    boundary = automatic,
    bandwidth = automatic,
    weights = automatic,
    side = :both,
    scale::Symbol = :area,
    datalimits = (-Inf, Inf),
    max_density = automatic,
    width = automatic,
    gap::Real = 0.2,
    dodge = automatic,
    n_dodge = automatic,
    dodge_gap::Real = 0.03,
    orientation::Symbol = :vertical,
    show_median::Bool = false,
    mediancolor = nothing,
    medianlinewidth = nothing,
    strokecolor = nothing,
    strokewidth = nothing,
    label = "",
    kwargs...,
)
    parts = Int64(length(ax.plot_order))
    scale === :area || scale === :count || scale === :width || error(_msg("Invalid scale type: ", scale))
    st = _style(ax, :Violin; kwargs...)
    _cycle!(ax, :Violin, st, color isa Unset)
    c, cols = _plot_colors!(ax, :Violin, true, st, color)
    ys = _f64vec(y)
    ws = _weights(weights)
    xs, w = _dodged(
        _f64vec(x), _or(width, 1.0), Float64(gap), _ints(dodge), _int_or_zero(n_dodge),
        Float64(dodge_gap),
    )
    sides = _side_codes(side, length(xs))
    vertical = _is_vertical(orientation)
    groups, grids, dens = Vector{Int64}[], Vector{Float64}[], Vector{Float64}[]
    peak = 0.0
    for g in _sorted_unique(xs), s in Int64(-1):Int64(1)
        idx = Int64[i for i in eachindex(xs) if xs[i] == g && sides[i] == s]
        isempty(idx) && continue
        vals = _pick(ys, idx)
        kx0, kd0 = _kde(vals, _pick(ws, idx), Int64(npoints), _boundary(boundary), _or(bandwidth, NaN))
        l1, l2 = datalimits isa Function ? datalimits(vals) : datalimits
        keep = Int64[i for i in eachindex(kx0) if l1 <= kx0[i] <= l2]
        kx, kd = _pick(kx0, keep), _pick(kd0, keep)
        amount = scale === :count ? Float64(length(idx)) : 1.0
        for v in kd
            peak = max(peak, v * amount)
        end
        push!(groups, idx)
        push!(grids, kx)
        push!(dens, kd)
    end
    top = _or(max_density, peak)
    starts, px, py = Int64[], Float64[], Float64[]
    mx, my = Float64[], Float64[]
    pt!(vx, vy, a, b) = (push!(vx, vertical ? a : b); push!(vy, vertical ? b : a); nothing)
    for (k, idx) in enumerate(groups)
        g, s = xs[idx[1]], sides[idx[1]]
        kx, kd = grids[k], dens[k]
        isempty(kx) && continue
        f = 0.5 * w / top
        if scale === :count
            f *= Float64(length(idx))
        elseif scale === :width
            f = 0.5 * w / _extrema_finite(kd)[2]
        end
        push!(starts, Int64(length(px) + 1))
        pt!(px, py, g, kx[1])
        if s >= 0
            for i in eachindex(kx)
                pt!(px, py, g + kd[i] * f, kx[i])
            end
            pt!(px, py, g, kx[end])
        end
        if s <= 0
            s < 0 && pt!(px, py, g, kx[end])
            for i in length(kx):-1:1
                pt!(px, py, g - kd[i] * f, kx[i])
            end
        end
        show_median || continue
        m = _quantile7(_pick(ys, idx), 0.5)
        i = 2
        while i < length(kx) && kx[i] <= m
            i += 1
        end
        t = (m - kx[i - 1]) / (kx[i] - kx[i - 1])
        d = (kd[i - 1] + t * (kd[i] - kd[i - 1])) * f
        pt!(mx, my, s == 1 ? g : g - d, m)
        pt!(mx, my, s == -1 ? g : g + d, m)
    end
    p = _add_poly!(
        ax, starts, px, py, st, c, _group_colors(cols, groups),
        _strokecolor(ax, :Violin, st, strokecolor), _strokewidth(ax, :Violin, strokewidth), SOLID,
        _label!(st, label), true,
    )
    mc, mcs = _part_colors(ax, :Violin, :mediancolor, st, mediancolor, getfield(ax, :theme).linecolor)
    show_median && _add_segments!(
        ax, mx, my, copy_style(st), mc, _per_segment(mcs, length(mx)),
        _num(ax, :Violin, :medianlinewidth, medianlinewidth, getfield(ax, :theme).linewidth),
        SOLID, "",
    )
    return _link!(ax, parts, p)
end

# ── ecdfplot! / qqplot! / qqnorm! ────────────────────────────────────────────
"""
    ecdfplot!(ax, values; npoints = 10_000, weights, ...)

Empirical cumulative distribution function, drawn as steps.
"""
function ecdfplot!(
    ax::Axis, values::AbstractVector{<:Real}; npoints::Integer = 10_000, weights = automatic,
    kwargs...,
)
    vals = _f64vec(values)
    w = _weights(weights)
    order = sortperm(vals)
    total = isempty(w) ? Float64(length(vals)) : 0.0
    for v in w
        total += v
    end
    x, y = Float64[], Float64[]
    acc = 0.0
    for i in order
        acc += isempty(w) ? 1.0 : w[i]
        if !isempty(x) && x[end] == vals[i]
            y[end] = acc / total
        else
            push!(x, vals[i])
            push!(y, acc / total)
        end
    end
    n = Int64(npoints)
    if length(vals) > n > 1
        fx = Float64[x[1] + (x[end] - x[1]) * Float64(k) / Float64(n - 1) for k in 0:(n - 1)]
        fy = Vector{Float64}(undef, n)
        j = 1
        for k in 1:n
            while j < length(x) && x[j + 1] <= fx[k]
                j += 1
            end
            fy[k] = y[j]
        end
        x, y = fx, fy
    end
    if !isempty(x)
        pushfirst!(x, x[1])
        pushfirst!(y, 0.0)
    end
    return _stairs!(ax, :ECDFPlot, x, y; step = :post, kwargs...)
end
