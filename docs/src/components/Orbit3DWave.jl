# Orbit3DWave.jl: Interactive 3D Axis3 surface! + wireframe! + Colorbar @island.
# Compiles 100% pure Julia to WasmGC + Canvas2D (zero Three.js, zero server).
# Drag directly on the canvas to orbit (azimuth, elevation) or scroll to zoom.

import WasmMakie as WM
using WasmMakie: surface!, wireframe!

function _select_orbit3d_cmap(idx::Int64)::WM.ColormapSpec
    if idx == Int64(2)
        return WM.to_colormap_spec(:plasma)
    elseif idx == Int64(3)
        return WM.to_colormap_spec(:inferno)
    elseif idx == Int64(4)
        return WM.to_colormap_spec(:coolwarm)
    end
    return WM.to_colormap_spec(:viridis)
end

function _build_orbit3d_wave(
    az_deg::Int64,
    el_deg::Int64,
    zoom_pct::Int64,
    cmap_idx::Int64,
    show_wire::Int64,
)
    az = Float64(az_deg) * 0.017453292519943295
    el = Float64(el_deg) * 0.017453292519943295
    zm = Float64(zoom_pct) / 100.0
    cmap = _select_orbit3d_cmap(cmap_idx)

    fig = WM.Figure(size = (880.0, 480.0))
    ax = WM.Axis3(
        fig[1, 1];
        title = "Interactive 3D Wave Surface (Drag to Orbit)",
        xlabel = "x",
        ylabel = "y",
        zlabel = "sinc(r)",
        azimuth = az,
        elevation = el,
        zoom_mult = zm,
        perspectiveness = 0.25,
    )

    nx = Int64(25)
    ny = Int64(25)
    xs = Vector{Float64}(undef, nx)
    ys = Vector{Float64}(undef, ny)
    i = Int64(1)
    while i <= nx
        xs[i] = -6.0 + 12.0 * Float64(i - Int64(1)) / Float64(nx - Int64(1))
        i = i + Int64(1)
    end
    j = Int64(1)
    while j <= ny
        ys[j] = -6.0 + 12.0 * Float64(j - Int64(1)) / Float64(ny - Int64(1))
        j = j + Int64(1)
    end

    zs = Vector{Float64}(undef, nx * ny)
    j = Int64(1)
    while j <= ny
        yj = ys[j]
        i = Int64(1)
        while i <= nx
            xi = xs[i]
            r = sqrt(xi * xi + yj * yj)
            zs[i + (j - Int64(1)) * nx] = r == 0.0 ? 1.0 : sin(r) / r
            i = i + Int64(1)
        end
        j = j + Int64(1)
    end

    sf = surface!(ax, xs, ys, zs, nx, ny; colormap = cmap)
    if show_wire == Int64(1)
        wireframe!(ax, xs, ys, zs, nx, ny; color = (0.0, 0.0, 0.0, 0.22), linewidth = 0.6)
    end
    WM.Colorbar(fig[1, 2], sf; label = "Amplitude")

    return fig
end

@island hydrate = :visible function Orbit3DWave()
    az_deg, set_az_deg = create_signal(Int64(230))
    el_deg, set_el_deg = create_signal(Int64(23))
    zoom_pct, set_zoom_pct = create_signal(Int64(100))
    cmap_idx, set_cmap_idx = create_signal(Int64(1))
    show_wire, set_show_wire = create_signal(Int64(1))

    create_effect(
        () -> begin
            fig = _build_orbit3d_wave(
                az_deg(),
                el_deg(),
                zoom_pct(),
                cmap_idx(),
                show_wire(),
            )
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    btn_cls = "wm-btn wm-btn-sm font-mono select-none"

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
                    :value => "230",
                    Symbol("data-orbit-az") => "1",
                    Symbol("data-default") => "230",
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
                    :value => "23",
                    Symbol("data-orbit-el") => "1",
                    Symbol("data-default") => "23",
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
                :class =>
                    "wm-control-bar flex flex-wrap items-center gap-1.5 px-2.5 py-1.5",
                Button(
                    :type => "button",
                    :on_click => () -> set_cmap_idx(Int64(1)),
                    :class => btn_cls,
                    "viridis",
                ),
                Button(
                    :type => "button",
                    :on_click => () -> set_cmap_idx(Int64(2)),
                    :class => btn_cls,
                    "plasma",
                ),
                Button(
                    :type => "button",
                    :on_click => () -> set_cmap_idx(Int64(3)),
                    :class => btn_cls,
                    "inferno",
                ),
                Button(
                    :type => "button",
                    :on_click => () -> set_cmap_idx(Int64(4)),
                    :class => btn_cls,
                    "coolwarm",
                ),
                Button(
                    :type => "button",
                    :on_click => () -> set_show_wire(Int64(1) - show_wire()),
                    :class => btn_cls,
                    "Wireframe",
                ),
                Button(
                    :type => "button",
                    Symbol("data-orbit-reset") => "1",
                    :class => btn_cls,
                    "Reset",
                ),
            ),
        ),
    )
end
