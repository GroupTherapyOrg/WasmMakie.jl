# Plots data with units from Unitful: `lines([1, 2]u"km", [3, 4]u"s")`.
module WasmMakieUnitfulExt

import Unitful
import WasmMakie
using WasmMakie: UnitInfo, UNIT_FIXED, UNIT_LENGTH, UNIT_TIME, Axis, Axis3, _xdim!, _ydim!, _zdim!, _more_dims,
    _sideways, _indices, _xlimit!, _ylimit!, _zlimit!

const _One = Union{Unitful.Quantity, Unitful.LogScaled}
const _Many = AbstractVector{<:_One}

_text(u)::String = replace(
    string(u), "^-" => "⁻", (string("^", k) => string(c) for (k, c) in zip(0:9, "⁰¹²³⁴⁵⁶⁷⁸⁹"))...,
)
"`num / den` for a power of ten or another factor, so that round numbers stay round."
_parts(f::Float64) = f < 1.0 && isinteger(round(1 / f, sigdigits = 12)) ? (1.0, round(1 / f, sigdigits = 12)) : (f, 1.0)

function _info(::Type{U}) where {U <: Unitful.FreeUnits}
    unit = U()
    label = _text(unit)
    parts = U.parameters[1]
    dim = Unitful.dimension(unit)
    base = Unitful.upreferred(unit)
    zero_at_zero = Unitful.uconvert(base, 0.0 * unit) == 0.0 * base
    zero_at_zero || return UnitInfo(UNIT_FIXED, 1.0, 1.0, label, label, 1.0, Int64(1), label)
    num, den = _parts(Float64(Unitful.ustrip(Unitful.uconvert(base, 1.0 * unit))))
    family, symbol, size, power = UNIT_FIXED, label, 1.0, Int64(1)
    if length(parts) == 1
        p = parts[1]
        if typeof(p).parameters[2] == Unitful.𝐋 && isinteger(p.power)
            family, symbol, power = UNIT_LENGTH, _text(Unitful.abbr(p)), Int64(p.power)
            one_ = Unitful.FreeUnits{(typeof(p)(0, 1),), Unitful.𝐋, nothing}()
            size = Float64(Unitful.ustrip(Unitful.uconvert(Unitful.m, 1.0 * one_)))^power
        elseif dim == Unitful.𝐓
            family = UNIT_TIME
        end
    end
    return UnitInfo(family, num, den, label, symbol, size, power, family == UNIT_TIME ? "time" : string(dim))
end
# Worked out while compiling, so that nothing of it is left to do in WebAssembly.
@generated WasmMakie._unit_info(::Type{Unitful.Quantity{T, D, U}}) where {T <: Real, D, U <: Unitful.FreeUnits} = _info(U)
@generated function WasmMakie._unit_info(::Type{Q}) where {Q <: Union{Unitful.LogScaled, Unitful.Quantity{<:Unitful.LogScaled}}}
    label = string(Q <: Unitful.Quantity ? Unitful.unit(Q) : Unitful.logunit(Q))
    return UnitInfo(UNIT_FIXED, 1.0, 1.0, label, label, 1.0, Int64(1), label)
end
WasmMakie._unit_value(q::Unitful.Quantity{<:Real})::Float64 = Float64(q.val)
WasmMakie._unit_value(q::_One)::Float64 = Float64(Unitful.ustrip(q))
WasmMakie._unit_of(u::Unitful.FreeUnits) = WasmMakie._unit_info(typeof(1.0 * u))

function WasmMakie._to_dim(old::WasmMakie.DimSpec, v::AbstractArray{T}) where {T <: _One}
    r = isconcretetype(T) ? WasmMakie._add_unit(old, WasmMakie._unit_info(T), Float64[WasmMakie._unit_value(x) for x in v]) :
        _mixed(old, vec(v))
    return WasmMakie._with_shape(v, r)
end
"A list with several units, such as `[1u\"m\", 2u\"km\"]`."
function _mixed(old::WasmMakie.DimSpec, v)
    out = Float64[]
    dim = old
    for x in v
        a, dim = WasmMakie._to_dim(dim, x)
        push!(out, a)
    end
    return (out, dim)
end
function WasmMakie._to_dim(old::WasmMakie.DimSpec, v::T) where {T <: _One}
    a, dim = WasmMakie._add_unit(old, WasmMakie._unit_info(T), Float64[WasmMakie._unit_value(v)])
    return (a[1], dim)
end
WasmMakie._is_dim(::_Many)::Bool = true

WasmMakie.@dim_methods _Many _One
for f in (:hist!, :density!, :stephist!, :ecdfplot!)
    @eval WasmMakie.$f(ax::WasmMakie.Axis, v::_Many; kwargs...) =
        WasmMakie.$f(ax, WasmMakie._finite_values(WasmMakie._xdim!(ax, v)); kwargs...)
end

end
