# The canvas ops table — the SINGLE SOURCE OF TRUTH for the Canvas2D surface.
#
# Every op declares: Julia stub signature, wasm signature (derived from the
# Julia types), and the JS implementation body. Three artifacts generate from
# this one table and may never be hand-maintained anywhere else:
#   1. the `canvas_*` Julia stub functions (native WasmTarget v0.6 `ccall`
#      imports into host module `"canvas2d"`)
#   2. `import_specs()` — metadata hosts use to register wasm imports
#   3. `js_glue()` — the canonical JS import-object factory
#
# Conventions:
#   - Fire-and-forget ops return Int64 (JS returns 0n); value ops return Float64.
#   - Int64 params cross to JS as BigInt; JS bodies convert with Number() and
#     compare against 0n for flags.
#   - String-crossing ops take `WasmTarget.WasmExternRef` (produced via
#     `WasmTarget.to_js_string(::String)` using standard `{ builtins: ["js-string"] }`).
#   - Buffered codepoint/image ops remain supported alongside string ops for
#     command-stream backwards compatibility.
#   - Gradients use a handle model: integer ids into glue-side state.

"""Flag indicating WasmMakie uses native WasmTarget v0.6 `ccall` `"canvas2d"` imports."""
const WASMTARGET_V2 = true

struct CanvasOp
    name::Symbol
    args::Vector{Pair{Symbol, DataType}}
    ret::DataType
    js::String
end

const F = Float64
const I = Int64
const E = WasmTarget.WasmExternRef

