# Tick finding for one axis dimension — port of the `get_ticks` /
# `get_minor_tickvalues` methods in Makie v0.24.17 src/makielayout/lineaxis.jl.
# License: MIT (see VENDORED.md).
#
# Upstream dispatches on (locator, scale, formatter) types; the closed-world
# version branches on `TickSpec.mode` and `ScaleSpec.code`.

const AxisTickResult = Tuple{Vector{Float64}, Vector{TickLabel}}

_plain_ticklabels(strings::Vector{String})::Vector{TickLabel} =
    TickLabel[TickLabel(s, "") for s in strings]

"Apply an explicit tickformat, or Makie's automatic label style."
function _format_ticks(fmt::TickFormat, values::Vector{Float64})::Vector{TickLabel}
    fmt.mode == FORMAT_AUTO && return format_ticks_auto(values)
    fmt.mode == FORMAT_HOST && return _plain_ticklabels(_host_labels(fmt.precision, values, DIM_NUMBER))
    fmt.mode == FORMAT_DATE && error("a tick format for numbers needs one `{...}` placeholder")
    out = TickLabel[]
    for v in values
        body = fmt.precision >= 0 ? _write_fixed(v, fmt.precision) :
            format_ticks_plain(Float64[v]; minus_sign = false)[1]
        push!(out, TickLabel(_cat(_cat(fmt.prefix, body), fmt.suffix), ""))
    end
    return out
end

function _wilkinson(k::Int64, kmin::Int64, kmax::Int64, lo::Float64, hi::Float64)
    return optimize_ticks(
        lo,
        hi;
        k_min = kmin,
        k_max = kmax,
        k_ideal = k,
        extend_ticks = false,
        strict_span = true,
    )[1]
end

"Tick values of a scale-agnostic locator on `lo..hi`."
function _linear_tickvalues(t::TickSpec, lo::Float64, hi::Float64)::Vector{Float64}
    # The searches below never end on an empty range, such as `xlims!(ax, nothing, 0)` with data above 0.
    hi > lo || return Float64[]
    if t.mode == TICKS_LINEAR
        return locateticks(lo, hi, t.n_ideal)
    elseif t.mode == TICKS_VALUES || t.mode == TICKS_VALUES_LABELS
        return t.values
    elseif t.mode == TICKS_WILKINSON
        return _wilkinson(t.n_ideal, t.k_min, t.k_max, lo, hi)
    end
    return wilkinson_ticks_default(lo, hi)
end

_logbase(s::ScaleSpec)::String = s.code == SCALE_LOG2 ? "2" : s.code == SCALE_LOG ? "e" : "10"

"Ticks and labels for `spec` between data limits `lo` and `hi`."
function _axis_ticks(
    spec::TickSpec,
    fmt::TickFormat,
    scale::ScaleSpec,
    lo::Float64,
    hi::Float64,
)::AxisTickResult
    mode = spec.mode
    spec.unit.info.family == UNIT_NONE || return _unit_ticks(spec, fmt, scale, lo, hi)
    if mode == TICKS_VALUES_LABELS && !spec.log
        return (spec.values, _plain_ticklabels(spec.labels))
    elseif mode == TICKS_DATES || mode == TICKS_TIMES
        return _date_ticks(spec.n_ideal, fmt, lo, hi, mode == TICKS_TIMES)
    elseif mode == TICKS_MULTIPLES
        return _multiples_ticks(spec, lo, hi)
    elseif mode == TICKS_ANGULAR
        return _angular_ticks(spec, lo, hi)
    elseif _is_log(scale) && (mode == TICKS_AUTO || spec.log)
        return _log_ticks(spec, fmt, scale, lo, hi)
    elseif (scale.code == SCALE_PSEUDOLOG10 || scale.code == SCALE_SYMLOG10) &&
            (mode == TICKS_AUTO || mode == TICKS_DECADES)
        return _decade_ticks(spec, fmt, scale, lo, hi)
    end
    values = _linear_tickvalues(spec, lo, hi)
    return (values, _format_ticks(fmt, values))
end

"Ticks on an identity scale with automatic labels."
_plain_axis_ticks(lo::Float64, hi::Float64, spec::TickSpec)::AxisTickResult =
    _axis_ticks(spec, TickFormat(FORMAT_AUTO, "", Int64(-1), ""), IDENTITY_SCALE, lo, hi)

# `LogTicks`: locate on log-transformed limits, label with the exponent.
function _log_ticks(
    spec::TickSpec,
    fmt::TickFormat,
    scale::ScaleSpec,
    lo::Float64,
    hi::Float64,
)::AxisTickResult
    exponents = _linear_tickvalues(spec, _apply_scale(scale, lo), _apply_scale(scale, hi))
    values = Float64[_inv_scale(scale, e) for e in exponents]
    fmt.mode == FORMAT_AUTO || return (values, _format_ticks(fmt, values))
    base = _logbase(scale)
    labels = TickLabel[TickLabel(base, s) for s in format_ticks_plain(exponents)]
    return (values, labels)
end

