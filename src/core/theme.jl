# Theming — port of Makie v0.24.17 src/theming.jl + src/themes/theme_*.jl.
# License: MIT (see VENDORED.md).
#
# A `Theme` is a set of concrete attribute tables (globals plus one per block),
# palettes, fonts, and per-plot overrides. Tables remember which attributes were
# set explicitly, so nested merging behaves like Makie's `Attributes`.

const THEME_SIZE = (600.0, 450.0)                  # 4/3 aspect ratio
const THEME_BACKGROUNDCOLOR = (1.0, 1.0, 1.0, 1.0) # :white
const THEME_TEXTCOLOR = (0.0, 0.0, 0.0, 1.0)       # :black
const THEME_FONTSIZE = 14.0
const THEME_FONT_REGULAR = "TeX Gyre Heros Makie"
const THEME_FIGURE_PADDING = 16.0
const THEME_ROWGAP = 18.0
const THEME_COLGAP = 18.0
const THEME_MARKERSIZE = 9.0
const THEME_LINEWIDTH = 1.5
const THEME_LINECAP = Int64(0)   # :butt
const THEME_JOINSTYLE = Int64(0) # :miter
const THEME_MITER_LIMIT_ANGLE = pi / 3
const THEME_PATCHCOLOR = (0.4, 0.4, 0.4, 1.0)
const THEME_COLORMAP = :viridis

const FONT_FAMILY_SANS = Int64(0)
const FONT_FAMILY_DEJAVU = Int64(1)
const FONT_FAMILY_MONO = Int64(2)
const FONT_FAMILY_SERIF = Int64(3)

const DEFAULT_GRID_COLOR = (0.0, 0.0, 0.0, 0.11999999731779099)
const DEFAULT_MINORGRID_COLOR = (0.0, 0.0, 0.0, 0.05000000074505806)

function _font_family_code(f)::Int64
    f isa Int64 && return f
    f isa Integer && return Int64(f)
    if f === :serif || f === :latex || f === :tex || f === :cmu
        return FONT_FAMILY_SERIF
    elseif f === :mono || f === :monospace
        return FONT_FAMILY_MONO
    elseif f === :dejavu
        return FONT_FAMILY_DEJAVU
    elseif f isa AbstractString
        lf = lowercase(String(f))
        (
            occursin("serif", lf) ||
                occursin("computer modern", lf) ||
                occursin("cmun", lf) ||
                occursin("times", lf) ||
                occursin("latex", lf)
        ) && return FONT_FAMILY_SERIF
        (
            occursin("mono", lf) || occursin("courier", lf) || occursin("code", lf)
        ) && return FONT_FAMILY_MONO
        occursin("dejavu sans", lf) && return FONT_FAMILY_DEJAVU
    end
    return FONT_FAMILY_SANS
end


# ── Palettes & cycling ───────────────────────────────────────────────────────
"Makie `palette` theme section: the values plot attributes cycle through."
mutable struct Palette
    color::Vector{RGBA4}
    patchcolor::Vector{RGBA4}
    marker::Vector{MarkerSpec}
    linestyle::Vector{DashSpec}
    custom::Bool # set explicitly by the user (wins in merges)
end

"Makie blends patch colors 80% over the background so stacked patches stay readable."
function _patch_palette(colors::Vector{RGBA4}, bg::RGBA4)::Vector{RGBA4}
    out = Vector{RGBA4}(undef, length(colors))
    for i in eachindex(colors)
        c = colors[i]
        out[i] = (
            0.2 * bg[1] + 0.8 * c[1],
            0.2 * bg[2] + 0.8 * c[2],
            0.2 * bg[3] + 0.8 * c[3],
            0.2 * bg[4] + 0.8 * c[4],
        )
    end
    return out
end

