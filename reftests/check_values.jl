# Every plot function with every attribute and many kinds of values, drawn by CairoMakie and by
# WasmMakie, compared as pictures. About 8,000 figures. Run it in 20 short parts, because a long
# one fills the memory with compiled code (3 at a time need 6 GB and 20 minutes):
#     seq 20 | xargs -P 3 -I{} sh -c 'julia --project=ENV reftests/check_values.jl {} 20 > values{}.log'
#
#     check_values.jl part parts [filter]
#
# `filter` is a regular expression for lines such as "Poly2 alpha=0.5" ("+" after the name: the
# plot starts with outlines, labels, notches or groups switched on). `ENV["OUT"]` is a folder for
# pictures of what differs, CairoMakie on the left.
#
# GAP: CairoMakie draws it and WasmMakie gives an error. DIFF: more than `LIMIT` of the pixels
# differ visibly. `values_known.txt` lists the known ones with their limit and the reason.
part, np = parse.(Int, ARGS[1:2])
only = Regex(get(ARGS, 3, "."))
const OUT = get(ENV, "OUT", "")
const LIMIT_VALUES = 0.004
include("cairo_replay.jl")
import WasmMakie
const LOOSE = Dict{String, Float64}()
let src = read(joinpath(@__DIR__, "check_plots.jl"), String)
    include_string(Main, match(r"^module M;.*$"m, src).match)
end
include("plot_setup.jl")

# Data, then the plots: name, dimensions, start of the call.
D = "p=[1.0,2,3,4]; q=[1.0,3,2,4]; m=[sin(i)*cos(j) for i in 1:4, j in 1:4]; P=Point2f.(p,q); g=[1,1,1,2,2,2]; h=[1.0,2,4,2,3,5]"
P = [("Lines",2,"lines!(ax,p,q"),("LineSegments",2,"linesegments!(ax,p,q"),("Scatter",2,"scatter!(ax,p,q"),("Text",2,"text!(ax,p,q;text=[\"a\",\"bb\",\"c\",\"d\"]"),
 ("Heatmap",2,"heatmap!(ax,m"),("Image",2,"image!(ax,m"),("Poly",2,"poly!(ax,P"),("Mesh",2,"mesh!(ax,P,[1 2 3;2 3 4]"),("Mesh",3,"mesh!(ax,Rect3f(Point3f(0),Vec3f(1))"),
 ("Surface",3,"surface!(ax,p,p,m"),("Wireframe",3,"wireframe!(ax,p,p,m"),("MeshScatter",3,"meshscatter!(ax,p,q,p"),("Lines",3,"lines!(ax,p,q,p"),("Scatter",3,"scatter!(ax,p,q,p"),
 ("ScatterLines",2,"scatterlines!(ax,p,q"),("Band",2,"band!(ax,p,q,q.+1"),("BarPlot",2,"barplot!(ax,p,q"),("Hist",2,"hist!(ax,h"),("StepHist",2,"stephist!(ax,h"),("Density",2,"density!(ax,h"),
 ("BoxPlot",2,"boxplot!(ax,g,h"),("Violin",2,"violin!(ax,g,h"),("CrossBar",2,"crossbar!(ax,p,q,q.-1,q.+1"),("Errorbars",2,"errorbars!(ax,p,q,p./4"),("Rangebars",2,"rangebars!(ax,p,q,q.+1"),
 ("Stem",2,"stem!(ax,p,q"),("Stairs",2,"stairs!(ax,p,q"),("Pie",2,"pie!(ax,p"),("Contour",2,"contour!(ax,m"),("Contourf",2,"contourf!(ax,m"),("HLines",2,"hlines!(ax,[1.0,2,3,4]"),("VLines",2,"vlines!(ax,[1.0,2,3,4]"),
 ("HSpan",2,"hspan!(ax,p,p.+0.5"),("VSpan",2,"vspan!(ax,p,p.+0.5"),("ABLines",2,"ablines!(ax,p,q./4"),("Arrows2D",2,"arrows2d!(ax,p,q,p,q"),("Arrows3D",3,"arrows3d!(ax,p,q,p,p,q,p"),("Bracket",2,"bracket!(ax,1,1,2,2;text=\"t\""),
 ("Hexbin",2,"hexbin!(ax,[1,1,2,2,3,3.5],[1,1.1,2,2,3,1];bins=4"),("ECDFPlot",2,"ecdfplot!(ax,h"),("QQPlot",2,"qqplot!(ax,h,q"),("RainClouds",2,"rainclouds!(ax,g,h;jitter_width=0"),("Series",2,"series!(ax,m"),("Spy",2,"spy!(ax,[1.0 0 2;0 3 0;4 0 5]"),
 ("StreamPlot",2,"streamplot!(ax,(a,b)->Point2f(b,-a+0.3),0..1,0..1;gridsize=(6,6)"),("Tricontourf",2,"tricontourf!(ax,[0.0,1,1,0,0.4],[0.0,0,1,1,0.6],[1.0,2,3,1,5]"),("Triplot",2,"triplot!(ax,[0.0,1,1,0,0.4],[0.0,0,1,1,0.6]"),("Voronoiplot",2,"voronoiplot!(ax,[0.0,1,1,0,0.4],[0.0,0,1,1,0.6]"),
 ("Waterfall",2,"waterfall!(ax,p,[1.0,-2,3,1]"),("Dendrogram",2,"dendrogram!(ax,P,[(1,2),(3,4),(5,6)]"),("Contour3d",3,"contour3d!(ax,p,p,m"),("TextLabel",2,"textlabel!(ax,1,1;text=\"ab\""),("Annotation",2,"annotation!(ax,1,1;text=\"ab\""),("Tooltip",2,"tooltip!(ax,1,1,\"ab\""),("Voxels",3,"voxels!(ax,reshape(collect(1.0:8),2,2,2)")]
