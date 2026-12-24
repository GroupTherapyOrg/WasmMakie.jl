# Attribute tables — the closed-world replacement for Makie's `Attributes`
# (`Dict{Symbol,Any}` + Observables).
#
# One declarative table per block generates a concrete mutable struct holding
# Makie's documented defaults, plus:
#   - validated, converting keyword application (`_setattrs!`)
#   - "was this set explicitly?" bits, so themes merge exactly like Makie's
#     nested `Attributes` (a value equal to the default still counts as set)
#   - `@inherit`-style fallbacks to theme globals (`_resolve_attrs!`)
#
# Everything is resolved at compile time from the keyword names, so unused
# attributes cost nothing in the wasm module.

abstract type AttributeTable end

"Makie's `automatic` placeholder: let the library pick the value."
struct Automatic end
const automatic = Automatic()

"Thrown when a block or theme section is given a keyword Makie does not define."
struct InvalidAttributeError <: Exception
    msg::String
end
Base.showerror(io::IO, e::InvalidAttributeError) = print(io, "InvalidAttributeError: ", e.msg)

# ── Attribute kinds: storage type + conversion from user input ───────────────
struct DashSpec
    code::Int64
    pattern::Vector{Float64}
end

"Resolved font selection: family code, CSS weight, and italic flag."
struct FontSpec
    family::Int64 # -1 = take the family from the theme
    weight::Int64
    italic::Int64
end

"""
Tick label format: `FORMAT_AUTO`, or a `Format.jl`-style string such as
`"{:.2f} ms"` split into prefix, precision and suffix.
"""
struct TickFormat
    mode::Int64
    prefix::String
    precision::Int64 # -1 = shortest
    suffix::String
end
const FORMAT_AUTO = Int64(0)
const FORMAT_FIXED = Int64(1)
const FORMAT_HOST = Int64(3) # a function, `precision` is its number in `_HOST_VALUES`
const FORMAT_DATE = Int64(2) # `prefix` holds a date format

"Minor ticks: `n` intervals per major interval, or explicit positions."
struct MinorTickSpec
    n::Int64
    mirror::Bool
    values::Vector{Float64}
end

struct MarkerSpec
    code::Int64
    char::String
    path::Vector{PathCommand} # outline of a `MARKER_PATH`
    columns::Int64 # of a `MARKER_IMAGE`, whose pixels go row by row from the top
    pixels::Vector{NTuple{4, Float64}}
end
MarkerSpec(code::Int64, char::String) = MarkerSpec(code, char, PathCommand[])
MarkerSpec(code::Int64, char::String, path::Vector{PathCommand}) = MarkerSpec(code, char, path, Int64(0), RGBA4[])
"Whether a marker is more than a code and a letter."
_has_shape(m::MarkerSpec)::Bool = m.code == MARKER_PATH || m.code == MARKER_IMAGE

"The four theme font slots that `:regular`, `:bold`, ... resolve to."
struct ThemeFonts
    regular::FontSpec
    bold::FontSpec
    italic::FontSpec
    bold_italic::FontSpec
end

function _resolve_font(t::ThemeFonts, f::FontSpec)::FontSpec
    f.family >= 0 && return f
    if f.weight >= 600
        return f.italic == 1 ? t.bold_italic : t.bold
    end
    return f.italic == 1 ? t.italic : t.regular
end

const RGBA4 = NTuple{4, Float64}
const CLEAR = (0.0, 0.0, 0.0, 0.0)
"A small table of numbers or colors, by column."
struct ColorGrid
    rows::Int64
    values::Vector{Float64} # empty when the colors are given
    colors::Vector{RGBA4}
end
"A 3D shape for legends, with a number per corner if it is colored by a colormap."
struct ShapeMesh
    points::Vector{NTuple{3, Float64}}
    normals::Vector{NTuple{3, Float64}} # empty = not shaded
    faces::Vector{Int64}
    values::Vector{Float64}
