# `datashader!`: many points counted per pixel (Makie v0.24.17 src/basic_recipes/datashader.jl).
# License: MIT (see VENDORED.md).
#
# The points are counted while the figure is drawn, when the size and limits of the axis are known,
# so millions of points become one picture.

for (T, code) in ((:AggCount, :AGG_COUNT), (:AggSum, :AGG_SUM), (:AggMean, :AGG_MEAN))
    @eval begin
        struct $T{E} end
        $T() = $T{Float64}()
        _agg_code(::$T)::Int64 = $code
    end
end
"What `datashader!` keeps per pixel: `AggCount()`, `AggAny()`, or `AggSum()` and `AggMean()` of a third coordinate."
struct AggAny end
_agg_code(::AggAny)::Int64 = AGG_ANY
struct AggThreads end
struct AggSerial end

const SHADE_PLAIN = Int64(0)
const SHADE_EQUALIZE = Int64(-1) # above 0: a function given by the user
"Spread values so that every color covers about the same number of pixels."
equalize_histogram(m::AbstractMatrix; nbins::Integer = 256) =
    reshape(_equalize(vec(Float64[Float64(v) for v in m]), Int64(nbins)), size(m))
function _bin_scale(n::Int64, width::Float64)::Float64
    width > 0.0 || return 0.0
    s = Float64(n) / width
    while s * width >= Float64(n)
        s = prevfloat(s)
    end
    return s
end
function _equalize(v::Vector{Float64}, nbins::Int64 = Int64(256))::Vector{Float64}
    lo, hi = Inf, -Inf
    for x in v
        isfinite(x) && ((lo, hi) = (min(lo, x), max(hi, x)))
    end
    lo < hi || return fill(1.0, length(v))
    s = _bin_scale(nbins, hi - lo)
    counts = zeros(Float64, nbins + 1)
    for x in v
        isfinite(x) && (counts[1 + Int64(floor(s * (x - lo)))] += 1.0)
    end
    for i in 2:(nbins + 1)
        counts[i] += counts[i - 1]
    end
    total = counts[end]
    out = Vector{Float64}(undef, length(v))
    for (i, x) in enumerate(v)
        if !isfinite(x)
            out[i] = NaN
            continue
        end
        p = s * (x - lo)
        b = Int64(floor(p))
        a, c = counts[b + 1] / total, counts[b + 2] / total
        out[i] = a + (c - a) * (p - Float64(b))
    end
    return out
end
@noinline _host_operation(i::Int64, v::Vector{Float64}, nx::Int64, ny::Int64)::Vector{Float64} =
    _flat(_HOST_VALUES[i](reshape(v, nx, ny)))
WasmTarget.@wasm_overlay @noinline _host_operation(i::Int64, v::Vector{Float64}, nx::Int64, ny::Int64)::Vector{Float64} = v

"Points per pixel, or what `agg` keeps instead."
function _aggregate(c::PointCloud, x0::Float64, x1::Float64, y0::Float64, y1::Float64, nx::Int64, ny::Int64)::Vector{Float64}
    n = nx * ny
    mean = c.agg == AGG_MEAN
    out, counts = zeros(Float64, n), zeros(Float64, mean ? n : 0)
    sx, sy = _bin_scale(nx, x1 - x0), _bin_scale(ny, y1 - y0)
    weighted = mean || c.agg == AGG_SUM
    for i in eachindex(c.x)
        x, y = c.x[i], c.y[i]
        (x0 <= x <= x1 && y0 <= y <= y1) || continue
        k = 1 + Int64(floor(sx * (x - x0))) + nx * Int64(floor(sy * (y - y0)))
        out[k] = c.agg == AGG_ANY ? 1.0 : out[k] + (weighted ? c.z[i] : 1.0)
        mean && (counts[k] += 1.0)
    end
    mean && (for k in 1:n; out[k] /= counts[k]; end)
    return out