# The plots marked "+" start with outlines, labels, notches or groups switched on.
P2 = [("Poly",2,"poly!(ax,P;strokewidth=3"),("BarPlot",2,"barplot!(ax,p,q;strokewidth=3,bar_labels=:y"),("Hist",2,"hist!(ax,h;strokewidth=3,bar_labels=:y,bins=3"),("Density",2,"density!(ax,h;strokewidth=3"),("BoxPlot",2,"boxplot!(ax,[1,1,1,1,1,2,2,2,2,2],[1.0,2,3,4,12,2,3,4,5,15];strokewidth=2,show_notch=true"),
 ("CrossBar",2,"crossbar!(ax,p,q,q.-1,q.+1;strokewidth=2,show_notch=true,notchmin=q.-0.5,notchmax=q.+0.5"),("Violin",2,"violin!(ax,g,h;strokewidth=2,show_median=true"),("Pie",2,"pie!(ax,p;strokewidth=4,inner_radius=0.4"),("HSpan",2,"hspan!(ax,p,p.+0.5;strokewidth=3"),("VSpan",2,"vspan!(ax,p,p.+0.5;strokewidth=3"),("Band",2,"band!(ax,p,q,q.+1;strokewidth=3"),
 ("Scatter",2,"scatter!(ax,p,q;strokewidth=3,markersize=20"),("ScatterLines",2,"scatterlines!(ax,p,q;strokewidth=3,markersize=20,color=p"),("Stem",2,"stem!(ax,p,q;strokewidth=3,markersize=20,color=p"),("Scatter",3,"scatter!(ax,p,q,p;strokewidth=3,markersize=20"),("Text",2,"text!(ax,p,q;text=[\"a\",\"bb\",\"c\",\"d\"],strokewidth=1,strokecolor=:red,fontsize=30"),
 ("Hexbin",2,"hexbin!(ax,[1,1,2,2,3,3.5],[1,1.1,2,2,3,1];bins=4,strokewidth=3"),("Contour",2,"contour!(ax,sin.((1:20)./4).*cos.((1:20)'./5);labels=true,linewidth=2"),("Contourf",2,"contourf!(ax,m;extendlow=:red,extendhigh=:cyan,levels=-0.4:0.2:0.4"),("Tricontourf",2,"tricontourf!(ax,[0.0,1,1,0,0.4],[0.0,0,1,1,0.6],[1.0,2,3,1,5];levels=1.5:0.5:4,extendlow=:auto,extendhigh=:auto"),
 ("Series",2,"series!(ax,m;marker=:rect,strokewidth=2,markersize=15"),("Triplot",2,"triplot!(ax,[0.0,1,1,0,0.4],[0.0,0,1,1,0.6];show_points=true,show_convex_hull=true,show_ghost_edges=true,strokewidth=2"),("Voronoiplot",2,"voronoiplot!(ax,[0.0,1,1,0,0.4],[0.0,0,1,1,0.6];strokewidth=4,markersize=15"),
 ("Waterfall",2,"waterfall!(ax,p,[1.0,-2,3,1];show_direction=true,show_final=true"),("Dendrogram",2,"dendrogram!(ax,P,[(1,2),(3,4),(5,6)];groups=[1,1,2,2]"),("RainClouds",2,"rainclouds!(ax,g,h;jitter_width=0,clouds=hist"),("TextLabel",2,"textlabel!(ax,[1,2],[1,2];text=[\"ab\",\"cde\"],strokewidth=3,fontsize=20"),("Annotation",2,"annotation!(ax,40,30,1,1;text=\"ab\",style=Ann.Styles.LineArrow()"),
 ("Bracket",2,"bracket!(ax,[1,1],[1,2],[2,2],[2,1];text=[\"t\",\"u\"],style=:square,linewidth=3"),("Errorbars",2,"errorbars!(ax,p,q,p./4;whiskerwidth=10,linewidth=3,color=p"),("Rangebars",2,"rangebars!(ax,p,q,q.+1;whiskerwidth=10,linewidth=3,direction=:x"),("Arrows2D",2,"arrows2d!(ax,p,q,p,q;lengthscale=0.3,color=p,taillength=6"),("Arrows3D",3,"arrows3d!(ax,p,q,p,p,q,p;lengthscale=0.3,color=p"),
 ("QQPlot",2,"qqplot!(ax,h,q;qqline=:fit,strokewidth=2,markersize=15"),("StreamPlot",2,"streamplot!(ax,(a,b)->Point2f(b,-a+0.3),0..1,0..1;gridsize=(6,6),arrow_size=20,linewidth=3"),("Lines",2,"lines!(ax,p,q;color=p,linewidth=6"),("LineSegments",2,"linesegments!(ax,p,q;color=p,linewidth=[2,4,6,8]"),("Heatmap",2,"heatmap!(ax,m;colorrange=(-0.3,0.3),lowclip=:red,highclip=:cyan"),
 ("Surface",3,"surface!(ax,p,p,m;color=m',shading=NoShading"),("MeshScatter",3,"meshscatter!(ax,p,q,p;color=p,markersize=0.4,marker=Rect3f(-0.5,-0.5,-0.5,1,1,1)"),("Mesh",3,"mesh!(ax,Sphere(Point3f(0),1f0)"),("Contour3d",3,"contour3d!(ax,p,p,m;linewidth=4,labels=true")]