function _default_palette(bg::RGBA4 = (1.0, 1.0, 1.0, 1.0))::Palette
    colors = wong_colors()
    markers = MarkerSpec[
        MarkerSpec(MARKER_CIRCLE, ""),
        MarkerSpec(MARKER_UTRIANGLE, ""),
        MarkerSpec(MARKER_CROSS, ""),
        MarkerSpec(MARKER_RECT, ""),
        MarkerSpec(MARKER_DIAMOND, ""),
        MarkerSpec(MARKER_DTRIANGLE, ""),
        MarkerSpec(MARKER_PENTAGON, ""),
        MarkerSpec(MARKER_XCROSS, ""),
    ]
    dashes = DashSpec[
        DashSpec(LINESTYLE_SOLID, Float64[]),
        DashSpec(LINESTYLE_DASH, Float64[]),
        DashSpec(LINESTYLE_DOT, Float64[]),
        DashSpec(LINESTYLE_DASHDOT, Float64[]),
        DashSpec(LINESTYLE_DASHDOTDOT, Float64[]),
    ]
    return Palette(colors, _patch_palette(colors, bg), markers, dashes, false)
end
Base.copy(p::Palette) =
    Palette(copy(p.color), copy(p.patchcolor), copy(p.marker), copy(p.linestyle), p.custom)

function _set_palette!(p::Palette, nt::NamedTuple)
    p.custom = true
    if haskey(nt, :color)
        p.color = RGBA4[_color(c) for c in nt.color]
        # Makie leaves `patchcolor` alone here: it is a separate palette key.
    end
    haskey(nt, :patchcolor) && (p.patchcolor = RGBA4[_color(c) for c in nt.patchcolor])
    haskey(nt, :marker) &&
        (p.marker = MarkerSpec[attr_convert(Val{:Marker}(), m) for m in nt.marker])
    haskey(nt, :linestyle) &&
        (p.linestyle = DashSpec[attr_convert(Val{:Dash}(), l) for l in nt.linestyle])
    return p
end

# ── Per-plot theme sections: Theme(Lines = (linewidth = 4,), ...) ────────────
"One `Plot.attribute = value` override, stored as a tagged value."
struct PlotOverride
    plot::Symbol
    attr::Symbol
    num::Float64
    color::RGBA4
    sym::Symbol
end
_plot_override(p::Symbol, a::Symbol, v::Real) =
    PlotOverride(p, a, Float64(v), (0.0, 0.0, 0.0, 0.0), :num)
function _plot_override(p::Symbol, a::Symbol, v::Symbol)
    a === :cycle && return _plot_override(p, a, _as_cycle(v))
    # Color-valued attributes are resolved now; options (marker, linestyle) stay symbols.
    _is_color_attr(a) && return PlotOverride(p, a, NaN, _color(v), :color)
    return PlotOverride(p, a, NaN, (0.0, 0.0, 0.0, 0.0), v)
end
_plot_override(p::Symbol, a::Symbol, v::Cycle) = _plot_override(p, a, v.code)
_plot_override(p::Symbol, a::Symbol, ::Nothing) = _plot_override(p, a, 0)
_plot_override(p::Symbol, a::Symbol, v) =
    a === :cycle ? _plot_override(p, a, _as_cycle(v)) :
    PlotOverride(p, a, NaN, _color(v), :color)
const _COLOR_ATTRS = (
    :color, :strokecolor, :whiskercolor, :mediancolor, :outliercolor, :outlierstrokecolor,
    :markercolor, :trunkcolor, :stemcolor, :shaftcolor, :tipcolor, :tailcolor, :midlinecolor,
    :labelcolor, :label_color, :textcolor, :direction_color, :final_color, :framecolor,
    :color_over_bar, :color_over_background, :text_color, :background_color, :outline_color,
)
_is_color_attr(a::Symbol) = _in_symbols(a, _COLOR_ATTRS)
_in_symbols(a::Symbol, ::Tuple{}) = false
_in_symbols(a::Symbol, t::Tuple) = a === first(t) || _in_symbols(a, Base.tail(t))

# ── Theme ────────────────────────────────────────────────────────────────────
"""
    Theme([base]; kwargs...)

A Makie-style theme. Top-level keywords set globals (`fontsize`, `textcolor`,
`linewidth`, ...); capitalized keywords are nested sections for blocks
(`Axis = (...)`, `Legend = (...)`) or plots (`Lines = (linewidth = 4,)`).

    set_theme!(theme_dark(); fontsize = 18, Axis = (xgridvisible = false,))
"""
mutable struct Theme
    globals::ThemeGlobals
    regular::FontSpec
    bold::FontSpec
    italic::FontSpec
    bold_italic::FontSpec
    fonts_set::Bool
    palette::Palette
    axis::AxisAttrs
    axis3::Axis3Attrs
    polar::PolarAxisAttrs
    legend::LegendAttrs
    colorbar::ColorbarAttrs
    label::LabelAttrs
    box::BoxAttrs
    plots::Vector{PlotOverride}