end
const NO_GRID = ColorGrid(Int64(0), Float64[], RGBA4[])
const NO_SHAPE = ShapeMesh(NTuple{3, Float64}[], NTuple{3, Float64}[], Int64[], Float64[])

"""
A large setting that a table keeps by reference. Reading it from the table gives the value itself.

Julia gives an object over 2,024 bytes its own memory, at a low address on Linux, and
WasmTarget cannot store an object from there in a module. This keeps every table smaller.
"""
mutable struct Kept{T}
    const value::T
end
Base.convert(::Type{Kept{T}}, v::T) where {T} = Kept{T}(v)
@inline _kept(v) = v
@inline _kept(v::Kept) = v.value
@inline Base.getproperty(a::AttributeTable, s::Symbol) = _kept(getfield(a, s))

const _KIND_STORAGE = Dict{Symbol, Any}(
    :Col => RGBA4,
    :Num => Float64,
    :OptNum => Float64, # NaN = automatic / nothing
    :Size => SizeSpec, # number, Fixed, Relative, Auto or nothing (fill)
    :Flag => Bool,
    :Txt => String,
    :Count => Int64,
    :HAlign => Float64,
    :VAlign => Float64,
    :Dash => DashSpec,
    :Sides => NTuple{4, Float64}, # (left, right, bottom, top)
    :Pair => NTuple{2, Float64},
    :Flags2 => NTuple{2, Bool},
    :Font => FontSpec,
    :OptAlign => NTuple{2, Float64}, # (NaN, NaN) = automatic
    :Ticks => Kept{TickSpec},
    :Fmt => Kept{TickFormat},
    :MinorTicks => MinorTickSpec,
    :Scale => ScaleSpec,
    :OptFlag => Int64, # -1 = automatic, 0 = false, 1 = true
    :OptHAlign => Float64, # NaN = automatic
    :Code => Int64, # enumerated option, see `_option_code`
    :Count2 => Int64, # line cap / join style code
    :Cmap => ColormapSpec,
    :Marker => MarkerSpec,
    :OptCol => RGBA4, # NaN = automatic
    :OptPair => NTuple{2, Float64}, # NaN = automatic, -Inf = :origin
    :TextTurn => NTuple{2, Float64}, # (mode, angle)
    :Turn => Float64, # :horizontal, :vertical or an angle
    :Side => Int64, # -1 = automatic, 0 = down, 1 = up
    :Align => Kept{AlignMode},
    :Range => NTuple{2, Float64}, # NaN = automatic
    :Box2 => NTuple{4, Float64}, # x and y limits
    :Grid => ColorGrid,
    :Shape => ShapeMesh, # empty = automatic
    :Direction => NTuple{3, Float64},
    :Turn3 => NTuple{3, NTuple{3, Float64}},
    :Points3 => Vector{NTuple{3, Float64}},
    :NoOp => Nothing, # accepted for source compatibility, no effect
)

attr_convert(::Val{:Col}, v)::RGBA4 = _color(v)
attr_convert(::Val{:Num}, v)::Float64 = Float64(v)
attr_convert(::Val{:OptNum}, v::Real)::Float64 = Float64(v)
attr_convert(::Val{:OptNum}, ::Union{Nothing, Automatic})::Float64 = NaN
attr_convert(::Val{:Size}, v::Real)::SizeSpec = fixed_size(Float64(v))
attr_convert(::Val{:Size}, v::SizeSpec)::SizeSpec = v
attr_convert(::Val{:Size}, ::Automatic)::SizeSpec = auto_size()
attr_convert(::Val{:Size}, ::Nothing)::SizeSpec = SizeSpec(SIZE_FILL, 0.0)
attr_convert(::Val{:Flag}, v)::Bool = Bool(v)
attr_convert(::Val{:Txt}, v)::String = _text_string(v)
attr_convert(::Val{:Count}, v)::Int64 = Int64(v)

