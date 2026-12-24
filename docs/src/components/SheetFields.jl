# SheetFields.jl: heatmap, contourf, contour with labels, log colors, Colorbar

import WasmMakie as WM

function _sheet_colormap(i::Int64)::WM.ColormapSpec
    i == 2 && return WM.to_colormap_spec(:plasma)
    i == 3 && return WM.to_colormap_spec(:inferno)
    i == 4 && return WM.to_colormap_spec(:coolwarm)
    return WM.to_colormap_spec(:viridis)
end

function _build_sheetfields(freq_i::Int64, levels::Int64, cmap_i::Int64)
    freq = Float64(freq_i) / 2.0
    cmap = _sheet_colormap(cmap_i)
    n = 36
    x = Float64[]
    for i in 1:n
        push!(x, -3.0 + 6.0 * Float64(i - 1) / Float64(n - 1))
    end
    z = Matrix{Float64}(undef, n, n)
    p = Matrix{Float64}(undef, n, n)
    for j in 1:n, i in 1:n
        r2 = x[i] * x[i] + x[j] * x[j]
        z[i, j] = sin(freq * x[i]) * cos(freq * x[j]) * exp(-0.12 * r2)
        p[i, j] = 0.01 + exp(-r2 * freq * 0.5)
    end
    fig = WM.Figure(size = (1080, 620))
    a = WM.Axis(fig[1, 1]; title = "heatmap")
    hm = WM.heatmap!(a, x, x, z; colormap = cmap)
    WM.Colorbar(fig[1, 2], hm)
    b = WM.Axis(fig[1, 3]; title = "contourf")
    WM.contourf!(b, x, x, z; levels = levels, colormap = cmap)
    c = WM.Axis(fig[2, 1]; title = "contour + labels")
    WM.contour!(c, x, x, z; levels = levels, labels = true, colormap = cmap)
    d = WM.Axis(fig[2, 3]; title = "heatmap, log10 colors")
    WM.heatmap!(d, x, x, p; colorscale = log10, colormap = cmap)
    return fig
end

@island hydrate = :visible function SheetFields()
    freq, set_freq = create_signal(Int64(3))
    levels, set_levels = create_signal(Int64(8))
    cmap, set_cmap = create_signal(Int64(1))

    create_effect(
        () -> begin
            fig = _build_sheetfields(freq(), levels(), cmap())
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
                Symbol("aria-label") => "heatmap, contourf, contour with labels, log colors, Colorbar",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap justify-center gap-2 w-full px-4 py-3 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "frequency"),
                Input(
                    :type => "range",
                    :min => "1",
                    :max => "10",
                    :step => "1",
                    :value => "3",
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
                Span(:class => "text-xs font-mono wm-muted", "levels"),
                Input(
                    :type => "range",
                    :min => "3",
                    :max => "16",
                    :step => "1",
                    :value => "8",
                    :on_input => set_levels,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "levels",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    levels,
                ),
            ),
            Button(
                :type => "button",
                :on_click => () -> set_cmap(Int64(1)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "viridis",
            ),
            Button(
                :type => "button",
                :on_click => () -> set_cmap(Int64(2)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "plasma",
            ),
            Button(
                :type => "button",
                :on_click => () -> set_cmap(Int64(3)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "inferno",
            ),
            Button(
                :type => "button",
                :on_click => () -> set_cmap(Int64(4)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "coolwarm",
            ),
        ),
    )
end
