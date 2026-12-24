# Data that is not numbers: dates and times, categories, and `missing`
# (Makie v0.24.17 src/dim-converts). License: MIT (see VENDORED.md).
#
# Upstream an axis keeps an observable conversion per dimension. Here the data becomes `Float64`
# when a plot is made, and the axis remembers what the numbers mean: milliseconds for dates,
# nanoseconds for times of day, and 1, 2, 3, ... for categories. Units are in `units.jl`.

"Any sortable values as categories: `barplot(Categorical([\"b\", \"a\"]), 1:2)`."
struct Categorical{V <: AbstractVector}
    values::V
end
Categorical(cmap::Union{Symbol, AbstractString, ColormapSpec, Reverse}) = (
    c = to_colormap_spec(cmap); ColormapSpec(c.colors, c.reversed, c.alpha, true, true)
)
Base.length(c::Categorical) = length(c.values)

const _Dates = AbstractVector{<:Dates.TimeType}
const _Names = Union{Categorical, AbstractVector{<:Enum}, AbstractVector{<:AbstractString}}
const _WithMissing = AbstractVector{Union{Missing, T}} where {T <: Real}
const _Periods = AbstractVector{<:Dates.Period}
const _DimData = Union{_Dates, _Periods, _Names, _WithMissing}
const _DimScalar = Union{Dates.TimeType, Dates.Period}

const _DAY_MS = Int64(86_400_000)
_number(d::Dates.Date)::Float64 = Float64(Dates.value(d) * _DAY_MS)
_number(d::Dates.DateTime)::Float64 = Float64(Dates.value(d))
_number(d::Dates.Time)::Float64 = Float64(Dates.value(d))
_number(x::Real)::Float64 = Float64(x)
_dim_kind(::Type{Dates.Time})::Int64 = DIM_TIME
_dim_kind(::Type)::Int64 = DIM_DATE

function _check_kind(old::DimSpec, kind::Int64)
    old.kind == DIM_NUMBER || old.kind == kind ||
        error("this axis shows another kind of data; dates, times, units and categories need an axis each")
    return nothing
end
_to_dim(old::DimSpec, v::AbstractVector{<:Real}) = (_f64vec(v), old)
_to_dim(old::DimSpec, v::AbstractMatrix{<:Real}) = (v, old)
_to_dim(old::DimSpec, v) = (v, old)
function _to_dim(old::DimSpec, v::_WithMissing)
    out = Vector{Float64}(undef, length(v))
    for (i, x) in enumerate(v)
        out[i] = x isa Missing ? NaN : Float64(x)
    end
    return (out, old)
end
function _to_dim(old::DimSpec, v::AbstractVector{T}) where {T <: Dates.TimeType}
    kind = _dim_kind(T)
    _check_kind(old, kind)
    return (Float64[_number(d) for d in v], DimSpec(kind, String[]))
end
function _to_dim(old::DimSpec, v::T) where {T <: Dates.TimeType}
    kind = _dim_kind(T)
    _check_kind(old, kind)
    return (_number(v), DimSpec(kind, String[]))
end
_to_dim(old::DimSpec, v::AbstractVector{<:Enum}) = _to_dim(old, Categorical(v))
_to_dim(old::DimSpec, v::Categorical) = _categories(old, v.values, true)
_to_dim(old::DimSpec, v::AbstractVector{<:AbstractString}) = _categories(old, v, false)
"Categories count from 1, in sorted order; those a later plot brings come after the known ones."
function _categories(old::DimSpec, v::AbstractVector{T}, sorted::Bool) where {T}
    _check_kind(old, DIM_CATEGORY)
    found = T[]
    for x in v
        any(y -> isequal(x, y), found) && continue
        j = length(found) + 1
        while sorted && j > 1 && isless(x, found[j - 1])
            j -= 1
        end
        insert!(found, j, x)
    end
    names = copy(old.names)
    for x in found
        s = string(x)
        s in names || push!(names, s)
    end
    out = Float64[]
    for x in v
        s = string(x)
        for (k, name) in enumerate(names)
            name == s && (push!(out, Float64(k)); break)
        end
    end
    return (out, DimSpec(DIM_CATEGORY, names))
end