attr_convert(::Val{:HAlign}, v::Real)::Float64 = Float64(v)
function attr_convert(::Val{:HAlign}, v::Symbol)::Float64
    v === :left && return 0.0
    v === :center && return 0.5
    v === :right && return 1.0
    throw(ArgumentError("invalid horizontal alignment; use :left, :center, :right or a number"))
end
attr_convert(::Val{:VAlign}, v::Real)::Float64 = Float64(v)
function attr_convert(::Val{:VAlign}, v::Symbol)::Float64
    v === :bottom && return 0.0
    v === :center && return 0.5
    v === :top && return 1.0
    throw(ArgumentError("invalid vertical alignment; use :bottom, :center, :top or a number"))
end

attr_convert(::Val{:Dash}, v::DashSpec)::DashSpec = v
function attr_convert(::Val{:Dash}, v)::DashSpec
    code, pattern = _parse_linestyle(v)
    return DashSpec(code, pattern)
end

function attr_convert(::Val{:Sides}, v::Real)::NTuple{4, Float64}
    x = Float64(v)
    return (x, x, x, x)
end
attr_convert(::Val{:Sides}, v::Tuple{Real, Real, Real, Real})::NTuple{4, Float64} =
    (Float64(v[1]), Float64(v[2]), Float64(v[3]), Float64(v[4]))

function attr_convert(::Val{:Pair}, v::Real)::NTuple{2, Float64}
    x = Float64(v)
    return (x, x)
end
attr_convert(::Val{:Pair}, v::Tuple{Real, Real})::NTuple{2, Float64} =
    (Float64(v[1]), Float64(v[2]))

attr_convert(::Val{:Pair}, v)::NTuple{2, Float64} =
    error("WasmMakie: expected a number or a tuple of two numbers")

attr_convert(::Val{:OptCol}, ::Union{Nothing, Automatic})::RGBA4 = (NaN, NaN, NaN, NaN)
attr_convert(::Val{:OptCol}, v)::RGBA4 = _color(v)
_opt_limit(v::Real)::Float64 = Float64(v)
_opt_limit(::Union{Nothing, Automatic})::Float64 = NaN
_opt_limit(v::Symbol)::Float64 =
    v === :origin ? -Inf : throw(ArgumentError("limits must be numbers, nothing or :origin"))
attr_convert(::Val{:OptPair}, v::Tuple{Any, Any})::NTuple{2, Float64} =
    (_opt_limit(v[1]), _opt_limit(v[2]))
const TURN_AUTO, TURN_HORIZONTAL, TURN_RADIAL, TURN_ALIGNED, TURN_ANGLE = 0.0, 1.0, 2.0, 3.0, 4.0
attr_convert(::Val{:TextTurn}, ::Automatic)::NTuple{2, Float64} = (TURN_AUTO, 0.0)
attr_convert(::Val{:TextTurn}, v::Real)::NTuple{2, Float64} = (TURN_ANGLE, Float64(v))
function attr_convert(::Val{:TextTurn}, v::Symbol)::NTuple{2, Float64}
    v === :horizontal && return (TURN_HORIZONTAL, 0.0)
    v === :radial && return (TURN_RADIAL, 0.0)
    v === :aligned && return (TURN_ALIGNED, 0.0)
    throw(ArgumentError("label rotation must be :horizontal, :radial, :aligned or an angle"))
end

attr_convert(::Val{:Flags2}, v::Bool)::NTuple{2, Bool} = (v, v)
attr_convert(::Val{:Flags2}, v::Tuple{Bool, Bool})::NTuple{2, Bool} = v

