# Figures for check_plots.jl; the code runs unchanged in CairoMakie and WasmMakie.

@case "lines_dash" lines!(ax, x, y; linestyle = :dash, linewidth = 3)
@case "lines_colors" lines!(ax, x, y; color = x, colormap = [:red, :blue], linewidth = 4)
@case "lines_cycle" for i in 1:3
    lines!(ax, x, y .+ i)
    scatter!(ax, x, y .- i)
end
@case "caps_fat" (for (k, c) in enumerate((:butt, :square, :round)); lines!(ax, [1, 2, 3], [k, k + 0.8, k]; linewidth = 30, linecap = c, joinstyle = (:miter, :round, :bevel)[k], color = (:black, 0.5)); end; xlims!(ax, 0, 4); ax)
@case "lines_cap" lines!(ax, x, y; linewidth = 12, linecap = :round, joinstyle = :round)
@case "linesegments" linesegments!(ax, 1:6, [1, 2, 2, 3, 1, 4]; color = 1:3, linewidth = [1, 1, 3, 3, 6, 6])
@case "scatter_sizes" scatter!(ax, x, y; markersize = 5 .+ 3 .* x, color = y, colormap = :plasma)
@case "scatter_stroke" scatter!(ax, x, y; marker = :star5, markersize = 25, strokewidth = 2, strokecolor = :red)
@case "scatter_wide" scatter!(ax, x, y; markersize = (30, 10), marker = :utriangle, rotation = 0.5)
@case "scatter_data" scatter!(ax, 1:4, 1:4; markersize = 0.5, markerspace = :data)
@case "scatter_markers" for (i, m) in enumerate([:circle, :rect, :utriangle, :dtriangle, :ltriangle, :rtriangle, :diamond, :cross, :xcross, :star4, :star5, :star6, :star8, :hexagon, :pentagon, :octagon, :hline, :vline])
    scatter!(ax, [i, i + 0.4], [1, 2]; marker = m, markersize = [20, 30], rotation = [0, 0.4])
end
@case "scatter_data_kinds" scatter!(ax, 1:3, 1:3; marker = [:star5, :utriangle, :hline], markersize = [(1, 0.4), (0.5, 0.5), (1, 1)], markerspace = :data)
@case "linestyles" for (i, s) in enumerate([:dash, :dot, :dashdot, :dashdotdot, (:dash, :dense), (:dot, :loose), (:dashdot, 1), (:dashdotdot, (1, 4))])
    lines!(ax, [0, 1], [i, i + 0.5]; linestyle = s, linewidth = 1 + i % 3)
end
@case "scatter_nan" scatter!(ax, 1:4, 1:4; color = [1, 2, NaN, 4], nan_color = :red, markersize = 30)
@case "scatter_clip" scatter!(ax, 1:4, 1:4; color = 1:4, colorrange = (2, 3), lowclip = :black, highclip = :red, markersize = 30)
@case "scatterlines" scatterlines!(ax, x, y; marker = :rect, markersize = 15, strokewidth = 1)
@case "scatterlines_mc" scatterlines!(ax, x, y; markercolor = :red)
@case "barplot" barplot!(ax, 1:4, [1, -2, 3, 4]; strokewidth = 2)
@case "barplot_labels" barplot!(ax, 1:4, [1, 2, 3, 4]; bar_labels = :y, flip_labels_at = 3.5, color_over_bar = :white)
@case "barplot_x_labels" barplot!(ax, 1:4, [1, 2, 3, 4]; bar_labels = ["a", "b", "c", "d"], direction = :x)
@case "barplot_dodge" barplot!(ax, [1, 1, 2, 2], [1, 2, 3, 4]; dodge = [1, 2, 1, 2], color = [1, 2, 1, 2])
@case "barplot_stack" barplot!(ax, [1, 1, 1, 2, 2, 2], [1, 2, -1, 3, -4, 1]; stack = [1, 2, 3, 3, 2, 1], color = [:red, :blue, :green, :red, :blue, :green])
@case "barplot_offset" barplot!(ax, 1:3, [1, 2, 3]; offset = [1, 0, 2], gap = 0, width = 0.7)
@case "barplot_fillto" barplot!(ax, 1:3, [1, 2, 3]; fillto = -1)
@case "waterfall" waterfall!(ax, 1:4, [1, -2, 3, 1])
@case "waterfall_final" waterfall!(ax, 1:4, [1, -2, 3, 1]; show_direction = true, show_final = true)
@case "waterfall_dodge" waterfall!(ax, [1, 1, 2, 2], [1, 2, -1, 1]; dodge = [1, 2, 1, 2])
@case "hist" hist!(ax, v; bins = 4)
@case "hist_pdf" hist!(ax, v; bins = [1, 2, 5, 10], normalization = :pdf, color = :values, strokewidth = 1)
@case "hist_weights" hist!(ax, v; bins = 5, weights = v, scale_to = 0.5, direction = :x)
@case "stephist" stephist!(ax, v; bins = 5)
@case "density" density!(ax, v; strokewidth = 2)
@case "density_y" density!(ax, v; direction = :y, strokewidth = 2, strokearound = true, offset = 1)
@case "density_color" density!(ax, v; color = :x, colormap = :plasma)
@case "band" band!(ax, x, y .- 1, y .+ 1)
@case "band_stroke" band!(ax, x, y .- 1, y .+ 1; strokewidth = 2, strokecolor = :red, direction = :y)
@case "density_color_y" density!(ax, v; color = :y, direction = :y)
@case "band_colors" band!(ax, x, y .- 1, y .+ 1; color = x)
@case "crossbar" crossbar!(ax, 1:3, [1, 2, 3], [0, 1, 2], [2, 3, 4])
@case "crossbar_notch" crossbar!(ax, 1:3, [1, 2, 3], [0, 1, 2], [2, 3, 4]; notchmin = [0.5, 1.5, 2.5], notchmax = [1.5, 2.5, 3.5], show_notch = true, strokewidth = 1)
@case "boxplot" boxplot!(ax, g, v)
@case "boxplot_full" boxplot!(ax, g, v; whiskerwidth = 0.5, strokewidth = 1, orientation = :horizontal, mediancolor = :white, range = 1)
@case "boxplot_colors" boxplot!(ax, g, v; color = g, show_notch = true, weights = v)
@case "boxplot_dodge" boxplot!(ax, [1, 1, 1, 1, 1, 1], [1, 2, 3, 4, 5, 7]; dodge = [1, 1, 1, 2, 2, 2])
@case "violin" violin!(ax, g, v)
@case "violin_median" violin!(ax, g, v; show_median = true, side = :left, scale = :count, strokewidth = 1)
@case "violin_split" violin!(ax, [1, 1, 1, 1, 1, 1], [1, 2, 3, 4, 5, 7]; side = [:left, :left, :left, :right, :right, :right], color = [:red, :red, :red, :blue, :blue, :blue], scale = :width)
@case "errorbars" errorbars!(ax, x, y, 0.2; whiskerwidth = 10)
@case "errorbars_x" errorbars!(ax, x, y, x ./ 10, x ./ 5; whiskerwidth = 8, direction = :x, color = x, linewidth = 3)
@case "rangebars" rangebars!(ax, x, y .- 1, y .+ 1; whiskerwidth = 10)
@case "stem" stem!(ax, x, y)
@case "stem_custom" stem!(ax, x, y; offset = 0.5, stemcolor = :red, trunkcolor = :black, color = :white, strokewidth = 1, stemwidth = 3)
@case "stairs" stairs!(ax, x, y)
@case "stairs_center" stairs!(ax, x, y; step = :center, linestyle = :dot, color = :red)
@case "hvlines" begin
    hlines!(ax, [1, 2]; xmin = [0.2, 0.0], xmax = [0.5, 0.8], linewidth = 3)
    vlines!(ax, [1, 2]; color = [:red, :blue])
end
@case "hvspan" begin
    vspan!(ax, [1, 2], [1.5, 2.5]; color = [:red, :blue], ymax = 0.5)
    hspan!(ax, 1, 2; strokewidth = 2)
end
@case "ablines" ablines!(ax, [0, 1], [1, 2]; color = [:red, :blue])
@case "pie" pie!(ax, [1, 2, 3])
@case "pie_donut" pie!(ax, 1, 2, [1, 2, 3]; inner_radius = 0.4, color = [:red, :green, :blue], offset_radius = [0, 0.1, 0.2], strokewidth = 3, strokecolor = :white)
@case "series" series!(ax, [1 2 3; 2 3 1; 3 1 2])
@case "series_markers" series!(ax, [1 2 3; 2 3 1; 3 1 2]; markersize = 15, color = [:red, :blue, :green])
@case "ecdfplot" ecdfplot!(ax, v)
@case "bracket" begin
    lines!(ax, 0:4, 0:4)
    bracket!(ax, 1, 1, 3, 2; text = "hello")
    bracket!(ax, 1, 1, 3, 2; text = "down", style = :square, orientation = :down, linewidth = 3)
end
@case "spy" spy!(ax, [1 0 2; 0 3 0; 0 0 1])
@case "spy_plain" spy!(ax, [1 0 2; 0 3 0; 0 0 1]; marker = :circle, color = :red, markersize = 0.5, framecolor = :blue)
@case "contour" contour!(ax, 0:0.3:3, 0:0.4:2.8, z)
@case "contour_levels" contour!(ax, z; levels = [0, 0.3, 0.6], color = [:red, :green, :blue], linewidth = 3)
@case "contour_labels" contour!(ax, z; labels = true, levels = 3)
@case "contourf" contourf!(ax, 0:0.3:3, 0:0.4:2.8, z)
@case "contourf_levels" contourf!(ax, z; levels = [-0.5, 0, 0.5], extendlow = :auto, extendhigh = :red)
@case "contourf_relative" contourf!(ax, z; levels = [0.2, 0.5, 0.6, 1.0], mode = :relative)
@case "contourf_colorbar" Colorbar(f[1, 2], contourf!(ax, z; levels = 6))
@case "contourf_colorbar_ends" Colorbar(f[2, 1], contourf!(ax, z; levels = [-0.5, 0, 0.6], extendlow = :auto, extendhigh = :red); vertical = false)
@case "qqnorm" qqnorm!(ax, v; qqline = :fitrobust)
@case "qqplot" qqplot!(ax, v, v .^ 2; qqline = :fit)
@case "arrows" arrows2d!(ax, x, y, y, x)
@case "arrows_tail" arrows2d!(ax, 1:3, 1:3, [1, 1, 1], [1, -1, 0]; taillength = 8, shaftwidth = 6, tipcolor = :red, tailcolor = :blue, align = :center)
@case "arrows_small" arrows2d!(ax, 1:3, 1:3, [0.1, 0.2, 0.3], [0.1, 0.0, 0.0]; color = [1, 2, 3])
@case "arrows_norm" arrows2d!(ax, 0:3, 0:3, (p) -> (p[2] + 0.5, -p[1]); normalize = true, lengthscale = 0.5)
@case "heatmap" heatmap!(ax, z)
@case "heatmap_clip" heatmap!(ax, z; lowclip = :red, highclip = :black, colorrange = (-0.5, 0.5))
@case "heatmap_log" heatmap!(ax, abs.(z) .+ 0.1; colorscale = log10)
@case "heatmap_smooth" heatmap!(ax, z; interpolate = true)
@case "heatmap_uneven" heatmap!(ax, [0, 1, 3], [0, 2, 3], [1 2; NaN 4]; nan_color = :red)
@case "image" image!(ax, z)
@case "poly" poly!(ax, [(0, 0), (2, 0), (1, 2)]; strokewidth = 3, linestyle = :dash)
@case "poly_colors" poly!(ax, [Rect2f(0, 0, 1, 1), Rect2f(2, 1, 1, 1)]; color = [1, 2], strokewidth = 1)
@case "text" text!(ax, [1, 2], [1, 2]; text = ["left", "two\nlines"], align = (:center, :top), color = [:red, :blue], fontsize = [10, 30])
@case "text_rotated" text!(ax, [1, 2], [1, 2]; text = ["ag", "Rot"], align = (:right, :center), rotation = 0.5, offset = (10, 5), fontsize = 20)
@case "text_align" text!(ax, [1, 2, 3], [1, 1, 1]; text = ["gb", "gt", "gn"], align = [(:left, :bottom), (:left, :top), (:left, :baseline)], fontsize = 24)
@case "legend_kinds" begin
    scatterlines!(ax, x, y; label = "scatterlines")
    stem!(ax, x, y .+ 1; label = "stem")
    band!(ax, x, y, y .+ 1; label = "band")
    boxplot!(ax, g, v; label = "box")
    axislegend(ax)