_xdim!(ax::Axis, v) = (r = _to_dim(getfield(ax, :xdim), v); setfield!(ax, :xdim, r[2]); r[1])
_ydim!(ax::Axis, v) = (r = _to_dim(getfield(ax, :ydim), v); setfield!(ax, :ydim, r[2]); r[1])
_xdim!(ax::Axis3, v) = (r = _to_dim(getfield(ax, :xdim), v); setfield!(ax, :xdim, r[2]); r[1])
_ydim!(ax::Axis3, v) = (r = _to_dim(getfield(ax, :ydim), v); setfield!(ax, :ydim, r[2]); r[1])
_zdim!(ax::Axis3, v) = (r = _to_dim(getfield(ax, :zdim), v); setfield!(ax, :zdim, r[2]); r[1])
"Whether a plot was asked to run sideways, so that its first argument lies along y."
_sideways(nt::NamedTuple)::Bool =
    get(nt, :direction, :y) === :x || get(nt, :orientation, :vertical) === :horizontal

_is_dim(::Any)::Bool = false
_is_dim(::_DimData)::Bool = true
_more_dims(ax::Axis, along_y::Bool) = ()
_more_dims(ax::Axis, along_y::Bool, a, rest::Vararg{Any, N}) where {N} =
    (along_y ? _ydim!(ax, a) : _is_dim(a) ? _to_dim(NUMBERS, a)[1] : a, _more_dims(ax, along_y, rest...)...)
_finite_values(v::Vector{Float64}) = Float64[x for x in v if !isnan(x)]
# Limits count in the unit that is shown.
_xlimit!(ax, a) = (v = _xdim!(ax, a); _shown(getfield(ax, :xdim).unit, v))
_ylimit!(ax, a) = (v = _ydim!(ax, a); _shown(getfield(ax, :ydim).unit, v))
_zlimit!(ax, a) = (v = _zdim!(ax, a); _shown(getfield(ax, :zdim).unit, v))

