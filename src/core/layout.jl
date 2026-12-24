# Size specs and protrusions shared by the grid solver and the blocks
# (GridLayoutBase's `ContentSize` and `RectSides`).

const SIZE_AUTO = Int64(0)
const SIZE_FIXED = Int64(1)
const SIZE_RELATIVE = Int64(2)
const SIZE_ASPECT = Int64(3)
const SIZE_FILL = Int64(4) # block sizes only: `width = nothing`
const SIZE_UNSET = Int64(5) # per-gap overrides: use the grid's default gap

"""
Track size as a tagged union: Fixed(px), Relative(fraction), Auto(weight) or
Aspect(index, ratio).
"""
struct SizeSpec
    kind::Int64
    value::Float64 # px, fraction, weight or ratio
    index::Int64 # ASPECT: track it follows; AUTO: 1 = ignore the content's size
end
SizeSpec(kind::Int64, value::Float64) = SizeSpec(kind, value, Int64(0))
auto_size() = SizeSpec(SIZE_AUTO, 1.0)
fixed_size(px::Float64) = SizeSpec(SIZE_FIXED, px)
relative_size(f::Float64) = SizeSpec(SIZE_RELATIVE, f)

"Per-content protrusions: how far decorations stick out of the inner rect."
struct Protrusions
    l::Float64
    r::Float64
    t::Float64
    b::Float64
end
Protrusions() = Protrusions(0.0, 0.0, 0.0, 0.0)

const SIDE_INSIDE = Int64(0) # decorations stick out into the gaps of the grid
const SIDE_OUTSIDE = Int64(1) # decorations and padding stay within the cell
const SIDE_FIXED = Int64(2) # as inside, with a given size instead of the real one

"How the decorations of a block count, per side (left, right, bottom, top)."
struct AlignMode
    modes::NTuple{4, Int64}
    values::NTuple{4, Float64} # padding or fixed size
end
"The frame of a block fills its cell, tick labels and titles go into the gaps (the default)."
Inside() = AlignMode((SIDE_INSIDE, SIDE_INSIDE, SIDE_INSIDE, SIDE_INSIDE), (0.0, 0.0, 0.0, 0.0))
"""
    Outside(padding = 0)
    Outside(left, right, bottom, top)

`alignmode` that keeps the whole block, tick labels and titles included, within its cell.
"""
Outside(l::Real, r::Real, b::Real, t::Real) = AlignMode(
    (SIDE_OUTSIDE, SIDE_OUTSIDE, SIDE_OUTSIDE, SIDE_OUTSIDE), (Float64(l), Float64(r), Float64(b), Float64(t)),
)
Outside(padding::Real = 0) = Outside(padding, padding, padding, padding)
"A fixed size for the decorations on one side, used in [`Mixed`](@ref)."
struct Protrusion
    p::Float64
end
_side_mode(::Nothing) = (SIDE_INSIDE, 0.0)
_side_mode(x::Real) = (SIDE_OUTSIDE, Float64(x))
_side_mode(x::Protrusion) = (SIDE_FIXED, x.p)
"""
    Mixed(; left = nothing, right = nothing, bottom = nothing, top = nothing)

`alignmode` with one rule per side: `nothing` works like `Inside`, a number like `Outside` with
that padding, and `Protrusion(x)` reserves `x` pixels.
"""
function Mixed(; left = nothing, right = nothing, bottom = nothing, top = nothing)
    l, r, b, t = _side_mode(left), _side_mode(right), _side_mode(bottom), _side_mode(top)
    return AlignMode((l[1], r[1], b[1], t[1]), (l[2], r[2], b[2], t[2]))
end

"What sticks out of the cell, seen from the grid (`effective_protrusion` upstream)."
_side_out(a::AlignMode, i::Int64, p::Float64)::Float64 =
    a.modes[i] == SIDE_INSIDE ? p : a.modes[i] == SIDE_FIXED ? a.values[i] : 0.0
"Space taken inside the cell by decorations and padding."
_side_in(a::AlignMode, i::Int64, p::Float64)::Float64 = a.modes[i] == SIDE_OUTSIDE ? p + a.values[i] : 0.0
_outer(a::AlignMode, p::Protrusions) =
    Protrusions(_side_out(a, 1, p.l), _side_out(a, 2, p.r), _side_out(a, 4, p.t), _side_out(a, 3, p.b))
"Left, right, bottom and top inset of the frame within the cell."
_insets(a::AlignMode, p::Protrusions)::NTuple{4, Float64} =
    (_side_in(a, 1, p.l), _side_in(a, 2, p.r), _side_in(a, 3, p.b), _side_in(a, 4, p.t))

"Requested size, automatic size, alignment and decorations of a block inside its cell."
struct BlockPlace
    width::SizeSpec
    height::SizeSpec
    autowidth::Float64 # NaN = the block has no size of its own
    autoheight::Float64
    halign::Float64
    valign::Float64
    tellwidth::Bool
    tellheight::Bool
    prot::Protrusions
    align::AlignMode
end
BlockPlace(w::SizeSpec, h::SizeSpec, aw::Float64, ah::Float64, ha::Float64, va::Float64) =
    BlockPlace(w, h, aw, ah, ha, va, true, true, Protrusions(), Inside())
"From an attribute table with Makie's usual layout attributes."
_block_place(a, autowidth::Float64, autoheight::Float64, prot::Protrusions = Protrusions()) = BlockPlace(
    a.width, a.height, autowidth, autoheight, a.halign, a.valign, a.tellwidth, a.tellheight, prot, a.alignmode,
)
const FILL_CELL = BlockPlace(SizeSpec(SIZE_FILL, 0.0), SizeSpec(SIZE_FILL, 0.0), NaN, NaN, 0.5, 0.5)