end
@case "autolimits" begin
    lines!(ax, x, y)
    lines!(ax, 10 .* x, y; xautolimits = false)
    scatter!(ax, x, 5 .* y; visible = false)
end
@case "bar_log" begin
    logax = Axis(f[1, 2]; yscale = log10)
    barplot!(logax, 1:3, [1, 10, 100])
end

@case "arc" arc!(ax, Point2f(1, 2), 0.3, 0.2, 4; linewidth = 3)
@case "streamplot" streamplot!(ax, p -> Point2(p[2], 4p[1]), -2 .. 2, -2 .. 2)
@case "streamplot_options" streamplot!(ax, (u, w) -> Point2(-u + w, u * w - 1), -1.5 .. 1.5, -1 .. 2; gridsize = (12, 20), colormap = :magma, arrow_size = 10, density = 0.7, linewidth = 2, stepsize = 0.05)
@case "hexbin" hexbin!(ax, [sin(k) + 0.3cos(3k) for k in 1:400], [cos(1.3k) for k in 1:400]; bins = 10)
@case "hexbin_cell" hexbin!(ax, [sin(k) for k in 1:200], [cos(1.3k) for k in 1:200]; cellsize = (0.3, 0.4), threshold = 0, strokewidth = 1, colormap = :plasma)
@case "hexbin_log" begin
    lax = Axis(f[1, 2]; xscale = log10)
    hexbin!(lax, [10.0^sin(k) for k in 1:300], [cos(1.3k) for k in 1:300]; bins = (8, 6))
end
@case "dendrogram" dendrogram!(ax, [1, 2, 3, 4, 5], [0, 0, 0, 0, 0], [(1, 2), (3, 4), (6, 5), (7, 8)])
@case "dendrogram_groups" dendrogram!(ax, [1, 2, 3, 4, 5], [0, 0, 0, 0, 0], [(1, 2), (3, 4), (6, 5), (7, 8)]; groups = [1, 1, 2, 2, 1], colormap = [:red, :blue], ungrouped_color = :black, branch_shape = :tree, rotation = :right, linewidth = 3)
@case "tricontourf" tricontourf!(ax, u1, u2, sin.(6u1) .* cos.(5u2))
@case "tricontourf_levels" tricontourf!(ax, u1, u2, sin.(6u1) .* cos.(5u2); levels = [-0.6, -0.2, 0, 0.5], extendlow = :auto, extendhigh = :red, colormap = :plasma)
@case "tricontourf_given" tricontourf!(ax, [0, 1, 1, 0, 0.5], [0, 0, 1, 1, 0.5], [0, 1, 0, 1, 2]; triangulation = [1 2 3 4; 2 3 4 1; 5 5 5 5], levels = 5)
@case "tricontour" tricontour!(ax, u1, u2, sin.(6u1) .* cos.(5u2); linewidth = 2)
@case "tricontour_color" tricontour!(ax, u1, u2, sin.(6u1) .* cos.(5u2); levels = [-0.5, 0.2, 0.4], color = :black)
@case "triplot" triplot!(ax, u1, u2)
@case "triplot_all" triplot!(ax, u1, u2; show_points = true, show_convex_hull = true, triangle_color = (:orange, 0.4), markersize = 12, markercolor = :green, strokecolor = :blue)
@case "triplot_ghost" triplot!(ax, u1, u2; show_ghost_edges = true, ghost_edge_linewidth = 2, strokewidth = 2)
@case "voronoiplot" voronoiplot!(ax, u1, u2)
@case "voronoiplot_color" voronoiplot!(ax, u1, u2; color = u1, colormap = :plasma, show_generators = false, strokewidth = 3, unbounded_edge_extension_factor = 0.5)
@case "voronoiplot_circle" voronoiplot!(ax, u1, u2; clip = Circle(Point2f(0.5, 0.5), 0.8), markersize = 4)
@case "voronoiplot_smooth" voronoiplot!(ax, u1, u2; smooth = true)
@case "voronoiplot_smooth_long" voronoiplot!(ax, [sin(37k^2) for k in 1:30], [cos(23k^2) for k in 1:30]; smooth = true)
@case "rainclouds" rainclouds!(ax, g, v; jitter_width = 0)
@case "rainclouds_names" (rainclouds!(ax, ["a", "a", "a", "a", "b", "b", "b", "b", "b"], v; jitter_width = 0, side = :right, orientation = :horizontal, clouds = hist, hist_bins = 6, markersize = 8, color = :orange); ax.yticks = (1:2, ["a", "b"]))
@case "rainclouds_bare" rainclouds!(ax, g, v; jitter_width = 0, clouds = nothing, plot_boxplots = false, markersize = 10)
@case "poly_shapes" begin
    poly!(ax, Circle(Point2f(1, 1), 1); color = :orange)
    poly!(ax, Polygon(Point2f[(3, 0), (5, 0), (5, 2), (3, 2)], [Point2f[(3.5, 0.5), (4.5, 0.5), (4, 1.5)]]); strokewidth = 2)
    lines!(ax, Point2f[(0, 3), (5, 4)])
    scatter!(ax, Point2f[(1, 3), (4, 3)])
end

@case "rich_text" begin
    text!(ax, 0, 0; text = rich("H", subscript("2"), "O ", rich("red"; color = :red, font = :bold), superscript("x", superscript("y"))), fontsize = 24)
    text!(ax, 0, 1; text = rich("A", subsup("i", "long"), "B", left_subsup("6", "12"), "C"; color = :blue), fontsize = 20, align = (:center, :center))
    text!(ax, 1, 1; text = rich("two\nlines ", rich("big"; fontsize = 30, offset = (0.2, 0.1))), rotation = 0.5, align = (:right, :top))
    limits!(ax, -1, 2, -1, 2)
end
@case "rich_labels" begin
    ax.title = rich("Title ", rich("bold"; font = :bold_italic, color = :green)); ax.xlabel = rich("m s", superscript("-1")); ax.ylabel = rich("CO", subscript("2"))
    lines!(ax, x, y; label = rich("a", subscript("1"))); axislegend(ax); ax.xticks = ([1, 3], [rich("p", superscript("2")), rich("q")])
    Label(f[2, 1], rich("one ", rich("two"; color = :red)))
end

@case "bezier_markers" begin
    heart = BezierPath("M 0 6 C 0 -2 10 -2 10 6 c 0 6 -10 10 -10 14 C 0 16 -10 12 -10 6 S 0 -2 0 6 z"; fit = true, flipy = true)
    scatter!(ax, [1, 2, 3], [1, 2, 1]; marker = heart, markersize = [30, 40, 50], color = :red, strokewidth = 2)
    scatter!(ax, [1, 2, 3], [2, 1, 2]; marker = BezierPath([MoveTo(0, 0), LineTo(0.5, 0), EllipticalArc(0, 0, 0.5, 0.5, 0, 0, 4), ClosePath()]), markersize = 40, rotation = 0.6)
    scatter!(ax, [1.5, 2.5], [1.5, 1.5]; marker = Polygon(Point2f[(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)], [Point2f[(-0.2, -0.2), (0.2, -0.2), (0, 0.3)]]), markersize = 40, color = :green)
    scatter!(ax, [1.5], [1]; marker = Circle, markersize = 30)
    scatter!(ax, [2.5], [1]; marker = Rect, markersize = 30)
    limits!(ax, 0, 4, 0, 3)
end
@case "bezier_plots" begin
    p = BezierPath([MoveTo(0, 0), CurveTo(1, 3, 3, 3, 4, 0), EllipticalArc(3, 0, 1, 1, 0, 0, -3.14159), ClosePath()])
    poly!(ax, p; color = (:blue, 0.3), strokewidth = 2)
    lines!(ax, BezierPath("M0,3 Q1,5 2,3"); linewidth = 4)
end
@case "char_markers" scatter!(ax, [1, 2, 3, 4], [1, 2, 1, 2]; marker = ['a', 'g', 'X', '+'], markersize = 40)
@case "char_marker" scatter!(ax, [1, 2, 3, 4], [1, 2, 1, 2]; marker = 'j', markersize = 40, rotation = 0.5, color = :red)

@case "text_blocks" begin
    text!(ax, 1, 1; text = "one\nlonger line\nx", justification = :right, align = (:center, :center), lineheight = 1.4)
    text!(ax, 2, 1; text = "some words that wrap around", word_wrap_width = 60, align = (0.3, 0.7), rotation = 0.3)
    limits!(ax, 0, 3, 0, 2)
end
@case "textlabel" begin
    lines!(ax, x, y)
    textlabel!(ax, Point2f[(1, 0), (4, 0.5)]; text = ["first", "second\nline"])
    textlabel!(ax, 3, -0.5; text = "blue", background_color = (:blue, 0.3), strokecolor = :red, strokewidth = 3, padding = (10, 4, 2, 8), cornerradius = 0, text_color = :white, fontsize = 20, text_rotation = 0.4)
    scatter!(ax, [1.0], [0.0]; markersize = 40)
end
@case "textlabel_shapes" begin
    textlabel!(ax, Point2f(1, 1), "circle"; shape = Circle(Point2f(0.5, 0.5), 0.5), keep_aspect = true)
    textlabel!(ax, Point2f(2, 1), "wide"; shape = Circle(Point2f(0), 1), shape_limits = Rect2f(-0.7, -0.7, 1.4, 1.4), offset = (0, 40))
    limits!(ax, 0, 3, 0, 2)
end
@case "tooltip" begin
    scatter!(ax, x, y)
    tooltip!(ax, 1, 0.84, "above\nleft"); tooltip!(ax, Point2f(3, 0.14), "right"; placement = :right, backgroundcolor = :lightblue, align = 0.8)
    tooltip!(ax, 2, 0.9; text = "below", placement = :below, outline_linewidth = 3, triangle_size = 14, textcolor = :red); tooltip!(ax, 4, -0.75, "left"; placement = :left, offset = 0)
end
@case "annotation" begin
    annotation!(ax, -120, 0, 0, 0; text = "Line()", style = Ann.Styles.Line())
    annotation!(ax, -120, 20, 0, -1; text = "arrow", style = Ann.Styles.LineArrow())
    annotation!(ax, -120, -20, 0, -2; text = "head", style = Ann.Styles.LineArrow(head = Ann.Arrows.Head(notch = 0.3, length = 14)), color = :red)
    annotation!(ax, 120, 0, 0, -3; text = "tail", style = Ann.Styles.LineArrow(tail = Ann.Arrows.Line(length = 20)), linewidth = 2)
    limits!(ax, -1, 1, -4, 1)
