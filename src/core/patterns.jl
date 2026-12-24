# Hatched and tiled fills, after Makie v0.24.17 src/patterns.jl. License: MIT (see VENDORED.md).
# Lines are drawn as lines here, so they stay sharp on every screen.

"A repeating fill: lines on a background, or tiles of a picture. Made by `Pattern` and `LinePattern`."
struct FillPattern
    dirs::Vector{NTuple{2, Float64}} # direction of each set of lines, y up
    widths::Vector{Float64} # px
    origins::Vector{NTuple{2, Float64}}
    tile::NTuple{2, Float64}
    linecolor::RGBA4
    backgroundcolor::RGBA4
    image::ColorGrid # drawn instead of the lines when it has rows
end

_pairs2(v::AbstractVector{<:Union{Point2, Tuple}}) = NTuple{2, Float64}[(Float64(p[1]), Float64(p[2])) for p in v]
_pairs2(p) = NTuple{2, Float64}[(Float64(p[1]), Float64(p[2]))]

"""
    LinePattern(; direction = (1, 1), width = 2, tilesize = (10, 10), origin = (0, 0),
                linecolor = :black, backgroundcolor = :transparent)

Parallel lines as the `color` of a filled plot. `direction`, `width` and `origin` may be vectors,
one entry per set of lines. `tilesize` sets the gap: it is the size of the piece that repeats.
"""
function LinePattern(;
    direction = (1.0, 1.0), width = 2.0, tilesize = (10, 10), origin = (0.0, 0.0), linecolor = :black,
    backgroundcolor = CLEAR,
)
    dirs, origins = _pairs2(direction), _pairs2(origin)
    widths = width isa AbstractVector ? _f64vec(width) : Float64[Float64(width)]
    n = max(length(dirs), length(widths), length(origins))
    (length(dirs) in (1, n) && length(widths) in (1, n) && length(origins) in (1, n)) ||
        error("LinePattern: `direction`, `width` and `origin` need the same number of entries")
    return FillPattern(
        NTuple{2, Float64}[dirs[min(i, length(dirs))] for i in 1:n],
        Float64[widths[min(i, length(widths))] for i in 1:n],
        NTuple{2, Float64}[origins[min(i, length(origins))] for i in 1:n],
        (Float64(tilesize[1]), Float64(tilesize[2])), _color(linecolor), _color(backgroundcolor), NO_GRID,
    )
end

"""
    Pattern('/'; kwargs...)
    Pattern(image)
    Pattern(mask; color1 = :black, color2 = :transparent)

A repeating fill, given as the `color` of bars, bands, polygons and other filled plots. The
styles are `/`, `\\`, `-`, `|`, `x` and `+`; keywords go to [`LinePattern`](@ref). A matrix
of colors is repeated as it is, and a matrix of numbers from 0 to 1 blends two colors.
"""
Pattern(style::AbstractString; kwargs...) = Pattern(first(style); kwargs...)
function Pattern(style::Char = '/'; kwargs...)
    up, down, flat, steep = (1.0, 1.0), (1.0, -1.0), (1.0, 0.0), (0.0, 1.0)
    dirs = style == '/' ? [up] : style == '\\' ? [down] : style == '-' ? [flat] : style == '|' ? [steep] :
        style == 'x' ? [up, down] : style == '+' ? [flat, steep] :
        throw(ArgumentError("unknown pattern, use one of / \\ - | x +"))
    return LinePattern(; direction = dirs, kwargs...)
end
Pattern(image::AbstractMatrix) = _image_pattern(attr_convert(Val{:Grid}(), image))
function Pattern(mask::AbstractMatrix{<:Real}; color1 = :black, color2 = (1.0, 1.0, 1.0, 0.0))
    a, b = _color(color1), _color(color2)
    mix(x::Float64) = (
        a[1] * x + b[1] * (1.0 - x), a[2] * x + b[2] * (1.0 - x), a[3] * x + b[3] * (1.0 - x), a[4] * x + b[4] * (1.0 - x),
    )
    return _image_pattern(ColorGrid(Int64(size(mask, 1)), Float64[], RGBA4[mix(x) for x in _flat(mask)]))
