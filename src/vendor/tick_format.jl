# VENDORED from Makie v0.24.11 — src/tick_format.jl (pure-Julia Showoff/Dragon4
# tick formatter). License: MIT (see VENDORED.md).
#
# WASM-DIVERGENCE: scientific labels return a concrete `TickLabel`
# (base text + superscript text) instead of Makie's RichText spans, and
# decimal formatting uses a self-contained WasmGC-safe integer-limb Dragon4
# converter instead of `Base.Ryu` (dropping Ryu's large static lookup tables
# from compiled `.wasm` modules).

const MINUS_SIGN = "−" # U+2212, as upstream

"""
    TickLabel(text, sup)

One tick label: `text` is the rendered string (`"0.25"`, or the scientific
base `"1.5×10"`), `sup` the superscript exponent text (`""` for plain labels,
`"−9"` for `1.5×10⁻⁹`).
"""
struct TickLabel
    text::String
    sup::String
end

Base.:(==)(a::TickLabel, b::TickLabel) = a.text == b.text && a.sup == b.sup

# ── Pure-Julia Float32 / Float64 Decimal Formatting (Zero Base.Ryu) ───────────

function _pow10_f64(k::Int64)::Float64
    k == Int64(0) && return 1.0
    neg = k < Int64(0)
    e = neg ? -k : k
    e > Int64(308) && return neg ? 0.0 : Inf
    acc = 1.0
    b = 10.0
    while e > Int64(0)
        isodd(e) && (acc *= b)
        e >>= 1
        e > Int64(0) && (b *= b)
    end
    return neg ? (1.0 / acc) : acc
end

# Shortest decimal power-of-10 exponent e10 for Float32(y_in) (Ryu reduce_shortest parity).
function _float32_e10(y_in::AbstractFloat)::Int
    yf = abs(Float32(y_in))
    (yf == 0.0f0 || !isfinite(yf)) && return 0
    y64 = Float64(yf)
    etop = Int64(floor(log10(y64)))
    for p in (etop + Int64(1)):Int64(-1):(etop - Int64(9))
        if p >= Int64(0)
            s = _pow10_f64(p)
            m = round(y64 / s)
            Float32(m * s) == yf && return Int(p)
        else
            s = _pow10_f64(-p)
            m = round(y64 * s)
            Float32(m / s) == yf && return Int(p)
        end
    end
    return Int(etop - Int64(7))
end

const _LIMB_BASE = UInt64(1_000_000_000)

function _bu_trim!(a::Vector{UInt64})
    while !isempty(a) && a[end] == UInt64(0)
        pop!(a)
    end
    return a
end

function _bu_from_u64(x::UInt64)::Vector{UInt64}
    x == UInt64(0) && return UInt64[]
    out = UInt64[]
    v = x
    while v > UInt64(0)
        push!(out, v % _LIMB_BASE)
        v = div(v, _LIMB_BASE)
    end
    return out
end

function _bu_mul_u64!(a::Vector{UInt64}, m::UInt64)
    isempty(a) && return a
    if m == UInt64(0)
        empty!(a)
        return a
    end
    m == UInt64(1) && return a
    carry = UInt64(0)
    for i in eachindex(a)
        v = a[i] * m + carry
        a[i] = v % _LIMB_BASE
        carry = div(v, _LIMB_BASE)
    end
    while carry > UInt64(0)
        push!(a, carry % _LIMB_BASE)
        carry = div(carry, _LIMB_BASE)
    end
    return a
end

function _bu_mul_pow2!(a::Vector{UInt64}, k::Int64)
    k <= Int64(0) && return a
    rem_bits = k
    chunk = UInt64(1) << 28
    while rem_bits >= Int64(28)
        _bu_mul_u64!(a, chunk)
        rem_bits -= Int64(28)
    end
    rem_bits > Int64(0) && _bu_mul_u64!(a, UInt64(1) << rem_bits)
    return a
end