"""
Methods of the plot functions for a kind of data: `vec` is the type of a list, `one` of a single
value. A macro, so that extensions can add kinds; they need the names it uses, such as `_xdim!`.
"""
macro dim_methods(vec, one)
    w = @__MODULE__
    fn(f) = GlobalRef(w, f)
    out = Expr(:block)
    add(ex) = push!(out.args, ex)
    for f in (
            :lines!, :scatter!, :scatterlines!, :barplot!, :stairs!, :stem!, :band!, :errorbars!, :rangebars!,
            :crossbar!, :waterfall!, :linesegments!, :boxplot!, :violin!, :heatmap!, :contour!, :contourf!,
            :hexbin!, :fill_between!, :text!,
        )
        several = f in (:band!, :rangebars!, :crossbar!, :fill_between!) # the third and later ones lie along y too
        F = fn(f)
        add(quote
            function $F(ax::Axis, x::$vec, y, rest::Vararg{Any, N}; kwargs...) where {N}
                a, b = _sideways(values(kwargs)) ? (_ydim!(ax, x), _xdim!(ax, y)) : (_xdim!(ax, x), _ydim!(ax, y))
                return $F(ax, a, b, _more_dims(ax, $several, rest...)...; kwargs...)
            end
            function $F(ax::Axis, x::AbstractVector{<:Real}, y::$vec, rest::Vararg{Any, N}; kwargs...) where {N}
                b = _sideways(values(kwargs)) ? _xdim!(ax, y) : _ydim!(ax, y)
                return $F(ax, x, b, _more_dims(ax, $several, rest...)...; kwargs...)
            end
        end)
    end
    for f in (:lines!, :scatter!, :scatterlines!, :barplot!, :stairs!, :stem!)
        F = fn(f)
        add(:($F(ax::Axis, y::$vec; kwargs...) = (v = _ydim!(ax, y); $F(ax, _indices(v), v; kwargs...))))
    end
    for (f, dim) in ((:vlines!, :_xdim!), (:hlines!, :_ydim!))
        F = fn(f)
        add(:($F(ax::Axis, v::Union{$one, $vec}; kwargs...) = $F(ax, $dim(ax, v); kwargs...)))
    end
    for (f, dim) in ((:vspan!, :_xdim!), (:hspan!, :_ydim!))
        F = fn(f)
        add(:($F(ax::Axis, a::Union{$one, $vec}, b::Union{$one, $vec}; kwargs...) =
            $F(ax, $dim(ax, a), $dim(ax, b); kwargs...)))
    end
    for f in (:text!, :scatter!)
        F = fn(f)
        add(:($F(ax::Axis, x::$one, y; kwargs...) = $F(ax, _xdim!(ax, x), _ydim!(ax, y); kwargs...)))
        add(:($F(ax::Axis, x::Real, y::$one; kwargs...) = $F(ax, x, _ydim!(ax, y); kwargs...)))
        add(:($F(ax::Axis3, x::$one, y, z; kwargs...) =
            $F(ax, _xdim!(ax, x), _ydim!(ax, y), _zdim!(ax, z); kwargs...)))
        add(:($F(ax::Axis3, x::Real, y::$one, z; kwargs...) = $F(ax, x, _ydim!(ax, y), _zdim!(ax, z); kwargs...)))
        add(:($F(ax::Axis3, x::Real, y::Real, z::$one; kwargs...) = $F(ax, x, y, _zdim!(ax, z); kwargs...)))
    end
    for f in (
            :lines!, :scatter!, :scatterlines!, :linesegments!, :stem!, :text!, :surface!, :wireframe!,
            :meshscatter!, :contour3d!, :contour!, :heatmap!,
        )
        F = fn(f)
        add(quote
            $F(ax::Axis3, x::$vec, y, z, rest::Vararg{Any, N}; kwargs...) where {N} =
                $F(ax, _xdim!(ax, x), _ydim!(ax, y), _zdim!(ax, z), rest...; kwargs...)
            $F(ax::Axis3, x::AbstractVector{<:Real}, y::$vec, z, rest::Vararg{Any, N}; kwargs...) where {N} =
                $F(ax, x, _ydim!(ax, y), _zdim!(ax, z), rest...; kwargs...)
            $F(ax::Axis3, x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, z::$vec, rest::Vararg{Any, N};
                kwargs...) where {N} = $F(ax, x, y, _zdim!(ax, z), rest...; kwargs...)
        end)
    end
    for (f, lim) in ((:xlims!, :_xlimit!), (:ylims!, :_ylimit!), (:zlims!, :_zlimit!))
        F = fn(f)
        for A in (f === :zlims! ? (:Axis3,) : (:Axis, :Axis3))
            add(quote
                $F(ax::$A, a::$one, b::$one) = ((p, q) = ($lim(ax, a), $lim(ax, b)); $F(ax, p, q))
                $F(ax::$A, a::$one, b::Union{Nothing, Real}) = $F(ax, $lim(ax, a), b)
                $F(ax::$A, a::Union{Nothing, Real}, b::$one) = $F(ax, a, $lim(ax, b))
            end)
        end
        f === :zlims! || add(:($F(ax::Axis, t::Tuple{$one, $one}) = $F(ax, t[1], t[2])))
    end
    return esc(out)
end
@dim_methods _DimData _DimScalar
for f in (:hist!, :density!, :stephist!, :ecdfplot!)
    @eval $f(ax::Axis, v::Union{_Dates, _Periods, _WithMissing}; kwargs...) =
        $f(ax, _finite_values(_xdim!(ax, v)); kwargs...)
end
"Points with `missing` in them."
_WithMissingPoints = AbstractVector{Union{Missing, P}} where {P <: Point{2}}
for f in (:lines!, :scatter!, :scatterlines!)
    @eval $f(ax::Axis, v::_WithMissingPoints; kwargs...) = $f(
        ax, Float64[p isa Missing ? NaN : Float64(p[1]) for p in v],
        Float64[p isa Missing ? NaN : Float64(p[2]) for p in v]; kwargs...,
    )
end

# ── Ticks at round dates ─────────────────────────────────────────────────────
"Ticks at round dates, about `k_ideal` of them."
struct DateTimeTicks
    k_ideal::Int64