end

function default_theme()::Theme
    sans = FONT_FAMILY_SANS
    return Theme(
        ThemeGlobals(),
        FontSpec(sans, Int64(400), Int64(0)),
        FontSpec(sans, Int64(700), Int64(0)),
        FontSpec(sans, Int64(400), Int64(1)),
        FontSpec(sans, Int64(700), Int64(1)),
        false,
        _default_palette(),
        AxisAttrs(),
        Axis3Attrs(),
        PolarAxisAttrs(),
        LegendAttrs(),
        ColorbarAttrs(),
        LabelAttrs(),
        BoxAttrs(),
        PlotOverride[],
    )
end

Base.copy(t::Theme) = Theme(
    copy(getfield(t, :globals)),
    getfield(t, :regular),
    getfield(t, :bold),
    getfield(t, :italic),
    getfield(t, :bold_italic),
    getfield(t, :fonts_set),
    copy(getfield(t, :palette)),
    copy(getfield(t, :axis)),
    copy(getfield(t, :axis3)),
    copy(getfield(t, :polar)),
    copy(getfield(t, :legend)),
    copy(getfield(t, :colorbar)),
    copy(getfield(t, :label)),
    copy(getfield(t, :box)),
    copy(getfield(t, :plots)),
)

# Sections Makie themes may carry that have no meaning for a Canvas2D backend.
const _IGNORED_SECTIONS = (:CairoMakie, :GLMakie, :WGLMakie, :RPRMakie, :SSAO)

"Font family of a theme, as used by text without an explicit font."
_theme_family(t::Theme)::Int64 = getfield(t, :regular).family

function _set_fonts!(t::Theme, nt::NamedTuple)
    setfield!(t, :fonts_set, true)
    haskey(nt, :regular) && setfield!(t, :regular, _font_slot(nt.regular, 400, 0))
    haskey(nt, :bold) && setfield!(t, :bold, _font_slot(nt.bold, 700, 0))
    haskey(nt, :italic) && setfield!(t, :italic, _font_slot(nt.italic, 400, 1))
    haskey(nt, :bold_italic) && setfield!(t, :bold_italic, _font_slot(nt.bold_italic, 700, 1))
    haskey(nt, :bolditalic) && setfield!(t, :bold_italic, _font_slot(nt.bolditalic, 700, 1))
    return t
end
"A bare family code/name styles all four slots with that family."
function _set_fonts!(t::Theme, family)
    f = _font_family_code(family)
    setfield!(t, :fonts_set, true)
    setfield!(t, :regular, FontSpec(f, Int64(400), Int64(0)))
    setfield!(t, :bold, FontSpec(f, Int64(700), Int64(0)))
    setfield!(t, :italic, FontSpec(f, Int64(400), Int64(1)))
    setfield!(t, :bold_italic, FontSpec(f, Int64(700), Int64(1)))
    return t
end
_font_slot(name, weight, italic) =
    FontSpec(_font_family_code(name), Int64(weight), Int64(italic))

"Resolve `:regular`-style selections against the theme's font slots."
function _resolve_font(t::Theme, f::FontSpec)::FontSpec
    f.family >= 0 && return f
    if f.weight >= 600
        return f.italic == 1 ? getfield(t, :bold_italic) : getfield(t, :bold)
    end
    return f.italic == 1 ? getfield(t, :italic) : getfield(t, :regular)
end

# One keyword of `Theme(...)`. `Val` keeps dispatch static for wasm.
_theme_key!(t::Theme, ::Val{:Axis}, v) = (_setattrs!(getfield(t, :axis), _nt(v)); t)
_theme_key!(t::Theme, ::Val{:Axis3}, v) = (_setattrs!(getfield(t, :axis3), _nt(v)); t)
_theme_key!(t::Theme, ::Val{:PolarAxis}, v) = (_setattrs!(getfield(t, :polar), _nt(v)); t)
_theme_key!(t::Theme, ::Val{:Legend}, v) = (_setattrs!(getfield(t, :legend), _nt(v)); t)
_theme_key!(t::Theme, ::Val{:Colorbar}, v) =
    (_setattrs!(getfield(t, :colorbar), _expand_spinecolor(_nt(v))); t)