const CANVAS_OPS = CanvasOp[
    # ── frame ────────────────────────────────────────────────────────────
    # First call of every `render!`: lets a presenter match its buffer to the
    # device pixels the canvas covers right now.
    CanvasOp(
        :begin_frame,
        [],
        I,
        "() => { if (target && target.wasmmakieBegin) target.wasmmakieBegin(); return 0n; }",
    ),
    # Device pixels per figure unit, so rasterized content matches the screen.
    CanvasOp(
        :pixel_scale,
        [],
        F,
        "() => { const m = ctx.getTransform(); const s = Math.hypot(m.a, m.b); return s > 0 ? s : 1; }",
    ),
    # ── paths ────────────────────────────────────────────────────────────
    CanvasOp(:begin_path, [], I, "() => { ctx.beginPath(); return 0n; }"),
    CanvasOp(:close_path, [], I, "() => { ctx.closePath(); return 0n; }"),
    CanvasOp(:move_to, [:x => F, :y => F], I, "(x, y) => { ctx.moveTo(x, y); return 0n; }"),
    CanvasOp(:line_to, [:x => F, :y => F], I, "(x, y) => { ctx.lineTo(x, y); return 0n; }"),
    CanvasOp(
        :bezier_curve_to,
        [:c1x => F, :c1y => F, :c2x => F, :c2y => F, :x => F, :y => F],
        I,
        "(c1x, c1y, c2x, c2y, x, y) => { ctx.bezierCurveTo(c1x, c1y, c2x, c2y, x, y); return 0n; }",
    ),
    CanvasOp(
        :quadratic_curve_to,
        [:cx => F, :cy => F, :x => F, :y => F],
        I,
        "(cx, cy, x, y) => { ctx.quadraticCurveTo(cx, cy, x, y); return 0n; }",
    ),
    CanvasOp(
        :arc,
        [:x => F, :y => F, :r => F, :sa => F, :ea => F, :ccw => I],
        I,
        "(x, y, r, sa, ea, ccw) => { ctx.arc(x, y, r, sa, ea, ccw !== 0n); return 0n; }",
    ),
    CanvasOp(
        :ellipse,
        [:x => F, :y => F, :rx => F, :ry => F, :rot => F, :sa => F, :ea => F, :ccw => I],
        I,
        "(x, y, rx, ry, rot, sa, ea, ccw) => { ctx.ellipse(x, y, rx, ry, rot, sa, ea, ccw !== 0n); return 0n; }",
    ),
    CanvasOp(
        :rect,
        [:x => F, :y => F, :w => F, :h => F],
        I,
        "(x, y, w, h) => { ctx.rect(x, y, w, h); return 0n; }",
    ),
    # ── drawing ──────────────────────────────────────────────────────────
    CanvasOp(:fill_nonzero, [], I, "() => { ctx.fill('nonzero'); return 0n; }"),
    CanvasOp(:fill_evenodd, [], I, "() => { ctx.fill('evenodd'); return 0n; }"),
    CanvasOp(:stroke, [], I, "() => { ctx.stroke(); return 0n; }"),
    CanvasOp(
        :fill_rect,
        [:x => F, :y => F, :w => F, :h => F],
        I,
        "(x, y, w, h) => { ctx.fillRect(x, y, w, h); return 0n; }",
    ),
    CanvasOp(
        :stroke_rect,
        [:x => F, :y => F, :w => F, :h => F],
        I,
        "(x, y, w, h) => { ctx.strokeRect(x, y, w, h); return 0n; }",
    ),
    CanvasOp(
        :clear_rect,
        [:x => F, :y => F, :w => F, :h => F],
        I,
        "(x, y, w, h) => { ctx.clearRect(x, y, w, h); return 0n; }",
    ),
    CanvasOp(:clip_nonzero, [], I, "() => { ctx.clip('nonzero'); return 0n; }"),
    CanvasOp(:clip_evenodd, [], I, "() => { ctx.clip('evenodd'); return 0n; }"),
    # ── style ────────────────────────────────────────────────────────────
    CanvasOp(
        :set_fill_rgba,
        [:r => F, :g => F, :b => F, :a => F],
        I,
        "(r, g, b, a) => { ctx.fillStyle = 'rgba(' + r + ',' + g + ',' + b + ',' + a + ')'; return 0n; }",
    ),
    CanvasOp(
        :set_stroke_rgba,
        [:r => F, :g => F, :b => F, :a => F],
        I,
        "(r, g, b, a) => { ctx.strokeStyle = 'rgba(' + r + ',' + g + ',' + b + ',' + a + ')'; return 0n; }",
    ),
    CanvasOp(:set_fill_style_str, [:s => E], I, "(s) => { ctx.fillStyle = s; return 0n; }"),
    CanvasOp(
        :set_stroke_style_str,
        [:s => E],
        I,
        "(s) => { ctx.strokeStyle = s; return 0n; }",
    ),
    CanvasOp(:set_line_width, [:w => F], I, "(w) => { ctx.lineWidth = w; return 0n; }"),
    CanvasOp(
        :set_line_cap,
        [:k => I],
        I,
        "(k) => { ctx.lineCap = ['butt', 'round', 'square'][Number(k)]; return 0n; }",
    ),
    CanvasOp(
        :set_line_join,
        [:k => I],
        I,
        "(k) => { ctx.lineJoin = ['miter', 'round', 'bevel'][Number(k)]; return 0n; }",
    ),
    CanvasOp(:set_miter_limit, [:m => F], I, "(m) => { ctx.miterLimit = m; return 0n; }"),
    CanvasOp(:set_global_alpha, [:a => F], I, "(a) => { ctx.globalAlpha = a; return 0n; }"),
    CanvasOp(
        :set_line_dash4,
        [:d1 => F, :d2 => F, :d3 => F, :d4 => F, :n => I],
        I,
        "(d1, d2, d3, d4, n) => { ctx.setLineDash([d1, d2, d3, d4].slice(0, Number(n))); return 0n; }",
    ),
    CanvasOp(
        :set_line_dash_offset,
        [:o => F],
        I,
        "(o) => { ctx.lineDashOffset = o; return 0n; }",
    ),
    CanvasOp(
        :set_line_dash_str,
        [:s => E],
        I,
        "(s) => { ctx.setLineDash(s ? String(s).split(',').map(Number) : []); return 0n; }",
    ),
    # buffered dash protocol for patterns longer than 4 (e.g. Makie :dashdotdot → 6)
    CanvasOp(:dash_buf_clear, [], I, "() => { S.dash = []; return 0n; }"),
    CanvasOp(:dash_buf_push, [:d => F], I, "(d) => { S.dash.push(d); return 0n; }"),
    CanvasOp(:set_line_dash_buf, [], I, "() => { ctx.setLineDash(S.dash); return 0n; }"),
    # ── transforms ───────────────────────────────────────────────────────
    CanvasOp(:save, [], I, "() => { ctx.save(); return 0n; }"),
    CanvasOp(:restore, [], I, "() => { ctx.restore(); return 0n; }"),
    CanvasOp(
        :translate,
        [:x => F, :y => F],
        I,
        "(x, y) => { ctx.translate(x, y); return 0n; }",
    ),
    CanvasOp(:scale_xy, [:x => F, :y => F], I, "(x, y) => { ctx.scale(x, y); return 0n; }"),
    CanvasOp(:rotate, [:a => F], I, "(a) => { ctx.rotate(a); return 0n; }"),
    CanvasOp(
        :transform,
        [:a => F, :b => F, :c => F, :d => F, :e => F, :f => F],
        I,
        "(a, b, c, d, e, f) => { ctx.transform(a, b, c, d, e, f); return 0n; }",
    ),
    CanvasOp(
        :set_transform,
        [:a => F, :b => F, :c => F, :d => F, :e => F, :f => F],
        I,
        "(a, b, c, d, e, f) => { ctx.setTransform(a, b, c, d, e, f); return 0n; }",
    ),
    CanvasOp(:reset_transform, [], I, "() => { ctx.resetTransform(); return 0n; }"),
    # ── gradients (handle model) ─────────────────────────────────────────
    CanvasOp(
        :gradient_linear_new,
        [:x0 => F, :y0 => F, :x1 => F, :y1 => F],
        I,
        "(x0, y0, x1, y1) => { S.grads.push(ctx.createLinearGradient(x0, y0, x1, y1)); return BigInt(S.grads.length - 1); }",
    ),
    CanvasOp(
        :gradient_add_stop,
        [:id => I, :off => F, :r => F, :g => F, :b => F, :a => F],
        I,
        "(id, off, r, g, b, a) => { S.grads[Number(id)].addColorStop(off, 'rgba(' + r + ',' + g + ',' + b + ',' + a + ')'); return 0n; }",
    ),
    CanvasOp(
        :set_fill_gradient,
        [:id => I],
        I,
        "(id) => { ctx.fillStyle = S.grads[Number(id)]; return 0n; }",
    ),
    CanvasOp(
        :set_stroke_gradient,
        [:id => I],
        I,
        "(id) => { ctx.strokeStyle = S.grads[Number(id)]; return 0n; }",
    ),
    CanvasOp(:gradient_clear_all, [], I, "() => { S.grads.length = 0; return 0n; }"),
    # ── text (WasmExternRef JS strings + legacy buffered codepoints) ──────
    CanvasOp(
        :set_font,
        [:fam => I, :size => F, :weight => I, :italic => I],
        I,
        "(fam, size, weight, italic) => { S.font = { fam: Number(fam), size: size, weight: Number(weight), italic: Number(italic) }; setFont(); return 0n; }",
    ),
    CanvasOp(:set_font_str, [:s => E], I, "(s) => { ctx.font = s; return 0n; }"),
    CanvasOp(
        :set_text_align,
        [:k => I],
        I,
        "(k) => { ctx.textAlign = ['left', 'center', 'right'][Number(k)]; return 0n; }",
    ),
    CanvasOp(
        :set_text_baseline,
        [:k => I],
        I,
        "(k) => { ctx.textBaseline = ['alphabetic', 'top', 'middle', 'bottom'][Number(k)]; return 0n; }",
    ),
    CanvasOp(
        :fill_text_str,
        [:s => E, :x => F, :y => F],
        I,
        "(s, x, y) => { ctx.fillText(s, x, y); return 0n; }",
    ),
    CanvasOp(
        :stroke_text_str,
        [:s => E, :x => F, :y => F],
        I,
        "(s, x, y) => { ctx.strokeText(s, x, y); return 0n; }",
    ),
    CanvasOp(:measure_text_str_width, [:s => E], F, "(s) => ctx.measureText(s).width"),
    CanvasOp(:text_buf_clear, [], I, "() => { S.buf = ''; return 0n; }"),
    CanvasOp(
        :text_buf_push,
        [:cp => I],
        I,
        "(cp) => { S.buf += String.fromCodePoint(Number(cp)); return 0n; }",
    ),
    CanvasOp(
        :fill_text_buf,
        [:x => F, :y => F],
        I,
        "(x, y) => { ctx.fillText(S.buf, x, y); return 0n; }",
    ),
    CanvasOp(
        :fill_text_char,
        [:cp => I, :x => F, :y => F],
        I,
        "(cp, x, y) => { ctx.fillText(String.fromCodePoint(Number(cp)), x, y); return 0n; }",
    ),
    CanvasOp(:measure_text_buf_width, [], F, "() => ctx.measureText(S.buf).width"),
    CanvasOp(
        :measure_text_buf_ascent,
        [],
        F,
        "() => { const m = ctx.measureText(S.buf); return m.actualBoundingBoxAscent ?? 0; }",
    ),
    CanvasOp(
        :measure_text_buf_descent,
        [],
        F,
        "() => { const m = ctx.measureText(S.buf); return m.actualBoundingBoxDescent ?? 0; }",
    ),
    CanvasOp(
        :measure_text_buf_left,
        [],
        F,
        "() => { const m = ctx.measureText(S.buf); return m.actualBoundingBoxLeft ?? 0; }",
    ),
    CanvasOp(
        :measure_text_buf_right,
        [],
        F,
        "() => { const m = ctx.measureText(S.buf); return m.actualBoundingBoxRight ?? 0; }",
    ),
    CanvasOp(
        :measure_text_buf_font_ascent,
        [],
        F,
        "() => { const m = ctx.measureText(S.buf); return m.fontBoundingBoxAscent ?? m.actualBoundingBoxAscent ?? 0; }",
    ),
    CanvasOp(
        :measure_text_buf_font_descent,
        [],
        F,
        "() => { const m = ctx.measureText(S.buf); return m.fontBoundingBoxDescent ?? m.actualBoundingBoxDescent ?? 0; }",
    ),
    # ── images (buffered RGBA protocol) ──────────────────────────────────
    CanvasOp(
        :img_buf_new,
        [:w => I, :h => I],
        I,
        "(w, h) => { S.imgW = Number(w); S.imgH = Number(h); S.img = new Uint8ClampedArray(S.imgW * S.imgH * 4); S.img32 = new Uint32Array(S.img.buffer); S.imgI = 0; return 0n; }",
    ),
    CanvasOp(
        :img_buf_push_rgba,
        [:r => I, :g => I, :b => I, :a => I],
        I,
        "(r, g, b, a) => { S.img[S.imgI++] = Number(r); S.img[S.imgI++] = Number(g); S.img[S.imgI++] = Number(b); S.img[S.imgI++] = Number(a); return 0n; }",
    ),
    # One pixel as a single number, r + 2^8 g + 2^16 b + 2^24 a: much cheaper to
    # pass than four Int64 (BigInt) arguments.
    CanvasOp(
        :img_buf_push,
        [:rgba => F],
        I,
        "(v) => { S.img32[S.imgI >> 2] = v; S.imgI += 4; return 0n; }",
    ),
    CanvasOp(
        :put_image_buf,
        [:x => F, :y => F],
        I,
        "(x, y) => { ctx.putImageData(new ImageData(S.img, S.imgW, S.imgH), x, y); return 0n; }",
    ),
    # Smoothing-off blits resample with Cairo's FILTER_NEAREST rule (dest
    # pixel center -> floor(src)) BEFORE drawImage: engines round
    # nearest-neighbor differently at fractional scales (Chromium
    # row-misaligns vs the CairoMakie reference renders). The pre-scaled
    # buffer is at device resolution (transform-aware), so the residual
    # drawImage scale is ~1:1 in every engine.
    CanvasOp(
        :draw_image_buf,
        [:x => F, :y => F, :w => F, :h => F],
        I,
        "(x, y, w, h) => { let img = S.img, iw = S.imgW, ih = S.imgH; if (!ctx.imageSmoothingEnabled) { const m = ctx.getTransform(); const dw = Math.max(1, Math.round(Math.abs(w) * Math.hypot(m.a, m.b))), dh = Math.max(1, Math.round(Math.abs(h) * Math.hypot(m.c, m.d))); if (dw !== iw || dh !== ih) { const out = new Uint8ClampedArray(dw * dh * 4); for (let j = 0; j < dh; j++) { const sj = Math.min(ih - 1, Math.floor((j + 0.5) * ih / dh)); for (let i = 0; i < dw; i++) { const si = Math.min(iw - 1, Math.floor((i + 0.5) * iw / dw)); const o = (j * dw + i) * 4, s = (sj * iw + si) * 4; out[o] = img[s]; out[o+1] = img[s+1]; out[o+2] = img[s+2]; out[o+3] = img[s+3]; } } img = out; iw = dw; ih = dh; } } if (!S.oc) { S.oc = typeof OffscreenCanvas === 'function' ? new OffscreenCanvas(iw, ih) : Object.assign(document.createElement('canvas'), { width: iw, height: ih }); S.octx = S.oc.getContext('2d'); S.ocW = iw; S.ocH = ih; } else if (S.ocW !== iw || S.ocH !== ih) { S.oc.width = iw; S.oc.height = ih; S.ocW = iw; S.ocH = ih; } S.octx.putImageData(new ImageData(img, iw, ih), 0, 0); ctx.drawImage(S.oc, x, y, w, h); return 0n; }",
    ),
    CanvasOp(
        :set_image_smoothing,
        [:on => I],
        I,
        "(on) => { ctx.imageSmoothingEnabled = on !== 0n; return 0n; }",
    ),
    # ── misc ─────────────────────────────────────────────────────────────
    CanvasOp(
        :set_global_composite,
        [:k => I],
        I,
        "(k) => { ctx.globalCompositeOperation = ['source-over', 'lighter', 'multiply', 'copy'][Number(k)]; return 0n; }",
    ),
    CanvasOp(:width, [], F, "() => ctx.canvas ? ctx.canvas.width : 0"),
    CanvasOp(:height, [], F, "() => ctx.canvas ? ctx.canvas.height : 0"),
    CanvasOp(
        :device_pixel_ratio,
        [],
        F,
        "() => (typeof devicePixelRatio !== 'undefined') ? devicePixelRatio : 1",
    ),
]

