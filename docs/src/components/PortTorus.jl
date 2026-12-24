# PortTorus.jl: Two linked rings

import WasmMakie as WM

function _build_porttorus(az::Int64, el::Int64, zoom::Int64, thick::Int64)
    n, m = 80, 20
    r = Float64(thick) / 100.0
    x1 = Matrix{Float64}(undef, n, m)
    y1 = Matrix{Float64}(undef, n, m)
    z1 = Matrix{Float64}(undef, n, m)
    x2 = Matrix{Float64}(undef, n, m)
    z2 = Matrix{Float64}(undef, n, m)
    for j in 1:m, i in 1:n
        u = -3.141592653589793 + 6.283185307179586 * Float64(i - 1) / Float64(n - 1)
        v = -3.141592653589793 + 6.283185307179586 * Float64(j - 1) / Float64(m - 1)
        ring = 1.0 + r * cos(v)
        x1[i, j] = cos(u) * ring
        y1[i, j] = sin(u) * ring
        z1[i, j] = r * sin(v)
        x2[i, j] = 1.0 + cos(u) * ring
        z2[i, j] = sin(u) * ring
    end
    fig = WM.Figure(size = (900, 600))
    ax = WM.LScene(fig[1, 2]; show_axis = true)
    a = WM.surface!(ax, x1, y1, z1; colormap = :viridis, shading = WM.NoShading, alpha = 0.8)
    b = WM.surface!(ax, x2, z1, z2; colormap = :plasma, shading = WM.NoShading)
    WM.wireframe!(ax, x1, y1, z1; linewidth = 0.5)
    WM.Colorbar(fig[1, 3], a; label = "z", width = 25, ticksize = 25, tickalign = 1, height = WM.Relative(0.5))
    WM.Colorbar(fig[1, 1], b; label = "z", width = 25, ticksize = 25, tickalign = 1, height = WM.Relative(0.5), flipaxis = false)
    turn, tilt, far = Float64(az) * 0.017453292519943295, Float64(el) * 0.017453292519943295, 720.0 / Float64(zoom)
    eye = (0.5 + far * cos(tilt) * cos(turn), far * cos(tilt) * sin(turn), far * sin(tilt))
    WM.update_cam!(ax, eye, (0.5, 0.0, 0.0))
    return fig
end

@island hydrate = :visible function PortTorus()
    az, set_az = create_signal(Int64(45))
    el, set_el = create_signal(Int64(35))
    zoom, set_zoom = create_signal(Int64(100))
    thick, set_thick = create_signal(Int64(50))

    create_effect(
        () -> begin
            fig = _build_porttorus(az(), el(), zoom(), thick())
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
                :width => 900,
                :height => 600,
                :style => "display:block;width:100%;max-width:900px;margin:0 auto;height:auto;",
                Symbol("aria-label") => "Two linked rings",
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
                Span(:class => "text-xs font-mono wm-muted", "thickness"),
                Input(
                    :type => "range",
                    :min => "10",
                    :max => "60",
                    :step => "1",
                    :value => "50",
                    :on_input => set_thick,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "thickness",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    thick,
                ),
            ),
        ),
    )
end
