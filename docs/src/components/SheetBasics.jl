# SheetBasics.jl: lines, scatter, scatterlines, band, stem, stairs, barplot

import WasmMakie as WM

function _build_sheetbasics(freq_i::Int64, n::Int64, size_i::Int64)
    freq = Float64(freq_i)
    ms = Float64(size_i)
    x = Float64[]
    y = Float64[]
    lo = Float64[]
    hi = Float64[]
    sizes = Float64[]
    for i in 1:n
        t = 6.0 * Float64(i - 1) / Float64(n - 1)
        v = sin(freq * t) * exp(-0.15 * t)
        push!(x, t)
        push!(y, v)
        push!(lo, v - 0.15 - 0.05 * t)
        push!(hi, v + 0.15 + 0.05 * t)
        push!(sizes, ms * (0.6 + 0.25 * t))
    end
    fig = WM.Figure(size = (1080, 620))

    a = WM.Axis(fig[1, 1]; title = "lines")
    for k in 1:4
        yk = Float64[]
        for i in 1:120
            push!(yk, sin(freq * 6.0 * Float64(i - 1) / 119.0 + 0.5 * Float64(k)) + Float64(k))
        end
        xk = Float64[]
        for i in 1:120
            push!(xk, 6.0 * Float64(i - 1) / 119.0)
        end
        WM.lines!(a, xk, yk; linewidth = 2)
    end

    b = WM.Axis(fig[1, 2]; title = "scatter")
    WM.scatter!(b, x, y; color = y, colormap = :plasma, markersize = sizes, strokewidth = 1)

    c = WM.Axis(fig[1, 3]; title = "scatterlines + band")
    WM.band!(c, x, lo, hi; color = (:dodgerblue, 0.25))
    WM.scatterlines!(c, x, y; marker = :rect, markersize = ms)

    d = WM.Axis(fig[2, 1]; title = "stem")
    WM.stem!(d, x, y; markersize = ms)

    e = WM.Axis(fig[2, 2]; title = "stairs")
    WM.stairs!(e, x, y; step = :center, linewidth = 2)
    WM.scatter!(e, x, y; markersize = 0.6 * ms, color = :black)

    f = WM.Axis(fig[2, 3]; title = "barplot")
    WM.barplot!(f, x, y; color = y, colormap = :viridis, strokewidth = 1)
    return fig
end

@island hydrate = :visible function SheetBasics()
    freq, set_freq = create_signal(Int64(2))
    n, set_n = create_signal(Int64(16))
    size, set_size = create_signal(Int64(12))

    create_effect(
        () -> begin
            fig = _build_sheetbasics(freq(), n(), size())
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
                Symbol("aria-label") => "lines, scatter, scatterlines, band, stem, stairs, barplot",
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
                    :max => "8",
                    :step => "1",
                    :value => "2",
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
                Span(:class => "text-xs font-mono wm-muted", "points"),
                Input(
                    :type => "range",
                    :min => "5",
                    :max => "40",
                    :step => "1",
                    :value => "16",
                    :on_input => set_n,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "points",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    n,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "marker size"),
                Input(
                    :type => "range",
                    :min => "4",
                    :max => "24",
                    :step => "1",
                    :value => "12",
                    :on_input => set_size,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "marker size",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    size,
                ),
            ),
        ),
    )
end
