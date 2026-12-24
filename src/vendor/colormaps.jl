# Colormaps by name, from lists of colors and through `cgrad`. The named maps come from
# ColorSchemes.jl by way of Makie (License: MIT, see VENDORED.md); reftests/gen_colormaps.jl
# writes them. All names work on the host. A wasm module carries the common ones, and
# `colormap"name"` adds any other one.

"""
    ColormapSpec

The colors of a colormap, blended between neighbors unless `categorical`.
"""
struct ColormapSpec
    colors::Vector{NTuple{4, Float64}}
    reversed::Bool
    alpha::Float64
    categorical::Bool # no blending between the colors
    by_value::Bool # from `Categorical`: a colorbar shows one block per value
end
ColormapSpec(colors::Vector{NTuple{4, Float64}}, reversed::Bool, alpha::Float64, categorical::Bool) =
    ColormapSpec(colors, reversed, alpha, categorical, false)
Base.:(==)(a::ColormapSpec, b::ColormapSpec) =
    a.reversed == b.reversed && a.alpha == b.alpha && a.colors == b.colors && a.categorical == b.categorical &&
    a.by_value == b.by_value

# ── Named maps ───────────────────────────────────────────────────────────────
const _ALL_COLORMAPS_FILE = joinpath(dirname(@__DIR__), "..", "assets", "colormaps.txt")
include_dependency(_ALL_COLORMAPS_FILE)
const _ALL_COLORMAPS = read(_ALL_COLORMAPS_FILE, String)

@inline function _digit6(c::UInt8)::Int64
    c >= UInt8('a') && return Int64(c) - 71
    c >= UInt8('A') && return Int64(c) - 65
    c >= UInt8('0') && return Int64(c) + 4
    return c == UInt8('+') ? 62 : 63
end
function _digits6(s, at::Int64, n::Int64)::Int64
    v = Int64(0)
    for k in 0:(n - 1)
        v = 64 * v + _digit6(s[at + k])
    end
    return v
end
function _color6(s, at::Int64)::NTuple{4, Float64}
    v = _digits6(s, at, Int64(4))
    return (Float64(v ÷ 65536) / 255.0, Float64((v ÷ 256) % 256) / 255.0, Float64(v % 256) / 255.0, 1.0)
end

"The colors of the map whose line starts at byte `at`; see the generator for the format."
function _read_colormap(text::String, at::Int64)::Vector{NTuple{4, Float64}}
    s = codeunits(text)
    while s[at] != UInt8(':')
        at += 1
    end
    n = Int64(0)
    at += 1
    while s[at] != UInt8(':')
        n = 10 * n + Int64(s[at]) - 48
        at += 1
    end
    at += 1
    out = Vector{NTuple{4, Float64}}(undef, n)
    if s[at] == UInt8('=')
        for i in 1:n
            out[i] = _color6(s, at + 4 * i - 3)
        end
        return out
    end
    a = _color6(s, at + 2)
    out[1] = a
    i = Int64(1)
    while i < n
        at += 6
        j = _digits6(s, at, Int64(2)) + 1
        b = _color6(s, at + 2)
        for k in (i + 1):j
            w = Float64(k - i) / Float64(j - i)
            out[k] = (a[1] + w * (b[1] - a[1]), a[2] + w * (b[2] - a[2]), a[3] + w * (b[3] - a[3]), 1.0)
        end
        i, a = j, b
    end
    return out
end

_lower(c::UInt8)::UInt8 = UInt8('A') <= c <= UInt8('Z') ? c + 0x20 : c
"Start of the line of a map, 0 if it is not there. `loose` ignores case."
function _find_colormap(text::String, name::String, loose::Bool)::Int64
    s, q = codeunits(text), codeunits(name)
    at, last, n = Int64(1), Int64(length(s)), Int64(length(q))
    while at + n <= last
        same = s[at + n] == UInt8(':')
        k = Int64(1)
        while same && k <= n
            same = s[at + k - 1] == q[k] || loose && _lower(s[at + k - 1]) == _lower(q[k])
            k += 1
        end
        same && return at
        while s[at] != UInt8('\n')
            at += 1
        end
        at += 1
    end
    return Int64(0)
end

function _named_colormap(name::String)::Vector{NTuple{4, Float64}}
    for loose in (false, true)
        at = _find_colormap(_CORE_COLORMAPS, name, loose)
        at > 0 && return _read_colormap(_CORE_COLORMAPS, at)
    end
    return _rare_colormap(name)
