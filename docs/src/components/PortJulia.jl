# PortJulia.jl: The Julia set of z² + c

import WasmMakie as WM

function _julia(cre::Float64, cim::Float64, r::Float64, m::Int64, b::Int64)
    img = Matrix{Float64}(undef, m, m)
    # z and -z behave the same, so half of the picture is enough.
    for j in 1:((m + 1) ÷ 2), i in 1:m
        x = -r + 2.0 * r * Float64(i - 1) / Float64(m - 1)
        y = -r + 2.0 * r * Float64(j - 1) / Float64(m - 1)
        zr = x * x - y * y + cre
        zi = 2.0 * x * y + cim
        v = 1.0
        for k in 1:b
            s = zr * zr + zi * zi
            if s > 4.0
                v = Float64(k) - (log(0.5 * log(s)) - log(log(Float64(b)))) / log(2.0)
                break
            end
            t = zr * zr - zi * zi + cre
            zi = 2.0 * zr * zi + cim
            zr = t
        end
        img[i, j] = log10(max(v, 1.0))
        img[m + 1 - i, m + 1 - j] = img[i, j]
    end
    return img
end

function _build_portjulia(re::Int64, im::Int64, zoom::Int64, draft::Int64)
    img = _julia(Float64(re) / 1000.0, Float64(im) / 1000.0, 170.0 / Float64(zoom), draft == 1 ? 240 : 800, 300)
    fig = WM.Figure(size = (600, 600), figure_padding = 0)
    ax = WM.Axis(fig[1, 1]; aspect = WM.DataAspect())
    bone = ["#000000", "#1C1C27", "#38384E", "#545574", "#707B8F", "#8BA1AB", "#A8C7C7", "#D3E3E3", "#FFFFFF"]
    WM.heatmap!(ax, img; colormap = bone)
    WM.hidedecorations!(ax)
    WM.hidespines!(ax)
    return fig
end

@island hydrate = :visible function PortJulia()
    re, set_re = create_signal(Int64(-835))
    im, set_im = create_signal(Int64(-232))
    zoom, set_zoom = create_signal(Int64(100))
    draft, set_draft = create_signal(Int64(0))

    create_effect(
        () -> begin
            fig = _build_portjulia(re(), im(), zoom(), draft())
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    return Div(
        :class => "wm-stage w-full",
        Div(
            :class => "w-full overflow-x-auto bg-black",
            Canvas(
                :width => 600,
                :height => 600,
                :style => "display:block;width:100%;max-width:600px;margin:0 auto;height:auto;",
                Symbol("aria-label") => "The Julia set of z² + c",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap justify-center gap-2 w-full px-4 py-3 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "Re c × 1000"),
                Input(
                    :type => "range",
                    :min => "-1000",
                    :max => "500",
                    :step => "1",
                    :value => "-835",
                    :on_input => set_re,
                    :on_pointerdown => () -> set_draft(Int64(1)),
                    :on_pointerup => () -> set_draft(Int64(0)),
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "Re c × 1000",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    re,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "Im c × 1000"),
                Input(
                    :type => "range",
                    :min => "-1000",
                    :max => "1000",
                    :step => "1",
                    :value => "-232",
                    :on_input => set_im,
                    :on_pointerdown => () -> set_draft(Int64(1)),
                    :on_pointerup => () -> set_draft(Int64(0)),
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "Im c × 1000",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    im,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "zoom %"),
                Input(
                    :type => "range",
                    :min => "60",
                    :max => "800",
                    :step => "10",
                    :value => "100",
                    :on_input => set_zoom,
                    :on_pointerdown => () -> set_draft(Int64(1)),
                    :on_pointerup => () -> set_draft(Int64(0)),
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "zoom %",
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
