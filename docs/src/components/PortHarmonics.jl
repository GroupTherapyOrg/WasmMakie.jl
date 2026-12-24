# PortHarmonics.jl: Tesseral spherical harmonics

import WasmMakie as WM

# Normalized associated Legendre function, by the usual upward recursion in l.
function _legendre(l::Int64, m::Int64, x::Float64)::Float64
    p = 0.28209479177387814
    s = sqrt(max(0.0, 1.0 - x * x))
    for k in 1:m
        p = p * s * sqrt((2.0 * Float64(k) + 1.0) / (2.0 * Float64(k)))
    end
    l == m && return p
    q = x * sqrt(2.0 * Float64(m) + 3.0) * p
    for k in (m + 2):l
        kk, mm = Float64(k), Float64(m)
        a = sqrt((4.0 * kk * kk - 1.0) / (kk * kk - mm * mm))
        b = sqrt(((kk - 1.0)^2 - mm * mm) / (4.0 * (kk - 1.0)^2 - 1.0))
        p, q = q, a * (x * q - b * p)
    end
    return q
end

function _build_portharmonics(l::Int64, m_in::Int64, az::Int64, el::Int64, zoom::Int64)
    m = min(m_in, l)
    WM.set_theme!(WM.theme_dark())
    n = 61
    x = Matrix{Float64}(undef, n, n)
    y = Matrix{Float64}(undef, n, n)
    z = Matrix{Float64}(undef, n, n)
    c = Matrix{Float64}(undef, n, n)
    rx = Matrix{Float64}(undef, n, n)
    ry = Matrix{Float64}(undef, n, n)
    rz = Matrix{Float64}(undef, n, n)
    for i in 1:n
        th = 3.141592653589793 * Float64(i - 1) / Float64(n - 1)
        p = _legendre(l, m, cos(th)) * (m == 0 ? 1.0 : 1.4142135623730951)
        for j in 1:n
            ph = 6.283185307179586 * Float64(j - 1) / Float64(n - 1)
            v = p * cos(Float64(m) * ph)
            x[i, j] = sin(th) * sin(ph)
            y[i, j] = sin(th) * cos(ph)
            z[i, j] = cos(th)
            c[i, j] = v
            rx[i, j] = abs(v) * x[i, j]
            ry[i, j] = abs(v) * y[i, j]
            rz[i, j] = abs(v) * z[i, j]
        end
    end
    cmap = [:dodgerblue, :white, :orangered]
    azimuth = Float64(az) * 0.017453292519943295
    elevation = Float64(el) * 0.017453292519943295
    zm = 100.0 / Float64(zoom)
    fig = WM.Figure(size = (1200, 700), fontsize = 22)
    ax1 = WM.Axis3(fig[1, 1]; aspect = :data, azimuth = azimuth, elevation = elevation, zoom_mult = zm)
    ax2 = WM.Axis3(fig[1, 2]; aspect = :data, azimuth = azimuth, elevation = elevation, zoom_mult = zm)
    s = WM.surface!(ax1, x, y, z; color = c, colormap = cmap, shading = false)
    WM.surface!(ax2, rx, ry, rz; color = c, colormap = cmap, shading = false)
    WM.Colorbar(fig[1, 3], s; label = "Yₗₘ(θ,ϕ)", tickwidth = 2, tickalign = 1, width = 25, ticksize = 25, height = WM.Relative(0.5))
    WM.Label(fig[0, 1:2], "Tesseral Spherical Harmonics l = " * string(l) * ", m = " * string(m); fontsize = 30, color = (:white, 0.85))
    WM.hidedecorations!(ax1; grid = false)
    WM.hidedecorations!(ax2; grid = false)
    WM.set_theme!()
    return fig
end

@island hydrate = :visible function PortHarmonics()
    l, set_l = create_signal(Int64(10))
    m, set_m = create_signal(Int64(1))
    az, set_az = create_signal(Int64(230))
    el, set_el = create_signal(Int64(22))
    zoom, set_zoom = create_signal(Int64(100))

    create_effect(
        () -> begin
            fig = _build_portharmonics(l(), m(), az(), el(), zoom())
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
                :width => 1200,
                :height => 700,
                :style => "display:block;width:100%;max-width:1200px;margin:0 auto;height:auto;",
                Symbol("aria-label") => "Tesseral spherical harmonics",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap justify-center gap-2 w-full px-4 py-3 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "l"),
                Input(
                    :type => "range",
                    :min => "0",
                    :max => "12",
                    :step => "1",
                    :value => "10",
                    :on_input => set_l,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "l",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    l,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "m"),
                Input(
                    :type => "range",
                    :min => "0",
                    :max => "12",
                    :step => "1",
                    :value => "1",
                    :on_input => set_m,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "m",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    m,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "azimuth"),
                Input(
                    :type => "range",
                    :min => "0",
                    :max => "360",
                    :step => "1",
                    :value => "230",
                    Symbol("data-orbit-az") => "1",
                    Symbol("data-default") => "230",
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
                    :value => "22",
                    Symbol("data-orbit-el") => "1",
                    Symbol("data-default") => "22",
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
        ),
    )
end