end
function _rare_colormap(name::String)::Vector{NTuple{4, Float64}}
    for loose in (false, true)
        at = _find_colormap(_ALL_COLORMAPS, name, loose)
        at > 0 && return _read_colormap(_ALL_COLORMAPS, at)
    end
    error(_msg("WasmMakie: there is no colormap ", name, "; `available_gradients()` lists them"))
end
# A wasm module does not carry all maps.
WasmTarget.@wasm_overlay _rare_colormap(name::String)::Vector{NTuple{4, Float64}} =
    error(_cat("WasmMakie: write colormap\"...\" to use this colormap in a wasm module: ", name))

"""
    colormap"name"

A colormap by name, like `:name`. It also works in compiled code for the less common maps,
because the module then carries exactly this one.
"""
macro colormap_str(name)
    at = _find_colormap(_ALL_COLORMAPS, String(name), false)
    at == 0 && error("WasmMakie: there is no colormap $name; `available_gradients()` lists them")
    line = String(split(SubString(_ALL_COLORMAPS, at), '\n'; limit = 2)[1])
    return :(_custom_colormap(_read_colormap($line, Int64(1))))
end

"Print the names of all colormaps."
function available_gradients(io::IO = stdout)
    println(io, "Gradient Symbol/Strings:")
    foreach(l -> isempty(l) || println(io, split(l, ':')[1]), split(_ALL_COLORMAPS, '\n'))
    return nothing
end

"""
    Reverse(cmap)

A colormap from its last color to its first.
"""
struct Reverse
    cmap::ColormapSpec
end
Reverse(s::Symbol) = Reverse(to_colormap_spec(s))
Reverse(r::Reverse) = Reverse(_flipped(r.cmap))
_flipped(c::ColormapSpec) =
    ColormapSpec(c.colors, !c.reversed, c.alpha, c.categorical, c.by_value)
Reverse(t::Tuple{Any, Real}) = Reverse(to_colormap_spec(t))

to_colormap_spec(c::ColormapSpec) = c
to_colormap_spec(s::Symbol) = to_colormap_spec(String(s))
to_colormap_spec(r::Reverse) = _flipped(r.cmap)
function to_colormap_spec(t::Tuple{Any, Real})
    base = to_colormap_spec(t[1])
    return ColormapSpec(base.colors, base.reversed, Float64(t[2]), base.categorical, base.by_value)
end
_custom_colormap(colors::Vector{NTuple{4, Float64}}, categorical::Bool = false) =
    ColormapSpec(colors, false, 1.0, categorical)
"A vector of colors is a gradient through them."
to_colormap_spec(v::AbstractVector) =
    _custom_colormap(NTuple{4, Float64}[_color(c) for c in v])
to_colormap_spec(t::Tuple{Any, Any, Vararg{Any}}) =
    _custom_colormap(append!(NTuple{4, Float64}[], map(_color, t)))
to_colormap_spec(s::AbstractString) = _custom_colormap(_named_colormap(String(s)))

function _sample_colors(spec::ColormapSpec, t::Float64)::NTuple{4, Float64}
    cs = spec.colors
    n = length(cs)
    if spec.categorical || n == 1
        # Makie reads such a colormap at 256 places.
        c = cs[spec.by_value ? Int64(round(t * Float64(n - 1))) + 1 : min(n, Int64(floor(round(t * 255.0) / 255.0 * Float64(n))) + 1)]
        return (c[1], c[2], c[3], c[4] * spec.alpha)
    end
    pos = t * Float64(n - 1)
    i = min(n - 1, Int64(floor(pos)) + 1)
    w = pos - Float64(i - 1)
    a = cs[i]
    b = cs[i + 1]
    return (
        a[1] * (1.0 - w) + b[1] * w, a[2] * (1.0 - w) + b[2] * w, a[3] * (1.0 - w) + b[3] * w,
        (a[4] * (1.0 - w) + b[4] * w) * spec.alpha,
    )
end

"""
    cgrad(colormap, [n or stops]; categorical = false, rev = false, alpha = 1, scale = identity)

A colormap from a name or a list of colors. A number gives `n` colors, a vector the
positions of the colors (or, with `categorical`, the borders between them).
"""
function cgrad(
    colormap = :viridis; categorical::Bool = false, rev::Bool = false, alpha::Real = 1.0,
    scale = identity,
)
    base = to_colormap_spec(colormap)
    colors = base.colors
    if scale !== identity
        spec = _custom_colormap(colors, categorical)
        f = _scale_code(scale)
        log_like = f.code != SCALE_IDENTITY
        lo, hi = log_like ? (_apply_scale(f, 1.0), _apply_scale(f, 1.0e3)) : (0.0, 1.0)
        colors = NTuple{4, Float64}[
            sample_colormap(spec, (_apply_scale(f, 1.0 + 999.0 * (i - 1) / 255) - lo) / (hi - lo))
                for i in 1:256
        ]
    end
    return ColormapSpec(colors, rev != base.reversed, Float64(alpha), categorical)
