// A figure drawn before its fonts arrive is drawn again with them: the latest frame only, once.
// Usage: node late_fonts_check.js <live glue.js>
const fs = require('fs');
const assert = require('assert');
let arrive;
const wait = new Promise((r) => { arrive = r; });
globalThis.FontFace = class { constructor(family) { this.family = family; } load() { return wait.then(() => this); } };
globalThis.document = { fonts: { add() {} } };
const api = new Function(fs.readFileSync(process.argv[2], 'utf8') + '\nreturn {canvas2d_imports, canvas2d_fonts_ready};')();
let log = [];
const ctx = new Proxy({}, { get: (_, p) => (p === 'canvas' ? {} : (...a) => { log.push([p, ...a]); }), set: () => true });
let presented = 0;
const target = { getContext: () => ctx, wasmmakiePresent() { presented++; } };
const c = api.canvas2d_imports(target);
const frame = (x) => { c.begin_frame(); c.move_to(x, x); c.line_to(x, 0); };
frame(1);
frame(2);
const second = log.slice(log.length / 2);
log = [];
arrive();
setTimeout(() => {
  assert.deepStrictEqual(log, second);
  assert.strictEqual(presented, 1);
  log = [];
  frame(3);
  assert.strictEqual(log.length, second.length); // later frames are drawn once
  const d = api.canvas2d_imports(target);
  assert.strictEqual(d.move_to.length, 2); // and later figures are not wrapped
  console.log('LATE FONTS OK');
}, 20);