function _bu_mul_pow5!(a::Vector{UInt64}, k::Int64)
    k <= Int64(0) && return a
    rem_p = k
    p5_12 = UInt64(244_140_625)
    while rem_p >= Int64(12)
        _bu_mul_u64!(a, p5_12)
        rem_p -= Int64(12)
    end
    while rem_p > Int64(0)
        _bu_mul_u64!(a, UInt64(5))
        rem_p -= Int64(1)
    end
    return a
end

function _bu_cmp(a::Vector{UInt64}, b::Vector{UInt64})::Int64
    na = Int64(length(a))
    nb = Int64(length(b))
    na != nb && return na < nb ? Int64(-1) : Int64(1)
    i = na
    while i >= Int64(1)
        a[i] != b[i] && return a[i] < b[i] ? Int64(-1) : Int64(1)
        i -= Int64(1)
    end
    return Int64(0)
end

function _bu_sub!(a::Vector{UInt64}, b::Vector{UInt64})
    borrow = Int64(0)
    nb = length(b)
    for i in eachindex(a)
        bi = i <= nb ? Int64(b[i]) : Int64(0)
        v = Int64(a[i]) - bi - borrow
        if v < Int64(0)
            v += Int64(_LIMB_BASE)
            borrow = Int64(1)
        else
            borrow = Int64(0)
        end
        a[i] = UInt64(v)
    end
    return _bu_trim!(a)
end

function _unpack_f64(ax::Float64)::Tuple{UInt64, Int64, Int64}
    bits = reinterpret(UInt64, ax)
    frac = bits & UInt64(0x000f_ffff_ffff_ffff)
    bexp = Int64((bits >> 52) & UInt64(0x7ff))
    if bexp == Int64(0)
        top = Int64(51)
        while top > Int64(0) && ((frac >> top) == UInt64(0))
            top -= Int64(1)
        end
        return frac, Int64(-1074), top
    else
        return frac | (UInt64(1) << 52), bexp - Int64(1075), Int64(52)
    end
end

function _exact_digits(ax::Float64, p::Int64, is_fixed::Bool)::Tuple{Vector{UInt8}, Int64}
    sig, e2, top_bit = _unpack_f64(ax)
    e10 = Int64(floor(Float64(e2 + top_bit) * 0.3010299956639812))
    p2 = e2 - e10
    p5 = -e10
    num = _bu_from_u64(sig)
    den = UInt64[UInt64(1)]
    p2 > Int64(0) ? _bu_mul_pow2!(num, p2) : _bu_mul_pow2!(den, -p2)
    p5 > Int64(0) ? _bu_mul_pow5!(num, p5) : _bu_mul_pow5!(den, -p5)

    while _bu_cmp(num, den) < Int64(0)
        _bu_mul_u64!(num, UInt64(10))
        e10 -= Int64(1)
    end
    den10 = copy(den)
    _bu_mul_u64!(den10, UInt64(10))
    while _bu_cmp(num, den10) >= Int64(0)
        den = den10
        den10 = copy(den)
        _bu_mul_u64!(den10, UInt64(10))
        e10 += Int64(1)
    end

    ndigits = is_fixed ? (e10 + Int64(1) + p) : (Int64(1) + p)
    if ndigits <= Int64(0)
        if ndigits == Int64(0)
            half = copy(den)
            _bu_mul_u64!(half, UInt64(5))
            if _bu_cmp(num, half) > Int64(0)
                return UInt8[UInt8('1')], e10 + Int64(1)
            end
        end
        return UInt8[], e10
    end

    nlen = Int(ndigits)
    digits = Vector{UInt8}(undef, nlen)
    for k in 1:nlen
        d = UInt8(0)
        while _bu_cmp(num, den) >= Int64(0)
            _bu_sub!(num, den)
            d += UInt8(1)
        end
        digits[k] = UInt8('0') + d
        k < nlen && _bu_mul_u64!(num, UInt64(10))
    end

    _bu_mul_pow2!(num, Int64(1))
    cmp = _bu_cmp(num, den)
    last_digit = Int64(digits[nlen] - UInt8('0'))
    if cmp > Int64(0) || (cmp == Int64(0) && isodd(last_digit))
        i = nlen
        while i >= 1
            if digits[i] < UInt8('9')
                digits[i] += UInt8(1)
                break
            end
            digits[i] = UInt8('0')
            i -= 1
        end
        if i == 0
            digits[1] = UInt8('1')
            for j in 2:nlen
                digits[j] = UInt8('0')
            end
            is_fixed && push!(digits, UInt8('0'))
            e10 += Int64(1)
        end
    end
    return digits, e10