end
@case "annotation_paths" begin
    annotation!(ax, -120, 0, 0, 0; text = "arc", path = Ann.Paths.Arc(0.3), style = Ann.Styles.LineArrow())
    annotation!(ax, -120, 30, 0, -1; text = "corner", path = Ann.Paths.Corner())
    annotation!(ax, 0.7, 0.5, 0, -2; text = "data", path = Ann.Paths.Arc(height = -0.5), labelspace = :data, style = Ann.Styles.LineArrow(head = Ann.Arrows.Head()))
    annotation!(ax, -0.5, -3, 0.5, -3; text = "", labelspace = :data, style = Ann.Styles.WithText(Ann.Styles.LineArrow(); text = "along", fontsize = 14))
    limits!(ax, -1, 1, -4, 1)
end
@case "annotation_auto" begin
    scatter!(ax, u1[1:12], u2[1:12]); annotation!(ax, u1[1:12], u2[1:12]; text = ["point $i" for i in 1:12])
end
@case "pathtext" begin
    bp = BezierPath([MoveTo(0, 0), CurveTo(1, 3, 3, 3, 4, 0)])
    lines!(ax, bp; color = (:gray, 0.4)); pathtext!(ax, bp; text = "plain string", fontsize = 20, align = (:left, :bottom))
    pathtext!(ax, bp; text = rich("Rich", rich("Text"; color = :red, font = :bold)), fontsize = 20, align = (:right, :top))
    pathtext!(ax, Point2f[(0, -1), (2, -0.5), (4, -1)]; text = "along a bent line, offset", offset = 5, align = (:center, :baseline))
end

@case "functions" begin
    lines!(ax, 0 .. 6, a -> sin(a^2)); scatter!(ax, 0 .. 3, sqrt); lines!(ax, 1 .. 5, [3, 1, 2]); band!(ax, 0 .. 5, a -> (cos(a) - 3) .. (cos(a) - 2))
end
@case "plot_auto" begin
    plot!(ax, [1 2; 3 4; 5 6]); plot!(ax, [1, 2, 3], [1, 2, 1]);
    tightlimits!(ax, Left(), Bottom()); ax.xlabel = "x"
end

# ── 3D ──
@case3 "d3_meshscatter" meshscatter!(ax, [1, 2, 3], [1, 3, 2], [1, 2, 3]; markersize = [0.2, 0.3, 0.4], color = [1, 2, 3])
@case3 "d3_clipped" scatter!(ax, 1:3, 1:3, 1:3; markersize = 4, markerspace = :data)
@case3 "d3_unstretched" (meshscatter!(ax, [2, 5, 8], [1, 1.5, 2], [2, 5, 8]; markersize = 0.1, transform_marker = false, color = [:red, :green, :blue]); limits!(ax, 0, 10, 0, 3, 0, 10))
@case "qq_faded" qqplot!(ax, [1.0, 2, 4, 2, 3, 5], [1.0, 3, 2, 4]; qqline = :fit, alpha = 0.4, linewidth = 6, markersize = 20)
@case3 "d3_boxes" meshscatter!(ax, [1, 2, 3], [1, 3, 2], [1, 2, 3]; marker = Rect3f(-0.5, -0.5, -0.5, 1, 1, 1), markersize = Vec3f(0.5, 0.5, 1), rotation = 0.4)
@case3 "d3_arrows" arrows3d!(ax, Point3f[(0, 0, 0), (1, 0, 0), (0, 1, 1)], Vec3f[(1, 0, 0), (0, 1, 1), (1, 1, -1)]; tipcolor = [:red, :green, :blue])
@case3 "d3_arrows_scaled" arrows3d!(ax, [0, 1], [0, 0], [0, 0], [0, 0], [0, 1], [1, 1]; markerscale = 1, normalize = true, color = [1, 2], taillength = 0.2)
@case3 "d3_voxels" voxels!(ax, [i + j + k > 7 ? NaN : i * j * 1.0 for i in 1:4, j in 1:4, k in 1:4])
@case3 "d3_voxels_gap" voxels!(ax, 0 .. 2, 0 .. 1, 0 .. 1, [i * j - k for i in 1:3, j in 1:3, k in 1:3]; gap = 0.05, is_air = q -> q == 0, colormap = :magma)
@case3 "d3_volumeslices" volumeslices!(ax, 1:5, 1:6, 1:7, [sin(i) * cos(j) + 0.2k for i in 1:5, j in 1:6, k in 1:7]; xy_index = 3, xz_index = 4, yz_index = 2)
@case3 "d3_contour" contour3d!(ax, 0:0.3:3, 0:0.4:3, z; levels = 8, linewidth = 2)
@case3 "d3_streamplot" streamplot!(ax, q -> Point3f(q[2], -q[1], 0.5), -1 .. 1, -1 .. 1, -1 .. 1; gridsize = (5, 5, 5), stepsize = 0.05)
@case3 "d3_points" (scatter!(ax, Point3f[(0, 0, 0), (1, 2, 3)]); lines!(ax, Point3f[(0, 0, 0), (1, 2, 3), (1, 0, 0)]))

@case "delete" (a = lines!(ax, x, 5y); scatter!(ax, x, y); delete!(ax, a); b = Axis(f[1, 2]); delete!(b))

@case3 "d3_clip" begin
    surface!(ax, 0:0.3:3, 0:0.4:3, z); lines!(ax, [0, 3], [0, 3], [-1, 1]; linewidth = 3); scatter!(ax, [1, 2], [1, 2], [0, 3])
    limits!(ax, 0.5, 2, 0, 2, -0.5, 0.5)
end

@case "trim" (scatter!(ax, x, y); b = Axis(f[1, 2]); Axis(f[1, 3]); delete!(b); trim!(f.layout))
@case "swap" (scatter!(ax, x, y); b = Axis(f[1, 2]); lines!(b, x, 2y); swap!(ax, b))
@case3 "d3_cycle" (scatter!(ax, [1, 2], [1, 2], [1, 2]); scatter!(ax, [1, 2], [2, 1], [1, 2]); lines!(ax, [1, 2], [2, 2], [1, 2]); lines!(ax, [1, 2], [1, 1], [1, 2]))

@case "latex_labels" begin
    ax.title = L"\exp\left(-\frac{(x-\mu)^2}{2\sigma^2}\right)"; ax.xlabel = L"x_1^2 + \sqrt{y}"; ax.ylabel = L"\int_0^\infty f(t)\,dt"
    lines!(ax, x, y; label = L"\alpha = 1"); lines!(ax, x, 2y; label = L"\frac{a}{b}"); axislegend(ax)
end
@case "latex_ticks" (scatter!(ax, x, y); ax.xticks = ([0, 2, 4], [L"0", L"\pi/2", L"\pi"]); ax.yticks = ([-1, 0, 1], [L"-1", L"y_0", L"+1"]))
@case "latex_text" begin
    limits!(ax, 0, 10, 0, 10)
    for (i, a) in enumerate((:left, :center, :right)), (j, b) in enumerate((:top, :center, :bottom, :baseline))
        text!(ax, 3i - 1, 2.2j; text = L"\sum_{i=0}^n \frac{x_i}{2}", align = (a, b), fontsize = 13); scatter!(ax, 3i - 1, 2.2j; color = :red, markersize = 4)
    end
    text!(ax, 1, 5; text = L"\mathcal{L}\,\mathbb{R}^n", rotation = 0.8, color = :blue, fontsize = 24)
end
@case "latex_blocks" begin
    hm = heatmap!(ax, reshape(1.0:16, 4, 4)); Colorbar(f[1, 2], hm; label = L"\rho\;[\mathrm{kg}/\mathrm{m}^3]"); Label(f[0, 1:2], L"\text{Title } \hat{x} \times \vec{v}"; fontsize = 22)
end
@case "latex_mixed" (scatter!(ax, x, y); ax.title = L"The value $x = 3$ is small"; ax.xlabel = L"%$(1 + 1)x + \mathcal{F}")

# ── PolarAxis ────────────────────────────────────────────────────────────────
@casep "polar_empty" () begin end
@casep "polar_lines" (title = "Title",) lines!(ax, 0:0.1:10, 0:0.1:10)
@casep "polar_scatter" () (scatterlines!(ax, x, 1 .+ x); scatter!(ax, x, x; markersize = 20))
@casep "polar_sector" (thetalimits = (0.2, 1.4), title = "sector", titlealign = :left) lines!(ax, 0.2:0.01:1.4, 3 .+ sin.(20 .* (0.2:0.01:1.4)))
@casep "polar_auto" (thetalimits = (nothing, nothing), rlimits = (nothing, nothing), rminorgridvisible = true, thetaminorgridvisible = true) scatter!(ax, [2.0, 3.0, 3.5], [4.0, 6, 9])
@casep "polar_dir" (direction = -1, theta_0 = -pi / 2, rlimits = (1, 6), radius_at_origin = 0) lines!(ax, x, 1 .+ x)
@casep "polar_ticks" (rticksvisible = true, thetaticksvisible = true, rminorticksvisible = true, thetaminorticksvisible = true, thetatickalign = 0.5, rticksize = 9, thetaticksize = 12, thetatickcolor = :red, rtickangle = 0.5) lines!(ax, x, x)
@casep "polar_mirror" (rticksmirrored = true, thetaticksmirrored = true, rticksvisible = true, thetaticksvisible = true, thetalimits = (0, pi / 2), rlimits = (2, 8), radius_at_origin = 0) lines!(ax, x, 1 .+ x)
@casep "polar_radial" (rticklabelrotation = :radial, thetalimits = (0.5, 3.0)) lines!(ax, x, x)
@casep "polar_turn" (rticklabelrotation = 0.4, rtickangle = 1.0, thetaticks = ([0, 1, 2.5], ["zero", "one", "two and a half"]), rticks = [1, 3, 5]) lines!(ax, x, x)
@casep "polar_grid" (gridz = 100, rgridcolor = :red, rgridwidth = 2, thetagridstyle = :dash, spinewidth = 3, spinecolor = :blue, spinestyle = :dash, backgroundcolor = :gray90) band!(ax, x, 0 .* x, x)
@casep "polar_swap" (theta_as_x = false,) scatterlines!(ax, x, x)
@casep "polar_band" () (band!(ax, 0:0.1:3, fill(1.0, 31), fill(3.0, 31)); density!(ax, v))
@casep "polar_poly" () (poly!(ax, [(0.3, 1), (2.3, 1), (2.3, 4), (0.3, 4)]; strokewidth = 2); errorbars!(ax, x, x, 0.4; whiskerwidth = 8))
@casep "polar_contourf" () contourf!(ax, range(0, 2pi, 40), range(0, 4, 12), [sin(3a) * r for a in range(0, 2pi, 40), r in range(0, 4, 12)])
@casep "polar_contour" () contour!(ax, range(0, 2pi, 40), range(0, 4, 12), [sin(3a) * r for a in range(0, 2pi, 40), r in range(0, 4, 12)])
@casep "polar_surface" () surface!(ax, range(0, 2pi, 60), range(0, 4, 12), zeros(60, 12); color = [sin(3a) * r for a in range(0, 2pi, 60), r in range(0, 4, 12)], shading = NoShading)
@casep "polar_marks" () (arrows2d!(ax, [0.5, 2], [1, 2], [0.5, 0.5], [1, 1]); text!(ax, [3, 5], [2, 3]; text = ["one", "two"]); stem!(ax, x, x))
@casep "polar_labels" (rticklabelstrokewidth = 3, thetaticklabelstrokewidth = 1, thetaticklabelstrokecolor = :red, rticklabelsize = 18, thetaticklabelsize = 20, thetaticklabelcolor = :blue) band!(ax, x, 0 .* x, x)
@casep "polar_hidden" () (lines!(ax, x, x); hidedecorations!(ax; grid = false); hidespines!(ax))
@casep "polar_limits" () (lines!(ax, x, x); rlims!(ax, 1, 4); thetalims!(ax, 0, 2))
@case "polar_theme" with_theme(theme_dark()) do
    f = Figure(size = (400, 300)); lines!(PolarAxis(f[1, 1]; title = "dark"), x, x)
