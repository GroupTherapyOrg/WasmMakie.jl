# VENDORED from Makie v0.24.11 — src/theming.jl + src/themes/theme_*.jl.
# License: MIT (see VENDORED.md).
#
# Concrete closed-world `Theme` struct (no Dict{Symbol,Any}) so themed figures
# remain 100% trim-verifiable and WasmTarget-compilable while providing drop-in
# `Theme`, `set_theme!`, `with_theme`, `theme_minimal`, `theme_dark`,
# `theme_black`, `theme_light`, `theme_ggplot2`, and `theme_latexfonts` parity.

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

"""
    Theme(; kwargs...)

Concrete typed theme carrying Figure, Axis, Legend, and Colorbar defaults
(Makie `Theme` parity, WasmGC trim-verifiable).
"""
struct Theme
    size::NTuple{2, Float64}
    backgroundcolor::NTuple{4, Float64}
    textcolor::NTuple{4, Float64}
    linecolor::NTuple{4, Float64}
    fontsize::Float64
    font_family::Int64
    figure_padding::Float64
    rowgap::Float64
    colgap::Float64
    linewidth::Float64
    markersize::Float64
    colormap::ColormapSpec
    # Axis defaults
    axis_backgroundcolor::NTuple{4, Float64}
    xgridcolor::NTuple{4, Float64}
    ygridcolor::NTuple{4, Float64}
    xminorgridcolor::NTuple{4, Float64}
    yminorgridcolor::NTuple{4, Float64}
    xgridwidth::Float64
    ygridwidth::Float64
    xgridvisible::Bool
    ygridvisible::Bool
    xminorgridvisible::Bool
    yminorgridvisible::Bool
    leftspinevisible::Bool
    rightspinevisible::Bool
    topspinevisible::Bool
    bottomspinevisible::Bool
    spinecolor::NTuple{4, Float64}
    spinewidth::Float64
    xticksvisible::Bool
    yticksvisible::Bool
    xminorticksvisible::Bool
    yminorticksvisible::Bool
    xtickcolor::NTuple{4, Float64}
    ytickcolor::NTuple{4, Float64}
    xticklabelcolor::NTuple{4, Float64}
    yticklabelcolor::NTuple{4, Float64}
    xticksize::Float64
    yticksize::Float64
    xtickwidth::Float64
    ytickwidth::Float64
    # Legend defaults
    legend_framevisible::Bool
    legend_framecolor::NTuple{4, Float64}
    legend_backgroundcolor::NTuple{4, Float64}
    legend_padding::Float64
    # Colorbar defaults
    colorbar_ticksvisible::Bool
    colorbar_tickcolor::NTuple{4, Float64}
    colorbar_ticklabelcolor::NTuple{4, Float64}
    colorbar_spinewidth::Float64
    colorbar_spinecolor::NTuple{4, Float64}
    colorbar_ticklabelpad::Float64
end

function default_theme()::Theme
    return Theme(
        THEME_SIZE,
        THEME_BACKGROUNDCOLOR,
        THEME_TEXTCOLOR,
        THEME_TEXTCOLOR,
        THEME_FONTSIZE,
        FONT_FAMILY_SANS,
        THEME_FIGURE_PADDING,
        THEME_ROWGAP,
        THEME_COLGAP,
        THEME_LINEWIDTH,
        THEME_MARKERSIZE,
        ColormapSpec(CMAP_VIRIDIS, false, 1.0),
        (1.0, 1.0, 1.0, 1.0),
        DEFAULT_GRID_COLOR,
        DEFAULT_GRID_COLOR,
        DEFAULT_MINORGRID_COLOR,
        DEFAULT_MINORGRID_COLOR,
        1.0,
        1.0,
        true,
        true,
        false,
        false,
        true,
        true,
        true,
        true,
        (0.0, 0.0, 0.0, 1.0),
        1.0,
        true,
        true,
        false,
        false,
        (0.0, 0.0, 0.0, 1.0),
        (0.0, 0.0, 0.0, 1.0),
        THEME_TEXTCOLOR,
        THEME_TEXTCOLOR,
        5.0,
        5.0,
        1.0,
        1.0,
        true,
        (0.0, 0.0, 0.0, 1.0),
        (1.0, 1.0, 1.0, 1.0),
        6.0,
        true,
        (0.0, 0.0, 0.0, 1.0),
        THEME_TEXTCOLOR,
        1.0,
        (0.0, 0.0, 0.0, 1.0),
        3.0,
    )
