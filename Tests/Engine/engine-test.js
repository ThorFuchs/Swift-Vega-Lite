// SPDX-License-Identifier: Apache-2.0
// Runs the bundled engine the way JavaScriptCore does, in a context without code generation, and checks
// rendering, determinism and the engine's own defences (the Swift validation runs before them in the package),
// and renders every example of the catalogue in Examples/Catalog.
// Usage: node Tests/Engine/engine-test.js [output dir]
'use strict';
const vm = require('vm');
const fs = require('fs');
const path = require('path');
const assert = require('assert');

const resources = path.join(__dirname, '../../Sources/VegaLite/Resources');
const scripts = ['prelude.js', 'vega/vega.min.js', 'vega/vega-lite.min.js', 'vega/vega-interpreter.js', 'engine.js']
  .map((file) => [file, fs.readFileSync(path.join(resources, file), 'utf8')]);
const output = process.argv[2];
if (output) { fs.mkdirSync(output, { recursive: true }); }

function context(measured) {
  const sandbox = {};
  // Stands in for CoreText: a fixed advance per character.
  if (measured) { sandbox.__measureText = (text, font) => text.length * 0.55 * (parseFloat(/(\d+(\.\d+)?)px/.exec(font)[1])); }
  const ctx = vm.createContext(sandbox, { codeGeneration: { strings: false, wasm: false } });
  for (const [file, source] of scripts) { vm.runInContext(source, ctx, { filename: file }); }
  return ctx;
}

const OPTIONS = { theme: 'default', fontFamily: 'sans-serif', lockTheme: true, idPrefix: 'chart', maximumDimension: 8192 };
async function render(ctx, spec, options) {
  const state = ctx.vegaLiteRender(typeof spec === 'string' ? spec : JSON.stringify(spec), Object.assign({}, OPTIONS, options));
  for (let i = 0; i < 100 && !state.done; i++) { await new Promise((resolve) => setImmediate(resolve)); }
  assert.ok(state.done, 'render did not finish');
  return state.result;
}

