# HeroPlot.jl: Live interactive WasmGC @island on the landing page.
# Compiles pure-Julia WasmMakie plotting code (Figure, Axis, lines!, band!,
# scatter!, hlines!, axislegend, heatmap!, Colorbar) to external WasmGC.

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

function _build_hero_figure(freq_i::Int64, damp_pct::Int64, cmap_i::Int64)
    freq = Float64(freq_i)
    damp = Float64(damp_pct) / 100.0
    cmap = _select_hero_colormap(cmap_i)

    fig = WM.Figure(size = (960.0, 380.0))

    # Left panel: damped harmonic response + confidence band + sample points
    ax1 = WM.Axis(
        fig[1, 1];
        title = "Damped Signal & Confidence Band",
        xlabel = "t",
        ylabel = "Response",
    )

    n = Int64(120)
    ts = Float64[]
    ys = Float64[]
    lo = Float64[]
    hi = Float64[]
    i = Int64(0)
    while i < n
        t = Float64(i) / Float64(n - Int64(1)) * 6.0
        env = exp(-damp * t)
        y = env * sin(freq * t)
        err = 0.12 + 0.14 * env
        push!(ts, t)
        push!(ys, y)
        push!(lo, y - err)
        push!(hi, y + err)
        i = i + Int64(1)
    end

    sx = Float64[]
    sy = Float64[]
    ns = Int64(14)
    j = Int64(0)
    while j < ns
        t = 0.25 + Float64(j) / Float64(ns - Int64(1)) * 5.5
        y = exp(-damp * t) * sin(freq * t)
        push!(sx, t)
        push!(sy, y)
        j = j + Int64(1)
    end

    band!(ax1, ts, lo, hi; color = (WM.Cycled(1), 0.22))
    lines!(ax1, ts, ys; linewidth = 2.2, color = WM.Cycled(1), label = "model")
    scatter!(ax1, sx, sy; markersize = 7.0, color = WM.Cycled(2), label = "samples")
    hlines!(ax1, [0.0]; color = (:gray, 0.65), linestyle = :dash)
    WM.axislegend(ax1; position = :rt)

    # Right panel: 2D interference field + linked Colorbar
    ax2 = WM.Axis(fig[1, 2]; title = "2D Interference Field", xlabel = "x", ylabel = "y")

    nx = Int64(28)
    ny = Int64(20)
    xh = Float64[]
    ex = Int64(0)
    while ex <= nx
        push!(xh, Float64(ex) / Float64(nx) * 6.283185307179586)
        ex = ex + Int64(1)
    end
    yh = Float64[]
    ey = Int64(0)
    while ey <= ny
        push!(yh, Float64(ey) / Float64(ny) * 3.141592653589793)
        ey = ey + Int64(1)
    end

    vals = Float64[]
    cy = Int64(0)
    while cy < ny
        y = (Float64(cy) + 0.5) / Float64(ny) * 3.141592653589793
        cx = Int64(0)
        while cx < nx
            x = (Float64(cx) + 0.5) / Float64(nx) * 6.283185307179586
            r = sqrt((x - 3.141592653589793)^2 + (y - 1.5707963267948966)^2)
            push!(vals, exp(-damp * 0.45 * r) * sin(freq * 0.5 * x) * cos(freq * 0.5 * y))
            cx = cx + Int64(1)
        end
        cy = cy + Int64(1)
    end

    hm = heatmap!(ax2, xh, yh, vals, nx, ny; colormap = cmap)
    WM.Colorbar(fig[1, 3], hm; label = "Field")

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