end
@case "polar_grid_mix" (lines!(ax, x, y); b = PolarAxis(f[1, 2]; title = "b"); lines!(b, x, x); Label(f[0, :], "all"); Colorbar(f[1, 3]))
@case "text_outline" text!(ax, [1, 2], [1, 1]; text = ["Outline", "Glow"], fontsize = 40, color = :white, strokewidth = 2, strokecolor = :red)
@case "text_glow" text!(ax, 1, 1; text = "Glow", fontsize = 40, color = :white, glowwidth = 4, glowcolor = :blue)

# Sliders, buttons and other interactive blocks, as CairoMakie draws them.
@case "widget_slider" (Slider(f[2, 1]); Slider(f[3, 1]; range = 0:5, startvalue = 3.2, linewidth = 20, color_active = :red);
    Slider(f[1, 2]; horizontal = false, startvalue = 7, color_inactive = :orange); s = Slider(f[4, 1]; height = 30, width = 200, halign = :left); set_close_to!(s, 9))
@case "widget_interval" (IntervalSlider(f[2, 1]; startvalues = (2, 5)); IntervalSlider(f[3, 1]); IntervalSlider(f[1, 2]; horizontal = false, range = 1:10, startvalues = (4, 8), linewidth = 16))
@case "widget_slidergrid" (sg = SliderGrid(f[2, 1], (label = "Voltage", range = 0:0.1:10, format = "{:.1f} V", startvalue = 5.3), (label = "I", range = 0:20, format = x -> string(x, " A")), (range = 0:0.01:1, startvalue = 0.123)))
@case "widget_slidergrid_layout" (sg = SliderGrid(f[2, 1], (label = "a", range = 0:100, startvalue = 20, color_active = :green), (label = "both", range = 1:9, type = IntervalSlider, startvalues = (3, 5)); width = 250, halign = :right, value_column_width = 60))
@case "widget_toggle" (Toggle(f[1, 2]); Toggle(f[1, 3]; active = true); Toggle(f[1, 4]; orientation = :vertical, active = true, length = 60);
    Toggle(f[2, 1]; orientation = pi / 4, markersize = 30, length = 80, buttoncolor = :red); Toggle(f[2, 2]; orientation = 3pi / 4, active = true, rimfraction = 0.1))
@case "widget_button" (Button(f[1, 2]); Button(f[2, 1]; label = "Run it\nnow", tellwidth = false, buttoncolor = :steelblue, labelcolor = :white, cornerradius = 12, font = :bold);
    Button(f[2, 2]; label = "x", strokecolor = :red, strokewidth = 4, padding = (20, 5, 10, 1), fontsize = 25))
@case "widget_checkbox" (Checkbox(f[1, 2]); Checkbox(f[1, 3]; checked = true); Checkbox(f[2, 1]; checked = true, size = 60, roundness = 0.5, checkmark = 'x', checkmarksize = 0.6); Checkbox(f[2, 2]; size = 40, checked = true, checkboxcolor_checked = :green))
@case "widget_menu" (Menu(f[2, 1]; options = ["one", "two", "three"], default = "two"); Menu(f[3, 1]; options = [("a", 1), ("b", 2)], default = nothing, width = 150, textcolor = :blue, dropdown_arrow_size = 20); Menu(f[4, 1]; options = zip(["x", "y"], [sin, cos]), fontsize = 25))
@case "widget_menu_open" (m = Menu(f[0, 1]; options = ["one", "two", "three", "four"], default = "two", searchable = false); m.is_open = true)
@case "widget_menu_up" (m = Menu(f[2, 1]; options = ["one", "two", "three"], width = 100, searchable = false, cell_color_inactive_even = :pink); m.is_open = true)
@case "widget_textbox" (Textbox(f[2, 1]); Textbox(f[3, 1]; stored_string = "stored text", width = 60); Textbox(f[1, 2]; displayed_string = "shown", boxcolor = :lightyellow, borderwidth = 3, cornerradius = 0, fontsize = 20); Textbox(f[4, 1]; placeholder = "Name", width = 200, textpadding = (20, 1, 2, 12), bordercolor = :red))
@case "widget_theme" with_theme(Theme(Slider = (linewidth = 20, color_active = :red), Button = (padding = (30, 30, 2, 2), buttoncolor = :gold, font = :bold), Toggle = (length = 50,), fontsize = 20, textcolor = :purple)) do
    f = Figure(size = (400, 300)); Slider(f[1, 1]); Button(f[2, 1]); Toggle(f[3, 1]); f
end

# Attributes of Axis3.
@case3 "axis3_labels" (ax.xtickformat = "{:.1f}m"; ax.xlabelrotation = 0; ax.ylabelalign = (:left, :center); ax.zlabelfont = :bold; ax.zticklabelfont = :italic; ax.xticklabelfont = :bold; ax.title = "Left"; ax.titlealign = :left; ax.titlefont = :regular; ax.titlesize = 30; scatter!(ax, 1:3, 1:3, 1:3))
@case3 "axis3_ticks" (ax.xticks = ([1, 2], ["one", "two"]); ax.yticks = 0:0.5:4; ax.zticksvisible = false; ax.zticklabelpad = 20; ax.xticksize = 15; ax.xtickcolor = :red; scatter!(ax, 1:3, 1:3, 1:3))
@case3 "axis3_free" (ax.viewmode = :free; ax.axis_offset = (0.3, -0.2); ax.zoom_mult = 1.5; ax.perspectiveness = 0.4; scatter!(ax, 1:3, 1:3, 1:3))
@case3 "axis3_clip_decorations" (ax.clip_decorations = true; ax.protrusions = 15; scatter!(ax, 1:3, 1:3, 1:3))
@case3 "axis3_size" (ax.width = 150; ax.height = Relative(0.7); ax.halign = :left; ax.alignmode = Outside(10); ax.xspinecolor_1 = :red; ax.front_spines = true; scatter!(ax, 1:3, 1:3, 1:3); hidezdecorations!(ax; grid = false))
@case3 "axis3_limits" (xlims!(ax, 5, 0); zlims!(ax, nothing, 4); ax.yautolimitmargin = (0.0, 0.5); scatter!(ax, 1:3, 1:3, 1:3))
@case "axis3_theme" with_theme(Theme(Axis3 = (xgridcolor = :red, azimuth = 0.3, zlabel = "height"), palette = (color = [:purple, :orange],), fontsize = 10)) do
    f = Figure(size = (400, 300)); a = Axis3(f[1, 1]); lines!(a, 1:3, 1:3, 1:3); lines!(a, 1:3, 1:3, [2, 2, 2]); f
end
@case "axis3_dark" with_theme(theme_dark()) do
    f = Figure(size = (400, 300)); a = Axis3(f[1, 1]; title = "dark"); lines!(a, 1:3, 1:3, 1:3); f
end
@case "limits_reversed" (f = Figure(size = (400, 300)); a = Axis(f[1, 1]); lines!(a, 1:5, [1, 3, 2, 5, 4]); xlims!(a, 5, 0); f)

# Intervals and functions in place of coordinates and matrices.
@case "autolimitaspect" (f = Figure(size = (700, 500)); t = range(0, 2pi, 60);
    a = Axis(f[1, 1:2]; autolimitaspect = 1); lines!(a, cos.(t), sin.(t)); b = Axis(f[2, 1]; autolimitaspect = 2, xautolimitmargin = (0.0, 0.1)); scatter!(b, 1:10, 1:10);
    c = Axis(f[2, 2]; autolimitaspect = 1, aspect = 1, title = "square"); lines!(c, 100 .* cos.(t), 3000 .* sin.(t)); f)
@case "side_labels" (f = Figure(size = (600, 450));
    for (k, (i, j)) in enumerate([(1, 1), (1, 2), (2, 1), (2, 2)]); a = Axis(f[i, j]; title = "axis $k", ylabel = "y"); lines!(a, 1:3, [k, 1, 2]);
    Label(f[i, j, TopLeft()], string('A' + k - 1); fontsize = 26, font = :bold, padding = (0, 5, 5, 0), halign = :right); end;
    Label(f[1, :, Top()], "over the row"; padding = (0, 0, 30, 0)); Label(f[1:2, 2, Right()], "right side"; rotation = pi / 2, padding = (10, 0, 0, 0)); Label(f[2, 1, BottomRight()], "x"); f)
@case "assigned_blocks" (f = Figure(size = (600, 450)); a = f[1, 1] = Axis(f; title = "later"); h = heatmap!(a, [i * j for i in 1:4, j in 1:3]);
    f[1, 2] = Colorbar(f, h); f[2, 1:2] = hgrid!(Label(f, "left"), Label(f, "right"; tellwidth = false)); f[3, 1] = vgrid!(Label(f, "up"), Label(f, "down")); f[1, 1, Top()] = Label(f, "top side"); f)
@case "inset_bbox" (f = Figure(size = (500, 400)); lines(f[1, 1], 1:10); b = Axis(f; bbox = BBox(100, 250, 220, 350), backgroundcolor = :white); scatter!(b, 1:3, 1:3); f)
@case "sub_positions" (f = Figure(size = (500, 400)); lines(f[1, 1][1, 1], 1:10); scatter(f[1, 1][1, 2], 1:10); lines(f[2, 1][1, 1], 3:6); Label(f[2, 1][1, 2], "ab"; rotation = pi / 2); f)
@case "limit_intervals" (f = Figure(size = (500, 300)); lines!(Axis(f[1, 1]; limits = (0 .. 5, nothing)), 1:10); scatter!(Axis3(f[1, 2]; limits = (0 .. 5, (1, 7), nothing)), 1:4, 1:4, 1:4); f)
@case "move_order" (f = Figure(size = (500, 300)); a = Axis(f[1, 1]); p = scatter!(a, 1:5, 1:5; markersize = 40, color = :red); lines!(a, 1:5, 5:-1:1; linewidth = 20);
    q = lines!(a, 1:5, 1:5; linewidth = 10); translate!(p, 0, 0, 5); translate!(q, 0, 0, -1); f)
@case "move_shift" (f = Figure(size = (600, 300)); a = Axis(f[1, 1]); p = lines!(a, 1:5, 1:5); q = barplot!(a, 1:3, 1:3); translate!(q, 4, 1, 0); scale!(q, 1, 2);
    b = Axis(f[1, 2]; yscale = log10); r = scatter!(b, 1:5, 10.0 .^ (1:5)); lines!(b, 1:5, 10.0 .^ (1:5)); translate!(r, 0, 1, 0); f)
@case "move_turn" (f = Figure(size = (600, 300)); a = Axis(f[1, 1]; aspect = DataAspect()); p = poly!(a, Rect2f(0, 0, 3, 1); color = :orange, strokewidth = 2); q = poly!(a, Point2f[(0, 0), (3, 0), (3, 1), (0, 1)]; color = (:blue, 0.4)); rotate!(q, pi / 6);
    b = Axis(f[1, 2]); l = lines!(b, 1:5, [1, 3, 2, 4, 1]; linestyle = :dash); lines!(b, 1:5, [1, 3, 2, 4, 1]); origin!(l, 3, 2, 0); rotate!(l, pi / 2); s = scatter!(b, 1:5, 1:5); rotate!(s, -0.3); f)
