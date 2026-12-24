# PortTextMap.jl: A heatmap with its numbers

import WasmMakie as WM

function _rand01(s::UInt64)::Tuple{Float64, UInt64}
    t = s * UInt64(6364136223846793005) + UInt64(1442695040888963407)
    return (Float64(t >> 33) / 2147483648.0, t)
end

function _build_porttextmap(seed::Int64, turn::Int64, cmap::Int64)
    m, n = 15, 5
    values = Matrix{Float64}(undef, m, n)
    s = UInt64(seed) * UInt64(977)
    for j in 1:n, i in 1:m
        r, s = _rand01(s)
        values[i, j] = r
    end
    words = String[]
    for i in 1:m
        push!(words, "AA" * _LETTERS[(i - 1) ÷ 5 + 1] * _LETTERS[(i - 1) % 5 + 1])
    end
    fig = WM.Figure(size = (1000, 500), fontsize = 18)
    ax = WM.Axis(fig[1, 1]; xticks = (collect(1.0:15.0), words), yticks = (collect(1.0:5.0), _LETTERS),
        xticklabelrotation = Float64(turn) * 0.017453292519943295, xticklabelalign = (:right, :center))
    colors = cmap == 1 ? WM.to_colormap_spec(:plasma) : WM.to_colormap_spec(:viridis)
    hm = WM.heatmap!(ax, values; colormap = colors)
    for j in 1:n, i in 1:m
        k = round(Int64, 100.0 * values[i, j])
        label = k == 100 ? "1.0" : k < 10 ? "0.0" * string(k) : "0." * string(k)
        WM.text!(ax, Float64(i), Float64(j); text = label, color = values[i, j] < 0.3 ? "white" : "black", align = (:center, :center), fontsize = 16)
    end
    WM.Colorbar(fig[1, 2], hm; label = "values", width = 15, ticksize = 15)
    return fig
end
const _LETTERS = ["A", "B", "C", "D", "E"]

@island hydrate = :visible function PortTextMap()
    seed, set_seed = create_signal(Int64(123))
    turn, set_turn = create_signal(Int64(60))
    cmap, set_cmap = create_signal(Int64(1))

    create_effect(
        () -> begin
            fig = _build_porttextmap(seed(), turn(), cmap())
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    return Div(
        :class => "wm-stage w-full",
        Div(
            :class => "w-full overflow-x-auto bg-white",
            Canvas(
                :width => 1000,
                :height => 500,
                :style => "display:block;width:100%;max-width:1000px;margin:0 auto;height:auto;",
                Symbol("aria-label") => "A heatmap with its numbers",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap justify-center gap-2 w-full px-4 py-3 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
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
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "label angle"),
                Input(
                    :type => "range",
                    :min => "0",
                    :max => "90",
                    :step => "5",
                    :value => "60",
                    :on_input => set_turn,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "label angle",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    turn,
                ),
            ),
            Button(
                :type => "button",
                :on_click => () -> set_cmap(Int64(1)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "plasma",
            ),
            Button(
                :type => "button",
                :on_click => () -> set_cmap(Int64(2)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "viridis",
            ),
        ),
    )
end