# ── artifact 1: the canvas_* ccall foreign import stubs ─────────────────
# Native WasmTarget v0.6 WasmGC host-module imports:
# - Via `WasmTarget.@wasm_overlay` (consulted by `WasmTarget.compile`), every op
#   lowers directly to `ccall((:op, "canvas2d"), ReturnType, (ArgTypes...), args...)`.
# - On the native Julia host (e.g. host-side reactive signal-dependency analysis
#   or native unit tests), each stub is a safe no-op returning `0` / `0.0`
#   instead of attempting `dlopen("canvas2d")`. Writing to `_WASM_HOST_SINK`
#   prevents Julia from concrete-evaluating calls away during compilation.
const _WASM_HOST_SINK = Ref{Int64}(0)

for op in CANVAS_OPS
    fname = Symbol(:canvas_, op.name)
    argnames = [first(p) for p in op.args]
    argexprs = [Expr(:(::), a, T) for (a, T) in op.args]
    argtypes_tuple = Expr(:tuple, [T for (_, T) in op.args]...)
    op_sym = QuoteNode(op.name)
    zero_val = op.ret === Float64 ? 0.0 : Int64(0)
    @eval @noinline function $fname($(argexprs...))::$(op.ret)
        _WASM_HOST_SINK[] = Int64(0)
        return $zero_val
    end
    @eval WasmTarget.@wasm_overlay @noinline function $fname(
        $(argexprs...),
    )::$(op.ret)
        return ccall(($op_sym, "canvas2d"), $(op.ret), $argtypes_tuple, $(argnames...))
    end
    @eval export $fname