@case "d3_shapes" (f = Figure(size = (700, 350)); a = Axis3(f[1, 1]; aspect = :data); mesh!(a, Rect3f(0, 0, 0, 1, 2, 1); color = :tomato); mesh!(a, Sphere(Point3f(4.5, 1, 0.5), 0.8); color = :skyblue);
    b = Axis3(f[1, 2]); mesh!(b, Rect3f(0, 0, 0, 1, 1, 1)); mesh!(b, Sphere(Point3f(2, 2, 2), 1)); f)
@case "move_3d" (f = Figure(size = (700, 350)); a = Axis3(f[1, 1]; limits = (-1, 4, -1, 4, -1, 5)); m = mesh!(a, Rect3f(0, 0, 0, 1, 1, 1); color = :tomato); rotate!(m, Vec3f(0, 0, 1), 0.6); translate!(m, 1, 0, 0.5);
    l = lines!(a, 0:3, 0:3, 0:3); scale!(l, 1, 0.5, 1); s = scatter!(a, 0:3, 0:3, 0:3); translate!(s, 0, 0, 1);
    b = Axis3(f[1, 2]; limits = (0, 11, 0, 11, -5, 15)); z = [sin(i / 2) * cos(j / 2) for i in 1:10, j in 1:10]; q = surface!(b, 1:10, 1:10, z); scale!(q, 1, 1, 3); rotate!(Accum, q, Vec3f(1, 0, 0), 0.4); f)
@case "dates_days" (f = Figure(size = (900, 500)); lines(f[1, 1], Date(2024, 1, 5):Day(1):Date(2024, 6, 1), sin.(1:149)); scatter(f[1, 2], DateTime(2024, 1, 5, 3):Hour(1):DateTime(2024, 1, 6), 1:22);
    barplot(f[2, 1], Date(2020):Year(1):Date(2026), 1:7); lines(f[2, 2], 1:5, Time(9):Minute(7):Time(9, 28)); f)
@case "dates_axis" (f = Figure(size = (800, 300)); a = lines(f[1, 1], Date(2024, 1, 5):Day(1):Date(2024, 6, 1), sin.(1:149); axis = (xtickformat = "u yyyy", xticks = DateTimeTicks(3))).axis; scatter!(a, [Date(2024, 3, 1)], [0.5]; color = :red);
    lines(f[1, 2], Date(2024, 1, 5):Day(1):Date(2024, 8, 1), 1:210; axis = (xticks = Date(2024, 1, 1):Month(2):Date(2024, 12, 1),)); f)
@case "categories" (f = Figure(size = (700, 300)); barplot(f[1, 1], Categorical(["pear", "apple", "fig"]), [3, 1, 2]); scatter(f[1, 2], 1:4, Categorical(["a", "b", "c", "a"])); f)
@case "missing_data" (lines!(ax, 1:6, [1, 2, missing, 4, 3, 5]); scatter!(ax, 1:6, [1, 2, missing, 4, 3, 5]))
@case "tick_label_lines" (f = Figure(size = (600, 300)); lines(f[1, 1], 1:3, 1:3; axis = (xticks = (1:3, ["one\nline", "a longer\nlabel", "x"]), yticks = (1:3, ["one\nline", "two", "three\nand"]))); lines(f[1, 2], 1:3, 1:3; axis = (xticks = (1:3, ["one\nline", "a longer\nlabel", "x"]), xticklabelrotation = 0.5)); f)
@case "categorical_colors" (f = Figure(size = (700, 300)); b = barplot(f[1, 1], 1:4, [1, 3, 2, 4]; color = [1, 2, 5, 2], colormap = Categorical(:viridis)).plot; Colorbar(f[1, 2], b);
    h = heatmap(f[1, 3], [mod(i * j, 9) for i in 1:5, j in 1:8]; colormap = Categorical(:Set1)).plot; Colorbar(f[1, 4], h); f)
@case "format_functions" (f = Figure(size = (700, 300)); lines(f[1, 1], 1:10, 1:10; axis = (xtickformat = v -> ["$(x)s" for x in v], yticks = [2, 5, 7], ytickformat = v -> ["n = $(Int(x))" for x in v]));
    lines(f[1, 2], 1:10, 1:10; axis = (yscale = ReversibleScale(x -> x^3, cbrt), xscale = ReversibleScale(asinh, sinh))); f)
@case "space_relative" (lines!(ax, 1:10, 1:10); lines!(ax, [0.1, 0.9], [0.9, 0.1]; space = :relative, color = :red); scatter!(ax, [50, 200], [60, 60]; space = :pixel, markersize = 30); poly!(ax, Point2f[(-0.5, -0.5), (0, -0.5), (0, 0)]; space = :clip, color = (:green, 0.5)); text!(ax, 0.05, 0.95; text = "corner", space = :relative, align = (:left, :top)); text!(ax, 20, 20; text = "pixel", space = :pixel); ax)
@case "space_log" (ax2 = Axis(f[1, 2]; yscale = log10); lines!(ax2, 1:10, exp10.(1:10)); lines!(ax2, [0, 1], [0.5, 0.5]; space = :relative); ax2)
@case "text_data_size" (scatter!(ax, [0, 4], [0, 10]); text!(ax, 1, 2; text = "Data", fontsize = 2, markerspace = :data); text!(ax, 3, 6; text = "gy", fontsize = 3, markerspace = :data, align = (:center, :center), color = :red); ax)
@case "transform_kw" (poly!(ax, Rect2f(0, 0, 1, 1); transformation = (; translation = (2, 1, 0), scale = (2, 1, 1))); lines!(ax, 0:4, 0:4; transformation = (; translation = Vec3f(0, 1, 0)), color = :red); scatter!(ax, 0:3, 0:3; transformation = (; scale = Vec3f(2, 1, 1)), markersize = 0.5, markerspace = :data); ax)
@case "marker_transform" (p = scatter!(ax, 0:3, 0:3; transform_marker = true, markersize = 10); scale!(p, 3, 1, 1); q = scatter!(ax, 0:3, 1:4; markersize = 0.4, markerspace = :data, transform_marker = true); scale!(q, 2, 1, 1); ax)
@case "contour_label_places" contour!(ax, z; labels = true, levels = 4, labelposition = 0.5, labelsize = 12)
@case "contour_label_levels" contour!(ax, z; labels = true, levels = [-0.5, 0.0, 0.5], labelposition = [-0.8, nothing, 0.9], linewidth = [1, 2, 4])
@case "box_caps" (boxplot!(ax, repeat(1:3, 20), sin.(1:60) .* (1:60); whiskerwidth = 0.5, whiskerlinewidth = 8, whiskerlinecap = :round, medianlinewidth = 8, medianlinecap = :square, strokewidth = 6, strokejoinstyle = :round); ax)
@case "image_turns" (img = [RGBf(i / 4, j / 6, 0.3) for i in 1:4, j in 1:6]; g = GridLayout(f[1, 2]); for (k, u) in enumerate((:rotr90, :rotl90, :rot180, :transpose, :flip_x, :flip_y)); image!(Axis(g[fldmod1(k, 3)...]), img; uv_transform = u, interpolate = false); end; f)
@case "span_dash" (hspan!(ax, 1, 2; strokewidth = 3, linestyle = :dash, strokecolor = :black); vspan!(ax, 2, 3; color = (:red, 0.3)); ax)
@case "scatterlines_markers" (scatterlines!(ax, 1:5, [1, 3, 2, 5, 4]; marker = :utriangle, markersize = 30, rotation = 0.5, color = 1:5, markercolormap = :plasma, markercolorrange = (0, 8)); scatterlines!(ax, 1:5, 2:6; marker = 'A', marker_offset = (10, 10), markersize = 25); ax)
@case "axis3_space" (a3 = Axis3(f[1, 2]); scatter!(a3, 1:3, 1:3, 1:3); text!(a3, 0.05, 0.95; text = "corner", space = :relative, align = (:left, :top)); a3)
@case "axis3_turned" (a3 = Axis3(f[1, 2]); lines!(a3, 0:4, sin.(0:4); transformation = (; rotation = qrotation(Vec3f(1, 0, 0), pi / 4), translation = Vec3f(0, 0, 1))); poly!(a3, Rect2f(0, 0, 2, 1); transformation = (; rotation = qrotation(Vec3f(0, 1, 0), 0.5)), color = (:orange, 0.6)); limits!(a3, 0, 4, -1, 1.5, -1, 2); a3)
@case "arrow_shapes" (arrows2d!(ax, 1:3, 1:3, [1, 2, 0], [2, 0, 1]; tip = Point2f[(0, -0.5), (0.3, 0), (0, 0.5), (1, 0)], shaft = Rect2f(0, -0.2, 1, 0.4), tail = Point2f[(0, -0.5), (1, -0.5), (1, 0.5), (0, 0.5)], taillength = 12, tiplength = 25, tipwidth = 25); ax)
@case "bracket_lines" (bracket!(ax, 1, 1, 5, 1; text = "two\nlines", justification = :left); ylims!(ax, 0, 3); ax)
@case "label_glow" (textlabel!(ax, 1, 1; text = "glow", text_glowwidth = 4, text_glowcolor = :orange, fontsize = 30); ax)
@case "scene_contour_labels" (delete!(ax); s = LScene(f[1, 1]; show_axis = false); contour3d!(s, 0:0.2:3, 0:0.2:3, (a, b) -> sin(a) * cos(b); labels = true, levels = 4, linewidth = [1, 2, 3, 4], labelsize = 12); s)
@case "qq_marker_map" (qqnorm!(ax, sort(u1); qqline = :fit, markercolor = 1:60, markercolormap = :plasma); ax)
@case "legend_pictures" (heatmap!(ax, z; label = "heat", colormap = :plasma); image!(ax, z; label = "image"); mesh!(ax, [Point2f(0), Point2f(1, 0), Point2f(1)], [1 2 3]; label = "mesh", color = :red); axislegend(ax; backgroundcolor = :gray90, patchsize = (40, 40)); ax)
@case "mesh_faces" (mesh!(ax, [Point2f(0), Point2f(1, 0), Point2f(1), Point2f(0, 1)], [TriangleFace(1, 2, 3), TriangleFace(1, 3, 4)]; color = 1:4); mesh!(ax, [2 0; 3 0; 3 1; 2 1], [1 2 3; 3 4 1]; color = :teal); mesh!(ax, Circle(Point2f(4, 0.5), 0.5f0); color = :gold); ax)
@case "scene_faces" (delete!(ax); s = LScene(f[1, 1]; show_axis = false); mesh!(s, [Point3f(0), Point3f(1, 0, 0), Point3f(0, 1, 0), Point3f(0, 0, 1)], [1 2 3; 1 2 4; 1 3 4]; color = :tomato, shading = NoShading); mesh!(s, [2, 3, 2], [0, 0, 1], [0, 1, 1]; color = 1:3, shading = NoShading); s)
@case "patterns" (foreach((i, s) -> barplot!(ax, [i], [i + 1]; color = Pattern(s), strokewidth = 1), 1:6, ['/', '\\', '-', '|', 'x', '+']); band!(ax, 0:7, fill(-3, 8), fill(-1, 8); color = Pattern("/"; width = 5, tilesize = (20, 20), linecolor = :red, backgroundcolor = :gold)); ax)
@case "pattern_kinds" (poly!(ax, Circle(Point2f(0), 1f0); color = LinePattern(; direction = Vec2f(2, 1), width = 3, tilesize = (20, 10), linecolor = :blue), strokewidth = 2, label = "p"); poly!(ax, Rect2f(1.5, -1, 1, 2); color = Pattern([RGBf(i / 8, j / 8, 0.5) for i in 1:8, j in 1:8])); hspan!(ax, 1.2, 1.5; color = Pattern('x')); density!(ax, 3 .+ u1; color = Pattern('-')); axislegend(ax; position = :lb); ax)
@case "legend_solids" (delete!(ax); a = Axis3(f[1, 1]); mesh!(a, Rect3f(Point3f(2, 0, 0), Vec3f(0.5)); label = "box"); surface!(a, 1:3, 1:3, z[1:3, 1:3]; label = "surface"); meshscatter!(a, 1:3, 1:3, 2:4; label = "balls", color = :red); axislegend(a; patchsize = (40, 40)); a)
@case "legend_changes" (scatterlines!(ax, x, y; label = "a" => (; markersize = 20, linewidth = 5, color = :red)); barplot!(ax, 1:3, 1:3; color = 1:3, colormap = :plasma, colorrange = (1, 3), label = ["one" => (; color = 1), "two" => (; color = 2), "three" => (; color = 3)]); p = lines!(ax, x, 2y); axislegend(ax); Legend(f[1, 2], [p => (; linestyle = :dash), ImageElement(; data = [1 2 3; 4 5 6], colormap = :heat, colorrange = (0, 7), limits = (0 .. 1, 0 .. 1), alpha = 1, interpolate = false)], ["line", "own"]); ax)
@case "scene_marker_space" (delete!(ax); s = LScene(f[1, 1]; show_axis = false); scatter!(s, [0, 1, 2, 3], [0, 2, 1, 3], [0, 1, 2, 0]; markerspace = :data, markersize = 0.8, color = 1:4); scatter!(s, [3], [0], [1]; markerspace = :data, markersize = 1, marker = :rect, color = :teal); s)
@case3 "axis3_marker_space" (scatter!(ax, [0, 1, 2, 3], [0, 2, 1, 3], [0, 1, 2, 0]; markerspace = :data, markersize = 0.5, color = :orange); ax)
@case "contourf_gaps" (g2 = copy(z); g2[3, 4] = NaN; g2[8, 2:3] .= NaN; g2[11, 8] = NaN; contourf!(ax, 1:11, 1:8, g2; levels = -1:0.25:1, extendlow = :gray, extendhigh = :black); ax)
@case "scene_lights" (delete!(ax); s = LScene(f[1, 1]; show_axis = false, scenekw = (; lights = [DirectionalLight(RGBf(0.9, 0.7, 0.2), Vec3f(-1, 0, -0.3)), AmbientLight(RGBf(0.1, 0.1, 0.4))])); mesh!(s, Sphere(Point3f(0), 1f0); color = :white); mesh!(s, Rect3f(Point3f(1.5, 0, 0), Vec3f(1)); color = :white); s)
@case "scene_lights_changed" (delete!(ax); s = LScene(f[1, 1]; show_axis = false); mesh!(s, Sphere(Point3f(0), 1f0); color = :white); set_ambient_light!(s, RGBf(0, 0.3, 0)); set_directional_light!(s; color = RGBf(1, 0, 0), direction = Vec3f(0, -1, -1)); s)
@case "theme_lights" with_theme(; ambient = RGBf(0.2, 0.2, 0.5), light_color = RGBf(1, 0.8, 0.5), light_direction = Vec3f(0, 1, -1), camera_relative_light = false) do; f = Figure(size = (400, 300)); a = LScene(f[1, 1]; show_axis = false); surface!(a, 1:11, 1:8, z; color = fill(RGBf(1, 1, 1), 11, 8)); a; end
@case "scene_solids" (delete!(ax); s = LScene(f[1, 1]; show_axis = false); mesh!(s, Cylinder(Point3f(0), Point3f(1, 1, 2), 0.4f0); color = :tomato); mesh!(s, Cone(Point3f(3, 0, 0), Point3f(3, 0, 2), 0.7f0); color = :teal); mesh!(s, GeometryBasics.Pyramid(Point3f(0, 3, 0), 2f0, 1.5f0); color = :gold); s)
@case "scene_picture" (delete!(ax); s = LScene(f[1, 1]; show_axis = false); mesh!(s, Sphere(Point3f(0), 1); color = [RGBf(i / 40, j / 20, 0.4) for i in 1:40, j in 1:20]); mesh!(s, Sphere(Point3f(2.5, 0, 0), 1); color = [sin(i / 5) * j for i in 1:30, j in 1:20], colormap = :plasma); s)
@case "scene_picture_turned" (delete!(ax); s = LScene(f[1, 1]; show_axis = false); pic = [RGBf(i / 40, j / 20, 0.4) for i in 1:40, j in 1:20]; mesh!(s, Sphere(Point3f(0), 1); color = pic, uv_transform = :flip_x); meshscatter!(s, [2.5, 2.5], [0, 2.5], [0, 0]; marker = GeometryBasics.uv_normal_mesh(Sphere(Point3f(0), 1f0)), markersize = 1, color = pic, uv_transform = (:rot180, :swap_xy)); surface!(s, 0:0.2:1, 2:0.2:3, zeros(6, 6); color = pic, uv_transform = :rotl90); s)
@case "scene_matcap" (delete!(ax); s = LScene(f[1, 1]; show_axis = false); mc = [RGBf(i / 32, j / 32, 0.5) for i in 1:32, j in 1:32]; mesh!(s, Sphere(Point3f(0), 1); matcap = mc, shading = NoShading); surface!(s, 2:0.2:4, 0:0.2:2, (a, b) -> sin(3a) * cos(2b) / 2; matcap = mc, shading = NoShading); s)
@case "scene_inverted" (delete!(ax); s = LScene(f[1, 1]; show_axis = false); surface!(s, 0:0.2:2, 0:0.2:2, (a, b) -> sin(3a) * cos(2b) / 2; invert_normals = true); surface!(s, 3:0.2:5, 0:0.2:2, (a, b) -> sin(3a) * cos(2b) / 2; color = [RGBf(i / 50, j / 50, 0) for i in 1:50, j in 1:50]); s)
@case "arrow_solids" (delete!(ax); s = LScene(f[1, 1]; show_axis = false); arrows3d!(s, [Point3f(0), Point3f(0, 1, 0)], [Vec3f(1, 0, 1), Vec3f(1, 1, 0)]; tip = Sphere(Point3f(0, 0, 0.5), 0.5f0), taillength = 0.2, tail = Rect3f(-0.5, -0.5, 0, 1, 1, 1), color = :orange); s)
@case "lscene" (f = Figure(size = (800, 400)); s = LScene(f[1, 1]); z = [sin(i / 2) * cos(j / 2) for i in 1:10, j in 1:12]; surface!(s, 1:10, 1:12, z);
    s = LScene(f[1, 2]); lines!(s, cos.(0:0.1:20), sin.(0:0.1:20), (0:0.1:20) ./ 8; color = 0:0.1:20); scatter!(s, 0:0.25:1, 0:0.25:1, 0:0.25:1); f)