COL = split(":red|(:blue,0.4)|\"#00ff00\"|RGBf(1,0,0)|RGBAf(1,0,0,0.5)|2|:transparent|[:red,:blue,:green,:black]|[1,2,3,4]|[(:red,0.5),(:blue,0.5),(:red,1),(:green,0.2)]|Cycled(2)|[RGBf(1,0,0),RGBf(0,1,0),RGBf(0,0,1),RGBf(0,0,0)]", "|")
NUM = split("3|0.5|2.5f0|[1,2,3,4]", "|"); B = ["true", "false"]
V = Dict("linestyle"=>split(":dash|:dot|:dashdot|:dashdotdot|(:dash,:dense)|(:dot,:loose)|(:dash,3.0)|Linestyle([0.0,2.0,3.0,4.0])|nothing|:solid","|"),
 "marker"=>split(":rect|:utriangle|:star5|:cross|:x|'a'|'★'|Circle|Rect|[:rect,:circle,:x,:diamond]|:hline|:vline","|"), "colormap"=>split(":plasma|(:plasma,0.3)|[:red,:blue]|Reverse(:plasma)|cgrad(:plasma,4;categorical=true)|cgrad([:red,:green,:blue],[0,0.2,1])|:tab10|Categorical(:viridis)","|"),
 "colorrange"=>split("(0,3)|(1.5,2.5)|Vec2f(0,3)|[0,3]|automatic","|"), "colorscale"=>split("sqrt|log10|identity|Makie.pseudolog10","|"), "alpha"=>split("0.5|1|0","|"), "align"=>split("(:left,:top)|(:center,:center)|(0.2,0.8)|(:right,:baseline)|[(:left,:top),(:right,:bottom),(:center,:center),(:left,:center)]|:center","|"),
 "rotation"=>split("0.5|pi/2|[0.1,0.2,0.3,0.4]|1|Makie.automatic","|"), "markersize"=>split("20|5.5|(20,8)|Vec2f(8,20)|[5,10,15,20]|[(5,10),(10,5),(20,3),(9,9)]|0.2","|"), "offset"=>split("(5,8)|Vec2f(5,8)|1|0.5|[1,2,3,4]|[(1,2),(9,2),(1,9),(3,3)]","|"),
 "font"=>split(":bold|:italic|:bold_italic|:regular|\"DejaVu Sans\"","|"), "justification"=>split(":left|:center|:right|0.3|automatic","|"), "direction"=>split(":x|:y|:up|:down|:left|:right|:z","|"), "orientation"=>split(":horizontal|:vertical|:up|:down|:left|:right","|"), "step"=>split(":pre|:post|:center","|"),
 "normalization"=>split(":pdf|:density|:probability|:none","|"), "stack"=>split("[1,1,2,2]|automatic","|"), "dodge"=>split("[1,2,1,2]|automatic|[1,2,1,2,1,2]","|"), "side"=>split(":left|:right|:both|[:left,:right,:left,:right,:left,:right]","|"), "levels"=>split("3|[0.0,0.5]|-1:0.25:1|10","|"), "bins"=>split("3|[1,2,3,6]|1:2:7|10|(3,5)","|"),
 "weights"=>split("[1,2,1,2,1,2]|automatic","|"), "scale_to"=>split("2|:flip|0.5","|"), "bar_labels"=>split(":y|:x|[\"a\",\"b\",\"c\",\"d\"]|:values|nothing","|"), "shading"=>split("true|false|NoShading|FastShading|automatic","|"), "markerspace"=>split(":pixel|:data","|"), "space"=>split(":data|:relative|:pixel|:clip","|"),
 "linecap"=>split(":butt|:square|:round","|"), "joinstyle"=>split(":miter|:bevel|:round","|"), "mode"=>split(":lower|:upper|:relative|:normal","|"), "extendlow"=>split(":red|:auto|automatic","|"), "extendhigh"=>split(":red|:auto|automatic","|"), "lowclip"=>[":red","automatic","(:red,0.3)"], "highclip"=>[":red","automatic"], "labels"=>split("true|automatic|[\"a\",\"b\",\"c\",\"d\"]|false","|"),
 "text"=>split("\"abc\"|[\"a\",\"b\",\"c\",\"d\"]|rich(\"a\",subscript(\"b\"))|L\"x^2\"|'c'|:sym","|"), "width"=>split("0.5|automatic|2","|"), "fillto"=>split("0.5|automatic|[0.1,0.2,0.3,0.4]","|"), "qqline"=>split(":none|:identity|:fit|:fitrobust","|"), "glowwidth"=>["4"], "transform_marker"=>B, "whiskerwidth"=>split("0.5|10|0|:match_box|1","|"), "datalimits"=>split("(-Inf,Inf)|(0,5)|extrema","|"),
 "branch_shape"=>split(":box|:tree","|"), "argmode"=>split(":endpoint|:direction","|"), "diffuse"=>split("0.5|Vec3f(0.5)|(0.2,0.3,0.4)","|"), "specular"=>split("0.5|Vec3f(0.5)|(0.2,0.3,0.4)","|"), "shininess"=>["10","64f0"], "word_wrap_width"=>["20","-1"], "lineheight"=>["2","0.7"], "fontsize"=>split("20|9.5|[8,10,12,20]|24f0","|"), "placement"=>split(":above|:below|:left|:right","|"),
 "xmin"=>["0.2","[0.1,0.2,0.3,0.4]"], "xmax"=>["0.7","[0.7,0.8,0.9,1]"], "ymin"=>["0.2","[0.1,0.2,0.3,0.4]"], "ymax"=>["0.7","[0.7,0.8,0.9,1]"], "gap"=>["0","0.5"], "npoints"=>["50"], "bandwidth"=>["0.5","automatic"], "boundary"=>["(0,6)","automatic"], "medianlinewidth"=>["4"], "notch"=>B, "strokestyle"=>split(":dash|nothing","|"), "interpolate"=>B)