end
DateTimeTicks() = DateTimeTicks(Int64(5))
_parse_ticks(t::DateTimeTicks)::TickSpec = _tick_spec(TICKS_DATES, t.k_ideal)
_parse_ticks(v::AbstractVector{<:Dates.TimeType})::TickSpec =
    _tick_spec(TICKS_VALUES_LABELS, Int64(length(v)); values = Float64[_number(d) for d in v], labels = String[string(d) for d in v])
_parse_ticks(v::Tuple{AbstractVector{<:Dates.TimeType}, Any})::TickSpec = _parse_ticks((Float64[_number(d) for d in v[1]], v[2]))
_step_code(::Dates.Year)::Int64 = 1
_step_code(::Dates.Month)::Int64 = 2
_step_code(::Dates.Day)::Int64 = 3
_step_code(::Dates.Hour)::Int64 = 4
_step_code(::Dates.Minute)::Int64 = 5
_step_code(::Dates.Second)::Int64 = 6
_step_code(::Dates.Millisecond)::Int64 = 7
function _parse_ticks(r::StepRange{T, S})::TickSpec where {T <: Dates.TimeType, S}
    values = Float64[_number(d) for d in r]
    of_day = T === Dates.Time
    ms = Int64[of_day ? Int64(v) ÷ 1_000_000 + _YEAR_ZERO : Int64(v) for v in values]
    return _tick_spec(
        TICKS_VALUES_LABELS, Int64(length(values)); values, labels = _date_labels(ms, _step_code(step(r)), of_day),
    )
end

"Milliseconds of `DateTime(0, 1, 1)`, the day on which times of day are placed."
const _YEAR_ZERO = Dates.value(Dates.DateTime(0, 1, 1))
const _STEP_MS = (Int64(0), Int64(0), _DAY_MS, Int64(3_600_000), Int64(60_000), Int64(1000), Int64(1))
const _STEP_SIZES = (
    Int64[], Int64[1, 2, 3, 4, 5, 6], Int64[1, 2, 3, 4, 5, 7, 10, 15, 20, 25, 30], Int64[1, 2, 3, 4, 5, 6, 12],
    Int64[1, 2, 3, 4, 5, 10, 15, 20, 30], Int64[1, 2, 3, 4, 5, 10, 15, 20, 30],
    Int64[1, 2, 3, 4, 5, 10, 20, 25, 50, 100, 200, 300, 400, 500],
)
"Year, month, day and milliseconds within the day."
function _civil(ms::Int64)::NTuple{4, Int64}
    day = fld(ms, _DAY_MS)
    y, m, d = Dates.yearmonthday(day)
    return (Int64(y), Int64(m), Int64(d), ms - day * _DAY_MS)
end
# Steps are counted in whole units: years, months since year 0, or multiples of `_STEP_MS`.
function _unit_floor(ms::Int64, step::Int64)::Int64
    step >= 3 && return fld(ms, _STEP_MS[step])
    y, m, _, _ = _civil(ms)
    return step == 1 ? y : 12 * y + m - 1
end
function _unit_ms(u::Int64, step::Int64)::Int64
    step >= 3 && return u * _STEP_MS[step]
    y, m = step == 1 ? (u, Int64(1)) : (fld(u, Int64(12)), mod(u, Int64(12)) + 1)
    return Int64(Dates.totaldays(y, m, Int64(1))) * _DAY_MS
end
function _unit_ceil(ms::Int64, step::Int64)::Int64
    u = _unit_floor(ms, step)
    return _unit_ms(u, step) < ms ? u + 1 : u
end
"The number shown for a unit: the month of the year, the hour of the day, and so on."
function _unit_field(ms::Int64, step::Int64)::Int64
    y, m, d, r = _civil(ms)
    step == 1 && return y
    step == 2 && return m
    step == 3 && return d
    step == 4 && return r ÷ 3_600_000
    step == 5 && return (r ÷ 60_000) % 60
    step == 6 && return (r ÷ 1000) % 60
    return r % 1000
end
"Units from `a` to `b`, with the fraction for days and shorter steps."
_unit_diff(a::Int64, b::Int64, step::Int64)::Float64 =
    step >= 3 ? Float64(b - a) / Float64(_STEP_MS[step]) : Float64(_unit_floor(b, step) - _unit_floor(a, step))

