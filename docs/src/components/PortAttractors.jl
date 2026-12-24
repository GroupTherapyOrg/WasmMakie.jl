# PortAttractors.jl: Twelve Clifford attractors

import WasmMakie as WM

# x' = sin(a y) + c cos(a x),  y' = sin(b x) + d cos(b y)
const _CLIFFORD = [
    (-1.3, -1.3, -1.8, -1.9), (-1.4, 1.6, 1.0, 0.7), (1.7, 1.7, 0.6, 1.2), (1.7, 0.7, 1.4, 2.0),
    (-1.7, 1.8, -1.9, -0.4), (1.1, -1.32, -1.03, 1.54), (0.77, 1.99, -1.31, -1.45), (-1.9, -1.9, -1.9, -1.0),
    (0.75, 1.34, -1.93, 1.0), (-1.32, -1.65, 0.74, 1.81), (-1.6, 1.6, 0.7, -1.0), (-1.7, 1.5, -0.5, 0.7),
]

# sin and cos to seven digits, which is plenty for a picture and several times faster.
function _sin(v::Float64)::Float64
    x = v - 6.283185307179586 * floor(v * 0.15915494309189535 + 0.5)
    x = x > 1.5707963267948966 ? 3.141592653589793 - x : x < -1.5707963267948966 ? -3.141592653589793 - x : x
    s = x * x
    return x * (1.0 + s * (-0.16666666666666666 + s * (0.008333333333333333 + s *
        (-1.984126984126984e-4 + s * (2.7557319223985893e-6 - s * 2.505210838544172e-8)))))
end
_cos(v::Float64)::Float64 = _sin(v + 1.5707963267948966)

# Follow one orbit, count visits per pixel, and equalize the counts.
function _clifford(a::Float64, b::Float64, c::Float64, d::Float64, n::Int64, m::Int64)
    xs = Vector{Float64}(undef, n)
    ys = Vector{Float64}(undef, n)
    x = 0.0
    y = 0.0
    for i in 1:n
        nx = _sin(a * y) + c * _cos(a * x)
        ny = _sin(b * x) + d * _cos(b * y)
        x = nx
        y = ny
        xs[i] = x
        ys[i] = y
    end
    x0, x1 = 1.0e9, -1.0e9
    y0, y1 = 1.0e9, -1.0e9
    for i in 1:n
        x0 = min(x0, xs[i])
        x1 = max(x1, xs[i])
        y0 = min(y0, ys[i])
        y1 = max(y1, ys[i])
    end
    sx = Float64(m - 1) / max(x1 - x0, 1.0e-9)
    sy = Float64(m - 1) / max(y1 - y0, 1.0e-9)
    counts = zeros(Int64, m * m)
    top = 0
    for i in 1:n
        k = 1 + floor(Int64, (xs[i] - x0) * sx) + m * floor(Int64, (ys[i] - y0) * sy)
        counts[k] += 1
        top = max(top, counts[k])
    end
    pixels = zeros(Int64, top + 1)
    for v in counts
        pixels[v + 1] += 1
    end
    share = zeros(Float64, top + 1)
    total = 0
    for v in 1:(top + 1)
        total += pixels[v]
        share[v] = Float64(total)
    end
    out = Matrix{Float64}(undef, m, m)
    for j in 1:m, i in 1:m
        out[i, j] = share[counts[i + (j - 1) * m] + 1]
    end
    return out
end

_hundredths(v::Float64)::String = (n = round(Int64, 100.0 * abs(v)); r = n % 100;
    (v < 0.0 ? "-" : "") * string(n ÷ 100) * "." * (r < 10 ? "0" : "") * string(r))

# `draft` draws fewer points while a slider moves. Letting go draws them all.
function _build_portattractors(da::Int64, db::Int64, cmap::Int64, draft::Int64)
    WM.set_theme!(WM.theme_black())
    fig = WM.Figure(size = (1200, 900))
    for k in 1:12
        a0, b0, c, d = _CLIFFORD[k]
        a = a0 + Float64(da) / 200.0
        b = b0 + Float64(db) / 200.0
        z = draft == 1 ? _clifford(a, b, c, d, 40_000, 150) : _clifford(a, b, c, d, 300_000, 300)
        i = (k - 1) ÷ 4 + 1
        j = (k - 1) % 4 + 1
        ax = WM.Axis(fig[i, j]; aspect = 1,
            title = _hundredths(a) * ", " * _hundredths(b) * ", " * _hundredths(c) * ", " * _hundredths(d))
        WM.heatmap!(ax, z; colormap = _port_colormap(cmap))
        WM.hidedecorations!(ax)
        WM.hidespines!(ax)
    end
    WM.rowgap!(fig, 5)
    WM.colgap!(fig, 1)
    WM.set_theme!()
    return fig
end

function _port_colormap(i::Int64)::WM.ColormapSpec
    i == 2 && return WM.to_colormap_spec(:viridis)
    i == 3 && return WM.to_colormap_spec(:cividis)
    return WM.to_colormap_spec(:inferno)
end

@island hydrate = :visible function PortAttractors()
    da, set_da = create_signal(Int64(0))
    db, set_db = create_signal(Int64(0))
    cmap, set_cmap = create_signal(Int64(1))
    draft, set_draft = create_signal(Int64(0))

    create_effect(
        () -> begin
            fig = _build_portattractors(da(), db(), cmap(), draft())
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    return Div(
        :class => "wm-stage w-full",
        Div(
            :class => "w-full overflow-x-auto bg-black",
            Canvas(
                :width => 1200,
                :height => 900,
                :style => "display:block;width:100%;max-width:1200px;margin:0 auto;height:auto;",
                Symbol("aria-label") => "Twelve Clifford attractors",
            ),
        ),
        Div(
            :class =>
                "flex flex-wrap justify-center gap-2 w-full px-4 py-3 border-t border-[var(--hairline)] bg-[var(--surface-2)]/50",
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "nudge a"),
                Input(
                    :type => "range",
                    :min => "-40",
                    :max => "40",
                    :step => "1",
                    :value => "0",
                    :on_input => set_da,
                    :on_pointerdown => () -> set_draft(Int64(1)),
                    :on_pointerup => () -> set_draft(Int64(0)),
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "nudge a",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    da,
                ),
            ),
            Div(
                :class => "wm-control-bar flex items-center gap-2 px-3 py-1.5",
                Span(:class => "text-xs font-mono wm-muted", "nudge b"),
                Input(
                    :type => "range",
                    :min => "-40",
                    :max => "40",
                    :step => "1",
                    :value => "0",
                    :on_input => set_db,
                    :on_pointerdown => () -> set_draft(Int64(1)),
                    :on_pointerup => () -> set_draft(Int64(0)),
                    :class => "wm-range w-28",
                    Symbol("aria-label") => "nudge b",
                ),
                Span(
                    :class =>
                        "text-xs font-mono font-semibold tabular-nums text-[var(--text)] min-w-[3ch] text-right",
                    db,
                ),
            ),
            Button(
                :type => "button",
                :on_click => () -> set_cmap(Int64(1)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "inferno",
            ),
            Button(
                :type => "button",
                :on_click => () -> set_cmap(Int64(2)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "viridis",
            ),
            Button(
                :type => "button",
                :on_click => () -> set_cmap(Int64(3)),
                :class => "wm-btn wm-btn-sm font-mono select-none",
                "cividis",
            ),
        ),
    )
end
