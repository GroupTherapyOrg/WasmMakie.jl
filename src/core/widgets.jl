# Slider, IntervalSlider, SliderGrid, Toggle, Button, Checkbox, Menu and Textbox. Attributes,
# sizes and looks follow Makie v0.24.17 (src/makielayout/blocks/*.jl and types.jl).
# License: MIT (see VENDORED.md).
#
# CairoMakie draws these blocks at rest. The same happens here, and `press!` tells a widget
# where the pointer went down, so that a page can make them respond.

const ACCENT = (79.0 / 255.0, 122.0 / 255.0, 214.0 / 255.0, 1.0)
const ACCENT_DIMMED = (174.0 / 255.0, 192.0 / 255.0, 230.0 / 255.0, 1.0)

@attributes SliderAttrs begin
    halign::HAlign = :center
    valign::VAlign = :center
    width::Size = automatic
    height::Size = automatic
    tellwidth::Flag = true
    tellheight::Flag = true
    linewidth::Num = 10
    color_active_dimmed::Col = ACCENT_DIMMED
    color_active::Col = ACCENT
    color_inactive::Col = (0.94, 0.94, 0.94)
    horizontal::Flag = true
    alignmode::Align = Inside()
    update_while_dragging::NoOp = nothing
    snap::NoOp = nothing
end

@attributes IntervalSliderAttrs begin
    halign::HAlign = :center
    valign::VAlign = :center
    width::Size = automatic
    height::Size = automatic
    tellwidth::Flag = true
    tellheight::Flag = true
    linewidth::Num = 10
    color_active_dimmed::Col = ACCENT_DIMMED
    color_active::Col = ACCENT
    color_inactive::Col = (0.94, 0.94, 0.94)
    horizontal::Flag = true
    alignmode::Align = Inside()
    snap::NoOp = nothing
end

@attributes ToggleAttrs begin
    halign::HAlign = :center
    valign::VAlign = :center
    width::Size = automatic
    height::Size = automatic
    tellwidth::Flag = true
    tellheight::Flag = true
    cornersegments::NoOp = nothing
    framecolor_inactive::Col = (0.94, 0.94, 0.94)
    framecolor_active::Col = ACCENT_DIMMED
    buttoncolor::Col = ACCENT
    active::Flag = false
    toggleduration::NoOp = nothing
    rimfraction::Num = 0.33
    alignmode::Align = Inside()
    orientation::Turn = :horizontal
    length::Num = 32
    markersize::Num = 18
end

@attributes ButtonAttrs begin
    halign::HAlign = :center
    valign::VAlign = :center
    padding::Sides = 8
    fontsize::Num = inherit(fontsize)
    label::Txt = "Button"
    font::Font = :regular
    width::Size = automatic
    height::Size = automatic
    tellwidth::Flag = true
    tellheight::Flag = true
    cornerradius::Num = 4
    cornersegments::NoOp = nothing
    strokewidth::Num = 2
    strokecolor::Col = :transparent
    buttoncolor::Col = (0.94, 0.94, 0.94)
    labelcolor::Col = inherit(textcolor)
    labelcolor_hover::Col = :black
    labelcolor_active::Col = :white
    buttoncolor_active::Col = ACCENT
    buttoncolor_hover::Col = ACCENT_DIMMED
    clicks::Count = 0
    alignmode::Align = Inside()
end

@attributes CheckboxAttrs begin
    halign::HAlign = :center
    valign::VAlign = :center
    width::Size = automatic
    height::Size = automatic
    tellwidth::Flag = true
    tellheight::Flag = true
    size::Num = 11
    checkmarksize::Num = 0.85
    checkmark::Marker = _checkmark()
    roundness::Num = 0.15
    checkboxstrokewidth::Num = 1.5
    checkboxcolor_checked::Col = ACCENT
    checkboxcolor_unchecked::Col = inherit(backgroundcolor)
    checkboxstrokecolor_checked::Col = ACCENT
    checkboxstrokecolor_unchecked::Col = ACCENT
    checkmarkcolor_unchecked::Col = :transparent
    checkmarkcolor_checked::Col = :white
    alignmode::Align = Inside()
    checked::Flag = false
    onchange::NoOp = nothing
end

@attributes MenuAttrs begin
    height::Size = automatic
    width::Size = nothing
    tellwidth::Flag = true
    tellheight::Flag = true
    halign::HAlign = :center
    valign::VAlign = :center
    alignmode::Align = Inside()
    i_selected::Count = 0
    is_open::Flag = false
    cell_color_hover::Col = ACCENT_DIMMED
    cell_color_active::Col = ACCENT
    cell_color_inactive_even::Col = (0.97, 0.97, 0.97)
    cell_color_inactive_odd::Col = (0.97, 0.97, 0.97)
    selection_cell_color_inactive::Col = (0.94, 0.94, 0.94)
    dropdown_arrow_color::Col = (:black, 0.2)
    dropdown_arrow_size::Num = 10
    fontsize::Num = inherit(fontsize)
    textpadding::Sides = (8, 10, 8, 8)
    textcolor::Col = :black
    textcolor_active::Col = :white
    textcolor_hover::Col = :black
    direction::Side = automatic
    prompt::Txt = "Select..."
    scroll_speed::NoOp = nothing
    searchable::Flag = true
    search_placeholder::Txt = "Search..."
    filter::NoOp = nothing
end

@attributes TextboxAttrs begin
    height::Size = automatic
    width::Size = automatic
    tellwidth::Flag = true
    tellheight::Flag = true
    halign::HAlign = :center
    valign::VAlign = :center
    alignmode::Align = Inside()
    placeholder::Txt = "Click to edit..."
    reset_on_defocus::Flag = false
    defocus_on_submit::Flag = true
    fontsize::Num = inherit(fontsize)
    textcolor::Col = inherit(textcolor)
    textcolor_placeholder::Col = (0.5, 0.5, 0.5)
    font::Font = :regular
    boxcolor::Col = :transparent
    boxcolor_focused::Col = :transparent
    boxcolor_focused_invalid::Col = (1.0, 0.0, 0.0, 0.3)
    boxcolor_hover::Col = :transparent
    bordercolor::Col = (0.8, 0.8, 0.8)
    bordercolor_hover::Col = ACCENT_DIMMED
    bordercolor_focused::Col = ACCENT
    bordercolor_focused_invalid::Col = (1.0, 0.0, 0.0)
    borderwidth::Num = 1
    textpadding::Sides = 8
    focused::Flag = false
    cornerradius::Num = 5
    cornersegments::NoOp = nothing
    restriction::NoOp = nothing
    cursorcolor::Col = ACCENT