_theme_key!(t::Theme, ::Val{:Label}, v) = (_setattrs!(getfield(t, :label), _nt(v)); t)
_theme_key!(t::Theme, ::Val{:Box}, v) = (_setattrs!(getfield(t, :box), _nt(v)); t)
_theme_key!(t::Theme, ::Val{:palette}, v) = (_set_palette!(getfield(t, :palette), _nt(v)); t)
_theme_key!(t::Theme, ::Val{:fonts}, v) = _set_fonts!(t, v)
_theme_key!(t::Theme, ::Val{:resolution}, v) = _theme_key!(t, Val{:size}(), v)
function _theme_key!(t::Theme, ::Val{K}, v) where {K}
    if _has_attr(ThemeGlobals, K)
        _setattrs!(getfield(t, :globals), NamedTuple{(K,)}((v,)))
    elseif K in _IGNORED_SECTIONS
        nothing
    elseif v isa NamedTuple
        _set_plot_section!(t, Val{K}(), v)
    else
        throw(InvalidAttributeError(string("unknown theme key `", K, "`")))
    end
    return t
end
_nt(v::NamedTuple) = v

"Makie themes write `Colorbar = (spinecolor = c,)`; the block has four spine colors."
_expand_spinecolor(nt::NamedTuple) =
    haskey(nt, :spinecolor) ?
    merge(
        (;
            topspinecolor = nt.spinecolor, bottomspinecolor = nt.spinecolor,
            leftspinecolor = nt.spinecolor, rightspinecolor = nt.spinecolor,
        ),
        Base.structdiff(nt, NamedTuple{(:spinecolor,)}),
    ) : nt

@generated function _set_plot_section!(t::Theme, ::Val{P}, nt::NamedTuple{N}) where {P, N}
    body = Expr(:block)
    for a in N
        push!(
            body.args,
            :(_push_override!(
                getfield(t, :plots),
                _plot_override($(QuoteNode(P)), $(QuoteNode(a)), getfield(nt, $(QuoteNode(a)))),
            )),
        )
    end
    push!(body.args, :(return t))
    return body
end

function _push_override!(plots::Vector{PlotOverride}, o::PlotOverride)
    for i in eachindex(plots)
        if plots[i].plot === o.plot && plots[i].attr === o.attr
            plots[i] = o
            return plots
        end
    end
    push!(plots, o)
    return plots
end

@generated function _apply_theme_kwargs!(t::Theme, nt::NamedTuple{N}) where {N}
    # Backgrounds first: the default patch palette is blended against it.
    order = sort(collect(N); by = k -> k === :backgroundcolor ? 0 : 1)
    body = Expr(:block)
    for k in order
        push!(body.args, :(_theme_key!(t, Val{$(QuoteNode(k))}(), getfield(nt, $(QuoteNode(k))))))
    end
    push!(body.args, :(return t))
    return body
end

Theme(base::Theme; kwargs...) = _apply_theme_kwargs!(copy(base), values(kwargs))
Theme(; kwargs...) = _apply_theme_kwargs!(default_theme(), values(kwargs))

"Everything set in `b` overrides `a`, recursively through nested sections."
function _overlay_theme!(a::Theme, b::Theme)::Theme
    _overlay_attrs!(getfield(a, :globals), getfield(b, :globals))
    if getfield(b, :fonts_set)
        setfield!(a, :fonts_set, true)
        setfield!(a, :regular, getfield(b, :regular))
        setfield!(a, :bold, getfield(b, :bold))
        setfield!(a, :italic, getfield(b, :italic))
        setfield!(a, :bold_italic, getfield(b, :bold_italic))
    end
    getfield(b, :palette).custom && setfield!(a, :palette, copy(getfield(b, :palette)))
    _overlay_attrs!(getfield(a, :axis), getfield(b, :axis))
    _overlay_attrs!(getfield(a, :axis3), getfield(b, :axis3))
    _overlay_attrs!(getfield(a, :polar), getfield(b, :polar))
    _overlay_attrs!(getfield(a, :legend), getfield(b, :legend))
    _overlay_attrs!(getfield(a, :colorbar), getfield(b, :colorbar))
    _overlay_attrs!(getfield(a, :label), getfield(b, :label))
    _overlay_attrs!(getfield(a, :box), getfield(b, :box))
    for o in getfield(b, :plots)
        _push_override!(getfield(a, :plots), o)
    end
    return a