const values = (n, f) => Array.from({ length: n }, (_, i) => f(i));
const xy = { x: { field: 'x', type: 'quantitative' }, y: { field: 'y', type: 'quantitative' } };
const charts = {
  bar: { data: { values: [{ a: 'A', b: 28 }, { a: 'B', b: 55 }, { a: 'C', b: 43 }] }, mark: 'bar',
    encoding: { x: { field: 'a', type: 'nominal' }, y: { field: 'b', type: 'quantitative' } } },
  line: { data: { values: values(12, (i) => ({ date: `2026-${String(i + 1).padStart(2, '0')}-01`, v: (i * 37) % 11 })) },
    mark: { type: 'line', point: true }, encoding: { x: { field: 'date', type: 'temporal' }, y: { field: 'v', type: 'quantitative' } } },
  heatmap: { data: { values: values(30, (i) => ({ x: i % 6, y: Math.floor(i / 6), v: (i * 7) % 19 })) }, mark: 'rect',
    encoding: { x: { field: 'x', type: 'ordinal' }, y: { field: 'y', type: 'ordinal' }, color: { field: 'v', type: 'quantitative' } } },
  facet: { data: { values: values(24, (i) => ({ x: i, y: (i * 13) % 17, g: ['a', 'b', 'c'][i % 3] })) }, mark: 'point',
    encoding: Object.assign({ column: { field: 'g' } }, xy) },
  density: { data: { values: values(50, (i) => ({ v: (i * 17) % 23 })) }, transform: [{ density: 'v' }], mark: 'area',
    encoding: { x: { field: 'value', type: 'quantitative' }, y: { field: 'density', type: 'quantitative' } } },
  truncated: { data: { values: [{ a: 'A very long category label that is truncated', b: 1 }] }, mark: 'bar',
    encoding: { y: { field: 'a', type: 'nominal', axis: { labelLimit: 60 } }, x: { field: 'b', type: 'quantitative' } } },
};
// The charts of the Swift tests (Tests/VegaLiteTests/Samples.swift), so both test the same specifications.
const swiftSamples = fs.readFileSync(path.join(__dirname, '../VegaLiteTests/Samples.swift'), 'utf8');
for (const match of swiftSamples.matchAll(/static let (\w+) = #"(.*)"#/g)) { charts['swift ' + match[1]] = match[2]; }

const rejected = {
  'not an object': ['[1, 2]', /JSON object/],
  'invalid spec': [{ mark: 'nonsense' }, /compile|Invalid/i],
  'data url': [{ data: { url: 'https://example.com/data.csv' }, mark: 'bar' }, /render|External|empty/i],
  'computed image url': [{ data: { values: [{ a: 1 }] }, transform: [{ calculate: "'ht' + 'tp://example.com/x.png'", as: 'img' }],
    mark: 'image', encoding: { url: { field: 'img', type: 'nominal' } } }, /Image marks/],
  'huge sequence': [{ data: { sequence: { start: 0, stop: 1e9 } }, mark: 'point', encoding: { x: { field: 'data', type: 'quantitative' } } }, /sequence/],
  'huge tick count': [{ data: { values: [{ x: 0 }, { x: 1e9 }] }, mark: 'point',
    encoding: { x: { field: 'x', type: 'quantitative', axis: { tickCount: 1e9 } } } }, /tick count/],
  'huge temporal ticks': [{ data: { values: [{ t: '1900-01-01' }, { t: '2100-01-01' }] }, mark: 'point',
    encoding: { x: { field: 't', type: 'temporal', axis: { tickCount: { interval: 'millisecond', step: 1 } } } } }, /ticks/],
  'huge density steps': [{ data: { values: [{ v: 1 }, { v: 2 }] }, transform: [{ density: 'v', steps: 1e9 }], mark: 'area',
    encoding: { x: { field: 'value', type: 'quantitative' }, y: { field: 'density', type: 'quantitative' } } }, /steps/],
  'too large': [{ width: 20000, height: 10, data: { values: [{ a: 1 }] }, mark: 'point' }, /larger than/],
};

(async () => {
  const a = context(true), b = context(true);
  let failures = 0;
  const check = (name, fn) => { try { fn(); console.log('ok   ' + name); } catch (e) { failures++; console.log('FAIL ' + name + ': ' + e.message); } };

  for (const [name, spec] of Object.entries(charts)) {
    const first = await render(a, spec), again = await render(a, spec), other = await render(b, spec);
    check(name, () => {
      assert.ok(first.svg, first.error);
      assert.strictEqual(first.svg, again.svg, 'differs between runs');
      assert.strictEqual(first.svg, other.svg, 'differs between contexts');
      assert.ok(first.svg.startsWith('<svg id="chart" '), 'root id');
      assert.ok(first.width > 0 && first.height > 0);
      assert.ok(!/<(a|image|script|foreignObject)[\s>]/.test(first.svg));
    });
    if (output && first.svg) { fs.writeFileSync(path.join(output, name.replace(/\s/g, '-') + '.svg'), first.svg); }
  }

  // The example catalogue (Examples/Catalog), in the light and dark themes.
  const catalog = path.join(__dirname, '../../Examples/Catalog');
  const manifest = JSON.parse(fs.readFileSync(path.join(catalog, 'catalog.json'), 'utf8'));
  for (const example of manifest.types.flatMap((type) => type.examples)) {
    const source = fs.readFileSync(path.join(catalog, example.file), 'utf8');
    const light = await render(a, source), dark = await render(a, source, { theme: 'dark' });
    check('catalog ' + example.file, () => {
      assert.ok(light.svg, light.error);
      assert.ok(dark.svg, dark.error);
      assert.ok(light.width > 50 && light.height > 50);
      assert.ok(!/NaN|undefined/.test(light.svg), 'NaN or undefined in the SVG');
      if (example.darkSafe) { assert.ok(!/(stroke|fill)="black"/.test(dark.svg), 'black marks in the dark theme'); }
    });
    if (output && light.svg) { fs.writeFileSync(path.join(output, 'catalog-' + example.file.replace(/\//g, '-').replace(/\.json$/, '.svg')), light.svg); }
  }

  const prefixed = await render(a, charts.heatmap, { idPrefix: 'p2' });
  check('id prefix renames gradients', () => {
    assert.ok(/id="p2-1"/.test(prefixed.svg) && /url\(#p2-1\)/.test(prefixed.svg));
    assert.ok(!/gradient_\d/.test(prefixed.svg));
  });

  const measured = await render(a, charts.truncated), estimated = await render(context(false), charts.truncated);
  check('host text measurement drives layout', () => assert.notStrictEqual(measured.svg, estimated.svg));

  const dark = await render(a, charts.bar, { theme: 'dark' });
  check('dark theme', () => assert.ok(dark.svg.includes('#4c9be8') && dark.svg.includes('#e6e6e6')));
  // Rules, error bar whiskers and box plot whiskers and ticks are black in Vega-Lite; the dark theme draws them
  // in its text color, and a chart's own colors still win.
  const whiskers = charts['swift whiskers'];
  const whiskersDark = await render(a, whiskers, { theme: 'dark' }), whiskersLight = await render(a, whiskers);
  const colored = await render(a, whiskers.replace('"type": "boxplot", "ticks": true', '"type": "boxplot", "ticks": {"color": "#00aa00"}')
    .replace('"mark": "rule"', '"mark": {"type": "rule", "color": "#aa0000"}'), { theme: 'dark' });
  check('dark theme draws rules and whiskers light', () => {
    assert.ok(whiskersDark.svg, whiskersDark.error);
    assert.ok(/stroke="black"/.test(whiskersLight.svg) && /fill="black"/.test(whiskersLight.svg), 'black by default');
    assert.ok(!/(stroke|fill)="black"/.test(whiskersDark.svg), 'black rule, whisker or tick in the dark theme');
    assert.ok(whiskersDark.svg.includes('stroke="#e6e6e6"') && whiskersDark.svg.includes('fill="#e6e6e6"'));
    assert.ok(colored.svg.includes('#00aa00') && colored.svg.includes('#aa0000'), 'chart colors win');
  });
  const brush = await render(a, { data: { values: [{ x: 1, y: 2 }, { x: 5, y: 3 }] }, mark: 'point', encoding: xy,
    params: [{ name: 'b', select: 'interval', value: { x: [1, 3] } }] }, { theme: 'dark' });
  check('dark theme brush is visible', () => assert.ok(brush.svg && brush.svg.includes('fill="#e6e6e6" fill-opacity="0.125"'), brush.error));
  const custom = await render(a, Object.assign({ config: { range: { category: ['#000001'] } } }, charts.bar),
    { theme: 'custom', colors: { palette: ['#123456'], text: '#654321' }, lockTheme: true });
  check('locked custom theme wins', () => assert.ok(custom.svg.includes('#123456') && custom.svg.includes('#654321')));
  const unlocked = await render(a, Object.assign({ config: { mark: { color: '#000001' } } }, charts.bar),
    { theme: 'custom', colors: { palette: ['#123456'] }, lockTheme: false });
  check('unlocked chart config wins', () => assert.ok(unlocked.svg.includes('#000001')));

  const hostile = await render(a, { title: 'T "q" <script>', config: { font: 'x" onload="alert(1)' },
    data: { values: [{ a: 'x" onclick="y', c: 'red" onmouseover="z' }] }, mark: 'bar',
    encoding: { x: { field: 'a', type: 'nominal' }, color: { field: 'c', type: 'nominal', scale: null } } }, { lockTheme: false });
  check('attribute and text escaping', () => {
    assert.ok(hostile.svg, hostile.error);
    const tags = hostile.svg.match(/<[^>]*>/g).map((t) => t.replace(/"[^"]*"/g, '""'));
    assert.ok(!tags.some((t) => /\son[a-z]+=/.test(t)), 'event attribute');
    assert.ok(!hostile.svg.includes('<script'));
  });

  for (const [name, [spec, pattern]] of Object.entries(rejected)) {
    const result = await render(a, spec);
    check('rejects ' + name, () => {
      assert.ok(!result.svg, 'rendered');
      assert.ok(pattern.test(result.error), result.error);
    });
  }
  const after = await render(a, charts.bar);
  check('engine usable after rejections', () => assert.ok(after.svg));
  const versions = a.vegaLiteVersions();
  check('versions', () => assert.ok(versions.vega && versions.vegaLite));

  console.log(failures ? failures + ' failed' : 'all passed');
  process.exit(failures ? 1 : 0);
})();