function _multiples_ticks(spec::TickSpec, lo::Float64, hi::Float64)::AxisTickResult
    multiples = locateticks(lo / spec.factor, hi / spec.factor, spec.n_ideal)
    strings = format_ticks_plain(multiples)
    values = Float64[]
    labels = TickLabel[]
    for i in eachindex(multiples)
        push!(values, multiples[i] * spec.factor)
        text = spec.strip_zero && multiples[i] == 0.0 ? "0" : _cat(strings[i], spec.suffix)
        push!(labels, TickLabel(text, ""))
    end
    return (values, labels)
end

# (2, 3, 5, 10, 15, 30, 45, 60, 90, 120) degrees
const _ANGULAR_STEPS = (
    0.03490658503988659, 0.05235987755982989, 0.08726646259971647, 0.17453292519943295,
    0.2617993877991494, 0.5235987755982988, 0.7853981633974483, 1.0471975511965976,
    1.5707963267948966, 2.0943951023931953,
)

function _angular_ticks(spec::TickSpec, lo::Float64, hi::Float64)::AxisTickResult
    delta = hi - lo
    step = delta / max(2.0, min(9.0, 3.8 * delta + 4.0)) # upstream's default n_ideal
    values = Float64[]
    vmin, vmax = lo, hi
    if delta >= 0.05
        best = 0.017453292519943295 # 1 degree
        for option in _ANGULAR_STEPS
            (step - option)^2 < (step - best)^2 && (best = option)
        end
        k0 = Int64(ceil(lo / best - 1.0e-6))
        k1 = Int64(floor(hi / best + 1.0e-6))
        vmin, vmax = Float64(k0) * best, Float64(k1) * best
        for k in k0:k1
            push!(values, Float64(k) * best)
        end
    else
        s = 360.0 / (2.0 * pi)
        for v in locateticks(s * lo, s * hi, 3)
            push!(values, v / s)
        end
    end
    # Round so 179.99999999999997 is not labelled 179, keeping significant digits.
    digits = Int64(ceil(log10(1000.0 * max(abs(vmin), abs(vmax)) / delta)))
    scaled = Float64[_round_sigdigits(v * spec.factor, digits) for v in values]
    labels = TickLabel[TickLabel(_cat(s, spec.suffix), "") for s in format_ticks_plain(scaled)]
    return (values, labels)
end

function _round_sigdigits(x::Float64, digits::Int64)::Float64
    (x == 0.0 || !isfinite(x)) && return x
    e = digits - 1 - Int64(floor(log10(abs(x))))
    p = _pow10_f64(abs(e))
    return e >= 0 ? round(x * p) / p : round(x / p) * p
end

# ── Decade ticks for pseudolog10 / Symlog10 ──────────────────────────────────
function _decade_ticks(
    spec::TickSpec,
    fmt::TickFormat,
    scale::ScaleSpec,
    lo::Float64,
    hi::Float64,
)::AxisTickResult
    kmin_pos = Int64(0)
    kmin_neg = Int64(0)
    linear = false
    if scale.code == SCALE_SYMLOG10
        linear = scale.a <= lo && hi <= scale.b
        kmin_pos = max(Int64(0), Int64(ceil(log10(scale.b))))
        kmin_neg = max(Int64(0), Int64(ceil(log10(-scale.a))))
    end
    values = linear ? Float64[] : _decade_values(lo, hi, spec.n_ideal, kmin_pos, kmin_neg)
    nonzero = 0
    for v in values
        v == 0.0 || (nonzero += 1)
    end
    if nonzero < 2 # no usable decades in view
        values = wilkinson_ticks_default(lo, hi)
        return (values, _format_ticks(fmt, values))
    end
    fmt.mode == FORMAT_AUTO || return (values, _format_ticks(fmt, values))
    labels = TickLabel[]
    for v in values
        if v == 0.0
            push!(labels, TickLabel("0", ""))
        else
            k = Int64(round(log10(abs(v))))
            push!(labels, TickLabel(v < 0.0 ? _cat(MINUS_SIGN, "10") : "10", string(k)))
        end
    end
    return (values, labels)
end

"Largest decade exponent with `10^k <= v`, or -1 below `10^kmin`."
_max_decade(v::Float64, kmin::Int64)::Int64 =
    v >= _pow10_f64(kmin) ? Int64(floor(log10(v))) : Int64(-1)

function _decade_values(
    lo::Float64,
    hi::Float64,
    n_ideal::Int64,
    kmin_pos::Int64,
    kmin_neg::Int64,
)::Vector{Float64}
    kmax_pos = _max_decade(hi, kmin_pos)
    kmax_neg = _max_decade(-lo, kmin_neg)
    if lo <= 0.0 <= hi
        # ±1 would crowd the zero tick, so zero-anchored decades start at 10.
        return _decades_around_zero(
            n_ideal, max(kmin_pos, Int64(1)), max(kmin_neg, Int64(1)), kmax_pos, kmax_neg,
        )
    elseif lo > 0.0
        return _decades_one_sided(lo, hi, n_ideal, kmin_pos, kmax_pos, 1.0)
    end
    return _decades_one_sided(-hi, -lo, n_ideal, kmin_neg, kmax_neg, -1.0)
end