V["uv_transform"] = split(":rotr90|:flip_x|(:rotl90,:flip_y)|automatic|:transpose|I","|"); V["cycle"] = split("[:color]|nothing|[:color=>:patchcolor]|Cycle([:color,:linestyle];covary=true)","|")
skip = Set(split("transformation model inspectable inspector_label inspector_hover inspector_clear fxaa ssao overdraw transparency depth_shift rasterize clip_planes distancefield depthsorting enable_depth stroke_depth_shift background_visible material text_fxaa visible xautolimits yautolimits label"))
const MKX = CairoMakie.Makie
function pool(k, def)
    haskey(V, k) && return V[k]
    k == "nan_color" && return COL[1:4]
    occursin(r"color$", k) && return COL
    for (s, key) in (("linestyle","linestyle"),("font","font"),("fontsize","fontsize"),("colormap","colormap"),("colorrange","colorrange"),("colorscale","colorscale"),("align","align"),("marker","marker"),("markersize","markersize"),("rotation","rotation"),("offset","offset"),("orientation","orientation"),("linecap","linecap"),("joinstyle","joinstyle"),("bins","bins"),("labels","labels"),("space","space"))
        endswith(k, s) && return V[key]
    end
    def isa Bool && return B
    (def isa Number || occursin(r"width|size|radius|length|limit|density|scale|padding|gap", k)) && return NUM
    return String[]