end

function _write_fixed(x_in::AbstractFloat, precision::Integer)::String
    x = Float64(x_in)
    isnan(x) && return "NaN"
    neg = signbit(x)
    isinf(x) && return neg ? "-Inf" : "Inf"
    p = precision < 0 ? Int64(0) : Int64(precision)
    ax = abs(x)
    buf = UInt8[]
    neg && push!(buf, UInt8('-'))
    if ax == 0.0
        push!(buf, UInt8('0'))
        if p > Int64(0)
            push!(buf, UInt8('.'))
            for _ in 1:Int(p)
                push!(buf, UInt8('0'))
            end
        end
        return String(buf)
    end
    digits, e10 = _exact_digits(ax, p, true)
    if isempty(digits)
        push!(buf, UInt8('0'))
        if p > Int64(0)
            push!(buf, UInt8('.'))
            for _ in 1:Int(p)
                push!(buf, UInt8('0'))
            end
        end
        return String(buf)
    end
    if e10 >= Int64(0)
        int_n = Int(e10 + Int64(1))
        for i in 1:int_n
            push!(buf, digits[i])
        end
        if p > Int64(0)
            push!(buf, UInt8('.'))
            for i in (int_n + 1):length(digits)
                push!(buf, digits[i])
            end
        end
    else
        push!(buf, UInt8('0'))
        if p > Int64(0)
            push!(buf, UInt8('.'))
            zlead = min(Int(p), Int(-e10 - Int64(1)))
            for _ in 1:zlead
                push!(buf, UInt8('0'))
            end
            for i in eachindex(digits)
                push!(buf, digits[i])
            end
        end
    end
    return String(buf)
end

# Translated verbatim from Makie _plain_label_precision
function _plain_label_precision(xs)
    e10max = -(e10min = typemax(Int))
    for y in xs
        isfinite(y) || continue
        if isapprox(y, 0, atol = 1.0e-16)
            e10 = min(e10min, 0)
        else
            e10 = _float32_e10(y)
        end
        e10min = min(e10min, e10)
        e10max = max(e10max, e10)
    end
    return min(-e10min, -e10max + 16)
end

function _scientific_label_precision(xs)
    ys = Float64[]
    for x in xs
        isfinite(x) || continue
        if x == 0.0
            push!(ys, 0.0)
        else
            z = log10(abs(Float64(x)))
            push!(ys, round(10.0^(z - floor(z)); sigdigits = 15))
        end
    end
    return _plain_label_precision(ys)
end

"`a * b`. In wasm Julia's general `string` with many arguments takes a lot of code."
function _cat(a::String, b::String)::String
    n = ncodeunits(a)
    out = Vector{UInt8}(undef, n + ncodeunits(b))
    for i in 1:n
        out[i] = codeunit(a, i)
    end
    for i in 1:ncodeunits(b)
        out[n + i] = codeunit(b, i)
    end
    return String(out)
end

_word(s::String)::String = s
_word(s::Symbol)::String = String(s)
_word(x)::String = string(x)
"The text `before`, `value`, `after`."
_msg(before::String, value, after::String = "")::String = _cat(_cat(before, _word(value)), after)

_replace_leading_hyphen(s::AbstractString) = startswith(s, '-') ?
    _cat(MINUS_SIGN, String(SubString(s, 2))) :
    String(s)

function _format_plain_label(x::AbstractFloat, precision::Integer; minus_sign::Bool = true)
    s = _write_fixed(x, precision)
    return minus_sign ? _replace_leading_hyphen(s) : s
end

