# HeroPlot.jl: the 2D figure on the home page.

import WasmMakie as WM
using WasmMakie: band!, heatmap!, hlines!, lines!, scatter!

function _select_hero_colormap(idx::Int64)::WM.ColormapSpec
    if idx == Int64(2)
        return WM.to_colormap_spec(:plasma)
    elseif idx == Int64(3)
        return WM.to_colormap_spec(:inferno)
    elseif idx == Int64(4)
        return WM.to_colormap_spec(:coolwarm)
    end
    return WM.to_colormap_spec(:viridis)
end

function _build_hero_figure(freq::Int64, damp_pct::Int64, cmap_i::Int64)
    damp = Float64(damp_pct) / 100.0
    wave(t) = exp(-damp * t) * sin(freq * t)

    fig = WM.Figure(size = (960, 380))
    ax1 = WM.Axis(fig[1, 1]; title = "Damped wave", xlabel = "t", ylabel = "y")
    ts = collect(range(0.0, 6.0; length = 120))
    ys = wave.(ts)
    err = 0.12 .+ 0.14 .* exp.(-damp .* ts)
    samples = collect(range(0.25, 5.75; length = 14))
    band!(ax1, ts, ys .- err, ys .+ err; color = (WM.Cycled(1), 0.22))
    lines!(ax1, ts, ys; linewidth = 2.2, color = WM.Cycled(1), label = "model")
    scatter!(ax1, samples, wave.(samples); color = WM.Cycled(2), label = "samples")
    hlines!(ax1, [0.0]; color = (:gray, 0.65), linestyle = :dash)
    WM.axislegend(ax1; position = :rt)

    ax2 = WM.Axis(fig[1, 2]; title = "Interference", xlabel = "x", ylabel = "y")
    xs = collect(range(0.0, 2pi; length = 90))
    zs = Float64[
        exp(-0.45 * damp * hypot(x - pi, y - pi)) * sin(freq * x / 2) * cos(freq * y / 2)
        for x in xs, y in xs
    ]
    hm = heatmap!(ax2, xs, xs, zs; colormap = _select_hero_colormap(cmap_i))
    WM.Colorbar(fig[1, 3], hm)
    return fig
end

@island hydrate = :visible function HeroPlot()
    freq, set_freq = create_signal(Int64(3))
    damp_pct, set_damp_pct = create_signal(Int64(25))
    cmap_idx, set_cmap_idx = create_signal(Int64(1))

    create_effect(
        () -> begin
            fig = _build_hero_figure(freq(), damp_pct(), cmap_idx())
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    btn_cls = "wm-btn wm-btn-sm w-8 px-0 font-mono select-none"
    cmap_btn_cls = "wm-btn wm-btn-sm font-mono select-none"

    return Div(
        :class => "wm-stage w-full",
        Div(
            :class => "w-full bg-white px-2 py-2 sm:px-3 sm:py-3",
            Canvas(
                :width => 960,
                :height => 380,
                :style => "display:block;width:100%;height:auto;",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap items-center justify-center gap-3 w-full px-4 py-3.5 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "freq"),
                Button(
                    :type => "button",
                    :on_click => () -> set_freq(max(Int64(1), freq() - Int64(1))),
                    :class => btn_cls,
                    "-",
                ),
                Span(
                    :class =>
                        "text-sm font-mono font-semibold tabular-nums text-[var(--text)] min-w-[2ch] text-center",
                    freq,
                ),
                Button(
                    :type => "button",
                    :on_click => () -> set_freq(min(Int64(8), freq() + Int64(1))),
                    :class => btn_cls,
                    "+",
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "damping %"),
                Button(
                    :type => "button",
                    :on_click => () -> set_damp_pct(max(Int64(5), damp_pct() - Int64(10))),
                    :class => btn_cls,
                    "-",
                ),
                Span(
                    :class =>
                        "text-sm font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-center",
                    damp_pct,
                ),
                Button(
                    :type => "button",
                    :on_click => () -> set_damp_pct(min(Int64(75), damp_pct() + Int64(10))),
                    :class => btn_cls,
                    "+",
                ),
            ),
            Div(
                :class =>
                    "wm-control-bar flex flex-wrap items-center gap-1.5 px-2.5 py-1.5",
                Span(:class => "text-xs font-mono wm-muted px-1", "colormap"),
                Button(
                    :type => "button",
                    :on_click => () -> set_cmap_idx(Int64(1)),
                    :class => cmap_btn_cls,
                    "viridis",
                ),
                Button(
                    :type => "button",
                    :on_click => () -> set_cmap_idx(Int64(2)),
                    :class => cmap_btn_cls,
                    "plasma",
                ),
                Button(
                    :type => "button",
                    :on_click => () -> set_cmap_idx(Int64(3)),
                    :class => cmap_btn_cls,
                    "inferno",
                ),
                Button(
                    :type => "button",
                    :on_click => () -> set_cmap_idx(Int64(4)),
                    :class => cmap_btn_cls,
                    "coolwarm",
                ),
            ),
        ),
    )
end