end

"Makie's check mark, 1 unit wide."
_checkmark() = MarkerSpec(
    MARKER_PATH, "", PathCommand[
        MoveTo(0.3363373876533325, 0.39475008845890747),
        EllipticalArc(0.34987077141568146, 0.3208468810035716, 0.0751321272708647, 0.0751321272708647, 1.0 * pi, 4.8935053412759295, 5.678772953012054),
        LineTo(-0.09778544024244105, -0.1950371131217847),
        LineTo(-0.2911919647294767, 0.04681398593725239),
        EllipticalArc(-0.3498603069064249, -0.00012067262605164852, 0.0751321272708647, 0.0751321272708647, 1.0 * pi, 3.8163334380615828, 5.387008069992899),
        EllipticalArc(-0.34986509507510244, -0.00012450188390049555, 0.0751321272708647, 0.0751321272708647, 1.0 * pi, 5.386926466419379, 6.957641634445961),
        LineTo(-0.15204100401322937, -0.3677823026093326),
        EllipticalArc(-0.09337086532279767, -0.3208378631297847, 0.07513964048359179, 0.07513964048359179, 1.0 * pi, 0.6748274942364088, 2.536889061172122),
        LineTo(0.4116847334071688, 0.27813876341951527),
        EllipticalArc(0.3498675572865699, 0.3208409095566856, 0.0751321272708647, 0.0751321272708647, 1.0 * pi, 2.537080602891556, 4.10788690698463),
        EllipticalArc(0.3498613974390648, 0.3208451650264268, 0.0751321272708647, 0.0751321272708647, 1.0 * pi, 4.107787258028502, 4.893378501479663),
        ClosePath(),
    ],
)

# ── Shared by all widgets ────────────────────────────────────────────────────
abstract type AbstractWidget end

const _NO_POS = (0.0, 0.0, 0.0)
const _CLEAR = (0.0, 0.0, 0.0, 0.0)
const _NO_FONT = FontSpec(Int64(0), Int64(400), Int64(0))
_no_marker() = MarkerSpec(Int64(0), "")
_shape_box(x1, y1, x2, y2, radius::Float64, fill::RGBA4, line::RGBA4 = _CLEAR, w::Float64 = 0.0) =
    WidgetShape(SHAPE_BOX, x1, y1, x2, y2, radius, fill, line, w, "", _NO_FONT, (0.0, 0.0), _no_marker())
_shape_circle(x, y, d::Float64, c::RGBA4) =
    WidgetShape(SHAPE_CIRCLE, x, y, _NO_POS, _NO_POS, d, c, _CLEAR, 0.0, "", _NO_FONT, (0.0, 0.0), _no_marker())
"`strokewidth` 1 = round ends, 0 = flat."
_shape_line(x1, y1, x2, y2, w::Float64, c::RGBA4, round::Bool) =
    WidgetShape(SHAPE_LINE, x1, y1, x2, y2, w, c, _CLEAR, round ? 1.0 : 0.0, "", _NO_FONT, (0.0, 0.0), _no_marker())
_shape_text(x, y, s::String, size::Float64, font::FontSpec, c::RGBA4, align::NTuple{2, Float64}) =
    WidgetShape(SHAPE_TEXT, x, y, _NO_POS, _NO_POS, size, c, _CLEAR, 0.0, s, font, align, _no_marker())
_shape_marker(x, y, size::Float64, c::RGBA4, m::MarkerSpec) =
    WidgetShape(SHAPE_MARKER, x, y, _NO_POS, _NO_POS, size, c, _CLEAR, 0.0, "", _NO_FONT, (0.0, 0.0), m)

_empty_widget(gp::GridPosition, pixels::Int64) = Widget(
    gp.row, gp.col, gp.row2, gp.col2, FILL_CELL, pixels, WidgetShape[], WidgetShape[], 0.0, 0.0, Int64(-1), nothing,
)

"Attributes of widget `W` from the theme: globals first, then its own section."
function _widget_attrs(a::A, name::Symbol, th::Theme)::A where {A <: AttributeTable}
    _resolve_attrs!(a, getfield(th, :globals))
    for o in getfield(th, :plots)
        o.plot === name && _set_from_theme!(a, o)
    end
    return a
end
@generated function _set_from_theme!(a::A, o::PlotOverride) where {A <: AttributeTable}
    body = Expr(:block)
    for n in attribute_names(A)
        q = QuoteNode(n)
        push!(
            body.args,
            :(o.attr === $q && setfield!(a, $q, _theme_value(attr_kind(A, Val{$q}()), o, getfield(a, $q)))),
        )
    end
    push!(body.args, :(return nothing))
    return body
end
_theme_value(::Val, o::PlotOverride, current) = current
_theme_value(::Val{:Num}, o::PlotOverride, current) = o.num
_theme_value(::Val{:Flag}, o::PlotOverride, current) = o.num != 0.0
_theme_value(::Val{:Count}, o::PlotOverride, current) = round(Int64, o.num)
_theme_value(::Val{:Size}, o::PlotOverride, current) = fixed_size(o.num)
_theme_value(::Val{:Col}, o::PlotOverride, current) = o.sym === :color ? o.color : _color(o.sym)
_theme_value(::Val{:Sides}, o::PlotOverride, current) = o.sym === :num ? (o.num, o.num, o.num, o.num) : o.color
_theme_value(::Val{:Font}, o::PlotOverride, current) = attr_convert(Val{:Font}(), o.sym)
_theme_value(::Val{:HAlign}, o::PlotOverride, current) =
    o.sym === :num ? o.num : attr_convert(Val{:HAlign}(), o.sym)
