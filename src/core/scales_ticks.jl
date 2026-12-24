# Axis scales, tick locators and aspect specifications (Makie parity).

# ── Scales ───────────────────────────────────────────────────────────────────
# Port of Makie v0.24.17 src/layouting/transformation.jl. Upstream scales are
# (closures over) functions; here each is a code plus up to three parameters, so
# axes and color mappings stay concretely typed. License: MIT (see VENDORED.md).
const SCALE_IDENTITY = Int64(0)
const SCALE_LOG10 = Int64(1)
const SCALE_LOG2 = Int64(2)
const SCALE_LOG = Int64(3)
const SCALE_SQRT = Int64(4)
const SCALE_PSEUDOLOG10 = Int64(5)
const SCALE_LOGIT = Int64(6)
const SCALE_SYMLOG10 = Int64(7)
const SCALE_ASINH = Int64(8)
const SCALE_SINH = Int64(9)
const SCALE_LOGN = Int64(10)
const SCALE_LUPTON = Int64(11)
const SCALE_POWER = Int64(12)
const SCALE_HOST = Int64(13) # `ReversibleScale`

"An axis or color scale: `code` selects the function, `a`, `b`, `c` parametrize it."
struct ScaleSpec
    code::Int64
    a::Float64
    b::Float64
    c::Float64
end
ScaleSpec(code::Int64) = ScaleSpec(code, 0.0, 0.0, 0.0)
Base.:(==)(s::ScaleSpec, code::Int64) = s.code == code
Base.:(==)(s::ScaleSpec, t::ScaleSpec) = s.code == t.code && s.a == t.a && s.b == t.b && s.c == t.c
const IDENTITY_SCALE = ScaleSpec(SCALE_IDENTITY)

"`sign(x) * log10(abs(x) + 1)`: log-like, but defined for negative values and zero."
pseudolog10(x::Real)::Float64 = sign(Float64(x)) * log10(abs(Float64(x)) + 1.0)
logit(x::Real)::Float64 = log(Float64(x) / (1.0 - Float64(x)))

"""
    Symlog10([lower = -upper,] upper; linscale = 1)

Linear inside `[lower, upper]`, logarithmic outside. The linear region takes the
space of `2 * linscale` decades.
"""
function Symlog10(lower::Real, upper::Real; linscale::Real = 1)
    lower < 0 || throw(ArgumentError("Symlog10: `lower` must be < 0"))
    upper > 0 || throw(ArgumentError("Symlog10: `upper` must be > 0"))
    linscale > 0 || throw(ArgumentError("Symlog10: `linscale` must be > 0"))
    return ScaleSpec(SCALE_SYMLOG10, Float64(lower), Float64(upper), Float64(linscale))
end
Symlog10(upper::Real; linscale::Real = 1) = Symlog10(-upper, upper; linscale = linscale)

function _positive_param(code::Int64, a::Real, b::Real = 0.0, c::Real = 0.0)
    a > 0 || throw(ArgumentError("scale parameter must be > 0"))
    return ScaleSpec(code, Float64(a), Float64(b), Float64(c))
end
"`asinh(x / a) / asinh(1 / a)`"
AsinhScale(a::Real = 0.1) = _positive_param(SCALE_ASINH, a)
"`sinh(x / a) / sinh(1 / a)`"
SinhScale(a::Real = 1 / 3) = _positive_param(SCALE_SINH, a)
"`log(a * x + 1) / log(a + 1)` (the base cancels out)"
LogScale(a::Real = 1000, base::Real = 2.718281828459045) = _positive_param(SCALE_LOGN, a, base)
"Lupton et al. 2004 asinh stretch for astronomical images."
LuptonAsinhScale(a::Real = 0.1, Q::Real = 0.01, frac::Real = 0.1) =
    _positive_param(SCALE_LUPTON, a, Q, frac)
"`x ^ a`"
PowerScale(a::Real = 1) = _positive_param(SCALE_POWER, a)

_scale_code(s::ScaleSpec)::ScaleSpec = s
_scale_code(s::Int64)::ScaleSpec = ScaleSpec(s)

# Functions given by the user. A wasm module cannot call a stored function, so these live in a
# list on the host and work in figures drawn there; in wasm they stop with a message.
const _HOST_VALUES = Any[]
@noinline function _host_number(f::F)::Int64 where {F}
    i = findfirst(x -> x === f, _HOST_VALUES)
    i === nothing || return Int64(i)
    push!(_HOST_VALUES, f)
    return Int64(length(_HOST_VALUES))
