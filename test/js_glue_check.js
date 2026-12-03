// Validates the generated canvas2d glue against the import specs:
// the glue must be syntactically valid JS, expose every op, every op must be
// callable with wasm-shaped args (BigInt for I64, Number for F64), and must
// return the wasm-correct kind (bigint for I64 ops, number for F64 ops).
// Usage: node js_glue_check.js <glue.js> <specs.json>
const fs = require('fs');
const [, , gluePath, specsPath] = process.argv;
const glueSrc = fs.readFileSync(gluePath, 'utf8');
const specs = JSON.parse(fs.readFileSync(specsPath, 'utf8'));

// Browser API stand-ins for node.
globalThis.ImageData = class { constructor(data, w, h) { this.data = data; this.width = w; this.height = h; } };

// An absorber swallows any method chain / property set and stays callable.
const absorber = new Proxy(function () { }, {
  get(t, p) { if (p === Symbol.toPrimitive) return () => 0; return absorber; },
  apply() { return absorber; },
  set() { return true; },
});

const measureResult = new Proxy({}, { get: () => 0 });
const mockCtx = new Proxy({}, {
  get(t, prop) {
    if (prop === 'getContext') return undefined; // we ARE the ctx, not a canvas element
    if (prop === 'measureText') return () => measureResult;
    if (prop === 'canvas') return { width: 640, height: 480 };
    return (...a) => absorber;
  },
  set() { return true; },
});
globalThis.OffscreenCanvas = class {
  constructor(w, h) { this.width = w; this.height = h; }
  getContext() { return mockCtx; }
};

const api = new Function(glueSrc + '\nreturn {canvas2d_imports,canvas2d_create_back_buffer,canvas2d_present_frame,canvas2d_frame_presenter};')();
const imports = api.canvas2d_imports(mockCtx);

let failures = 0;
for (const spec of specs) {
  const fn = imports[spec.name];
  if (typeof fn !== 'function') { console.error('MISSING op: ' + spec.name); failures++; continue; }
  const args = spec.params.map((p) => (p === 'I64' ? 0n : p === 'EXTERNREF' ? 'x' : 0.5));
  let out;
  try { out = fn(...args); } catch (e) { console.error('THROWS: ' + spec.name + ' — ' + e.message); failures++; continue; }
  const wantBig = spec.ret === 'I64';
  if (wantBig && typeof out !== 'bigint') { console.error('RET KIND: ' + spec.name + ' expected bigint, got ' + typeof out); failures++; }
  if (!wantBig && typeof out !== 'number') { console.error('RET KIND: ' + spec.name + ' expected number, got ' + typeof out); failures++; }
}
if (failures > 0) { console.error(failures + ' failures'); process.exit(1); }

// The presenter owns a detached buffer, coalesces requests to one animation
// frame, and preserves the visible canvas object.
const raf = [];
globalThis.requestAnimationFrame = (f) => { raf.push(f); return raf.length; };
const frontCtx = new Proxy({}, { get: (_, p) => p === 'canvas' ? front : () => {}, set: () => true });
const front = { width: 640, height: 480, dataset: {}, getContext: () => frontCtx };
const presenter = api.canvas2d_frame_presenter(front);
const initialTarget = presenter.target;
if (!(initialTarget instanceof OffscreenCanvas)) { console.error('presenter has no detached buffer'); process.exit(1); }
front.width = 800; front.height = 500;
if (presenter.target !== initialTarget || initialTarget.width !== 800 || initialTarget.height !== 500) {
  console.error('presenter did not resize back-buffer in place'); process.exit(1);
}
presenter.present(); presenter.present(); presenter.present();
if (raf.length !== 1) { console.error('presenter did not coalesce animation frame'); process.exit(1); }
raf.shift()();
if (front.dataset.wasmmakieFrame !== '3' || front.dataset.wasmmakieDone !== '1' ||
    front.dataset.wasmmakiePresentation !== '1') {
  console.error('presenter did not commit latest frame'); process.exit(1);
}
console.log('JS GLUE OK: ' + specs.length + ' ops callable with correct return kinds');