_theme_value(::Val{:VAlign}, o::PlotOverride, current) =
    o.sym === :num ? o.num : attr_convert(Val{:VAlign}(), o.sym)

# Own state first, then the attribute table. Setting anything redraws the widget.
@inline function Base.getproperty(w::W, s::Symbol) where {W <: AbstractWidget}
    hasfield(W, s) && return getfield(w, s)
    return _widget_get(w, Val{s}())
end
_widget_get(w::AbstractWidget, ::Val{S}) where {S} = getproperty(getfield(w, :attrs), S)
@inline function Base.setproperty!(w::AbstractWidget, s::Symbol, v)
    _widget_set!(w, Val{s}(), v)
    _refresh!(w)
    return v
end
_widget_set!(w::AbstractWidget, ::Val{S}, v) where {S} =
    (_setattrs!(getfield(w, :attrs), NamedTuple{(S,)}((v,))); nothing)

"Put a finished widget into its figure or grid."
function _add_widget!(gp::GridPosition, w::AbstractWidget)
    _refresh!(w)
    w.widget.owner = w
    _push_block!(gp, g -> g.widgets, w.widget)
    return w
end
_place_widget!(w::AbstractWidget, width::Float64, height::Float64) =
    (w.widget.place = _block_place(w.attrs, width, height); nothing)

# ── Drawing ──────────────────────────────────────────────────────────────────
_wpos(p::WidgetPos, w::Float64, h::Float64)::Float64 = p[1] * w + p[2] * h + p[3]

"The rectangle that is drawn into, given the one from the layout."
function _widget_frame(w::Widget, r::Rect2)::Rect2
    w.pixels == WIDGET_EXACT && return r
    if w.pixels == WIDGET_ROUNDED
        rw, rh = round(r.w), round(r.h)
        return Rect2(round(r.x), round(r.y + r.h) - rh, rw, rh)
    end
    q = _round_rect(r)
    return Rect2(q.x, q.y + q.h - r.h, r.w, r.h)
end

function _clip_to!(ctx, r::Rect2)
    save(ctx)
    begin_path(ctx)
    rect(ctx, r.x, r.y, r.w, r.h)
    clip_nonzero(ctx)
    return nothing
end

function draw_widget!(ctx, w::Widget, cell::Rect2)
    r = _widget_frame(w, cell)
    w.pixels == WIDGET_CLIPPED && _clip_to!(ctx, _round_rect(cell))
    for s in w.shapes
        cut = w.pixels == WIDGET_ROUNDED && s.kind == SHAPE_TEXT
        cut && _clip_to!(ctx, r)
        _draw_shape!(ctx, s, r)
        cut && restore(ctx)
    end
    w.pixels == WIDGET_CLIPPED && restore(ctx)
    return nothing
end

function _draw_shape!(ctx, s::WidgetShape, r::Rect2)
    x1, y1 = r.x + _wpos(s.x1, r.w, r.h), r.y + _wpos(s.y1, r.w, r.h)
    x2, y2 = r.x + _wpos(s.x2, r.w, r.h), r.y + _wpos(s.y2, r.w, r.h)
    c = s.color
    if s.kind == SHAPE_BOX
        q = s.size
        _rounded_rect_path!(ctx, Rect2(x1, y1, x2 - x1, y2 - y1), (q, q, q, q))
        _fill_stroke!(ctx, c, s.strokecolor, s.strokewidth)
    elseif c[4] <= 0.0
        return nothing
    elseif s.kind == SHAPE_CIRCLE
        begin_path(ctx)
        arc(ctx, x1, y1, 0.5 * s.size, 0.0, 2.0 * pi, Int64(0))
        _fill_stroke!(ctx, c, _CLEAR, 0.0)
    elseif s.kind == SHAPE_LINE
        _set_stroke!(ctx, c, s.size)
        set_line_cap(ctx, s.strokewidth > 0.0 ? Int64(1) : Int64(0))
        begin_path(ctx)
        move_to(ctx, x1, y1)
        line_to(ctx, x2, y2)
        stroke(ctx)
        set_line_cap(ctx, Int64(0))
    elseif s.kind == SHAPE_TEXT
        isempty(s.text) || _draw_text_at!(ctx, s.text, x1, y1, s.size, s.align[1], s.align[2], 0.0, c, s.font)
    elseif s.kind == SHAPE_MARKER
        if s.marker.code == MARKER_PATH
            _draw_path_marker!(ctx, s.marker.path, x1, y1, s.size, s.size, 0.0, c, _CLEAR, 0.0)
        else
            _draw_single_marker!(ctx, s.marker.code, s.marker.char, x1, y1, s.size, 0.0, c, _CLEAR, 0.0, Int64(0))
        end
    end
    return nothing
end
function _fill_stroke!(ctx, fill::RGBA4, line::RGBA4, w::Float64)
    if fill[4] > 0.0
        set_fill_rgba(ctx, 255.0 * fill[1], 255.0 * fill[2], 255.0 * fill[3], fill[4])
        fill_nonzero(ctx)
    end
    if w > 0.0 && line[4] > 0.0
        _set_stroke!(ctx, line, w)
        stroke(ctx)
    end
    return nothing
end

"Area of an open menu, on whole pixels and within the figure."
function _list_area(w::Widget, r::Rect2, height::Float64)::Rect2
    below, above = height - (r.y + r.h), r.y
    up = w.listside == 1 || (w.listside == -1 && below < w.listheight && below <= above)
    y1 = up ? max(0.0, r.y - w.listheight) : r.y + r.h
    y2 = up ? r.y : min(height, r.y + r.h + w.listheight)
    return _round_rect(Rect2(r.x, y1, r.w, y2 - y1))
end
function _has_open_list(g)::Bool
    for w in g.widgets
        isempty(w.list) || return true
    end
    for s in g.subgrids
        _has_open_list(s) && return true
    end
    return false
