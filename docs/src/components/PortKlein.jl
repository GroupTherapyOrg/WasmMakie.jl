# PortKlein.jl: The Klein bottle

import WasmMakie as WM

function _build_portklein(az::Int64, el::Int64, zoom::Int64, wire::Int64)
    n = 61
    x = Matrix{Float64}(undef, n, n)
    y = Matrix{Float64}(undef, n, n)
    z = Matrix{Float64}(undef, n, n)
    c = Matrix{Float64}(undef, n, n)
    for i in 1:n
        u = 3.141592653589793 * Float64(i - 1) / Float64(n - 1)
        cu, su = cos(u), sin(u)
        for j in 1:n
            v = 6.283185307179586 * Float64(j - 1) / Float64(n - 1)
            cv = cos(v)
            x[i, j] = -2.0 / 15.0 * cu * (3.0 * cv - 30.0 * su + 90.0 * cu^4 * su - 60.0 * cu^6 * su + 5.0 * cu * cv * su)
            y[i, j] = -1.0 / 15.0 * su * (3.0 * cv - 3.0 * cu^2 * cv - 48.0 * cu^4 * cv + 48.0 * cu^6 * cv -
                60.0 * su + 5.0 * cu * cv * su - 5.0 * cu^3 * cv * su - 80.0 * cu^5 * cv * su + 80.0 * cu^7 * cv * su)
            z[i, j] = 2.0 / 15.0 * (3.0 + 5.0 * cu * su) * sin(v)
            c[i, j] = sqrt(x[i, j]^2 + y[i, j]^2)
        end
    end
    fig = WM.Figure(size = (900, 640))
    ax = WM.Axis3(fig[1, 1]; aspect = :data, azimuth = Float64(az) * 0.017453292519943295, elevation = Float64(el) * 0.017453292519943295,
        zoom_mult = 100.0 / Float64(zoom), perspectiveness = 0.4)
    spectral = ["#9E0142", "#D53E4F", "#F46D43", "#FDAE61", "#FEE08B", "#FFFFBF", "#E6F598", "#ABDDA4", "#66C2A5", "#3288BD", "#5E4FA2"]
    WM.surface!(ax, x, y, z; color = c, colormap = spectral, alpha = 0.8)
    if wire == 1
        WM.wireframe!(ax, x, y, z; color = (:black, 0.15), linewidth = 0.5)
    end
    WM.hidedecorations!(ax; grid = true)
    WM.hidespines!(ax)
    return fig
end

@island hydrate = :visible function PortKlein()
    az, set_az = create_signal(Int64(300))
    el, set_el = create_signal(Int64(40))
    zoom, set_zoom = create_signal(Int64(130))
    wire, set_wire = create_signal(Int64(0))

    create_effect(
        () -> begin
            fig = _build_portklein(az(), el(), zoom(), wire())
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
                :height => 640,
                :style => "display:block;width:100%;max-width:900px;margin:0 auto;height:auto;",
                Symbol("aria-label") => "The Klein bottle",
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
                    :value => "300",
                    Symbol("data-orbit-az") => "1",
                    Symbol("data-default") => "300",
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
                    :min => "60",
                    :max => "160",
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
            Button(
                :type => "button",
                :on_click => () -> set_wire(Int64(0)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "surface",
            ),
            Button(
                :type => "button",
                :on_click => () -> set_wire(Int64(1)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "with wires",
            ),
        ),
    )
end
