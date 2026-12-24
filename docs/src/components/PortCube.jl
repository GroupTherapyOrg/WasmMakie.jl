# PortCube.jl: The RGB cube

import WasmMakie as WM

function _build_portcube(az::Int64, el::Int64, zoom::Int64, n::Int64, alpha::Int64)
    px = Float64[]
    py = Float64[]
    pz = Float64[]
    colors = NTuple{4, Float64}[]
    for k in 1:n, j in 1:n, i in 1:n
        x, y, z = Float64(i) / Float64(n), Float64(j) / Float64(n), Float64(k) / Float64(n)
        push!(px, x)
        push!(py, y)
        push!(pz, z)
        push!(colors, (x, y, z, Float64(alpha) / 100.0))
    end
    fig = WM.Figure(size = (800, 600))
    ax = WM.LScene(fig[1, 1])
    side = 0.62 / Float64(n)
    WM.meshscatter!(ax, px, py, pz; marker = WM.Rect3f(-0.5, -0.5, -0.5, 1, 1, 1), markersize = side, color = colors, transparency = alpha < 100)
    turn, tilt, far = Float64(az) * 0.017453292519943295, Float64(el) * 0.017453292519943295, 250.0 / Float64(zoom)
    mid = 0.5 + 0.5 / Float64(n)
    WM.update_cam!(ax, (mid + far * cos(tilt) * cos(turn), mid + far * cos(tilt) * sin(turn), mid + far * sin(tilt)), (mid, mid, mid))
    return fig
end

@island hydrate = :visible function PortCube()
    az, set_az = create_signal(Int64(45))
    el, set_el = create_signal(Int64(35))
    zoom, set_zoom = create_signal(Int64(100))
    n, set_n = create_signal(Int64(6))
    alpha, set_alpha = create_signal(Int64(100))

    create_effect(
        () -> begin
            fig = _build_portcube(az(), el(), zoom(), n(), alpha())
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    return Div(
        Symbol("data-orbit3d") => "1",
        :class => "wm-stage w-full",
        Div(
            :class => "w-full overflow-x-auto bg-white",
            Canvas(
                :class => "wm-orbit-canvas",
                :width => 800,
                :height => 600,
                :style => "display:block;width:100%;max-width:800px;margin:0 auto;height:auto;",
                Symbol("aria-label") => "The RGB cube",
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
                    :value => "45",
                    Symbol("data-orbit-az") => "1",
                    Symbol("data-default") => "45",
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
                    :value => "35",
                    Symbol("data-orbit-el") => "1",
                    Symbol("data-default") => "35",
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
                Span(:class => "text-xs font-mono wm-muted", "boxes per side"),
                Input(
                    :type => "range",
                    :min => "2",
                    :max => "8",
                    :step => "1",
                    :value => "6",
                    :on_input => set_n,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "boxes per side",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    n,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "opacity %"),
                Input(
                    :type => "range",
                    :min => "10",
                    :max => "100",
                    :step => "5",
                    :value => "100",
                    :on_input => set_alpha,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "opacity %",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    alpha,
                ),
            ),
        ),
    )
end