end
WasmTarget.@wasm_overlay @noinline function _host_number(f::F)::Int64 where {F}
    error("in wasm, a tick format function needs explicit ticks, and `ReversibleScale` is not available")
end
@noinline _host_call(i::Int64, v::Float64)::Float64 = Float64(_HOST_VALUES[i](v))
WasmTarget.@wasm_overlay @noinline _host_call(i::Int64, v::Float64)::Float64 = v
@noinline _host_label(i::Int64, v::Float64)::String = _text_string(_HOST_VALUES[i](v))
WasmTarget.@wasm_overlay @noinline _host_label(i::Int64, v::Float64)::String = ""
"Labels from a function; it gets dates on a date axis and times on a time axis."
@noinline function _host_labels(i::Int64, values::Vector{Float64}, dim::Int64)::Vector{String}
    v = dim == DIM_DATE ? [Dates.DateTime(Dates.UTM(Int64(x))) for x in values] :
        dim == DIM_TIME ? [Dates.Time(Dates.Nanosecond(Int64(x))) for x in values] : values
    return String[_text_string(s) for s in _HOST_VALUES[i](v)]
end
WasmTarget.@wasm_overlay @noinline _host_labels(i::Int64, values::Vector{Float64}, dim::Int64)::Vector{String} =
    String["" for _ in values]

"""
    ReversibleScale(forward, inverse; limits = (0, 10))

An axis or color scale from two functions, for figures drawn on the host. In wasm use one of
the scales with parameters, such as `PowerScale(2)` or `Symlog10(1)`.
"""
function ReversibleScale(forward, inverse; limits = (0.0, 10.0), interval = (-Inf, Inf), name = :scale)
    for x in limits
        isapprox(inverse(forward(x)), x; atol = 1.0e-6) || throw(ArgumentError("invalid inverse transform"))
    end
    lims = (Float64(limits[1]), Float64(limits[2]))
    return ScaleSpec(
        SCALE_HOST, Float64(_host_number(forward)), Float64(_host_number(inverse)),
        Float64(_host_number(let l = lims; v -> v == 0.0 ? l[1] : l[2]; end)),
    )
end
function _scale_code(s)::ScaleSpec
    (s === identity || s === :identity) && return ScaleSpec(SCALE_IDENTITY)
    (s === log10 || s === :log10) && return ScaleSpec(SCALE_LOG10)
    (s === log2 || s === :log2) && return ScaleSpec(SCALE_LOG2)
    (s === log || s === :log) && return ScaleSpec(SCALE_LOG)
    (s === sqrt || s === :sqrt) && return ScaleSpec(SCALE_SQRT)
    (s === pseudolog10 || s === :pseudolog10) && return ScaleSpec(SCALE_PSEUDOLOG10)
    (s === logit || s === :logit) && return ScaleSpec(SCALE_LOGIT)
    error(
        "WasmMakie: unsupported scale (supported: identity, log10, log2, log, sqrt, logit, " *
        "pseudolog10, Symlog10, AsinhScale, SinhScale, LogScale, LuptonAsinhScale, PowerScale)",
    )
end

"Strictly logarithmic scales (Makie's `LogFunctions`), which need positive input."
@inline _is_log(s::ScaleSpec) =
    s.code == SCALE_LOG10 || s.code == SCALE_LOG2 || s.code == SCALE_LOG

"Transform a data value; NaN outside the scale's domain."
@inline function _apply_scale(s::ScaleSpec, v::Float64)::Float64
    s.code == SCALE_IDENTITY && return v
    return _apply_nonlinear_scale(s, v)