end
"The picture of a `datashader!` plot, at the size it has in the figure."
function _shaded(p::HeatmapPlot, t::AxisTransform)::HeatmapPlot
    c = p.shade[1]
    nx = max(Int64(round(t.rw / c.binsize)), Int64(1))
    ny = max(Int64(round(t.rh / c.binsize)), Int64(1))
    x0, x1, y0, y1 = t.xmin, t.xmin + t.xspan, t.ymin, t.ymin + t.yspan
    v = _aggregate(c, x0, x1, y0, y1, nx, ny)
    if !isempty(c.total) # one of several groups
        if length(p.shade) > 1
            all = copy(v)
            for k in 2:length(p.shade)
                all .+= _aggregate(p.shade[k], x0, x1, y0, y1, nx, ny)
            end
            c.total[1] = maximum(all)
        end
        most = log10(c.total[1] + 1.0)
        for k in eachindex(v)
            v[k] = most > 0.0 ? log10(v[k] + 1.0) / most : 0.0
        end
    else
        c.each == IDENTITY_SCALE || (for k in eachindex(v); v[k] = c.each == SCALE_LOG10 && v[k] == 0.0 ? -Inf : _apply_scale(c.each, v[k]); end)
        c.operation == SHADE_EQUALIZE && (v = _equalize(v))
        c.operation > 0 && (v = _host_operation(c.operation, v, nx, ny))
        # The logarithm of an empty pixel gets the lowest color.
        low = isnan(p.colorrange_min) ? Inf : p.colorrange_min
        for x in v
            isfinite(x) && (low = min(low, x))
        end
        for k in eachindex(v)
            v[k] == -Inf && (v[k] = low)
        end
    end
    return HeatmapPlot(
        Float64[x0, x1], Float64[y0, y1], v, nx, ny, p.colorrange_min, p.colorrange_max, p.colormap, p.interpolate,
        p.label, p.style, PointCloud[],
    )
end

"""
    datashader!(ax, points; agg = AggCount(), binsize = 1, operation, local_operation, colormap, ...)
    datashader!(ax, groups, points)

Shows how many points fall on each pixel. Works well for a million points and more. With `groups`
every group gets its own color. `operation` changes the whole picture and is `equalize_histogram`
by default; `local_operation` changes each value, for example `log10`.
"""
function datashader!(
    ax::Axis, points::AbstractVector; agg = AggCount(), binsize::Real = 1, operation::O = automatic,
    local_operation::L = identity, point_transform::T = identity, interpolate::Bool = false, label = "",
    method = nothing, async = nothing, show_timings = nothing, kwargs...,
) where {O, L, T}
    n = length(points)
    code = _agg_code(agg)
    x, y, z = Vector{Float64}(undef, n), Vector{Float64}(undef, n), Float64[]
    for i in 1:n
        q = point_transform(points[i])
        x[i], y[i] = Float64(q[1]), Float64(q[2])
        (code == AGG_SUM || code == AGG_MEAN) && push!(z, _third(q))
    end
    each = local_operation === identity ? IDENTITY_SCALE : local_operation === log10 ? ScaleSpec(SCALE_LOG10) :
        local_operation === sqrt ? ScaleSpec(SCALE_SQRT) : local_operation === pseudolog10 ? ScaleSpec(SCALE_PSEUDOLOG10) :
        ScaleSpec(SCALE_HOST, Float64(_host_number(local_operation)), 0.0, 0.0)
    whole = operation === automatic ? (local_operation === identity ? SHADE_EQUALIZE : SHADE_PLAIN) :
        operation === equalize_histogram ? SHADE_EQUALIZE : operation === identity ? SHADE_PLAIN : _host_number(operation)
    cloud = PointCloud(x, y, z, code, whole, each, Float64(binsize), Float64[])
    return _push_cloud!(ax, PointCloud[cloud], _style(ax, :Heatmap; kwargs...), interpolate, label)
end
_third(q)::Float64 = length(q) > 2 ? Float64(q[3]) : 0.0
function _push_cloud!(ax::Axis, clouds::Vector{PointCloud}, st::PlotStyle, interpolate::Bool, label)
    c = clouds[1]
    lo1, hi1, lo2, hi2 = Inf, -Inf, Inf, -Inf
    for i in eachindex(c.x)
        lo1, hi1 = min(lo1, c.x[i]), max(hi1, c.x[i])
        lo2, hi2 = min(lo2, c.y[i]), max(hi2, c.y[i])
    end
    push!(ax.heatmaps, HeatmapPlot(
        Float64[lo1, hi1], Float64[lo2, hi2], Float64[], Int64(1), Int64(1), st.cmap.lo, st.cmap.hi, st.cmap.spec,
        interpolate, _label!(st, label), st, clouds,
    ))
    _push_plot!(ax, PLOT_HEATMAP, Int64(length(ax.heatmaps)))
    return ax.heatmaps[end]
