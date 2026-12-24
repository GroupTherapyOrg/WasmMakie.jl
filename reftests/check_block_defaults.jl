# Compares WasmMakie's block attribute tables with live Makie:
#   julia --project=<env with CairoMakie + WasmMakie> reftests/check_block_defaults.jl
# Fails on any missing attribute, extra attribute, or different default.
import CairoMakie, WasmMakie
const M, W = CairoMakie.Makie, WasmMakie

const INTERACTION_ONLY = r"(key|lock|button|_mod|rectzoom|^zoommode)$"
const TABLES = [(:Slider, W.SliderAttrs), (:IntervalSlider, W.IntervalSliderAttrs), (:Toggle, W.ToggleAttrs), (:Button, W.ButtonAttrs),
    (:Checkbox, W.CheckboxAttrs), (:Menu, W.MenuAttrs), (:Textbox, W.TextboxAttrs), (:Label, W.LabelAttrs), (:Box, W.BoxAttrs), (:Colorbar, W.ColorbarAttrs),
    (:Axis, W.AxisAttrs), (:Axis3, W.Axis3Attrs), (:PolarAxis, W.PolarAxisAttrs), (:Legend, W.LegendAttrs)]
# Handled by the block constructor (they depend on the plot), not the table.
const CONSTRUCTOR_ONLY = Dict(
    :Slider => (:range, :startvalue, :value), :IntervalSlider => (:range, :startvalues, :interval), :Menu => (:options, :selection),
    :Textbox => (:stored_string, :displayed_string, :validator),
    :Axis => (:limits, :aspect), :Axis3 => (:limits, :aspect, :targetlimits),
    :Legend => (:label, :linepoints, :markerpoints, :polypoints),
    :Colorbar => (:colormap, :colorrange, :limits, :lowclip, :highclip))

rgba(c) = (x = M.to_color(c); Float64.((M.red(x), M.green(x), M.blue(x), M.alpha(x))))
same(a::Tuple, b::Tuple) = length(a) == length(b) && all(isapprox.(a, b; atol = 1e-6, nans = true))
# Makie's size types live in GridLayoutBase; compare them field by field.
const GLB = M.GridLayoutBase
same_size(w, m) = false
same_size(w, ::Union{GLB.Auto, M.Automatic}) = w == W.auto_size()
same_size(w, ::Nothing) = w.kind == W.SIZE_FILL
same_size(w, m::Union{Real, GLB.Fixed}) = w == W.fixed_size(Float64(m isa Real ? m : m.x))
same_size(w, m::GLB.Relative) = w == W.relative_size(Float64(m.x))

function matches(K, w, m)
    K === :Side && return m isa M.Automatic && w == -1
    K === :Align && return m isa GLB.Inside && w == W.Inside()
    K === :Size && return same_size(w, m)
    K === :Col && return same(w, rgba(m))
    (K === :Num || K === :Count) && return isapprox(w, m; atol = 1e-6)
    K === :OptNum && return m isa Real ? isapprox(w, m) : isnan(w)
    K === :Sides && return same(w, m isa Real ? ntuple(_ -> Float64(m), 4) : Float64.(Tuple(m)))
    K === :Pair && return same(w, m isa Real ? (Float64(m), Float64(m)) : Float64.(Tuple(m)))
    K === :OptCol && return m isa M.Automatic && isnan(w[1])
    K === :OptPair && return same(w, Tuple(v isa Real ? Float64(v) : v === :origin ? -Inf : NaN for v in m))
    K === :TextTurn && return m isa M.Automatic && w == (0.0, 0.0)
    K === :OptHAlign && return m isa M.Automatic && isnan(w)
    K === :OptFlag && return m isa M.Automatic && w == -1
    K === :OptAlign && return m isa M.Automatic && all(isnan, w)
    K === :Ticks && m isa M.LinearTicks && return (w.mode, w.n_ideal) == (W.TICKS_LINEAR, m.n_ideal)
    K === :Ticks && m isa M.AngularTicks && return (w.mode, w.factor, w.suffix) == (W.TICKS_ANGULAR, m.label_factor, m.suffix)
    K === :Ticks && return m isa M.Automatic && w.mode == W.TICKS_AUTO
    K === :Fmt && return m isa M.Automatic && w.mode == W.FORMAT_AUTO
    K === :MinorTicks && return m isa M.IntervalsBetween && w.n == m.n && w.mirror == m.mirror
    K === :Dash && return w.code == W.attr_convert(Val(:Dash), m).code
    K === :Range && return m isa M.Automatic && isnan(w[1])
    K === :Grid && return m isa M.Automatic ? w.rows == 0 : (w.rows, w.values) == (size(m, 1), vec(m))
    (K === :Box2 || K === :Shape || K === :Turn3 || K === :Points3) && return true # drawn in check_plots.jl
    K === :Marker && m isa M.BezierPath && return length(w.path) == length(m.commands) # shape: check_plots.jl
    expected = W.attr_convert(Val(K), m)
    return K === :Font ? (w.weight, w.italic) == (expected.weight, expected.italic) : w == expected