end

"Open menus lie on top of the rest of the figure."
function _draw_lists!(ctx, s::GridSetup, r::Rect2, g, height::Float64)
    rects = _solve_blocks(s, r, g)
    first = length(g.axes) + length(g.axes3) + length(g.polars)
    for i in eachindex(g.widgets)
        w = g.widgets[i]
        isempty(w.list) && continue
        area = _list_area(w, rects[first + i], height)
        _clip_to!(ctx, area)
        for q in w.list
            _draw_shape!(ctx, q, Rect2(area.x, area.y - w.listscroll, area.w, w.listheight))
        end
        restore(ctx)
    end
    for i in eachindex(g.subgrids)
        _draw_lists!(ctx, s.subs[i], rects[length(rects) - length(g.subgrids) + i], g.subgrids[i], height)
    end
    return nothing
end

# ── Pointer ──────────────────────────────────────────────────────────────────
"Where the layout puts a widget, in figure pixels from the top left corner."
function _widget_rect(fig::Figure, w::Widget)::Rect2
    found, r = _widget_rect_in(_measure_grid(fig), Rect2(0.0, 0.0, fig.width, fig.height), fig, w)
    found || error("this widget is not in the figure")
    return r
end
function _widget_rect_in(s::GridSetup, r::Rect2, g, w::Widget)::Tuple{Bool, Rect2}
    rects = _solve_blocks(s, r, g)
    first = length(g.axes) + length(g.axes3) + length(g.polars)
    for i in eachindex(g.widgets)
        g.widgets[i] === w && return (true, rects[first + i])
    end
    for i in eachindex(g.subgrids)
        found, q = _widget_rect_in(s.subs[i], rects[length(rects) - length(g.subgrids) + i], g.subgrids[i], w)
        found && return (true, q)
    end
    return (false, r)
end
_inside(r::Rect2, x::Float64, y::Float64)::Bool = r.x <= x <= r.x + r.w && r.y <= y <= r.y + r.h

"""
    press!(fig, widget, x, y) -> Bool

Let a widget respond to the pointer at pixel `(x, y)` of the figure: a slider moves there, a
toggle or checkbox flips, a button counts one more click, a menu opens or picks an entry, a
textbox gets or loses the focus. Returns whether something changed, so that you know when to
draw again. Call it from `pointerdown`, and for sliders from `pointermove` too.
"""
function press!(fig::Figure, w::AbstractWidget, x::Real, y::Real)::Bool
    return _press!(fig, w, _widget_rect(fig, w.widget), Float64(x), Float64(y))
end

# ── Slider ───────────────────────────────────────────────────────────────────
"A fraction of a slider's track as a position: the track ends half its thickness from the edge."
_track_pos(horizontal::Bool, f::Float64)::Tuple{WidgetPos, WidgetPos} = horizontal ?
    ((f, 0.5 - f, 0.0), (0.0, 0.5, 0.0)) : ((0.5, 0.0, 0.0), (f - 0.5, 1.0 - f, 0.0))
function _track_fraction(horizontal::Bool, r::Rect2, x::Float64, y::Float64)::Float64
    f = horizontal ? (x - r.x - 0.5 * r.h) / (r.w - r.h) : (r.y + r.h - 0.5 * r.w - y) / (r.h - r.w)
    return clamp(f, 0.0, 1.0)
end

"Index of the value in `range` nearest to `v`."
function closest_index(range::AbstractVector, v)::Int64
    best = Int64(1)
    for i in eachindex(range)
        range[i] == v && return Int64(i)
        abs(range[i] - v) < abs(range[best] - v) && (best = Int64(i))
    end
    return best
end
_index_fraction(i::Int64, n::Int)::Float64 = n > 1 ? Float64(i - 1) / Float64(n - 1) : 0.0
_fraction_index(f::Float64, n::Int)::Int64 = clamp(round(Int64, f * Float64(n - 1)) + 1, 1, n)

_default_format(x) = string(x)
_default_format(x::AbstractFloat) = string(_round_sigdigits(Float64(x), Int64(3)))
_default_format(x::Tuple{Any, Any}) = string("(", _default_format(x[1]), ", ", _default_format(x[2]), ")")
"Text for a value: from a function, or from a format string such as `\"{:.1f} V\"`."
_formatted(f::F, v) where {F <: Function} = _text_string(f(v))
_formatted(f::TickFormat, v::Real) = f.mode == FORMAT_HOST ? _host_label(f.precision, Float64(v)) :
    _format_ticks(f, Float64[v])[1].text
_as_format(f::F) where {F <: Function} = f
_as_format(f::AbstractString) = attr_convert(Val{:Fmt}(), f)

"""
    sl = Slider(fig[2, 1]; range = 0:0.01:10, startvalue = 3)
    sl.value

A slider. Read `sl.value`, move it with `set_close_to!(sl, 5)` or `sl.value = 5`.
"""
mutable struct Slider{T, F} <: AbstractWidget
    attrs::SliderAttrs
    range::Vector{T}
    selected_index::Int64
    format::F
    readouts::Vector{Label} # the value label of a `SliderGrid`
    widget::Widget
end
function Slider(
    gp::GridPosition; range = 0:0.01:10, startvalue = automatic, format::F = _default_format, kwargs...,
) where {F}
    attrs = _setattrs!(_widget_attrs(SliderAttrs(), :Slider, _parent_theme(gp)), values(kwargs))
    r = collect(range)
    i = startvalue isa Automatic ? closest_index(r, zero(eltype(r))) : closest_index(r, startvalue)
    return _add_widget!(gp, Slider(attrs, r, i, _as_format(format), Label[], _empty_widget(gp, WIDGET_EXACT)))
end
_widget_get(s::Slider, ::Val{:value}) = s.range[s.selected_index]
_widget_set!(s::Slider, ::Val{:value}, v) = (setfield!(s, :selected_index, closest_index(s.range, v)); nothing)
_widget_set!(s::Slider, ::Val{:selected_index}, i) = (setfield!(s, :selected_index, Int64(i)); nothing)
function _widget_set!(s::Slider{T}, ::Val{:range}, r) where {T}
    old = s.value
    setfield!(s, :range, convert(Vector{T}, collect(r)))
    setfield!(s, :selected_index, closest_index(s.range, old))
    return nothing