end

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

function Theme(
    base::Theme = default_theme();
    size::Tuple{Real, Real} = base.size,
    resolution::Union{Nothing, Tuple{Real, Real}} = nothing,
    backgroundcolor = base.backgroundcolor,
    textcolor = base.textcolor,
    linecolor = base.linecolor,
    fontsize::Real = base.fontsize,
    fonts = base.font_family,
    font = nothing,
    figure_padding::Real = base.figure_padding,
    rowgap::Real = base.rowgap,
    colgap::Real = base.colgap,
    linewidth::Real = base.linewidth,
    markersize::Real = base.markersize,
    colormap = base.colormap,
    axis_backgroundcolor = base.axis_backgroundcolor,
    xgridcolor = base.xgridcolor,
    ygridcolor = base.ygridcolor,
    xminorgridcolor = base.xminorgridcolor,
    yminorgridcolor = base.yminorgridcolor,
    xgridwidth::Real = base.xgridwidth,
    ygridwidth::Real = base.ygridwidth,
    xgridvisible::Bool = base.xgridvisible,
    ygridvisible::Bool = base.ygridvisible,
    xminorgridvisible::Bool = base.xminorgridvisible,
    yminorgridvisible::Bool = base.yminorgridvisible,
    leftspinevisible::Bool = base.leftspinevisible,
    rightspinevisible::Bool = base.rightspinevisible,
    topspinevisible::Bool = base.topspinevisible,
    bottomspinevisible::Bool = base.bottomspinevisible,
    spinecolor = base.spinecolor,
    spinewidth::Real = base.spinewidth,
    xticksvisible::Bool = base.xticksvisible,
    yticksvisible::Bool = base.yticksvisible,
    xminorticksvisible::Bool = base.xminorticksvisible,
    yminorticksvisible::Bool = base.yminorticksvisible,
    xtickcolor = base.xtickcolor,
    ytickcolor = base.ytickcolor,
    xticklabelcolor = nothing,
    yticklabelcolor = nothing,
    xticksize::Real = base.xticksize,
    yticksize::Real = base.yticksize,
    xtickwidth::Real = base.xtickwidth,
    ytickwidth::Real = base.ytickwidth,
    legend_framevisible::Bool = base.legend_framevisible,
    legend_framecolor = base.legend_framecolor,
    legend_backgroundcolor = base.legend_backgroundcolor,
    legend_padding::Real = base.legend_padding,
    colorbar_ticksvisible::Bool = base.colorbar_ticksvisible,
    colorbar_tickcolor = base.colorbar_tickcolor,
    colorbar_ticklabelcolor = nothing,
    colorbar_spinewidth::Real = base.colorbar_spinewidth,
    colorbar_spinecolor = base.colorbar_spinecolor,
    colorbar_ticklabelpad::Real = base.colorbar_ticklabelpad,
    Axis::NamedTuple = NamedTuple(),
    Legend::NamedTuple = NamedTuple(),
    Colorbar::NamedTuple = NamedTuple(),
)
    sz = resolution === nothing ?
        (Float64(size[1]), Float64(size[2])) :
        (Float64(resolution[1]), Float64(resolution[2]))
    tc = _color(textcolor)
    ff = font !== nothing ?
        _font_family_code(font) :
        (fonts isa NamedTuple && haskey(fonts, :regular)) ?
            _font_family_code(fonts.regular) :
            _font_family_code(fonts)

    ax_bg = haskey(Axis, :backgroundcolor) ?
        _color(Axis.backgroundcolor) :
        _color(axis_backgroundcolor)
    xgc = haskey(Axis, :xgridcolor) ? _color(Axis.xgridcolor) : _color(xgridcolor)
    ygc = haskey(Axis, :ygridcolor) ? _color(Axis.ygridcolor) : _color(ygridcolor)
    xmgc = haskey(Axis, :xminorgridcolor) ?
        _color(Axis.xminorgridcolor) :
        _color(xminorgridcolor)
    ymgc = haskey(Axis, :yminorgridcolor) ?
        _color(Axis.yminorgridcolor) :
        _color(yminorgridcolor)
    xgw = haskey(Axis, :xgridwidth) ? Float64(Axis.xgridwidth) : Float64(xgridwidth)
    ygw = haskey(Axis, :ygridwidth) ? Float64(Axis.ygridwidth) : Float64(ygridwidth)
    xgv = haskey(Axis, :xgridvisible) ? Bool(Axis.xgridvisible) : xgridvisible
    ygv = haskey(Axis, :ygridvisible) ? Bool(Axis.ygridvisible) : ygridvisible
    xmgv = haskey(Axis, :xminorgridvisible) ?
        Bool(Axis.xminorgridvisible) :
        xminorgridvisible
    ymgv = haskey(Axis, :yminorgridvisible) ?
        Bool(Axis.yminorgridvisible) :
        yminorgridvisible
    lsv = haskey(Axis, :leftspinevisible) ? Bool(Axis.leftspinevisible) : leftspinevisible
    rsv = haskey(Axis, :rightspinevisible) ?
        Bool(Axis.rightspinevisible) :
        rightspinevisible
    tsv = haskey(Axis, :topspinevisible) ? Bool(Axis.topspinevisible) : topspinevisible
    bsv = haskey(Axis, :bottomspinevisible) ?
        Bool(Axis.bottomspinevisible) :
        bottomspinevisible
    spc = haskey(Axis, :spinecolor) ?
        _color(Axis.spinecolor) :
        haskey(Axis, :bottomspinecolor) ? _color(Axis.bottomspinecolor) : _color(spinecolor)
    spw = haskey(Axis, :spinewidth) ? Float64(Axis.spinewidth) : Float64(spinewidth)
    xtv = haskey(Axis, :xticksvisible) ? Bool(Axis.xticksvisible) : xticksvisible
    ytv = haskey(Axis, :yticksvisible) ? Bool(Axis.yticksvisible) : yticksvisible
    xmtv = haskey(Axis, :xminorticksvisible) ?
        Bool(Axis.xminorticksvisible) :
        xminorticksvisible
    ymtv = haskey(Axis, :yminorticksvisible) ?
        Bool(Axis.yminorticksvisible) :
        yminorticksvisible
    xtc = haskey(Axis, :xtickcolor) ? _color(Axis.xtickcolor) : _color(xtickcolor)
    ytc = haskey(Axis, :ytickcolor) ? _color(Axis.ytickcolor) : _color(ytickcolor)
    xtlc = haskey(Axis, :xticklabelcolor) ?
        _color(Axis.xticklabelcolor) :
        xticklabelcolor !== nothing ? _color(xticklabelcolor) : tc
    ytlc = haskey(Axis, :yticklabelcolor) ?
        _color(Axis.yticklabelcolor) :
        yticklabelcolor !== nothing ? _color(yticklabelcolor) : tc
    xts = haskey(Axis, :xticksize) ? Float64(Axis.xticksize) : Float64(xticksize)
    yts = haskey(Axis, :yticksize) ? Float64(Axis.yticksize) : Float64(yticksize)
    xtw = haskey(Axis, :xtickwidth) ? Float64(Axis.xtickwidth) : Float64(xtickwidth)
    ytw = haskey(Axis, :ytickwidth) ? Float64(Axis.ytickwidth) : Float64(ytickwidth)

    lfv = haskey(Legend, :framevisible) ? Bool(Legend.framevisible) : legend_framevisible
    lfc = haskey(Legend, :framecolor) ?
        _color(Legend.framecolor) :
        _color(legend_framecolor)
    lbg = haskey(Legend, :backgroundcolor) ?
        _color(Legend.backgroundcolor) :
        _color(legend_backgroundcolor)
    lpad = haskey(Legend, :padding) ?
        (Legend.padding isa Tuple ? Float64(Legend.padding[1]) : Float64(Legend.padding)) :
        Float64(legend_padding)

    cbtv = haskey(Colorbar, :ticksvisible) ?
        Bool(Colorbar.ticksvisible) :
        colorbar_ticksvisible
    cbtc = haskey(Colorbar, :tickcolor) ?
        _color(Colorbar.tickcolor) :
        _color(colorbar_tickcolor)
    cbtlc = haskey(Colorbar, :ticklabelcolor) ?
        _color(Colorbar.ticklabelcolor) :
        colorbar_ticklabelcolor !== nothing ? _color(colorbar_ticklabelcolor) : tc
    cbspw = haskey(Colorbar, :spinewidth) ?
        Float64(Colorbar.spinewidth) :
        Float64(colorbar_spinewidth)
    cbspc = haskey(Colorbar, :spinecolor) ?
        _color(Colorbar.spinecolor) :
        _color(colorbar_spinecolor)
    cbtlp = haskey(Colorbar, :ticklabelpad) ?
        Float64(Colorbar.ticklabelpad) :
        Float64(colorbar_ticklabelpad)

    return Theme(
        sz,
        _color(backgroundcolor),
        tc,
        _color(linecolor),
        Float64(fontsize),
        ff,
        Float64(figure_padding),
        Float64(rowgap),
        Float64(colgap),
        Float64(linewidth),
        Float64(markersize),
        to_colormap_spec(colormap),
        ax_bg,
        xgc,
        ygc,
        xmgc,
        ymgc,
        xgw,
        ygw,
        xgv,
        ygv,
        xmgv,
        ymgv,
        lsv,
        rsv,
        tsv,
        bsv,
        spc,
        spw,
        xtv,
        ytv,
        xmtv,
        ymtv,
        xtc,
        ytc,
        xtlc,
        ytlc,
        xts,
        yts,
        xtw,
        ytw,
        lfv,
        lfc,
        lbg,
        lpad,
        cbtv,
        cbtc,
        cbtlc,
        cbspw,
        cbspc,
        cbtlp,
    )
