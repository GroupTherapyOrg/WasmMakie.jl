# PortPolya.jl: A complex function as a flow

import WasmMakie as WM

# f(z) = 1 / (z (z² - z - c)), split into real and imaginary parts
function _polya(x::Float64, y::Float64, cr::Float64, ci::Float64)::Tuple{Float64, Float64}
    a = x * x - y * y - x - cr
    b = 2.0 * x * y - y - ci
    re = x * a - y * b
    im = x * b + y * a
    d = max(re * re + im * im, 1.0e-12)
    return (re / d, -im / d)
end

function _build_portpolya(re::Int64, im::Int64, grid::Int64)
    cr, ci = Float64(re) / 10.0, Float64(im) / 10.0
    flow(x, y) = ((u, v) = _polya(x, y, cr, ci); (u, -v))
    n = 200
    xs = Float64[-2.0 + 4.0 * Float64(i - 1) / Float64(n - 1) for i in 1:n]
    angles = Matrix{Float64}(undef, n, n)
    for j in 1:n, i in 1:n
        u, v = _polya(xs[i], xs[j], cr, ci)
        angles[i, j] = atan(v, u)
    end
    fig = WM.Figure(size = (900, 400))
    left = WM.Axis(fig[1, 1]; aspect = 1)
    right = WM.Axis(fig[1, 2]; aspect = 1)
    WM.streamplot!(left, flow, (-2.0, 2.0), (-2.0, 2.0); colormap = [:black, :red], gridsize = (grid, grid), arrow_size = 6, linewidth = 1)
    hm = WM.heatmap!(right, xs, xs, angles; colorrange = (-3.141592653589793, 3.141592653589793), colormap = WM.colormap"roma")
    WM.streamplot!(right, flow, (-2.0, 2.0), (-2.0, 2.0); colormap = [:black, :black], gridsize = (grid, grid), arrow_size = 6, linewidth = 1)
    WM.Colorbar(fig[1, 3], hm; ticks = ([-3.141592653589793, -1.5707963267948966, 0.0, 1.5707963267948966, 3.141592653589793],
        [WM.L"-\pi", WM.L"-\pi/2", WM.L"0", WM.L"\pi/2", WM.L"\pi"]))
    WM.limits!(left, -2, 2, -2, 2)
    WM.limits!(right, -2, 2, -2, 2)
    return fig
end

@island hydrate = :visible function PortPolya()
    re, set_re = create_signal(Int64(10))
    im, set_im = create_signal(Int64(30))
    grid, set_grid = create_signal(Int64(30))

    create_effect(
        () -> begin
            fig = _build_portpolya(re(), im(), grid())
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    return Div(
        :class => "wm-stage w-full",
        Div(
            :class => "w-full overflow-x-auto bg-white",
            Canvas(
                :width => 900,
                :height => 400,
                :style => "display:block;width:100%;max-width:900px;margin:0 auto;height:auto;",
                Symbol("aria-label") => "A complex function as a flow",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap justify-center gap-2 w-full px-4 py-3 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "Re c × 10"),
                Input(
                    :type => "range",
                    :min => "-40",
                    :max => "40",
                    :step => "1",
                    :value => "10",
                    :on_input => set_re,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "Re c × 10",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    re,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "Im c × 10"),
                Input(
                    :type => "range",
                    :min => "-40",
                    :max => "40",
                    :step => "1",
                    :value => "30",
                    :on_input => set_im,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "Im c × 10",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    im,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "lines"),
                Input(
                    :type => "range",
                    :min => "10",
                    :max => "40",
                    :step => "2",
                    :value => "30",
                    :on_input => set_grid,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "lines",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    grid,
                ),
            ),
        ),
    )
end
