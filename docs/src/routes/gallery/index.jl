# routes/gallery/index.jl: Live WasmGC dashboard + full static Canvas2D recipe gallery.

() -> begin
    c(s) = Code(:class => "wm-code", s)

    sections = Tuple{
        String,
        String,
    }[("live-dashboard", "Live WasmGC Dashboard"), ("recipe-gallery", "2D Recipe Gallery")]

    dashboard_source = """import WasmMakie as WM
using WasmMakie: band!, barplot!, heatmap!, lines!, scatter!

function _build_dashboard_figure(fi::Int64, npts::Int64, sh::Int64)
    f = Float64(fi)
    phase = Float64(sh) * 0.5
    fig = WM.Figure(size = (960.0, 560.0))

    ax_ln = WM.Axis(
        fig[1, 1];
        title = "lines! + band!",
        subtitle = "freq + n_pts",
        xlabel = "x",
        ylabel = "sin(freq * x)",
    )
    n_ln = npts * Int64(10)
    xs_ln = Float64[]
    ys_ln = Float64[]
    lo_ln = Float64[]
    hi_ln = Float64[]
    i = Int64(1)
    while i <= n_ln
        xi = Float64(i) / Float64(n_ln) * 6.283185307179586
        yi = sin(xi * f)
        push!(xs_ln, xi)
        push!(ys_ln, yi)
        push!(lo_ln, yi - 0.18)
        push!(hi_ln, yi + 0.18)
        i = i + Int64(1)
    end
    band!(ax_ln, xs_ln, lo_ln, hi_ln; color = (WM.Cycled(1), 0.22))
    lines!(ax_ln, xs_ln, ys_ln; color = WM.Cycled(1), linewidth = 2.0)

    ax_sc = WM.Axis(
        fig[1, 2];
        title = "scatter!",
        subtitle = "n_pts",
        xlabel = "x",
        ylabel = "y",
    )
    xs_sc = Float64[]
    ys_sc = Float64[]
    seed = UInt64(1)
    j = Int64(1)
    while j <= npts
        seed = seed * UInt64(6364136223846793005) + UInt64(1442695040888963407)
        fx = Float64(seed >> 32) / Float64(typemax(UInt32))
        seed = seed * UInt64(6364136223846793005) + UInt64(1442695040888963407)
        fy = Float64(seed >> 32) / Float64(typemax(UInt32))
        push!(xs_sc, fx * 10.0)
        push!(ys_sc, fy * 10.0)
        j = j + Int64(1)
    end
    scatter!(ax_sc, xs_sc, ys_sc; color = WM.Cycled(2), markersize = 8.5)

    ax_bp = WM.Axis(
        fig[2, 1];
        title = "barplot!",
        subtitle = "shift",
        xlabel = "Category",
        ylabel = "Value",
    )
    base = Float64[3.0, 7.0, 2.0, 5.0, 8.0, 4.0, 6.0]
    nb = Int64(length(base))
    xs_bp = Float64[]
    hs_bp = Float64[]
    k = Int64(1)
    while k <= nb
        push!(xs_bp, Float64(k))
        idx = (k - Int64(1) + sh) % nb
        if idx < Int64(0)
            idx = idx + nb
        end
        push!(hs_bp, base[idx + Int64(1)])
        k = k + Int64(1)
    end
    barplot!(ax_bp, xs_bp, hs_bp; color = WM.Cycled(3))

    ax_hm = WM.Axis(
        fig[2, 2];
        title = "heatmap!",
        subtitle = "freq + shift",
        xlabel = "x",
        ylabel = "y",
    )
    nx = Int64(22)
    ny = Int64(14)
    values = Float64[]
    col = Int64(0)
    while col < ny
        rowi = Int64(0)
        while rowi < nx
            x = Float64(rowi) / Float64(nx) * 6.283185307179586
            y = Float64(col) / Float64(ny) * 6.283185307179586
            push!(values, sin(x * f + phase) * cos(y * f))
            rowi = rowi + Int64(1)
        end
        col = col + Int64(1)
    end
    xs_hm = Float64[]
    e = Int64(0)
    while e <= nx
        push!(xs_hm, Float64(e) / Float64(nx) * 10.0)
        e = e + Int64(1)
    end
    ys_hm = Float64[]
    e = Int64(0)
    while e <= ny
        push!(ys_hm, Float64(e) / Float64(ny) * 6.0)
        e = e + Int64(1)
    end
    heatmap!(ax_hm, xs_hm, ys_hm, values, nx, ny; colormap = :viridis)

    return fig
end

@island hydrate = :visible function LiveDashboard()
    freq, set_freq = create_signal(Int64(3))
    n_pts, set_n_pts = create_signal(Int64(16))
    shift, set_shift = create_signal(Int64(0))

    create_effect(
        () -> begin
            fig = _build_dashboard_figure(freq(), n_pts(), shift())
            WM.render!(fig, WM.WasmCtx())
        end,
    )

    return Div(
        Canvas(:width => 960, :height => 560),
        Button(:on_click => () -> set_freq(max(Int64(1), freq() - Int64(1))), "-"),
        Span(freq),
        Button(:on_click => () -> set_freq(min(Int64(8), freq() + Int64(1))), "+"),
        Button(:on_click => () -> set_n_pts(max(Int64(4), n_pts() - Int64(4))), "-"),
        Span(n_pts),
        Button(:on_click => () -> set_n_pts(min(Int64(40), n_pts() + Int64(4))), "+"),
        Button(:on_click => () -> set_shift(shift() - Int64(1)), "-"),
        Span(shift),
        Button(:on_click => () -> set_shift(shift() + Int64(1)), "+"),
    )
end"""

    body = Div(
        :class => "space-y-12",
        Div(
            :class => "space-y-3",
            H1(:class => "wm-display text-3xl sm:text-4xl", "Interactive Gallery"),
            P(
                :class => "wm-lede",
                "Every plot on this page is rendered live on HTML Canvas2D by WasmMakie, with zero pre-rendered PNG screenshots.",
            ),
        ),
        Section(
            :class => "space-y-4",
            H2(:id => "live-dashboard", :class => "wm-h2", "Live WasmGC Dashboard"),
            P(
                :class => "wm-prose",
                "One 2×2 ",
                c("WasmMakie.Figure"),
                " compiled to an external ",
                c(".wasm"),
                " module with ",
                c("@island hydrate = :visible"),
                ". Three signals drive four linked subplots simultaneously, recomputing layout, ticks, and draw calls client-side on every click.",
            ),
            LiveDashboard(),
            Details(
                :class => "wm-source",
                Summary(
                    Span("View Julia source for LiveDashboard"),
                    Span(:class => "text-xs wm-muted", "LiveDashboard.jl"),
                ),
                CodeBlock(dashboard_source; lang = "julia", scroll = true),
            ),
        ),
        Section(
            :class => "space-y-4",
            H2(:id => "recipe-gallery", :class => "wm-h2", "2D Recipe Gallery"),
            P(
                :class => "wm-prose",
                "All 32 scenes below are generated at build time through ",
                c("html_snippet(fig; hidpi = true)"),
                " and replayed onto HTML Canvas2D with bundled fonts. For full recipe option reference, see ",
                A(
                    :href => "https://docs.makie.org/",
                    :target => "_blank",
                    :rel => "noopener noreferrer",
                    :class => "wm-link",
                    "docs.makie.org",
                ),
                ".",
            ),
            GalleryGrid(),
        ),
    )

    return PageWithTOC(sections, body)
end