end

"Move a slider to the allowed value nearest to `v`, and return that value."
set_close_to!(s::Slider, v) = (s.value = v; s.value)

function _refresh!(s::Slider)
    a = s.attrs
    lw = a.linewidth
    a.horizontal ? _place_widget!(s, NaN, lw) : _place_widget!(s, lw, NaN)
    x0, y0 = _track_pos(a.horizontal, 0.0)
    x1, y1 = _track_pos(a.horizontal, _index_fraction(s.selected_index, length(s.range)))
    x2, y2 = _track_pos(a.horizontal, 1.0)
    s.widget.shapes = WidgetShape[
        _shape_line(x0, y0, x1, y1, lw, a.color_active_dimmed, true),
        _shape_line(x1, y1, x2, y2, lw, a.color_inactive, true),
        _shape_circle(x1, y1, lw, a.color_active),
    ]
    for l in s.readouts
        l.text = _formatted(s.format, s.value)
    end
    return nothing
end
function _press!(::Figure, s::Slider, r::Rect2, x::Float64, y::Float64)::Bool
    i = _fraction_index(_track_fraction(s.attrs.horizontal, r, x, y), length(s.range))
    i == s.selected_index && return false
    s.selected_index = i
    return true
end

"""
    sl = IntervalSlider(fig[2, 1]; range = 0:0.01:10, startvalues = (2, 5))
    sl.interval

A slider with two handles. Move it with `set_close_to!(sl, 3, 8)`.
"""
mutable struct IntervalSlider{T, F} <: AbstractWidget
    attrs::IntervalSliderAttrs
    range::Vector{T}
    selected_indices::Tuple{Int64, Int64}
    format::F
    readouts::Vector{Label}
    widget::Widget
end
function IntervalSlider(
    gp::GridPosition; range = 0:0.01:10, startvalues = automatic, format::F = _default_format, kwargs...,
) where {F}
    attrs = _setattrs!(_widget_attrs(IntervalSliderAttrs(), :IntervalSlider, _parent_theme(gp)), values(kwargs))
    r = collect(range)
    i = startvalues isa Automatic ? (Int64(1), Int64(length(r))) :
        (closest_index(r, startvalues[1]), closest_index(r, startvalues[2]))
    return _add_widget!(gp, IntervalSlider(attrs, r, i, _as_format(format), Label[], _empty_widget(gp, WIDGET_EXACT)))
end
_widget_get(s::IntervalSlider, ::Val{:interval}) =
    (s.range[s.selected_indices[1]], s.range[s.selected_indices[2]])
_widget_set!(s::IntervalSlider, ::Val{:interval}, v) = (
    setfield!(s, :selected_indices, minmax(closest_index(s.range, v[1]), closest_index(s.range, v[2])));
    nothing
)
_widget_set!(s::IntervalSlider, ::Val{:selected_indices}, i) =
    (setfield!(s, :selected_indices, (Int64(i[1]), Int64(i[2]))); nothing)
function _widget_set!(s::IntervalSlider{T}, ::Val{:range}, r) where {T}
    old = s.interval
    setfield!(s, :range, convert(Vector{T}, collect(r)))
    return _widget_set!(s, Val{:interval}(), old)
end
set_close_to!(s::IntervalSlider, lo, hi) = (s.interval = (lo, hi); s.interval)

function _refresh!(s::IntervalSlider)
    a = s.attrs
    lw = a.linewidth
    a.horizontal ? _place_widget!(s, NaN, lw) : _place_widget!(s, lw, NaN)
    n = length(s.range)
    x0, y0 = _track_pos(a.horizontal, 0.0)
    x1, y1 = _track_pos(a.horizontal, _index_fraction(s.selected_indices[1], n))
    x2, y2 = _track_pos(a.horizontal, _index_fraction(s.selected_indices[2], n))
    x3, y3 = _track_pos(a.horizontal, 1.0)
    s.widget.shapes = WidgetShape[
        _shape_circle(x0, y0, lw, a.color_inactive), _shape_circle(x3, y3, lw, a.color_inactive),
        _shape_line(x0, y0, x1, y1, lw, a.color_inactive, false),
        _shape_line(x1, y1, x2, y2, lw, a.color_active_dimmed, false),
        _shape_line(x2, y2, x3, y3, lw, a.color_inactive, false),
        _shape_circle(x1, y1, lw, a.color_active), _shape_circle(x2, y2, lw, a.color_active),
    ]
    for l in s.readouts
        l.text = _formatted(s.format, s.interval)
    end
    return nothing
end
"The nearer handle follows the pointer."
function _press!(::Figure, s::IntervalSlider, r::Rect2, x::Float64, y::Float64)::Bool
    f = _track_fraction(s.attrs.horizontal, r, x, y)
    n = length(s.range)
    i = _fraction_index(f, n)
    lo, hi = s.selected_indices
    d1, d2 = abs(f - _index_fraction(lo, n)), abs(f - _index_fraction(hi, n))
    first = d1 < d2 || (d1 == d2 && i < lo)
    new = first ? (i, hi) : (lo, i)
    new == (lo, hi) && return false
    s.selected_indices = new
    return true
end

# ── SliderGrid ───────────────────────────────────────────────────────────────
"""
    sg = SliderGrid(fig[2, 1],
        (label = "Voltage", range = 0:0.1:10, format = "{:.1f} V", startvalue = 5),
        (label = "Current", range = 0:0.1:20, format = x -> string(x, " A")))
    sg.sliders[1].value

Sliders with a label on the left and the current value on the right, one row per named tuple.
A row with `startvalues` (or `type = IntervalSlider`) gets an `IntervalSlider`.
"""
struct SliderGrid{S <: Tuple}
    layout::NestedGridHandle
    sliders::S
    valuelabels::Vector{Label}
    labels::Vector{Label}
