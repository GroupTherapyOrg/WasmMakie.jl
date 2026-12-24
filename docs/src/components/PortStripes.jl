# PortStripes.jl: Striped bars

import WasmMakie as WM

function _rand01(s::UInt64)::Tuple{Float64, UInt64}
    t = s * UInt64(6364136223846793005) + UInt64(1442695040888963407)
    return (Float64(t >> 33) / 2147483648.0, t)
end

function _build_portstripes(seed::Int64, width::Int64, tile::Int64)
    names = ["white", "orange", "#00800080", "yellow", "#0000FFD9", "black"]
    lines = [[(1.0, 1.0)], [(1.0, -1.0)], [(1.0, 0.0)], [(0.0, 1.0)], [(1.0, 1.0), (1.0, -1.0)], [(1.0, 0.0), (0.0, 1.0)]]
    s = UInt64(seed) * UInt64(977)
    fig = WM.Figure(size = (720, 480))
    ax = WM.Axis(fig[1, 1]; xticks = (collect(1.0:8.0), ["grey", "orange", "/", "\\", "-", "|", "x", "+"]))
    WM.barplot!(ax, [1.0, 2.0], [1.0, 2.0]; strokewidth = 2, color = ["grey", "orange"])
    for k in 1:6
        r, s = _rand01(s)
        stripes = WM.LinePattern(direction = lines[k], width = Float64(width), tilesize = (tile, tile),
            linecolor = names[k], backgroundcolor = names[7 - k])
        WM.barplot!(ax, [Float64(k + 2)], [Float64(k) * (2.0 * r + 1.0)]; color = stripes, strokewidth = 2)
    end
    return fig
end

@island hydrate = :visible function PortStripes()
    seed, set_seed = create_signal(Int64(13))
    width, set_width = create_signal(Int64(5))
    tile, set_tile = create_signal(Int64(20))

    create_effect(
        () -> begin
            fig = _build_portstripes(seed(), width(), tile())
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
                Symbol("aria-label") => "Striped bars",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap justify-center gap-2 w-full px-4 py-3 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "line width"),
                Input(
                    :type => "range",
                    :min => "1",
                    :max => "12",
                    :step => "1",
                    :value => "5",
                    :on_input => set_width,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "line width",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    width,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "spacing"),
                Input(
                    :type => "range",
                    :min => "8",
                    :max => "40",
                    :step => "1",
                    :value => "20",
                    :on_input => set_tile,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "spacing",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    tile,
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
                    :value => "13",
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