"Closest count to `n_ideal` wins, then larger reach, then more ticks."
_better_stride(d, reach, count, best_d, best_reach, best_count) =
    d < best_d || (d == best_d && reach > best_reach) ||
    (d == best_d && reach == best_reach && count > best_count)

function _decades_around_zero(
    n_ideal::Int64,
    kmin_pos::Int64,
    kmin_neg::Int64,
    kmax_pos::Int64,
    kmax_neg::Int64,
)::Vector{Float64}
    has_pos = kmax_pos >= kmin_pos
    has_neg = kmax_neg >= kmin_neg
    (has_pos || has_neg) || return Float64[]
    smin = max(has_pos ? kmin_pos : Int64(1), has_neg ? kmin_neg : Int64(1))
    kmax = max(kmax_pos, kmax_neg)
    best_s, best_count, best_reach, best_d = Int64(0), Int64(-1), Int64(-1), typemax(Int64)
    for s in smin:kmax
        count, reach = Int64(1), Int64(0)
        k = s
        while k <= kmax
            k <= kmax_pos && (count += 1; reach = max(reach, k))
            k <= kmax_neg && (count += 1; reach = max(reach, k))
            k += s
        end
        d = abs(count - n_ideal)
        if _better_stride(d, reach, count, best_d, best_reach, best_count)
            best_s, best_count, best_reach, best_d = s, count, reach, d
        end
    end
    best_s == 0 && return Float64[]
    # Emit in ascending order: negative decades (largest first), zero, positive.
    ticks = Float64[]
    k = best_s * div(kmax, best_s)
    while k >= best_s
        k <= kmax_neg && push!(ticks, -_pow10_f64(k))
        k -= best_s
    end
    push!(ticks, 0.0)
    k = best_s
    while k <= kmax
        k <= kmax_pos && push!(ticks, _pow10_f64(k))
        k += best_s
    end
    return ticks
end

function _decades_one_sided(
    lo::Float64,
    hi::Float64,
    n_ideal::Int64,
    kmin_side::Int64,
    kmax_side::Int64,
    side::Float64,
)::Vector{Float64}
    kmin = max(kmin_side, Int64(ceil(log10(lo))))
    kmax = min(kmax_side, Int64(floor(log10(hi))))
    span = kmax - kmin
    span < 1 && return Float64[]
    best_s, best_count, best_reach, best_d =
        Int64(1), span + 1, kmax, abs(span + 1 - n_ideal)
    for s in Int64(2):span
        count = div(span, s) + 1
        reach = kmin + s * (count - 1)
        d = abs(count - n_ideal)
        if _better_stride(d, reach, count, best_d, best_reach, best_count)
            best_s, best_count, best_reach, best_d = s, count, reach, d
        end
    end
    ticks = Float64[]
    for i in 0:(best_count - 1)
        j = side > 0.0 ? i : best_count - 1 - i
        push!(ticks, side * _pow10_f64(kmin + best_s * j))
    end
    return ticks
end

# ── Minor ticks ──────────────────────────────────────────────────────────────
"`n - 1` evenly spaced values between each pair of adjacent majors."
function _minor_positions(majors::Vector{Float64}, n::Int64)::Vector{Float64}
    out = Float64[]
    n >= 2 || return out
    for i in 1:(length(majors) - 1)
        step = (majors[i + 1] - majors[i]) / Float64(n)
        v = majors[i]
        for _ in 1:(n - 1)
            v += step
            push!(out, v)
        end
    end
    return out
end

"Minor tick values within `lo..hi`; mirrored specs continue past the outer majors."
function _minor_tickvalues(
    spec::MinorTickSpec,
    scale::ScaleSpec,
    majors::Vector{Float64},
    lo::Float64,
    hi::Float64,
)::Vector{Float64}
    candidates = spec.values
    if spec.n >= 2
        length(majors) < 2 && return Float64[]
        candidates = _minor_positions(majors, spec.n)
        if spec.mirror
            # On log scales the edge interval is one major step in log space.
            first_step = majors[2] - majors[1]
            last_step = majors[end] - majors[end - 1]
            if _is_log(scale)
                s1, s2 = _apply_scale(scale, majors[1]), _apply_scale(scale, majors[2])
                first_step = majors[1] - _inv_scale(scale, 2.0 * s1 - s2)
                e1 = _apply_scale(scale, majors[end - 1])
                e2 = _apply_scale(scale, majors[end])
                last_step = _inv_scale(scale, 2.0 * e2 - e1) - majors[end]
            end
            _push_steps!(candidates, majors[1], -first_step / Float64(spec.n), lo, hi)
            _push_steps!(candidates, majors[end], last_step / Float64(spec.n), lo, hi)
        end
    end
    out = Float64[]
    for v in candidates
        _within_limits(v, lo, hi) && push!(out, v)
    end
    return out
end

function _push_steps!(out::Vector{Float64}, from::Float64, step::Float64, lo::Float64, hi::Float64)
    (step == 0.0 || !isfinite(step)) && return nothing
    k = 1
    v = from + step
    while _within_limits(v, lo, hi)
        push!(out, v)
        k += 1
        v = from + Float64(k) * step
    end
    return nothing
end