@case "lscene_plain" (f = Figure(size = (800, 400)); s = LScene(f[1, 1]; show_axis = false); mesh!(s, Sphere(Point3f(0), 1); color = :tomato); s = LScene(f[1, 2]; scenekw = (; backgroundcolor = :gray90, clear = true)); meshscatter!(s, 1:3, 1:3, 1:3; markersize = 0.3); f)
@case "span_grids" (f = Figure(size = (600, 400)); z = [sin(i / 3) * j for i in 1:12, j in 1:9];
    heatmap(f[1, 1], 0 .. 1, (0, 2), z); contour(f[1, 2], 0 .. 1, 0 .. 2, z); contourf(f[2, 1], (0, 1), 0 .. 2, z);
    image(f[2, 2], 0 .. 1, 0 .. 2, z); f)
@case "function_grids" (f = Figure(size = (600, 400)); g(x, y) = sin(x) * y;
    heatmap(f[1, 1], 0:0.5:3, 0:0.25:1, g); contour(f[1, 2], 0:0.5:3, 0:0.25:1, g); contourf(f[2, 1], 0:0.5:3, 0:0.25:1, g);
    surface!(Axis3(f[2, 2]), 0:0.5:3, 0:0.25:1, g); f)
@case3 "span_surface" surface!(ax, 0 .. 1, (0, 2), [sin(i / 3) * j for i in 1:12, j in 1:9])
@case3 "span_wireframe" wireframe!(ax, 0 .. 1, 0 .. 2, [sin(i / 3) * j for i in 1:12, j in 1:9])

# 3D plots take the shared attributes, theme sections, text, and flat plots on a plane.
@case3 "d3_line_attrs" (t = 0:0.2:12; lines!(ax, cos.(t), sin.(t), t; linestyle = :dash, linewidth = 4); lines!(ax, 2cos.(t), 2sin.(t), t; color = t, linewidth = 5, colorrange = (3, 9), lowclip = :red, highclip = :black, colormap = :plasma))
@case3 "d3_marker_attrs" (scatter!(ax, 1:4, 1:4, 1:4; marker = :utriangle, rotation = [0.0, 0.5, 1.0, 1.5], markersize = 30, strokewidth = 2, color = [1, 10, 100, 1000], colorscale = log10); scatter!(ax, 1:4, 1:4, 4:-1:1; marker = [:rect, :star5, 'A', :cross], markersize = (20, 30)); scatter!(ax, 1:4, 4:-1:1, 1:4; visible = false))
@case3 "d3_segments" (linesegments!(ax, [1, 2, 1, 2], [1, 1, 2, 2], [1, 2, 2, 1]; linewidth = 5); scatterlines!(ax, 1:3, 3:-1:1, 1:3; linestyle = :dot, markersize = 20); stem!(ax, 1:3, 1:3, [2, 1, 3]; offset = 0.5))
@case3 "d3_text" (scatter!(ax, 1:3, 1:3, 1:3); text!(ax, 1:3, 1:3, 1:3; text = ["one", "two", "three"], align = (:center, :bottom), offset = (0, 8)); text!(ax, Point3f(3, 1, 2); text = "point", fontsize = 24, rotation = 0.5, color = :red); text!(ax, 2, 3; text = "flat"))
@case3 "d3_band" (t = 0:0.2:6; band!(ax, [Point3f(cos(a), sin(a), 0) for a in t], [Point3f(cos(a), sin(a), a) for a in t]))
@case3 "d3_floor_contour" (z = [sin(i / 3) * cos(j / 3) for i in 1:15, j in 1:12]; contourf!(ax, 1:15, 1:12, z; transformation = (:xy, -2)); zlims!(ax, -2, 1); lines!(ax, 1:15, 6 .* ones(15), sin.((1:15) ./ 3)))
@case3 "d3_planes" (z = [i + j for i in 1:4, j in 1:3]; heatmap!(ax, 1:4, 1:3, z; transformation = (:xy, 0)); heatmap!(ax, 1:4, 1:3, z; transformation = (:xz, 4), colormap = :plasma); contour!(ax, 1:4, 1:3, z; transformation = (:yz, 0)); barplot!(ax, 1:3, [1, 3, 2]; transformation = (:xz, 3), width = 0.5); limits!(ax, 0, 5, 0, 4, 0, 4))
@case3 "d3_poly" (poly!(ax, Point2f[(0, 0), (3, 0), (2, 2)]; color = :tomato, strokewidth = 2); lines!(ax, 0:3, [0, 1, 0, 1]; transformation = (:yz, 3)); scatter!(ax, 0:3, 0:3; transformation = (:xz, 0)); limits!(ax, 0, 3, 0, 3, 0, 3))
@case3 "d3_surface_attrs" surface!(ax, 1:6, 1:6, [i * j == 9 ? NaN : Float64(i * j) for i in 1:6, j in 1:6]; colorscale = sqrt, colorrange = (4, 25), lowclip = :red, highclip = :white, shading = NoShading)
@case3 "d3_surface_color" surface!(ax, 1:6, 1:6, [Float64(i * j) for i in 1:6, j in 1:6]; color = [Float64(abs(i - j)) for i in 1:6, j in 1:6], colormap = :hot, alpha = 0.6)
@case "d3_theme" with_theme(Theme(Lines = (linewidth = 6, color = :purple, cycle = []), Scatter = (markersize = 25,), Wireframe = (linewidth = 0.5,), colormap = :plasma)) do
    f = Figure(size = (400, 300)); a = Axis3(f[1, 1]); lines!(a, 1:3, 1:3, 1:3); scatter!(a, 1:3, 1:3, 3:-1:1); wireframe!(a, 1:3, 1:3, ones(3, 3)); f
