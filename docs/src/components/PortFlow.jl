# PortFlow.jl: A surface and its gradient

import WasmMakie as WM

# The slope of f(x, y) = -5 x y exp(-x² - y²)
function _slope(x::Float64, y::Float64)::Tuple{Float64, Float64}
    e = -5.0 * exp(-x * x - y * y)
    return (e * y * (1.0 - 2.0 * x * x), e * x * (1.0 - 2.0 * y * y))
end

function _build_portflow(az::Int64, el::Int64, zoom::Int64, levels::Int64)
    WM.set_theme!(WM.theme_dark())
    n = 41
    xs = Float64[-1.0 + 0.05 * Float64(i - 1) for i in 1:n]
    z = Float64[-5.0 * x * y * exp(-x * x - y * y) for x in xs, y in xs]
    above = z .+ 0.005
    top = maximum(z)
    fig = WM.Figure(size = (1000, 560))
    a = WM.Axis3(fig[1, 1]; aspect = (1, 1, 1), perspectiveness = 0.5, azimuth = Float64(az) * 0.017453292519943295, elevation = Float64(el) * 0.017453292519943295,
        zoom_mult = 100.0 / Float64(zoom))
    b = WM.Axis(fig[1, 2]; aspect = WM.DataAspect(), xlabel = "x", ylabel = "y")
    WM.surface!(a, xs, xs, z; colormap = :viridis)
    WM.contour3d!(a, xs, xs, above; levels = levels, linewidth = 2, color = :white)
    WM.wireframe!(a, xs, xs, z; color = (:black, 0.1))
    WM.streamplot!(a, _slope, (-1.0, 1.0), (-1.0, 1.0); colormap = :viridis, gridsize = (30, 30), arrow_size = 10, linewidth = 1,
        transformation = (:xy, -top))
    WM.streamplot!(b, _slope, (-1.0, 1.0), (-1.0, 1.0); colormap = :viridis, gridsize = (30, 30), arrow_size = 12, linewidth = 1)
    WM.set_theme!()
    return fig
end

@island hydrate = :visible function PortFlow()
    az, set_az = create_signal(Int64(18))
    el, set_el = create_signal(Int64(51))
    zoom, set_zoom = create_signal(Int64(100))
    levels, set_levels = create_signal(Int64(15))

    create_effect(
        () -> begin
            fig = _build_portflow(az(), el(), zoom(), levels())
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
                :width => 1000,
                :height => 560,
                :style => "display:block;width:100%;max-width:1000px;margin:0 auto;height:auto;",
                Symbol("aria-label") => "A surface and its gradient",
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
                    :value => "18",
                    Symbol("data-orbit-az") => "1",
                    Symbol("data-default") => "18",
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
                    :value => "51",
                    Symbol("data-orbit-el") => "1",
                    Symbol("data-default") => "51",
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
                Span(:class => "text-xs font-mono wm-muted", "levels"),
                Input(
                    :type => "range",
                    :min => "3",
                    :max => "25",
                    :step => "1",
                    :value => "15",
                    :on_input => set_levels,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "levels",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    levels,
                ),
            ),
        ),
    )
end