attr_convert(::Val{:Font}, v::FontSpec)::FontSpec = v
function attr_convert(::Val{:Font}, v::Symbol)::FontSpec
    v === :regular && return FontSpec(Int64(-1), Int64(400), Int64(0))
    v === :bold && return FontSpec(Int64(-1), Int64(700), Int64(0))
    v === :italic && return FontSpec(Int64(-1), Int64(400), Int64(1))
    (v === :bold_italic || v === :bolditalic) &&
        return FontSpec(Int64(-1), Int64(700), Int64(1))
    return FontSpec(_font_family_code(v), Int64(400), Int64(0))
end
function attr_convert(::Val{:Font}, v::AbstractString)::FontSpec
    name = lowercase(String(v))
    return FontSpec(
        _font_family_code(v),
        occursin("bold", name) ? Int64(700) : Int64(400),
        (occursin("italic", name) || occursin("oblique", name)) ? Int64(1) : Int64(0),
    )
end

attr_convert(::Val{:Turn}, v::Real)::Float64 = Float64(v)
attr_convert(::Val{:Turn}, v::Symbol)::Float64 = v === :horizontal ? 0.0 : v === :vertical ? 0.5 * pi :
    throw(ArgumentError("orientation must be :horizontal, :vertical or an angle"))
attr_convert(::Val{:Side}, ::Automatic)::Int64 = Int64(-1)
attr_convert(::Val{:Side}, v::Symbol)::Int64 = v === :down ? Int64(0) : v === :up ? Int64(1) :
    throw(ArgumentError("direction must be :up, :down or automatic"))
attr_convert(::Val{:Align}, v::AlignMode)::AlignMode = v
attr_convert(::Val{:NoOp}, v)::Nothing = nothing
attr_convert(::Val{:Range}, ::Union{Nothing, Automatic})::NTuple{2, Float64} = (NaN, NaN)
attr_convert(::Val{:Range}, v)::NTuple{2, Float64} = (Float64(v[1]), Float64(v[2]))
attr_convert(::Val{:Box2}, v)::NTuple{4, Float64} = (_ends2(v[1])..., _ends2(v[2])...)
_ends2(v) = (Float64(first(v)), Float64(last(v)))
function _flat(m::AbstractMatrix{<:Real})::Vector{Float64}
    out = Vector{Float64}(undef, length(m))
    k = 0
    for v in m
        out[k += 1] = Float64(v)
    end
    return out
end
attr_convert(::Val{:Grid}, m::AbstractMatrix{<:Real})::ColorGrid =
    ColorGrid(Int64(size(m, 1)), _flat(m), RGBA4[])
attr_convert(::Val{:Grid}, m::AbstractMatrix)::ColorGrid =
    ColorGrid(Int64(size(m, 1)), Float64[], RGBA4[_color(c) for c in vec(m)])
attr_convert(::Val{:Grid}, ::Automatic)::ColorGrid = NO_GRID
attr_convert(::Val{:Shape}, ::Automatic)::ShapeMesh = NO_SHAPE
attr_convert(::Val{:Points3}, v)::Vector{NTuple{3, Float64}} =
    NTuple{3, Float64}[(Float64(p[1]), Float64(p[2]), Float64(p[3])) for p in v]
attr_convert(::Val{:Direction}, v)::NTuple{3, Float64} = (Float64(v[1]), Float64(v[2]), Float64(v[3]))
attr_convert(::Val{:Turn3}, ::Automatic)::NTuple{3, NTuple{3, Float64}} = ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0))
attr_convert(::Val{:Turn3}, v)::NTuple{3, NTuple{3, Float64}} = _turn3(v)
attr_convert(::Val{:OptFlag}, v::Bool)::Int64 = v ? Int64(1) : Int64(0)
attr_convert(::Val{:OptFlag}, ::Automatic)::Int64 = Int64(-1)
attr_convert(::Val{:OptHAlign}, ::Automatic)::Float64 = NaN
attr_convert(::Val{:OptHAlign}, v)::Float64 = attr_convert(Val{:HAlign}(), v)
attr_convert(::Val{:Cmap}, v)::ColormapSpec = to_colormap_spec(v)
attr_convert(::Val{:Marker}, v::MarkerSpec)::MarkerSpec = v
attr_convert(::Val{:Marker}, v::BezierPath)::MarkerSpec = MarkerSpec(MARKER_PATH, "", v.commands)
attr_convert(::Val{:Marker}, v::Polygon)::MarkerSpec =
    attr_convert(Val{:Marker}(), BezierPath(v))