end
function SliderGrid(
    gp::GridPosition, rows::Vararg{NamedTuple, N}; value_column_width = automatic, kwargs...,
) where {N}
    g = GridLayout(gp; kwargs...)
    labels, readouts = Label[], Label[]
    sliders = _slider_rows!(g, Int64(1), labels, readouts, rows)
    if value_column_width isa Automatic
        w = _widest(readouts, sliders, Int64(1))
        colsize!(g, 3, w)
    else
        colsize!(g, 3, value_column_width)
    end
    return SliderGrid(g, sliders, readouts, labels)
end
_slider_rows!(g::NestedGridHandle, i::Int64, labels, readouts, ::Tuple{}) = ()
function _slider_rows!(g::NestedGridHandle, i::Int64, labels, readouts, rows::Tuple)
    s = _slider_row!(g, i, labels, readouts, first(rows))
    return (s, _slider_rows!(g, i + 1, labels, readouts, Base.tail(rows))...)
end
function _slider_row!(g::NestedGridHandle, i::Int64, labels, readouts, nt::NamedTuple{K}) where {K}
    push!(labels, Label(g[i, 1], :label in K ? nt.label : ""; halign = :left))
    rest = Base.structdiff(nt, NamedTuple{(:label, :type)})
    s = _row_slider(Val{:startvalues in K}(), nt, g[i, 2], rest)
    l = Label(g[i, 3], " "; halign = :right)
    push!(readouts, l)
    push!(s.readouts, l)
    _refresh!(s)
    return s
end
_row_slider(::Val{true}, nt::NamedTuple, gp::GridPosition, rest::NamedTuple) = IntervalSlider(gp; rest...)
_row_slider(::Val{false}, nt::NamedTuple{K}, gp::GridPosition, rest::NamedTuple) where {K} =
    :type in K ? nt.type(gp; rest...) : Slider(gp; rest...)

"Width of the value column: the widest text at the start, middle and end of each range."
_widest(readouts::Vector{Label}, ::Tuple{}, i::Int64)::Float64 = 0.0
function _widest(readouts::Vector{Label}, sliders::Tuple, i::Int64)::Float64
    return max(_widest_text(first(sliders), readouts[i]), _widest(readouts, Base.tail(sliders), i + 1))
end
function _widest_text(s::Slider, l::Label)::Float64
    a, b, old = first(s.range), last(s.range), s.selected_index
    w = 0.0
    for v in (Float64(a), a + 0.5 * (b - a), Float64(b))
        set_close_to!(s, v)
        w = max(w, _label_autosize(l, NaN)[1])
    end
    s.selected_index = old
    return w
end
function _widest_text(s::IntervalSlider, l::Label)::Float64
    n, old = Int64(length(s.range)), s.selected_indices
    w = 0.0
    for i in ((Int64(1), Int64(1)), (Int64(1), n), (n, n))
        s.selected_indices = i
        w = max(w, _label_autosize(l, NaN)[1])
    end
    s.selected_indices = old
    return w
end

# ── Toggle ───────────────────────────────────────────────────────────────────
"""
    tg = Toggle(fig[1, 2]; active = true)
    tg.active

An on/off switch.
"""
mutable struct Toggle <: AbstractWidget
    attrs::ToggleAttrs
    widget::Widget
end
function Toggle(gp::GridPosition; kwargs...)
    attrs = _setattrs!(_widget_attrs(ToggleAttrs(), :Toggle, _parent_theme(gp)), values(kwargs))
    return _add_widget!(gp, Toggle(attrs, _empty_widget(gp, WIDGET_EXACT)))
end
function _refresh!(t::Toggle)
    a = t.attrs
    ms = a.markersize
    y, x = sincos(a.orientation)
    _place_widget!(t, (a.length - ms) * abs(x) + ms, (a.length - ms) * abs(y) + ms)
    # The knob rests at the start or the end of the frame; angles go up from the lower left.
    s = a.active ? -1.0 : 1.0
    near(v::Float64) = v > 0.0 ? (0.0, 0.5 * ms) : (1.0, -0.5 * ms)
    fx, kx = near(x), near(s * x)
    fy, ky = near(y), near(s * y)
    x0, y0 = (fx[1], 0.0, fx[2]), (0.0, 1.0 - fy[1], -fy[2])
    x1, y1 = (kx[1], 0.0, kx[2]), (0.0, 1.0 - ky[1], -ky[2])
    d = a.length - ms
    t.widget.shapes = WidgetShape[
        _shape_line(
            x0, y0, (x0[1], 0.0, x0[3] + d * x), (0.0, y0[2], y0[3] - d * y), 0.998 * ms,
            a.active ? a.framecolor_active : a.framecolor_inactive, true,
        ),
        _shape_circle(x1, y1, ms * (1.0 - a.rimfraction), a.buttoncolor),
    ]
    return nothing
end
function _press!(::Figure, t::Toggle, r::Rect2, x::Float64, y::Float64)::Bool
    _inside(r, x, y) || return false
    t.active = !t.active
    return true
end

# ── Button ───────────────────────────────────────────────────────────────────
"""
    b = Button(fig[1, 2]; label = "Run")
    b.clicks

A button that counts its clicks.
"""
mutable struct Button <: AbstractWidget
    attrs::ButtonAttrs
    fonts::ThemeFonts
    widget::Widget
end
function Button(gp::GridPosition; kwargs...)
    th = _parent_theme(gp)
    attrs = _setattrs!(_widget_attrs(ButtonAttrs(), :Button, th), values(kwargs))
    return _add_widget!(gp, Button(attrs, _theme_fonts(th), _empty_widget(gp, WIDGET_CLIPPED)))
end
function _refresh!(b::Button)
    a = b.attrs
    font = _resolve_font(b.fonts, a.font)
    w, h = _text_box(a.label, a.fontsize, font)
    l, r, bt, t = a.padding
    _place_widget!(b, w + l + r, h + bt + t)
    b.widget.shapes = WidgetShape[
        _shape_box(_NO_POS, _NO_POS, (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), a.cornerradius, a.buttoncolor, a.strokecolor, a.strokewidth),
        _shape_text((0.5, 0.0, 0.0), (0.0, 0.5, 0.0), a.label, a.fontsize, font, a.labelcolor, (0.5, 0.5)),
    ]
    return nothing