end

_wasm_type(::Type{Float64}) = :F64
_wasm_type(::Type{Int64}) = :I64
_wasm_type(::Type{WasmTarget.WasmExternRef}) = :EXTERNREF

# ── artifact 2: import specs (host-facing metadata) ─────────────────────
"""
    import_specs() -> Vector{NamedTuple}

Metadata for every Canvas2D import, generated from the ops table. Hosts use
this to register wasm imports (module `"canvas2d"`) when compiling functions
that draw through WasmMakie. Fields per op: `name`, `mod`, `params`/`ret`
(wasm type symbols), `arg_types`/`return_type` (Julia types), `func` (the
stub function whose calls become the import).
"""
function import_specs()
    return [
        (
            name = String(op.name),
            mod = "canvas2d",
            params = Symbol[_wasm_type(T) for (_, T) in op.args],
            ret = _wasm_type(op.ret),
            arg_types = DataType[T for (_, T) in op.args],
            return_type = op.ret,
            func = getfield(@__MODULE__, Symbol(:canvas_, op.name)),
        )
        for op in CANVAS_OPS
    ]
end

const _OPS_JS_CACHE_LOCK = ReentrantLock()
const _JS_SPECS_CACHE = Ref{Union{Nothing, String}}(nothing)
const _JS_GLUE_CACHE = Ref{Union{Nothing, String}}(nothing)

