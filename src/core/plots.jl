# The static core's plot types: concrete structs matching Makie's 2D plot
# primitives. Each has a shared `PlotStyle`, and a short constructor that leaves
# optional fields at their defaults.

mutable struct ScatterPlot
    x::Vector{Float64}
    y::Vector{Float64}
    color::RGBA4
    colors::Vector{RGBA4} # one per point (empty = `color`)
    markersize::Float64
    markersizes::Vector{Float64} # one per point (empty = `markersize`)
    marker::Int64
    marker_char::String # non-empty when marker == MARKER_CHAR
    rotation::Float64 # radians, counterclockwise
    strokecolor::RGBA4
    strokewidth::Float64
    colormap::ColormapSpec
    colorrange_min::Float64
    colorrange_max::Float64
    label::String
    sizes_y::Vector{Float64} # heights of non-square markers (empty = square)
    rotations::Vector{Float64}
    markers::Vector{MarkerSpec}
    data_space::Bool # sizes in data units (`markerspace = :data`)
    offset_x::Float64 # px
    offset_y::Float64 # px, up
    dirs::Vector{NTuple{2, Float64}} # data directions the markers point to (empty = none)
    font_family::Int64 # of letters used as markers, -1 = from the theme
    transform_marker::Bool # `scale!` also stretches the markers
    style::PlotStyle
end
ScatterPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15) =
    ScatterPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, Float64[], Float64[], MarkerSpec[], false, 0.0, 0.0, NTuple{2, Float64}[], Int64(-1), false, PlotStyle())

mutable struct LinesPlot
    x::Vector{Float64}
    y::Vector{Float64}
    color::RGBA4
    colors::Vector{RGBA4} # one per vertex (empty = `color`)
    linewidth::Float64
    linestyle::Int64
    dash_pattern::Vector{Float64} # custom cumulative dash stops (LINESTYLE_CUSTOM)
    colormap::ColormapSpec
    colorrange_min::Float64
    colorrange_max::Float64
    label::String # legend entry ("" = none)
    linewidths::Vector{Float64} # one per vertex (empty = `linewidth`)
    style::PlotStyle
    points::Vector{ScatterPlot} # the markers of `scatterlines!`, one entry or none
end
LinesPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11) =
    LinesPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, Float64[], PlotStyle())
LinesPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13) =
    LinesPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, ScatterPlot[])

mutable struct BarPlotData
    x::Vector{Float64}
    y::Vector{Float64}
    color::RGBA4
    gap::Float64
    strokecolor::RGBA4
    strokewidth::Float64
    label::String
    width::Float64 # drawn width in data units
    fillto::Vector{Float64} # baseline per bar (empty = automatic)
    colors::Vector{RGBA4} # one per bar (empty = `color`)
    horizontal::Bool # `direction = :x`
    widths::Vector{Float64} # one per bar (empty = `width`)
    style::PlotStyle
end
BarPlotData(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11) =
    BarPlotData(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, Float64[], PlotStyle())

mutable struct HVLines
    horizontal::Bool # hlines! or vlines!
    values::Vector{Float64}
    color::RGBA4
    linewidth::Float64
    linestyle::Int64
    dash_pattern::Vector{Float64} # custom cumulative dash stops (LINESTYLE_CUSTOM)
    label::String
    colors::Vector{RGBA4} # one per element (empty = `color`)
    lo::Vector{Float64} # start as a fraction of the axis
    hi::Vector{Float64}
    style::PlotStyle
end
HVLines(a1, a2, a3, a4, a5, a6, a7) =
    HVLines(a1, a2, a3, a4, a5, a6, a7, RGBA4[], Float64[0.0], Float64[1.0], PlotStyle())

mutable struct HVSpan
    horizontal::Bool # hspan! or vspan!
    los::Vector{Float64}
    his::Vector{Float64}
    color::RGBA4
    label::String
    colors::Vector{RGBA4} # one per element (empty = `color`)
    lo::Vector{Float64} # start as a fraction of the axis
    hi::Vector{Float64}
    strokecolor::RGBA4
    strokewidth::Float64
    dash::DashSpec
    style::PlotStyle
end
HVSpan(a1, a2, a3, a4, a5) =
    HVSpan(a1, a2, a3, a4, a5, RGBA4[], Float64[0.0], Float64[1.0], CLEAR, 0.0, DashSpec(LINESTYLE_SOLID, Float64[]), PlotStyle())

