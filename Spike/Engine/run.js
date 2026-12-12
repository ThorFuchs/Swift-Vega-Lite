// Usage: node run.js <pkg dir> <out dir>
const vm = require('vm'), fs = require('fs'), path = require('path');
const [pkg, out] = process.argv.slice(2);
fs.mkdirSync(out, { recursive: true });
const scripts = [path.join(__dirname, 'prelude.js'), path.join(pkg, 'vega/build/vega.min.js'), path.join(pkg, 'vega-lite/build/vega-lite.min.js'),
  path.join(__dirname, 'vega-interpreter.global.js'), path.join(__dirname, 'engine.js')].map((f) => fs.readFileSync(f, 'utf8'));
function context() {
  // No eval, no new Function, no WebAssembly compilation inside the context.
  const ctx = vm.createContext({ console: { log() {}, warn() {}, error() {}, info() {}, debug() {} } },
    { codeGeneration: { strings: false, wasm: false } });
  for (const s of scripts) vm.runInContext(s, ctx);
  return ctx;
}
(async () => {
  const specs = require('./specs.js');
  const a = context(), b = context();
  const report = {};
  for (const [name, spec] of Object.entries(specs)) {
    const json = JSON.stringify(spec);
    const t0 = process.hrtime.bigint();
    const r1 = await a.vegaLiteSVG(json, {});
    const ms = Number(process.hrtime.bigint() - t0) / 1e6;
    const r2 = await a.vegaLiteSVG(json, {});
    const r3 = await b.vegaLiteSVG(json, {});
    if (r1.svg) fs.writeFileSync(path.join(out, name + '.svg'), r1.svg);
    report[name] = r1.error ? { error: r1.error } : {
      ms: Math.round(ms), bytes: r1.svg.length, deterministic: r1.svg === r2.svg && r1.svg === r3.svg,
      links: /<a[\s>]/.test(r1.svg), images: /<image/.test(r1.svg), javascript: /javascript:/i.test(r1.svg), foreignObject: /foreignObject/.test(r1.svg),
    };
  }
  console.log(JSON.stringify(report, null, 1));
})();