end

"`merge(a, b)`: attributes set in `a` win, `b` fills the rest (Makie semantics)."
Base.merge(a::Theme, b::Theme)::Theme = _overlay_theme!(copy(b), a)

const _CURRENT_THEME = Ref{Theme}(default_theme())
current_theme()::Theme = _CURRENT_THEME[]

"Replace the global theme: `theme`, then keywords, over Makie's defaults."
function set_theme!(t::Theme = default_theme(); kwargs...)
    _CURRENT_THEME[] = _apply_theme_kwargs!(copy(t), values(kwargs))
    return _CURRENT_THEME[]
end

"Change only the given attributes of the current theme."
function update_theme!(t::Theme; kwargs...)
    next = _overlay_theme!(copy(_CURRENT_THEME[]), t)
    _CURRENT_THEME[] = _apply_theme_kwargs!(next, values(kwargs))
    return nothing
end
function update_theme!(; kwargs...)
    _CURRENT_THEME[] = _apply_theme_kwargs!(copy(_CURRENT_THEME[]), values(kwargs))
    return nothing
end

"Run `f()` with `theme` active, restoring the previous theme even if `f` throws."
function with_theme(f::Function, t::Theme = default_theme(); kwargs...)
    old = _CURRENT_THEME[]
    set_theme!(t; kwargs...)
    try
        return f()
    finally
        _CURRENT_THEME[] = old
    end
end

# ── Resolved block tables ────────────────────────────────────────────────────
_axis_attrs(t::Theme) = _resolve_attrs!(copy(getfield(t, :axis)), getfield(t, :globals))
_axis3_attrs(t::Theme) = _resolve_attrs!(copy(getfield(t, :axis3)), getfield(t, :globals))
_polar_attrs(t::Theme) = _take_from_axis!(
    _resolve_attrs!(copy(getfield(t, :polar)), getfield(t, :globals)), getfield(t, :axis),
)
_legend_attrs(t::Theme) = _resolve_attrs!(copy(getfield(t, :legend)), getfield(t, :globals))
_colorbar_attrs(t::Theme) = _resolve_attrs!(copy(getfield(t, :colorbar)), getfield(t, :globals))
_label_attrs(t::Theme) = _resolve_attrs!(copy(getfield(t, :label)), getfield(t, :globals))
_box_attrs(t::Theme) = _resolve_attrs!(copy(getfield(t, :box)), getfield(t, :globals))

