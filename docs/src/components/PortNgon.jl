# PortNgon.jl: Nested polygons

import WasmMakie as WM

function _build_portngon(n::Int64, turn::Int64, dark::Int64)
    dark == 1 ? WM.set_theme!(WM.theme_black()) : WM.set_theme!(WM.theme_light())
    kbw = ["#152949", "#0F437D", "#0C5EAF", "#017BE4", "#8098D2", "#CDB770", "#F8D73A", "#FCF9F3"]
    phase = Float64(turn) * 0.017453292519943295
    centric = Vector{Tuple{Float64, Float64}}[]
    circular = Vector{Tuple{Float64, Float64}}[]
    values = Float64[]
    for i in 3:n
        r = 3.0 / Float64(i)^1.5
        ring = Tuple{Float64, Float64}[]
        for m in 1:i
            t = 6.283185307179586 * Float64(m) / Float64(i) + phase * Float64(i - 2)
            push!(ring, (r * sin(t), r * cos(t)))
        end
        push!(centric, ring)
        idx = i - 2
        th = 6.283185307179586 * Float64(idx - 1) / Float64(n - 2)
        h, k = 0.7071067811865476 * sin(th), 0.7071067811865476 * cos(th)
        small = Tuple{Float64, Float64}[]
        for m in 1:i
            t = 6.283185307179586 * Float64(m) / Float64(i) - phase
            push!(small, (h + 0.15 / sqrt(Float64(idx)) * sin(t), k + 0.15 / sqrt(Float64(idx)) * cos(t)))
        end
        push!(circular, small)
        push!(values, Float64(idx))
    end
    fig = WM.Figure(size = (600, 480))
    ax = WM.Axis(fig[1, 1]; aspect = WM.DataAspect())
    WM.poly!(ax, centric; color = values, colormap = kbw)
    WM.poly!(ax, circular; color = values, colormap = kbw)
    WM.hidedecorations!(ax; grid = false)
    WM.hidespines!(ax)
    WM.set_theme!()
    return fig
end

@island hydrate = :visible function PortNgon()
    n, set_n = create_signal(Int64(20))
    turn, set_turn = create_signal(Int64(0))
    dark, set_dark = create_signal(Int64(1))

    create_effect(
        () -> begin
            fig = _build_portngon(n(), turn(), dark())
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    return Div(
        :class => "wm-stage w-full",
        Div(
            :class => "w-full overflow-x-auto bg-black",
            Canvas(
                :width => 600,
                :height => 480,
                :style => "display:block;width:100%;max-width:600px;margin:0 auto;height:auto;",
                Symbol("aria-label") => "Nested polygons",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap justify-center gap-2 w-full px-4 py-3 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "polygons"),
                Input(
                    :type => "range",
                    :min => "5",
                    :max => "40",
                    :step => "1",
                    :value => "20",
                    :on_input => set_n,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "polygons",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    n,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "turn"),
                Input(
                    :type => "range",
                    :min => "0",
                    :max => "120",
                    :step => "1",
                    :value => "0",
                    :on_input => set_turn,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "turn",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    turn,
                ),
            ),
            Button(
                :type => "button",
                :on_click => () -> set_dark(Int64(1)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "black",
            ),
            Button(
                :type => "button",
                :on_click => () -> set_dark(Int64(0)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "light",
            ),
        ),
    )
end