mutable struct ABLines
    intercepts::Vector{Float64}
    slopes::Vector{Float64}
    color::RGBA4
    linewidth::Float64
    linestyle::Int64
    dash_pattern::Vector{Float64} # custom cumulative dash stops (LINESTYLE_CUSTOM)
    label::String
    colors::Vector{RGBA4} # one per element (empty = `color`)
    style::PlotStyle
end
ABLines(a1, a2, a3, a4, a5, a6, a7) =
    ABLines(a1, a2, a3, a4, a5, a6, a7, RGBA4[], PlotStyle())

mutable struct SegmentsPlot
    x::Vector{Float64} # consecutive pairs form segments
    y::Vector{Float64}
    color::RGBA4
    linewidth::Float64
    linestyle::Int64
    dash_pattern::Vector{Float64} # custom cumulative dash stops (LINESTYLE_CUSTOM)
    label::String
    colors::Vector{RGBA4} # one per point (empty = `color`)
    linewidths::Vector{Float64} # one per point (empty = `linewidth`)
    whiskerwidth::Float64 # px, at both ends of every segment (error bars)
    horizontal::Bool # direction of the error bars
    style::PlotStyle
end
SegmentsPlot(a1, a2, a3, a4, a5, a6, a7) =
    SegmentsPlot(a1, a2, a3, a4, a5, a6, a7, RGBA4[], Float64[], 0.0, false, PlotStyle())

mutable struct FilledCurve
    x::Vector{Float64}
    y::Vector{Float64}
    baseline::Float64
    color::RGBA4
    strokecolor::RGBA4
    strokewidth::Float64
    label::String
    horizontal::Bool # curve runs along y
    around::Bool # stroke the baseline too
    dash::DashSpec
    style::PlotStyle
end
FilledCurve(a1, a2, a3, a4, a5, a6, a7) =
    FilledCurve(a1, a2, a3, a4, a5, a6, a7, false, false, DashSpec(LINESTYLE_SOLID, Float64[]), PlotStyle())

mutable struct BandPlot
    x::Vector{Float64}
    ylow::Vector{Float64}
    yhigh::Vector{Float64}
    color::RGBA4
    strokecolor::RGBA4
    strokewidth::Float64
    label::String
    colors::Vector{RGBA4} # one per x, or per x of both sides (empty = `color`)
    horizontal::Bool # band runs along y
    style::PlotStyle
end
BandPlot(a1, a2, a3, a4, a5, a6, a7) =
    BandPlot(a1, a2, a3, a4, a5, a6, a7, RGBA4[], false, PlotStyle())

"Flat color bands between `edges`, with optional colors beyond both ends (clear = none)."
struct ColorBands
    edges::Vector{Float64}
    colors::Vector{RGBA4}
    below::RGBA4
    above::RGBA4
end
ColorBands() = ColorBands(Float64[], RGBA4[], (0.0, 0.0, 0.0, 0.0), (0.0, 0.0, 0.0, 0.0))

mutable struct PolyPlot
    ring_starts::Vector{Int64} # 1-based start index per ring
    xs::Vector{Float64}
    ys::Vector{Float64}
    color::RGBA4
    strokecolor::RGBA4
    strokewidth::Float64
    label::String
    separate::Bool # rings are separate polygons, not holes
    colors::Vector{RGBA4} # one per polygon (empty = `color`)
    dash::DashSpec
    groups::Vector{Int64} # polygon index per ring (empty = by `separate`)
    bands::ColorBands # what a Colorbar shows (filled contours)
    style::PlotStyle
end
PolyPlot(a1, a2, a3, a4, a5, a6, a7) =
    PolyPlot(a1, a2, a3, a4, a5, a6, a7, false, RGBA4[], DashSpec(LINESTYLE_SOLID, Float64[]), Int64[], ColorBands(), PlotStyle())

mutable struct MeshPlot
    vx::Vector{Float64}
    vy::Vector{Float64}
    vz::Vector{Float64}
    vr::Vector{Float64}
    vg::Vector{Float64}
    vb::Vector{Float64}
    va::Vector{Float64}
    faces::Vector{Int64}
    label::String
    style::PlotStyle
end
MeshPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9) =
    MeshPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9, PlotStyle())

const AGG_COUNT = Int64(0)
const AGG_ANY = Int64(1)
const AGG_SUM = Int64(2)
const AGG_MEAN = Int64(3)
"Points that are counted per pixel when the figure is drawn, see `datashader!`."
struct PointCloud
    x::Vector{Float64}
    y::Vector{Float64}
    z::Vector{Float64} # only for sums and means
    agg::Int64
    operation::Int64 # on the whole picture
    each::ScaleSpec # on every value
    binsize::Float64
    total::Vector{Float64} # largest count of all groups together; empty without groups
