# Colorbar, Label, Box and Legend — state plus an attribute table with Makie's names and
# defaults (see block_attributes.jl). Drawing lives in block_render.jl.

"""
    Colorbar(fig[row, col], plot; label = "", ...)
    Colorbar(fig[row, col]; limits = (0, 1), colormap = :viridis, ...)

Every attribute of Makie's `Colorbar` is accepted and can be set later as a
property (`cb.label = "Speed"`).
"""
mutable struct Colorbar
    row::Int64
    col::Int64
    row2::Int64
    col2::Int64
    attrs::ColorbarAttrs
    fonts::ThemeFonts
    lo::Float64
    hi::Float64
    colormap::ColormapSpec
    lowclip::RGBA4
    highclip::RGBA4
    has_lowclip::Bool
    has_highclip::Bool
    bands::ColorBands # drawn instead of the colormap when there are any
end

"""
    Label(fig[row, col], text; fontsize = 14, font = :regular, ...)

A line or block of text in the layout, for example a figure title in `fig[0, :]`.
"""
mutable struct Label
    row::Int64
    col::Int64
    row2::Int64
    col2::Int64
    attrs::LabelAttrs
    fonts::ThemeFonts
end

"""
    Box(fig[row, col]; color = (0.9, 0.9, 0.9), cornerradius = 0, ...)

A rectangle in the layout, usually a background behind other blocks.
"""
mutable struct Box
    row::Int64
    col::Int64
    row2::Int64
    col2::Int64
    attrs::BoxAttrs
end

# Sliders, buttons and the like are lists of simple shapes, placed relative to their
# rectangle, so that a page only carries the code of the ones it uses.
const SHAPE_BOX = Int64(1)
const SHAPE_CIRCLE = Int64(2)
const SHAPE_LINE = Int64(3)
const SHAPE_TEXT = Int64(4)
const SHAPE_MARKER = Int64(5)

const WidgetPos = NTuple{3, Float64} # a * width + b * height + c pixels
"""
One shape of a widget. Positions are measured from the top left corner of the widget. Boxes and
lines use both points, the other shapes only the first one. `size` is the corner radius of a
box, the width of a line, or the size of a circle, marker or text.
"""
struct WidgetShape
    kind::Int64
    x1::WidgetPos
    y1::WidgetPos
    x2::WidgetPos
    y2::WidgetPos
    size::Float64
    color::RGBA4
    strokecolor::RGBA4
    strokewidth::Float64
    text::String
    font::FontSpec
    align::NTuple{2, Float64}
    marker::MarkerSpec
end
const WIDGET_EXACT = Int64(0) # drawn where the layout puts it
const WIDGET_CLIPPED = Int64(1) # on whole pixels, nothing sticks out
const WIDGET_ROUNDED = Int64(2) # resized to whole pixels, only text is cut off

"Placement and look of a slider, button, menu, ... as the layout and the renderer see it."
mutable struct Widget
    row::Int64
    col::Int64
    row2::Int64
    col2::Int64
    place::BlockPlace
    pixels::Int64 # WIDGET_*
    shapes::Vector{WidgetShape}
    list::Vector{WidgetShape} # open menu, drawn above everything else
    listheight::Float64
    listscroll::Float64 # pixels hidden above the first visible entry
    listside::Int64 # -1 = where there is room, 0 = below, 1 = above
    owner::Any # the slider, menu, ... itself, for `contents`
end

struct LegendEntry
    label::String
    elements::Vector{LegendElem}
end

struct LegendGroup
    title::String
    has_title::Bool
    entries::Vector{LegendEntry}
end

mutable struct Legend
    row::Int64
    col::Int64
    row2::Int64
    col2::Int64
    attrs::LegendAttrs
    fonts::ThemeFonts
    groups::Vector{LegendGroup}
    live::Bool # axis legend: entries follow the plots of the axis
    merge::Bool
    unique::Bool
end

# Own state first, then the attribute table, as for `Axis`.
for T in (:Colorbar, :Label, :Box, :Legend)
    @eval begin
        @inline function Base.getproperty(b::$T, s::Symbol)
            hasfield($T, s) && return getfield(b, s)
            return getproperty(getfield(b, :attrs), s)
        end
        @inline function Base.setproperty!(b::$T, s::Symbol, v)
            if hasfield($T, s)
                return setfield!(b, s, convert(fieldtype($T, s), v))
            end
            return _set_block_property!(b, Val{s}(), v)
        end
        function _set_block_property!(b::$T, ::Val{S}, v) where {S}
            _setattrs!(getfield(b, :attrs), NamedTuple{(S,)}((v,)))
            return v
        end
    end
end
function _set_block_property!(cb::Colorbar, ::Union{Val{:limits}, Val{:colorrange}}, v)
    setfield!(cb, :lo, Float64(v[1]))
    setfield!(cb, :hi, Float64(v[2]))
    return v
end
@inline function _set_clip!(cb::Colorbar, lowclip, highclip)
    if !(lowclip isa Union{Nothing, Automatic})
        setfield!(cb, :lowclip, _color(lowclip))
        setfield!(cb, :has_lowclip, true)
    end
    if !(highclip isa Union{Nothing, Automatic})
        setfield!(cb, :highclip, _color(highclip))
        setfield!(cb, :has_highclip, true)
    end
    return nothing
end
