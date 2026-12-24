# PortHists.jl: Histograms on the sides

import WasmMakie as WM

function _build_porthists(n::Int64, bins::Int64, tilt::Int64)
    a = _sheet_normals(n, UInt64(123))
    y = _sheet_normals(n, UInt64(9))
    c = _sheet_normals(n, UInt64(77))
    x = Float64[]
    for i in 1:n
        push!(x, a[i] / 2.0 + y[i] * Float64(tilt) / 100.0)
    end
    fig = WM.Figure(size = (720, 480))
    ax1 = WM.Axis(fig[1, 1])
    ax2 = WM.Axis(fig[2, 1])
    ax3 = WM.Axis(fig[2, 2])
    WM.hist!(ax1, x; bins = bins, color = (:orangered, 0.5), strokewidth = 0.5)
    WM.scatter!(ax2, x, y; color = c, markersize = 10, strokewidth = 0)
    WM.hist!(ax3, y; bins = bins, direction = :x, color = (:dodgerblue, 0.5), strokewidth = 0.5)
    WM.xlims!(ax1, -4, 4)
    WM.limits!(ax2, -4, 4, -3, 3)
    WM.ylims!(ax3, -3, 3)
    WM.hideydecorations!(ax3; ticks = false, grid = false)
    WM.hidexdecorations!(ax1; ticks = false, grid = false)
    WM.colsize!(fig, 1, WM.Relative(2 / 3))
    WM.rowsize!(fig, 1, WM.Relative(1 / 3))
    WM.colgap!(fig, 10)
    WM.rowgap!(fig, 10)
    return fig
end

@island hydrate = :visible function PortHists()
    n, set_n = create_signal(Int64(200))
    bins, set_bins = create_signal(Int64(15))
    tilt, set_tilt = create_signal(Int64(0))

    create_effect(
        () -> begin
            fig = _build_porthists(n(), bins(), tilt())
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
                Symbol("aria-label") => "Histograms on the sides",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap justify-center gap-2 w-full px-4 py-3 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "samples"),
                Input(
                    :type => "range",
                    :min => "20",
                    :max => "2000",
                    :step => "20",
                    :value => "200",
                    :on_input => set_n,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "samples",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    n,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "bins"),
                Input(
                    :type => "range",
                    :min => "5",
                    :max => "60",
                    :step => "1",
                    :value => "15",
                    :on_input => set_bins,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "bins",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    bins,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "correlation"),
                Input(
                    :type => "range",
                    :min => "-100",
                    :max => "100",
                    :step => "5",
                    :value => "0",
                    :on_input => set_tilt,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "correlation",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    tilt,
                ),
            ),
        ),
    )
end
