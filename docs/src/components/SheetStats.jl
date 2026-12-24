# SheetStats.jl: hist, density, boxplot, violin, ecdfplot, qqnorm

import WasmMakie as WM

# Normal samples from a fixed seed, so every redraw is the same draw.
function _sheet_normals(n::Int64, seed::UInt64)::Vector{Float64}
    out = Float64[]
    s = seed
    for _ in 1:n
        s = s * UInt64(6364136223846793005) + UInt64(1442695040888963407)
        u = (Float64(s >> 33) + 0.5) / 2147483648.0
        s = s * UInt64(6364136223846793005) + UInt64(1442695040888963407)
        w = Float64(s >> 33) / 2147483648.0
        push!(out, sqrt(-2.0 * log(u)) * cos(6.283185307179586 * w))
    end
    return out
end

function _build_sheetstats(n::Int64, bins::Int64, skew_i::Int64)
    skew = Float64(skew_i) / 10.0
    v = _sheet_normals(n, UInt64(7))
    for i in 1:n
        v[i] = v[i] + skew * v[i] * v[i]
    end
    group = Int64[]
    value = Float64[]
    for g in 1:3
        w = _sheet_normals(n, UInt64(100 + g))
        for i in 1:n
            push!(group, g)
            push!(value, Float64(g) * 0.6 + w[i] + skew * w[i] * w[i])
        end
    end
    fig = WM.Figure(size = (1080, 620))
    a = WM.Axis(fig[1, 1]; title = "hist")
    WM.hist!(a, v; bins = bins, strokewidth = 1, strokecolor = :white)
    b = WM.Axis(fig[1, 2]; title = "density")
    WM.density!(b, v; color = (:tomato, 0.35), strokewidth = 2, strokecolor = :tomato)
    c = WM.Axis(fig[1, 3]; title = "boxplot")
    WM.boxplot!(c, group, value; whiskerwidth = 0.4)
    d = WM.Axis(fig[2, 1]; title = "violin")
    WM.violin!(d, group, value; show_median = true, color = ("#9370DB", 0.6))
    e = WM.Axis(fig[2, 2]; title = "ecdfplot")
    WM.ecdfplot!(e, v; linewidth = 2)
    f = WM.Axis(fig[2, 3]; title = "qqnorm")
    WM.qqnorm!(f, v; qqline = :fitrobust, markersize = 7)
    return fig
end

@island hydrate = :visible function SheetStats()
    n, set_n = create_signal(Int64(120))
    bins, set_bins = create_signal(Int64(15))
    skew, set_skew = create_signal(Int64(0))

    create_effect(
        () -> begin
            fig = _build_sheetstats(n(), bins(), skew())
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    return Div(
        :class => "wm-stage w-full",
        Div(
            :class => "w-full overflow-x-auto bg-white",
            Canvas(
                :width => 1080,
                :height => 620,
                :style => "display:block;width:100%;min-width:640px;height:auto;",
                Symbol("aria-label") => "hist, density, boxplot, violin, ecdfplot, qqnorm",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap justify-center gap-2 w-full px-4 py-3 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "samples"),
                Input(
                    :type => "range",
                    :min => "20",
                    :max => "400",
                    :step => "20",
                    :value => "120",
                    :on_input => set_n,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "samples",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    n,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "bins"),
                Input(
                    :type => "range",
                    :min => "4",
                    :max => "40",
                    :step => "1",
                    :value => "15",
                    :on_input => set_bins,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "bins",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    bins,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "skew"),
                Input(
                    :type => "range",
                    :min => "0",
                    :max => "8",
                    :step => "1",
                    :value => "0",
                    :on_input => set_skew,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "skew",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    skew,
                ),
            ),
        ),
    )
end