end
function _press!(::Figure, b::Button, r::Rect2, x::Float64, y::Float64)::Bool
    _inside(r, x, y) || return false
    b.clicks = b.clicks + 1
    return true
end

# ── Checkbox ─────────────────────────────────────────────────────────────────
"""
    c = Checkbox(fig[1, 2]; checked = true)
    c.checked
"""
mutable struct Checkbox <: AbstractWidget
    attrs::CheckboxAttrs
    widget::Widget
end
function Checkbox(gp::GridPosition; kwargs...)
    attrs = _setattrs!(_widget_attrs(CheckboxAttrs(), :Checkbox, _parent_theme(gp)), values(kwargs))
    return _add_widget!(gp, Checkbox(attrs, _empty_widget(gp, WIDGET_EXACT)))
end
function _refresh!(c::Checkbox)
    a = c.attrs
    _place_widget!(c, a.size, a.size)
    q = 0.5 * a.size
    c.widget.shapes = WidgetShape[
        _shape_box(
            (0.5, 0.0, -q), (0.0, 0.5, -q), (0.5, 0.0, q), (0.0, 0.5, q), a.roundness * q,
            a.checked ? a.checkboxcolor_checked : a.checkboxcolor_unchecked,
            a.checked ? a.checkboxstrokecolor_checked : a.checkboxstrokecolor_unchecked, a.checkboxstrokewidth,
        ),
    ]
    a.checked && push!(
        c.widget.shapes,
        _shape_marker((0.5, 0.0, 0.0), (0.0, 0.5, 0.0), a.size * a.checkmarksize, a.checkmarkcolor_checked, a.checkmark),
    )
    return nothing
end
function _press!(::Figure, c::Checkbox, r::Rect2, x::Float64, y::Float64)::Bool
    _inside(r, x, y) || return false
    c.checked = !c.checked
    return true
end

# ── Menu ─────────────────────────────────────────────────────────────────────
"""
    m = Menu(fig[1, 2]; options = ["viridis", "heat"], default = "heat")
    m.selection

A drop-down menu. Options can be values or `(label, value)` pairs; `default` is a label, an index
or `nothing`. `m.is_open = true` shows the list.
"""
mutable struct Menu{V} <: AbstractWidget
    attrs::MenuAttrs
    fonts::ThemeFonts
    labels::Vector{String}
    choices::Vector{V}
    widget::Widget
end
_option_label(o) = _text_string(o isa Symbol || o isa Number ? string(o) : o)
_option_label(o::Tuple{Any, Any}) = _option_label(o[1])
_option_value(o) = o
_option_value(o::Tuple{Any, Any}) = o[2]
function Menu(gp::GridPosition; options = ["no options"], default = 1, kwargs...)
    th = _parent_theme(gp)
    attrs = _setattrs!(_widget_attrs(MenuAttrs(), :Menu, th), values(kwargs))
    labels, choices = _menu_options(options)
    i = _default_option(labels, default)
    _setattrs!(attrs, (; i_selected = i))
    return _add_widget!(gp, Menu(attrs, _theme_fonts(th), labels, choices, _empty_widget(gp, WIDGET_EXACT)))
end
function _menu_options(options)
    labels = String[_option_label(o) for o in options]
    return labels, [_option_value(o) for o in options]
end
_default_option(labels::Vector{String}, ::Nothing)::Int64 = Int64(0)
_default_option(labels::Vector{String}, i::Integer)::Int64 =
    1 <= i <= length(labels) ? Int64(i) : throw(ArgumentError("Menu: there is no option with this index"))
function _default_option(labels::Vector{String}, s)::Int64
    name = _option_label(s)
    for i in eachindex(labels)
        labels[i] == name && return Int64(i)
    end
    error("Menu: the default is not among the options")
end
_widget_get(m::Menu, ::Val{:selection}) = m.i_selected == 0 ? nothing : m.choices[m.i_selected]
_widget_get(m::Menu, ::Val{:options}) = m.labels
function _widget_set!(m::Menu{V}, ::Val{:options}, options) where {V}
    old = m.i_selected == 0 ? "" : m.labels[m.i_selected]
    labels, choices = _menu_options(options)
    setfield!(m, :labels, labels)
    setfield!(m, :choices, convert(Vector{V}, choices))
    i = Int64(0)
    for k in eachindex(labels)
        labels[k] == old && (i = Int64(k))
    end
    _setattrs!(m.attrs, (; i_selected = i))
    return nothing
end

function _refresh!(m::Menu)
    a = m.attrs
    font = _resolve_font(m.fonts, attr_convert(Val{:Font}(), :regular))
    l, r, b, t = a.textpadding
    shown = a.i_selected == 0 ? a.prompt : m.labels[a.i_selected]
    w, h = _text_box(shown, a.fontsize, font)
    _place_widget!(m, w + l + r, h + b + t)
    mid = (0.0, 0.5, 0.0)
    c = a.textcolor
    searching = a.is_open && a.searchable
    m.widget.shapes = WidgetShape[
        _shape_box(_NO_POS, _NO_POS, (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), 0.0, a.selection_cell_color_inactive),
        searching ?
            _shape_text((0.0, 0.0, l), mid, a.search_placeholder, a.fontsize, font, (c[1], c[2], c[3], 0.4), (0.0, 0.5)) :
            _shape_text((0.0, 0.0, l), mid, shown, a.fontsize, font, c, (0.0, 0.5)),
        _shape_marker(
            (1.0, 0.0, -r), mid, a.dropdown_arrow_size, a.dropdown_arrow_color,
            attr_convert(Val{:Marker}(), a.is_open ? :utriangle : :dtriangle),
        ),
    ]
    m.widget.list = WidgetShape[]
    m.widget.listside = a.direction
    a.is_open || (m.widget.listscroll = 0.0)
    a.is_open || return nothing
    y = 0.0
    for i in eachindex(m.labels)
        _, th = _text_box(m.labels[i], a.fontsize, font)
        y2 = y + th + b + t
        selected = i == a.i_selected
        push!(
            m.widget.list,
            _shape_box(
                _NO_POS, (0.0, 0.0, y), (1.0, 0.0, 0.0), (0.0, 0.0, y2), 0.0,
                selected ? a.cell_color_active : iseven(i) ? a.cell_color_inactive_even : a.cell_color_inactive_odd,
            ),
            _shape_text(
                (0.0, 0.0, l), (0.0, 0.0, 0.5 * (y + y2)), m.labels[i], a.fontsize, font,
                selected ? a.textcolor_active : c, (0.0, 0.5),
            ),
        )
        y = y2
    end
    m.widget.listheight = y
    return nothing
