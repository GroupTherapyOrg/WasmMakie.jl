# Writes src/vendor/markers.jl from Makie's default markers:
#   julia --project=<env with CairoMakie> reftests/gen_markers.jl src/vendor/markers.jl
import CairoMakie; const M=CairoMakie.Makie
names=[:rect,:utriangle,:dtriangle,:ltriangle,:rtriangle,:diamond,:cross,:xcross,:star5,:hexagon,:pentagon,:octagon,:hline,:vline,:star4,:star6,:star8]
r(x)=(y=round(Float64(x),digits=7); y==0 ? 0.0 : y)
single(v)=v isa AbstractVector{<:Real} ? v : only(v)
io=IOBuffer()
println(io,"# Outlines of Makie's default markers (Makie v0.24.17, src/bezier.jl, MIT license),\n# written by reftests/gen_markers.jl. Coordinates are in units of `markersize`, y up.\n")
println(io,"\"Corners x1, y1, x2, y2, ... of a polygon marker. Circles return none.\"\nfunction _marker_outline(marker::Int64)::Vector{Float64}")
for s in names
  p=M.default_marker_map()[s]; v=Float64[]
  for c in p.commands; c isa M.ClosePath || append!(v,r.(c.p)); end
  println(io,"    marker == MARKER_$(uppercase(string(s))) && return Float64[\n        ",join(v,", "),",\n    ]")
end
println(io,"    return Float64[]\nend\n")
println(io,"\"Box (x, y, width, height) Makie counts for the axis limits when `markerspace = :data`.\"\nfunction _marker_box(marker::Int64)::NTuple{4, Float64}")
f=M.Figure(); a=M.Axis(f[1,1])
for s in [:circle;names]
  p=M.scatter!(a,[1.0],[1.0];marker=s,markersize=1,markerspace=:data); o,q=single(p.quad_offset[]),single(p.quad_scale[])
  println(io,"    marker == MARKER_$(uppercase(string(s))) && return (",join(r.((o...,q...)),", "),")")
end
println(io,"    return (-0.5, -0.5, 1.0, 1.0)\nend")
write(ARGS[1],take!(io))
