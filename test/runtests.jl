using Test
using WasmMakie
import WasmTarget
import Base64 as _B64check

const REQUIRE_BROWSER = get(ENV, "WASMMAKIE_REQUIRE_BROWSER", "") == "1"
function _playwright_skip_or_fail()
    if REQUIRE_BROWSER
        error("WASMMAKIE_REQUIRE_BROWSER=1 is set, but Playwright Chromium is unavailable")
    end
    @test_skip "playwright unavailable"
end

@testset "ops table (F-002)" begin
    ops = WasmMakie.CANVAS_OPS
    @test length(ops) == 75
    @test allunique([op.name for op in ops])
    # Only Float64, Int64, and WasmExternRef cross the WasmGC import boundary
    for op in ops
        @test op.ret in (Float64, Int64)
        for (_, T) in op.args
            @test T in (Float64, Int64, WasmTarget.WasmExternRef)
        end
    end

    # Stubs: safe no-ops natively on host CPU, and overlaid to native ccall((:op, "canvas2d"), ...)
    # via WasmTarget.@wasm_overlay for WasmTarget WasmGC compilation.
    @test WasmMakie.WASMTARGET_V2 === true
    @test WasmMakie.canvas_begin_path() === Int64(0)
    @test WasmMakie.canvas_move_to(1.0, 2.0) === Int64(0)
    @test WasmMakie.canvas_arc(0.0, 0.0, 1.0, 0.0, 6.28, Int64(0)) === Int64(0)
    @test WasmMakie.canvas_set_line_dash4(6.0, 4.0, 0.0, 0.0, Int64(2)) === Int64(0)
    @test WasmMakie.canvas_gradient_linear_new(0.0, 0.0, 1.0, 1.0) === Int64(0)
    @test WasmMakie.canvas_measure_text_buf_width() === 0.0
    @test WasmMakie.canvas_device_pixel_ratio() === 0.0
    mt = isdefined(WasmTarget, :EXT_METHOD_TABLE) ? WasmTarget.EXT_METHOD_TABLE : WasmTarget.METHOD_TABLE
    for op in ops
        # every op has a native stub + WasmTarget overlay :foreigncall
        f = getfield(WasmMakie, Symbol(:canvas_, op.name))
        @test length(methods(f)) == 1
        @test only(methods(f)).nargs == length(op.args) + 1
        sig = Tuple{typeof(f), [T for (_, T) in op.args]...}
        om = Base._methods_by_ftype(
            sig,
            mt,
            1,
            Base.get_world_counter(),
        )
        @test om !== nothing && !isempty(om)
        ci = Base.uncompressed_ast(om[1].method)
        @test any(s -> s isa Expr && s.head === :foreigncall, ci.code)
    end

    # import_specs: generated from the table, wasm types mapped correctly
    specs = import_specs()
    @test length(specs) == length(ops)
    mv = specs[findfirst(s -> s.name == "move_to", specs)]
    @test mv.mod == "canvas2d" && mv.params == [:F64, :F64] && mv.ret == :I64
    @test mv.func === WasmMakie.canvas_move_to
    ar = specs[findfirst(s -> s.name == "arc", specs)]
    @test ar.params == [:F64, :F64, :F64, :F64, :F64, :I64]
    mw = specs[findfirst(s -> s.name == "measure_text_buf_width", specs)]
    @test mw.ret == :F64 && isempty(mw.params)
    ft = specs[findfirst(s -> s.name == "fill_text_str", specs)]
    @test ft.params == [:EXTERNREF, :F64, :F64] && ft.ret == :I64

    # js_glue: every op present, structurally sound
    glue = js_glue()
    @test occursin("function canvas2d_imports(target)", glue)
    @test occursin("function canvas2d_create_back_buffer(width, height)", glue)
    @test occursin(
        "function canvas2d_present_frame(front, frame, width, height, token)",
        glue,
    )
    @test occursin("function canvas2d_frame_presenter(front)", glue)
    for op in ops
        @test occursin("$(op.name):", glue)
    end
    @test count(==('{'), glue) == count(==('}'), glue)
end

@testset "js glue executes in node (F-002)" begin
    dir = mktempdir()
    glue_path = joinpath(dir, "glue.js")
    write(glue_path, js_glue())
    specs_json = "[" *
        join(
            [
                """{"name":"$(s.name)","params":[$(join(["\"$p\"" for p in s.params], ","))],"ret":"$(s.ret)"}"""
                for s in import_specs()
            ],
            ",",
        ) *
        "]"
    specs_path = joinpath(dir, "specs.json")
    write(specs_path, specs_json)
    checker = joinpath(@__DIR__, "js_glue_check.js")
    out = read(`node $checker $glue_path $specs_path`, String)
    @test occursin("JS GLUE OK: 75 ops", out)
end

@testset "ctx duality (F-003)" begin
    # Every op has methods for both ctx types (WasmExternRef ops take String at the ctx layer)
    for op in WasmMakie.CANVAS_OPS
        f = getfield(WasmMakie, op.name)
        ctx_ts = [T === WasmTarget.WasmExternRef ? String : T for (_, T) in op.args]
        sig_w = Tuple{WasmCtx, ctx_ts...}
        sig_r = Tuple{RecordingCtx, ctx_ts...}
        @test hasmethod(f, sig_w)
        @test hasmethod(f, sig_r)
    end

    # WasmCtx is safe natively on host (returns 0 / 0.0, even for WasmExternRef string ops)
    w = WasmCtx()
    @test WasmMakie.move_to(w, 1.0, 2.0) === Int64(0)
    @test WasmMakie.measure_text_buf_width(w) === 0.0
    @test WasmMakie.fill_text_str(w, "hello", 1.0, 2.0) === Int64(0)

    # A draw program, written once, runs against either ctx
    function program(ctx)
        WasmMakie.begin_path(ctx)
        WasmMakie.move_to(ctx, 1.0, 2.0)
        WasmMakie.line_to(ctx, 3.0, 4.5)
        WasmMakie.set_line_dash4(ctx, 6.0, 4.0, 0.0, 0.0, Int64(2))
        WasmMakie.stroke(ctx)
        return nothing
    end
    program(w) # runs safely natively AND compiles via WasmTarget.METHOD_TABLE

    r1 = RecordingCtx()
    program(r1)
    @test length(r1.commands) == 5
    @test r1.commands[1] == Command(:begin_path, Float64[], Int64[])
    @test r1.commands[2] == Command(:move_to, [1.0, 2.0], Int64[])
    @test r1.commands[4] == Command(:set_line_dash4, [6.0, 4.0, 0.0, 0.0], Int64[2])

    # Command-stream equality: same program ⇒ equal; different ⇒ not
    r2 = RecordingCtx()
    program(r2)
    @test r1.commands == r2.commands
    WasmMakie.line_to(r2, 9.0, 9.0)
    @test r1.commands != r2.commands

    # Int64 args preserved exactly (no float round-trip)
    r3 = RecordingCtx()
    big = Int64(2)^60 + 1
    WasmMakie.text_buf_push(r3, big)
    @test r3.commands[1].iargs == [big]

    # Deterministic value stand-ins track font + buffer state
    r4 = RecordingCtx()
    WasmMakie.set_font(r4, Int64(0), 12.0, Int64(400), Int64(0))
    WasmMakie.text_buf_clear(r4)
    WasmMakie.text_buf_push(r4, Int64(72))
    WasmMakie.text_buf_push(r4, Int64(105))
    @test WasmMakie.measure_text_buf_width(r4) == 0.55 * 12.0 * 2
    @test WasmMakie.measure_text_buf_ascent(r4) == 0.8 * 12.0
    @test WasmMakie.width(r4) == 640.0 && WasmMakie.height(r4) == 480.0
    @test WasmMakie.device_pixel_ratio(r4) == 1.0
    # value ops are themselves part of the recorded stream
    @test r4.commands[end].op === :device_pixel_ratio

    # JSON serialization: exact shape, declaration-order interleaving
    r5 = RecordingCtx()
    WasmMakie.move_to(r5, 1.0, 2.5)
    WasmMakie.arc(r5, 0.0, 0.0, 5.0, 0.0, 3.14, Int64(1))
    json = to_json(r5)
    @test json ==
        "[{\"op\":\"move_to\",\"args\":[1.0,2.5]}," *
            "{\"op\":\"arc\",\"args\":[0.0,0.0,5.0,0.0,3.14,1]}]"
    @test_throws ArgumentError to_json([Command(:move_to, [NaN, 0.0], Int64[])])

    # JSON is parseable (node is the consumer)
    parsed = read(
        `node -e "const a=JSON.parse(process.argv[1]);console.log(a.length)" $json`,
        String,
    )
    @test strip(parsed) == "2"
end

@testset "replay round-trip (F-004)" begin
    # js_specs: generated, complete, JSON-parseable
    specs = WasmMakie.js_specs()
    @test occursin("\"arc\":[\"F64\",\"F64\",\"F64\",\"F64\",\"F64\",\"I64\"]", specs)
    @test occursin("\"begin_path\":[]", specs)
    nops = read(
        `node -e "console.log(Object.keys(JSON.parse(process.argv[1])).length)" $specs`,
        String,
    )
    @test strip(nops) == "75"

    # Record a program exercising every conversion class, then replay it
    # through the REAL glue in node and assert the resulting canvas calls.
    r = RecordingCtx()
    WasmMakie.begin_path(r)
    WasmMakie.move_to(r, 1.0, 2.0)
    WasmMakie.arc(r, 0.0, 0.0, 5.0, 0.0, 3.14, Int64(1))
    WasmMakie.set_line_dash4(r, 6.0, 4.0, 0.0, 0.0, Int64(2))
    WasmMakie.set_line_cap(r, Int64(1))
    WasmMakie.set_font(r, Int64(0), 12.0, Int64(400), Int64(0))
    WasmMakie.text_buf_clear(r)
    WasmMakie.text_buf_push(r, Int64(72))  # 'H'
    WasmMakie.text_buf_push(r, Int64(105)) # 'i'
    WasmMakie.fill_text_buf(r, 10.0, 20.0)
    WasmMakie.img_buf_new(r, Int64(2), Int64(1))
    WasmMakie.img_buf_push_rgba(r, Int64(10), Int64(20), Int64(30), Int64(255))
    WasmMakie.img_buf_push_rgba(r, Int64(40), Int64(50), Int64(60), Int64(255))
    WasmMakie.put_image_buf(r, 0.0, 0.0)
    gid = WasmMakie.gradient_linear_new(r, 0.0, 0.0, 100.0, 0.0)
    @test gid === Int64(0)
    @test WasmMakie.gradient_linear_new(RecordingCtx(), 0.0, 0.0, 1.0, 1.0) === Int64(0)
    WasmMakie.gradient_add_stop(r, gid, 0.0, 255.0, 0.0, 0.0, 1.0)
    WasmMakie.set_fill_gradient(r, gid)
    WasmMakie.stroke(r)
    @test length(r.commands) == 18
    # sequential handle ids mirror the glue
    r9 = RecordingCtx()
    @test WasmMakie.gradient_linear_new(r9, 0.0, 0.0, 1.0, 0.0) === Int64(0)
    @test WasmMakie.gradient_linear_new(r9, 0.0, 0.0, 2.0, 0.0) === Int64(1)
    WasmMakie.gradient_clear_all(r9)
    @test WasmMakie.gradient_linear_new(r9, 0.0, 0.0, 3.0, 0.0) === Int64(0)

    dir = mktempdir()
    glue_path = joinpath(dir, "glue.js")
    write(glue_path, js_glue())
    specs_path = joinpath(dir, "specs.json")
    write(specs_path, specs)
    cmds_path = joinpath(dir, "commands.json")
    write(cmds_path, to_json(r))
    replay_path = joinpath(dirname(@__DIR__), "assets", "replay.js")
    checker = joinpath(@__DIR__, "replay_check.js")
    out = read(`node $checker $glue_path $replay_path $specs_path $cmds_path`, String)
    @test occursin("REPLAY OK: 18 commands round-tripped", out)
end

include(joinpath(dirname(@__DIR__), "reftests", "harness.jl"))
using .Harness

include(joinpath(dirname(@__DIR__), "reftests", "scorer.jl"))
using .RefScorer
using ColorTypes, FixedPointNumbers
import PNGFiles

@testset "reference scorer (F-006)" begin
    white(h, w) = fill(RGBA{N0f8}(1, 1, 1, 1), h, w)

    # identical → 0
    @test compare_images(white(60, 60), white(60, 60)) == 0.0

    # size mismatch → Inf
    @test compare_images(white(60, 60), white(60, 90)) == Inf

    # upstream tiling: ceil(N/30) BOUNDARIES, so 60×60 = one 60×60 tile.
    # A black 30×30 quadrant in white → tile mean = √3·(900/3600) = √3/4
    b = white(60, 60)
    b[1:30, 1:30] .= RGBA{N0f8}(0, 0, 0, 1)
    @test compare_images(white(60, 60), b) ≈ sqrt(3) / 4 atol = 1.0e-3

    # localized (max-tile) sensitivity: 90×90 → boundaries [0,45,90] → four
    # 45×45 tiles. ONE black pixel scores √3/2025 (its tile's mean), NOT the
    # global mean √3/8100
    c = white(90, 90)
    c[5, 5] = RGBA{N0f8}(0, 0, 0, 1)
    @test compare_images(white(90, 90), c) ≈ sqrt(3) / 2025 atol = 1.0e-7
    @test compare_images(white(90, 90), c) > sqrt(3) / 8100

    # file path round-trips through PNG encode/decode
    dir = mktempdir()
    PNGFiles.save(joinpath(dir, "a.png"), white(60, 60))
    PNGFiles.save(joinpath(dir, "b.png"), b)
    @test compare_media(joinpath(dir, "a.png"), joinpath(dir, "b.png")) ≈
        sqrt(3) / 4 atol = 1.0e-3

    # score_directory: 1 pass + 1 fail + 1 missing + 1 new → rate 0.5
    rec = mktempdir()
    ref = mktempdir()
    PNGFiles.save(joinpath(rec, "same.png"), white(60, 60))
    PNGFiles.save(joinpath(ref, "same.png"), white(60, 60))
    PNGFiles.save(joinpath(rec, "diff.png"), white(60, 60))
    PNGFiles.save(joinpath(ref, "diff.png"), b)
    PNGFiles.save(joinpath(ref, "only_ref.png"), white(30, 30))
    PNGFiles.save(joinpath(rec, "only_rec.png"), white(30, 30))
    result = score_directory(rec, ref)
    @test result.total == 2 && result.passed == 1 && result.rate == 0.5
    @test result.scores["same.png"] == 0.0
    @test result.scores["diff.png"] > 0.05
    @test occursin("same.png", read(joinpath(rec, "scores.tsv"), String))
    @test strip(read(joinpath(rec, "missing_files.txt"), String)) == "only_ref.png"
    @test strip(read(joinpath(rec, "new_files.txt"), String)) == "only_rec.png"

    # the pinned reference tarball is fetchable (HEAD only — no download).
    # NUL is Windows' null device; curl -o /dev/null errors (write error 23) there.
    null_sink = Sys.iswindows() ? "NUL" : "/dev/null"
    code = strip(read(
        `curl -sIL -o $null_sink -w "%{http_code}" $(RefScorer.refimages_url())`,
        String,
    ))
    @test code == "200"
end