end
function _apply_nonlinear_scale(s::ScaleSpec, v::Float64)::Float64
    code = s.code
    if code == SCALE_LOG10
        return v > 0.0 ? log10(v) : NaN
    elseif code == SCALE_LOG2
        return v > 0.0 ? log2(v) : NaN
    elseif code == SCALE_LOG
        return v > 0.0 ? log(v) : NaN
    elseif code == SCALE_SQRT
        return v >= 0.0 ? sqrt(v) : NaN
    elseif code == SCALE_PSEUDOLOG10
        return sign(v) * log10(abs(v) + 1.0)
    elseif code == SCALE_LOGIT
        return 0.0 < v < 1.0 ? log(v / (1.0 - v)) : NaN
    elseif code == SCALE_SYMLOG10
        shift = (-s.a / (s.b - s.a) * 2.0 - 1.0) * s.c # so that 0 maps to 0
        s.a < v < s.b && return ((v - s.a) / (s.b - s.a) * 2.0 - 1.0) * s.c - shift
        return sign(v) * (s.c + log10(abs(v) / (v > 0.0 ? s.b : -s.a))) - shift
    elseif code == SCALE_ASINH
        return asinh(v / s.a) / asinh(1.0 / s.a)
    elseif code == SCALE_SINH
        return sinh(v / s.a) / sinh(1.0 / s.a)
    elseif code == SCALE_LOGN
        return s.a * v + 1.0 > 0.0 ? log(s.a * v + 1.0) / log(s.a + 1.0) : NaN
    elseif code == SCALE_LUPTON
        return asinh(s.b * v / s.a) * s.c / asinh(s.c * s.b)
    elseif code == SCALE_POWER
        return v >= 0.0 ? v^s.a : NaN
    elseif code == SCALE_HOST
        return _host_call(Int64(s.a), v)
    end
    return v
end

@inline function _inv_scale(s::ScaleSpec, y::Float64)::Float64
    s.code == SCALE_IDENTITY && return y
    return _inv_nonlinear_scale(s, y)
end
function _inv_nonlinear_scale(s::ScaleSpec, y::Float64)::Float64
    code = s.code
    code == SCALE_LOG10 && return 10.0^y
    code == SCALE_LOG2 && return 2.0^y
    code == SCALE_LOG && return exp(y)
    code == SCALE_SQRT && return y >= 0.0 ? y * y : 0.0
    code == SCALE_PSEUDOLOG10 && return sign(y) * (10.0^abs(y) - 1.0)
    code == SCALE_LOGIT && return 1.0 / (1.0 + exp(-y))
    if code == SCALE_SYMLOG10
        x = y + (-s.a / (s.b - s.a) * 2.0 - 1.0) * s.c
        abs(x) < s.c && return (x / s.c + 1.0) / 2.0 * (s.b - s.a) + s.a
        return sign(x) * 10.0^(abs(x) - s.c) * (x > 0.0 ? s.b : -s.a)
    end
    code == SCALE_ASINH && return s.a * sinh(asinh(1.0 / s.a) * y)
    code == SCALE_SINH && return s.a * asinh(sinh(1.0 / s.a) * y)
    code == SCALE_LOGN && return ((1.0 + s.a)^y - 1.0) / s.a
    code == SCALE_LUPTON && return s.a * sinh(asinh(s.c * s.b) * y / s.c) / s.b
    code == SCALE_POWER && return y >= 0.0 ? y^(1.0 / s.a) : 0.0
    code == SCALE_HOST && return _host_call(Int64(s.b), y)
    return y
end

# ── Tick & Aspect Specification Types (Makie parity) ─────────────────────────
struct LinearTicks
    n_ideal::Int64
end
LinearTicks(n::Integer) = LinearTicks(Int64(n))

"Wilkinson tick finder. `k_min`/`k_max` bound the number of ticks."
struct WilkinsonTicks
    k_ideal::Int64
    k_min::Int64
    k_max::Int64
end
function WilkinsonTicks(k::Integer; k_min::Integer = 2, k_max::Integer = max(10, 2 * k))
    0 < k_min <= k <= k_max ||
        throw(ArgumentError("WilkinsonTicks: need 0 < k_min <= k_ideal <= k_max"))
    return WilkinsonTicks(Int64(k), Int64(k_min), Int64(k_max))
end

"Ticks at multiples of `multiple`, labelled with the factor and `suffix` (`\"2π\"`)."
struct MultiplesTicks
    n_ideal::Int64
    multiple::Float64
    suffix::String
    strip_zero::Bool
end
MultiplesTicks(n::Integer, multiple::Real, suffix::AbstractString; strip_zero::Bool = false) =
    MultiplesTicks(Int64(n), Float64(multiple), String(suffix), strip_zero)

"Ticks at round angles; `label_factor` converts radians to the label's unit."
struct AngularTicks
    label_factor::Float64
    suffix::String
end
AngularTicks(label_factor::Real, suffix::AbstractString) =
    AngularTicks(Float64(label_factor), String(suffix))

"Run another locator on log-transformed limits: `LogTicks(LinearTicks(4))`."
struct LogTicks{T}
    linear_ticks::T