end
@case "d3_legend" (f = Figure(size = (400, 300)); a = Axis3(f[1, 1]); lines!(a, 1:3, 1:3, 1:3; label = "line"); scatter!(a, 1:3, 1:3, 3:-1:1; label = "points"); scatterlines!(a, 1:3, [1, 1, 1], 3:-1:1; label = "both"); axislegend(a; position = :lt); f)
@case "colorbar_of_lines" (f = Figure(size = (500, 300)); a = Axis(f[1, 1]); p = lines!(a, 1:20, sin.((1:20) ./ 3); color = 1:20, colormap = :batlow, linewidth = 4); Colorbar(f[1, 2], p);
    q = scatter!(a, 1:20, cos.((1:20) ./ 3); color = 1:20, colorrange = (4, 16), highclip = :red, colormap = :heat); Colorbar(f[1, 3], q); f)
@case "colorbar_of_plot" (f = Figure(size = (500, 300)); p = heatmap!(Axis(f[1, 1]), [10.0^((i + j) / 3) for i in 1:5, j in 1:5]; colorscale = log10, colorrange = (3, 1000), lowclip = :red, highclip = :black); Colorbar(f[1, 2], p);
    q = scatter!(Axis3(f[1, 3]), 1:4, 1:4, 1:4; color = 1:4, colorrange = (2, 4), lowclip = :gray, colormap = :plasma); Colorbar(f[1, 4], q); f)

# Data with units, and dates in 3D.
@case "units_axes" (f = Figure(size = (900, 500)); lines(f[1, 1], Day(1):Day(1):Day(10), 1:10); scatter(f[1, 2], 1:4, [0.01, 0.02, 0.03, 0.04]u"km");
    scatterlines(f[1, 3], [1, 2, 3]u"s", [1.0, 4, 2]u"K"); barplot(f[2, 1], 1:3, [200, 1500, 900]u"m"); lines(f[2, 2], [1.0, 2, 3]u"J", [3.0, 1, 2]u"μs");
    scatter(f[2, 3], [1u"m", 2u"km"], [1.0, 30]u"dB"); f)
@case "units_several" (delete!(ax); a = Axis(f[1, 1]; title = LaTeXStrings.L"x^2 + 1"); lines!(a, [1.0, 2, 3]u"m", [1, 2, 3]u"kg*m^-3"); lines!(a, [1.0, 2000, 3000]u"m", [1000.0, 2000, 1500]u"g*m^-3"); f)
@case "units_limits" (delete!(ax); a = Axis(f[1, 1]; limits = (0, 5, nothing, nothing)); scatterlines!(a, [1.0, 2, 3]u"m", [1.0, 4, 2]u"ft"); ylims!(a, 0u"ft", 5u"ft"); f)
@case "units_chosen" (delete!(ax); T = parentmodule(Axis);
    scatter(f[1, 1], 1:4, [0.01, 0.02, 0.03, 0.04]u"km"; axis = (dim2_conversion = T.UnitfulConversion(u"m"; units_in_label = false), ylabel = "y (m)")); f)
@case3 "d3_dates" (lines!(ax, Date(2024, 1, 1):Day(1):Date(2024, 1, 30), 1:30, sin.(1:30)); f)
@case3 "d3_units" (scatter!(ax, [1.0, 2, 3]u"s", [3.0, 1, 2]u"m", [10.0, 20, 15]u"kg"); f)

# Many points counted per pixel, and large pictures made smaller.
@case "shader_points" (delete!(ax); datashader(f[1, 1], CLOUD; async = false); f)
@case "shader_options" (f = Figure(size = (900, 500)); pts = CLOUD; datashader(f[1, 1], pts; async = false, binsize = 4, colormap = :plasma); datashader(f[1, 2], pts; async = false, binsize = 3, operation = identity);
    datashader(f[1, 3], pts; async = false, binsize = 4, local_operation = log10, colorrange = (0, 1)); datashader(f[2, 1], pts; async = false, agg = AggAny(), binsize = 2, operation = identity);
    datashader(f[2, 2], [(p[1], p[2], p[1]) for p in pts] .|> Point3f; async = false, agg = AggMean{Float32}(), binsize = 6, operation = identity, axis = (type = Axis,));
    datashader(f[2, 3], pts; async = false, binsize = 5, local_operation = x -> x^2, operation = m -> m ./ 2, point_transform = p -> Point2f(p[2], p[1])); f)
@case "shader_groups" (delete!(ax); fa = datashader(f[1, 1], [i % 3 == 0 ? "b" : i % 3 == 1 ? "a" : "c" for i in 1:20000], [Point2f(p[1] + i % 3, p[2]) for (i, p) in enumerate(CLOUD)]; async = false, binsize = 3); axislegend(fa.axis); f)
@case "resampler" (delete!(ax); heatmap(f[1, 1], Resampler([sin(i / 50) * cos(j / 70) for i in 1:900, j in 1:700]; lowres_background = false)); f)

# Figures described as values.
@case "spec_grid" (a = S.Axis(plots = [S.Lines(x, y), S.Scatter(x, y; color = :red)], title = "A"); b = S.Axis(plots = [S.BarPlot(1:3, [2, 3, 1])], ylabel = "y");
    h = S.Heatmap(z; colormap = :plasma); c = S.Axis(plots = [h]);
    f = plot(S.GridLayout([a b; c S.Colorbar(h)]; colsizes = [Auto(), Auto(2)], rowgaps = [Fixed(40)]); figure = (size = (700, 500),)).figure; f)
@case "spec_nested" (delete!(ax); a = S.Axis(plots = [S.Lines(1:3, 1:3)]); b = S.Axis(plots = [S.Lines(1:9, 1:9)]);
    plot(f[1, 1], S.GridLayout([(1, 1) => a, (2, 1) => b, (3, 1) => S.GridLayout([S.Label(text = "low") S.Legend([LineElement(color = :red)], ["red"])])]; xaxislinks = [a, b])); f)
@case "spec_list" (plotlist!(ax, [S.Lines(x, y; linewidth = 4), S.Scatter(x, -y)]); f)

@case "plot_changes" (l = lines!(ax, x, y); s = scatter!(ax, x, y); l.color = :red; l.linewidth = 5; s.color = (:blue, 0.5); s.marker = :rect; s.markersize = 20; s.strokecolor = :green;
    s.strokewidth = 2; b = barplot!(ax, 1:3, [0.5, 1, 0.7]); b.color = :orange; h = hlines!(ax, 0.2); h.color = :purple; h.linestyle = :dash; f)
@case "scene_camera" (delete!(ax); a = LScene(f[1, 1]); lines!(a, x, y, x); cam3d!(a.scene; center = false, eyeposition = Vec3f(12, 9, 8), lookat = Vec3f(2, 0, 2)); rotate_cam!(a.scene, Vec3f(0.2, 0.5, 0.1)); zoom!(a.scene, 1.3); f)

@case "plot_changes_colors" (s = scatter!(ax, x, y; color = y, markersize = 15); s.colormap = :plasma; s.colorrange = (-1, 2); s.markersize = collect(10:20); h = heatmap!(ax, 0:4, 2:4, z[1:5, 1:3]); h.colormap = :grays;
    h.colorrange = (0, 2); l = lines!(ax, x, y .+ 1; color = y, colormap = :reds); l.alpha = 0.5; f)
@case "plot_changes_data" (l = lines!(ax, x, y .+ 1); l[2] = y .+ 1.2; b = band!(ax, x, y .- 1, y .- 2); b.color = (:teal, 0.4); p = poly!(ax, Rect2f(4, 0, 1, 1)); p.color = :pink; p.strokewidth = 2; p.strokecolor = :black; f)
@case "plot_changes_text" (t = text!(ax, 1, 1.5; text = "a"); t.text = "changed"; t.color = :green; t.fontsize = 20; f)
@case "latex_theme" with_theme(theme_latexfonts()) do
    f = Figure(size = (500, 400)); a = Axis(f[1, 1]; title = "The LaTeX font: quick brown fox", subtitle = "with 0.123 and more", xlabel = "Time (s)", ylabel = "Größe – café")
    lines!(a, x, y; label = "a sine"); lines!(a, x, y ./ 2; label = "half of it"); axislegend(a, "Curves"); text!(a, 1, -0.5; text = L"\int_0^1 x^2 dx"); f
end
@case "latex_theme_faces" with_theme(theme_latexfonts()) do
    f = Figure(size = (500, 300)); for (i, s) in enumerate((:regular, :bold, :italic, :bolditalic)); Label(f[i, 1], "Hamburgefonstiv 0123456789"; font = s, fontsize = 24); end
    Label(f[5, 1], rich("H", subscript("2"), "O and ", rich("bold", font = :bold), " words"); fontsize = 24); Box(f[6, 1]); f
end
@case "latex_theme_3d" with_theme(theme_latexfonts()) do
    f = Figure(size = (500, 300)); a = Axis3(f[1, 1]; title = "Surface"); surface!(a, 0:0.3:3, 0:0.4:3, z); Colorbar(f[1, 2]; label = "Height"); f
end
@case "color_number_lines" (for i in 1:5; lines!(ax, 1:3, [i, i + 1, i]; color = i, colorrange = (0, 6), colormap = :plasma, label = string(i)); end; hlines!(ax, [0.5]; color = 3, colorrange = (0, 6)); vspan!(ax, 1, 1.2; color = 0.3, colorrange = (0, 1)); axislegend(ax))
@case "color_number_points" (for i in 1:4; scatter!(ax, 1:3, [i, i + 1, i]; color = i, colorrange = (0, 5), markersize = 20, label = string(i)); end; scatterlines!(ax, 1:3, [6, 7, 6]; color = 4, colorrange = (0, 5)); text!(ax, 2, 1; text = "two", color = 2, colorrange = (0, 5)); axislegend(ax))
@case "color_number_auto" (lines!(ax, 1:3; color = 2); scatter!(ax, 1:3, [3, 1, 2]; color = 7, markersize = 20); barplot!(ax, 5:7, [1, 2, 1]; color = 2, colorrange = (0, 3), alpha = 0.5); band!(ax, 5:7, 2:4, 3:5; color = 9.0, colorrange = (0, 5), highclip = :red))
@case "color_number_stats" (boxplot!(ax, fill(1, 5), [1, 2, 3, 4, 9]; color = 2, colorrange = (0, 3)); density!(ax, [3.0, 4, 5, 5]; color = 1, colorrange = (0, 3)); hist!(ax, [6.0, 7, 7, 8]; bins = 3, color = 1, colorrange = (0, 3), colormap = :heat); stem!(ax, 9:11, [1, 2, 1]; color = 1, colorrange = (0, 3), markersize = 15); errorbars!(ax, [12], [2], [1]; color = 2, colorrange = (0, 3)); poly!(ax, Point2f[(13, 0), (15, 0), (14, 3)]; color = 1, colorrange = (0, 3)))
@case "legend_number_colors" Legend(f[1, 2], [LineElement(color = 2, colorrange = (0, 3), linewidth = 5), MarkerElement(color = 1, colorrange = (0, 3), colormap = :plasma, marker = :rect, markersize = 20), PolyElement(color = 3, colorrange = (0, 9)), LineElement(color = 4)], ["a", "b", "c", "d"])
@case "markers_undefined" scatter!(ax, 1:4, 1:4; marker = :utriangle, rotation = [0.3, NaN, 0.2, 0], markersize = [20, 20, NaN, 0])
@case "image_markers" (img = [RGBf(i / 8, j / 6, 0.2) for i in 1:8, j in 1:6]; scatter!(ax, 1:3, [1, 3, 2]; marker = img, markersize = [30, 50, 70]); scatter!(ax, 1:2, [3, 1.5]; marker = img, markersize = (60, 20), rotation = 0.6);
    scatter!(ax, [2.5], [1.2]; marker = [RGBAf(1, 0, 0, 0.5) RGBAf(0, 0, 1, 1)], markersize = 0.4, markerspace = :data); f)
