# PortEpicycloid.jl: Epicycloids under theme_black

import WasmMakie as WM

function _build_portepicycloid(kmin::Int64, step::Int64, turns::Int64)
    WM.set_theme!(WM.theme_black())
    tron = ["#FF410D", "#6EE2FF", "#F7C530", "#95CC5E", "#D0DFE6", "#F79D1E", "#748AA6"]
    fig = WM.Figure(size = (720, 480))
    ax = WM.Axis(fig[1, 1]; aspect = 1, title = "Epicycloid",
        xlabel = "x(θ) = r(k+1)cos(θ) - r cos((k+1)θ)", ylabel = "y(θ) = r(k+1)sin(θ) - r sin((k+1)θ)")
    n = 1000
    for i in 1:7
        k = Float64(kmin) + Float64(i - 1) * Float64(step) / 10.0
        r = 2.0 * k
        x = Vector{Float64}(undef, n)
        y = Vector{Float64}(undef, n)
        for q in 1:n
            t = Float64(turns) / 10.0 * 3.141592653589793 * Float64(q - 1) / Float64(n - 1)
            x[q] = r * (k + 1.0) * cos(t) - r * cos((k + 1.0) * t)
            y[q] = r * (k + 1.0) * sin(t) - r * sin((k + 1.0) * t)
        end
        WM.lines!(ax, x, y; linewidth = 1.5, color = tron[i], label = string(k))
    end
    WM.Legend(fig[1, 2], ax, "k , r = 2k")
    WM.colsize!(fig, 1, WM.Aspect(1, 1.0))
    WM.set_theme!()
    return fig
end

@island hydrate = :visible function PortEpicycloid()
    kmin, set_kmin = create_signal(Int64(2))
    step, set_step = create_signal(Int64(5))
    turns, set_turns = create_signal(Int64(62))

    create_effect(
        () -> begin
            fig = _build_portepicycloid(kmin(), step(), turns())
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    return Div(
        :class => "wm-stage w-full",
        Div(
            :class => "w-full overflow-x-auto bg-black",
            Canvas(
                :width => 720,
                :height => 480,
                :style => "display:block;width:100%;max-width:720px;margin:0 auto;height:auto;",
                Symbol("aria-label") => "Epicycloids under theme_black",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap justify-center gap-2 w-full px-4 py-3 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "first k"),
                Input(
                    :type => "range",
                    :min => "1",
                    :max => "6",
                    :step => "1",
                    :value => "2",
                    :on_input => set_kmin,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "first k",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    kmin,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "k step × 10"),
                Input(
                    :type => "range",
                    :min => "1",
                    :max => "20",
                    :step => "1",
                    :value => "5",
                    :on_input => set_step,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "k step × 10",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    step,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "angle (π/10)"),
                Input(
                    :type => "range",
                    :min => "2",
                    :max => "80",
                    :step => "1",
                    :value => "62",
                    :on_input => set_turns,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "angle (π/10)",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    turns,
                ),
            ),
        ),
    )
end
