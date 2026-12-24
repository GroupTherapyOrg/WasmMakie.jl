# PortStem.jl: Stems under theme_ggplot2

import WasmMakie as WM

function _build_portstem(decay::Int64, freq::Int64, size_::Int64)
    WM.set_theme!(WM.theme_ggplot2())
    wyor = ["#FFFFFF", "#EBE8A6", "#E6C96F", "#E3A744", "#E18126", "#DD5619", "#D50F1D"]
    wcmr = ["#FFFFFF", "#CDE8FE", "#B9CAFE", "#C8A3EC", "#E272BB", "#EB3D70", "#D0210E"]
    t = Float64[]
    v = Float64[]
    k = Float64[]
    t2 = Float64[]
    v2 = Float64[]
    for i in 1:31
        s = 0.3 * Float64(i)
        push!(t, s)
        push!(v, 1.5 * exp(-s * Float64(decay) / 100.0) * cos(s * Float64(freq) / 10.0))
        push!(k, Float64(i))
        push!(t2, s + 0.15)
        push!(v2, -cos(s) / s + 0.25)
    end
    fig = WM.Figure(size = (720, 480))
    ax = WM.Axis(fig[1, 1])
    WM.stem!(ax, t, v; color = k, colormap = wyor, stemcolor = WM.resample_cmap(wcmr, 31), markersize = Float64(size_))
    WM.stem!(ax, t2, v2; color = :transparent, stemwidth = 0.5, marker = :rect, markersize = 10, strokewidth = 1, strokecolor = :black)
    WM.hidedecorations!(ax; grid = false)
    WM.set_theme!()
    return fig
end

@island hydrate = :visible function PortStem()
    decay, set_decay = create_signal(Int64(20))
    freq, set_freq = create_signal(Int64(10))
    size_, set_size_ = create_signal(Int64(12))

    create_effect(
        () -> begin
            fig = _build_portstem(decay(), freq(), size_())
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
                Symbol("aria-label") => "Stems under theme_ggplot2",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap justify-center gap-2 w-full px-4 py-3 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "decay"),
                Input(
                    :type => "range",
                    :min => "0",
                    :max => "60",
                    :step => "1",
                    :value => "20",
                    :on_input => set_decay,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "decay",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    decay,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "frequency"),
                Input(
                    :type => "range",
                    :min => "2",
                    :max => "40",
                    :step => "1",
                    :value => "10",
                    :on_input => set_freq,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "frequency",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    freq,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "marker"),
                Input(
                    :type => "range",
                    :min => "4",
                    :max => "24",
                    :step => "1",
                    :value => "12",
                    :on_input => set_size_,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "marker",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    size_,
                ),
            ),
        ),
    )
end
