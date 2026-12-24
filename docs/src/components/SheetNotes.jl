# SheetNotes.jl: arrows2d, pie, bracket, errorbars, waterfall, spy

import WasmMakie as WM

function _build_sheetnotes(angle::Int64, n::Int64, hole_i::Int64)
    th = Float64(angle) * 0.017453292519943295
    fig = WM.Figure(size = (1080, 620))
    a = WM.Axis(fig[1, 1]; title = "arrows2d")
    x = Float64[]
    y = Float64[]
    u = Float64[]
    v = Float64[]
    for j in 1:n, i in 1:n
        px = -2.0 + 4.0 * Float64(i - 1) / Float64(n - 1)
        py = -2.0 + 4.0 * Float64(j - 1) / Float64(n - 1)
        push!(x, px)
        push!(y, py)
        push!(u, 0.25 * (cos(th) * px - sin(th) * py))
        push!(v, 0.25 * (sin(th) * px + cos(th) * py))
    end
    WM.arrows2d!(a, x, y, u, v; color = :steelblue)

    b = WM.Axis(fig[1, 2]; title = "pie", aspect = WM.DataAspect())
    WM.hidedecorations!(b)
    WM.pie!(b, [3.0, 2.0, 1.0 + Float64(n) / 4.0, 1.5]; color = [:tomato, :gold, :seagreen, :royalblue],
        inner_radius = Float64(hole_i) / 100.0, strokecolor = :white, strokewidth = 3)

    c = WM.Axis(fig[1, 3]; title = "bracket + text")
    xs = Float64[]
    ys = Float64[]
    for i in 1:80
        t = 9.0 * Float64(i - 1) / 79.0
        push!(xs, t)
        push!(ys, sin(t + th))
    end
    WM.lines!(c, xs, ys)
    WM.bracket!(c, 1.5, 1.1, 7.8, 1.1; text = "one period", offset = 5)
    WM.text!(c, 4.5, -1.6; text = "phase follows the angle", align = (:center, :center))
    WM.ylims!(c, -2.0, 2.0)

    d = WM.Axis(fig[2, 1]; title = "errorbars")
    ex = Float64[]
    ey = Float64[]
    ee = Float64[]
    for i in 1:n
        push!(ex, Float64(i))
        push!(ey, sin(0.7 * Float64(i) + th))
        push!(ee, 0.15 + 0.03 * Float64(i))
    end
    WM.errorbars!(d, ex, ey, ee; whiskerwidth = 10)
    WM.scatter!(d, ex, ey; color = :black)

    e = WM.Axis(fig[2, 2]; title = "waterfall")
    WM.waterfall!(e, ex, ey; show_direction = true, show_final = true)

    f = WM.Axis(fig[2, 3]; title = "spy")
    m = zeros(Float64, 20, 20)
    for j in 1:20, i in 1:20
        if (i * j + n) % 7 == 0 || i == j
            m[i, j] = Float64(i + j)
        end
    end
    WM.spy!(f, m)
    return fig
end

@island hydrate = :visible function SheetNotes()
    angle, set_angle = create_signal(Int64(40))
    n, set_n = create_signal(Int64(8))
    hole, set_hole = create_signal(Int64(45))

    create_effect(
        () -> begin
            fig = _build_sheetnotes(angle(), n(), hole())
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    return Div(
        :class => "wm-stage w-full",
        Div(
            :class => "w-full overflow-x-auto bg-white",
            Canvas(
                :width => 1080,
                :height => 620,
                :style => "display:block;width:100%;min-width:640px;height:auto;",
                Symbol("aria-label") => "arrows2d, pie, bracket, errorbars, waterfall, spy",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap justify-center gap-2 w-full px-4 py-3 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "angle"),
                Input(
                    :type => "range",
                    :min => "0",
                    :max => "360",
                    :step => "5",
                    :value => "40",
                    :on_input => set_angle,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "angle",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    angle,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "points"),
                Input(
                    :type => "range",
                    :min => "4",
                    :max => "14",
                    :step => "1",
                    :value => "8",
                    :on_input => set_n,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "points",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    n,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "pie hole %"),
                Input(
                    :type => "range",
                    :min => "0",
                    :max => "90",
                    :step => "5",
                    :value => "45",
                    :on_input => set_hole,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "pie hole %",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    hole,
                ),
            ),
        ),
    )
end