"First tick and distance for one kind of step, and how far the count is from `k` (Makie `_ticks`)."
function _step_ticks(step::Int64, lo::Int64, hi::Int64, k::Int64)::Tuple{Int64, Int64, Float64}
    none = (Int64(0), Int64(0), Inf)
    first_unit = _unit_ceil(lo, step)
    from = _unit_ms(first_unit, step)
    field = Float64(_unit_field(from, step))
    start, offset = field, 0.0
    if step > 1
        parent = _unit_ms(_unit_ceil(lo, step - 1), step - 1)
        if parent <= hi
            start = -_unit_diff(from, parent, step)
            offset = start - field
        end
    end
    diff = _unit_diff(from, hi, step)
    diff > 0.0 || return none
    stop = start + diff
    a, by, n = 0.0, 1.0, Int64(0)
    if step == 1
        tv = _wilkinson(k, Int64(2), Int64(10), start, stop)
        if all(isinteger, tv) && length(tv) > 1
            by = max(1.0, tv[2] - tv[1])
            a, n = tv[1], Int64(floor((tv[end] - tv[1]) / by)) + 1
        else
            a, n = start, Int64(floor(diff)) + 1
        end
    else
        best = Inf
        for size in _STEP_SIZES[step]
            s = Float64(size)
            p, q = ceil(start / s), floor(stop / s)
            count = max(Int64(q - p) + 1, 0)
            cost = abs(Float64(count) - (Float64(k) - 0.5))
            cost < best && ((best, a, by, n) = (cost, p * s, s, count))
        end
    end
    cost = abs(Float64(n) - (Float64(k) - 0.5))
    unit = first_unit + Int64(a - offset - field)
    while unit < first_unit
        unit += Int64(by)
    end
    return (unit, Int64(by), cost)
end

"Tick positions and labels between two dates in milliseconds, or two times in nanoseconds."
function _date_ticks(k::Int64, fmt::TickFormat, lo::Float64, hi::Float64, of_day::Bool)::AxisTickResult
    if of_day
        lo, hi = max(lo, 0.0), min(hi, 86_399_999_999_999.0)
        a, b = Int64(round(lo)), Int64(round(hi)) # Makie steps a whole millisecond back inside
        Float64(a) < lo && (a += Int64(1_000_000))
        Float64(b) > hi && (b -= Int64(1_000_000))
        from, to = a ÷ 1_000_000 + _YEAR_ZERO, b ÷ 1_000_000 + _YEAR_ZERO
    else
        from, to = Int64(ceil(lo)), Int64(floor(hi))
    end
    ticks, kind = Int64[from], Int64(7)
    if to > from
        best, unit, by = Inf, Int64(0), Int64(0)
        for step in 1:7
            u, b, cost = _step_ticks(Int64(step), from, to, k)
            cost < best && ((best, unit, by, kind) = (cost, u, b, Int64(step)))
        end
        ticks = Int64[]
        while by > 0 && _unit_ms(unit, kind) <= to
            push!(ticks, _unit_ms(unit, kind))
            unit += by
        end
    end
    if fmt.mode == FORMAT_HOST
        values = Float64[of_day ? Float64(ms - _YEAR_ZERO) * 1.0e6 : Float64(ms) for ms in ticks]
        return (values, _plain_ticklabels(_host_labels(fmt.precision, values, of_day ? DIM_TIME : DIM_DATE)))
    end
    labels = fmt.mode == FORMAT_DATE ? String[_format_date(ms, fmt.prefix) for ms in ticks] :
        _date_labels(ticks, kind, of_day)
    values = Float64[of_day ? Float64(ms - _YEAR_ZERO) * 1.0e6 : Float64(ms) for ms in ticks]
    return (values, _plain_ticklabels(labels))
end