end

const _CURRENT_THEME = Ref{Theme}(default_theme())

current_theme()::Theme = _CURRENT_THEME[]

"Set the active global theme (Makie `set_theme!` parity)."
function set_theme!(t::Theme = default_theme(); kwargs...)
    _CURRENT_THEME[] = isempty(kwargs) ? t : Theme(t; kwargs...)
    return _CURRENT_THEME[]
end

"Temporarily activate `theme` for the duration of `f()` (Makie `with_theme` parity)."
function with_theme(f::Function, t::Theme = default_theme(); kwargs...)
    old = _CURRENT_THEME[]
    _CURRENT_THEME[] = isempty(kwargs) ? t : Theme(t; kwargs...)
    try
        return f()
    finally
        _CURRENT_THEME[] = old
    end
end

"Makie `theme_minimal()` — clean left/bottom spines only, no grid, frameless legend."
function theme_minimal()::Theme
    return Theme(
        default_theme();
        axis_backgroundcolor = (0.0, 0.0, 0.0, 0.0),
        xgridvisible = false,
        ygridvisible = false,
        xminorgridvisible = false,
        yminorgridvisible = false,
        leftspinevisible = true,
        rightspinevisible = false,
        bottomspinevisible = true,
        topspinevisible = false,
        xminorticksvisible = false,
        yminorticksvisible = false,
        xticksvisible = false,
        yticksvisible = false,
        legend_framevisible = false,
        legend_padding = 0.0,
        colorbar_ticksvisible = false,
        colorbar_spinewidth = 0.0,
        colorbar_ticklabelpad = 5.0,
    )
