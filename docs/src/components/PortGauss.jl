# PortGauss.jl: Boxes on a bell curve

import WasmMakie as WM

function _build_portgauss(az::Int64, el::Int64, zoom::Int64, spread::Int64)
    WM.set_theme!(WM.theme_dark())
    px = Float64[]
    py = Float64[]
    pz = Float64[]
    qx = Float64[]
    qz = Float64[]
    for j in 1:25, i in 1:25
        x = -6.5 + 0.5 * Float64(i)
        y = -6.5 + 0.5 * Float64(j)
        h = 6.0 * exp(-(x * x + y * y) / (Float64(spread) / 10.0))
        push!(px, x)
        push!(py, y)
        push!(pz, h)
        push!(qx, x + 7.0)
        push!(qz, 0.5 * h)
    end
    fig = WM.Figure(size = (900, 600))
    ax = WM.Axis3(fig[1, 1]; aspect = :data, azimuth = Float64(az) * 0.017453292519943295, elevation = Float64(el) * 0.017453292519943295, perspectiveness = 0.5,
        zoom_mult = 100.0 / Float64(zoom))
    warm = WM.colormap"linear_worb_100_25_c53_n256"
    box = WM.Rect3f(-0.5, -0.5, -0.5, 1, 1, 1)
    WM.meshscatter!(ax, px, py, pz; marker = box, markersize = 0.15, color = pz, colormap = warm, colorrange = (0, 6))
    WM.meshscatter!(ax, qx, py, qz; markersize = 0.1, color = qz, colormap = warm, colorrange = (0, 6), backlight = 1.5)
    WM.xlims!(ax, -5.5, 10)
    WM.ylims!(ax, -5.5, 5.5)
    WM.hidedecorations!(ax; grid = false)
    WM.hidespines!(ax)
    WM.set_theme!()
    return fig
end

@island hydrate = :visible function PortGauss()
    az, set_az = create_signal(Int64(58))
    el, set_el = create_signal(Int64(11))
    zoom, set_zoom = create_signal(Int64(130))
    spread, set_spread = create_signal(Int64(40))

    create_effect(
        () -> begin
            fig = _build_portgauss(az(), el(), zoom(), spread())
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
                :width => 900,
                :height => 600,
                :style => "display:block;width:100%;max-width:900px;margin:0 auto;height:auto;",
                Symbol("aria-label") => "Boxes on a bell curve",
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
                    :value => "58",
                    Symbol("data-orbit-az") => "1",
                    Symbol("data-default") => "58",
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
                    :value => "11",
                    Symbol("data-orbit-el") => "1",
                    Symbol("data-default") => "11",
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
                    :value => "130",
                    Symbol("data-orbit-zoom") => "1",
                    Symbol("data-default") => "130",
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
                Span(:class => "text-xs font-mono wm-muted", "spread"),
                Input(
                    :type => "range",
                    :min => "10",
                    :max => "120",
                    :step => "2",
                    :value => "40",
                    :on_input => set_spread,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "spread",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    spread,
                ),
            ),
        ),
    )
end