end

mutable struct HeatmapPlot
    xs::Vector{Float64} # nx + 1 edges
    ys::Vector{Float64} # ny + 1 edges
    values::Vector{Float64} # column-major: i + (j - 1) * nx
    nx::Int64
    ny::Int64
    colorrange_min::Float64 # NaN = automatic
    colorrange_max::Float64
    colormap::ColormapSpec
    interpolate::Bool
    label::String
    style::PlotStyle
    shade::Vector{PointCloud} # of `datashader!`
end
HeatmapPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11) =
    HeatmapPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, PointCloud[])
HeatmapPlot(a1, a2, a3, a4, a5, a6, a7, a8) =
    HeatmapPlot(a1, a2, a3, a4, a5, a6, a7, a8, false, "", PlotStyle())

mutable struct ImagePlot
    x0::Float64
    x1::Float64
    y0::Float64
    y1::Float64
    pixels::Vector{RGBA4} # column-major: i + (j - 1) * ni
    ni::Int64
    nj::Int64
    interpolate::Bool
    label::String
    style::PlotStyle
end
ImagePlot(a1, a2, a3, a4, a5, a6, a7, a8) =
    ImagePlot(a1, a2, a3, a4, a5, a6, a7, a8, "", PlotStyle())

mutable struct TextPlot
    x::Vector{Float64}
    y::Vector{Float64}
    texts::Vector{String}
    color::RGBA4
    fontsize::Float64
    font_weight::Int64 # 400 regular, 700 bold
    font_family::Int64 # 0 sans, 1 dejavu, 2 mono, 3 serif
    font_italic::Int64
    halign::Int64 # 0 left, 1 center, 2 right
    valign::Int64 # 0 baseline, 1 top, 2 middle, 3 bottom
    rotation::Float64 # radians, counterclockwise
    offset_x::Float64 # px, right
    offset_y::Float64 # px, up
    label::String
    colors::Vector{RGBA4} # one per string (empty = `color`)
    fontsizes::Vector{Float64}
    rotations::Vector{Float64}
    aligns::Vector{NTuple{2, Float64}} # fractions, one per string (empty = `halign`, `valign`)
    offsets::Vector{NTuple{2, Float64}}
    justification::Float64 # NaN = from the alignment
    lineheight::Float64
    wrap::Float64 # px, off below 0
    strokecolor::RGBA4
    strokewidth::Float64
    data_size::Bool # `markerspace = :data`
    glowwidth::Float64
    glowcolor::RGBA4
    style::PlotStyle
end
TextPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, st::PlotStyle) =
    TextPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, NaN, 1.0, -1.0, CLEAR, 0.0, false, 0.0, CLEAR, st)
TextPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14) =
    TextPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, RGBA4[], Float64[], Float64[], NTuple{2, Float64}[], NTuple{2, Float64}[], PlotStyle())

mutable struct ArrowsPlot
    x::Vector{Float64} # start points
    y::Vector{Float64}
    x2::Vector{Float64} # end points
    y2::Vector{Float64}
    tailcolor::RGBA4
    color::RGBA4 # shaft
    tipcolor::RGBA4
    tailcolors::Vector{RGBA4} # one per arrow (empty = uniform)
    colors::Vector{RGBA4}
    tipcolors::Vector{RGBA4}
    taillength::Float64 # px, like all sizes here
    tailwidth::Float64
    shaftlength::Float64 # NaN = automatic
    minshaftlength::Float64
    maxshaftlength::Float64
    shaftwidth::Float64
    tiplength::Float64
    tipwidth::Float64
    strokemask::Float64
    data_space::Bool # sizes in data units
    label::String
    tail::Vector{NTuple{2, Float64}} # outlines of the parts, empty = default
    shaft::Vector{NTuple{2, Float64}}
    tip::Vector{NTuple{2, Float64}}
    style::PlotStyle
end
ArrowsPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21) =
    ArrowsPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, NTuple{2, Float64}[], NTuple{2, Float64}[], NTuple{2, Float64}[], PlotStyle())

mutable struct BracketPlot
    x1::Vector{Float64}
    y1::Vector{Float64}
    x2::Vector{Float64}
    y2::Vector{Float64}
    texts::Vector{String}
    offset::Float64 # px
    width::Float64 # px
    up::Bool
    curly::Bool
    color::RGBA4
    linewidth::Float64
    dash::DashSpec
    fontsize::Float64
    font::FontSpec
    textcolor::RGBA4
    textoffset::Float64 # px
    rotation::Float64 # NaN = along the bracket
    align::NTuple{2, Float64}
    label::String
    justification::Float64 # NaN = automatic
    colors::Vector{RGBA4} # the rest has one for each bracket, or nothing
    offsets::Vector{Float64}
    textcolors::Vector{RGBA4}
    fontsizes::Vector{Float64}
    textoffsets::Vector{Float64}
    rotations::Vector{Float64}
    aligns::Vector{NTuple{2, Float64}}
    style::PlotStyle