# Flat read access: `theme.fontsize`, plus the pre-0.4 names (`theme.xgridvisible`,
# `theme.legend_padding`, ...), which are views of the nested sections.
@inline Base.getproperty(t::Theme, s::Symbol) = _theme_get(t, Val{s}())
_theme_get(t::Theme, ::Val{:font_family}) = _theme_family(t)
_theme_get(t::Theme, ::Val{:palette}) = getfield(t, :palette)
_theme_get(t::Theme, ::Val{:Axis}) = _axis_attrs(t)
_theme_get(t::Theme, ::Val{:Axis3}) = _axis3_attrs(t)
_theme_get(t::Theme, ::Val{:PolarAxis}) = _polar_attrs(t)
_theme_get(t::Theme, ::Val{:Legend}) = _legend_attrs(t)
_theme_get(t::Theme, ::Val{:Colorbar}) = _colorbar_attrs(t)
_theme_get(t::Theme, ::Val{:Label}) = _label_attrs(t)
_theme_get(t::Theme, ::Val{:Box}) = _box_attrs(t)
_theme_get(t::Theme, ::Val{:figure_padding}) = getfield(t, :globals).figure_padding[1]
_theme_get(t::Theme, ::Val{:axis_backgroundcolor}) = getfield(t, :axis).backgroundcolor
_theme_get(t::Theme, ::Val{:spinecolor}) = getfield(t, :axis).bottomspinecolor
_theme_get(t::Theme, ::Val{:legend_framevisible}) = getfield(t, :legend).framevisible
_theme_get(t::Theme, ::Val{:legend_framecolor}) = getfield(t, :legend).framecolor
_theme_get(t::Theme, ::Val{:legend_backgroundcolor}) = getfield(t, :legend).backgroundcolor
_theme_get(t::Theme, ::Val{:legend_padding}) = getfield(t, :legend).padding[1]
_theme_get(t::Theme, ::Val{:colorbar_ticksvisible}) = getfield(t, :colorbar).ticksvisible
_theme_get(t::Theme, ::Val{:colorbar_tickcolor}) = getfield(t, :colorbar).tickcolor
_theme_get(t::Theme, ::Val{:colorbar_ticklabelcolor}) = _colorbar_attrs(t).ticklabelcolor
_theme_get(t::Theme, ::Val{:colorbar_spinewidth}) = getfield(t, :colorbar).spinewidth
_theme_get(t::Theme, ::Val{:colorbar_spinecolor}) = getfield(t, :colorbar).bottomspinecolor
_theme_get(t::Theme, ::Val{:colorbar_ticklabelpad}) = getfield(t, :colorbar).ticklabelpad
function _theme_get(t::Theme, ::Val{S}) where {S}
    _has_attr(ThemeGlobals, S) && return getfield(getfield(t, :globals), S)
    _has_attr(AxisAttrs, S) && return getfield(_axis_attrs(t), S)
    throw(InvalidAttributeError(string("theme has no attribute `", S, "`")))
end

# ── Built-in themes (src/themes/theme_*.jl) ──────────────────────────────────
theme_minimal()::Theme = Theme(;
    Axis = (;
        backgroundcolor = :transparent, xgridvisible = false, ygridvisible = false,
        xminorgridvisible = false, yminorgridvisible = false, leftspinevisible = true,
        rightspinevisible = false, bottomspinevisible = true, topspinevisible = false,
        xminorticksvisible = false, yminorticksvisible = false, xticksvisible = false,
        yticksvisible = false, xlabelpadding = 3, ylabelpadding = 3,
    ),
    Legend = (; framevisible = false, padding = (0, 0, 0, 0)),
    Axis3 = (;
        xgridvisible = false, ygridvisible = false, zgridvisible = false,
        xspinesvisible = true, yspinesvisible = true, zspinesvisible = true,
        yzpanelvisible = false, xzpanelvisible = false, xypanelvisible = false,
        xticksvisible = false, yticksvisible = false, zticksvisible = false,
        xticklabelpad = 3, yticklabelpad = 3, zticklabelpad = 6,
        xspinecolor_2 = :transparent, xspinecolor_3 = :transparent,
        xspinecolor_4 = :transparent, yspinecolor_2 = :transparent,
        yspinecolor_3 = :transparent, yspinecolor_4 = :transparent,
        zspinecolor_2 = :transparent, zspinecolor_3 = :transparent,
        zspinecolor_4 = :transparent,
    ),
    Colorbar = (; ticksvisible = false, spinewidth = 0, ticklabelpad = 5),
)

# Shared by theme_dark and theme_light, which differ only in these colors.
_spineless_axis(grid) = (;
    backgroundcolor = :transparent, xgridcolor = grid, ygridcolor = grid,
    leftspinevisible = false, rightspinevisible = false, bottomspinevisible = false,
    topspinevisible = false, xminorticksvisible = false, yminorticksvisible = false,
    xticksvisible = false, yticksvisible = false, xlabelpadding = 3, ylabelpadding = 3,
)
_spineless_axis3(grid) = (;
    xgridcolor = grid, ygridcolor = grid, zgridcolor = grid, xspinesvisible = false,
    yspinesvisible = false, zspinesvisible = false, xticksvisible = false,
    yticksvisible = false, zticksvisible = false,
)

