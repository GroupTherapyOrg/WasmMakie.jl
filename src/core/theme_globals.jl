# Theme globals: every rendering-relevant top-level key of Makie v0.24.17's
# `MAKIE_DEFAULT_THEME` (src/theming.jl). License: MIT (see VENDORED.md).
@attributes ThemeGlobals begin
    fontsize::Num = 14.0
    textcolor::Col = :black
    font::Font = :regular
    figure_padding::Sides = 16.0
    rowgap::Num = 18.0
    colgap::Num = 18.0
    backgroundcolor::Col = :white
    colormap::Cmap = :viridis
    marker::Marker = :circle
    markersize::Num = 9.0
    markercolor::Col = :black
    markerstrokecolor::Col = :black
    markerstrokewidth::Num = 0.0
    linecolor::Col = :black
    linewidth::Num = 1.5
    linestyle::Dash = nothing
    linecap::Count2 = :butt
    joinstyle::Count2 = :miter
    miter_limit::Num = pi / 3
    patchcolor::Col = (0.4, 0.4, 0.4)
    patchstrokecolor::Col = :black
    patchstrokewidth::Num = 0.0
    size::Pair = (600.0, 450.0)
    visible::Flag = true
    inspectable::Flag = true
    ambient::Col = (0.45, 0.45, 0.45)
    light_color::Col = (0.5, 0.5, 0.5)
    light_direction::Direction = (-0.45679495, -0.6293204, -0.6287243)
    camera_relative_light::Flag = true
end
