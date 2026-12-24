# Data with units: `Day(3)`, and `5u"km"` when Unitful is loaded
# (Makie v0.24.17 src/dim-converts/unitful-integration.jl). License: MIT (see VENDORED.md).
#
# Upstream an axis converts all of its plots again when a new plot changes the best unit. Here the
# numbers stay in the unit of the first plot, and only the ticks and limits use the unit that is shown.

const UNIT_FIXED = Int64(1) # shown as given
const UNIT_LENGTH = Int64(2) # the axis picks a prefix
const UNIT_TIME = Int64(3) # the axis picks a unit from `_TIME_UNITS`

const _TIME_UNITS = (
    ("yr", 31557600.0, 1.0), ("wk", 604800.0, 1.0), ("d", 86400.0, 1.0), ("hr", 3600.0, 1.0),
    ("minute", 60.0, 1.0), ("s", 1.0, 1.0), ("ds", 1.0, 10.0), ("cs", 1.0, 100.0), ("ms", 1.0, 1.0e3),
    ("μs", 1.0, 1.0e6), ("ns", 1.0, 1.0e9), ("ps", 1.0, 1.0e12), ("fs", 1.0, 1.0e15), ("as", 1.0, 1.0e18),
    ("zs", 1.0, 1.0e21), ("ys", 1.0, 1.0e24),
)
const _PREFIXES = (
    ("y", -24), ("z", -21), ("a", -18), ("f", -15), ("p", -12), ("n", -9), ("μ", -6), ("m", -3), ("c", -2),
    ("d", -1), ("", 0), ("da", 1), ("h", 2), ("k", 3), ("M", 6), ("G", 9), ("T", 12), ("P", 15), ("E", 18),
    ("Z", 21), ("Y", 24),
)
_time_unit(label::String, num::Float64, den::Float64 = 1.0) =
    UnitInfo(UNIT_TIME, num, den, label, label, 1.0, Int64(1), "time")
_unit_info(::Type{Dates.Week}) = _time_unit("wk", 604800.0)
_unit_info(::Type{Dates.Day}) = _time_unit("d", 86400.0)
_unit_info(::Type{Dates.Hour}) = _time_unit("hr", 3600.0)
_unit_info(::Type{Dates.Minute}) = _time_unit("minute", 60.0)
_unit_info(::Type{Dates.Second}) = _time_unit("s", 1.0)
_unit_info(::Type{Dates.Millisecond}) = _time_unit("ms", 1.0, 1.0e3)
_unit_info(::Type{Dates.Microsecond}) = _time_unit("μs", 1.0, 1.0e6)
_unit_info(::Type{Dates.Nanosecond}) = _time_unit("ns", 1.0, 1.0e9)
_unit_value(d::Dates.Period)::Float64 = Float64(Dates.value(d))


"""
    UnitfulConversion(unit = automatic; units_in_label = true)

The unit of an axis: `Axis(f[1, 1]; dim1_conversion = WasmMakie.UnitfulConversion(u"m"))`.
`units_in_label = false` leaves the unit out of the tick labels.
"""
struct UnitfulConversion
    unit::UnitInfo
    on_ticks::Bool
end
UnitfulConversion(unit = automatic; units_in_label::Bool = true) = UnitfulConversion(_unit_of(unit), units_in_label)
_unit_of(::Automatic) = _NO_UNIT.info
_unit_of(T::Type{<:Dates.Period}) = _unit_info(T)

# Makie takes the unit that gives the smallest number of at least 1 for the middle of the data.
_unit_cost(x::Float64)::Float64 = (a = abs(x); a < 1.0 ? 1.0 / a + 100.0 : a)
function _best_unit(info::UnitInfo, middle::Float64)::Tuple{String, Float64, Float64}
    best, label, num, den = Inf, info.label, info.num, info.den
    if info.family == UNIT_TIME
        for (name, n, d) in _TIME_UNITS
            cost = _unit_cost(middle * d / n)
            cost < best && ((best, label, num, den) = (cost, name, n, d))
        end
    elseif info.family == UNIT_LENGTH
        size = info.symbol_size
        for (prefix, tens) in _PREFIXES
            k = tens * info.power
            n, d = k >= 0 ? (size * 10.0^k, 1.0) : (size, 10.0^(-k))
            cost = _unit_cost(middle * d / n)
            if cost < best
                best, num, den = cost, n, d
                label = _cat(_cat(prefix, info.symbol), _raised(info.power))
            end
        end
    end
    return (label, num, den)
