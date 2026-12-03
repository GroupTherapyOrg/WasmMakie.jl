# Shared 3D Axis3 corpus: identical Makie-compatible scene builders executed
# against BOTH real CairoMakie (oracle) and WasmMakie (Canvas2D / WasmGC).
#
# Every scene takes `(M, fig)` where `M` is either `CairoMakie` or `WasmMakie`,
# verifying drop-in 1-to-1 API compatibility as well as visual pixel parity.
module Axis3Corpus

struct Scene3DDef
    name::String
    width::Int
    height::Int
    build::Function # (M, fig) -> nothing
end

function _sombrero_grid(n::Int = 31)
    xs = collect(range(-4.0, 4.0; length = n))
    ys = collect(range(-4.0, 4.0; length = n))
    zs = [
        let r = sqrt(x * x + y * y)
            r == 0.0 ? 1.0 : sin(r) / r
        end
        for x in xs, y in ys
    ]
    return xs, ys, zs
end

function _volcano_saddle_grid(n::Int = 33)
    xs = collect(range(-3.0, 3.0; length = n))
    ys = collect(range(-3.0, 3.0; length = n))
    zs = [
        1.8 * exp(-0.45 * ((x - 0.6)^2 + (y - 0.4)^2)) -
            1.1 * exp(-0.65 * ((x + 1.0)^2 + (y + 0.8)^2)) +
            0.25 * sin(1.5 * x) * cos(1.5 * y)
        for x in xs, y in ys
    ]
    return xs, ys, zs
end

function _lorenz_curve(n::Int = 1600; dt::Float64 = 0.008, rho::Float64 = 28.0)
    sigma = 10.0
    beta = 8.0 / 3.0
    xs = Vector{Float64}(undef, n)
    ys = Vector{Float64}(undef, n)
    zs = Vector{Float64}(undef, n)
    ts = Vector{Float64}(undef, n)
    x, y, z = 1.0, 1.0, 1.0
    for i in 1:n
        xs[i] = x
        ys[i] = y
        zs[i] = z
        ts[i] = Float64(i - 1) / Float64(n - 1)
        dx = sigma * (y - x)
        dy = x * (rho - z) - y
        dz = x * y - beta * z
        x += dt * dx
        y += dt * dy
        z += dt * dz
    end
    return xs, ys, zs, ts
end

function _octahedron_mesh()
    verts = Float64[
        1.0 0.0 0.0
        -1.0 0.0 0.0
        0.0 1.0 0.0
        0.0 -1.0 0.0
        0.0 0.0 1.0
        0.0 0.0 -1.0
    ]
    faces = Int[1 3 5; 3 2 5; 2 4 5; 4 1 5; 3 1 6; 2 3 6; 4 2 6; 1 4 6]
    return verts, faces
end

const CORPUS = Scene3DDef[
    Scene3DDef(
        "axis3_surface_sombrero",
        560,
        420,
        function (M, fig)
            xs, ys, zs = _sombrero_grid(31)
            ax = M.Axis3(
                fig[1, 1];
                title = "Sombrero Surface",
                xlabel = "x",
                ylabel = "y",
                zlabel = "z",
            )
            M.surface!(ax, xs, ys, zs; colormap = :viridis)
        end,
    ),
    Scene3DDef(
        "axis3_surface_wireframe_colorbar",
        600,
        420,
        function (M, fig)
            xs, ys, zs = _volcano_saddle_grid(25)
            ax = M.Axis3(
                fig[1, 1];
                title = "Surface + Wireframe",
                xlabel = "x",
                ylabel = "y",
                zlabel = "height",
            )
            sf = M.surface!(ax, xs, ys, zs; colormap = :plasma)
            M.wireframe!(ax, xs, ys, zs; color = (:black, 0.28), linewidth = 0.7)
            M.Colorbar(fig[1, 2], sf; label = "z")
        end,
    ),
    Scene3DDef(
        "axis3_wireframe_only",
        560,
        420,
        function (M, fig)
            xs, ys, zs = _sombrero_grid(21)
            ax = M.Axis3(
                fig[1, 1];
                title = "Wireframe Mesh",
                xlabel = "x",
                ylabel = "y",
                zlabel = "z",
            )
            M.wireframe!(ax, xs, ys, zs; color = :steelblue, linewidth = 1.0)
        end,
    ),
    Scene3DDef(
        "axis3_lines_lorenz",
        560,
        420,
        function (M, fig)
            xs, ys, zs, ts = _lorenz_curve(1600)
            ax = M.Axis3(
                fig[1, 1];
                title = "Lorenz Attractor",
                xlabel = "x",
                ylabel = "y",
                zlabel = "z",
            )
            M.lines!(ax, xs, ys, zs; color = ts, colormap = :inferno, linewidth = 1.6)
        end,
    ),
    Scene3DDef(
        "axis3_scatter_helix",
        560,
        420,
        function (M, fig)
            ts = collect(range(0.0, 6.0 * pi; length = 90))
            xs = cos.(ts) .* (1.0 .+ 0.08 .* ts)
            ys = sin.(ts) .* (1.0 .+ 0.08 .* ts)
            zs = ts ./ (2.0 * pi)
            ax = M.Axis3(
                fig[1, 1];
                title = "3D Scatter Helix",
                xlabel = "x",
                ylabel = "y",
                zlabel = "z",
            )
            M.scatter!(ax, xs, ys, zs; color = zs, colormap = :turbo, markersize = 10.0)
        end,
    ),
    Scene3DDef(
        "axis3_mesh_octahedron",
        560,
        420,
        function (M, fig)
            verts, faces = _octahedron_mesh()
            ax = M.Axis3(
                fig[1, 1];
                title = "3D Mesh Octahedron",
                xlabel = "x",
                ylabel = "y",
                zlabel = "z",
                aspect = :data,
            )
            M.mesh!(ax, verts, faces; color = :steelblue)
        end,
    ),
    Scene3DDef(
        "axis3_multipanel_2d_3d",
        820,
        400,
        function (M, fig)
            xs, ys, zs = _volcano_saddle_grid(27)
            ax2 = M.Axis(fig[1, 1]; title = "2D Contourf", xlabel = "x", ylabel = "y")
            cf = M.contourf!(ax2, xs, ys, zs; colormap = :viridis, levels = 10)
            ax3 = M.Axis3(
                fig[1, 2];
                title = "3D Surface",
                xlabel = "x",
                ylabel = "y",
                zlabel = "z",
            )
            M.surface!(ax3, xs, ys, zs; colormap = :viridis)
            M.Colorbar(fig[1, 3], cf; label = "elevation")
        end,
    ),
    Scene3DDef(
        "axis3_perspective_alt_camera",
        560,
        420,
        function (M, fig)
            xs, ys, zs = _sombrero_grid(25)
            ax = M.Axis3(
                fig[1, 1];
                title = "Perspective View",
                xlabel = "x",
                ylabel = "y",
                zlabel = "z",
                azimuth = 0.35 * pi,
                elevation = 0.25 * pi,
                perspectiveness = 0.5,
            )
            M.surface!(ax, xs, ys, zs; colormap = :coolwarm)
        end,
    ),
]

end # module
