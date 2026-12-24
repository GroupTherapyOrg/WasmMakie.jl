# PortSides.jl: A surface with filled sides

import WasmMakie as WM

function _build_portsides(az::Int64, el::Int64, zoom::Int64, phase::Int64)
    n = 60
    WM.set_theme!(WM.theme_dark())
    xs = Float64[-3.0 + 6.0 * Float64(i - 1) / Float64(n - 1) for i in 1:n]
    ys = Float64[-2.0 + 4.0 * Float64(i - 1) / Float64(n - 1) for i in 1:n]
    z = Float64[sin(x + y^2 + Float64(phase) / 10.0) for x in xs, y in ys]
    # Once around the edge of the grid
    upper = Tuple{Float64, Float64, Float64}[]
    for k in 1:n
        push!(upper, (xs[1], ys[k], z[1, k]))
    end
    for k in 2:n
        push!(upper, (xs[k], ys[n], z[k, n]))
    end
    for k in (n - 1):-1:1
        push!(upper, (xs[n], ys[k], z[n, k]))
    end
    for k in (n - 1):-1:1
        push!(upper, (xs[k], ys[1], z[k, 1]))
    end
    heights = Float64[p[3] for p in upper]
    low = minimum(heights)
    lower = Tuple{Float64, Float64, Float64}[(p[1], p[2], low) for p in upper]
    fig = WM.Figure(size = (800, 560))
    ax = WM.Axis3(fig[1, 1]; aspect = (1, 1, 0.5), perspectiveness = 0.5, azimuth = Float64(az) * 0.017453292519943295, elevation = Float64(el) * 0.017453292519943295,
        protrusions = 0, zoom_mult = 100.0 / Float64(zoom))
    warm = WM.colormap"linear_worb_100_25_c53_n256"
    WM.surface!(ax, xs, ys, z; colormap = warm)
    WM.lines!(ax, upper; color = :white, linewidth = 1.25)
    WM.lines!(ax, lower; color = :gold, linewidth = 1.25)
    WM.band!(ax, lower, upper; color = heights, colormap = warm)
    WM.set_theme!()
    return fig
end

@island hydrate = :visible function PortSides()
    az, set_az = create_signal(Int64(314))
    el, set_el = create_signal(Int64(40))
    zoom, set_zoom = create_signal(Int64(100))
    phase, set_phase = create_signal(Int64(0))

    create_effect(
        () -> begin
            fig = _build_portsides(az(), el(), zoom(), phase())
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    return Div(
        Symbol("data-orbit3d") => "1",
        :class => "wm-stage w-full",
        Div(
            :class => "w-full overflow-x-auto bg-black",
            Canvas(
                :class => "wm-orbit-canvas",
                :width => 800,
                :height => 560,
                :style => "display:block;width:100%;max-width:800px;margin:0 auto;height:auto;",
                Symbol("aria-label") => "A surface with filled sides",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap justify-center gap-2 w-full px-4 py-3 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "azimuth"),
                Input(
                    :type => "range",
                    :min => "0",
                    :max => "360",
                    :step => "1",
                    :value => "314",
                    Symbol("data-orbit-az") => "1",
                    Symbol("data-default") => "314",
                    :on_input => set_az,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "azimuth",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    az,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "elevation"),
                Input(
                    :type => "range",
                    :min => "-80",
                    :max => "80",
                    :step => "1",
                    :value => "40",
                    Symbol("data-orbit-el") => "1",
                    Symbol("data-default") => "40",
                    :on_input => set_el,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "elevation",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    el,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "zoom"),
                Input(
                    :type => "range",
                    :min => "40",
                    :max => "200",
                    :step => "2",
                    :value => "100",
                    Symbol("data-orbit-zoom") => "1",
                    Symbol("data-default") => "100",
                    :on_input => set_zoom,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "zoom",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    zoom,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "phase"),
                Input(
                    :type => "range",
                    :min => "0",
                    :max => "63",
                    :step => "1",
                    :value => "0",
                    :on_input => set_phase,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "phase",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    phase,
                ),
            ),
        ),
    )
end