end

"Makie `theme_dark()` — dark gray10 background, subtle white grid, no spines."
function theme_dark()::Theme
    return Theme(
        default_theme();
        backgroundcolor = (0.1, 0.1, 0.1, 1.0),
        textcolor = (0.45, 0.45, 0.45, 1.0),
        linecolor = (0.6, 0.6, 0.6, 1.0),
        axis_backgroundcolor = (0.0, 0.0, 0.0, 0.0),
        xgridcolor = (1.0, 1.0, 1.0, 0.09),
        ygridcolor = (1.0, 1.0, 1.0, 0.09),
        leftspinevisible = false,
        rightspinevisible = false,
        bottomspinevisible = false,
        topspinevisible = false,
        xminorticksvisible = false,
        yminorticksvisible = false,
        xticksvisible = false,
        yticksvisible = false,
        legend_framevisible = false,
        legend_backgroundcolor = (0.1, 0.1, 0.1, 0.85),
        legend_padding = 0.0,
        colorbar_ticksvisible = false,
        colorbar_spinewidth = 0.0,
        colorbar_ticklabelpad = 5.0,
    )
end

"Makie `theme_black()` — pure black background, white text/spines/ticks, subtle white grid."
function theme_black()::Theme
    return Theme(
        default_theme();
        backgroundcolor = (0.0, 0.0, 0.0, 1.0),
        textcolor = (1.0, 1.0, 1.0, 1.0),
        linecolor = (1.0, 1.0, 1.0, 1.0),
        axis_backgroundcolor = (0.0, 0.0, 0.0, 0.0),
        spinecolor = (1.0, 1.0, 1.0, 1.0),
        xgridcolor = (1.0, 1.0, 1.0, 0.16),
        ygridcolor = (1.0, 1.0, 1.0, 0.16),
        xtickcolor = (1.0, 1.0, 1.0, 1.0),
        ytickcolor = (1.0, 1.0, 1.0, 1.0),
        legend_framecolor = (1.0, 1.0, 1.0, 1.0),
        legend_backgroundcolor = (0.0, 0.0, 0.0, 1.0),
        colorbar_tickcolor = (1.0, 1.0, 1.0, 1.0),
        colorbar_spinecolor = (1.0, 1.0, 1.0, 1.0),
    )