end
Core.eval(W, :(using WasmMakie: Reverse, Categorical, Cycle, Cycled)); Core.eval(M, :(using CairoMakie.Makie: Reverse, Categorical, Cycle, Cycled)); Core.eval(M, :(using LinearAlgebra: I)); Core.eval(M, :(const Makie = CairoMakie.Makie)); Core.eval(W, :(using LinearAlgebra: I)); Core.eval(W, :(const Makie = WasmMakie))
fig(mod, d, call, kw) = Core.eval(mod, Meta.parse("let $D; f=Figure(size=(200,150)); ax=$(d == 3 ? "Axis3" : "Axis")(f[1,1]); $call$(occursin(';', call) ? "," : ";") $kw); f end"))
short(e) = replace(first(sprint(showerror, e), 130), "\n" => " ")

known = Tuple{Regex, Float64}[] # the case, and how much may differ in % (Inf: also an error)
for l in eachline(joinpath(@__DIR__, "values_known.txt"))
    (isempty(l) || startswith(l, '#')) && continue
    limit, rx = split(first(split(l, " # ")), ' '; limit = 2)
    push!(known, (Regex("^(?:" * strip(rx) * ")\$"), limit == "any" ? Inf : parse(Float64, limit)))
end
seen, compared, matched, excused = 0, 0, 0, 0
for (plots, mark) in ((P, ""), (P2, "+")), (name, d, call) in plots
    T = getfield(MKX, Symbol(name))
    for (k_, _) in sort(collect(MKX.documented_attributes(T).d); by = first)
        k = string(k_)
        k in skip && continue
        def = try
            MKX.lookup_default(MKX.Plot{getfield(MKX, Symbol(lowercase(name)))}, nothing, k_)
        catch
            nothing
        end
        for v in pool(k, def)
            case = "$name$d$mark $k=$v"
            occursin(only, case) || continue
            global seen += 1
            mod1(seen, np) == part || continue
            a = try
                MK.RGBf.(Base.invokelatest(CairoMakie.colorbuffer, fig(M, d, call, "$k=$v"); px_per_unit = 2))
            catch
                continue # not valid in Makie either
            end
            global compared += 1
            share = Inf
            line = try
                f = fig(W, d, call, "$k=$v")
                r = WasmMakie.RecordingCtx()
                r.dpr = 2.0
                Base.invokelatest(WasmMakie.render!, f, r)
                b = replay(r.commands, f.width, f.height)
                s, _ = image_difference(a, b)
                share = 100s
                if s > LIMIT_VALUES && !isempty(OUT)
                    file = joinpath(OUT, "$name$d$(mark)_$(k)_$(hash(v) % 9999).png")
                    MK.FileIO.save(file, hcat(a, fill(MK.RGBf(1, 0, 1), size(a, 1), 4), b))
                end
                s > LIMIT_VALUES ? "DIFF $case $(round(100s; digits = 1))%" : ""
            catch e
                "GAP  $case  $(short(e))"
            end
            if isempty(line)
                global matched += 1
            elseif any(q -> occursin(q[1], case) && share <= q[2], known)
                global excused += 1
                println("known ", line)
            else
                println(line)
            end
            flush(stdout)
        end
    end
end
println("DONE $compared compared, $matched match, $excused known, $(compared - matched - excused) new")