@testset "headless render harness (F-005)" begin
    # red rect program → real Chromium pixels
    r = RecordingCtx()
    WasmMakie.set_fill_rgba(r, 255.0, 0.0, 0.0, 1.0)
    WasmMakie.fill_rect(r, 10.0, 10.0, 100.0, 50.0)
    res = render_commands(
        to_json(r);
        width = 200,
        height = 100,
        probes = [(12, 12), (5, 5), (150, 80)],
    )
    if res === nothing
        _playwright_skip_or_fail()
    else
        @test res.png[1:8] == UInt8[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
        @test png_dims(res.png) == (200, 100)
        @test res.pixels[(12, 12)] == (255, 0, 0, 255) # inside the rect
        @test res.pixels[(5, 5)] == (0, 0, 0, 0)       # outside: transparent
        @test res.pixels[(150, 80)] == (0, 0, 0, 0)

        # stroked thick line: midpoint is opaque black
        r2 = RecordingCtx()
        WasmMakie.begin_path(r2)
        WasmMakie.set_line_width(r2, 10.0)
        WasmMakie.move_to(r2, 0.0, 50.0)
        WasmMakie.line_to(r2, 200.0, 50.0)
        WasmMakie.stroke(r2)
        res2 = render_commands(to_json(r2); width = 200, height = 100, probes = [(100, 50)])
        @test res2.pixels[(100, 50)] == (0, 0, 0, 255)

        # page errors propagate with the JS message
        bad = "[{\"op\":\"begin_path\",\"args\":[1.0]}]" # arity mismatch
        @test_throws Harness.PageError render_commands(bad)
    end
end

include(joinpath(dirname(@__DIR__), "reftests", "wasm_compile.jl"))
using .WasmCompile

# F-007 probe: exercises the two NEW import patterns — a value-returning f64
# import (measure_text_buf_width) whose result is both used for drawing and
# returned, and the buffered-byte image path.
function f007_probe()
    canvas_set_fill_rgba(255.0, 0.0, 0.0, 1.0)
    canvas_fill_rect(10.0, 10.0, 100.0, 50.0)
    canvas_set_font(Int64(0), 12.0, Int64(400), Int64(0))
    canvas_text_buf_clear()
    canvas_text_buf_push(Int64(72))  # 'H'
    canvas_text_buf_push(Int64(105)) # 'i'
    w = canvas_measure_text_buf_width()
    canvas_fill_text_buf(10.0, 80.0)
    canvas_fill_rect(0.0, 90.0, w, 5.0)
    canvas_img_buf_new(Int64(2), Int64(1))
    canvas_img_buf_push_rgba(Int64(0), Int64(255), Int64(0), Int64(255))
    canvas_img_buf_push_rgba(Int64(0), Int64(0), Int64(255), Int64(255))
    canvas_put_image_buf(150.0, 10.0)
    return w
end

@testset "WasmTarget e2e import proof (F-007)" begin
    bytes = compile_with_canvas(Any[(f007_probe, (), "f007_probe")])
    @test bytes isa Vector{UInt8}
    @test length(bytes) > 8
    @test bytes[1:4] == UInt8[0x00, 0x61, 0x73, 0x6D] # \0asm

    # node: value-returning import + byte crossing, against a logging ctx
    dir = mktempdir()
    wasm_path = joinpath(dir, "probe.wasm")
    write(wasm_path, bytes)
    glue_path = joinpath(dir, "glue.js")
    write(glue_path, js_glue())
    checker = joinpath(@__DIR__, "wasm_e2e_check.js")
    out = read(`node $checker $wasm_path $glue_path f007_probe`, String)
    @test occursin("WASM E2E OK", out)
    @test occursin("result=42", out)

    # browser: the same module against a REAL canvas — pixels prove it
    res = render_wasm(
        bytes,
        "f007_probe";
        width = 200,
        height = 100,
        probes = [(12, 12), (150, 10), (151, 10), (2, 92), (199, 99)],
    )
    if res === nothing
        _playwright_skip_or_fail()
    else
        @test res.pixels[(12, 12)] == (255, 0, 0, 255)  # red rect
        @test res.pixels[(150, 10)] == (0, 255, 0, 255) # image px 1: green
        @test res.pixels[(151, 10)] == (0, 0, 255, 255) # image px 2: blue
        # the rect drawn with the REAL measured text width: its left edge is
        # opaque red (measureText('Hi') at 12px is comfortably > 2px wide)
        @test res.pixels[(2, 92)] == (255, 0, 0, 255)
        @test res.pixels[(199, 99)] == (0, 0, 0, 0) # untouched corner
    end
end

@testset "static core: Figure/Axis/theme (C-001)" begin
    fig = Figure()
    @test fig.width == 600.0 && fig.height == 450.0
    @test fig.backgroundcolor == (1.0, 1.0, 1.0, 1.0)
    @test fig.padding == 16.0
    @test fig.rowgap == 18.0 && fig.colgap == 18.0
    @test isempty(fig.axes)

    fig2 = Figure(size = (800, 300), figure_padding = 8)
    @test fig2.width == 800.0 && fig2.height == 300.0
    @test fig2.padding == 8.0

    gp = fig[2, 3]
    @test gp isa GridPosition
    @test gp.row == 2 && gp.col == 3

    ax = Axis(fig[1, 1]; title = "T", xlabel = "x", ylabel = "y")
    @test length(fig.axes) == 1 && fig.axes[1] === ax
    @test ax.row == 1 && ax.col == 1
    @test ax.title == "T" && ax.xlabel == "x" && ax.ylabel == "y"
    @test isnan(ax.xmin) && isnan(ax.ymax)              # automatic limits
    @test ax.titlesize == 14.0 && ax.xlabelsize == 14.0 # titlesize @inherit(:fontsize)

    Axis(fig[2, 2])
    @test WasmMakie.grid_extents(fig) == (2, 2)

    # Wong palette: exact Makie values, mod-7 cycle
    @test cycle_color(1) == (0.0, 114 / 255, 178 / 255, 1.0)
    @test cycle_color(7) == (240 / 255, 228 / 255, 66 / 255, 1.0)
    @test cycle_color(8) == cycle_color(1)

    @test WasmMakie.THEME_FONTSIZE == 14.0
    @test WasmMakie.THEME_LINEWIDTH == 1.5
    @test WasmMakie.THEME_MARKERSIZE == 9.0
end

# C-002 lives in its own file: CI runs it as a SEPARATE process first
# (WASMMAKIE_SKIP_C002=1 here) because the parent-side subprocess IO trips a
# heap-state-dependent Julia 1.12 GC segfault — see test/c002_parity.jl.
if get(ENV, "WASMMAKIE_SKIP_C002", "") == "1"
    @info "C-002 parity oracle skipped here — runs as a separate CI step (test/c002_parity.jl)"
else
    include("c002_parity.jl")
end

@testset "tick label formatting (C-003) — Makie oracle hardcoded" begin
    # oracle: Makie.format_ticks_plain outputs captured live from 0.24.11
    F = WasmMakie.format_ticks_plain
    @test F([0.0, 5.0, 10.0]) == ["0", "5", "10"]
    @test F([0.0, 0.25, 0.5, 0.75, 1.0]) == ["0.00", "0.25", "0.50", "0.75", "1.00"]
    @test F([-5.0, 0.0, 5.0]) == ["−5", "0", "5"]
    @test F([0.001, 0.0015, 0.002]) == ["0.0010", "0.0015", "0.0020"]
    @test F([1234.5, 1235.0, 1236.7]) == ["1234.5", "1235.0", "1236.7"]
    @test F([-273.15, -100.0, 0.0]) == ["−273.15", "−100.00", "0.00"]
    @test F([1.0e6, 2.0e6]) == ["1000000", "2000000"]
    @test F([0.0, 1.0e-9, 2.0e-9]) == ["0.000000000", "0.000000001", "0.000000002"]

    # auto: plain ranges → plain TickLabels
    auto1 = WasmMakie.format_ticks_auto([0.0, 5.0, 10.0])
    @test auto1 ==
        [
            WasmMakie.TickLabel("0", ""),
            WasmMakie.TickLabel("5", ""),
            WasmMakie.TickLabel("10", ""),
        ]
    # auto: tiny spans → scientific (oracle: rich("1","×10",sup("−9")) etc.)
    auto2 = WasmMakie.format_ticks_auto([0.0, 1.0e-9, 2.0e-9])
    @test auto2 ==
        [
            WasmMakie.TickLabel("0", ""),
            WasmMakie.TickLabel("1×10", "−9"),
            WasmMakie.TickLabel("2×10", "−9"),
        ]
    # mixed-precision scientific keeps aligned padding (upstream can_strip=false)
    auto3 = WasmMakie.format_ticks_auto([1.5e-7, 2.0e-7])
    @test auto3[1].sup == "−7" && auto3[2].sup == "−7"
    @test endswith(auto3[1].text, "×10") && startswith(auto3[1].text, "1.5")
end

@testset "colormaps + interpolation (C-004) — Makie oracle hardcoded" begin
    @test length(WasmMakie.VIRIDIS) == 256
    @test eltype(WasmMakie.VIRIDIS) === UInt32
    @test all(c -> all(0.0 .<= WasmMakie._unpack_rgb(c) .<= 1.0), WasmMakie.VIRIDIS)

    # oracle samples captured from Makie.interpolated_getindex(to_colormap(:viridis), t)
    oracle = [
        (0.0, (0.26700401306152344, 0.004873999860137701, 0.3294149935245514, 1.0)),
        (0.25, (0.23022274672985077, 0.32129722833633423, 0.5454879999160767, 1.0)),
        (0.5, (0.12814849615097046, 0.565106987953186, 0.5508924722671509, 1.0)),
        (0.75, (0.36285924911499023, 0.7866950035095215, 0.386588990688324, 1.0)),
        (1.0, (0.9932479858398438, 0.9061570167541504, 0.14393599331378937, 1.0)),
        (0.123, (0.2793009877204895, 0.17238421738147736, 0.4812380075454712, 1.0)),
    ]
    for (t, want) in oracle
        got = WasmMakie.colormap_color(t)
        @test all(abs.(got .- want) .< (1.0 / 255.0 + 1.0e-7)) # UInt32 LUT matches 8-bit canvas output
    end

    # range-normalized variant clamps and maps
    @test WasmMakie.interpolated_getindex(WasmMakie.VIRIDIS, 5.0, 0.0, 10.0) ==
        WasmMakie.colormap_color(0.5)
    @test WasmMakie.interpolated_getindex(WasmMakie.VIRIDIS, -3.0, 0.0, 10.0) ==
        WasmMakie.colormap_color(0.0)
    @test_throws ErrorException WasmMakie.interpolated_getindex(
        WasmMakie.VIRIDIS,
        1.0,
        2.0,
        2.0,
    )
    @test_throws ErrorException WasmMakie.interpolated_getindex(WasmMakie.VIRIDIS, NaN)
end

# C-005 kernel at top level so WasmTarget gets clean typed IR
function geom_kernel_c005(x::Float64, y::Float64)::Float64
    T = WasmMakie.mat4_mul(
        WasmMakie.mat4_viewport(640.0, 480.0),
        WasmMakie.mat4_translation_scale(0.1, 0.2, 0.0, 2.0, 2.0, 1.0),
    )
    p = WasmMakie.project_px(T, x, y)
    return p.x + p.y
end

@testset "geometry types + WasmTarget decision (C-005)" begin
    M = WasmMakie
    # identity behaves
    v = M.mat4_vec4(M.MAT4_I, M.Vec4(1.0, 2.0, 3.0, 1.0))
    @test (v.x, v.y, v.z, v.w) == (1.0, 2.0, 3.0, 1.0)
    # column-major getindex
    T = M.mat4_translation_scale(7.0, 8.0, 9.0, 2.0, 3.0, 4.0)
    @test T[1, 1] == 2.0 && T[2, 2] == 3.0 && T[3, 3] == 4.0
    @test T[1, 4] == 7.0 && T[2, 4] == 8.0 && T[3, 4] == 9.0
    # composition: scale then translate
    p = M.mat4_vec4(T, M.Vec4(1.0, 1.0, 1.0, 1.0))
    @test (p.x, p.y, p.z) == (9.0, 11.0, 13.0)
    # mat4_mul against hand-computed product
    A = M.mat4_translation_scale(1.0, 0.0, 0.0, 2.0, 1.0, 1.0)
    B = M.mat4_translation_scale(0.0, 3.0, 0.0, 1.0, 5.0, 1.0)
    AB = M.mat4_mul(A, B)
    q = M.mat4_vec4(AB, M.Vec4(1.0, 1.0, 0.0, 1.0))
    qq = M.mat4_vec4(A, M.mat4_vec4(B, M.Vec4(1.0, 1.0, 0.0, 1.0)))
    @test (q.x, q.y) == (qq.x, qq.y)
    # viewport: ndc (0,0) → center, (1,1) → top-right (y-down)
    V = M.mat4_viewport(640.0, 480.0)
    c = M.project_px(V, 0.0, 0.0)
    @test (c.x, c.y) == (320.0, 240.0)
    tr = M.project_px(V, 1.0, 1.0)
    @test (tr.x, tr.y) == (640.0, 0.0)

    # THE DECISION GATE: the geometry kernel compiles through WasmTarget and
    # matches native bit-for-bit in node. (StaticArrays' equivalent compiled
    # at 14.6KB vs our 4.7KB; ntuple-closure form overflowed the compiler —
    # WTGAP queued for W-003.)
    native = geom_kernel_c005(0.25, -0.5)
    # Bundle-size decisions belong to WT's production pipeline, not its raw
    # unoptimized/debug artifact (which intentionally retains closed-world type
    # metadata for diagnostics). The optimized bytes are also what hosts ship.
    bytes = WasmTarget.compile(geom_kernel_c005, (Float64, Float64); optimize = true)
    @test length(bytes) > 8 && length(bytes) < 10_000
    dir = mktempdir()
    wasm_path = joinpath(dir, "geom.wasm")
    write(wasm_path, bytes)
    # pass the path as argv (not interpolated into the JS string literal): a
    # Windows path's backslashes would otherwise be mangled as JS escapes.
    out = read(
        `node -e "
      const fs = require('fs');
      WebAssembly.instantiate(fs.readFileSync(process.argv[1]), {Math:{pow:Math.pow}}).then(m => {
        console.log(m.instance.exports.geom_kernel_c005(0.25, -0.5));
      });" $wasm_path`,
        String,
    )
    @test parse(Float64, strip(out)) === native
end

@testset "plot structs + API (C-007)" begin
    fig = Figure()
    ax = Axis(fig[1, 1])

    # lines!: cycle color, range input, function input
    l1 = lines!(ax, 0:0.5:10, [sin(v) for v in 0:0.5:10])
    @test l1.color == cycle_color(1)
    @test l1.linewidth == 1.5 && l1.linestyle == WasmMakie.LINESTYLE_SOLID
    @test length(l1.x) == 21 && l1.x[2] == 0.5
    l2 = lines!(ax, 0:1.0:5, sin; color = :red, linestyle = :dash)
    @test l2.color == (1.0, 0.0, 0.0, 1.0)
    @test l2.linestyle == WasmMakie.LINESTYLE_DASH
    @test l2.y[1] == sin(0.0) && l2.y[end] == sin(5.0)

    # scatter!: every plot type counts its own colors (Makie `get_cycle_index!`)
    s1 = scatter!(ax, [1, 2, 3], [4, 5, 6])
    @test s1.color == cycle_color(1)
    @test lines!(Axis(fig[1, 2]), [1, 2], [1, 2]).color == cycle_color(1)
    @test s1.markersize == 9.0 && s1.marker == WasmMakie.MARKER_CIRCLE
    @test s1.strokewidth == 0.0

    # barplot!: defaults from Makie (gap 0.2), limits reach to 0 AND include
    # the bar rectangles (width (1-gap)·step = 0.8 → ±0.4; L-004 oracle fix)
    b1 = barplot!(ax, [1, 2], [3.0, -1.0]; color = (0.0, 0.0, 1.0, 1.0))
    @test b1.gap == 0.2
    @test b1.width == 0.8
    @test WasmMakie.data_limits(b1) == (0.6, 2.4, -1.0, 3.0)

    # heatmap!: centers→edges conversion + edges passthrough
    h1 = heatmap!(ax, [1.0, 2.0], [10.0, 20.0], [1.0 2.0; 3.0 4.0])
    @test h1.xs == [0.5, 1.5, 2.5] # centers expanded to edges
    @test h1.ys == [5.0, 15.0, 25.0]
    h2 = heatmap!(ax, [0, 1, 2], [0, 1, 2], [1.0 2.0; 3.0 4.0])
    @test h2.xs == [0.0, 1.0, 2.0] # already edges
    @test isnan(h2.colorrange_min)

    # image!: column-major flattening
    px = [
        (1.0, 0.0, 0.0, 1.0) (0.0, 1.0, 0.0, 1.0)
        (0.0, 0.0, 1.0, 1.0) (1.0, 1.0, 0.0, 1.0)
    ]
    i1 = image!(ax, (0, 10), (0, 20), px)
    @test i1.ni == 2 && i1.nj == 2
    @test i1.pixels[1] == (1.0, 0.0, 0.0, 1.0) # [1,1]
    @test i1.pixels[2] == (0.0, 0.0, 1.0, 1.0) # [2,1] (column-major)
    @test WasmMakie.data_limits(i1) == (0.0, 10.0, 0.0, 20.0)

    # draw order tracks every call in sequence
    @test ax.plot_order ==
        [
            (WasmMakie.PLOT_LINES, 1),
            (WasmMakie.PLOT_LINES, 2),
            (WasmMakie.PLOT_SCATTER, 1),
            (WasmMakie.PLOT_BARPLOT, 1),
            (WasmMakie.PLOT_HEATMAP, 1),
            (WasmMakie.PLOT_HEATMAP, 2),
            (WasmMakie.PLOT_IMAGE, 1),
        ]

    # NaN-tolerant data limits
    l3 = lines!(ax, [1.0, NaN, 3.0], [5.0, NaN, 7.0])
    @test WasmMakie.data_limits(l3) == (1.0, 3.0, 5.0, 7.0)

    # named colors error loudly on unknowns
    @test_throws ErrorException lines!(ax, [1, 2], [1, 2]; color = :no_such_color)
end

@testset "axis resolution: limits + locateticks + protrusions (C-008)" begin
    # locateticks parity — oracle outputs from Makie.locateticks(lo, hi, 5)
    L = WasmMakie.locateticks
    @test L(0.9, 3.1, 5) == [1.0, 1.5, 2.0, 2.5, 3.0]
    @test L(0.0, 10.0, 5) == [0.0, 2.0, 4.0, 6.0, 8.0, 10.0]
    @test L(4.8, 9.2, 5) == [5.0, 6.0, 7.0, 8.0, 9.0]
    @test L(-5.0, 5.0, 5) == [-4.0, -2.0, 0.0, 2.0, 4.0]
    @test L(0.001, 0.0023, 5) == [0.0012, 0.0015, 0.0018, 0.0021]
    @test L(-273.15, 0.0, 5) == [-240.0, -180.0, -120.0, -60.0, 0.0]
    @test L(0.0, 1.0e6, 5) == [0.0, 200000.0, 400000.0, 600000.0, 800000.0, 1.0e6]
    @test L(2.5, 7.5, 5) == [3.0, 4.0, 5.0, 6.0, 7.0]

    # final_limits — oracle: Makie ax.finallimits
    fig = Figure()
    ax = Axis(fig[1, 1])
    lines!(ax, [1.0, 2.0, 3.0], [5.0, 9.0, 7.0])
    lims = WasmMakie.final_limits(ax)
    @test all(abs.(lims .- (0.9, 3.1, 4.8, 9.2)) .< 1.0e-6)
    # empty axis → (0, 10, 0, 10)
    ax2 = Axis(Figure()[1, 1])
    @test WasmMakie.final_limits(ax2) == (0.0, 10.0, 0.0, 10.0)
    # degenerate y span → default (oracle behavior)
    ax3 = Axis(Figure()[1, 1])
    lines!(ax3, [1.0, 2.0], [5.0, 5.0])
    @test WasmMakie.final_limits(ax3)[3:4] == (0.0, 10.0)
    # user override wins per side
    ax.ymin = 0.0
    @test WasmMakie.final_limits(ax)[3] == 0.0
    @test abs(WasmMakie.final_limits(ax)[4] - 9.2) < 1.0e-6
    ax.ymin = NaN

    # resolve_axis end-to-end
    res = WasmMakie.resolve_axis(ax)
    @test res.xticks == [1.0, 1.5, 2.0, 2.5, 3.0]
    @test all(res.xmin .<= res.xticks .<= res.xmax)
    @test res.xticklabels[1] == WasmMakie.TickLabel("1.0", "")
    @test length(res.yticklabels) == length(res.yticks)

    # protrusions: EXACT Makie parity (T-005; oracle 2026-06-11: empty default
    # axis → yticks [0,5,10], labels 0/5/10, left 24.568, bottom 23.31)
    res2 = WasmMakie.resolve_axis(ax2)
    @test res2.xticks == [0.0, 5.0, 10.0] # Wilkinson, not locateticks
    @test [l.text for l in res2.xticklabels] == ["0", "5", "10"]
    @test abs(res2.prot.b - 23.31) < 1.0e-9
    @test abs(res2.prot.l - 24.568) < 1.0e-3 # Makie reports Float32
    @test res2.prot.t == 0.0 && res2.prot.r == 0.0
    # labels/title add protrusion
    ax4 = Axis(Figure()[1, 1]; title = "T", xlabel = "x", ylabel = "y")
    res4 = WasmMakie.resolve_axis(ax4)
    @test res4.prot.b > res2.prot.b
    @test res4.prot.l > res2.prot.l
    @test res4.prot.t > 0.0
end

@testset "axis decorations complete (L-001)" begin
    ax = Axis(Figure()[1, 1]; title = "T", subtitle = "S", xlabel = "x", ylabel = "y")
    @test ax.titlesize == 14.0 && ax.subtitlesize == 14.0 # @inherit(:fontsize)
    @test ax.xgridvisible && !ax.xminorgridvisible && !ax.xminorticksvisible

    # subtitle adds top protrusion on top of the title block
    res = WasmMakie.resolve_axis(ax)
    axt = Axis(Figure()[1, 1]; title = "T", xlabel = "x", ylabel = "y")
    rest = WasmMakie.resolve_axis(axt)
    @test res.prot.t ≈ rest.prot.t + 1.165 * 14.0 # subtitlegap 0

    # hide functions flip the right flags and shrink protrusions
    hidedecorations!(ax)
    @test !ax.xlabelvisible && !ax.yticklabelsvisible && !ax.xgridvisible
    @test ax.titlevisible # title NOT hidden (Makie parity)
    resh = WasmMakie.resolve_axis(ax)
    @test resh.prot.b == 0.0 && resh.prot.l == 0.0
    hidespines!(ax, :t, :r)
    @test !ax.topspinevisible && !ax.rightspinevisible && ax.leftspinevisible

    # minor positions: IntervalsBetween(2) = midpoints
    @test WasmMakie._minor_positions([0.0, 1.0, 2.0], Int64(2)) == [0.5, 1.5]
    @test WasmMakie._minor_positions([0.0, 1.0], Int64(4)) == [0.25, 0.5, 0.75]
    @test isempty(WasmMakie._minor_positions([0.0, 1.0], Int64(1)))

    # render stream reflects visibility: hidden axis => no text at all
    fig = Figure(size = (300, 200))
    axh = Axis(fig[1, 1])
    lines!(axh, [0.0, 1.0], [0.0, 1.0])
    hidedecorations!(axh)
    hidespines!(axh)
    r = RecordingCtx()
    render!(fig, r)
    @test !any(c -> c.op === :fill_text_str || c.op === :fill_text_buf, r.commands)
    # bold title op present when titled
    fig2 = Figure(size = (300, 200))
    ax4 = Axis(fig2[1, 1]; title = "T")
    ax4.xminorgridvisible = true
    lines!(ax4, [0.0, 1.0], [0.0, 1.0])
    r2 = RecordingCtx()
    render!(fig2, r2)
    @test any(c -> c.op === :set_font && c.iargs[2] == 700, r2.commands)
end

@testset "axislegend (L-002)" begin
    fig = Figure(size = (300, 200))
    ax = Axis(fig[1, 1])
    lines!(ax, [0.0, 1.0], [0.0, 1.0]; label = "a")
    scatter!(ax, [0.5], [0.5]; label = "b")
    barplot!(ax, [1.0], [1.0]) # unlabeled — excluded
    @test !ax.legend_active
    axislegend(ax; position = :lb, nbanks = 2)
    @test ax.legend_active && ax.legend_halign == 0 && ax.legend_valign == 0
    @test ax.legend_nbanks == 2
    r = RecordingCtx()
    render!(fig, r)
    # legend frame stroke + two label texts drawn after the plots
    texts = count(c -> c.op === :fill_text_str || c.op === :fill_text_buf, r.commands)
    @test texts >= 2 # tick labels + 2 legend labels
    # no labels -> no legend even when active
    fig2 = Figure(size = (300, 200))
    ax2 = Axis(fig2[1, 1])
    lines!(ax2, [0.0, 1.0], [0.0, 1.0])
    axislegend(ax2)
    r2 = RecordingCtx()
    render!(fig2, r2)
    rn = RecordingCtx()
    fig3 = Figure(size = (300, 200))
    ax3 = Axis(fig3[1, 1])
    lines!(ax3, [0.0, 1.0], [0.0, 1.0])
    render!(fig3, rn)
    @test length(r2.commands) == length(rn.commands) # legend was a no-op
end

@testset "Colorbar (L-003)" begin
    fig = Figure(size = (300, 200))
    ax = Axis(fig[1, 1])
    hm = heatmap!(ax, [0, 1, 2, 3], [0, 1, 2], [1.0 4.0; 2.0 5.0; 3.0 6.0])
    cb = Colorbar(fig[1, 2], hm)
    @test cb.lo == 1.0 && cb.hi == 6.0 # linked to heatmap data range
    @test cb.vertical
    @test length(fig.colorbars) == 1
    @test WasmMakie.grid_extents(fig) == (1, 2)
    # explicit limits + label
    fig2 = Figure(size = (300, 200))
    Axis(fig2[1, 1])
    cb2 = Colorbar(fig2[1, 2]; limits = (0.0, 10.0), label = "level")
    p = WasmMakie._colorbar_protrusions(cb2)
    @test p.r > 5.0 # ticks + labels + label space on the right
    @test p.l == 0.0 && p.t == 0.0
    # stream: image strip + spine + ticks + label drawn
    r = RecordingCtx()
    render!(fig, r)
    @test any(c -> c.op === :img_buf_new, r.commands)
    @test any(c -> c.op === :draw_image_buf, r.commands)
    # horizontal variant renders too
    fig3 = Figure(size = (300, 200))
    Axis(fig3[2, 1])
    Colorbar(fig3[1, 1]; limits = (0.0, 1.0), vertical = false)
    r3 = RecordingCtx()
    render!(fig3, r3)
    @test any(c -> c.op === :img_buf_new, r3.commands)
end

@testset "GridLayout spans + sizes (L-004)" begin
    fig = Figure(size = (400, 300))
    ax = Axis(fig[1, 1:2])
    @test ax.row == 1 && ax.col == 1 && ax.row2 == 1 && ax.col2 == 2
    Axis(fig[2, 1])
    Axis(fig[2, 2])
    @test WasmMakie.grid_extents(fig) == (2, 2)
    colsize!(fig, 1, Relative(0.3))
    rowsize!(fig, 2, 120)
    @test fig.colsizes[1].kind == WasmMakie.SIZE_RELATIVE
    @test fig.rowsizes[2].kind == WasmMakie.SIZE_FIXED && fig.rowsizes[2].value == 120.0
    r = RecordingCtx()
    render!(fig, r)
    @test length(r.commands) > 100 # renders without error
    # span rect really unions cells: the wide axis bg covers > half the width
    bg = nothing
    count_fr = 0
    for c in r.commands
        if c.op === :fill_rect
            count_fr += 1
            count_fr == 2 && (bg = c) # 1st = figure bg, 2nd = first axis bg
        end
    end
    @test bg !== nothing && bg.fargs[3] > 200.0 # spans both columns of a 400w figure
    # vertical span for colorbars
    fig2 = Figure(size = (300, 300))
    Axis(fig2[1, 1])
    Axis(fig2[2, 1])
    cb = Colorbar(fig2[1:2, 2]; limits = (0.0, 1.0))
    @test cb.row == 1 && cb.row2 == 2
    r2 = RecordingCtx()
    render!(fig2, r2)
    @test any(c -> c.op === :img_buf_new, r2.commands)
end

@testset "wave-1 annotation recipes (R-002 partial)" begin
    fig = Figure(size = (300, 200))
    ax = Axis(fig[1, 1])
    lines!(ax, [0.0, 2.0], [0.0, 2.0])
    h = hlines!(ax, [0.5, 1.5]; color = :red)
    @test h.horizontal && h.values == [0.5, 1.5]
    v = vlines!(ax, 1.0)
    @test !v.horizontal
    sp = hspan!(ax, 0.2, 0.4; color = (0.1, 0.2, 0.3, 0.4))
    @test sp.los == [0.2] && sp.his == [0.4]
    ab = ablines!(ax, 1.0, -0.5)
    @test ab.intercepts == [1.0] && ab.slopes == [-0.5]
    sg = linesegments!(ax, [0.0, 1.0, 1.0, 2.0], [0.0, 0.0, 1.0, 1.0])
    @test length(sg.x) == 4
    # limits: hlines extend y only; ablines never affect autolimits
    axh = Axis(Figure()[1, 1])
    lines!(axh, [0.0, 1.0], [0.0, 1.0])
    hlines!(axh, [5.0])
    lims = WasmMakie.final_limits(axh)
    @test lims[4] > 5.0 # y grew to include the hline
    @test lims[2] < 1.1 # x untouched
    axa = Axis(Figure()[1, 1])
    lines!(axa, [0.0, 1.0], [0.0, 1.0])
    ablines!(axa, 100.0, 0.0)
    @test WasmMakie.final_limits(axa)[4] < 1.1 # ablines ignored
    # scatterlines = lines + scatter sharing color
    axs = Axis(Figure()[1, 1])
    sl = scatterlines!(axs, [0.0, 1.0], [0.0, 1.0])
    @test length(axs.lines) == 1 && length(axs.scatters) == 1
    @test axs.lines[1].color == axs.scatters[1].color
    # render smoke
    r = RecordingCtx()
    render!(fig, r)
    @test length(r.commands) > 120
end

@testset "Makie-compatible limits and polygon API" begin
    fig = Figure()
    ax = Axis(fig[1, 1])
    lines!(ax, [0.0, 10.0], [1.0, 3.0])
    xlims!(ax, -2, 8)
    ylims!(ax, (nothing, 4))
    @test WasmMakie.final_limits(ax) == (-2.0, 8.0, 0.9, 4.0)
    limits!(ax, (8, -2), (-1, 5))
    # High to low flips the axis and keeps the limits sorted (Makie axis.jl, `xlims!`).
    @test WasmMakie.final_limits(ax) == (-2.0, 8.0, -1.0, 5.0)
    @test ax.xreversed && !ax.yreversed
    xlims!(ax, -2, 8)
    @test !ax.xreversed
    @test_throws ErrorException xlims!(ax, 3, 3)
    @test_throws ErrorException Axis(Figure()[1, 1]; limits = (8, -2, nothing, nothing))
    @test_throws ErrorException Axis3(Figure()[1, 1]; limits = (nothing, (2, 1), nothing))
    autolimits!(ax)
    @test WasmMakie.final_limits(ax) == (-0.5, 10.5, 0.9, 3.1)

    p = poly!(
        ax,
        [(0.0, 0.0), (2.0, 0.0), (1.0, 3.0)];
        color = :red,
        strokecolor = :blue,
        strokewidth = 2,
    )
    @test p.xs == [0.0, 2.0, 1.0] && p.ys == [0.0, 0.0, 3.0]
    @test WasmMakie.data_limits(p) == (0.0, 2.0, 0.0, 3.0)
    @test p.strokewidth == 2.0
    p2 = poly!(ax, [3, 4, 3], [0, 1, 2])
    @test p2.xs == [3.0, 4.0, 3.0]
    r = RecordingCtx()
    render!(fig, r)
    @test any(c -> c.op === :fill_nonzero, r.commands)
end

@testset "wave-1 stats recipes (R-002 complete)" begin
    ax = Axis(Figure()[1, 1])
    st = stairs!(ax, [0.0, 1.0, 2.0], [0.0, 1.0, 0.5])
    # :pre expansion doubles interior points (Makie stairs.jl verbatim)
    @test st.x == [0.0, 0.0, 1.0, 1.0, 2.0]
    @test st.y == [0.0, 1.0, 1.0, 0.5, 0.5]
    st2 = stairs!(ax, [0.0, 1.0, 2.0], [0.0, 1.0, 0.5]; step = :post)
    @test st2.x == [0.0, 1.0, 1.0, 2.0, 2.0]
    @test st2.y == [0.0, 0.0, 1.0, 1.0, 0.5]
    st3 = stairs!(ax, [0.0, 2.0], [0.0, 1.0]; step = :center)
    @test st3.x == [0.0, 1.0, 1.0, 2.0]

    # hist: right-open edge binning (0.2 belongs to bin 2, not 1). Counts
    # match Makie's range-based edges (ULP-sensitive: edges[3] =
    # 0.30000000000000004 puts 0.3 in bin 2 — corpus oracle confirms, 0.217)
    axh = Axis(Figure()[1, 1])
    hb = hist!(axh, [0.1, 0.2, 0.2, 0.3, 0.45, 0.5, 0.5, 0.55, 0.7, 0.9]; bins = 8)
    @test hb.y == [1.0, 3.0, 0.0, 3.0, 1.0, 1.0, 0.0, 1.0]
    @test sum(hb.y) == 10.0
    # One width per bin (Makie stats/hist.jl:9)
    @test length(hb.widths) == 8 && all(w -> w ≈ (nextfloat(0.9) - 0.1) / 8, hb.widths)
    # patchcolor is the palette blended with the background: lerp(bg, c, 0.8) (Makie theming.jl:22)
    patch1 = (0.2 .+ 0.8 .* cycle_color(1)[1:3]..., 1.0)
    @test all(isapprox.(hb.color, patch1; atol = 1.0e-6))

    # errorbars/rangebars are segment pairs
    axe = Axis(Figure()[1, 1])
    eb = errorbars!(axe, [1.0], [2.0], [0.5])
    @test eb.x == [1.0, 1.0] && eb.y == [1.5, 2.5]
    rb = rangebars!(axe, [3.0], [0.0], [1.0])
    @test rb.y == [0.0, 1.0]

    # stem = trunk + stems + heads
    axs = Axis(Figure()[1, 1])
    stem!(axs, [1.0, 2.0], [0.5, -0.5])
    @test length(axs.lines) == 1 && length(axs.segments) == 1 && length(axs.scatters) == 1

    # density: vendored Silverman KDE integrates to ~1
    axd = Axis(Figure()[1, 1])
    d = density!(axd, [0.1, 0.2, 0.25, 0.3, 0.5, 0.55, 0.6, 0.9])
    @test length(d.x) == 200
    stepw = d.x[2] - d.x[1]
    @test abs(sum(d.y) * stepw - 1.0) < 0.02
    @test all(d.y .>= 0.0)
end

@testset "wave-2 composites (R-003 partial)" begin
    ax = Axis(Figure()[1, 1])
    b = band!(ax, [0.0, 1.0], [0.0, 0.5], [1.0, 1.5])
    @test b.color[4] == 1.0 # opaque blended palette (Makie theming.jl:22)
    @test WasmMakie.data_limits(b) == (0.0, 1.0, 0.0, 1.5)

    axp = Axis(Figure()[1, 1])
    pie!(axp, [1.0, 1.0, 2.0])
    # One poly plot with three slices. A slice has ceil(degrees) arc points and
    # the center (Makie pie.jl:62)
    @test length(axp.polys) == 1
    @test axp.polys[1].separate
    @test axp.polys[1].ring_starts == [1, 92, 183]
    @test length(axp.polys[1].xs) == 182 + 181
    @test WasmMakie.data_limits(axp.polys[1])[1] >= -1.0

    axb = Axis(Figure()[1, 1])
    boxplot!(axb, [1.0, 1, 1, 1, 1, 1], [1.0, 2, 3, 4, 5, 19])
    @test length(axb.polys) == 1    # one box
    @test length(axb.scatters) == 1 # 19 is an outlier (1.5 IQR fence)
    @test axb.scatters[1].y == [19.0]
    @test length(axb.segments) == 2 # whiskers, and the median (Makie boxplot.jl:216, crossbar.jl:151)
    # box spans q25..q75 of [1..5,19]
    @test minimum(axb.polys[1].ys) == WasmMakie._quantile7([1.0, 2, 3, 4, 5, 19], 0.25)

    axv = Axis(Figure()[1, 1])
    violin!(axv, [1.0, 1, 1, 1, 1], [1.0, 2, 3, 4, 5])
    @test length(axv.polys) == 1
    @test length(axv.polys[1].xs) == 402 # mirrored 200-point KDE closed at the center (Makie violin.jl:195)
    # body is symmetric about the group center
    @test abs((maximum(axv.polys[1].xs) - 1.0) - (1.0 - minimum(axv.polys[1].xs))) < 1.0e-9
end

@testset "grouped/stacked bars + crossbar + series + waterfall (R-003)" begin
    # dodge: Makie shift/scale formulas
    ax = Axis(Figure()[1, 1])
    b = barplot!(ax, [1.0, 1.0], [2.0, 3.0]; dodge = [1, 2])
    # width (1-gap)*1 = 0.8; dw = (1-0.03)/2 = 0.485; shifts ±(dw+gap)/2-ish
    @test b.width ≈ 0.8 * 0.485
    @test b.x[1] < 1.0 < b.x[2]
    @test b.x[2] - b.x[1] ≈ 0.8 * (0.485 + 0.03)
    # stack: cumulative from/to per x
    ax2 = Axis(Figure()[1, 1])
    b2 = barplot!(ax2, [1.0, 1.0, 2.0, 2.0], [2.0, 3.0, 1.0, 2.0]; stack = [1, 2, 1, 2])
    @test b2.fillto == [0.0, 2.0, 0.0, 1.0]
    @test b2.y == [2.0, 5.0, 1.0, 3.0]
    @test WasmMakie.data_limits(b2)[4] == 5.0
    # waterfall: running-sum spans
    ax3 = Axis(Figure()[1, 1])
    w = waterfall!(ax3, [1.0, 2.0, 3.0], [2.0, -1.0, 3.0])
    @test w.fillto == [0.0, 2.0, 1.0]
    @test w.y == [2.0, 1.0, 4.0]
    # crossbar: box poly + midline segments
    ax4 = Axis(Figure()[1, 1])
    crossbar!(ax4, [1.0], [2.0], [1.0], [3.0])
    @test length(ax4.polys) == 1 && length(ax4.segments) == 1
    @test extrema(ax4.polys[1].ys) == (1.0, 3.0)
    # series: one cycle-colored line per row
    ax5 = Axis(Figure()[1, 1])
    series!(ax5, [1.0 2.0; 3.0 4.0])
    @test length(ax5.lines) == 2
    @test ax5.lines[1].color != ax5.lines[2].color
end

@testset "contour recipes (R-004)" begin
    # marching squares on a known saddle: z = x*y on [-1,1]^2, level 0 →
    # the two axes are the isolines
    xs = Float64[-1.0, 0.0, 1.0]
    z = Float64[1.0, 0.0, -1.0, 0.0, 0.0, 0.0, -1.0, 0.0, 1.0] # x*y column-major
    lines = WasmMakie.contour_lines(xs, xs, z, Int64(3), Int64(3), 0.0)
    @test !isempty(lines)
    for line in lines
        for (px, py) in line
            @test abs(px * py) < 1.0e-9 # all crossings sit on the axes
        end
    end
    # closed contour: radial bump, inner level traces a loop
    n = 9
    g = collect(range(-1.0, 1.0, length = n))
    zr = Vector{Float64}(undef, n * n)
    for j in 1:n, i in 1:n
        zr[i + (j - 1) * n] = exp(-(g[i]^2 + g[j]^2) * 3.0)
    end
    loops = WasmMakie.contour_lines(g, g, zr, Int64(n), Int64(n), 0.5)
    @test length(loops) == 1
    @test loops[1][1] == loops[1][end] # closed (loopback)
    # contourlevels: n interior levels
    ls = WasmMakie.contourlevels(0.0, 1.0, Int64(4))
    @test ls ≈ [0.2, 0.4, 0.6, 0.8]
    # recipes build plots
    ax = Axis(Figure()[1, 1])
    contour!(ax, g, g, zr, Int64(n), Int64(n))
    # One lines plot, isolines separated by NaN, one color per level (Makie contours.jl)
    @test length(ax.lines) == 1
    @test count(isnan, ax.lines[1].x) >= 5
    @test length(unique(ax.lines[1].colors)) == 5
    ax2 = Axis(Figure()[1, 1])
    # Filled contours are one poly plot, a polygon group per band (Makie contourf.jl)
    cf = contourf!(ax2, g, g, zr, Int64(n), Int64(n))
    @test isempty(ax2.heatmaps) && length(ax2.polys) == 1
    zmin, zmax = extrema(zr)
    @test cf.bands.edges ≈ collect(range(zmin, zmax; length = 11))
    @test length(cf.bands.colors) == 10
    @test all(isfinite, cf.xs) && all(isfinite, cf.ys)
    # Its colorbar spans the bands
    cb_cf = Colorbar(Figure()[1, 2], cf)
    @test cb_cf.lo == Float32(zmin) && cb_cf.hi == Float32(zmax) && length(cb_cf.bands.colors) == 10
end

@testset "mesh rasterizer + surface (R-005)" begin
    # analytic oracle: right triangle (1,1)-(9,1)-(1,9) into a 10×10 buffer
    w = Int64(10)
    h = Int64(10)
    pix = fill((0.0, 0.0, 0.0, 0.0), 100)
    depth = fill(Inf, 100)
    WasmMakie.rasterize_mesh!(
        pix,
        depth,
        w,
        h,
        [1.0, 9.0, 1.0],
        [1.0, 1.0, 9.0],
        [0.0, 0.0, 0.0],
        [1.0, 0.0, 0.0],
        [0.0, 1.0, 0.0],
        [0.0, 0.0, 1.0],
        [1.0, 1.0, 1.0],
        Int64[1, 2, 3],
    )
    @test pix[2 + 1 * 10][4] == 1.0 # (2,2) inside
    @test pix[9 + 8 * 10][4] == 0.0 # (9,9) outside the hypotenuse
    # Gouraud: vertex corners carry their colors
    @test pix[1 + 0 * 10][1] ≈ 1.0 # (1,1) red vertex
    @test pix[9 + 0 * 10][2] ≈ 1.0 # (9,1) green vertex
    # barycentric interpolation sums to 1 → rgb sums to 1 inside
    c = pix[3 + 2 * 10]
    @test c[1] + c[2] + c[3] ≈ 1.0

    # depth test: nearer (smaller z) triangle wins
    pix2 = fill((0.0, 0.0, 0.0, 0.0), 100)
    depth2 = fill(Inf, 100)
    WasmMakie.rasterize_mesh!(
        pix2,
        depth2,
        w,
        h,
        [1.0, 9.0, 1.0, 1.0, 9.0, 1.0],
        [1.0, 1.0, 9.0, 1.0, 1.0, 9.0],
        [1.0, 1.0, 1.0, 0.0, 0.0, 0.0],
        [1.0, 1.0, 1.0, 0.0, 0.0, 0.0],
        [0.0, 0.0, 0.0, 1.0, 1.0, 1.0],
        [0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
        [1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
        Int64[1, 2, 3, 4, 5, 6],
    )
    @test pix2[2 + 1 * 10][2] == 1.0 # green (z=0) in front of red (z=1)

    # winding-agnostic: CW face still fills
    pix3 = fill((0.0, 0.0, 0.0, 0.0), 100)
    depth3 = fill(Inf, 100)
    WasmMakie.rasterize_mesh!(
        pix3,
        depth3,
        w,
        h,
        [1.0, 1.0, 9.0],
        [1.0, 9.0, 1.0],
        [0.0, 0.0, 0.0],
        [1.0, 1.0, 1.0],
        [0.0, 0.0, 0.0],
        [0.0, 0.0, 0.0],
        [1.0, 1.0, 1.0],
        Int64[1, 2, 3],
    )
    @test pix3[2 + 1 * 10][1] == 1.0

    # recipes
    ax = Axis(Figure()[1, 1])
    m = mesh!(ax, [0.0, 1.0, 0.5], [0.0, 0.0, 1.0], [1, 2, 3]; color = :red)
    @test length(m.faces) == 3
    @test WasmMakie.data_limits(m) == (0.0, 1.0, 0.0, 1.0)
    ax2 = Axis(Figure()[1, 1])
    xs = collect(0.0:0.5:2.0)
    sp = surface!(ax2, xs, xs, [sin(x) * cos(y) for x in xs, y in xs])
    @test length(sp.vx) == 25
    @test length(sp.faces) == 2 * 16 * 3 # two triangles per cell
    @test length(ax2.meshes) == 1
    @test meshscatter!(Axis(Figure()[1, 1]), [1.0], [2.0]) isa WasmMakie.ScatterPlot

    # browser: the Gouraud triangle draws real pixels
    fig = Figure(size = (200.0, 150.0))
    axb = Axis(fig[1, 1])
    mesh!(
        axb,
        [0.0, 1.0, 0.5],
        [0.0, 0.0, 1.0],
        Int64[1, 2, 3];
        color = [:red, :green, :blue],
    )
    r = RecordingCtx()
    render!(fig, r)
    res = render_commands(to_json(r); width = 200, height = 150, probes = [(100, 100)])
    if res === nothing
        _playwright_skip_or_fail()
    else
        px = res.pixels[(100, 100)]
        @test px[1] + px[2] + px[3] < 720 # inked (not white) near center
    end
end

# E-001 wasm-acid kernel (top-level; the README example program)
function e001_show()
    fig = Figure(size = (300.0, 200.0))
    ax = Axis(fig[1, 1])
    lines!(ax, [0.0, 1.0, 2.0], [0.0, 1.0, 0.5])
    render!(fig, WasmCtx())
    return Int64(0)
end

@testset "a compiled figure can store every settings table" begin
    # Over 2,024 bytes Julia gives an object its own memory. On Linux that is at a low
    # address, and WasmTarget refuses to compile a figure whose theme is stored there.
    tables = filter(T -> T isa DataType && T <: WasmMakie.AttributeTable && isconcretetype(T),
        [getfield(WasmMakie, n) for n in names(WasmMakie; all = true) if isdefined(WasmMakie, n)])
    @test length(tables) >= 10
    for T in vcat(tables, [WasmMakie.Theme, WasmMakie.Palette, WasmMakie.PlotStyle])
        @test sizeof(T) <= 2024
    end
    a = WasmMakie.AxisAttrs()
    @test a.xticks isa WasmMakie.TickSpec
    b = copy(a)
    WasmMakie._setattrs!(b, (; xticks = [1.0, 2.0]))
    @test b.xticks.values == [1.0, 2.0] && isempty(a.xticks.values)
    # reading a setting gives its value, never the box around it
    fig = Figure()
    blocks = Any[Axis(fig[1, 1]), Axis3(fig[1, 2]), PolarAxis(fig[1, 3]), Colorbar(fig[2, 1]),
        Label(fig[2, 2], "a"), Box(fig[2, 3]), Slider(fig[3, 1]), Menu(fig[3, 2]; options = ["a"])]
    for block in blocks, name in fieldnames(typeof(getfield(block, :attrs)))
        @test !(getproperty(block, name) isa WasmMakie.Kept)
    end
end

@testset "embedding contract GA (E-001)" begin
    fig = Figure(size = (200, 150))
    lines!(Axis(fig[1, 1]), [0.0, 1.0, 2.0], [0.0, 1.0, 0.5]; color = :red)

    snip = html_snippet(fig; id = "c") # render_page.mjs probes #c
    @test occursin("<canvas id=\"c\" width=\"200\" height=\"150\">", snip)
    @test occursin("canvas2d_imports", snip)                    # glue embedded
    @test occursin("replayCommands", snip)                      # replayer embedded
    @test occursin("data:font/woff2;base64,", snip)             # subset WOFF2 fonts embedded
    @test !occursin("http://", snip) && !occursin("src=", snip) # self-contained
    # auto ids are unique
    @test html_snippet(fig) != html_snippet(fig)
    # fonts can be omitted for hosts that load them once globally
    @test !occursin("data:font/woff2", html_snippet(fig; fonts = false))

    # MIME show emits the snippet (notebooks/docs get inline figures)
    io = IOBuffer()
    show(io, MIME"text/html"(), fig)
    @test occursin("wasmmakie-figure", String(take!(io)))

    # acid test 1 (STATIC): plain HTML file + snippet shows the plot
    page(s) = """
    <!doctype html><html><body>
    $(s)
    <script>
    window.__done = false;
    (function poll() {
      const c = document.querySelector("canvas");
      if (c && c.dataset.wasmmakieDone === "1") { window.__done = true; }
      else { setTimeout(poll, 20); }
    })();
    </script></body></html>
    """
    dir = mktempdir()
    html_path = joinpath(dir, "static.html")
    write(html_path, page(snip))
    png_path = joinpath(dir, "static.png")
    script = joinpath(dirname(@__DIR__), "assets", "render_page.mjs")
    out = IOBuffer()
    proc = run(pipeline(
        ignorestatus(`node $script $html_path $png_path "[[5,5],[100,75]]"`);
        stdout = out,
    ))
    if proc.exitcode == 2
        _playwright_skip_or_fail()
    else
        sout = String(take!(out))
        @test proc.exitcode == 0
        @test occursin("PROBE 5,5 = 255,255,255,255", sout) # figure bg drawn
    end

    # acid test 2 (WASM): host-compiled module + wasm_html_snippet — the
    # README plain-HTML example, verified end to end
    bytes = compile_with_canvas(e001_show, ())
    wsnip = wasm_html_snippet(bytes, "e001_show"; width = 300, height = 200, id = "c")
    @test occursin("WebAssembly.instantiate", wsnip)
    @test occursin("canvas id=\"c\"", wsnip)
    html_path2 = joinpath(dir, "wasm.html")
    write(html_path2, page(wsnip))
    png_path2 = joinpath(dir, "wasm.png")
    out2 = IOBuffer()
    proc2 = run(pipeline(
        ignorestatus(`node $script $html_path2 $png_path2 "[[5,5]]"`);
        stdout = out2,
    ))
    if proc2.exitcode == 2
        _playwright_skip_or_fail()
    else
        sout2 = String(take!(out2))
        @test proc2.exitcode == 0
        @test occursin("PROBE 5,5 = 255,255,255,255", sout2)
    end
end

@testset "static-core render pipeline (C-009)" begin
    fig = Figure(size = (300, 200))
    ax = Axis(fig[1, 1]; title = "T", xlabel = "x", ylabel = "y")
    lines!(ax, [0.0, 1.0, 2.0], [0.0, 1.0, 0.5])
    scatter!(ax, [0.5, 1.5], [0.8, 0.2]; color = :red)
    r = RecordingCtx()
    render!(fig, r)
    @test length(r.commands) > 100
    @test r.commands[1].op === :begin_frame
    @test r.commands[2].op === :set_fill_rgba # background first
    @test r.commands[3].op === :fill_rect
    @test any(
        c -> c.op === :fill_text_str || c.op === :fill_text_buf,
        r.commands,
    )                                                  # labels drawn
    @test any(c -> c.op === :clip_nonzero, r.commands) # plots clipped
    @test count(c -> c.op === :arc, r.commands) == 2   # two scatter circles

    # determinism: identical streams across renders (the wasm-diff invariant)
    r2 = RecordingCtx()
    render!(fig, r2)
    @test r.commands == r2.commands

    # browser pixels: first real WasmMakie-rendered figure
    res = render_commands(to_json(r); width = 300, height = 200, probes = [(3, 3)])
    if res === nothing
        _playwright_skip_or_fail()
    else
        @test res.pixels[(3, 3)] == (255, 255, 255, 255) # figure bg
        img = res.png
        @test png_dims(img) == (300, 200)
        # decode-free色 checks via more probes
        res2 = render_commands(
            to_json(r);
            width = 300,
            height = 200,
            probes = Tuple{Int, Int}[],
        )
        @test res2 !== nothing
    end
end

# WTGAP probe (see draw/lines.jl): const-global empty Vector reference
w001_const_global_probe() = Int64(length(WasmMakie.NO_DASH))

# W-001 kernel: the full draw layer through WasmCtx, compiled by WasmTarget
function w001_draw_program()
    ctx = WasmCtx()
    WasmMakie.set_fill_rgba(ctx, 255.0, 255.0, 255.0, 1.0)
    WasmMakie.fill_rect(ctx, 0.0, 0.0, 200.0, 150.0)
    pts = NTuple{2, Float64}[(20.0, 100.0), (80.0, 40.0), (140.0, 90.0)]
    WasmMakie.draw_lines!(
        ctx,
        pts,
        true,
        0.0,
        0.0,
        1.0,
        1.0,
        6.0,
        Float64[],
        Int64(0),
        Int64(0),
        10.0,
    )
    WasmMakie.draw_marker_circle!(
        ctx,
        170.0,
        40.0,
        24.0,
        0.0,
        0.0,
        24.0,
        1.0,
        0.0,
        0.0,
        1.0,
        0.0,
        0.0,
        0.0,
        1.0,
        0.0,
    )
    WasmMakie.draw_poly_rect!(
        ctx,
        20.0,
        120.0,
        60.0,
        20.0,
        0.0,
        0.5,
        0.0,
        1.0,
        0.0,
        0.0,
        0.0,
        1.0,
        0.0,
        Float64[],
        Int64(0),
        Int64(0),
        4.0,
    )
    pixels = NTuple{4, Float64}[(1.0, 0.0, 1.0, 1.0), (0.0, 1.0, 1.0, 1.0)]
    WasmMakie.draw_image_scaled!(
        ctx,
        pixels,
        Int64(2),
        Int64(1),
        150.0,
        140.0,
        40.0,
        -20.0,
        false,
    )
    return Int64(0)
end

@testset "draw layer compiles + draws in wasm (W-001)" begin
    bytes = compile_with_canvas(w001_draw_program, ())
    @test length(bytes) > 1000
    res = render_wasm(
        bytes,
        "w001_draw_program";
        width = 200,
        height = 150,
        probes = [(3, 3), (40, 80), (170, 40), (50, 130), (155, 125), (185, 125)],
    )
    if res === nothing
        _playwright_skip_or_fail()
    else
        @test res.pixels[(3, 3)] == (255, 255, 255, 255)   # background
        @test res.pixels[(40, 80)] == (0, 0, 255, 255)     # blue polyline
        @test res.pixels[(170, 40)] == (255, 0, 0, 255)    # circle marker
        @test res.pixels[(50, 130)] == (0, 128, 0, 255)    # poly rect
        @test res.pixels[(155, 125)] == (255, 0, 255, 255) # image px 1
        @test res.pixels[(185, 125)] == (0, 255, 255, 255) # image px 2
    end

    # WTGAP(ffd3d052c6a4) FIXED (WasmTarget v0.3.1+): const-global empty
    # Vector references now work compiled — pin the FIXED behavior
    bytes2 = compile_with_canvas(w001_const_global_probe, ())
    trapped = try
        render_wasm(
            bytes2,
            "w001_const_global_probe";
            width = 20,
            height = 20,
            probes = [(2, 2)],
        ) !==
            nothing
        false
    catch
        true
    end
    @test !trapped # the gap is fixed; a re-trap would be an upstream regression
end

# W-002 kernel: the COMPLETE figure pipeline, compiled to wasm
function w002_figure()
    fig = Figure(size = (300.0, 200.0))
    ax = Axis(fig[1, 1])
    lines!(ax, [0.0, 1.0, 2.0], [0.0, 1.0, 0.5])
    render!(fig, WasmCtx())
    return Int64(0)
end

@testset "full figure pipeline in wasm + command-stream differential (W-002)" begin
    # host-side stream
    fig = Figure(size = (300.0, 200.0))
    ax = Axis(fig[1, 1])
    lines!(ax, [0.0, 1.0, 2.0], [0.0, 1.0, 0.5])
    r = RecordingCtx()
    render!(fig, r)
    host_json = to_json(r)

    # wasm-side stream (compiled module, instrumented glue, node)
    bytes = compile_with_canvas(w002_figure, ())
    @test length(bytes) > 100_000
    dir = mktempdir()
    wasm_path = joinpath(dir, "w002.wasm")
    write(wasm_path, bytes)
    glue_path = joinpath(dir, "glue.js")
    write(glue_path, js_glue())
    checker = joinpath(@__DIR__, "wasm_stream_check.js")
    wasm_json = strip(read(`node $checker $wasm_path $glue_path w002_figure`, String))

    # THE GATE: normalized streams must be EQUAL (wasm_diffpass)
    norm(j) = mktempdir() do d
        # via a FILE: Linux caps a
        f = joinpath(d, "s.json") # single argv at 128KB and
        write(f, j)               # image/heatmap streams exceed it
        # normalize_stream.js re-stringifies AND expands coalesced
        # img_buf_push_rgba_b64 runs to per-pixel ops (the wasm side records raw)
        strip(read(`node $(joinpath(@__DIR__, "normalize_stream.js")) $f`, String))
    end
    @test norm(host_json) == norm(wasm_json)

    # and the module draws real pixels in the browser
    res = render_wasm(bytes, "w002_figure"; width = 300, height = 200, probes = [(3, 3)])
    if res === nothing
        _playwright_skip_or_fail()
    else
        @test res.pixels[(3, 3)] == (255, 255, 255, 255)
    end
end

function w005_scatter()
    fig = Figure(size = (300.0, 200.0))
    ax = Axis(fig[1, 1])
    scatter!(ax, [0.0, 1.0, 2.0], [0.5, 1.5, 1.0]; markersize = 14.0, color = :red)
    scatter!(ax, [0.5, 1.5], [1.2, 0.8]; marker = :rect, markersize = 10.0)
    render!(fig, WasmCtx())
    return Int64(0)
end
function w005_bar()
    fig = Figure(size = (300.0, 200.0))
    ax = Axis(fig[1, 1])
    barplot!(ax, [1.0, 2.0, 3.0], [2.0, -1.0, 3.0]; color = :orange)
    render!(fig, WasmCtx())
    return Int64(0)
end
# WTGAP(3aaa51b9a688, a9bf645b1003): heatmap/image kernels use the flat-vector
# overloads — Matrix construction fails wasm validation / traps.
function w005_heatmap()
    fig = Figure(size = (300.0, 200.0))
    ax = Axis(fig[1, 1])
    heatmap!(
        ax,
        [0.0, 1.0, 2.0, 3.0],
        [0.0, 1.0, 2.0],
        [1.0, 2.0, 3.0, 4.0, 5.0, 6.0],
        Int64(3),
        Int64(2),
    )
    render!(fig, WasmCtx())
    return Int64(0)
end
function w005_image()
    fig = Figure(size = (300.0, 200.0))
    ax = Axis(fig[1, 1])
    px = NTuple{
        4,
        Float64,
    }[
        (1.0, 0.0, 0.0, 1.0),
        (0.0, 0.0, 1.0, 1.0),
        (0.0, 1.0, 0.0, 1.0),
        (1.0, 1.0, 0.0, 1.0),
    ]
    image!(ax, (0.0, 2.0), (0.0, 2.0), px, Int64(2), Int64(2); interpolate = false)
    render!(fig, WasmCtx())
    return Int64(0)
end
function w005_legend()
    fig = Figure(size = (300.0, 200.0))
    ax = Axis(fig[1, 1])
    lines!(ax, [0.0, 1.0, 2.0], [0.5, 1.5, 1.0]; label = "one")
    scatter!(ax, [0.5, 1.5], [1.2, 0.8]; label = "two", color = :red, markersize = 10.0)
    axislegend(ax)
    render!(fig, WasmCtx())
    return Int64(0)
end
function w005_colorbar()
    fig = Figure(size = (300.0, 200.0))
    ax = Axis(fig[1, 1])
    hm = heatmap!(
        ax,
        [0.0, 1.0, 2.0, 3.0],
        [0.0, 1.0, 2.0],
        [1.0, 2.0, 3.0, 4.0, 5.0, 6.0],
        Int64(3),
        Int64(2),
    )
    Colorbar(fig[1, 2], hm)
    render!(fig, WasmCtx())
    return Int64(0)
end
function w005_annotations()
    fig = Figure(size = (300.0, 200.0))
    ax = Axis(fig[1, 1])
    lines!(ax, [0.0, 1.0, 2.0], [0.5, 1.5, 1.0])
    hlines!(ax, [1.0]; color = :red)
    vlines!(ax, [0.5]; color = :green, linestyle = :dash)
    hspan!(ax, 0.6, 0.8; color = (0.2, 0.4, 0.8, 0.3))
    ablines!(ax, 0.0, 0.7; color = :purple)
    linesegments!(ax, [0.2, 0.8, 1.2, 1.8], [1.4, 1.4, 0.2, 0.2])
    render!(fig, WasmCtx())
    return Int64(0)
end
function w005_stats()
    fig = Figure(size = (300.0, 200.0))
    ax = Axis(fig[1, 1])
    stairs!(ax, [0.0, 1.0, 2.0, 3.0], [0.0, 1.0, 0.5, 0.8])
    hist!(ax, [0.1, 0.2, 0.2, 0.3, 0.45, 0.5, 0.5, 0.55, 0.7, 0.9]; bins = 4)
    errorbars!(ax, [0.5, 1.5], [0.5, 0.7], [0.1, 0.2]; color = :red)
    stem!(ax, [2.2, 2.6], [0.4, 0.9])
    density!(ax, [0.1, 0.2, 0.25, 0.3, 0.5, 0.55, 0.6, 0.9])
    render!(fig, WasmCtx())
    return Int64(0)
end
function w005_composites()
    fig = Figure(size = (300.0, 200.0))
    ax = Axis(fig[1, 1])
    band!(ax, [0.0, 1.0, 2.0], [0.1, 0.3, 0.2], [0.5, 0.8, 0.6])
    boxplot!(ax, [3.0, 3.0, 3.0, 3.0, 3.0], [0.2, 0.4, 0.5, 0.6, 0.9])
    violin!(ax, [4.0, 4.0, 4.0, 4.0, 4.0], [0.3, 0.4, 0.5, 0.6, 0.7])
    pie!(Axis(fig[1, 2]), [3.0, 2.0, 1.0])
    render!(fig, WasmCtx())
    return Int64(0)
end
function w005_groupedbars()
    fig = Figure(size = (300.0, 200.0))
    barplot!(
        Axis(fig[1, 1]),
        [1.0, 1.0, 2.0, 2.0],
        [2.0, 3.0, 1.0, 2.0];
        dodge = Int64[1, 2, 1, 2],
    )
    barplot!(
        Axis(fig[1, 2]),
        [1.0, 1.0, 2.0, 2.0],
        [2.0, 3.0, 1.0, 2.0];
        stack = Int64[1, 2, 1, 2],
    )
    waterfall!(Axis(fig[2, 1]), [1.0, 2.0, 3.0], [2.0, -1.0, 3.0])
    crossbar!(Axis(fig[2, 2]), [1.0, 2.0], [2.0, 3.0], [1.0, 2.0], [3.0, 4.0])
    render!(fig, WasmCtx())
    return Int64(0)
end
function w005_contour()
    fig = Figure(size = (300.0, 200.0))
    xs = Float64[0.0, 0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0]
    z = Vector{Float64}(undef, 81)
    for j in 1:9
        for i in 1:9
            z[i + (j - 1) * 9] = sin(3.0 * xs[i]) * cos(3.0 * xs[j])
        end
    end
    contour!(Axis(fig[1, 1]), xs, xs, z, Int64(9), Int64(9))
    contourf!(Axis(fig[1, 2]), xs, xs, z, Int64(9), Int64(9))
    render!(fig, WasmCtx())
    return Int64(0)
end
function w005_mesh()
    fig = Figure(size = (200.0, 150.0))
    ax = Axis(fig[1, 1])
    mesh!(
        ax,
        [0.0, 1.0, 0.5],
        [0.0, 0.0, 1.0],
        Int64[1, 2, 3];
        color = [:red, :green, :blue],
    )
    render!(fig, WasmCtx())
    return Int64(0)
end
function w005_poly_limits()
    fig = Figure(size = (240.0, 180.0))
    ax = Axis(fig[1, 1])
    poly!(
        ax,
        Float64[0.0, 2.0, 1.0],
        Float64[0.0, 0.0, 3.0];
        color = :orange,
        strokecolor = :blue,
        strokewidth = 2.0,
    )
    limits!(ax, -1.0, 3.0, -0.5, 3.5)
    render!(fig, WasmCtx())
    return Int64(0)
end
function w005_grid()
    fig = Figure(size = (400.0, 300.0))
    lines!(Axis(fig[1, 1]), [0.0, 1.0, 2.0], [0.1, 0.7, 0.4])
    scatter!(Axis(fig[1, 2]), [0.0, 1.0, 2.0], [0.9, 0.2, 0.6])
    barplot!(Axis(fig[2, 1]), [1.0, 2.0, 3.0], [1.0, 2.0, 1.5])
    heatmap!(Axis(fig[2, 2]), [0.0, 1.0, 2.0], [0.0, 1.0], [1.0, 2.0], Int64(2), Int64(1))
    render!(fig, WasmCtx())
    return Int64(0)
end

@testset "per-plot-type wasm differentials (W-005: scatter, bar, heatmap, image, grid)" begin
    norm(j) = mktempdir() do d
        # via a FILE: Linux caps a
        f = joinpath(d, "s.json") # single argv at 128KB and
        write(f, j)               # image/heatmap streams exceed it
        # normalize_stream.js re-stringifies AND expands coalesced
        # img_buf_push_rgba_b64 runs to per-pixel ops (the wasm side records raw)
        strip(read(`node $(joinpath(@__DIR__, "normalize_stream.js")) $f`, String))
    end
    checker = joinpath(@__DIR__, "wasm_stream_check.js")
    dir = mktempdir()
    glue_path = joinpath(dir, "glue.js")
    write(glue_path, js_glue())

    for (name, kernel, size, builder) in [
            (
                "scatter",
                w005_scatter,
                (300.0, 200.0),
                fig -> begin
                    ax = Axis(fig[1, 1])
                    scatter!(
                        ax,
                        [0.0, 1.0, 2.0],
                        [0.5, 1.5, 1.0];
                        markersize = 14.0,
                        color = :red,
                    )
                    scatter!(ax, [0.5, 1.5], [1.2, 0.8]; marker = :rect, markersize = 10.0)
                end,
            ),
            (
                "bar",
                w005_bar,
                (300.0, 200.0),
                fig -> barplot!(
                    Axis(fig[1, 1]),
                    [1.0, 2.0, 3.0],
                    [2.0, -1.0, 3.0];
                    color = :orange,
                ),
            ),
            (
                "heatmap",
                w005_heatmap,
                (300.0, 200.0),
                fig -> heatmap!(
                    Axis(fig[1, 1]),
                    [0.0, 1.0, 2.0, 3.0],
                    [0.0, 1.0, 2.0],
                    [1.0, 2.0, 3.0, 4.0, 5.0, 6.0],
                    Int64(3),
                    Int64(2),
                ),
            ),
            (
                "image",
                w005_image,
                (300.0, 200.0),
                fig -> begin
                    px = NTuple{
                        4,
                        Float64,
                    }[
                        (1.0, 0.0, 0.0, 1.0),
                        (0.0, 0.0, 1.0, 1.0),
                        (0.0, 1.0, 0.0, 1.0),
                        (1.0, 1.0, 0.0, 1.0),
                    ]
                    image!(
                        Axis(fig[1, 1]),
                        (0.0, 2.0),
                        (0.0, 2.0),
                        px,
                        Int64(2),
                        Int64(2);
                        interpolate = false,
                    )
                end,
            ),
            (
                "legend",
                w005_legend,
                (300.0, 200.0),
                fig -> begin
                    ax = Axis(fig[1, 1])
                    lines!(ax, [0.0, 1.0, 2.0], [0.5, 1.5, 1.0]; label = "one")
                    scatter!(
                        ax,
                        [0.5, 1.5],
                        [1.2, 0.8];
                        label = "two",
                        color = :red,
                        markersize = 10.0,
                    )
                    axislegend(ax)
                end,
            ),
            (
                "colorbar",
                w005_colorbar,
                (300.0, 200.0),
                fig -> begin
                    hm = heatmap!(
                        Axis(fig[1, 1]),
                        [0.0, 1.0, 2.0, 3.0],
                        [0.0, 1.0, 2.0],
                        [1.0, 2.0, 3.0, 4.0, 5.0, 6.0],
                        Int64(3),
                        Int64(2),
                    )
                    Colorbar(fig[1, 2], hm)
                end,
            ),
            (
                "annotations",
                w005_annotations,
                (300.0, 200.0),
                fig -> begin
                    ax = Axis(fig[1, 1])
                    lines!(ax, [0.0, 1.0, 2.0], [0.5, 1.5, 1.0])
                    hlines!(ax, [1.0]; color = :red)
                    vlines!(ax, [0.5]; color = :green, linestyle = :dash)
                    hspan!(ax, 0.6, 0.8; color = (0.2, 0.4, 0.8, 0.3))
                    ablines!(ax, 0.0, 0.7; color = :purple)
                    linesegments!(ax, [0.2, 0.8, 1.2, 1.8], [1.4, 1.4, 0.2, 0.2])
                end,
            ),
            (
                "stats",
                w005_stats,
                (300.0, 200.0),
                fig -> begin
                    ax = Axis(fig[1, 1])
                    stairs!(ax, [0.0, 1.0, 2.0, 3.0], [0.0, 1.0, 0.5, 0.8])
                    hist!(
                        ax,
                        [0.1, 0.2, 0.2, 0.3, 0.45, 0.5, 0.5, 0.55, 0.7, 0.9];
                        bins = 4,
                    )
                    errorbars!(ax, [0.5, 1.5], [0.5, 0.7], [0.1, 0.2]; color = :red)
                    stem!(ax, [2.2, 2.6], [0.4, 0.9])
                    density!(ax, [0.1, 0.2, 0.25, 0.3, 0.5, 0.55, 0.6, 0.9])
                end,
            ),
            (
                "composites",
                w005_composites,
                (300.0, 200.0),
                fig -> begin
                    ax = Axis(fig[1, 1])
                    band!(ax, [0.0, 1.0, 2.0], [0.1, 0.3, 0.2], [0.5, 0.8, 0.6])
                    boxplot!(ax, [3.0, 3.0, 3.0, 3.0, 3.0], [0.2, 0.4, 0.5, 0.6, 0.9])
                    violin!(ax, [4.0, 4.0, 4.0, 4.0, 4.0], [0.3, 0.4, 0.5, 0.6, 0.7])
                    pie!(Axis(fig[1, 2]), [3.0, 2.0, 1.0])
                end,
            ),
            (
                "groupedbars",
                w005_groupedbars,
                (300.0, 200.0),
                fig -> begin
                    barplot!(
                        Axis(fig[1, 1]),
                        [1.0, 1.0, 2.0, 2.0],
                        [2.0, 3.0, 1.0, 2.0];
                        dodge = Int64[1, 2, 1, 2],
                    )
                    barplot!(
                        Axis(fig[1, 2]),
                        [1.0, 1.0, 2.0, 2.0],
                        [2.0, 3.0, 1.0, 2.0];
                        stack = Int64[1, 2, 1, 2],
                    )
                    waterfall!(Axis(fig[2, 1]), [1.0, 2.0, 3.0], [2.0, -1.0, 3.0])
                    crossbar!(
                        Axis(fig[2, 2]),
                        [1.0, 2.0],
                        [2.0, 3.0],
                        [1.0, 2.0],
                        [3.0, 4.0],
                    )
                end,
            ),
            (
                "contour",
                w005_contour,
                (300.0, 200.0),
                fig -> begin
                    xs = Float64[0.0, 0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0]
                    z = Vector{Float64}(undef, 81)
                    for j in 1:9
                        for i in 1:9
                            z[i + (j - 1) * 9] = sin(3.0 * xs[i]) * cos(3.0 * xs[j])
                        end
                    end
                    contour!(Axis(fig[1, 1]), xs, xs, z, Int64(9), Int64(9))
                    contourf!(Axis(fig[1, 2]), xs, xs, z, Int64(9), Int64(9))
                end,
            ),
            (
                "mesh",
                w005_mesh,
                (200.0, 150.0),
                fig -> begin
                    ax = Axis(fig[1, 1])
                    mesh!(
                        ax,
                        [0.0, 1.0, 0.5],
                        [0.0, 0.0, 1.0],
                        Int64[1, 2, 3];
                        color = [:red, :green, :blue],
                    )
                end,
            ),
            (
                "poly-limits",
                w005_poly_limits,
                (240.0, 180.0),
                fig -> begin
                    ax = Axis(fig[1, 1])
                    poly!(
                        ax,
                        [0.0, 2.0, 1.0],
                        [0.0, 0.0, 3.0];
                        color = :orange,
                        strokecolor = :blue,
                        strokewidth = 2.0,
                    )
                    limits!(ax, -1.0, 3.0, -0.5, 3.5)
                end,
            ),
            (
                "grid",
                w005_grid,
                (400.0, 300.0),
                fig -> begin
                    lines!(Axis(fig[1, 1]), [0.0, 1.0, 2.0], [0.1, 0.7, 0.4])
                    scatter!(Axis(fig[1, 2]), [0.0, 1.0, 2.0], [0.9, 0.2, 0.6])
                    barplot!(Axis(fig[2, 1]), [1.0, 2.0, 3.0], [1.0, 2.0, 1.5])
                    heatmap!(
                        Axis(fig[2, 2]),
                        [0.0, 1.0, 2.0],
                        [0.0, 1.0],
                        [1.0, 2.0],
                        Int64(2),
                        Int64(1),
                    )
                end,
            ),
        ]
        fig = Figure(size = size)
        builder(fig)
        r = RecordingCtx()
        render!(fig, r)
        export_name = string(nameof(kernel))
        bytes = compile_with_canvas(kernel, (); optimize = false)
        wp = joinpath(dir, name * ".wasm")
        write(wp, bytes)
        wasm_json = strip(read(`node $checker $wp $glue_path $export_name`, String))
        @test startswith(wasm_json, "[")
        @test norm(to_json(r)) == norm(wasm_json)
    end
end

@testset "bundled fonts + FontFace loader (T-001)" begin
    # bundled faces exist and FONT_FACES paths resolve
    @test isdir(WasmMakie.FONTS_DIR)
    for (family, weight, style, file) in WasmMakie.FONT_FACES
        @test isfile(joinpath(WasmMakie.FONTS_DIR, file))
    end
    @test isfile(joinpath(WasmMakie.FONTS_DIR, "LICENSES.md"))

    # glue contract: loader + real family names in the fam table
    glue = js_glue()
    @test occursin("canvas2d_load_fonts", glue)
    @test occursin("WasmMakie Heros", glue)
    @test occursin("DejaVu Sans", glue)

    # local base64 (kept dependency-free) matches the stdlib encoder
    for len in (0, 1, 2, 3, 57, 1000)
        b = UInt8.(mod.(collect(1:len) .* 37, 256))
        @test WasmMakie._base64encode(b) == _B64check.base64encode(b)
    end

    # faces JSON is self-contained (data: URLs): WOFF2 subset default, full_fonts includes DejaVu TTF
    faces = font_faces_json()
    @test startswith(faces, "[") && occursin("data:font/woff2;base64,", faces)
    @test !occursin("data:font/ttf;base64,", faces)
    faces_full = font_faces_json(; full_fonts = true)
    @test occursin("data:font/woff2;base64,", faces_full)
    @test occursin("data:font/ttf;base64,", faces_full)

    # Chromium proof: fonts actually load and register — page paints the
    # check result into pixel (1,1): green = both families available
    dir = mktempdir()
    html = """
    <!doctype html><html><body>
    <canvas id="c" width="8" height="8"></canvas>
    <script>$(glue)</script>
    <script>
    window.__done = false;
    (async () => {
      try {
        await canvas2d_load_fonts($(faces_full));
        const ok = document.fonts.check('12px "WasmMakie Heros"') &&
                   document.fonts.check('italic 700 12px "WasmMakie Heros"') &&
                   document.fonts.check('12px "DejaVu Sans"');
        const ctx = document.getElementById('c').getContext('2d');
        ctx.fillStyle = ok ? 'rgb(0,255,0)' : 'rgb(255,0,0)';
        ctx.fillRect(0, 0, 8, 8);
        window.__done = true;
      } catch (e) { window.__error = String(e); }
    })();
    </script></body></html>
    """
    html_path = joinpath(dir, "fontcheck.html")
    write(html_path, html)
    png_path = joinpath(dir, "out.png")
    script = joinpath(dirname(@__DIR__), "assets", "render_page.mjs")
    out = IOBuffer()
    proc = run(pipeline(
        ignorestatus(`node $script $html_path $png_path "[[1,1]]"`);
        stdout = out,
    ))
    if proc.exitcode == 2
        _playwright_skip_or_fail()
    else
        @test proc.exitcode == 0
        @test occursin("PROBE 1,1 = 0,255,0,255", String(take!(out)))
    end

    # loaded fonts change real text metrics vs generic sans-serif (the whole
    # point of T-001) — render the same string via the replay page and probe
    # for ink inside the glyph box
    rctx = RecordingCtx()
    WasmMakie.set_fill_rgba(rctx, 255.0, 255.0, 255.0, 1.0)
    WasmMakie.fill_rect(rctx, 0.0, 0.0, 120.0, 60.0)
    WasmMakie.set_fill_rgba(rctx, 0.0, 0.0, 0.0, 1.0)
    WasmMakie.set_font(rctx, Int64(0), 40.0, Int64(400), Int64(0))
    WasmMakie.text_buf_clear(rctx)
    for c in "MM"
        WasmMakie.text_buf_push(rctx, Int64(codepoint(c)))
    end
    WasmMakie.fill_text_buf(rctx, 10.0, 45.0)
    res = render_commands(to_json(rctx); width = 120, height = 60, probes = [(3, 3)])
    if res === nothing
        _playwright_skip_or_fail()
    else
        @test res.pixels[(3, 3)] == (255, 255, 255, 255) # background untouched
        # decode the PNG row sweep is overkill — ink presence via probe grid
        inked = false
        res2 = render_commands(
            to_json(rctx);
            width = 120,
            height = 60,
            probes = [(x, y) for x in 12:6:60 for y in 18:6:42],
        )
        for (_, px) in res2.pixels
            px[1] < 200 && (inked = true)
        end
        @test inked
    end
end

# T-002 wasm kernels (top-level: closures don't compile)
function k_t002_cache()
    p = ExtentProvider()
    ctx = WasmCtx()
    g1 = glyph_extent!(p, ctx, Int64(77), Int64(0), Int64(400), Int64(0))
    g2 = glyph_extent!(p, ctx, Int64(77), Int64(0), Int64(400), Int64(0))
    g3 = glyph_extent!(p, ctx, Int64(77), Int64(0), Int64(400), Int64(0))
    return Int64(length(p.keys)) +
        Int64(round(1000.0 * (g1.hadvance + g2.hadvance + g3.hadvance)))
end

function k_t002_draw_measured()
    ctx = WasmCtx()
    WasmMakie.set_fill_rgba(ctx, 255.0, 255.0, 255.0, 1.0)
    WasmMakie.fill_rect(ctx, 0.0, 0.0, 120.0, 30.0)
    p = ExtentProvider()
    g = glyph_extent!(p, ctx, Int64(77), Int64(0), Int64(400), Int64(0)) # 'M'
    WasmMakie.set_fill_rgba(ctx, 255.0, 0.0, 0.0, 1.0)
    WasmMakie.fill_rect(ctx, 0.0, 0.0, g.hadvance * 64.0, 10.0)
    return Int64(0)
end

@testset "measure_text extent provider (T-002)" begin
    # RecordingCtx oracle: extents reflect the deterministic stand-in ratios,
    # normalized per font-size unit
    r = RecordingCtx()
    p = ExtentProvider()
    g = glyph_extent!(p, r, Int64(77), Int64(0), Int64(400), Int64(0))
    @test g.hadvance ≈ 0.55
    @test g.ascent ≈ 0.8
    @test g.descent ≈ 0.2
    @test g.left ≈ 0.04
    @test g.right ≈ 0.51
    # one miss = set_font + clear + push + 7 measures = 10 ops
    @test length(r.commands) == 10

    # cache hit: no new ops, identical object semantics
    g2 = glyph_extent!(p, r, Int64(77), Int64(0), Int64(400), Int64(0))
    @test length(r.commands) == 10
    @test g2.hadvance == g.hadvance
    # different face = new entry
    glyph_extent!(p, r, Int64(77), Int64(0), Int64(700), Int64(0))
    @test length(p.keys) == 2
    @test length(r.commands) == 20

    # key packing is collision-free across the fields
    ks = [
        WasmMakie._extent_key(cp, fam, wt, it)
        for cp in Int64[65, 0x0010FFFF], fam in Int64[0, 2], wt in Int64[
            400,
            700,
        ], it in Int64[0, 1]
    ]
    @test allunique(ks)

    # derived helpers
    cps = Int64[72, 105] # "Hi"
    adv = text_advance!(p, r, cps, 14.0, Int64(0), Int64(400), Int64(0))
    @test adv ≈ 2 * 0.55 * 14.0
    w, asc, desc = string_extent!(p, r, cps, 14.0, Int64(0), Int64(400), Int64(0))
    @test w ≈ adv && asc ≈ 0.8 * 14.0 && desc ≈ 0.2 * 14.0

    # compiled: the cache works in wasm — 3 lookups, ONE measure group in the
    # logged stream (stream-checker measureText returns 0s; cache size is 1)
    bytes = compile_with_canvas(k_t002_cache, ())
    dir = mktempdir()
    wp = joinpath(dir, "k.wasm")
    write(wp, bytes)
    gp = joinpath(dir, "glue.js")
    write(gp, js_glue())
    checker = joinpath(@__DIR__, "wasm_stream_check.js")
    stream_json = strip(read(`node $checker $wp $gp k_t002_cache`, String))
    @test startswith(stream_json, "[")
    counts = read(
        `node -e "
      const s = JSON.parse(process.argv[1]);
      const n = (op) => s.filter(c => c.op === op).length;
      console.log(n('set_font'), n('measure_text_buf_width'), n('measure_text_buf_left'));
    " $stream_json`,
        String,
    )
    @test strip(counts) == "1 1 1"

    # browser: a LIVE measureText value (loaded TeX Gyre face) flows through
    # the typed provider in wasm — red rect width == measured 'M' advance @64px
    bytes2 = compile_with_canvas(k_t002_draw_measured, ())
    res = render_wasm(
        bytes2,
        "k_t002_draw_measured";
        width = 120,
        height = 30,
        probes = [(10, 2), (40, 2), (60, 2), (110, 2)],
    )
    if res === nothing
        _playwright_skip_or_fail()
    else
        @test res.pixels[(10, 2)] == (255, 0, 0, 255)     # inside any plausible M
        @test res.pixels[(40, 2)] == (255, 0, 0, 255)     # M advance ≥ ~45px @64
        @test res.pixels[(60, 2)] == (255, 255, 255, 255) # and ≤ ~58px
        @test res.pixels[(110, 2)] == (255, 255, 255, 255)
    end
end

# T-003 wasm kernel (top-level: closures don't compile)
function k_t003_layout()
    p = ExtentProvider()
    ctx = WasmCtx()
    cps = Int64[72, 105, 10, 87, 111, 114, 108, 100] # "Hi\nWorld"
    gc = glyph_collection!(
        p,
        ctx,
        cps,
        Int64(0),
        Int64(400),
        Int64(0),
        14.0,
        0.5,
        -1.0,
        1.0,
        -1.0,
        0.0,
        0.0,
    )
    return Int64(length(gc.glyphs))
end

@testset "vendored text layouting (T-003)" begin
    # oracles below are hand-derived from the RecordingCtx stand-in ratios:
    # advance 0.55/unit, font ascent 0.9/unit, font descent 0.25/unit
    # → at scale 10: adv 5.5, ascender 9.0, descender −2.5, lineheight 11.5
    r = RecordingCtx()
    p = ExtentProvider()
    s = 10.0

    # alignment resolution mirrors upstream halign2num/valign2num
    @test halign2num(:left) == 0.0 &&
        halign2num(:center) == 0.5 &&
        halign2num(:right) == 1.0
    @test valign2num(:top) == 1.0 &&
        valign2num(:bottom) == 0.0 &&
        valign2num(:baseline) == -1.0
    @test halign2num(0.25) == 0.25

    # single line, left/baseline: origins on the baseline anchor
    gc = glyph_collection!(
        p,
        r,
        Int64[72, 105],
        Int64(0),
        Int64(400),
        Int64(0),
        s,
        0.0,
        -1.0,
        1.0,
        -1.0,
        0.0,
        0.0,
    )
    @test gc.glyphs == [72, 105]
    @test gc.origins_x ≈ [0.0, 5.5]
    @test gc.origins_y ≈ [0.0, 0.0]

    # right/bottom: shifted left by maxwidth, baseline raised by descender
    gc = glyph_collection!(
        p,
        r,
        Int64[72, 105],
        Int64(0),
        Int64(400),
        Int64(0),
        s,
        1.0,
        0.0,
        1.0,
        -1.0,
        0.0,
        0.0,
    )
    @test gc.origins_x ≈ [-11.0, -5.5]
    @test gc.origins_y ≈ [2.5, 2.5]

    # two lines "A\nB", left/top: second baseline one lineheight down
    gc = glyph_collection!(
        p,
        r,
        Int64[65, 10, 66],
        Int64(0),
        Int64(400),
        Int64(0),
        s,
        0.0,
        1.0,
        1.0,
        -1.0,
        0.0,
        0.0,
    )
    @test gc.glyphs == [65, 10, 66]
    @test gc.origins_x ≈ [0.0, 5.5, 0.0]
    @test gc.origins_y ≈ [-9.0, -9.0, -20.5]

    # empty string
    gc0 = glyph_collection!(
        p,
        r,
        Int64[],
        Int64(0),
        Int64(400),
        Int64(0),
        s,
        0.0,
        -1.0,
        1.0,
        -1.0,
        0.0,
        0.0,
    )
    @test isempty(gc0.glyphs) && isempty(gc0.origins_x)

    # rotation π/2 about the anchor: (x, y) → (−y, x)
    gcr = glyph_collection!(
        p,
        r,
        Int64[72, 105],
        Int64(0),
        Int64(400),
        Int64(0),
        s,
        0.0,
        -1.0,
        1.0,
        -1.0,
        pi / 2,
        0.0,
    )
    @test gcr.origins_x ≈ [0.0, 0.0] atol = 1.0e-12
    @test gcr.origins_y ≈ [0.0, 5.5]

    # justification: two-line right-justified, left-aligned block
    gcj = glyph_collection!(
        p,
        r,
        Int64[65, 66, 10, 67],
        Int64(0),
        Int64(400),
        Int64(0),
        s,
        0.0,
        1.0,
        1.0,
        1.0,
        0.0,
        0.0,
    )
    # line widths 11 ("AB") and 5.5 ("C"); C shifted right by 5.5
    @test gcj.origins_x ≈ [0.0, 5.5, 11.0, 5.5]

    # word wrap: "AB CD" at width 15 breaks the space into a newline
    gcw = glyph_collection!(
        p,
        r,
        Int64[65, 66, 32, 67, 68],
        Int64(0),
        Int64(400),
        Int64(0),
        s,
        0.0,
        1.0,
        1.0,
        -1.0,
        0.0,
        15.0,
    )
    @test gcw.glyphs == [65, 66, 10, 67, 68] # space rewritten to \n
    @test gcw.origins_x ≈ [0.0, 5.5, 11.0, 0.0, 5.5]
    @test gcw.origins_y[4] ≈ gcw.origins_y[1] - 11.5

    # compiled: the full layouting runs in wasm (8 distinct glyphs = 8 cache
    # misses in the logged stream; no trap)
    bytes = compile_with_canvas(k_t003_layout, ())
    dir = mktempdir()
    wp = joinpath(dir, "k.wasm")
    write(wp, bytes)
    gp = joinpath(dir, "glue.js")
    write(gp, js_glue())
    checker = joinpath(@__DIR__, "wasm_stream_check.js")
    stream_json = strip(read(`node $checker $wp $gp k_t003_layout`, String))
    @test startswith(stream_json, "[")
    counts = read(
        `node -e "
      const s = JSON.parse(process.argv[1]);
      console.log(s.filter(c => c.op === 'set_font').length);
    " $stream_json`,
        String,
    )
    @test strip(counts) == "8"
end

# T-004 wasm kernel: deterministic-table layout, pure compute (no imports)
function k_t004_table_layout()
    t = TableExtents()
    ctx = WasmCtx()
    # "−1.5×10\nHi" — mixed charset incl. the non-ASCII tick glyphs
    cps = Int64[0x2212, 49, 46, 53, 0x00D7, 49, 48, 10, 72, 105]
    gc = glyph_collection!(
        t,
        ctx,
        cps,
        Int64(0),
        Int64(400),
        Int64(0),
        14.0,
        0.5,
        1.0,
        1.0,
        -1.0,
        0.3,
        0.0,
    )
    s = 0.0
    for i in eachindex(gc.origins_x)
        s += gc.origins_x[i] * Float64(i) + gc.origins_y[i]
    end
    return Int64(round(1.0e6 * s))
end

@testset "deterministic metric tables (T-004)" begin
    # table shape + face-level values straight from FreeType
    @test length(WasmMakie.GLYPH_METRICS) == 9 * WasmMakie.METRIC_NCPS
    @test length(WasmMakie.FACE_METRICS) == 9 # sans, DejaVu, serif
    @test WasmMakie.FACE_METRICS[1] ==
        (0.947, 0.218, 1.165) # TGH (the font of all figures without a theme)

    t = TableExtents()
    r = RecordingCtx()
    # 'M' in TGH Regular: Helvetica-metric advance, no ctx traffic
    gM = glyph_extent!(t, r, Int64(77), Int64(0), Int64(400), Int64(0))
    @test gM.hadvance ≈ 0.833
    @test isempty(r.commands) # tables are pure — no measure ops recorded
    @test gM.font_height ≈ 1.165

    # tabular figures: all ten digits share one advance (tick alignment)
    d0 = glyph_extent!(t, r, Int64('0'), Int64(0), Int64(400), Int64(0)).hadvance
    for c in '1':'9'
        @test glyph_extent!(t, r, Int64(c), Int64(0), Int64(400), Int64(0)).hadvance == d0
    end

    # bold face differs from regular (block-level: M advance is identical in
    # Helvetica metrics, but ink bounds differ), DejaVu fam differs
    n97 = WasmMakie.METRIC_NCPS
    @test WasmMakie.GLYPH_METRICS[1:n97] != WasmMakie.GLYPH_METRICS[(n97 + 1):(2n97)]
    gMb = glyph_extent!(t, r, Int64(77), Int64(0), Int64(700), Int64(0))
    @test (gMb.left, gMb.right) != (gM.left, gM.right)
    gMd = glyph_extent!(t, r, Int64(77), Int64(1), Int64(400), Int64(0))
    @test gMd.hadvance != gM.hadvance
    gq = glyph_extent!(t, r, Int64(0x4E2D), Int64(0), Int64(400), Int64(0))
    @test gq.hadvance ==
        glyph_extent!(t, r, Int64('?'), Int64(0), Int64(400), Int64(0)).hadvance

    # the tick-label glyphs are real entries (− and ×), not fallbacks
    gminus = glyph_extent!(t, r, Int64(0x2212), Int64(0), Int64(400), Int64(0))
    @test gminus.hadvance > 0.3 && gminus.hadvance != gq.hadvance

    # THE T-004 GATE: table-driven layout is BIT-IDENTICAL native vs wasm
    native = k_t004_table_layout()
    @test native != 0
    bytes = compile_with_canvas(k_t004_table_layout, ())
    dir = mktempdir()
    wp = joinpath(dir, "k.wasm")
    write(wp, bytes)
    runner = joinpath(dir, "run.js")
    write(
        runner,
        """
    const fs = require('fs');
    const dart = {
      stackTraceGetCurrent: () => '', stackTraceToString: (t) => String(t),
      print: (s) => console.log(s), stringFromAsciiBytes: () => '', stringFromCharCodeArray: () => '',
    };
    WebAssembly.instantiate(fs.readFileSync(process.argv[2]),
        {canvas2d: new Proxy({}, {get: () => () => 0n}), dart, io: new Proxy({}, {get: () => () => 0}), Math: {pow: Math.pow}},
        {builtins: ['js-string']}).then(m => {
      console.log('RESULT ' + m.instance.exports.k_t004_table_layout());
    }).catch(e => console.log('FAIL ' + e));
    """,
    )
    out = strip(read(`node $runner $wp`, String))
    @test out == "RESULT $native"

    # browser cross-check: the table predicts REAL rendered ink — 'H' at 64px,
    # probe the crossbar center the TABLE computes
    rr = RecordingCtx()
    WasmMakie.set_fill_rgba(rr, 255.0, 255.0, 255.0, 1.0)
    WasmMakie.fill_rect(rr, 0.0, 0.0, 120.0, 80.0)
    WasmMakie.set_fill_rgba(rr, 0.0, 0.0, 0.0, 1.0)
    WasmMakie.set_font(rr, Int64(0), 64.0, Int64(400), Int64(0))
    WasmMakie.text_buf_clear(rr)
    WasmMakie.text_buf_push(rr, Int64('H'))
    WasmMakie.fill_text_buf(rr, 10.0, 70.0)
    gH = glyph_extent!(t, rr, Int64('H'), Int64(0), Int64(400), Int64(0))
    px = 10 +
        round(Int, 0.5 * (gH.right - gH.left) * 64) # ink center x (left is −leftinkbound)
    py = 70 - round(Int, 0.5 * gH.ascent * 64) # crossbar y
    res = render_commands(
        to_json(rr);
        width = 120,
        height = 80,
        probes = [(px, py), (110, 10)],
    )
    if res === nothing
        _playwright_skip_or_fail()
    else
        @test res.pixels[(px, py)][1] < 128 # crossbar ink where the table says
        @test res.pixels[(110, 10)] == (255, 255, 255, 255)
    end
end

@testset "vendored optimize_ticks sanity (C-002)" begin
    ticks, lo, hi = WasmMakie.optimize_ticks(0.0, 10.0)
    @test ticks == [0.0, 5.0, 10.0]
    @test lo == 0.0 && hi == 10.0
    ticks2, _, _ = WasmMakie.optimize_ticks(0.0, 1.0)
    @test first(ticks2) >= 0.0 && last(ticks2) <= 1.0
    @test length(ticks2) >= 2
    # degenerate span falls back
    t3, _, _ = WasmMakie.optimize_ticks(5.0, 5.0 + 1.0e-13)
    @test length(t3) == 2
end

# CairoMakie drop-in parity WasmGC differential kernel
function k_cairo_parity_wasm_inner(ctx)
    f = Figure(theme = theme_dark(), size = (640.0, 420.0))
    Label(f[0, :], "WasmGC Parity"; fontsize = 16.0, font = :bold)
    ax1 = Axis(f[1, 1]; title = "Log + Star", yscale = log10, xticklabelrotation = 0.4)
    lines!(
        ax1,
        [1.0, 2.0, 3.0, 4.0],
        [1.0, 10.0, 100.0, 1000.0];
        color = "#56B4E9",
        linestyle = :dashdotdot,
        label = "pow10",
    )
    scatter!(
        ax1,
        [1.0, 2.0, 3.0, 4.0],
        [1.0, 10.0, 100.0, 1000.0];
        marker = :star5,
        color = [0.0, 0.33, 0.66, 1.0],
        colormap = :plasma,
        markersize = 10.0,
    )
    text!(ax1, 2.5, 30.0, "Mid"; align = (:center, :bottom))
    axislegend(ax1; position = :lt)
    ax2 = Axis(f[1, 2]; title = "Arrows + HBar + ECDF")
    barplot!(ax2, [1.0, 2.0, 3.0], [2.0, 4.0, 3.0]; direction = :x, color = :coral)
    arrows2d!(ax2, [0.5, 1.5], [1.0, 2.0], [1.0, 0.5], [0.5, -0.4]; color = :gold)
    ecdfplot!(ax2, [0.2, 0.8, 1.4, 2.1, 2.9]; color = :limegreen)
    render!(f, ctx)
    return Int64(0)
end
k_cairo_parity_wasm() = k_cairo_parity_wasm_inner(WasmCtx())

@testset "CairoMakie parity: colormaps, colors & themes" begin
    # All 25 built-in colormaps + Reverse + (cmap, alpha)
    cmaps = (
        :viridis,
        :plasma,
        :inferno,
        :magma,
        :cividis,
        :turbo,
        :jet,
        :hot,
        :grays,
        :Greys,
        :Blues,
        :Reds,
        :Greens,
        :Oranges,
        :Purples,
        :YlOrRd,
        :YlGnBu,
        :RdBu,
        :coolwarm,
        :seismic,
        :bwr,
        :PiYG,
        :PRGn,
        :Spectral,
        :twilight,
    )
    for cm in cmaps
        spec = WasmMakie.to_colormap_spec(cm)
        c0 = sample_colormap(spec, 0.0)
        c1 = sample_colormap(spec, 1.0)
        @test all(0.0 .<= c0 .<= 1.0)
        @test all(0.0 .<= c1 .<= 1.0)
        @test length(to_colormap(cm)) >= 2
    end
    r0 = sample_colormap(WasmMakie.to_colormap_spec(Reverse(:viridis)), 0.0)
    v1 = sample_colormap(WasmMakie.to_colormap_spec(:viridis), 1.0)
    @test r0 == v1
    ca = sample_colormap(WasmMakie.to_colormap_spec((:plasma, 0.5)), 0.5)
    @test ca[4] ≈ 0.5

    # Colors: Wong palette, Cycled, hex (#RGB, #RGBA, #RRGGBB, #RRGGBBAA), CSS names, tuples
    wc = wong_colors()
    @test length(wc) == 7
    @test wong_colors(0.5)[1][4] == 0.5
    @test to_color(Cycled(1)) == wc[1]
    @test to_color(Cycled(8)) == wc[1]
    @test to_color("#f0a")[1] ≈ 1.0 &&
        to_color("#f0a")[2] ≈ 0.0 &&
        to_color("#f0a")[3] ≈ 170 / 255
    @test to_color("#1f77b4")[1] ≈ 0x1f / 255
    @test to_color("#00ff0080")[4] ≈ 0x80 / 255
    @test to_color((:steelblue, 0.4))[4] ≈ 0.4
    @test to_color(:crimson)[1] > 0.8 && to_color(:gray50)[1] == 127 / 255

    # All 6 CairoMakie themes + set_theme! / with_theme
    @test theme_minimal().xgridvisible == false && theme_minimal().topspinevisible == false
    @test theme_dark().backgroundcolor[1] < 0.2
    @test theme_black().backgroundcolor[1] == 0.0
    @test theme_light().backgroundcolor == (1.0, 1.0, 1.0, 1.0)
    @test theme_ggplot2().axis_backgroundcolor[1] > 0.85
    @test theme_latexfonts().font_family == WasmMakie.FONT_FAMILY_SERIF
    res_bg = with_theme(theme_dark()) do
        Figure().backgroundcolor
    end
    @test res_bg == theme_dark().backgroundcolor
    @test Figure().backgroundcolor == default_theme().backgroundcolor
end

@testset "CairoMakie parity: layout, scales, blocks & axis features" begin
    # Scales, DataAspect/AxisAspect, reversed axes, rotation, custom ticks, axis linking
    fig = Figure(resolution = (800, 500))
    @test fig.width == 800.0 && fig.height == 500.0
    Label(fig[0, :], "Super Title"; fontsize = 18, font = :bold)
    Box(fig[1, 3]; color = (:lightgray, 0.4), strokecolor = :black, strokewidth = 1.0)
    ax1 = Axis(
        fig[1, 1];
        title = "Log10",
        yscale = log10,
        xreversed = true,
        xticklabelrotation = pi / 6,
        aspect = DataAspect(),
        xticks = LinearTicks(4),
    )
    lines!(ax1, [1.0, 2.0, 3.0, 4.0], [1.0, 10.0, 100.0, 1000.0]; label = "log")
    ax2 = Axis(
        fig[1, 2];
        title = "PseudoLog",
        yscale = pseudolog10,
        yticks = ([0.0, 10.0, 100.0], ["0", "10", "100"]),
    )
    lines!(ax2, [1.0, 2.0, 3.0, 4.0], [-5.0, 0.0, 25.0, 200.0]; label = "plog")
    linkxaxes!(ax1, ax2)
    @test ax1.link_x_group != 0 && ax1.link_x_group == ax2.link_x_group
    linkyaxes!(ax1, ax2)
    @test ax1.link_y_group != 0 && ax1.link_y_group == ax2.link_y_group

    # Nested GridLayout via BOTH Makie syntaxes + Legend block + colgap!/rowgap!/resize_to_layout!
    gl = fig[2, 1:2] = GridLayout()
    ax3 = Axis(gl[1, 1]; title = "Sqrt", yscale = sqrt, aspect = AxisAspect(1.5))
    lines!(ax3, [0.0, 1.0, 4.0, 9.0], [0.0, 1.0, 4.0, 9.0])
    ax4 = Axis(gl[1, 2]; title = "Log2", yscale = log2, yreversed = true)
    lines!(ax4, [1.0, 2.0, 3.0], [1.0, 4.0, 16.0])
    Legend(
        fig[2, 3],
        [
            LineElement(color = :steelblue, linestyle = :dash),
            MarkerElement(color = :crimson, marker = :diamond),
            PolyElement(color = (:orange, 0.5), strokecolor = :black),
        ],
        ["Line", "Marker", "Poly"],
        "Legend",
    )
    colgap!(fig, 12)
    rowgap!(fig, 12)
    resize_to_layout!(fig)
    r = RecordingCtx()
    render!(fig, r)
    @test length(r.commands) > 200
    @test any(c -> c.op === :rotate, r.commands) # rotated x tick labels
end

@testset "CairoMakie parity: 2D primitives, 16 markers, new recipes & non-mutating API" begin
    # All 16 markers + Char marker + custom linestyles
    fig = Figure(size = (700, 500))
    ax = Axis(fig[1, 1]; title = "Markers & Recipes")
    markers = (
        :circle,
        :rect,
        :diamond,
        :utriangle,
        :dtriangle,
        :ltriangle,
        :rtriangle,
        :cross,
        :xcross,
        :star5,
        :hexagon,
        :pentagon,
        :octagon,
        :hline,
        :vline,
        '★',
    )
    for (i, mk) in enumerate(markers)
        scatter!(ax, [Float64(i)], [1.0]; marker = mk, markersize = 10.0, color = Cycled(i))
    end
    lines!(ax, [1.0, 8.0, 16.0], [2.0, 2.5, 2.0]; linestyle = :dashdotdot)
    lines!(ax, [1.0, 8.0, 16.0], [3.0, 3.5, 3.0]; linestyle = (:dash, :dense))
    lines!(ax, [1.0, 8.0, 16.0], [4.0, 4.5, 4.0]; linestyle = [8.0, 3.0, 2.0, 3.0])
    band!(
        ax,
        [1.0, 2.0, 3.0, 4.0, 5.0],
        [0.1, 0.2, NaN, 0.1, 0.2],
        [0.5, 0.6, NaN, 0.5, 0.6],
    )
    text!(
        ax,
        8.0,
        5.0,
        "Annotation";
        align = (:center, :bottom),
        rotation = 0.2,
        font = :bold,
    )
    arrows2d!(ax, [2.0, 6.0], [1.5, 1.5], [1.0, -0.5], [0.8, 0.9]; color = :crimson)
    bracket!(ax, 2.0, 4.8, 6.0, 4.8; text = "width", orientation = :up)
    r = RecordingCtx()
    render!(fig, r)
    @test length(r.commands) > 150

    # Horizontal barplot / hist normalizations / horizontal errorbars & rangebars / spy / ecdfplot
    fig2 = Figure(size = (800, 600))
    barplot!(Axis(fig2[1, 1]), [1, 2, 3], [3.0, 5.0, 2.0]; direction = :x, fillto = 0.5)
    hist!(
        Axis(fig2[1, 2]),
        [0.1, 0.2, 0.25, 0.5, 0.55, 0.6, 0.9];
        bins = 5,
        normalization = :pdf,
    )
    hist!(
        Axis(fig2[1, 3]),
        [0.1, 0.2, 0.25, 0.5, 0.55, 0.6, 0.9];
        bins = [0.0, 0.3, 0.7, 1.0],
        normalization = :probability,
        direction = :x,
    )
    errorbars!(
        Axis(fig2[2, 1]),
        [1.0, 2.0],
        [1.0, 2.0],
        [0.2, 0.3],
        [0.4, 0.1];
        direction = :x,
        whiskerwidth = 8.0,
    )
    rangebars!(Axis(fig2[2, 1]), [3.0, 4.0], [0.5, 1.0], [1.5, 2.5]; direction = :x)
    spy!(Axis(fig2[2, 2]), [1.0 0.0 2.0; 0.0 3.0 0.0; 4.0 0.0 5.0]; colormap = :plasma)
    ecdfplot!(Axis(fig2[2, 3]), [1.0, 2.0, 2.5, 4.0, 5.0])
    r2 = RecordingCtx()
    render!(fig2, r2)
    @test length(r2.commands) > 250

    # Non-mutating FigureAxisPlot & AxisPlot destructuring + save + activate!
    fap = scatterlines(1:5, [1.0, 3.0, 2.0, 5.0, 4.0]; color = :steelblue, label = "sl")
    @test fap isa FigureAxisPlot
    f_out, ax_out, plt_out = fap
    @test f_out isa Figure && ax_out isa Axis
    ap = lines(f_out[1, 2], 1:5, [5.0, 4.0, 3.0, 2.0, 1.0])
    @test ap isa AxisPlot
    dir = mktempdir()
    hp = joinpath(dir, "out.html")
    jp = joinpath(dir, "out.json")
    save(hp, fap)
    save(jp, fap)
    @test isfile(hp) && filesize(hp) > 1000
    @test isfile(jp) && startswith(read(jp, String), "[")
    @test WasmMakie.activate!() === nothing
end

@testset "CairoMakie parity WasmGC differential (WasmTarget v0.6 + Node)" begin
    r_host = RecordingCtx()
    k_cairo_parity_wasm_inner(r_host)
    bytes = compile_figure(k_cairo_parity_wasm, ())
    @test bytes isa Vector{UInt8} && length(bytes) > 100_000
    dir = mktempdir()
    wp = joinpath(dir, "parity.wasm")
    write(wp, bytes)
    gp = joinpath(dir, "glue.js")
    write(gp, js_glue())
    checker = joinpath(@__DIR__, "wasm_stream_check.js")
    wasm_json = strip(read(`node $checker $wp $gp k_cairo_parity_wasm`, String))
    @test startswith(wasm_json, "[")
    norm(j) = mktempdir() do d
        f = joinpath(d, "s.json")
        write(f, j)
        strip(read(`node $(joinpath(@__DIR__, "normalize_stream.js")) $f`, String))
    end
    @test norm(to_json(r_host)) == norm(wasm_json)
end

# 3D Axis3 WasmGC differential kernels (surface!, wireframe!, lines!, scatter!, mesh!, multi-panel)
function k_axis3_all_3d_wasm_inner(ctx)
    f = Figure(size = (760.0, 420.0))

    # Left panel: 3D surface! + wireframe! + scatter! + Colorbar
    ax1 = Axis3(
        f[1, 1];
        title = "Surface + Wireframe",
        xlabel = "x",
        ylabel = "y",
        zlabel = "z",
        azimuth = 1.275 * pi,
        elevation = pi / 8,
    )
    nx = Int64(10)
    ny = Int64(10)
    xs = Vector{Float64}(undef, nx)
    ys = Vector{Float64}(undef, ny)
    for i in 1:nx
        xs[i] = -3.0 + 6.0 * Float64(i - 1) / Float64(nx - 1)
    end
    for j in 1:ny
        ys[j] = -3.0 + 6.0 * Float64(j - 1) / Float64(ny - 1)
    end
    zs = Vector{Float64}(undef, nx * ny)
    for j in 1:ny, i in 1:nx
        r = sqrt(xs[i]^2 + ys[j]^2)
        zs[i + (j - 1) * nx] = r == 0.0 ? 1.0 : sin(r) / r
    end
    sf = surface!(ax1, xs, ys, zs, nx, ny; colormap = :viridis)
    wireframe!(ax1, xs, ys, zs, nx, ny; color = (0.0, 0.0, 0.0, 0.25), linewidth = 0.6)
    scatter!(
        ax1,
        Float64[-1.5, 0.0, 1.5],
        Float64[-1.0, 0.0, 1.0],
        Float64[0.5, 1.1, 0.5];
        color = Float64[0.0, 0.5, 1.0],
        colormap = :plasma,
        markersize = 8.0,
    )
    Colorbar(f[1, 2], sf; label = "z")

    # Right panel: 3D lines! + mesh! with perspective camera
    ax2 = Axis3(
        f[1, 3];
        title = "Curve + Mesh",
        xlabel = "x",
        ylabel = "y",
        zlabel = "z",
        azimuth = 0.35 * pi,
        elevation = 0.22 * pi,
        perspectiveness = 0.4,
    )
    nt = Int64(40)
    lx = Vector{Float64}(undef, nt)
    ly = Vector{Float64}(undef, nt)
    lz = Vector{Float64}(undef, nt)
    lc = Vector{Float64}(undef, nt)
    for k in 1:nt
        t = Float64(k - 1) / Float64(nt - 1) * 4.0 * pi
        lx[k] = cos(t)
        ly[k] = sin(t)
        lz[k] = 0.2 * t - 1.2
        lc[k] = Float64(k - 1) / Float64(nt - 1)
    end
    lines!(ax2, lx, ly, lz; color = lc, colormap = :inferno, linewidth = 1.8)
    vx = Float64[0.5, -0.5, 0.0, 0.0, 0.0, 0.0]
    vy = Float64[0.0, 0.0, 0.5, -0.5, 0.0, 0.0]
    vz = Float64[0.0, 0.0, 0.0, 0.0, 0.5, -0.5]
    fc = Int64[1, 3, 5, 3, 2, 5, 2, 4, 5, 4, 1, 5, 3, 1, 6, 2, 3, 6, 4, 2, 6, 1, 4, 6]
    mesh!(ax2, vx, vy, vz, fc; color = :steelblue)

    render!(f, ctx)
    return Int64(0)
end
k_axis3_all_3d_wasm() = k_axis3_all_3d_wasm_inner(WasmCtx())

@testset "Axis3 3D engine: Makie v0.24 defaults, camera math, recipes & layout" begin
    fig = Figure(size = (600, 450))
    ax = Axis3(fig[1, 1]; title = "3D Defaults")
    @test ax.azimuth ≈ 1.275 * pi
    @test ax.elevation ≈ pi / 8
    @test ax.perspectiveness == 0.0
    @test ax.aspect_xyz == (1.0, 1.0, 2.0 / 3.0)
    @test ax.xlabel == "x" && ax.ylabel == "y" && ax.zlabel == "z"
    @test ax.front_spines == false

    # Camera projection math: center of limits maps to center of viewport
    cam = WasmMakie.calculate_axis3_camera(
        -2.0, 2.0, -2.0, 2.0, -1.0, 1.0,
        Rect2(0.0, 0.0, 400.0, 300.0),
        30.0, 30.0, 30.0, 30.0,
        pi / 8, 1.275 * pi, 0.0,
        WasmMakie.ASPECT3_TUPLE, (1.0, 1.0, 2.0 / 3.0),
        WasmMakie.VIEWMODE_FITZOOM,
        false, false, false, 1.0, 1e-3,
    )
    center = WasmMakie.project_point_3d(cam, 0.0, 0.0, 0.0)
    @test abs(center[1] - 200.0) < 1.0e-6
    @test abs(center[2] - 150.0) < 1.0e-6

    # Back-face visibility booleans across azimuth quadrants
    res_q = WasmMakie.resolve_axis3(ax)
    @test res_q.mi1 == false
    @test res_q.mi2 == false
    @test res_q.mi3 == true

    # All 5 core 3D plot recipes + limits!/zlims!/hidedecorations!/hidespines!
    xs = collect(range(-2.0, 2.0; length = 11))
    ys = collect(range(-2.0, 2.0; length = 11))
    zs = [sin(x) * cos(y) for x in xs, y in ys]
    sf = surface!(ax, xs, ys, zs; colormap = :viridis)
    @test sf isa MeshBuffer3D
    @test length(sf.faces) == 2 * 10 * 10 * 3
    wf = wireframe!(ax, xs, ys, zs; color = (:black, 0.3), linewidth = 0.8)
    @test wf isa LineBuffer3D && wf.is_segments
    ln = lines!(ax, [-1.0, 0.0, 1.0], [-1.0, 0.5, 1.0], [0.0, 0.8, -0.2]; color = [0.0, 0.5, 1.0], colormap = :plasma)
    @test ln isa LineBuffer3D && !ln.is_segments && length(ln.colors) == 3
    sc = scatter!(ax, [-1.0, 0.0, 1.0], [0.0, 0.0, 0.0], [0.2, 0.6, 0.2]; color = :crimson, markersize = [6.0, 10.0, 8.0])
    @test sc isa ScatterBuffer3D && length(sc.markersizes) == 3
    verts = Float64[0 0 0; 1 0 0; 0 1 0; 0 0 1]
    faces = Int[1 2 3; 1 2 4; 2 3 4; 1 3 4]
    mb = mesh!(ax, verts, faces; color = :steelblue)
    @test mb isa MeshBuffer3D && length(mb.faces) == 12
    cb = Colorbar(fig[1, 2], sf; label = "z")
    @test cb.lo ≈ minimum(zs) && cb.hi ≈ maximum(zs)

    # Limits, zlims!, autolimits!, hidedecorations!, hidespines!
    zlims!(ax, -2.0, 2.0)
    @test ax.zmin == -2.0 && ax.zmax == 2.0
    limits!(ax, (-3.0, 3.0), (-3.0, 3.0), (-1.5, 1.5))
    @test ax.xmin == -3.0 && ax.ymax == 3.0 && ax.zmax == 1.5
    autolimits!(ax)
    @test isnan(ax.xmin) && isnan(ax.zmax)

    r = RecordingCtx()
    render!(fig, r)
    @test length(r.commands) > 100
    @test any(c -> c.op === :draw_image_buf || c.op === :put_image_buf, r.commands)
    @test any(c -> c.op === :fill_text_str || c.op === :fill_text_buf, r.commands)

    # Non-mutating wireframe + Axis + Axis3 multi-panel GridLayout
    fap_wf = wireframe(xs, ys, zs; color = :steelblue)
    @test fap_wf isa FigureAxisPlot
    f_w, ax_w, p_w = fap_wf
    @test f_w isa Figure && ax_w isa Axis3 && p_w isa LineBuffer3D
    hidedecorations!(ax_w)
    hidespines!(ax_w)
    @test !ax_w.xgridvisible && !ax_w.xspinesvisible && !ax_w.zticksvisible

    fig_mp = Figure(size = (800, 380))
    ax2d = Axis(fig_mp[1, 1]; title = "2D")
    cf = contourf!(ax2d, xs, ys, zs; colormap = :viridis)
    ax3d = Axis3(fig_mp[1, 2]; title = "3D")
    surface!(ax3d, xs, ys, zs; colormap = :viridis)
    Colorbar(fig_mp[1, 3], cf)
    r_mp = RecordingCtx()
    render!(fig_mp, r_mp)
    @test length(r_mp.commands) > 200
end

@testset "Axis3 3D WasmGC differential (WasmTarget v0.7 + Node)" begin
    r_host = RecordingCtx()
    k_axis3_all_3d_wasm_inner(r_host)
    bytes = compile_figure(k_axis3_all_3d_wasm, ())
    @test bytes isa Vector{UInt8} && length(bytes) > 100_000
    dir = mktempdir()
    wp = joinpath(dir, "axis3.wasm")
    write(wp, bytes)
    gp = joinpath(dir, "glue.js")
    write(gp, js_glue())
    checker = joinpath(@__DIR__, "wasm_stream_check.js")
    wasm_json = strip(read(`node $checker $wp $gp k_axis3_all_3d_wasm`, String))
    @test startswith(wasm_json, "[")
    norm(j) = mktempdir() do d
        f = joinpath(d, "s.json")
        write(f, j)
        strip(read(`node $(joinpath(@__DIR__, "normalize_stream.js")) $f`, String))
    end
    @test norm(to_json(r_host)) == norm(wasm_json)
end

@testset "First-class notebook display & WasmMakiePlutoExt" begin
    # 1. Singleton / cached assets (zero repeated disk I/O + stable objectid)
    @test WasmMakie._font_faces_data() === WasmMakie._font_faces_data()
    @test objectid(WasmMakie._font_faces_data()) == objectid(WasmMakie._font_faces_data())
    @test font_faces_json() === font_faces_json()
    @test js_glue() === js_glue()
    @test js_specs() === js_specs()
    @test replay_js() === replay_js()
    @test occursin("canvas2d_fonts_ready", js_glue())

    # 2. Standard Base.show(text/html) uses responsive HiDPI + safe JSON escaping
    fig_xss = Figure(size = (240, 160))
    lines!(Axis(fig_xss[1, 1]; title = "a </script> b"), [0.0, 1.0], [0.0, 1.0])
    html_std = repr(MIME"text/html"(), fig_xss)
    @test occursin("wasmmakie-figure", html_std)
    @test occursin("canvas2d_setup_hidpi", html_std)
    @test occursin("canvas2d_fonts_ready", html_std)
    @test occursin("<\\/script>", html_std)
    @test !occursin("a </script> b", html_std)
    @test !occursin("getPublishedObject", html_std)

    # FigureAxisPlot forwards through the exact same Base.show path
    fap_std = lines([0.0, 1.0, 2.0], [0.0, 1.0, 0.5])
    html_fap = repr(MIME"text/html"(), fap_std)
    @test occursin("canvas2d_setup_hidpi", html_fap)
    @test occursin("wasmmakie-figure", html_fap)

    # 3. Load AbstractPlutoDingetjes -> WasmMakiePlutoExt auto-activates
    @eval import AbstractPlutoDingetjes
    ext = Base.get_extension(WasmMakie, :WasmMakiePlutoExt)
    @test ext !== nothing

    # Non-Pluto IO still emits standard self-contained html_snippet
    plain_after_ext = repr(MIME"text/html"(), fig_xss)
    @test occursin("<canvas ", plain_after_ext)
    @test !occursin("getPublishedObject", plain_after_ext)

    # Mock Pluto IOContext with published_to_js support
    published = Dict{String, Any}()
    published_ids = UInt[]
    mock_pub = (io_p, x) -> begin
        push!(published_ids, objectid(x))
        key = "nb/$(string(objectid(x), base = 16))"
        published[key] = x
        write(io_p, "/* published */ getPublishedObject(\"$(key)\")")
    end
    pluto_ctx(buf; cell_id = "cell-1234-5678") = IOContext(
        buf,
        :is_pluto => true,
        :pluto_cell_id => cell_id,
        :pluto_supported_integration_features => Any[
            AbstractPlutoDingetjes.Display.published_to_js,
        ],
        :pluto_published_to_js => mock_pub,
    )

    fig_red = Figure(size = (200, 140), backgroundcolor = :red)
    lines!(Axis(fig_red[1, 1]), [0.0, 1.0], [0.0, 1.0])
    fig_blue = Figure(size = (200, 140), backgroundcolor = :blue)
    lines!(Axis(fig_blue[1, 1]), [0.0, 1.0], [1.0, 0.0])

    buf1 = IOBuffer()
    show(pluto_ctx(buf1), MIME"text/html"(), fig_red)
    out1 = String(take!(buf1))

    # Payload deduplicates the bundled font atlas via published_to_js
    @test occursin("<script id=\"wasmmakie-pluto-cell-123-1\">", out1)
    @test occursin("getPublishedObject(", out1)
    @test !occursin("data:font/woff2;base64,", out1)
    @test ncodeunits(out1) < 80_000 # ~20 KB vs ~100 KB inline
    @test occursin("wasmmakie-figure", out1)
    @test occursin("return __root;", out1)

    # Snapshot.jl differential oracle regex contract MUST match verbatim
    replay_re = r"replayCommands\((\[.*?\]), __canvas, canvas2d_imports"s
    m_oracle = match(replay_re, out1)
    @test m_oracle !== nothing
    @test startswith(m_oracle.captures[1], "[")

    # Second render (re-run of the same cell) gets the EXACT same stable script id
    # and publishes the EXACT same singleton objectid (100% Pluto cache hit)
    buf2 = IOBuffer()
    show(pluto_ctx(buf2), MIME"text/html"(), fig_blue)
    out2 = String(take!(buf2))
    @test occursin("<script id=\"wasmmakie-pluto-cell-123-1\">", out2)

    # FigureAxisPlot in Pluto also routes through WasmMakiePlutoExt
    buf_fap = IOBuffer()
    show(pluto_ctx(buf_fap), MIME"text/html"(), fap_std)
    out_fap = String(take!(buf_fap))
    @test occursin("getPublishedObject(", out_fap)
    @test !occursin("data:font/woff2;base64,", out_fap)
    @test length(unique(published_ids)) == 1
    @test length(published) == 1

    # Multiple figures in the SAME cell render get distinct deterministic IDs (-1, -2)
    buf_multi = IOBuffer()
    ctx_multi = pluto_ctx(buf_multi; cell_id = "multi123")
    show(ctx_multi, MIME"text/html"(), fig_red)
    show(ctx_multi, MIME"text/html"(), fig_blue)
    out_multi = String(take!(buf_multi))
    @test occursin("<script id=\"wasmmakie-pluto-multi123-1\">", out_multi)
    @test occursin("<script id=\"wasmmakie-pluto-multi123-2\">", out_multi)

    # Older Pluto fallback (:is_pluto => true without published_to_js)
    buf_old = IOBuffer()
    show(IOContext(buf_old, :is_pluto => true), MIME"text/html"(), fig_red)
    out_old = String(take!(buf_old))
    @test occursin("<script id=\"wasmmakie-pluto-1\">", out_old)
    @test occursin("data:font/woff2;base64,", out_old)
    @test occursin("return __root;", out_old)

    # 4. Headless Chromium verification:
    #    (a) Multi-figure font race fix (fig1 fonts=true, fig2 fonts=false)
    #    (b) Pluto live in-place `this` canvas reuse + transparent clear + Snapshot mount
    script = joinpath(dirname(@__DIR__), "assets", "render_page.mjs")
    m1 = match(r"<script[^>]*>(.*)</script>"s, out1)
    m2 = match(r"<script[^>]*>(.*)</script>"s, out2)
    @test m1 !== nothing && m2 !== nothing
    code1 = m1.captures[1]
    code2 = m2.captures[1]
    pub_key = only(keys(published))

    dir = mktempdir()
    test_html = joinpath(dir, "pluto_and_fonts.html")
    write(
        test_html,
        """<!doctype html><html><body>
        $(html_snippet(fig_red; id = "f1", fonts = true, hidpi = true))
        $(html_snippet(fig_blue; id = "f2", fonts = false, hidpi = true))
        <div id="pluto-host"></div>
        <div id="snap-host"></div>
        <script>
        (async function () {
          const runPlutoScript = async (code, thisVal, getPub) => {
            const fn = Function("getPublishedObject", "\\"use strict\\"; return (async () => {" + code + "})()");
            return await fn.bind(thisVal)(getPub);
          };
          const pubFaces = $(font_faces_json());
          const getPub = (id) => id === "$(pub_key)" ? pubFaces : undefined;

          // Wait for static multi-figure snippets to finish (tests font race fix)
          const waitDone = (el) => new Promise((res) => {
            (function poll() {
              if (el && el.dataset.wasmmakieDone === "1") res();
              else setTimeout(poll, 10);
            })();
          });
          await waitDone(document.getElementById("f1"));
          await waitDone(document.getElementById("f2"));

          const code1 = $(repr(code1));
          const code2 = $(repr(code2));

          // Pluto Run 1 (red) -> creates root + canvas
          const host = document.getElementById("pluto-host");
          const r1 = await runPlutoScript(code1, null, getPub);
          host.appendChild(r1);
          const c1 = r1.querySelector("canvas");
          const px1 = c1.getContext("2d").getImageData(2, 2, 1, 1).data;

          // Pluto Run 2 (@bind tick -> blue) -> MUST reuse exact same root & canvas in place
          const r2 = await runPlutoScript(code2, r1, getPub);
          const c2 = r2.querySelector("canvas");
          const px2 = c2.getContext("2d").getImageData(2, 2, 1, 1).data;

          // Snapshot static mount (this === undefined)
          const rSnap = await runPlutoScript(code1, undefined, getPub);
          document.getElementById("snap-host").appendChild(rSnap);
          const cSnap = rSnap.querySelector("canvas");
          const pxSnap = cSnap.getContext("2d").getImageData(2, 2, 1, 1).data;

          const ok = (
            r2 === r1 &&
            c2 === c1 &&
            px1[0] > 200 && px1[2] < 30 &&
            px2[2] > 200 && px2[0] < 30 &&
            pxSnap[0] > 200 && pxSnap[2] < 30 &&
            globalThis.__wasmmakieFontKeys && globalThis.__wasmmakieFontKeys.size >= 4
          );
          if (!ok) {
            window.__error = "pluto/font check failed: " + JSON.stringify({
              sameRoot: r2 === r1, sameCanvas: c2 === c1,
              px1: Array.from(px1), px2: Array.from(px2), pxSnap: Array.from(pxSnap),
              fontKeys: globalThis.__wasmmakieFontKeys ? globalThis.__wasmmakieFontKeys.size : 0
            });
          } else {
            // Paint a tiny marker on #c? No, render_page.mjs snapshots #c or canvas;
            // reuse c2 as #c so render_page.mjs exits cleanly with 0.
            c2.id = "c";
            window.__done = true;
          }
        })();
        </script>
        </body></html>""",
    )
    png_out = joinpath(dir, "pluto_and_fonts.png")
    out_p = IOBuffer()
    proc_p = run(pipeline(ignorestatus(`node $script $test_html $png_out`); stdout = out_p))
    if proc_p.exitcode == 2
        _playwright_skip_or_fail()
    else
        @test proc_p.exitcode == 0
    end
end

@testset "WasmMakie scaffold" begin
    @test WasmMakie isa Module
    @test pkgversion(WasmMakie) isa VersionNumber
    # Host-agnostic guarantee: no web-framework or notebook-system reference
    # may ever appear in src/. This test is the enforcement.
    src_dir = joinpath(dirname(@__DIR__), "src")
    banned = ["Therapy", "Pluto", "Sessions.jl", "Snapshot.jl", "using Snapshot"]
    for (root, _, files) in walkdir(src_dir), f in files
        endswith(f, ".jl") || continue
        content = read(joinpath(root, f), String)
        for word in banned
            @test !occursin(word, content)
        end
    end
end

@testset "non-mutating FigureAxisPlot/AxisPlot WasmGC compilation" begin
    function _fap_plain(k::Int64)::Int64
        xs = Float64[0.0, 1.0, 2.0, 3.0]
        ys = Float64[0.0, sin(Float64(k)), sin(2.0 * Float64(k)), sin(3.0 * Float64(k))]
        WasmMakie.render!(WasmMakie.lines(xs, ys), WasmMakie.WasmCtx())
        return Int64(0)
    end
    function _fap_kwargs(k::Int64)::Int64
        xs = Float64[0.0, 1.0, 2.0, 3.0]
        ys = Float64[0.0, sin(Float64(k)), sin(2.0 * Float64(k)), sin(3.0 * Float64(k))]
        fap = WasmMakie.lines(
            xs,
            ys;
            figure = (; size = (720, 360)),
            axis = (; title = "Hi"),
            color = :crimson,
        )
        WasmMakie.render!(fap, WasmMakie.WasmCtx())
        return Int64(0)
    end
    function _ap_gridpos(k::Int64)::Int64
        xs = Float64[0.0, 1.0, 2.0, 3.0]
        ys = Float64[0.0, sin(Float64(k)), sin(2.0 * Float64(k)), sin(3.0 * Float64(k))]
        fig = WasmMakie.Figure()
        WasmMakie.lines(fig[1, 1], xs, ys; axis = (; title = "GP"), color = :navy)
        WasmMakie.render!(fig, WasmMakie.WasmCtx())
        return Int64(0)
    end

    @test length(WasmMakie.compile_figure(_fap_plain, (Int64,))) > 1000
    @test length(WasmMakie.compile_figure(_fap_kwargs, (Int64,))) > 1000
    @test length(WasmMakie.compile_figure(_ap_gridpos, (Int64,))) > 1000
end

function _wave2a_opt_kernel()::Int64
    fig = WasmMakie.Figure(size = (240.0, 180.0))
    ax = WasmMakie.Axis(fig[1, 1])
    WasmMakie.lines!(ax, Float64[0.0, 1.0], Float64[0.0, 1.0])
    WasmMakie.render!(fig, WasmMakie.WasmCtx())
    return Int64(0)
end

function _wave2a_surf_kernel()::Int64
    xs = Float64[0.0, 1.0, 2.0]
    ys = Float64[0.0, 1.0, 2.0]
    zs = Float64[sin(x) * cos(y) for x in xs, y in ys]
    fap = WasmMakie.surface(xs, ys, zs)
    WasmMakie.render!(fap, WasmMakie.WasmCtx())
    return Int64(0)
end

function _drawn_text_pairs(r::RecordingCtx)
    pairs = Tuple{String, Float64, Float64}[]
    cur_size = 0.0
    for c in r.commands
        if c.op === :set_font
            cur_size = c.fargs[1]
        elseif c.op === :fill_text_str
            push!(pairs, (c.sargs[1], c.fargs[2], cur_size))
        end
    end
    return pairs
end

@testset "Wave 2A P0, compression & API parity regressions" begin
    # P0-1: TickLabel.sup rendered cleanly in Axis, Colorbar, and Axis3 (zero '^' fallback)
    @test count("const MINUS_SIGN", read(joinpath(dirname(@__DIR__), "src", "vendor", "tick_format.jl"), String)) == 1
    fig_sup = Figure(size = (480, 320))
    ax_sup = Axis(fig_sup[1, 1]; xticklabelrotation = pi / 6)
    lines!(ax_sup, [0.0, 1.0e-9, 2.0e-9], [0.0, 1.0e-8, 2.0e-8])
    Colorbar(fig_sup[1, 2]; colorrange = (0.0, 2.0e-9), ticklabelsize = 12.0)
    ax3_sup = Axis3(fig_sup[1, 3])
    lines!(ax3_sup, [0.0, 1.0e-9, 2.0e-9], [0.0, 1.0, 2.0], [0.0, 1.0e-9, 2.0e-9])
    r_sup = RecordingCtx()
    render!(fig_sup, r_sup)
    tp = _drawn_text_pairs(r_sup)
    @test !any(p -> occursin('^', p[1]), tp)
    # Makie draws superscripts at 0.66 of the text size (basic_recipes/text.jl).
    @test any(p -> p[1] == "−9" && isapprox(p[3], 0.66 * 14.0; atol = 0.05), tp) # Axis
    @test any(p -> p[1] == "−9" && isapprox(p[3], 0.66 * 12.0; atol = 0.05), tp) # Colorbar
    @test any(p -> p[1] == "−8" && isapprox(p[3], 0.66 * 14.0; atol = 0.05), tp) # Axis ytick

    # P0-2: font family enum codes align with S.fonts (:sans=0, :dejavu=1, :mono=2, :serif=3)
    @test WasmMakie.FONT_FAMILY_SANS == 0
    @test WasmMakie.FONT_FAMILY_DEJAVU == 1
    @test WasmMakie.FONT_FAMILY_MONO == 2
    @test WasmMakie.FONT_FAMILY_SERIF == 3
    @test theme_latexfonts().font_family == WasmMakie.FONT_FAMILY_SERIF
    @test WasmMakie._font_family_code(:mono) == 2
    glue = js_glue()
    m_fonts = match(r"fonts:\s*\[([^\]]+)\]", glue)
    @test m_fonts !== nothing
    flist = split(m_fonts.captures[1], "',")
    @test length(flist) == 4
    @test occursin("WasmMakie Heros", flist[1])
    @test occursin("DejaVu Sans", flist[2])
    @test occursin("monospace", flist[3])
    @test occursin("Computer Modern", flist[4])

    # P0-3: docs/src/routes/stack/index.jl browser snippet fixes
    stack_src = read(joinpath(dirname(@__DIR__), "docs", "src", "routes", "stack", "index.jl"), String)
    @test !occursin("presenter.offscreen", stack_src)
    @test occursin("presenter.target", stack_src)
    # The presenter sizes its own buffer, so the snippet must not size it a second time.
    @test !occursin("canvas2d_setup_hidpi", stack_src)
    @test occursin("presenter.present()", stack_src)
    @test occursin("canvas2d_load_fonts", stack_src)
    @test occursin("dart:", stack_src) && occursin("io:", stack_src)

    # P0-4a: contourf! non-uniform vector levels + NaN cells
    fig_cf = Figure(size = (260, 200))
    ax_cf = Axis(fig_cf[1, 1])
    z_cf = [0.0 -0.5 0.5; NaN 0.8 1.2; -0.8 0.1 0.9]
    cf_hm = contourf!(ax_cf, [0.0, 1.0, 2.0], [0.0, 1.0, 2.0], z_cf; levels = [-1.0, -0.2, 0.3, 1.0])
    @test !isempty(cf_hm.xs) && all(isfinite, cf_hm.xs) && all(isfinite, cf_hm.ys)
    @test minimum(cf_hm.ys) >= 1.0 # both cells touching the NaN stay empty
    r_cf = RecordingCtx()
    render!(fig_cf, r_cf)
    @test any(c -> c.op === :fill_nonzero || c.op === :fill_evenodd, r_cf.commands)

    # P0-4b: PLOT_SEGMENTS dash pattern is scaled once by linewidth (not lw^2)
    fig_seg = Figure(size = (240, 180))
    ax_seg = Axis(fig_seg[1, 1]; limits = (0, 2, 0, 2))
    linesegments!(ax_seg, [0.0, 1.0], [0.0, 1.0]; linestyle = :dash, linewidth = 3.0)
    r_seg = RecordingCtx()
    render!(fig_seg, r_seg)
    dash_pushes = [c.fargs[1] for c in r_seg.commands if c.op === :dash_buf_push]
    @test dash_pushes == [9.0, 9.0] # dash 3, gap 3 line widths (Makie conversions.jl `line_diff_pattern`)

    # P0-4c: render! transparent/translucent clearing + opaque fast-path
    fig_tr = Figure(size = (120, 90), backgroundcolor = :transparent)
    r_tr = RecordingCtx()
    render!(fig_tr, r_tr)
    @test popfirst!(r_tr.commands).op === :begin_frame
    @test r_tr.commands[1].op === :clear_rect
    @test !any(c -> c.op === :fill_rect, r_tr.commands)
    fig_semi = Figure(size = (120, 90), backgroundcolor = (:white, 0.5))
    r_semi = RecordingCtx()
    render!(fig_semi, r_semi)
    @test popfirst!(r_semi.commands).op === :begin_frame
    @test r_semi.commands[1].op === :clear_rect
    @test r_semi.commands[2].op === :set_fill_rgba && r_semi.commands[3].op === :fill_rect

    # P0-4d: WilkinsonTicks(k) honors k_ideal
    fig_wt = Figure(size = (300, 200))
    ax_w5 = Axis(fig_wt[1, 1]; xticks = WilkinsonTicks(5), limits = (0, 10, 0, 1))
    ax_w12 = Axis(fig_wt[1, 2]; xticks = WilkinsonTicks(12), limits = (0, 10, 0, 1))
    @test length(WasmMakie.resolve_axis(ax_w12).xticks) > length(WasmMakie.resolve_axis(ax_w5).xticks)

    # Tier 1: zero Base.Ryu in src/, edge ticks, compact LUTs & 9 new colormaps + loud errors
    for (root, _, files) in walkdir(joinpath(dirname(@__DIR__), "src")), f in files
        endswith(f, ".jl") || continue
        @test !occursin("Base.Ryu.", read(joinpath(root, f), String))
    end
    @test WasmMakie.format_ticks_plain([0.05, 0.15]) == ["0.05", "0.15"]
    @test WasmMakie.format_ticks_plain([0.05, 0.1]; minus_sign = true) == ["0.05", "0.10"]
    @test eltype(WasmMakie.GLYPH_METRICS) === NTuple{5, Int16}
    @test eltype(WasmMakie.VIRIDIS) === UInt32
    vmid = sample_colormap(WasmMakie.to_colormap_spec(:viridis), 0.5)
    for cm in (:Oranges, :Purples, :YlOrRd, :YlGnBu, :seismic, :bwr, :PiYG, :PRGn, :twilight)
        c = sample_colormap(WasmMakie.to_colormap_spec(cm), 0.5)
        @test c != vmid
    end
    @test_throws ErrorException WasmMakie.to_colormap_spec(:definitely_not_a_colormap)

    # Tier 1: font bundle size, font_urls, LICENSES/MANIFEST compliance
    default_faces_json = font_faces_json()
    @test ncodeunits(default_faces_json) < 120_000
    @test occursin("https://cdn.example.com/WasmMakieHeros-Regular.woff2", font_faces_json(; font_urls = "https://cdn.example.com"))
    font_dict = Dict(
        "WasmMakieHeros-Regular.woff2" => "https://custom/reg.woff2",
        "WasmMakieHeros-Bold.woff2" => "https://custom/bold.woff2",
        "WasmMakieHeros-Italic.woff2" => "https://custom/it.woff2",
        "WasmMakieHeros-BoldItalic.woff2" => "https://custom/bi.woff2",
    )
    @test occursin("https://custom/reg.woff2", font_faces_json(; font_urls = font_dict))
    @test_throws ErrorException font_faces_json(; font_urls = Dict("only_one" => "x"))
    @test isfile(joinpath(WasmMakie.FONTS_DIR, "MANIFEST-wasmmakie-fonts.txt"))
    lic = read(joinpath(WasmMakie.FONTS_DIR, "LICENSES.md"), String)
    @test !occursin("Noto", lic) && !occursin("Fira", lic) && !occursin("Hack", lic) && !occursin("BlackChancery", lic)
    @test occursin("WasmMakie Heros", lic) && occursin("DejaVu Sans", lic)

    # Tier 1: html_snippet runtime & fonts dedup + data-therapy-rerun + Snapshot oracle regex + Chromium multi-snippet
    f_dedup = Figure(size = (200, 140))
    lines!(Axis(f_dedup[1, 1]), [0.0, 1.0], [0.0, 1.0]; color = :crimson)
    s_head = html_snippet(f_dedup; id = "d1", fonts = true, runtime = true)
    s_tail = html_snippet(f_dedup; id = "d2", fonts = false, runtime = false)
    @test occursin("data-therapy-rerun=\"blocking\"", s_head)
    @test occursin("data-therapy-rerun=\"blocking\"", s_tail)
    @test !occursin("function canvas2d_imports", s_tail)
    @test !occursin("data:font/", s_tail)
    @test ncodeunits(s_tail) < 12_000
    replay_re = r"replayCommands\((\[.*?\]), __canvas, canvas2d_imports"s
    @test match(replay_re, s_head) !== nothing
    @test match(replay_re, s_tail) !== nothing

    # Tier 2: compile_figure(opt_level, exception_mode), irregular/log heatmap, multiline _text!, Axis3 miter, loud parser errors, surface/axis=(type=...), margin tuples, title/label colors, screen_to_data
    bytes_oz = WasmMakie.compile_figure(_wave2a_opt_kernel, (); opt_level = :Oz, exception_mode = :values)
    @test length(bytes_oz) > 100 && bytes_oz[1:4] == UInt8[0x00, 0x61, 0x73, 0x6D]

    fig_hm_irr = Figure(size = (240, 180))
    heatmap!(Axis(fig_hm_irr[1, 1]), [0.0, 0.2, 1.5, 4.0], [0.0, 1.0, 3.0], Float64[i + j for i in 1:3, j in 1:2])
    r_hm_irr = RecordingCtx()
    render!(fig_hm_irr, r_hm_irr)
    @test !any(c -> c.op === :draw_image_buf, r_hm_irr.commands)
    @test any(c -> c.op === :fill_nonzero, r_hm_irr.commands)

    fig_hm_log = Figure(size = (240, 180))
    heatmap!(Axis(fig_hm_log[1, 1]; xscale = log10), [1.0, 10.0, 100.0], [0.0, 1.0, 2.0], Float64[1 2; 3 4])
    r_hm_log = RecordingCtx()
    render!(fig_hm_log, r_hm_log)
    @test !any(c -> c.op === :draw_image_buf, r_hm_log.commands)
    @test any(c -> c.op === :fill_nonzero, r_hm_log.commands)

    fig_ml = Figure(size = (240, 180))
    text!(Axis(fig_ml[1, 1]; limits = (0, 2, 0, 2)), 1.0, 1.0, "Line A\nLine B\nLine C")
    r_ml = RecordingCtx()
    render!(fig_ml, r_ml)
    ml_ys = [c.fargs[2] for c in r_ml.commands if c.op === :fill_text_str && startswith(c.sargs[1], "Line ")]
    @test length(ml_ys) == 3 && ml_ys[1] < ml_ys[2] < ml_ys[3]

    fig_a3_miter = Figure(size = (260, 200))
    ax_a3m = Axis3(fig_a3_miter[1, 1])
    lines!(ax_a3m, [0.0, 1.0, 2.0], [0.0, 1.0, 0.0], [0.0, 0.5, 1.0])
    r_a3m = RecordingCtx()
    render!(fig_a3_miter, r_a3m)
    @test any(c -> c.op === :set_miter_limit && isapprox(c.fargs[1], 1.0 / sin(WasmMakie.THEME_MITER_LIMIT_ANGLE / 2.0); atol = 1.0e-6), r_a3m.commands)

    @test_throws ErrorException Axis(Figure()[1, 1]; xticks = :invalid_ticks)
    @test_throws ErrorException Axis(Figure()[1, 1]; aspect = :invalid_aspect)
    @test_throws ErrorException Axis(Figure()[1, 1]; limits = (1, 2, 3))
    @test_throws ErrorException Axis(Figure()[1, 1]; xautolimitmargin = (1, 2, 3))
    @test_throws ErrorException Axis3(Figure()[1, 1]; aspect = :invalid_aspect)
    @test_throws ErrorException Axis3(Figure()[1, 1]; limits = (1, 2))

    xs_s = [0.0, 1.0, 2.0]
    zs_s = [sin(x) * cos(y) for x in xs_s, y in xs_s]
    fap_s3 = surface(xs_s, xs_s, zs_s)
    @test fap_s3.axis isa Axis3
    fap_s2 = surface(xs_s, xs_s, zs_s; axis = (type = Axis, title = "2D surface"))
    @test fap_s2.axis isa Axis && fap_s2.axis.title == "2D surface"
    fap_l3 = lines(xs_s, xs_s, xs_s; axis = (type = Axis3, title = "3D lines"))
    @test fap_l3.axis isa Axis3 && fap_l3.axis.title == "3D lines"
    @test length(WasmMakie.compile_figure(_wave2a_surf_kernel, ())) > 1000

    ax_asym = Axis(Figure()[1, 1]; xautolimitmargin = (0.0, 0.25))
    lines!(ax_asym, [0.0, 4.0], [0.0, 1.0])
    xmin_a, xmax_a, _, _ = WasmMakie.final_limits(ax_asym)
    @test xmin_a == 0.0 && xmax_a ≈ 5.0
    ax3_asym = Axis3(Figure()[1, 1]; zautolimitmargin = (0.0, 0.5))
    lines!(ax3_asym, [0.0, 1.0], [0.0, 1.0], [0.0, 2.0])
    res3_asym = WasmMakie.resolve_axis3(ax3_asym)
    @test res3_asym.zmin == 0.0 && res3_asym.zmax ≈ 3.0

    fig_col = Figure(size = (300, 220))
    Axis(
        fig_col[1, 1];
        title = "T",
        subtitle = "S",
        xlabel = "X",
        ylabel = "Y",
        titlecolor = :red,
        subtitlecolor = :green,
        xlabelcolor = :blue,
        ylabelcolor = :orange,
    )
    r_col = RecordingCtx()
    render!(fig_col, r_col)
    fill_cols = NTuple{4, Float64}[]
    for k in eachindex(r_col.commands)
        if r_col.commands[k].op === :fill_text_str && r_col.commands[k].sargs[1] in ("T", "S", "X", "Y")
            for j in (k - 1):-1:1
                if r_col.commands[j].op === :set_fill_rgba
                    fa = r_col.commands[j].fargs
                    push!(fill_cols, (fa[1], fa[2], fa[3], fa[4]))
                    break
                end
            end
        end
    end
    @test (255.0, 0.0, 0.0, 1.0) in fill_cols
    @test (0.0, 128.0, 0.0, 1.0) in fill_cols
    @test (0.0, 0.0, 255.0, 1.0) in fill_cols
    @test (255.0, 165.0, 0.0, 1.0) in fill_cols

    fig_s2d = Figure(size = (400, 300))
    ax_s2d = Axis(fig_s2d[1, 1]; limits = (1.0, 100.0, 0.0, 10.0), xscale = log10, yreversed = true)
    t_s2d = WasmMakie._find_axis_transform(fig_s2d, ax_s2d)[2]
    px_test = WasmMakie.px_x(t_s2d, 10.0)
    py_test = WasmMakie.px_y(t_s2d, 3.5)
    dx_back, dy_back = screen_to_data(fig_s2d, ax_s2d, px_test, py_test)
    @test dx_back ≈ 10.0 && dy_back ≈ 3.5
end


@testset "points, rectangles and intervals" begin
    p=Point2f(1,2)
    @test p isa Point{2,Float32}
    @test p+Vec2f(1,1)==Point2f(2,3)
    @test p-Point2f(1)==(0,1)
    @test 2p==(2,4)
    @test p.*2==(2,4)
    @test norm(Point2(3,4))==5
    @test Point2f(0)==(0,0)
    @test Vec3f(1,2,3)-Vec3f(1) isa Vec{3,Float32}
    @test Point2(1,2.5) isa Point{2,Float64}
    @test Point2f.([1,2],[3,4])==[Point2f(1,3),Point2f(2,4)]
    @test Point{2,Float64}[(1,2)][1]==(1,2)
    x,y=p
    @test (x,y)==(1,2)
    @test sum(p)==3
    @test origin(Rect(0,1,2,3))==(0,1)
    @test (0..1)[2]==1
    @test Rect2f(Point2f(0),Vec2f(1,2)).h==2
    @test cross(Vec3f(1,0,0),Vec3f(0,1,0))==(0,0,1)
    @test Point2f((1,2))==p
    @test Point3f(p,3)==(1,2,3)
    @test Point2f(cos(1),sin(1)) isa Point2f
    @test isnan(Point2f(NaN,1))
    @test maximum(Rect2f([Point2f(0,0),Point2f(2,3)]))==(2,3)
    @test sort([Point2f(2,1),p])[1]==p
    @test Point2f[p, Point2d(3,4)][2]==(3,4)
end

"Canvas calls of a figure, by name."
function drawn(fig)
    r = RecordingCtx()
    render!(fig, r)
    return r.commands
end
count_ops(fig, name) = count(c -> c.op === name, drawn(fig))

module PlotCases
    const LOOSE = Dict{String, Float64}()
    include(joinpath(@__DIR__, "..", "reftests", "plot_setup.jl"))
end

@testset "every figure of the comparison with CairoMakie draws" begin
    @test length(PlotCases.CASES) >= 270
    bad = String[]
    for (name, ex) in PlotCases.CASES
        try
            r = RecordingCtx()
            Base.invokelatest(render!, PlotCases.figure(PlotCases.W, ex), r)
            length(r.commands) > 5 || push!(bad, "$name draws nothing")
            k = findfirst(c -> !all(isfinite, c.fargs), r.commands)
            k === nothing || push!(bad, "$name: $(r.commands[k].op) gets $(r.commands[k].fargs)")
        catch err
            push!(bad, "$name: $(first(sprint(showerror, err), 200))")
        end
    end
    @test bad == String[]
end

@testset "lights, patterns, legends and marker sizes" begin
    # Lights: the theme sets them, a list replaces them, one that is missing is off.
    f = Figure()
    s = LScene(f[1, 1]; show_axis = false)
    l = getfield(s, :lights)
    @test l.ambient == (0.45, 0.45, 0.45) && l.camera_relative
    set_lights!(s, [DirectionalLight(:red, (0, 0, -1)), PointLight(:white, (0, 0, 0))])
    @test l.ambient == (0.0, 0.0, 0.0) && l.color == (1.0, 0.0, 0.0) && !l.camera_relative
    set_ambient_light!(s, :blue)
    @test l.ambient == (0.0, 0.0, 1.0)
    with_theme(; ambient = (0.1, 0.2, 0.3)) do
        g = Figure()
        @test getfield(Axis3(g[1, 1]), :lights).ambient == (0.1, 0.2, 0.3)
    end

    # Patterns
    @test length(Pattern('x').dirs) == 2 && length(Pattern("/").dirs) == 1
    @test_throws ArgumentError Pattern('?')
    @test_throws ErrorException LinePattern(; width = [1, 2], direction = [(1, 0), (0, 1), (1, 1)])
    f = Figure()
    a = Axis(f[1, 1])
    plain = count_ops(f, :clip_nonzero)
    barplot!(a, 1:3, 1:3; color = Pattern('/'))
    @test count_ops(f, :clip_nonzero) == plain + 3

    # Markers in data units get smaller with distance.
    f = Figure()
    s = LScene(f[1, 1]; show_axis = false)
    p = scatter!(s, [0.0, 3.0], [0.0, 3.0], [0.0, 3.0]; markerspace = :data, markersize = 0.5)
    v = cameracontrols(s)
    cam = WasmMakie._scene_camera(v, (0.0, 0.0, 0.0), (3.0, 3.0, 3.0), Rect2(0.0, 0.0, 400.0, 400.0), getfield(s, :lights))
    sizes = WasmMakie._pixel_markers(cam, getfield(p, :plot), [0.0, 3.0]).markersizes
    @test sizes[2] > 1.5 * sizes[1] > 5 # the camera is on the side of (3, 3, 3)

    # Legend entries take changes and pictures.
    f = Figure()
    a = Axis(f[1, 1])
    lines!(a, 1:3, 1:3; label = "a" => (; linewidth = 7))
    heatmap!(a, [1.0 2.0; 3.0 4.0]; label = "heat")
    axislegend(a)
    @test any(c -> c.op === :set_line_width && c.fargs == [7.0], drawn(f))
    @test count(c -> occursin("fill_text", String(c.op)), drawn(f)) >= 2
end

@testset "live pages load the fonts and redraw the first frame" begin
    glue = WasmMakie.live_js_glue()
    @test startswith(glue, js_glue())
    @test count("data:font/woff2", glue) == 2 # regular and bold
    @test sizeof(glue) - sizeof(js_glue()) < 60_000
    dir = mktempdir()
    write(joinpath(dir, "glue.js"), glue)
    out = read(`node $(joinpath(@__DIR__, "late_fonts_check.js")) $(joinpath(dir, "glue.js"))`, String)
    @test occursin("LATE FONTS OK", out)
end

@testset "triangulation and Voronoi cells, by brute force" begin
    function mixed(n, s) # repeatable numbers
        out = Float64[]
        for _ in 1:n
            s = (s * 16807) % 2147483647
            push!(out, s / 2147483647)
        end
        return out
    end
    turn(a, b, c) = (b[1] - a[1]) * (c[2] - a[2]) - (c[1] - a[1]) * (b[2] - a[2])
    area(c) = sum(c[i][1] * c[i % end + 1][2] - c[i % end + 1][1] * c[i][2] for i in eachindex(c)) / 2
    for (n, seed) in ((3, 7), (4, 3), (10, 1), (60, 5), (400, 9))
        q = mixed(2n, seed)
        x, y = q[1:2:end], q[2:2:end]
        pts = collect(zip(x, y))
        t = triangulate(x, y)
        tris = [t.tri[k:(k + 2)] for k in 1:3:length(t.tri)]
        @test length(tris) == 2n - 2 - length(t.hull)
        @test all(k -> turn(pts[k[1]], pts[k[2]], pts[k[3]]) > 0, tris)
        @test sum(k -> turn(pts[k[1]], pts[k[2]], pts[k[3]]) / 2, tris) ≈ area(pts[t.hull])
        @test all(e -> t.half[e] == 0 || t.half[t.half[e]] == e, eachindex(t.half))
        n < 100 && @test all(tris) do k # no point inside the circle of a triangle
            c = WasmMakie._circumcenter(pts[k[1]]..., pts[k[2]]..., pts[k[3]]...)
            r = hypot(x[k[1]] - c[1], y[k[1]] - c[2])
            all(p -> hypot(p[1] - c[1], p[2] - c[2]) >= r * (1 - 1.0e-9), pts)
        end
        cells = [WasmMakie._cut_to_box(c, (-0.1, 1.1, -0.1, 1.1)) for c in WasmMakie._voronoi_cells(t, 100.0)]
        @test sum(abs ∘ area, cells) ≈ 1.44 atol = 1.0e-6
        @test all(1:n) do i # the middle of a cell is closest to its own point
            c = WasmMakie._centroid(cells[i])
            argmin([hypot(c[1] - p[1], c[2] - p[2]) for p in pts]) == i
        end
        z = sin.(4x) .* cos.(3y)
        @test all(r -> r[1] == r[end], WasmMakie._region_rings(t, z, 0.2))
        whole = WasmMakie._region_rings(t, z, -9.0)
        @test length(whole) == 1 && length(whole[1]) == length(t.hull) + 1
    end
    grid = [(i, j) for i in 1.0:6 for j in 1.0:5] # every square has a tie
    @test length(triangulate(grid).tri) == 3 * 2 * 5 * 4
end

module MoreCases # units and strings from other packages
    using WasmMakie, Dates, Unitful
    import LaTeXStrings
    import WasmMakie.SpecApi as S
end

@testset "units on the axes" begin
    U = MoreCases.Unitful
    m, km, s = U.m, U.km, U.s
    words(f) = [c.sargs[1] for c in (r = RecordingCtx(); render!(f, r); r.commands) if !isempty(c.sargs)]
    # Data in different units shares one axis: 1 km sits at 1000 m.
    f = Figure()
    ax = Axis(f[1, 1])
    scatter!(ax, [1.0, 2.0] .* m, [1.0, 2.0])
    scatter!(ax, [1.0] .* km, [1.0])
    a, b = ax.scatters
    @test b.x[1] ≈ 1000 * a.x[1]
    # A unit next to plain numbers or next to another kind of unit is an error.
    @test_throws Exception scatter!(ax, [1.0] .* s, [1.0])
    # The unit is written once on the axis, or left out on request.
    f = Figure()
    scatter(f[1, 1], 1:4, [0.01, 0.02, 0.03, 0.04] .* km)
    @test any(w -> occursin("m", w), words(f))
    f = Figure()
    ax = Axis(f[1, 1]; dim2_conversion = WasmMakie.UnitfulConversion(m; units_in_label = false))
    scatter!(ax, 1:4, [0.01, 0.02, 0.03, 0.04] .* km)
    @test "10" in words(f) && !any(w -> occursin("m", w), words(f))
    # Periods from Dates work the same way.
    f = Figure()
    Day = MoreCases.Day
    lines(f[1, 1], Day(1):Day(1):Day(10), 1:10)
    @test !isempty(words(f))
    # Limits take units too.
    ax = Axis(Figure()[1, 1])
    lines!(ax, [1.0, 2.0] .* m, [1.0, 2.0])
    xlims!(ax, 0km, 1km)
    @test WasmMakie.resolve_axis(ax).xmax ≈ 1000 * ax.lines[1].x[1]
end

@testset "LaTeXStrings and the LaTeX theme" begin
    f = Figure()
    ax = Axis(f[1, 1]; title = MoreCases.LaTeXStrings.L"x^2")
    @test ax.title == Axis(Figure()[1, 1]; title = L"x^2").title
    faces(f) = (r = RecordingCtx(); render!(f, r); WasmMakie._serif_faces(r.commands))
    plain = Figure()
    lines(plain[1, 1], 1:3, 1:3; axis = (title = "Title",))
    tex = with_theme(theme_latexfonts()) do
        f = Figure()
        lines(f[1, 1], 1:3, 1:3; axis = (title = "Title",))
        f
    end
    @test faces(plain) == (false, false, false, false)
    @test faces(tex) == (true, true, false, false)
    # Only figures that use the font bring it along, and only the faces they need.
    @test !occursin("WasmMakie Modern\",\"weight", html_snippet(plain))
    page = html_snippet(tex)
    @test count("\"family\":\"WasmMakie Modern\"", page) == 2
    @test count("\"family\":\"WasmMakie Heros\"", page) == 4
    more = html_snippet(tex; fonts = :extra)
    @test count("\"family\":\"WasmMakie Modern\"", more) == 2 && !occursin("\"family\":\"WasmMakie Heros\"", more)
    @test !occursin("\"family\":", html_snippet(tex; fonts = false))
    @test_throws ErrorException html_snippet(tex; fonts = :other)
    @test count("data:font/woff2", WasmMakie.live_js_glue(; serif = true)) == 5
    # Text is measured with the font it is drawn in.
    serif, sans = WasmMakie.FontSpec(3, 400, 0), WasmMakie.FontSpec(0, 400, 0)
    @test WasmMakie._text_box("ab\ncd", 10.0, sans)[2] ≈ 23.3
    @test WasmMakie._text_box("ab\ncd", 10.0, serif)[2] ≈ 22.0
    @test WasmMakie._string_advance_width("a", 10.0, serif) < WasmMakie._string_advance_width("a", 10.0, sans)
end

@testset "datashader and Resampler" begin
    pts = [Point2f(x, y) for (x, y) in ((0, 0), (0, 0), (0, 0), (1, 1), (0.5, 0.5))]
    cloud = WasmMakie.PointCloud
    f = Figure(size = (300, 300))
    ax = Axis(f[1, 1])
    p = datashader!(ax, pts; async = false)
    c = p.shade[1]
    @test c isa cloud
    n = WasmMakie._aggregate(c, 0.0, 1.0, 0.0, 1.0, Int64(3), Int64(3))
    @test sum(n) == 5 && sort(filter(>(0), n)) == [1, 1, 3]
    # Points outside the view are not counted.
    @test sum(WasmMakie._aggregate(c, 0.4, 0.6, 0.4, 0.6, Int64(3), Int64(3))) == 1
    # Equalizing keeps the order and fills 0 to 1.
    e = equalize_histogram([0.0 1.0; 5.0 100.0])
    @test issorted(vec([0.0 1.0; 5.0 100.0])[sortperm(vec(e))])
    @test_throws ErrorException Colorbar(f[1, 2], p)
    # Each named group gets an entry in the legend.
    f = Figure()
    ax = Axis(f[1, 1])
    datashader!(ax, ["a", "b", "a"], pts[1:3]; async = false)
    r = RecordingCtx()
    axislegend(ax)
    render!(f, r)
    @test ["a", "b"] ⊆ [c.sargs[1] for c in r.commands if !isempty(c.sargs)]
    # A large picture is made smaller, a small one is left alone.
    ax = Axis(Figure()[1, 1])
    big = heatmap!(ax, Resampler([Float64(i + j) for i in 1:900, j in 1:700]; max_resolution = 100))
    small = heatmap!(ax, Resampler([1.0 2.0; 3.0 4.0]))
    @test length(big.values) <= 100 * 100 && length(small.values) == 4
end

@testset "figures described as values" begin
    S = MoreCases.S
    a = S.Axis(plots = [S.Lines(1:3, 1:3), S.Scatter(1:3, 1:3; color = :red)], title = "A")
    b = S.Axis(plots = [S.Lines(1:9, 1:9)])
    f = plot(S.GridLayout([a b]; xaxislinks = [a, b])).figure
    ax = contents(f[1, 1])[1]
    @test ax.title == "A" && length(ax.lines) == length(ax.scatters) == 1
    @test ax.link_x_group == contents(f[1, 2])[1].link_x_group != 0
    ax = Axis(Figure()[1, 1])
    plotlist!(ax, [S.Lines(1:3, 1:3), S.BarPlot(1:3, 1:3)])
    @test length(ax.lines) == length(ax.bars) == 1
end

@testset "plots change after they are made" begin
    f = Figure()
    ax = Axis(f[1, 1])
    drawn() = (r = RecordingCtx(); render!(f, r); r.commands)
    l = lines!(ax, 1:3, 1:3)
    l.color = :red
    l.linewidth = 7
    @test any(c -> c.op === :set_line_width && c.fargs == [7.0], drawn())
    @test any(c -> c.op === :set_stroke_rgba && c.fargs == [255.0, 0.0, 0.0, 1.0], drawn())
    l[2] = [3, 2, 9]
    @test l[2] == [3, 2, 9] && WasmMakie.resolve_axis(ax).ymax > 9
    l[1] = [Point2f(0, 0), Point2f(5, 5)]
    @test length(l.x) == 2
    s = scatter!(ax, 1:3, 1:3; color = 1:3)
    update!(s; color = (:blue, 0.5), markersize = [5, 10, 15], marker = :rect)
    @test s.markersizes == [5, 10, 15]
    s.color = [1.0, 5.0, 9.0]
    s.colormap = [:black, :white]
    s.colorrange = (1, 9)
    greys = [c.fargs[1:3] for c in drawn() if c.op === :set_fill_rgba]
    @test [0.0, 0.0, 0.0] in greys && [255.0, 255.0, 255.0] in greys
    t = text!(ax, 1, 1; text = "old")
    t.text = "new"
    words = [c.sargs[1] for c in drawn() if !isempty(c.sargs)]
    @test "new" in words && !("old" in words)
    @test_throws Exception (l.no_such_thing = 1)
end

@testset "3D scenes: zoom and turn the camera" begin
    f = Figure()
    ax = LScene(f[1, 1]; show_axis = false)
    lines!(ax, [0.0, 1.0], [0.0, 0.0], [0.0, 1.0])
    ends() = (r = RecordingCtx(); render!(f, r); [c.fargs for c in r.commands if c.op in (:move_to, :line_to) && length(c.fargs) == 2])
    span(p) = maximum(q -> q[2], p) - minimum(q -> q[2], p)
    before, start = span(ends()), ends()
    zoom!(ax, 0.5)
    @test span(ends()) > 1.5 * before
    center!(ax)
    @test span(ends()) ≈ before
    rotate_cam!(ax, 0.0, 0.5, 0.0)
    @test ends() != start
end

function _after_host_kernel()::Nothing
    fig = Figure(size = (200, 150))
    lines!(Axis(fig[1, 1]), [1.0, 2.0], [1.0, 2.0])
    render!(fig, WasmCtx())
    return nothing
end

@testset "a compiled figure does not carry what the host drew" begin
    v = 0.12345678912345
    host = Figure()
    heatmap!(Axis(host[1, 1]), fill(v, 300, 300))
    render!(host, RecordingCtx())
    @test current_figure() === host
    bytes = WasmMakie.compile_figure(_after_host_kernel, (); optimize = false)
    @test findfirst(collect(reinterpret(UInt8, fill(v, 8))), bytes) === nothing
    @test length(bytes) < 3_000_000
    @test current_figure() === host
end

@testset "markers without a size or a direction are left out" begin
    f = Figure()
    scatter!(Axis(f[1, 1]), 1:4, 1:4; marker = :utriangle, rotation = [0.3, NaN, 0.2, 0], markersize = [20, 20, NaN, 0])
    r = RecordingCtx()
    render!(f, r)
    @test all(c -> all(isfinite, c.fargs), r.commands)
end

@testset "settings for each part of a plot" begin
    red, green, blue = (1.0, 0.0, 0.0, 1.0), (0.0, 128 / 255, 0.0, 1.0), (0.0, 0.0, 1.0, 1.0)
    ax = Axis(Figure()[1, 1])
    p = scatter!(ax, 1:3, 1:3; strokewidth = [2, 5, 9], strokecolor = [:red, :green, :blue])
    @test getfield(p, :style).outlines == [red, green, blue]
    @test getfield(p, :style).outline_widths == [2, 5, 9]
    # the outline of a shape fades with `alpha`, that of a marker does not
    @test barplot!(ax, 1:2, 1:2; alpha = 0.5, strokecolor = :red).strokecolor == (1.0, 0.0, 0.0, 0.5)
    @test scatter!(ax, 1:2, 1:2; alpha = 0.5, strokecolor = :red).strokecolor == red
    # numbers as outline colors have a range and a colormap of their own
    b = barplot!(ax, 1:2, 1:2; color = [1, 2], colorrange = (0, 9), strokecolor = [5, 6])
    o = getfield(b, :style).outlines
    @test o == getfield(barplot!(ax, 1:2, 1:2; strokecolor = [0, 1]), :style).outlines
    @test o[1] != o[2]
    q = band!(ax, 1:3, 1:3, 2:4; strokewidth = 2, strokecolor = [:red, :green, :blue])
    @test getfield(q, :style).outlines == [red, green, blue]
    t = bracket!(ax, [1, 2], [1, 1], [2, 3], [1, 1]; text = ["a", "b"], textcolor = [:red, :blue], offset = [0, 10])
    @test t.textcolors == [red, blue]
    @test t.offsets == [0, 10]
end

@testset "limits given to a density or a contour plot" begin
    ax = Axis(Figure()[1, 1])
    # nothing is drawn outside `boundary`, and what lies beyond it is dropped
    d = density!(ax, [1.0, 1.0, 2.0, 3.0, 9.0]; boundary = (1, 4))
    @test extrema(d.x) == (1, 4)
    @test all(isfinite, d.y)
    m = [1.0 + i * j for i in 1:5, j in 1:5]
    a = contourf!(ax, 1:5, 1:5, m; levels = 4)
    b = contourf!(ax, 1:5, 1:5, m; levels = 4, colorrange = (5, 15))
    @test a.bands.edges == b.bands.edges == range(2, 26, 5)
    @test a.bands.colors != b.bands.colors
    # the levels have equal steps on the color scale (Makie `calculate_contourf`)
    @test contourf!(ax, 1:5, 1:5, m; levels = 4, colorscale = log10).bands.edges ≈ range(log10(2), log10(26), 5)
end

@testset "a polygon with one color for every corner" begin
    faces = Int64[]
    x, y = [0.0, 4.0, 4.0, 2.0, 0.0], [0.0, 0.0, 4.0, 1.0, 4.0] # one corner points inward
    for order in (1:5, 5:-1:1)
        empty!(faces)
        px, py = x[order], y[order]
        WasmMakie._cut_ears!(faces, px, py, Int64(1), Int64(5))
        @test length(faces) == 9
        area = 0.0
        for k in 1:3:9
            a, b, c = faces[k], faces[k + 1], faces[k + 2]
            s = ((px[b] - px[a]) * (py[c] - py[a]) - (py[b] - py[a]) * (px[c] - px[a])) / 2
            @test s > 0
            area += s
        end
        @test area ≈ 10
    end
end

@testset "what follows a dashed line is not dashed" begin
    for call in (
            ax -> scatterlines!(ax, 1:3, 1:3; color = 1:3, linestyle = :dash, strokewidth = 3),
            ax -> scatterlines!(ax, 1:3, 1:3; linestyle = :dash, strokewidth = 3),
            ax -> stem!(ax, 1:3, 1:3; color = 1:3, stemlinestyle = :dot, strokewidth = 3),
        )
        f = Figure()
        call(Axis(f[1, 1]))
        r = RecordingCtx()
        render!(f, r)
        dashed = false
        was_dashed = false
        for c in r.commands
            if c.op === :set_line_dash_buf
                dashed = was_dashed = true
            elseif c.op === :set_line_dash4
                dashed = c.iargs[1] > 0
            elseif c.op === :arc
                @test !dashed
            end
        end
        @test was_dashed
    end
end

@testset "outlines of letters used as markers" begin
    function strokes(w)
        f = Figure()
        scatter!(Axis(f[1, 1]), 1:3, 1:3; marker = 'a', markersize = 30, strokewidth = w, rotation = [0, 1, 2])
        r = RecordingCtx()
        render!(f, r)
        return count(c -> c.op === :stroke_text_str, r.commands)
    end
    @test strokes(0) == 0
    @test strokes(2) == 3
end

@testset "contour plots blend a colormap where two steps meet" begin
    # Makie: sample_color(to_colormap(cgrad([:red, :blue], 2; categorical = true)), t, (0, 1))
    steps = WasmMakie.to_colormap_spec(cgrad([:red, :blue], 2; categorical = true))
    spec = WasmMakie._blended_steps(steps)
    for (t, c) in (0.4 => (1.0, 0.0, 0.0, 1.0), 0.5 => (0.5, 0.0, 0.5, 1.0), 1.0 => (0.0, 0.0, 1.0, 1.0))
        @test all(isapprox.(sample_colormap(spec, t), c; atol = 1.0e-9))
    end
    @test sample_colormap(steps, 0.5) == (0.0, 0.0, 1.0, 1.0) # other plots take the nearest step
end

@testset "a stretched marker keeps an even outline" begin
    f = Figure()
    scatter!(Axis(f[1, 1]), 1:2, 1:2; marker = :utriangle, markersize = (60, 20), strokewidth = 5)
    r = RecordingCtx()
    render!(f, r)
    @test !any(c -> c.op === :scale_xy && abs(c.fargs[1]) != abs(c.fargs[2]), r.commands) # a stretched canvas would stretch the outline too
end

@testset "3D plots are clipped to their axis, with the ticks behind them" begin
    f = Figure()
    scatter!(Axis3(f[1, 1]; xtickwidth = 7, ytickwidth = 7, ztickwidth = 7), 1:3, 1:3, 1:3; markersize = 4, markerspace = :data)
    r = RecordingCtx()
    render!(f, r)
    clip = findfirst(c -> c.op === :clip_nonzero, r.commands)
    marker = findfirst(c -> c.op === :arc, r.commands)
    ticks = findlast(c -> c.op === :set_line_width && c.fargs[1] == 7.0, r.commands)
    @test ticks < clip < marker
end

@testset "boxes around plots" begin
    # Makie: boundingbox(p) for the same calls
    f = Figure()
    ax = Axis(f[1, 1])
    p = lines!(ax, 1:3, [2, 5, 1])
    @test boundingbox(p) == Rect3f(1, 1, 0, 2, 4, 0)
    translate!(p, 1, 2, 0)
    scale!(p, 2, 1, 1)
    @test boundingbox(p) == Rect3f(3, 3, 0, 4, 4, 0)
    @test boundingbox(ax) == boundingbox(p)
    b = boundingbox(hspan!(ax, 1, 2))
    @test isnan(b.origin[1]) && b.origin[2] == 1.0 && b.widths[2] == 1.0
    ax3 = Axis3(f[1, 2])
    q = scatter!(ax3, 1:3, 1:3, 4:6)
    @test boundingbox(q) == boundingbox(ax3) == Rect3f(1, 1, 4, 2, 2, 2)
end

@testset "adding lights" begin
    ax = LScene(Figure()[1, 1])
    set_lights!(ax, [AmbientLight(:gray)])
    push_light!(ax, DirectionalLight(:red, (1, 0, 0)))
    @test getfield(ax, :lights).color == (1.0, 0.0, 0.0)
    push_light!(ax, DirectionalLight(:blue, (1, 0, 0)))
    @test getfield(ax, :lights).color == (1.0, 0.0, 0.0) # CairoMakie draws the first one
    @test_throws ErrorException push_light!(ax, AmbientLight(:red))
end