attr_convert(::Val{:Marker}, ::Type{Circle})::MarkerSpec =
    MarkerSpec(MARKER_PATH, "", PathCommand[MoveTo(0.5, 0.0), EllipticalArc(0.0, 0.0, 0.5, 0.5, 0.0, 0.0, 2.0 * pi)])
attr_convert(::Val{:Marker}, v::AbstractMatrix)::MarkerSpec =
    MarkerSpec(MARKER_IMAGE, "", PathCommand[], Int64(size(v, 2)), RGBA4[_color(v[i, j]) for i in axes(v, 1) for j in axes(v, 2)])
attr_convert(::Val{:Marker}, ::typeof(Rect))::MarkerSpec = MarkerSpec(MARKER_BOX, "")
"A square marker. In Makie it is the fast choice for very many points; here all markers cost the same."
struct FastPixel end
attr_convert(::Val{:Marker}, ::FastPixel)::MarkerSpec = MarkerSpec(MARKER_BOX, "")
function attr_convert(::Val{:Marker}, v)::MarkerSpec
    code, char = _marker_spec(v)
    return MarkerSpec(code, char)
end

attr_convert(::Val{:Count2}, v::Int64)::Int64 = v
function attr_convert(::Val{:Count2}, v::Symbol)::Int64
    (v === :butt || v === :miter) && return Int64(0)
    v === :square && return Int64(1) # Makie's codes, which the drawing functions expect
    v === :round && return Int64(2)
    v === :bevel && return Int64(3)
    throw(ArgumentError("invalid linecap / joinstyle"))
end

attr_convert(::Val{:Code}, v::Int64)::Int64 = v
attr_convert(::Val{:Code}, v::Symbol)::Int64 = _option_code(v)
"Codes of enumerated options; an attribute only ever uses one group of them."
function _option_code(v::Symbol)::Int64
    (v === :bottom || v === :left || v === :vertical || v === :fitzoom) && return Int64(0)
    (v === :top || v === :right || v === :horizontal || v === :fit) && return Int64(1)
    v === :stretch && return Int64(2)
    v === :free && return Int64(3)
    throw(ArgumentError("invalid option"))
end
attr_convert(::Val{:Scale}, v)::ScaleSpec = _scale_code(v)
attr_convert(::Val{:OptAlign}, ::Automatic)::NTuple{2, Float64} = (NaN, NaN)
attr_convert(::Val{:OptAlign}, v::Tuple)::NTuple{2, Float64} =
    (attr_convert(Val{:HAlign}(), v[1]), attr_convert(Val{:VAlign}(), v[2]))

attr_convert(::Val{:Ticks}, ::Automatic)::TickSpec = _parse_ticks(nothing)
attr_convert(::Val{:Ticks}, v)::TickSpec = _parse_ticks(v)

attr_convert(::Val{:MinorTicks}, v::MinorTickSpec)::MinorTickSpec = v
attr_convert(::Val{:MinorTicks}, ::Union{Nothing, Automatic})::MinorTickSpec =
    MinorTickSpec(Int64(2), true, Float64[])
attr_convert(::Val{:MinorTicks}, v::Integer)::MinorTickSpec =
    MinorTickSpec(Int64(v), true, Float64[])
attr_convert(::Val{:MinorTicks}, v::IntervalsBetween)::MinorTickSpec =
    MinorTickSpec(v.n, v.mirror, Float64[])
attr_convert(::Val{:MinorTicks}, v::AbstractVector{<:Real})::MinorTickSpec =
    MinorTickSpec(Int64(0), false, _f64vec(v))