end
_image_pattern(g::ColorGrid) = FillPattern(
    NTuple{2, Float64}[], Float64[], NTuple{2, Float64}[], (Float64(g.rows), Float64(length(g.colors) ÷ g.rows)),
    CLEAR, CLEAR, g,
)

"Fill the area of `rings` with a pattern whose tiles start at `o`, in pixels."
function _fill_pattern!(ctx, rings::Vector{Vector{NTuple{2, Float64}}}, p::FillPattern, o::NTuple{2, Float64})
    x0, x1, y0, y1 = Inf, -Inf, Inf, -Inf
    begin_path(ctx)
    for ring in rings
        isempty(ring) && continue
        _ring_path!(ctx, ring)
        for q in ring
            x0, x1, y0, y1 = min(x0, q[1]), max(x1, q[1]), min(y0, q[2]), max(y1, q[2])
        end
    end
    isfinite(x0 + x1 + y0 + y1) || return nothing
    isfinite(o[1]) && isfinite(o[2]) || (o = (x0, y1))
    save(ctx)
    length(rings) == 1 ? clip_nonzero(ctx) : clip_evenodd(ctx)
    if p.image.rows > 0
        _tile_picture!(ctx, p, o, x0, x1, y0, y1)
    else
        bg = p.backgroundcolor
        if bg[4] > 0.0
            set_fill_rgba(ctx, 255.0 * bg[1], 255.0 * bg[2], 255.0 * bg[3], bg[4])
            fill_rect(ctx, x0, y0, x1 - x0, y1 - y0)
        end
        for k in eachindex(p.dirs)
            _hatch!(ctx, p, k, o, x0, x1, y0, y1)
        end
    end
    restore(ctx)
    return nothing
end

function _hatch!(ctx, p::FillPattern, k::Int, o::NTuple{2, Float64}, x0::Float64, x1::Float64, y0::Float64, y1::Float64)
    len = hypot(p.dirs[k][1], p.dirs[k][2])
    dx, dy = p.dirs[k][1] / len, -p.dirs[k][2] / len # the canvas points down
    nx, ny = -dy, dx
    gap = min(abs(nx * p.tile[1]), abs(ny * p.tile[2]))
    gap < 1.0 && (gap = min(p.tile[1], p.tile[2]))
    ox, oy = o[1] + p.origins[k][1], o[2] - p.origins[k][2]
    cx, cy = 0.5 * (x0 + x1) - ox, 0.5 * (y0 + y1) - oy
    r = 0.5 * hypot(x1 - x0, y1 - y0) + p.widths[k]
    along, across = cx * dx + cy * dy, cx * nx + cy * ny
    _set_stroke!(ctx, p.linecolor, p.widths[k])
    set_line_dash4(ctx, 0.0, 0.0, 0.0, 0.0, Int64(0))
    begin_path(ctx)
    for i in Int64(ceil((across - r) / gap)):Int64(floor((across + r) / gap))
        a, b = ox + Float64(i) * gap * nx, oy + Float64(i) * gap * ny
        move_to(ctx, a + (along - r) * dx, b + (along - r) * dy)
        line_to(ctx, a + (along + r) * dx, b + (along + r) * dy)
    end
    stroke(ctx)
    return nothing
end

function _tile_picture!(ctx, p::FillPattern, o::NTuple{2, Float64}, x0::Float64, x1::Float64, y0::Float64, y1::Float64)
    ni, nj = p.image.rows, Int64(length(p.image.colors)) ÷ p.image.rows
    img_buf_new(ctx, ni, nj)
    for j in nj:-1:1, i in 1:ni # the first column of the matrix is the lowest row of the picture
        _push_img_pixel!(ctx, p.image.colors[i + (j - 1) * ni])
    end
    set_image_smoothing(ctx, Int64(0))
    w, h = Float64(ni), Float64(nj)
    for a in Int64(floor((x0 - o[1]) / w)):Int64(ceil((x1 - o[1]) / w)), b in Int64(floor((y0 - o[2]) / h)):Int64(ceil((y1 - o[2]) / h))
        draw_image_buf(ctx, o[1] + Float64(a) * w, o[2] + Float64(b) * h, w, h)
    end
    return nothing
end