end
function cgrad(colormap, n::Integer; kwargs...)
    kw = values(kwargs)
    return cgrad(resample_cmap(colormap, n); kw...)
end
function cgrad(colormap, stops::AbstractVector{<:Real}; categorical::Bool = false, kwargs...)
    n = length(stops)
    lo = Float64(stops[1])
    span = Float64(stops[n]) - lo
    base = to_colormap_spec(colormap)
    # Continuous: one color per stop. Categorical: one color between two stops.
    k = categorical ? n - 1 : n
    cs = length(base.colors) == k ? base.colors : resample_cmap(colormap, k)
    out = Vector{NTuple{4, Float64}}(undef, 256)
    for i in 1:256
        t = lo + span * Float64(i - 1) / 255.0
        j = 1
        while j < n - 1 && t >= Float64(stops[j + 1])
            j += 1
        end
        if categorical
            out[i] = cs[j]
        else
            a = Float64(stops[j])
            w = (t - a) / (Float64(stops[j + 1]) - a)
            out[i] = sample_colormap(_custom_colormap(cs[j:(j + 1)]), w)
        end
    end
    return cgrad(_custom_colormap(out); categorical, kwargs...)
end

"`n` colors spread over a colormap."
resample_cmap(cmap, n::Integer)::Vector{NTuple{4, Float64}} = to_colormap(cmap; n = Int64(n))

"The first `n` colors of a categorical palette, or `n` samples of a list."
function categorical_colors(cmap, n::Integer, cycle::Bool = false)::Vector{NTuple{4, Float64}}
    spec = to_colormap_spec(cmap)
    src = to_colormap(spec)
    cycle || length(src) >= n || error(
        "Not enough colors for number of categories. Categories: $n, colors: $(length(src))",
    )
    return NTuple{4, Float64}[src[mod1(i, length(src))] for i in 1:n]
end

"""
    sample_colormap(spec::ColormapSpec, t::Float64) -> NTuple{4,Float64}
    sample_colormap(spec::ColormapSpec, value::Float64, lo::Float64, hi::Float64) -> NTuple{4,Float64}

Sample a colormap at normalized coordinate `t ∈ [0, 1]` (or data value mapped
through `[lo, hi]`). Non-finite values map to transparent `(0, 0, 0, 0)`.
"""
function sample_colormap(spec::ColormapSpec, t::Float64)::NTuple{4, Float64}
    isfinite(t) || return (0.0, 0.0, 0.0, 0.0)
    tc = t < 0.0 ? 0.0 : (t > 1.0 ? 1.0 : t)
    spec.reversed && (tc = 1.0 - tc)
    return _sample_colors(spec, tc)
end

function sample_colormap(
    spec::ColormapSpec,
    value::Float64,
    lo::Float64,
    hi::Float64,
)::NTuple{4, Float64}
    isfinite(value) || return (0.0, 0.0, 0.0, 0.0)
    t = hi == lo ? 0.5 : (value - lo) / (hi - lo)
    return sample_colormap(spec, t)
end

"The colormap as Makie's contour plots read it: 256 places, blended where two steps meet."
function _blended_steps(spec::ColormapSpec)::ColormapSpec
    spec.categorical && !spec.by_value || return spec
    return ColormapSpec(
        NTuple{4, Float64}[sample_colormap(spec, Float64(k) / 255.0) for k in 0:255], false, 1.0, false,
    )
end

"The colors of a colormap, or `n` colors spread over it."
function to_colormap(cmap; n::Int64 = Int64(0))::Vector{NTuple{4, Float64}}
    spec = to_colormap_spec(cmap)
    m = Int64(length(spec.colors))
    k = n > 0 ? n : m
    out = Vector{NTuple{4, Float64}}(undef, k)
    for i in 1:k
        if k == m # exactly the stored colors, also when they do not blend
            c = spec.colors[spec.reversed ? m + 1 - i : i]
            out[i] = (c[1], c[2], c[3], c[4] * spec.alpha)
        else
            out[i] = sample_colormap(spec, Float64(i - 1) / Float64(max(k - 1, 1)))
        end
    end
    return out
end