attr_convert(::Val{:Fmt}, v::TickFormat)::TickFormat = v
attr_convert(::Val{:Fmt}, ::Union{Nothing, Automatic})::TickFormat =
    TickFormat(FORMAT_AUTO, "", Int64(-1), "")
attr_convert(::Val{:Fmt}, f::F) where {F <: Function} = TickFormat(FORMAT_HOST, "", _host_number(f), "")
function attr_convert(::Val{:Fmt}, v::AbstractString)::TickFormat
    s = String(v)
    open_ = findfirst('{', s)
    close_ = findfirst('}', s)
    open_ === nothing && close_ === nothing && return TickFormat(FORMAT_DATE, s, Int64(-1), "")
    (open_ === nothing || close_ === nothing || close_ < open_) &&
        throw(ArgumentError("tickformat string needs one `{...}` placeholder"))
    precision = Int64(-1)
    seen_dot = false
    for b in codeunits(s)[(open_ + 1):(close_ - 1)]
        if b == UInt8('.')
            seen_dot = true
            precision = Int64(0)
        elseif seen_dot && UInt8('0') <= b <= UInt8('9')
            precision = 10 * precision + Int64(b - UInt8('0'))
        end
    end
    return TickFormat(FORMAT_FIXED, s[1:prevind(s, open_)], precision, s[nextind(s, close_):end])
end

# ── Table generation ─────────────────────────────────────────────────────────
const _MASK_WORDS = 3 # 192 attributes; Axis3 (144) is the largest Makie block

function attr_kind end

"""
    @attributes TableName begin
        name::Kind = default
        name::Kind = inherit(themekey)
    end

Define a concrete attribute table. Defaults use the same syntax a user would
pass; `inherit(key)` falls back to the theme global `key` unless set.
"""
macro attributes(T, block)
    fields = Expr[]
    defaults = Any[]
    kinds = Expr[]
    resolves = Expr[]
    inherited = Any[]
    names = Symbol[]
    for row in block.args
        row isa LineNumberNode && continue
        (row isa Expr && row.head === :(=)) || error("@attributes: expected `name::Kind = default`")
        name, kind = row.args[1].args
        default = row.args[2]
        haskey(_KIND_STORAGE, kind) || error("@attributes: unknown kind $kind")
        S = _KIND_STORAGE[kind]
        push!(names, name)
        i = length(names)
        push!(fields, :($name::$S))
        push!(kinds, :(@inline attr_kind(::Type{$T}, ::Val{$(QuoteNode(name))}) = Val{$(QuoteNode(kind))}()))
        inherits = default isa Expr && default.head === :call && default.args[1] === :inherit
        if inherits
            key = default.args[2]
            push!(inherited, :($(QuoteNode(name)) => $(QuoteNode(key))))
            word, bit = _mask_position(i)
            push!(
                resolves,
                :(
                    (getfield(a, $word) & $bit) == UInt64(0) &&
                        setfield!(a, $(QuoteNode(name)), getfield(g, $(QuoteNode(key))))
                ),
            )
            # Placeholder until `_resolve_attrs!` runs against a theme.
            default = kind === :Col ? :black :
                kind === :Num ? 14.0 :
                kind === :Count2 ? :butt :
                kind === :Cmap ? :viridis :
                kind === :Marker ? :circle :
                kind === :Font ? :regular :
                error("@attributes: inherit is not defined for kind $kind")
            default isa Symbol && (default = QuoteNode(default))
        end
        push!(defaults, :(attr_convert(Val{$(QuoteNode(kind))}(), $default)))
    end
    length(names) <= 64 * _MASK_WORDS || error("@attributes: too many attributes in $T")
    masks = [:($(Symbol(:_set, w))::UInt64) for w in 1:_MASK_WORDS]
    zeros_ = [:(UInt64(0)) for _ in 1:_MASK_WORDS]
    copies = [:(getfield(a, $(QuoteNode(n)))) for n in names]
    maskcopies = [:(getfield(a, $(QuoteNode(Symbol(:_set, w))))) for w in 1:_MASK_WORDS]
    return esc(
        quote
            mutable struct $T <: AttributeTable
                $(masks...)
                $(fields...)
            end
            $(kinds...)
            $T() = $T($(zeros_...), $(defaults...))
            Base.copy(a::$T) = $T($(maskcopies...), $(copies...))
            attribute_names(::Type{$T}) = $(Tuple(names))
            attribute_inherits(::Type{$T}) = ($(inherited...),)
            function _resolve_attrs!(a::$T, g)
                $(resolves...)
                return a
            end
        end,
    )