# ── artifact 3: replay specs ────────────────────────────────────────────
"""
    js_specs() -> String

A JSON object mapping each op name to its wasm param kinds
(`{"move_to":["F64","F64"], "arc":[...,"I64"], "fill_text_str":["EXTERNREF","F64","F64"], ...}`),
generated from the ops table. `assets/replay.js` uses it to convert plain JSON
values back into wasm-shaped arguments (BigInt for I64) before calling the glue.
"""
function js_specs()
    cached = _JS_SPECS_CACHE[]
    cached !== nothing && return cached
    return lock(_OPS_JS_CACHE_LOCK) do
        cached2 = _JS_SPECS_CACHE[]
        cached2 !== nothing && return cached2
        entries = join(
            [
                "\"$(op.name)\":[$(join(["\"$(_wasm_type(T))\"" for (_, T) in op.args], ","))]"
                for op in CANVAS_OPS
            ],
            ",",
        )
        out = "{" * entries * "}"
        _JS_SPECS_CACHE[] = out
        return out
    end
end

# ── artifact 4: the JS glue ─────────────────────────────────────────────
"""
    js_glue() -> String

The canonical JS import-object factory, generated from the ops table. Defines
`canvas2d_imports(target)` where `target` is a `<canvas>` element or a 2d
context; returns the object to pass as the `canvas2d` wasm import module.
Also defines HiDPI scaling (`canvas2d_setup_hidpi`) and the standards-based
frame helpers `canvas2d_create_back_buffer`, `canvas2d_present_frame`,
`canvas2d_frame_presenter`, `canvas2d_fonts_ready`, and `canvas2d_load_fonts`.
"""
function js_glue()
    cached = _JS_GLUE_CACHE[]
    cached !== nothing && return cached
    return lock(_OPS_JS_CACHE_LOCK) do
        cached2 = _JS_GLUE_CACHE[]
        cached2 !== nothing && return cached2
        entries = join(["    $(op.name): $(op.js)" for op in CANVAS_OPS], ",\n")
        out = """
function canvas2d_imports(target) {
  const ctx = (target && target.getContext) ? target.getContext('2d') : target;
  const S = { grads: [], buf: '', dash: [], img: null, img32: null, imgW: 0, imgH: 0, imgI: 0, oc: null, octx: null, ocW: 0, ocH: 0,
              fonts: ['"WasmMakie Heros", "DejaVu Sans", sans-serif', '"DejaVu Sans", "WasmMakie Heros", sans-serif', 'ui-monospace, "DejaVu Sans Mono", Menlo, Consolas, monospace', '"WasmMakie Modern", "Computer Modern", "Latin Modern Roman", Georgia, serif'],
              font: { fam: 0, size: 10, weight: 400, italic: 0 } };
  const setFont = () => { ctx.font = (S.font.italic ? 'italic ' : '') + S.font.weight + ' ' + S.font.size + 'px ' + (S.fonts[S.font.fam] || S.fonts[0]); };
  const ops = {
$entries
  };
  // While the fonts are still on their way, keep the calls of the latest frame and
  // draw it once more with the right font.
  if ((typeof globalThis !== 'undefined') && globalThis.__wasmmakieFontsPending > 0) {
    let calls = [];
    for (const name of Object.keys(ops)) {
      const op = ops[name], first = name === 'begin_frame';
      ops[name] = (...args) => {
        if (calls) { if (first) calls = []; calls.push(op, args); }
        return op(...args);
      };
    }
    canvas2d_load_fonts([]).then(() => {
      const again = calls;
      calls = null;
      for (let i = 0; i < again.length; i += 2) again[i](...again[i + 1]);
      if (again.length && target && target.wasmmakiePresent) target.wasmmakiePresent();
    });
  }
  return ops;
}
function canvas2d_setup_hidpi(canvas, cssWidth, cssHeight, dpr) {
  const ratio = dpr || ((typeof devicePixelRatio !== 'undefined') ? devicePixelRatio : 1);
  const w = Math.max(1, Math.round(cssWidth * ratio));
  const h = Math.max(1, Math.round(cssHeight * ratio));
  if (canvas.width !== w) canvas.width = w;
  if (canvas.height !== h) canvas.height = h;
  if (canvas.style) {
    canvas.style.width = cssWidth + 'px';
    canvas.style.maxWidth = '100%';
    canvas.style.aspectRatio = cssWidth + ' / ' + cssHeight;
    canvas.style.height = 'auto';
  }
  const ctx = canvas.getContext('2d');
  ctx.setTransform(ratio, 0, 0, ratio, 0, 0);
  return ratio;
}
function canvas2d_create_back_buffer(width, height) {
  const w = Math.max(1, Number(width) || 1), h = Math.max(1, Number(height) || 1);
  const frame = typeof OffscreenCanvas === 'function'
    ? new OffscreenCanvas(w, h)
    : document.createElement('canvas');
  frame.width = w;
  frame.height = h;
  return frame;
}
function canvas2d_present_frame(front, frame, width, height, token) {
  const w = Math.max(1, Number(width) || 1), h = Math.max(1, Number(height) || 1);
  if (front.width !== w) front.width = w;
  if (front.height !== h) front.height = h;
  const ctx = front.getContext('2d');
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  // clear + draw execute in one task before the browser paints, so no empty
  // intermediate frame is observable.
  ctx.clearRect(0, 0, w, h);
  ctx.drawImage(frame, 0, 0);
  front.dataset.wasmmakieDone = '1';
  front.dataset.wasmmakiePresentation = String(
    Number(front.dataset.wasmmakiePresentation || 0) + 1);
  if (token !== undefined) front.dataset.wasmmakieFrame = String(token);
  return front;
}
function canvas2d_frame_presenter(front) {
  // The figure keeps its own size (the canvas width/height attributes); the pixel
  // buffers get exactly the device pixels the canvas covers on screen.
  let figW = Math.max(1, Number(front.width) || 1), figH = Math.max(1, Number(front.height) || 1);
  let setW = front.width, setH = front.height, styled = false;
  const frame = canvas2d_create_back_buffer(figW, figH);
  let requested = 0, presented = 0, scheduled = false;
  const css_width = () => (front.getBoundingClientRect ? front.getBoundingClientRect().width : 0);
  const fit = () => {
    if (front.width !== setW || front.height !== setH) { // resized by the page
      figW = Math.max(1, Number(front.width) || 1);
      figH = Math.max(1, Number(front.height) || 1);
      styled = false;
    }
    const dpr = (typeof devicePixelRatio !== 'undefined' && devicePixelRatio) || 1;
    let k = Math.min(4, Math.max(0.25, (css_width() || figW) * dpr / figW));
    k = Math.min(k, Math.sqrt(1.6e7 / (figW * figH)));
    const w = Math.max(1, Math.round(figW * k)), h = Math.max(1, Math.round(figH * k));
    if (!styled && front.style) {
      styled = true;
      const before = css_width();
      front.style.aspectRatio = figW + ' / ' + figH;
      front.width = w;
      front.height = h;
      if (Math.abs(css_width() - before) > 0.5) { // sized by its attributes, not by CSS
        front.style.width = figW + 'px';
        front.style.maxWidth = '100%';
        front.style.height = 'auto';
      }
    }
    if (frame.width !== w) frame.width = w;
    if (frame.height !== h) frame.height = h;
    setW = front.width;
    setH = front.height;
    const ctx = frame.getContext('2d');
    if (ctx) ctx.setTransform(w / figW, 0, 0, h / figH, 0, 0);
  };
  frame.wasmmakieBegin = fit;
  const present = () => {
    const token = ++requested;
    if (!scheduled) {
      scheduled = true;
      requestAnimationFrame(() => {
        scheduled = false;
        const latest = requested;
        canvas2d_present_frame(front, frame, frame.width, frame.height, latest);
        setW = front.width;
        setH = front.height;
        presented = latest;
      });
    }
    return token;
  };
  frame.wasmmakiePresent = present;
  return {
    get target() { fit(); return frame; },
    present,
    get requested() { return requested; },
    get presented() { return presented; },
  };
}
function canvas2d_fonts_ready(faces) {
  if (typeof document === 'undefined' || !document.fonts) return true;
  const g = (typeof globalThis !== 'undefined') ? globalThis : window;
  if (g.__wasmmakieFontsPending > 0) return false;
  if (!faces || faces.length === 0) return true;
  const loaded = g.__wasmmakieFontKeys;
  if (!loaded) return false;
  for (let i = 0; i < faces.length; i++) {
    const f = faces[i];
    if (!loaded.has(f.family + '|' + f.weight + '|' + f.style)) return false;
  }
  return true;
}
async function canvas2d_load_fonts(faces) {
  if (typeof document === 'undefined' || !document.fonts) return false;
  const g = (typeof globalThis !== 'undefined') ? globalThis : window;
  const loaded = g.__wasmmakieFontKeys || (g.__wasmmakieFontKeys = new Set());
  const inflight = g.__wasmmakieFontPromises || (g.__wasmmakieFontPromises = new Map());
  if (!faces || faces.length === 0) {
    if (g.__wasmmakieFontsPromise) await g.__wasmmakieFontsPromise;
    return true;
  }
  const tasks = [];
  for (let i = 0; i < faces.length; i++) {
    const f = faces[i];
    const key = f.family + '|' + f.weight + '|' + f.style;
    if (loaded.has(key)) continue;
    if (inflight.has(key)) {
      tasks.push(inflight.get(key));
      continue;
    }
    // allSettled + per-face try: a strict font sanitizer (Firefox warns and
    // can reject DejaVu glyf bboxes) must NEVER block drawing — text falls
    // back to the next family in the stack instead
    let p;
    try {
      p = new FontFace(f.family, 'url(' + f.url + ')',
                       { weight: String(f.weight), style: f.style })
        .load().then(
          face => { document.fonts.add(face); loaded.add(key); inflight.delete(key); },
          () => { loaded.add(key); inflight.delete(key); }
        );
    } catch (e) {
      loaded.add(key);
      p = Promise.resolve();
    }
    inflight.set(key, p);
    tasks.push(p);
  }
  if (tasks.length === 0) {
    if (g.__wasmmakieFontsPromise) await g.__wasmmakieFontsPromise;
    return true;
  }
  g.__wasmmakieFontsPending = (g.__wasmmakieFontsPending || 0) + 1;
  const prev = g.__wasmmakieFontsPromise || Promise.resolve();
  const batch = Promise.allSettled(tasks);
  const chain = prev.then(() => batch, () => batch).finally(() => {
    g.__wasmmakieFontsPending = Math.max(0, (g.__wasmmakieFontsPending || 1) - 1);
  });
  g.__wasmmakieFontsPromise = chain;
  await chain;
  return true;
}
"""
        _JS_GLUE_CACHE[] = out
        return out
    end
end