end
struct PseudologTicks
    n_ideal::Int64
end
PseudologTicks() = PseudologTicks(Int64(5))
struct SymlogTicks
    n_ideal::Int64
end
SymlogTicks() = SymlogTicks(Int64(5))

"`n - 1` minor ticks between major ticks; `mirror` continues them past the outer ones."
struct IntervalsBetween
    n::Int64
    mirror::Bool
end
IntervalsBetween(n::Integer) = IntervalsBetween(Int64(n), true)

struct DataAspect end

struct AxisAspect
    aspect::Float64
end
AxisAspect(a::Real) = AxisAspect(Float64(a))

const ASPECT_FREE = Int64(0)
const ASPECT_DATA = Int64(1)
const ASPECT_AXIS = Int64(2)

const TICKS_AUTO = Int64(0)
const TICKS_LINEAR = Int64(1)
const TICKS_VALUES = Int64(2)
const TICKS_VALUES_LABELS = Int64(3)
const TICKS_WILKINSON = Int64(4)
const TICKS_MULTIPLES = Int64(5)
const TICKS_ANGULAR = Int64(6)
const TICKS_DECADES = Int64(7) # PseudologTicks / SymlogTicks
const TICKS_DATES = Int64(8)
const TICKS_TIMES = Int64(9)

# What the numbers along an axis stand for, see `dims.jl`.
const DIM_NUMBER = Int64(0)
const DIM_DATE = Int64(1)
const DIM_TIME = Int64(2)
const DIM_CATEGORY = Int64(3)
const DIM_UNIT = Int64(4)
"A unit: `num / den` of the base unit (metres, seconds, or its own family's)."
struct UnitInfo
    family::Int64
    num::Float64
    den::Float64
    label::String
    symbol::String # without a prefix
    symbol_size::Float64
    power::Int64
    dimension::String # units with the same one can share an axis
end
"What an axis knows about the unit of its numbers."
struct UnitSpec
    info::UnitInfo # of the numbers
    label::String # of the unit that is shown
    up::Float64 # shown number = number * up / down
    down::Float64
    chosen::Bool # by the user, so it stays
    on_ticks::Bool
    lo::Float64 # range of the data, in the base unit
    hi::Float64
end
const UNIT_NONE = Int64(0)
const _NO_UNIT = UnitSpec(UnitInfo(UNIT_NONE, 1.0, 1.0, "", "", 1.0, Int64(1), ""), "", 1.0, 1.0, false, true, Inf, -Inf)
_shown(u::UnitSpec, v::Float64)::Float64 = v * u.up / u.down
_from_shown(u::UnitSpec, v::Float64)::Float64 = v * u.down / u.up
struct DimSpec
    kind::Int64
    names::Vector{String} # of the categories
    unit::UnitSpec
end
DimSpec(kind::Int64, names::Vector{String}) = DimSpec(kind, names, _NO_UNIT)
const NUMBERS = DimSpec(DIM_NUMBER, String[])
"What the numbers of a new axis mean, from its `dim1_conversion`."
_start_dim(::Nothing)::DimSpec = NUMBERS
_start_dim(d::DimSpec)::DimSpec = d

"Tick locator as a tagged union (`mode` is one of the `TICKS_*` codes)."
struct TickSpec
    mode::Int64
    n_ideal::Int64
    k_min::Int64
    k_max::Int64
    log::Bool # wrapped in `LogTicks`
    values::Vector{Float64}
    labels::Vector{String}
    factor::Float64 # MultiplesTicks multiple / AngularTicks label factor
    suffix::String
    strip_zero::Bool
    unit::UnitSpec
end
_tick_spec(
    mode::Int64,
    n::Int64;
    k_min::Int64 = Int64(3),
    k_max::Int64 = Int64(10),
    log::Bool = false,
    values::Vector{Float64} = Float64[],
    labels::Vector{String} = String[],
    factor::Float64 = 1.0,
    suffix::String = "",
    strip_zero::Bool = false,
) = TickSpec(mode, n, k_min, k_max, log, values, labels, factor, suffix, strip_zero, _NO_UNIT)
"The same ticks with another unit, or wrapped in `LogTicks`."
_with(s::TickSpec, log::Bool, unit::UnitSpec) = TickSpec(
    s.mode, s.n_ideal, s.k_min, s.k_max, log, s.values, s.labels, s.factor, s.suffix, s.strip_zero, unit,
)