end
function _press!(fig::Figure, m::Menu, r::Rect2, x::Float64, y::Float64)::Bool
    if !m.is_open
        _inside(r, x, y) || return false
        m.is_open = true
        return true
    end
    area = _list_area(m.widget, r, fig.height)
    if _inside(area, x, y)
        for i in eachindex(m.labels)
            box = m.widget.list[2 * i - 1]
            box.y1[3] <= y - area.y + m.widget.listscroll <= box.y2[3] && (_setattrs!(m.attrs, (; i_selected = i)); break)
        end
    end
    m.is_open = false # also when the pointer went down elsewhere
    return true
end

"""
    scroll!(fig, menu, pixels)

Move the list of an open menu that does not fit into the figure. Makie opens such a list at its
end, here it starts with the first entry.
"""
function scroll!(fig::Figure, m::Menu, pixels::Real)
    w = m.widget
    room = _list_area(w, _widget_rect(fig, w), fig.height).h
    w.listscroll = clamp(w.listscroll + Float64(pixels), 0.0, max(0.0, w.listheight - room))
    return nothing
end

# ── Textbox ──────────────────────────────────────────────────────────────────
"""
    t = Textbox(fig[1, 2]; placeholder = "Name", validator = s -> length(s) < 9)
    t.stored_string

A line of text. `set!(t, "text")` changes it; while `t.focused` is true, the frame shows whether
`displayed_string` passes the `validator` (a function, a number type or a regular expression).
"""
mutable struct Textbox{F} <: AbstractWidget
    attrs::TextboxAttrs
    fonts::ThemeFonts
    displayed_string::String
    stored_string::String
    has_stored::Bool
    validator::F
    widget::Widget
end
function Textbox(
    gp::GridPosition; stored_string = nothing, displayed_string = nothing, validator::F = _any_text, kwargs...,
) where {F}
    th = _parent_theme(gp)
    attrs = _setattrs!(_widget_attrs(TextboxAttrs(), :Textbox, th), values(kwargs))
    stored = stored_string === nothing ? "" : String(stored_string)
    shown = displayed_string === nothing ? stored : String(displayed_string)
    return _add_widget!(
        gp, Textbox(
            attrs, _theme_fonts(th), shown, stored, stored_string !== nothing, _as_validator(validator),
            _empty_widget(gp, WIDGET_ROUNDED),
        ),
    )
end
_any_text(::String)::Bool = true
struct _Parses{T} end
_as_validator(f::F) where {F <: Function} = f
_as_validator(::Type{T}) where {T} = _Parses{T}()
_as_validator(r::Regex) = r
_is_valid(f::F, s::String) where {F <: Function} = f(s)::Bool
_is_valid(::_Parses{T}, s::String) where {T} = tryparse(T, s) !== nothing
_is_valid(r::Regex, s::String) = (m = match(r, s); m !== nothing && m.match == s)

_widget_set!(t::Textbox, ::Val{:displayed_string}, v) = (setfield!(t, :displayed_string, String(v)); nothing)
_widget_set!(t::Textbox, ::Val{:stored_string}, v) = (
    setfield!(t, :stored_string, String(v)); setfield!(t, :displayed_string, String(v));
    setfield!(t, :has_stored, true); nothing
)
_widget_set!(t::Textbox, ::Val{:validator}, v) = (setfield!(t, :validator, _as_validator(v)); nothing)

"Put a text into a textbox, if its validator accepts it."
function set!(t::Textbox, s::AbstractString)
    _is_valid(t.validator, String(s)) || error("Textbox: this text is not valid here")
    t.stored_string = s
    return nothing
end

function _refresh!(b::Textbox)
    a = b.attrs
    font = _resolve_font(b.fonts, a.font)
    l, r, bt, t = a.textpadding
    s = b.displayed_string
    hint = isempty(s)
    text = hint ? a.placeholder : s
    w, h = _text_box(text, a.fontsize, font)
    _place_widget!(b, w + l + r, h + bt + t)
    bad = a.focused && !_is_valid(b.validator, s)
    c = !hint && (a.focused || (b.has_stored && s == b.stored_string)) ? a.textcolor : a.textcolor_placeholder
    b.widget.shapes = WidgetShape[
        _shape_box(
            _NO_POS, _NO_POS, (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), a.cornerradius,
            !a.focused ? a.boxcolor : bad ? a.boxcolor_focused_invalid : a.boxcolor_focused,
            !a.focused ? a.bordercolor : bad ? a.bordercolor_focused_invalid : a.bordercolor_focused, a.borderwidth,
        ),
        _shape_text((0.0, 0.0, l), (0.0, 0.0, t), text, a.fontsize, font, c, (0.0, 1.0)),
    ]
    return nothing
end
function _press!(::Figure, b::Textbox, r::Rect2, x::Float64, y::Float64)::Bool
    now = _inside(r, x, y)
    now == b.focused && return false
    now || !b.reset_on_defocus || setfield!(b, :displayed_string, b.stored_string)
    b.focused = now
    return true
end

export Slider, IntervalSlider, SliderGrid, Toggle, Button, Checkbox, Menu, Textbox
export set_close_to!, press!, scroll!, set!