function theme_dark()::Theme
    grid = (1.0, 1.0, 1.0, 0.09)
    t = Theme(;
        backgroundcolor = :gray10, textcolor = :gray45, linecolor = :gray60,
        Axis = _spineless_axis(grid), Axis3 = _spineless_axis3(grid),
        Legend = (; framevisible = false, padding = (0, 0, 0, 0)),
        Colorbar = (; ticksvisible = false, spinewidth = 0, ticklabelpad = 5),
    )
    return _blend_palette!(t)
end

theme_light()::Theme = Theme(;
    textcolor = :gray50,
    Axis = _spineless_axis((0.0, 0.0, 0.0, 0.07)),
    Axis3 = _spineless_axis3((0.0, 0.0, 0.0, 0.07)),
    Legend = (; framevisible = false, padding = (0, 0, 0, 0)),
    Colorbar = (; ticksvisible = false, spinewidth = 0, ticklabelpad = 5),
)

function theme_black()::Theme
    grid = (1.0, 1.0, 1.0, 0.16)
    t = Theme(;
        backgroundcolor = :black, textcolor = :white, linecolor = :white,
        Axis = (;
            backgroundcolor = :transparent, bottomspinecolor = :white,
            topspinecolor = :white, leftspinecolor = :white, rightspinecolor = :white,
            xgridcolor = grid, ygridcolor = grid, xtickcolor = :white, ytickcolor = :white,
        ),
        Legend = (; framecolor = :white, backgroundcolor = :black),
        Axis3 = (;
            xgridcolor = grid, ygridcolor = grid, zgridcolor = grid,
            xspinecolor_1 = :white, yspinecolor_1 = :white, zspinecolor_1 = :white,
            xspinecolor_2 = :white, yspinecolor_2 = :white, zspinecolor_2 = :white,
            xspinecolor_3 = :white, yspinecolor_3 = :white, zspinecolor_3 = :white,
            xspinecolor_4 = :white, yspinecolor_4 = :white, zspinecolor_4 = :white,
            xticklabelpad = 3, yticklabelpad = 3, zticklabelpad = 6,
            xtickcolor = :white, ytickcolor = :white, ztickcolor = :white,
        ),
        Colorbar = (; tickcolor = :white, spinecolor = :white),
    )
    return _blend_palette!(t)
end

theme_ggplot2()::Theme = Theme(;
    Axis = (;
        backgroundcolor = :gray92, xgridcolor = :white, ygridcolor = :white,
        xminorgridcolor = (1.0, 1.0, 1.0, 0.5), yminorgridcolor = (1.0, 1.0, 1.0, 0.5),
        xminorgridvisible = true, yminorgridvisible = true, xgridwidth = 1.5,
        ygridwidth = 1.5, leftspinevisible = false, rightspinevisible = false,
        bottomspinevisible = false, topspinevisible = false, xminorticksvisible = false,
        yminorticksvisible = false, spinewidth = 0, xticklabelcolor = :gray31,
        yticklabelcolor = :gray31, xtickcolor = :gray21, ytickcolor = :gray21,
        xticksize = 4, yticksize = 4, xtickwidth = 1.5, ytickwidth = 1.5,
        xlabelpadding = 3, ylabelpadding = 3,
    ),
    Axis3 = (;
        xzpanelcolor = :gray92, yzpanelcolor = :gray92, xypanelcolor = :gray92,
        xgridcolor = :white, ygridcolor = :white, zgridcolor = :white,
        xspinesvisible = false, yspinesvisible = false, zspinesvisible = false,
        xticklabelcolor = :gray31, yticklabelcolor = :gray31, zticklabelcolor = :gray31,
    ),
    Colorbar = (;
        ticksvisible = true, spinewidth = 0, ticklabelpad = 5, tickcolor = :white,
        tickalign = 1, ticklabelcolor = :gray31,
    ),
    Legend = (; framevisible = false, patchcolor = :gray92, padding = (0, 0, 0, 0)),
)

theme_latexfonts()::Theme = Theme(; fonts = FONT_FAMILY_SERIF)

"Dark themes regenerate the palette against their own background."
function _blend_palette!(t::Theme)::Theme
    p = _default_palette(getfield(t, :globals).backgroundcolor)
    p.custom = true
    setfield!(t, :palette, p)
    return t
end