"Labels that leave out what the tick before already says (Makie `datetime_range_ticklabels`)."
function _date_labels(ticks::Vector{Int64}, kind::Int64, of_day::Bool)::Vector{String}
    length(ticks) <= 1 && return String[
        _format_date(ms, ms % 1000 == 0 ? "yyyy-mm-ddTHH:MM:SS" : "yyyy-mm-ddTHH:MM:SS.sss") for ms in ticks
    ]
    if kind <= 3
        midnight, first_day, january = true, true, true
        for ms in ticks
            _, m, d, r = _civil(ms)
            midnight &= r == 0
            first_day &= d == 1
            january &= m == 1
        end
        f = !midnight ? "H:MM:SS\nyyyy-mm-dd" : !first_day || kind == 3 ? "yyyy-mm-dd" :
            kind == 1 && january ? "yyyy" : "yyyy-mm"
        return String[_format_date(ms, f) for ms in ticks]
    end
    day = of_day ? "" : "\nyyyy-mm-dd"
    tail = kind == 6 ? ":SS" : kind == 7 ? ":SS.sss" : ""
    out = String[]
    for (i, ms) in enumerate(ticks)
        p = i == 1 ? ms : ticks[i - 1]
        same(u::Int64) = fld(ms, u) == fld(p, u)
        f = if i == 1 || !same(_DAY_MS)
            _cat(_cat("H:MM", tail), day)
        elseif kind == 4 || !same(Int64(3_600_000))
            _cat("H:MM", tail)
        elseif kind == 5
            ":MM"
        elseif !same(Int64(60_000))
            _cat(":M", tail)
        elseif kind == 6
            ":SS"
        else
            same(Int64(1000)) ? ".sss" : ":SS.sss"
        end
        push!(out, _format_date(ms, f))
    end
    return out
end

const _MONTHS = (
    "January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
    "November", "December",
)
const _WEEKDAYS = ("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday")
_short(s::String)::String = s[1:3]
function _padded(v::Int64, n::Int64)::String
    s = string(v)
    while ncodeunits(s) < n
        s = _cat("0", s)
    end
    return s
end
"Write a date with the letters of `Dates.DateFormat`."
function _format_date(ms::Int64, f::String)::String
    y, m, d, r = _civil(ms)
    out = ""
    chars = Char[c for c in f]
    i = 1
    while i <= length(chars)
        c, n = chars[i], Int64(1)
        while i + n <= length(chars) && chars[i + n] == c
            n += 1
        end
        i += n
        if c == 'y' || c == 'Y'
            out = _cat(out, _padded(n == 2 ? mod(y, Int64(100)) : y, n))
        elseif c == 'm'
            out = _cat(out, _padded(m, n))
        elseif c == 'd'
            out = _cat(out, _padded(d, n))
        elseif c == 'H'
            out = _cat(out, _padded(r ÷ 3_600_000, n))
        elseif c == 'I'
            out = _cat(out, _padded(mod(r ÷ 3_600_000 + 11, Int64(12)) + 1, n))
        elseif c == 'p'
            out = _cat(out, r < 43_200_000 ? "AM" : "PM")
        elseif c == 'M'
            out = _cat(out, _padded((r ÷ 60_000) % 60, n))
        elseif c == 'S'
            out = _cat(out, _padded((r ÷ 1000) % 60, n))
        elseif c == 's'
            out = _cat(out, _padded(r % 1000, Int64(3)))
        elseif c == 'u' || c == 'U'
            out = _cat(out, c == 'u' ? _short(_MONTHS[m]) : _MONTHS[m])
        elseif c == 'e' || c == 'E'
            name = _WEEKDAYS[mod(fld(ms, _DAY_MS) - 1, Int64(7)) + 1]
            out = _cat(out, c == 'e' ? _short(name) : name)
        else
            for _ in 1:n
                out = _cat(out, string(c))
            end
        end
    end
    return out
end

"The ticks of an axis whose numbers stand for dates or categories."
function _dim_ticks(spec::TickSpec, dim::DimSpec)::TickSpec
    dim.kind == DIM_NUMBER && return spec
    dim.kind == DIM_UNIT && return _with(spec, spec.log, dim.unit)
    if dim.kind == DIM_CATEGORY
        spec.mode == TICKS_AUTO || return spec
        n = Int64(length(dim.names))
        return _tick_spec(TICKS_VALUES_LABELS, n; values = Float64[Float64(i) for i in 1:n], labels = dim.names)
    end
    (spec.mode == TICKS_AUTO || spec.mode == TICKS_DATES) || return spec
    return _tick_spec(dim.kind == DIM_TIME ? TICKS_TIMES : TICKS_DATES, spec.n_ideal)
end