end
BracketPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19) =
    BracketPlot(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, NaN, RGBA4[], Float64[], RGBA4[], Float64[], Float64[], Float64[], NTuple{2, Float64}[], PlotStyle())

const PLACE_ABOVE = Int64(0)
const PLACE_BELOW = Int64(1)
const PLACE_LEFT = Int64(2)
const PLACE_RIGHT = Int64(3)

"Text on a background shape (`textlabel!`, `tooltip!`)."
mutable struct LabelPlot
    text::TextPlot
    color::RGBA4
    strokecolor::RGBA4
    strokewidth::Float64
    dash::DashSpec
    padding::NTuple{4, Float64} # left, right, bottom, top
    shape::Int64
    points::Vector{NTuple{2, Float64}}
    shape_limits::Rect2
    keep_aspect::Bool
    radius::Float64
    corner_points::Int64
    outlines::Vector{Vector{NTuple{2, Float64}}}
    placement::Int64
    tip_align::Float64
    tip_size::Float64
    on_top::Bool
    label::String
    style::PlotStyle
end

"Text that follows a path."
mutable struct PathTextPlot
    path::Vector{PathCommand} # moves, lines and curves
    curved::Bool
    pixel_space::Bool
    text::String
    color::RGBA4
    colors::Vector{RGBA4} # one per character (empty = `color`)
    fontsize::Float64
    font::FontSpec
    halign::Float64
    valign::Int64 # 0 baseline, 1 bottom, 2 top, 3 center
    offset::Float64
    style::PlotStyle
end

struct ArrowEnd
    kind::Int64 # 0 none, 1 open lines, 2 filled
    length::Float64
    angle::Float64
    notch::Float64
    color::RGBA4 # NaN = the line's
    linewidth::Float64 # NaN = the line's
end

"Labels with a line to the point they describe."
mutable struct AnnotationPlot
    text::TextPlot
    label_x::Vector{Float64} # NaN = placed automatically
    label_y::Vector{Float64}
    data_space::Bool
    color::RGBA4
    linewidth::Float64
    path_kind::Int64 # 0 line, 1 corner, 2 arc
    path_height::Float64
    head::ArrowEnd
    tail::ArrowEnd
    shrink::NTuple{2, Float64}
    clipstart::Rect2 # NaN = the text box
    maxiter::Int64
    line_text::String
    line_fontsize::Float64
    line_halign::Float64
    line_valign::Int64
    line_offset::Float64
    line_textcolor::RGBA4
    style::PlotStyle
end

const AnyPlot = Union{
    LabelPlot,
    PathTextPlot,
    AnnotationPlot,
    LinesPlot,
    ScatterPlot,
    BarPlotData,
    HVLines,
    HVSpan,
    ABLines,
    SegmentsPlot,
    FilledCurve,
    BandPlot,
    PolyPlot,
    MeshPlot,
    HeatmapPlot,
    ImagePlot,
    TextPlot,
    ArrowsPlot,
    BracketPlot,
}
@inline function Base.getproperty(p::T, s::Symbol) where {T <: AnyPlot}
    hasfield(T, s) && return getfield(p, s)
    return getfield(getfield(p, :style), s)
end
@inline Base.setproperty!(p::AnyPlot, s::Symbol, v) = _change!(p, Val{s}(), v)
"Show or hide a plot with everything its recipe drew."
function _set_visible!(st::PlotStyle, v::Bool)::Bool
    st.visible = v
    for part in st.parts
        part.visible = v
    end
    return v
end
_link_styles!(st::PlotStyle, part::PlotStyle) =
    (part === st || any(q -> q === part, st.parts) || push!(st.parts, part); for q in part.parts
        q === st || any(r -> r === q, st.parts) || push!(st.parts, q)
    end)

"Labels written on contour lines; the lines are interrupted below them."
struct LineLabels
    plot::Int64 # index into the lines of the axis
    starts::Vector{Int64} # first vertex of each line
    texts::Vector{String}
    colors::Vector{RGBA4}
    fontsize::Float64
    font::FontSpec
    padding::Float64
    positions::Vector{Float64} # -1 to 1 along each line, NaN = no label
end