end
function datashader!(
    ax::Axis, groups::AbstractVector, points::AbstractVector; binsize::Real = 1, interpolate::Bool = true,
    method = nothing, async = nothing, show_timings = nothing, kwargs...,
)
    length(groups) == length(points) || error("datashader: each point needs a group")
    names = String[]
    of = Int64[]
    for g in groups
        s = string(g)
        k = 0
        for j in eachindex(names)
            names[j] == s && (k = j; break)
        end
        k == 0 && (push!(names, s); k = length(names))
        push!(of, k)
    end
    order = sortperm(names)
    total = Float64[0.0]
    clouds = PointCloud[
        PointCloud(
            Float64[Float64(points[i][1]) for i in eachindex(of) if of[i] == k],
            Float64[Float64(points[i][2]) for i in eachindex(of) if of[i] == k],
            Float64[], AGG_COUNT, SHADE_PLAIN, IDENTITY_SCALE, Float64(binsize), total,
        ) for k in order
    ]
    palette = wong_colors()
    for (j, k) in enumerate(order)
        c = palette[mod1(j, length(palette))]
        cmap = ColormapSpec(RGBA4[(c[1], c[2], c[3], 0.0), (c[1], c[2], c[3], c[4])], false, 1.0, false, false)
        st = _style(ax, :Heatmap; colormap = cmap, colorrange = (0.0, 1.0), kwargs...)
        _push_cloud!(ax, j == 1 ? clouds : PointCloud[clouds[j]], st, interpolate, names[k])
    end
    return ax.heatmaps[end]
end
function datashader!(ax::Axis, groups::AbstractDict; kwargs...)
    names, points = String[], NTuple{2, Float64}[]
    for (k, v) in groups, q in v
        push!(names, string(k))
        push!(points, (Float64(q[1]), Float64(q[2])))
    end
    return datashader!(ax, names, points; kwargs...)
end

# ── Large pictures ───────────────────────────────────────────────────────────
"""
    Resampler(matrix; max_resolution = 1024)

A smaller copy of a large matrix for `heatmap` and `image`, so that the page stays small.
"""
struct Resampler
    values::Matrix{Float64}
    size::NTuple{2, Int64}
end
function Resampler(m::AbstractMatrix{<:Real}; max_resolution = 1024, kwargs...)
    a, b = max_resolution isa Tuple ? max_resolution : max_resolution isa Real ? (max_resolution, max_resolution) : (1024, 1024)
    n1, n2 = size(m)
    k1, k2 = min(Int64(n1), Int64(a)), min(Int64(n2), Int64(b))
    out = Matrix{Float64}(undef, k1, k2)
    at(i::Int64, n::Int64, k::Int64) = k == 1 ? 1.0 : 1.0 + Float64(i - 1) * Float64(n - 1) / Float64(k - 1)
    for j in Int64(1):k2, i in Int64(1):k1
        x, y = at(i, Int64(n1), k1), at(j, Int64(n2), k2)
        i0, j0 = min(Int64(floor(x)), max(n1 - 1, 1)), min(Int64(floor(y)), max(n2 - 1, 1))
        i1, j1 = min(i0 + 1, n1), min(j0 + 1, n2)
        u, v = x - i0, y - j0
        p = u == 0.0 ? Float64(m[i0, j0]) : (1.0 - u) * m[i0, j0] + u * m[i1, j0]
        q = v == 0.0 ? 0.0 : u == 0.0 ? Float64(m[i0, j1]) : (1.0 - u) * m[i0, j1] + u * m[i1, j1]
        out[i, j] = v == 0.0 ? p : (1.0 - v) * p + v * q
    end
    return Resampler(out, (Int64(n1), Int64(n2)))
end
"The part of the axis a resampled picture covers."
_whole(n::Int64, k::Int64)::Vector{Float64} =
    Float64[0.5 + Float64(i) * Float64(n) / Float64(k) for i in 0:k]
heatmap!(ax::Axis, r::Resampler; kwargs...) =
    heatmap!(ax, _whole(r.size[1], Int64(size(r.values, 1))), _whole(r.size[2], Int64(size(r.values, 2))), r.values; kwargs...)
function heatmap!(ax::Axis, x, y, r::Resampler; kwargs...)
    span(v, k) = (e = _ends2(v isa AbstractVector ? extrema(v) : v); w = (Float64(e[2]) - Float64(e[1])) / k;
        Float64[Float64(e[1]) + w * i for i in 0:k])
    return heatmap!(ax, span(x, size(r.values, 1)), span(y, size(r.values, 2)), r.values; kwargs...)
end
image!(ax::Axis, r::Resampler; kwargs...) = image!(ax, (0, r.size[1]), (0, r.size[2]), r.values; kwargs...)
image!(ax::Axis, x, y, r::Resampler; kwargs...) = image!(ax, x, y, r.values; kwargs...)

export datashader, datashader!, AggCount, AggAny, AggSum, AggMean, AggThreads, AggSerial, Resampler, equalize_histogram
