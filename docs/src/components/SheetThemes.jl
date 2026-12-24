# SheetThemes.jl: one figure under six Makie themes

import WasmMakie as WM

function _build_sheetthemes(theme::Int64, fontsize::Int64)
    if theme == 2
        WM.set_theme!(WM.theme_dark())
    elseif theme == 3
        WM.set_theme!(WM.theme_black())
    elseif theme == 4
        WM.set_theme!(WM.theme_ggplot2())
    elseif theme == 5
        WM.set_theme!(WM.theme_minimal())
    elseif theme == 6
        WM.set_theme!(WM.theme_light())
    else
        WM.set_theme!()
    end
    WM.update_theme!(fontsize = Float64(fontsize))
    fig = WM.Figure(size = (1080, 420))
    a = WM.Axis(fig[1, 1]; title = "Same code, new theme", xlabel = "time", ylabel = "signal")
    b = WM.Axis(fig[1, 2]; title = "Bars", xlabel = "group", ylabel = "count")
    for k in 1:4
        x = Float64[]
        y = Float64[]
        for i in 1:60
            t = 8.0 * Float64(i - 1) / 59.0
            push!(x, t)
            push!(y, sin(t + 0.6 * Float64(k)) + 0.4 * Float64(k))
        end
        WM.lines!(a, x, y; label = k == 1 ? "a" : k == 2 ? "b" : k == 3 ? "c" : "d", linewidth = 3)
        WM.barplot!(b, [Float64(k)], [Float64(k * k % 7 + 1)])
    end
    WM.Legend(fig[1, 3], a, "Series")
    WM.set_theme!()
    return fig
end

@island hydrate = :visible function SheetThemes()
    theme, set_theme = create_signal(Int64(1))
    fontsize, set_fontsize = create_signal(Int64(14))

    create_effect(
        () -> begin
            fig = _build_sheetthemes(theme(), fontsize())
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    return Div(
        :class => "wm-stage w-full",
        Div(
            :class => "w-full overflow-x-auto bg-white",
            Canvas(
                :width => 1080,
                :height => 420,
                :style => "display:block;width:100%;min-width:640px;height:auto;",
                Symbol("aria-label") => "one figure under six Makie themes",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap justify-center gap-2 w-full px-4 py-3 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Button(
                :type => "button",
                :on_click => () -> set_theme(Int64(1)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "default",
            ),
            Button(
                :type => "button",
                :on_click => () -> set_theme(Int64(2)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "dark",
            ),
            Button(
                :type => "button",
                :on_click => () -> set_theme(Int64(3)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "black",
            ),
            Button(
                :type => "button",
                :on_click => () -> set_theme(Int64(4)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "ggplot2",
            ),
            Button(
                :type => "button",
                :on_click => () -> set_theme(Int64(5)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "minimal",
            ),
            Button(
                :type => "button",
                :on_click => () -> set_theme(Int64(6)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "light",
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "font size"),
                Input(
                    :type => "range",
                    :min => "10",
                    :max => "24",
                    :step => "1",
                    :value => "14",
                    :on_input => set_fontsize,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "font size",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    fontsize,
                ),
            ),
        ),
    )
end