end
const _RAISED = ("⁰", "¹", "²", "³", "⁴", "⁵", "⁶", "⁷", "⁸", "⁹")
function _raised(k::Int64)::String
    k == 1 && return ""
    out = k < 0 ? "⁻" : ""
    k = abs(k)
    k > 9 && (out = _cat(out, _RAISED[k ÷ 10 % 10 + 1]))
    return _cat(out, _RAISED[k % 10 + 1])
end

"Put numbers in `info`'s unit into the axis' own unit, and pick the unit to show."
function _add_unit(old::DimSpec, info::UnitInfo, v::Vector{Float64})::Tuple{Vector{Float64}, DimSpec}
    _check_kind(old, DIM_UNIT)
    u = old.unit
    first_one = u.info.family == UNIT_NONE
    kept = first_one ? info : u.info
    kept.dimension == info.dimension ||
        error("this axis shows another kind of unit; the new data needs an axis of its own")
    same = kept.num == info.num && kept.den == info.den
    out = same ? v : Float64[x * info.num * kept.den / (info.den * kept.num) for x in v]
    lo, hi = u.lo, u.hi
    for x in v
        isfinite(x) || continue
        lo = min(lo, x * info.num / info.den)
        hi = max(hi, x * info.num / info.den)
    end
    label, num, den = first_one ? (info.label, info.num, info.den) : (u.label, 1.0, 1.0)
    up, down = u.up, u.down
    if !u.chosen
        # Feet and metres on one axis are shown in metres.
        shown = kept.family == UNIT_LENGTH && kept.symbol != info.symbol ?
            UnitInfo(UNIT_LENGTH, 1.0, 1.0, "m", "m", 1.0, kept.power, kept.dimension) : kept
        if lo <= hi && kept.family != UNIT_FIXED
            label, num, den = _best_unit(shown, 0.5 * (lo + hi))
            up, down = kept.num * den, kept.den * num
            up == down && ((up, down) = (1.0, 1.0))
        end
    end
    return (out, DimSpec(DIM_UNIT, old.names, UnitSpec(kept, label, up, down, u.chosen, u.on_ticks, lo, hi)))
end
_to_dim(old::DimSpec, v::AbstractArray{T}) where {T <: Dates.Period} =
    _with_shape(v, _add_unit(old, _unit_info(T), Float64[_unit_value(x) for x in v]))
_to_dim(old::DimSpec, v::T) where {T <: Dates.Period} =
    ((a, d) = _add_unit(old, _unit_info(T), Float64[_unit_value(v)]); (a[1], d))
_with_shape(::AbstractVector, r) = r
_with_shape(v::AbstractMatrix, r) = (reshape(r[1], size(v)), r[2])

_start_dim(::Automatic)::DimSpec = NUMBERS
function _start_dim(c::UnitfulConversion)::DimSpec
    i = c.unit
    return DimSpec(DIM_UNIT, String[], UnitSpec(i, i.label, 1.0, 1.0, i.family != UNIT_NONE, c.on_ticks, Inf, -Inf))
end

"Ticks in the unit that is shown, at their places in the unit of the numbers."
function _unit_ticks(spec::TickSpec, fmt::TickFormat, scale::ScaleSpec, lo::Float64, hi::Float64)::AxisTickResult
    u = spec.unit
    values, labels = _axis_ticks(_with(spec, spec.log, _NO_UNIT), fmt, scale, _shown(u, lo), _shown(u, hi))
    if u.on_ticks
        labels = TickLabel[
            isempty(l.sup) && !_is_rich(l.text) ? TickLabel(_cat(l.text, u.label), "") :
                TickLabel(_text_string(rich(l.text, superscript(l.sup), u.label)), "") for l in labels
        ]
    end
    return (Float64[_from_shown(u, v) for v in values], labels)
end

"Categories for an axis: `Axis(f[1, 1]; dim1_conversion = WasmMakie.CategoricalConversion())`."
struct CategoricalConversion end
_start_dim(::CategoricalConversion)::DimSpec = DimSpec(DIM_CATEGORY, String[])
"Dates (or `Time`s) for an axis, before it has a plot."
struct DateTimeConversion
    kind::Int64
end
DateTimeConversion(T::Type = Dates.DateTime) = DateTimeConversion(_dim_kind(T))
_start_dim(c::DateTimeConversion)::DimSpec = DimSpec(c.kind, String[])