_parse_ticks(::Nothing)::TickSpec = _tick_spec(TICKS_AUTO, Int64(5))
_parse_ticks(t::TickSpec)::TickSpec = t
_parse_ticks(t::LinearTicks)::TickSpec = _tick_spec(TICKS_LINEAR, t.n_ideal)
_parse_ticks(t::WilkinsonTicks)::TickSpec =
    _tick_spec(TICKS_WILKINSON, t.k_ideal; k_min = t.k_min, k_max = t.k_max)
_parse_ticks(t::MultiplesTicks)::TickSpec = _tick_spec(
    TICKS_MULTIPLES, t.n_ideal;
    factor = t.multiple, suffix = t.suffix, strip_zero = t.strip_zero,
)
_parse_ticks(t::AngularTicks)::TickSpec =
    _tick_spec(TICKS_ANGULAR, Int64(0); factor = t.label_factor, suffix = t.suffix)
_parse_ticks(t::PseudologTicks)::TickSpec = _tick_spec(TICKS_DECADES, t.n_ideal)
_parse_ticks(t::SymlogTicks)::TickSpec = _tick_spec(TICKS_DECADES, t.n_ideal)
_parse_ticks(t::LogTicks)::TickSpec = _with(_parse_ticks(t.linear_ticks), true, _NO_UNIT)
_parse_ticks(v::AbstractVector{<:Real})::TickSpec =
    _tick_spec(TICKS_VALUES, Int64(length(v)); values = _f64vec(v))
function _parse_ticks(v::Tuple{AbstractVector{<:Real}, Any})::TickSpec
    values = _f64vec(v[1])
    labels = String[_text_string(s) for s in v[2]]
    length(values) == length(labels) ||
        throw(ArgumentError("ticks: number of tick values and labels must match"))
    return _tick_spec(TICKS_VALUES_LABELS, Int64(length(values)); values, labels)
end
_parse_ticks(::Any) = error("WasmMakie: unsupported ticks; use a tick locator, a vector, or (values, labels)")

function _parse_aspect(spec)::Tuple{Int64, Float64}
    spec === nothing && return (ASPECT_FREE, 1.0)
    spec isa DataAspect && return (ASPECT_DATA, 1.0)
    spec isa AxisAspect && return (ASPECT_AXIS, spec.aspect)
    spec isa Real && return (ASPECT_AXIS, Float64(spec))
    error("WasmMakie: unsupported aspect specification")
end

_ends_pair(i::ClosedInterval) = (i.left, i.right)
_ends_pair(x) = x
function _parse_limits_kw(lims)::NTuple{4, Float64}
    lims === nothing && return (NaN, NaN, NaN, NaN)
    if lims isa Tuple && length(lims) == 4
        return (_ascending(lims[1], lims[2])..., _ascending(lims[3], lims[4])...)
    elseif lims isa Tuple && length(lims) == 2
        x = _ends_pair(lims[1])
        y = _ends_pair(lims[2])
        (x === nothing || (x isa Tuple && length(x) == 2)) ||
            error("WasmMakie: unsupported x limits tuple")
        (y === nothing || (y isa Tuple && length(y) == 2)) ||
            error("WasmMakie: unsupported y limits tuple")
        x1, x2 = x === nothing ? (NaN, NaN) : _ascending(x[1], x[2])
        y1, y2 = y === nothing ? (NaN, NaN) : _ascending(y[1], y[2])
        return (x1, x2, y1, y2)
    end
    error("WasmMakie: unsupported Axis limits specification")
end

"A pair of `limits`. Only `xlims!` and friends flip an axis, so high to low is an error, as in Makie."
function _ascending(lo, hi)::Tuple{Float64, Float64}
    a, b = _lim_f64(lo), _lim_f64(hi)
    a >= b && error("WasmMakie: `limits` must go from low to high; use xlims!, ylims! or zlims! to flip an axis")
    return (a, b)
end
_lim_f64(::Nothing) = NaN
_lim_f64(x::Real) = Float64(x)

function _parse_margin_pair(m)::Tuple{Float64, Float64}
    m isa Real && return (Float64(m), NaN)
    if m isa Tuple && length(m) == 2 && m[1] isa Real && m[2] isa Real
        return (Float64(m[1]), Float64(m[2]))
    end
    error("WasmMakie: unsupported autolimitmargin specification (expected Real or 2-tuple)")
end