end
function inherit_key(ex)
    ex isa Expr || return nothing
    if ex.head === :call && ex.args[1] === :inherit
        ex.args[3] isa QuoteNode && return ex.args[3].value
        return inherit_key(ex.args[4])
    end
    if ex.head === :macrocall && ex.args[1] === Symbol("@inherit")
        return only(a.value for a in ex.args[3:end] if a isa QuoteNode && a.value in fieldnames(W.ThemeGlobals))
    elseif ex.head === :call && ex.args[1] === :theme
        return ex.args[3].value
    end
    return nothing
end
kindname(::Val{K}) where {K} = K

function check()
    bad = 0; n = 0; noop = 0; unimplemented = String[]
    for (block, T) in TABLES
        exprs = M.attribute_default_expressions(getfield(M, block))
        names = W.attribute_names(T); skip = get(CONSTRUCTOR_ONLY, block, ())
        for k in setdiff(keys(exprs), names, skip); bad += 1; println("MISSING $block.$k = ", exprs[k]); end
        for k in setdiff(names, keys(exprs)); bad += 1; println("EXTRA   $block.$k"); end
        table = T()
        for k in intersect(names, keys(exprs))
            if W.attr_kind(T, Val(k)) isa Val{:NoOp}
                # Only event handling may be a no-op (CairoMakie ignores it too).
                # Anything else accepted-but-unused is a gap and is reported as one.
                occursin(INTERACTION_ONLY, string(k)) ? (noop += 1) : push!(unimplemented, "$block.$k")
                continue
            end
            n += 1
            src = exprs[k]; K = kindname(W.attr_kind(T, Val(k)))
            ex = src isa AbstractString ? Meta.parse(src) : src
            # `@inherit :key fallback` and `theme(scene, :key)` resolve from the theme:
            # compare the key, since the value depends on the active theme.
            key = inherit_key(ex); ours = get(Dict(W.attribute_inherits(T)), k, nothing)
            if key !== ours
                bad += 1; println("INHERIT $block.$k: Makie=$key ours=$ours"); continue
            end
            key === nothing || continue
            # `inherit(scene, (:Axis, :xgridcolor), default)` looks at the theme's Axis section first.
            if ex isa Expr && ex.head === :call && ex.args[1] === :inherit
                pair = k => ex.args[3].args[2].value
                pair in W._POLAR_FROM_AXIS || (bad += 1; println("INHERIT $block.$pair"))
                ex = ex.args[4]
            end
            v = Core.eval(M, ex)
            matches(K, getproperty(table, k), v) || (bad += 1; println("DIFFERS $block.$k: Makie=$v ours=", getproperty(table, k)))
        end
    end
    println(bad == 0 ? "OK" : "FAILED", ": $n defaults compared, $bad problems; $noop interaction-only no-ops")
    isempty(unimplemented) || println("ACCEPTED BUT UNIMPLEMENTED (", length(unimplemented), "): ", join(unimplemented, " "))
    return bad
end
exit(check() == 0 ? 0 : 1)