"Format `xs` as plain decimal strings with a uniform precision (Makie parity)."
function format_ticks_plain(xs::AbstractArray{<:AbstractFloat}; minus_sign::Bool = true)
    precision = _plain_label_precision(xs)
    return [_format_plain_label(x, precision; minus_sign = minus_sign) for x in xs]
end

function _split_scientific(x_in::AbstractFloat, precision::Integer)
    x = Float64(x_in)
    neg = signbit(x)
    ax = abs(x)
    p = precision < 0 ? Int64(0) : Int64(precision)
    buf = UInt8[]
    neg && push!(buf, UInt8('-'))
    if ax == 0.0
        push!(buf, UInt8('0'))
        if p > Int64(0)
            push!(buf, UInt8('.'))
            for _ in 1:Int(p)
                push!(buf, UInt8('0'))
            end
        end
        return _replace_leading_hyphen(String(buf)), 0
    end
    digits, e10 = _exact_digits(ax, p, false)
    push!(buf, digits[1])
    if p > Int64(0)
        push!(buf, UInt8('.'))
        for i in 2:length(digits)
            push!(buf, digits[i])
        end
    end
    return _replace_leading_hyphen(String(buf)), Int(e10)
end

function _strip_trailing_zeros(s::AbstractString)
    cu = codeunits(s)
    has_dot = false
    for b in cu
        b == UInt8('.') && (has_dot = true; break)
    end
    has_dot || return String(s)
    last_i = length(cu)
    while last_i >= 1 && cu[last_i] == UInt8('0')
        last_i -= 1
    end
    if last_i >= 1 && cu[last_i] == UInt8('.')
        last_i -= 1
    end
    out = Vector{UInt8}(undef, last_i)
    for i in 1:last_i
        out[i] = cu[i]
    end
    return String(out)
end

function _has_only_zero_fraction(base::AbstractString)
    cu = codeunits(base)
    dot_i = 0
    for i in 1:length(cu)
        if cu[i] == UInt8('.')
            dot_i = i
            break
        end
    end
    dot_i == 0 && return true
    for i in (dot_i + 1):length(cu)
        cu[i] == UInt8('0') || return false
    end
    return true
end

function _pick_label_style(xs)
    isempty(xs) && return :plain
    x_min = Float64(xs[1])
    x_max = Float64(xs[1])
    for i in 2:length(xs)
        v = Float64(xs[i])
        v < x_min && (x_min = v)
        v > x_max && (x_max = v)
    end
    return (x_max != x_min && abs(log10(x_max - x_min)) > 4) ? :scientific : :plain
end

"""
    format_ticks_auto(xs) -> Vector{TickLabel}

The default linear-axis tick formatter (Makie parity): plain labels for
ordinary ranges, scientific `base×10^exp` labels beyond 4 orders of
magnitude. WASM-DIVERGENCE: returns `TickLabel`s, not RichText.
"""
function format_ticks_auto(xs::AbstractArray{<:AbstractFloat})
    if _pick_label_style(xs) === :plain
        plain = format_ticks_plain(xs)
        out = TickLabel[]
        for i in eachindex(plain)
            push!(out, TickLabel(plain[i], ""))
        end
        return out
    end

    precision = _scientific_label_precision(xs)
    pairs = Union{Nothing, Tuple{String, Int}}[]
    for x in xs
        if iszero(x)
            push!(pairs, nothing)
        else
            p = _split_scientific(x, precision)
            push!(pairs, (String(p[1]), p[2]))
        end
    end

    can_strip = true
    for p in pairs
        if p !== nothing && !_has_only_zero_fraction(p[1])
            can_strip = false
        end
    end

    out = TickLabel[]
    for p in pairs
        if p === nothing
            push!(out, TickLabel("0", ""))
        else
            base, exponent = p
            base_clean = can_strip ? _strip_trailing_zeros(base) : base
            exp_str = exponent < 0 ?
                _cat(MINUS_SIGN, string(-exponent)) :
                string(exponent)
            push!(out, TickLabel(_cat(base_clean, "×10"), exp_str))
        end
    end
    return out
end
