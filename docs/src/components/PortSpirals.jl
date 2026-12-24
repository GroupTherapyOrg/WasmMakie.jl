# PortSpirals.jl: Spirals in inferno

import WasmMakie as WM

function _build_portspirals(m::Int64, turns::Int64, seed::Int64)
    WM.set_theme!(WM.theme_minimal())
    n = 100
    x = Vector{Float64}(undef, n)
    s = UInt64(seed) * UInt64(977)
    fig = WM.Figure(size = (720, 480))
    ax = WM.Axis(fig[1, 1])
    colors = WM.resample_cmap(:inferno, m)
    for i in 1:m
        r1, s = _rand01(s)
        r2, s = _rand01(s)
        r3, s = _rand01(s)
        r4, s = _rand01(s)
        r5, s = _rand01(s)
        h = floor(3.0 * r3) - 1.0
        sx = r4 < 0.5 ? -1.0 : 1.0
        sy = r5 < 0.5 ? -1.0 : 1.0
        px = Vector{Float64}(undef, n)
        py = Vector{Float64}(undef, n)
        for q in 1:n
            p = (1.0 + r1) + (Float64(turns) * 3.141592653589793 - 1.0 - r1) * Float64(q - 1) / Float64(n - 1)
            px[q] = h + sx * r2 * cos(p) / p
            py[q] = sy * r2 * sin(p) / p
        end
        WM.lines!(ax, px, py; color = colors[i], linewidth = 1.5)
    end
    WM.hidedecorations!(ax; grid = false)
    WM.set_theme!()
    return fig
end

function _rand01(s::UInt64)::Tuple{Float64, UInt64}
    t = s * UInt64(6364136223846793005) + UInt64(1442695040888963407)
    return (Float64(t >> 33) / 2147483648.0, t)
end

@island hydrate = :visible function PortSpirals()
    m, set_m = create_signal(Int64(200))
    turns, set_turns = create_signal(Int64(6))
    seed, set_seed = create_signal(Int64(123))

    create_effect(
        () -> begin
            fig = _build_portspirals(m(), turns(), seed())
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    return Div(
        :class => "wm-stage w-full",
        Div(
            :class => "w-full overflow-x-auto bg-white",
            Canvas(
                :width => 720,
                :height => 480,
                :style => "display:block;width:100%;max-width:720px;margin:0 auto;height:auto;",
                Symbol("aria-label") => "Spirals in inferno",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap justify-center gap-2 w-full px-4 py-3 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "curves"),
                Input(
                    :type => "range",
                    :min => "10",
                    :max => "300",
                    :step => "10",
                    :value => "200",
                    :on_input => set_m,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "curves",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    m,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "turns (π)"),
                Input(
                    :type => "range",
                    :min => "2",
                    :max => "16",
                    :step => "1",
                    :value => "6",
                    :on_input => set_turns,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "turns (π)",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    turns,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "seed"),
                Input(
                    :type => "range",
                    :min => "1",
                    :max => "300",
                    :step => "1",
                    :value => "123",
                    :on_input => set_seed,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "seed",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    seed,
                ),
            ),
        ),
    )
end