end

"Makie `theme_light()` — gray50 text, subtle black grid, no spines."
function theme_light()::Theme
    return Theme(
        default_theme();
        textcolor = (0.5, 0.5, 0.5, 1.0),
        axis_backgroundcolor = (0.0, 0.0, 0.0, 0.0),
        xgridcolor = (0.0, 0.0, 0.0, 0.07),
        ygridcolor = (0.0, 0.0, 0.0, 0.07),
        leftspinevisible = false,
        rightspinevisible = false,
        bottomspinevisible = false,
        topspinevisible = false,
        xminorticksvisible = false,
        yminorticksvisible = false,
        xticksvisible = false,
        yticksvisible = false,
        legend_framevisible = false,
        legend_padding = 0.0,
        colorbar_ticksvisible = false,
        colorbar_spinewidth = 0.0,
        colorbar_ticklabelpad = 5.0,
    )
end

"Makie `theme_ggplot2()` — gray92 panel, white major & minor gridlines, no spines."
function theme_ggplot2()::Theme
    return Theme(
        default_theme();
        axis_backgroundcolor = (0.92, 0.92, 0.92, 1.0),
        xgridcolor = (1.0, 1.0, 1.0, 1.0),
        ygridcolor = (1.0, 1.0, 1.0, 1.0),
        xminorgridcolor = (1.0, 1.0, 1.0, 0.5),
        yminorgridcolor = (1.0, 1.0, 1.0, 0.5),
        xminorgridvisible = true,
        yminorgridvisible = true,
        xgridwidth = 1.5,
        ygridwidth = 1.5,
        leftspinevisible = false,
        rightspinevisible = false,
        bottomspinevisible = false,
        topspinevisible = false,
        xminorticksvisible = false,
        yminorticksvisible = false,
        spinewidth = 0.0,
        xtickcolor = (0.21, 0.21, 0.21, 1.0),
        ytickcolor = (0.21, 0.21, 0.21, 1.0),
        xticklabelcolor = (0.31, 0.31, 0.31, 1.0),
        yticklabelcolor = (0.31, 0.31, 0.31, 1.0),
        xticksize = 4.0,
        yticksize = 4.0,
        xtickwidth = 1.5,
        ytickwidth = 1.5,
        legend_framevisible = false,
        legend_padding = 0.0,
        colorbar_tickcolor = (1.0, 1.0, 1.0, 1.0),
        colorbar_ticklabelcolor = (0.31, 0.31, 0.31, 1.0),
        colorbar_spinewidth = 0.0,
        colorbar_ticklabelpad = 5.0,
    )
end

"Makie `theme_latexfonts()` — Computer Modern / serif font stack."
function theme_latexfonts()::Theme
    return Theme(default_theme(); fonts = FONT_FAMILY_SERIF)
end
