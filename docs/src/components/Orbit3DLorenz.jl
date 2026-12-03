# Orbit3DLorenz.jl: Interactive 3D Lorenz Strange Attractor @island.
# Integrates the Lorenz ODE directly in WasmGC and renders a per-vertex
# colormapped 3D trajectory with scatter! endpoints inside Axis3.

import WasmMakie as WM
using WasmMakie: lines!, scatter!

function _build_orbit3d_lorenz(az_deg::Int64, el_deg::Int64, zoom_pct::Int64, rho_i::Int64)
    az = Float64(az_deg) * 0.017453292519943295
    el = Float64(el_deg) * 0.017453292519943295
    zm = Float64(zoom_pct) / 100.0
    rho = Float64(rho_i)

    fig = WM.Figure(size = (880.0, 480.0))
    ax = WM.Axis3(
        fig[1, 1];
        title = "Lorenz Strange Attractor (3D ODE in WasmGC)",
        xlabel = "x",
        ylabel = "y",
        zlabel = "z",
        azimuth = az,
        elevation = el,
        zoom_mult = zm,
        perspectiveness = 0.3,
    )

    sigma = 10.0
    beta = 8.0 / 3.0
    dt = 0.0085
    n = Int64(1400)
    xs = Vector{Float64}(undef, n)
    ys = Vector{Float64}(undef, n)
    zs = Vector{Float64}(undef, n)
    cs = Vector{Float64}(undef, n)

    x = 1.0
    y = 1.0
    z = 1.0
    i = Int64(1)
    while i <= n
        xs[i] = x
        ys[i] = y
        zs[i] = z
        dx = sigma * (y - x)
        dy = x * (rho - z) - y
        dz = x * y - beta * z
        cs[i] = sqrt(dx * dx + dy * dy + dz * dz)
        x = x + dt * dx
        y = y + dt * dy
        z = z + dt * dz
        i = i + Int64(1)
    end

    ln = lines!(ax, xs, ys, zs; color = cs, colormap = :plasma, linewidth = 1.7)
    scatter!(
        ax,
        Float64[xs[1], xs[n]],
        Float64[ys[1], ys[n]],
        Float64[zs[1], zs[n]];
        color = Float64[cs[1], cs[n]],
        colormap = :plasma,
        markersize = 10.0,
        strokecolor = :black,
        strokewidth = 1.0,
    )
    WM.Colorbar(fig[1, 2], ln; label = "Speed ||v||")

    return fig
end

@island hydrate = :visible function Orbit3DLorenz()
    az_deg, set_az_deg = create_signal(Int64(225))
    el_deg, set_el_deg = create_signal(Int64(20))
    zoom_pct, set_zoom_pct = create_signal(Int64(100))
    rho_i, set_rho_i = create_signal(Int64(28))

    create_effect(
        () -> begin
            fig = _build_orbit3d_lorenz(az_deg(), el_deg(), zoom_pct(), rho_i())
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    btn_cls = "wm-btn wm-btn-sm w-8 px-0 font-mono select-none"

    return Div(
        Symbol("data-orbit3d") => "1",
        :class => "wm-stage w-full",
        Div(
            :class => "relative w-full bg-white px-2 py-2 sm:px-3 sm:py-3",
            Canvas(
                :width => 880,
                :height => 480,
                :class => "wm-orbit-canvas",
                :style => "display:block;width:100%;height:auto;",
            ),
            Span(
                :class =>
                    "pointer-events-none absolute top-3 right-3 wm-badge bg-white/90 text-[var(--text-2)]",
                "Drag to orbit · Scroll to zoom",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap items-center justify-center gap-3 w-full px-4 py-3.5 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "az"),
                Input(
                    :type => "range",
                    :min => "0",
                    :max => "360",
                    :step => "1",
                    :value => "225",
                    Symbol("data-orbit-az") => "1",
                    Symbol("data-default") => "225",
                    :on_input => set_az_deg,
                    :class => "wm-range w-24",
                    Symbol("aria-label") => "Azimuth angle in degrees",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3.5ch] text-right",
                    az_deg,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "el"),
                Input(
                    :type => "range",
                    :min => "-80",
                    :max => "80",
                    :step => "1",
                    :value => "20",
                    Symbol("data-orbit-el") => "1",
                    Symbol("data-default") => "20",
                    :on_input => set_el_deg,
                    :class => "wm-range w-24",
                    Symbol("aria-label") => "Elevation angle in degrees",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3.5ch] text-right",
                    el_deg,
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
                    :value => "100",
                    Symbol("data-orbit-zoom") => "1",
                    Symbol("data-default") => "100",
                    :on_input => set_zoom_pct,
                    :class => "wm-range w-20",
                    Symbol("aria-label") => "Zoom percentage",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3.5ch] text-right",
                    zoom_pct,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "rho"),
                Button(
                    :type => "button",
                    :on_click => () -> set_rho_i(max(Int64(14), rho_i() - Int64(2))),
                    :class => btn_cls,
                    "-",
                ),
                Span(
                    :class =>
                        "text-sm font-mono font-semibold tabular-nums text-[var(--text)] min-w-[2.5ch] text-center",
                    rho_i,
                ),
                Button(
                    :type => "button",
                    :on_click => () -> set_rho_i(min(Int64(42), rho_i() + Int64(2))),
                    :class => btn_cls,
                    "+",
                ),
            ),
            Button(
                :type => "button",
                Symbol("data-orbit-reset") => "1",
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "Reset",
            ),
        ),
    )
end