@case3 "box_picture" (mesh!(ax, Rect3f(0, 0, 0, 1, 2, 1); color = [RGBf(i / 8, j / 8, 0.2) for i in 1:8, j in 1:8]); f)
@case "scatterlines_changed" (p = scatterlines!(ax, x, y; label = "a"); p.color = :red; p.markersize = 20; p.linewidth = 4; p.marker = :rect; p[2] = 2y; q = scatterlines!(ax, x, y; markercolor = :green); q.color = :orange; q.strokewidth = 2; axislegend(ax); f)
@case3 "surface_changed" (p = surface!(ax, 0:0.3:3, 0:0.4:3, z); p.colormap = :plasma; p.colorrange = (-1, 2); m = meshscatter!(ax, 1:3, 1:3, 1:3; color = 1:3, markersize = 0.2); m.colormap = [:red, :blue]; f)

@case "outline_alpha_poly" (poly!(ax, Point2f[(0, 0), (2, 0), (1, 3)]; alpha = 0.4, strokewidth = 6, strokecolor = :black); poly!(ax, Rect2f(2.5, 0, 1, 2); alpha = 0.4, strokewidth = 6); barplot!(ax, [5, 6], [1, 2]; alpha = 0.4, strokewidth = 6); band!(ax, 7:9, 0:2, 1:3; alpha = 0.4, strokewidth = 6))
@case "outline_alpha_stats" (boxplot!(ax, fill(1, 5), [1, 2, 3, 4, 9]; alpha = 0.4, strokewidth = 6); violin!(ax, fill(3, 5), [1.0, 2, 3, 4, 9]; color = (:blue, 0.4), strokewidth = 6); density!(ax, [6.0, 7, 7, 8]; alpha = 0.4, strokewidth = 6); crossbar!(ax, [10], [3], [2], [5]; alpha = 0.4, strokewidth = 6))
@case "outline_alpha_spans" (vspan!(ax, 0, 1; alpha = 0.4, strokewidth = 6); hist!(ax, [2.0, 3, 3, 4]; bins = 3, alpha = 0.4, strokewidth = 6); scatter!(ax, 5:7, 1:3; markersize = 40, alpha = 0.4, strokewidth = 6))
@case "outline_alpha_hexbin" hexbin!(ax, v, v .^ 2; bins = 4, alpha = 0.4, strokewidth = 6)
@case "outline_alpha_label" (textlabel!(ax, 1, 1; text = "abc", alpha = 0.4, strokewidth = 6, fontsize = 30); tooltip!(ax, 2, 1, "abc"; outline_linewidth = 6, fontsize = 30); xlims!(ax, 0, 3))
@case "outlines_each" (scatter!(ax, 1:3, 1:3; markersize = 40, strokewidth = [2, 5, 9], strokecolor = [:red, :green, :blue], marker_offset = [(0, 0), (20, 0), (0, -20)]); barplot!(ax, 5:7, 1:3; strokewidth = [2, 5, 9], strokecolor = [:red, :green, :blue]))
@case "bar_label_colors" (barplot!(ax, 1:3, 1:3; bar_labels = :y, label_color = [:red, :green, :blue], label_size = [10, 20, 30]); violin!(ax, [5, 5, 5, 7, 7, 7], [1.0, 2, 4, 2, 3, 5]; show_median = true, mediancolor = :red); boxplot!(ax, fill(9, 6), [1.0, 2, 3, 4, 5, 9]; markersize = (30, 10)); waterfall!(ax, 11:14, [1.0, -2, 3, 1]; show_direction = true, show_final = true, width = 0.5, direction_color = :red))
@case "letter_outlines" scatter!(ax, 1:3, 1:3; marker = 'a', markersize = 50, strokewidth = 2, strokecolor = [:red, :green, :blue], color = :white, rotation = [0, 0.5, 1])
@case "dashes_end" (scatterlines!(ax, 1:3, 1:3; color = 1:3, linestyle = :dash, strokewidth = 4, markersize = 30, markercolor = 2); stem!(ax, 5:7, 1:3; stemlinestyle = :dot, stemwidth = 4, strokewidth = 4, markersize = 30))
@case "colormap_step_edge" scatter!(ax, 1:5, 1:5; color = 1:5, markersize = 40, colormap = cgrad([:red, :green, :yellow, :blue], 4; categorical = true))
@case "contour_steps" contour!(ax, 1:9, 1:9, [Float64(i - j) for i in 1:9, j in 1:9]; levels = [-6.0, 0, 6], colorrange = (-8, 8), linewidth = 6, colormap = cgrad(:plasma, 4; categorical = true))
@case "contourf_steps" contourf!(ax, 1:9, 1:9, [Float64(i - j) for i in 1:9, j in 1:9]; levels = 5, colormap = cgrad(:plasma, 4; categorical = true))
@case "outlines_by_number" (band!(ax, 1:4, [1, 3, 2, 4], [2, 4, 3, 5]; strokewidth = 5, strokecolor = [1, 2, 3, 4]); barplot!(ax, 6:9, 1:4; color = 1:4, colormap = :plasma, strokewidth = 5, strokecolor = [4, 3, 2, 1]); poly!(ax, [Point2f[(1, 6), (2, 6), (2, 8)], Point2f[(3, 6), (4, 6), (4, 8)]]; strokewidth = 5, strokecolor = [1, 2], strokecolormap = :heat); band!(ax, 6:9, 6:9, 7:10; strokewidth = 5, strokecolor = Cycled(2)))
@case "stretched_outlines" (for (k, m) in enumerate((:circle, :rect, :utriangle, :star5)); scatter!(ax, k, k; marker = m, markersize = (90, 25), strokewidth = 6, color = :white, rotation = k == 2 ? 0 : 0.4); end)
@case "fast_pixel" scatter!(ax, 1:3, 1:3; marker = FastPixel(), markersize = 12)
@case "marker_pairs" (scatterlines!(ax, 1:3, 1:3; markersize = [(10, 30), (30, 10), (20, 20)]); stem!(ax, 5:7, 1:3; markersize = (30, 10), marker = [:rect, :circle, :utriangle]); scatterlines!(ax, 1:3, [5, 4, 5]; marker = Circle, markersize = 20))
@case "cycles_given" (lines!(ax, 1:3; cycle = [:color => :patchcolor], linewidth = 9); barplot!(ax, 5:6, 1:2; cycle = [:color]); violin!(ax, fill(8, 4), [1.0, 2, 2, 3]; cycle = nothing); stem!(ax, 10:12, 1:3; cycle = [:color], markersize = 20); mesh!(ax, Point2f[(1, 4), (3, 4), (2, 6)], [1 2 3]; cycle = [:color]))
@case "contourf_range" contourf!(ax, 1:9, 1:9, [sin(i / 2) * j for i in 1:9, j in 1:9]; levels = 9, colorrange = (-3, 4))
@case "contourf_scale" contourf!(ax, 1:9, 1:9, [1 + (i * j)^1.5 for i in 1:9, j in 1:9]; levels = 6, colorscale = log10)
@case "colormap_steps" (heatmap!(ax, 1:5, 1:1, reshape(1.0:5.0, 5, 1); colormap = cgrad(:plasma, 4; categorical = true)); scatter!(ax, 1:5, fill(2, 5); color = 1:5, markersize = 30, colormap = cgrad(:viridis, 4; categorical = true)))
@case "density_ends" (density!(ax, [1.0, 1, 2, 3, 3]; boundary = (1, 3)); violin!(ax, fill(6, 5), [1.0, 1, 2, 3, 3]; boundary = (1, 3)))
@case "dashes_odd" (lines!(ax, 1:9, [sin(i / 2) for i in 1:9]; color = 1:9, linestyle = Linestyle([0.0, 3.0, 5.0, 6.0]), linewidth = 3); vlines!(ax, [4]; linestyle = Linestyle([0.0, 5.0, 7.0, 8.0]), linewidth = 4))
@case "image_turns_flips" (img = [i + 2j for i in 1:4, j in 1:3]; for (k, t) in enumerate(((:rotl90, :flip_y), (:flip_x, :transpose), (:rotr90, :rot180), (:swap_xy, :rotl90))); image!(ax, k .. (k + 0.9), 0 .. 1, img; uv_transform = t, interpolate = false); end)
@case "labels_each" (textlabel!(ax, 1:3, fill(1, 3); text = ["ab", "cde", "f"], text_color = [:red, :green, :blue], fontsize = [15, 25, 35], text_rotation = [0, 0.4, 0]); bracket!(ax, [1, 2], [2, 2], [1.8, 2.8], [2, 2]; text = ["one", "two"], textcolor = [:red, :blue], fontsize = [15, 25], offset = [0, 10], color = [:green, :black]); limits!(ax, 0, 4, 0, 4))
@case "bar_labels_each" barplot!(ax, 1:4, [1, 2, 3, 4]; bar_labels = :y, label_offset = [0, 10, 20, -30], label_color = :red)
@case "colors_at_corners" (poly!(ax, Point2f[(0, 0), (2, 0), (2, 1), (0, 1)]; color = [:red, :green, :blue, :white], strokewidth = 3); poly!(ax, Point2f[(3, 0), (5, 0), (5, 1), (3, 1)]; color = 1:4, colormap = :plasma))
@case3 "see_through" (mesh!(ax, Rect3f(0, 0, 0, 1, 1, 1); color = (:red, 0.4)); f)
@case3 "voxels_see_through" (voxels!(ax, [i + j + k for i in 1:2, j in 1:2, k in 1:2]; color = (:blue, 0.3)); f)
@case3 "voxels_scale" (voxels!(ax, [10.0^(i + j + k) for i in 1:3, j in 1:3, k in 1:3]; colorscale = log10, colormap = :plasma); f)
@case3 "light_by_color" (mesh!(ax, Sphere(Point3f(0), 1); color = :white, diffuse = Vec3f(1, 0.5, 0.1), specular = Vec3f(0, 0.5, 1), shininess = 20); f)
@case3 "pixel_space_3d" (lines!(ax, 1:3, 1:3, 1:3); lines!(ax, [20, 200], [20, 60], [0, 0]; space = :pixel, linewidth = 5, color = :red); scatter!(ax, [0.5, 0.9], [0.9, 0.5], [0, 0]; space = :relative, markersize = 30); f)
