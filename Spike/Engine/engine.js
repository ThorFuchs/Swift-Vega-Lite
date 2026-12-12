// Vega-Lite / Vega in a bare JavaScript context: no DOM, no eval, no network. Loaded after vega,
// vega-lite and the expression interpreter.
'use strict';
if (typeof console === 'undefined') { globalThis.console = { log() {}, warn() {}, error() {}, info() {}, debug() {} }; }

// Any data or image URL is refused: a chart can only use its inline values.
function refuse() { return Promise.reject(new Error('External data and images are not allowed')); }
const offlineLoader = { load: refuse, sanitize: refuse, http: refuse, file: refuse };

// Data, not code: no external data or images, no links. Returns a message or null.
function offlineViolation(value, path) {
  if (Array.isArray(value)) {
    for (let i = 0; i < value.length; i++) { const m = offlineViolation(value[i], path + '/' + i); if (m) return m; }
    return null;
  }
  if (value === null || typeof value !== 'object') return null;
  for (const key of Object.keys(value)) {
    const child = value[key];
    if (key === 'url' && typeof child === 'string') return 'External data or images are not allowed (' + path + '/url)';
    if (key === 'href') return 'Links are not allowed (' + path + '/href)';
    const m = offlineViolation(child, path + '/' + key);
    if (m) return m;
  }
  return null;
}

// Vega numbers gradients and clip paths per context. Rename every id in document order under the
// caller's prefix so the same input gives the same SVG and ids never clash on one page.
function canonicalize(svg, prefix) {
  const names = new Map();
  for (const match of svg.matchAll(/\bid="([^"]+)"/g)) {
    if (!names.has(match[1])) names.set(match[1], prefix + '-' + (names.size + 1));
  }
  if (names.size === 0) return svg;
  const escape = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const pattern = new RegExp('(id="|url\\(#|href="#)(' + [...names.keys()].map(escape).join('|') + ')(?=["\\)])', 'g');
  return svg.replace(pattern, (_, lead, name) => lead + names.get(name));
}

globalThis.vegaLiteSVG = async function (source, options) {
  let spec;
  try { spec = JSON.parse(source); } catch (e) { return { error: 'Invalid JSON: ' + e.message }; }
  const violation = offlineViolation(spec, '');
  if (violation) { return { error: violation }; }
  let vgSpec;
  try {
    vgSpec = spec.$schema && /\/vega\/v\d/.test(spec.$schema) ? spec : vegaLite.compile(spec).spec;
  } catch (e) { return { error: 'Vega-Lite: ' + e.message }; }
  vega.setRandom(vega.randomLCG(0x5eed));
  let view;
  try {
    const runtime = vega.parse(vgSpec, null, { ast: true });
    view = new vega.View(runtime, {
      renderer: 'none', loader: offlineLoader, logLevel: vega.Error,
      expr: vegaInterpreter.expressionInterpreter,
    });
    const svg = await view.toSVG();
    return { svg: canonicalize(svg, (options && options.idPrefix) || 'vega') };
  } catch (e) {
    return { error: 'Vega: ' + (e && e.message ? e.message : e) };
  } finally {
    if (view) { view.finalize(); }
  }
};