end

function _mask_position(i::Integer)
    word, bit = divrem(i - 1, 64)
    return QuoteNode(Symbol(:_set, word + 1)), UInt64(1) << bit
end

@inline _has_attr(::Type{A}, s::Symbol) where {A <: AttributeTable} = hasfield(A, s)

"Was attribute `S` set explicitly (by a theme or a keyword)?"
@generated function _isset(a::A, ::Val{S}) where {A <: AttributeTable, S}
    word, bit = _mask_position(findfirst(==(S), fieldnames(A)) - _MASK_WORDS)
    return :((getfield(a, $word) & $bit) != UInt64(0))
end

"Apply user keywords to a table, converting values and recording what was set."
@generated function _setattrs!(a::A, nt::NamedTuple{N, T}) where {A <: AttributeTable, N, T}
    body = Expr(:block)
    # A format function with given ticks: write the labels now, which also works in wasm.
    for name in N
        s = string(name)
        endswith(s, "tickformat") && fieldtype(T, findfirst(==(name), N)) <: Function || continue
        t = Symbol(s[1:(end - 6)], "s")
        (t in N && fieldtype(T, findfirst(==(t), N)) <: AbstractVector{<:Real}) || continue
        rest = Tuple(n for n in N if n !== name && n !== t)
        return quote
            ticks = _f64vec(getfield(nt, $(QuoteNode(t))))
            labels = String[_text_string(s) for s in getfield(nt, $(QuoteNode(name)))(ticks)]
            _setattrs!(a, NamedTuple{$((t,))}(((ticks, labels),)))
            return _setattrs!(a, NamedTuple{$rest}(nt))
        end
    end
    fields = fieldnames(A)
    for name in N
        i = findfirst(==(name), fields)
        if i === nothing || i <= _MASK_WORDS
            msg = "invalid attribute `$name` for $(replace(string(nameof(A)), "Attrs" => ""))"
            return :(throw(InvalidAttributeError($msg)))
        end
        word, bit = _mask_position(i - _MASK_WORDS)
        q = QuoteNode(name)
        push!(
            body.args,
            :(setfield!(a, $q, convert($(fieldtype(A, i)), attr_convert(attr_kind(A, Val{$q}()), getfield(nt, $q))))),
            :(setfield!(a, $word, getfield(a, $word) | $bit)),
        )
    end
    push!(body.args, :(return a))
    return body
end

"Overlay every attribute explicitly set in `b` onto `a` (Makie theme merging)."
@generated function _overlay_attrs!(a::A, b::A) where {A <: AttributeTable}
    body = Expr(:block)
    for (i, name) in enumerate(fieldnames(A)[(_MASK_WORDS + 1):end])
        word, bit = _mask_position(i)
        q = QuoteNode(name)
        push!(
            body.args,
            :((getfield(b, $word) & $bit) == UInt64(0) || setfield!(a, $q, getfield(b, $q))),
        )
    end
    for w in 1:_MASK_WORDS
        q = QuoteNode(Symbol(:_set, w))
        push!(body.args, :(setfield!(a, $q, getfield(a, $q) | getfield(b, $q))))
    end
    push!(body.args, :(return a))
    return body
end
