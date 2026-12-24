# routes/signals/index.jl: moving a Makie Observables script to Therapy signals.

() -> begin
    c(s) = Code(:class => "wm-code", s)
    ext(href, label) =
        A(:href => href, :target => "_blank", :rel => "noopener noreferrer", :class => "wm-link", label)

    observables_code = """using GLMakie

freq = Observable(3)
xs = range(0, 6; length = 200)
ys = @lift sin.(\$freq .* xs)

fig = Figure()
ax = Axis(fig[1, 1]; title = @lift("freq = \$(\$freq)"))
lines!(ax, xs, ys)

sl = Slider(fig[2, 1]; range = 1:8, startvalue = 3)
connect!(freq, sl.value)
fig"""

    signals_code = """using Therapy
import WasmMakie as WM

function wave_figure(freq::Int64)
    xs = collect(range(0.0, 6.0; length = 200))
    ys = sin.(Float64(freq) .* xs)
    fig = WM.Figure()
    ax = WM.Axis(fig[1, 1]; title = "freq = " * string(freq))
    WM.lines!(ax, xs, ys)
    return fig
end

@island function Wave()
    freq, set_freq = create_signal(Int64(3))
    create_effect(() -> WM.render!(wave_figure(freq()), WM.WasmCtx()))
    return Div(
        Canvas(:width => 600, :height => 450),
        Input(:type => "range", :min => "1", :max => "8",
              :value => "3", :on_input => set_freq),
        Span(freq),
    )
end"""

    rows = [
        ("x = Observable(3)", "x, set_x = create_signal(Int64(3))", "A signal is a getter and a setter."),
        ("x[]", "x()", "Reading inside an effect also subscribes to it."),
        ("x[] = 5", "set_x(Int64(5))", "Effects that read x run again."),
        ("y = @lift f(\$x)", "y = create_memo(() -> f(x()))", "Or call f(x()) inside the effect."),
        ("on(x) do v … end", "create_effect(() -> (v = x(); …))", "Runs once at the start, then on every change."),
        ("onany(f, a, b)", "create_effect(() -> f(a(), b()))", "Read as many signals as you need."),
        ("Slider(fig[2, 1]; range = 1:8)", "Input(:type => \"range\", :on_input => set_x)", "Controls are HTML, outside the figure."),
        ("Button(fig[2, 1])", "Button(:on_click => () -> set_x(…), \"Go\")", "Therapy's Button, not Makie's."),
        ("Toggle(fig[2, 1])", "Button(:on_click => () -> set_on(1 - on()))", "Hold the state as 0 or 1."),
        ("sl.value inside the figure", "press!(fig, sl, x, y)", "Makie's own controls also work. Pass them the position of the pointer and draw again."),
        ("p.color = :red", "p.color = :red", "Same. Do it before the figure is drawn."),
        ("notify(x)", "set_x(new_value)", "Set a new value instead of changing an array in place."),
    ]
    table = Div(
        :class => "wm-table-wrap",
        Table(
            :class => "wm-table",
            Thead(Tr(Th("Makie"), Th("Therapy"), Th("Note"))),
            Tbody([
                Tr(
                    Td(:class => "w-[29%]", c(a)),
                    Td(:class => "w-[41%]", c(b)),
                    Td(note),
                ) for (a, b, note) in rows
            ]...),
        ),
    )

    sections = Tuple{String, String}[
        ("difference", "The one real difference"),
        ("side-by-side", "Side by side"),
        ("table", "Translation table"),
        ("tips", "Making it work well"),
    ]
    body = Div(
        :class => "space-y-12",
        Div(
            :class => "space-y-4",
            H1(:class => "wm-display text-3xl sm:text-4xl", "Observables to Signals"),
            P(:class => "wm-lede", "How to turn an interactive Makie script into a Therapy island."),
        ),
        Section(
            :class => "space-y-3",
            H2(:id => "difference", :class => "wm-h2", "The one real difference"),
            P(
                :class => "wm-prose",
                "In Makie the figure stays alive. You pass it an ", c("Observable"),
                ", and when the value changes Makie updates that part of the scene. In WasmMakie a figure is a plain value. You write a function that takes the current numbers and returns a figure, and an effect draws it again whenever a signal changes.",
            ),
            P(
                :class => "wm-prose",
                "So your plotting code stays the same, but it moves into a function, and the ", c("@lift"), "s become ordinary Julia.",
            ),
        ),
        Section(
            :class => "space-y-3",
            H2(:id => "side-by-side", :class => "wm-h2", "Side by side"),
            Div(
                :class => "grid gap-4 lg:grid-cols-2",
                CodePanel("Makie", "Observables", observables_code),
                CodePanel("WasmMakie", "Therapy signals", signals_code),
            ),
            P(:class => "wm-prose", "The same pattern with three signals and six plots, running:"),
            SheetBasics(),
        ),
        Section(
            :class => "space-y-3",
            H2(:id => "table", :class => "wm-h2", "Translation table"),
            table,
        ),
        Section(
            :class => "space-y-3",
            H2(:id => "tips", :class => "wm-h2", "Making it work well"),
            Ul(
                :class => "wm-prose list-disc pl-5 space-y-2",
                Li("Signals hold simple values: ", c("Int64"), ", ", c("Float64"), ", ", c("Bool"), " or ", c("String"), ". Build arrays inside the figure function."),
                Li("Give the figure function typed arguments and arrays of one number type. The code is compiled before it runs, so Julia has to know every type."),
                Li("Keep fixed data out of signals. If nothing changes it, compute it in the function."),
                Li("Put figures that share controls in one island. They then share one wasm file."),
                Li("Use ", c("hydrate = :visible"), " for figures further down the page, so they load only when someone scrolls to them."),
            ),
            P(
                :class => "wm-prose",
                "For plot options, see the ", ext("https://docs.makie.org/", "Makie docs"),
                ". For how Makie itself handles interaction, see its ",
                ext("https://docs.makie.org/stable/explanations/observables", "Observables page"), ".",
            ),
        ),
    )
    return PageWithTOC(sections, body)
end
