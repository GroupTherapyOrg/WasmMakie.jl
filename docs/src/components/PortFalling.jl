# PortFalling.jl: Falling bodies in the solar system

import WasmMakie as WM

const _BODIES = [
    ("Mercury", 3.7, "#8B8989"), ("Venus", 8.9, "#FFDEAD"), ("Earth", 9.8, "#87CEFA"), ("Moon", 1.6, "#DCDCDC"),
    ("Mars", 3.7, "#FF4500"), ("Jupiter", 23.1, "#808000"), ("Saturn", 9.0, "#DEB887"), ("Uranus", 8.7, "#00CDCD"),
    ("Neptune", 11.0, "#1E90FF"), ("Pluto", 0.7, "#8B6969"),
]

_tenths(v::Float64)::String = (n = round(Int64, 10.0 * v); string(n ÷ 10) * "." * string(n % 10))

function _build_portfalling(t10::Int64, height_::Int64)
    WM.set_theme!(WM.theme_dark())
    height = Float64(height_)
    time = Float64(t10) / 10.0
    fig = WM.Figure(size = (900, 500))
    a = WM.Axis(fig[1, 1])
    WM.text!(a, [0.0, 0.0, 0.0, 0.0], [3.0, 2.0, 1.0, 0.0]; text = ["Body:", "Acceleration:", "Time:", "Velocity:"], fontsize = 12, align = (:left, :center))
    WM.limits!(a, 0, 3, -0.5, 3.5)
    b = WM.Axis(fig[2, 1])
    WM.text!(b, [0.0, 0.0], [height, 0.0]; text = [string(height_) * " m", "0 m"], color = [:orangered, :dodgerblue], fontsize = 12, align = (:left, :center))
    WM.ylims!(b, -30, height + 30.0)
    WM.xlims!(b, 0, 3)
    WM.hidedecorations!(a)
    WM.hidespines!(a)
    WM.hidedecorations!(b)
    WM.hidespines!(b)
    for i in 1:10
        name, g, color = _BODIES[i]
        tf = sqrt(2.0 * height / g)
        landed = time >= tf
        s = landed ? tf : time
        y = max(0.0, height - 0.5 * g * s * s)
        tint = landed ? "#FFA500" : "#E5E5E5"
        c = WM.Axis(fig[1, i + 1])
        WM.text!(c, [0.0, 0.0, 0.0, 0.0], [3.0, 2.0, 1.0, 0.0];
            text = [name, _tenths(g) * " m/s²", _tenths(s) * " s", _tenths(g * s) * " m/s"],
            color = ["#B3B3B3", "#B3B3B3", tint, tint], fontsize = 12, align = (:left, :center))
        WM.limits!(c, 0, 3, -0.5, 3.5)
        d = WM.Axis(fig[2, i + 1])
        WM.scatter!(d, [1.0], [y]; color = color, markersize = 25)
        WM.ylims!(d, -30, height + 30.0)
        WM.xlims!(d, 0, 2)
        WM.hidedecorations!(c)
        WM.hidespines!(c)
        WM.hidedecorations!(d)
        WM.hidespines!(d)
    end
    WM.Label(fig[0, :], "Falling Bodies in the Solar System"; font = :bold, color = "#B3B3B3", fontsize = 16)
    WM.rowsize!(fig, 1, WM.Fixed(90))
    WM.colgap!(fig, 0)
    WM.rowgap!(fig, 0)
    WM.set_theme!()
    return fig
end

@island hydrate = :visible function PortFalling()
    t10, set_t10 = create_signal(Int64(90))
    height_, set_height_ = create_signal(Int64(1000))

    create_effect(
        () -> begin
            fig = _build_portfalling(t10(), height_())
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    return Div(
        :class => "wm-stage w-full",
        Div(
            :class => "w-full overflow-x-auto bg-black",
            Canvas(
                :width => 900,
                :height => 500,
                :style => "display:block;width:100%;max-width:900px;margin:0 auto;height:auto;",
                Symbol("aria-label") => "Falling bodies in the solar system",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap justify-center gap-2 w-full px-4 py-3 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "time (0.1 s)"),
                Input(
                    :type => "range",
                    :min => "0",
                    :max => "540",
                    :step => "1",
                    :value => "90",
                    :on_input => set_t10,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "time (0.1 s)",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    t10,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "height (m)"),
                Input(
                    :type => "range",
                    :min => "100",
                    :max => "1000",
                    :step => "50",
                    :value => "1000",
                    :on_input => set_height_,
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "height (m)",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    height_,
                ),
            ),
        ),
    )
end
