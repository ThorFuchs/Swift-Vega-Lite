// SPDX-License-Identifier: Apache-2.0
// Renders Vega-Lite to SVG in a bare JavaScriptCore context: no DOM, no eval, no network.
// Loaded after prelude.js, vega.min.js, vega-lite.min.js and vega-interpreter.js.
// Called with arguments only; chart JSON is never part of a script.
'use strict';

// Limits on work that a short specification can ask for.
const LIMITS = {
  rows: 1000000,      // tuples created by all transforms of one chart
  sequence: 100000,   // rows of one sequence generator
  steps: 10000,       // samples of density, loess and regression lines; bins of one bin transform
  ticks: 10000,       // axis ticks and legend entries
};

// Every data or image request is refused: a chart can only use its inline values.
function refuse() { return Promise.reject(new Error('External data and images are not allowed')); }
const offlineLoader = { load: refuse, sanitize: refuse, http: refuse, file: refuse };

// Text is measured by the host (CoreText) when it provides __measureText, so layout matches the fonts that draw it.
if (typeof globalThis.__measureText === 'function') {
  vega.textMetrics.width = function (item, text) {
    const value = text == null ? '' : String(text).trim();
    if (!value || !(vega.fontSize(item) > 0)) { return 0; }
    return globalThis.__measureText(value, vega.font(item));
  };
}

// The budget of the chart being rendered; transforms draw from it.
// Vega's dataflow logs errors thrown by transforms and carries on, so a guard also records its failure here.
let budget = null;
function fail(message) {
  if (budget && !budget.error) { budget.error = message; }
  throw new Error(message);
}
function checkCount(value, limit, what) {
  if (typeof value === 'number' && !(value <= limit)) { fail(what + ' exceeds ' + limit); }
}
const MILLISECONDS = {
  millisecond: 1, second: 1e3, minute: 6e4, hour: 3.6e6, day: 8.64e7, date: 8.64e7, week: 6.048e8,
  month: 2.6e9, quarter: 7.8e9, year: 3.15e10,
};
function checkTicks(params) {
  let count = params.count;
  if (count == null) { return; }
  let step = 1;
  if (count && typeof count === 'object') { step = Number(count.step) || 1; count = count.interval; }
  if (typeof count === 'number') { checkCount(count, LIMITS.ticks, 'The tick count'); return; }
  if (typeof count === 'string' && params.scale && typeof params.scale.domain === 'function') {
    const unit = MILLISECONDS[count.toLowerCase().replace(/^utc/, '')];
    const domain = params.scale.domain().map(Number);
    const span = Math.abs(domain[domain.length - 1] - domain[0]);
    if (unit && span / (unit * Math.max(step, 1e-9)) > LIMITS.ticks) { fail('The number of ticks exceeds ' + LIMITS.ticks); }
  }
}
const GUARDS = {
  sequence(params) {
    const count = (params.stop - params.start) / (params.step || 1);
    if (!Number.isFinite(count) || count > LIMITS.sequence) { fail('A sequence has more than ' + LIMITS.sequence + ' rows'); }
  },
  bin(params) {
    checkCount(params.maxbins, LIMITS.steps, 'maxbins');
    const extent = params.extent;
    for (const step of [params.step, params.minstep]) {
      if (typeof step === 'number' && Array.isArray(extent) && Math.abs(extent[1] - extent[0]) / step > LIMITS.steps) {
        fail('A bin transform has more than ' + LIMITS.steps + ' bins');
      }
    }
  },
  kde(params) {
    for (const key of ['steps', 'minsteps', 'maxsteps']) { checkCount(params[key], LIMITS.steps, key); }
  },
  loess(params) { checkCount(params.steps, LIMITS.steps, 'steps'); },
  regression(params) { checkCount(params.steps, LIMITS.steps, 'steps'); },
  axisticks: checkTicks,
  legendentries: checkTicks,
};
for (const name of Object.keys(vega.transforms)) {
  const prototype = vega.transforms[name] && vega.transforms[name].prototype;
  if (!prototype || typeof prototype.transform !== 'function') { continue; }
  const original = prototype.transform;
  const guard = GUARDS[name];
  prototype.transform = function (params, pulse) {
    if (guard) { guard(params); }
    const out = original.call(this, params, pulse);
    if (budget && out && Array.isArray(out.add)) {
      budget.rows += out.add.length;
      if (budget.rows > LIMITS.rows) { fail('The chart creates more than ' + LIMITS.rows + ' rows'); }
    }
    return out;
  };
}

// Theme configurations, applied under the chart's own config, or over it when the theme is locked.
function isPlainObject(value) { return value !== null && typeof value === 'object' && !Array.isArray(value); }
function merge(base, over) {
  const result = Object.assign({}, base);
  for (const key of Object.keys(over)) {
    result[key] = isPlainObject(result[key]) && isPlainObject(over[key]) ? merge(result[key], over[key]) : over[key];
  }
  return result;
}
function colorConfig(colors) {
  const config = {};
  if (colors.palette && colors.palette.length) {
    config.range = { category: colors.palette.slice() };
    config.mark = { color: colors.palette[0] };
  }
  if (colors.background) { config.background = colors.background; }
  if (colors.text) {
    const text = colors.text;
    config.title = { color: text, subtitleColor: text };
    config.axis = { labelColor: text, titleColor: text };
    config.legend = { labelColor: text, titleColor: text };
    config.header = { labelColor: text, titleColor: text };
    config.text = { color: text };
    // Marks that Vega-Lite draws black by default (rules, error bar and box plot whiskers) and the interval
    // selection brush take the text color, so they stay visible on a dark background.
    config.rule = { color: text };
    // Vega-Lite replaces the whole brush mark from the config, so its other defaults are repeated here.
    config.selection = { interval: { mark: { fill: text, fillOpacity: 0.125, stroke: 'white' } } };
  }
  if (colors.axis) { config.axis = merge(config.axis || {}, { domainColor: colors.axis, tickColor: colors.axis }); }
  if (colors.grid) {
    config.axis = merge(config.axis || {}, { gridColor: colors.grid });
    config.view = { stroke: colors.grid };
  }
  return config;
}
const DARK = {
  palette: ['#4c9be8', '#f58518', '#54a24b', '#e45756', '#72b7b2', '#eeca3b', '#b279a2', '#ff9da6', '#9d755d', '#bab0ac'],
  text: '#e6e6e6', axis: '#8c8c8c', grid: '#3a3a3a',
};
// Vega-Lite 6 draws box plot whisker ticks black whatever the configuration (config.boxplot.ticks.color is
// ignored), so the color is set on each box plot mark that shows ticks and does not color them itself: the
// chart's config.boxplot.ticks.color, else the theme's rule color. Charts without such a color are unchanged.
const NESTED = ['layer', 'concat', 'hconcat', 'vconcat'];
function colorBoxplotTicks(spec, config) {
  const ticksConfig = config.boxplot && config.boxplot.ticks;
  const color = (isPlainObject(ticksConfig) && ticksConfig.color) || (config.rule && config.rule.color);
  if (typeof color !== 'string') { return; }
  const visit = function (node) {
    if (!isPlainObject(node)) { return; }
    const mark = node.mark;
    if (isPlainObject(mark) && mark.type === 'boxplot') {
      const ticks = mark.ticks === undefined ? ticksConfig : mark.ticks;
      if (ticks === true || (isPlainObject(ticks) && ticks.color === undefined)) {
        mark.ticks = Object.assign(isPlainObject(mark.ticks) ? mark.ticks : {}, { color: color });
      }
    } else if (mark === 'boxplot' && ticksConfig) {
      node.mark = { type: 'boxplot', ticks: { color: color } };
    }
    for (const key of NESTED) { if (Array.isArray(node[key])) { node[key].forEach(visit); } }
    visit(node.spec);
  };
  visit(spec);
}

function themeConfig(options) {
  let config = { background: 'transparent' };
  if (options.theme === 'dark') { config = merge(config, colorConfig(DARK)); }
  if (options.theme === 'custom') { config = merge(config, colorConfig(options.colors || {})); }
  config.font = options.fontFamily;
  return config;
}

// Rename the ids that Vega numbers per context (gradients, clip paths) in document order under the caller's
// prefix, so the same input gives the same SVG and charts on one page never share an id.
function canonicalize(svg, prefix) {
  const names = new Map();
  for (const match of svg.matchAll(/\sid="([^"]+)"/g)) {
    if (!names.has(match[1])) { names.set(match[1], prefix + '-' + (names.size + 1)); }
  }
  let result = svg;
  if (names.size) {
    const escape = function (s) { return s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'); };
    const pattern = new RegExp('(\\sid="|url\\(#|href="#)(' + Array.from(names.keys()).map(escape).join('|') + ')(?=["\\)])', 'g');
    result = svg.replace(pattern, function (_, lead, name) { return lead + names.get(name); });
  }
  return result.replace(/^<svg /, '<svg id="' + prefix + '" ');
}

// The output may refer only to its own elements. This holds by construction (no links, images or URLs reach
// the engine); the check keeps it true if a future Vega version adds a way around that.
function checkOutput(svg) {
  for (const tag of svg.match(/<[^>]*>/g) || []) {
    const bare = tag.replace(/"[^"]*"/g, '""');
    if (/^<\/?\s*(a|image|foreignObject|script|style|iframe|use)\b/i.test(tag)) { fail('The chart produced a link, image or script element'); }
    if (/\son[a-z]+\s*=/i.test(bare)) { fail('The chart produced an event attribute'); }
    if (/\s(?:xlink:)?(?:href|src)\s*=\s*"(?!#)/i.test(tag) || /url\((?!#)/i.test(tag)) { fail('The chart produced an external reference'); }
  }
}

function rootSize(svg) {
  const tag = /^<svg\b[^>]*>/.exec(svg);
  const width = tag && /\swidth="([\d.]+)"/.exec(tag[0]);
  const height = tag && /\sheight="([\d.]+)"/.exec(tag[0]);
  return width && height ? { width: Number(width[1]), height: Number(height[1]) } : null;
}

function hasImageMark(marks) {
  return Array.isArray(marks) && marks.some(function (mark) {
    return mark && (mark.type === 'image' || hasImageMark(mark.marks));
  });
}

function message(error) { return error && error.message ? error.message : String(error); }

// options: { theme: 'default' | 'dark' | 'custom', colors, fontFamily, lockTheme, idPrefix, maximumDimension }
async function render(source, options) {
  let spec;
  try {
    spec = JSON.parse(source);
  } catch (e) {
    return { error: 'The chart is not valid JSON: ' + message(e) };
  }
  if (!isPlainObject(spec)) { return { error: 'The chart must be a JSON object with a Vega-Lite specification' }; }
  const theme = themeConfig(options);
  if (options.lockTheme) {
    delete spec.background;
    spec.config = merge(isPlainObject(spec.config) ? spec.config : {}, theme);
  }
  let compiled;
  try {
    const chartConfig = isPlainObject(spec.config) ? spec.config : {};
    colorBoxplotTicks(spec, options.lockTheme ? chartConfig : merge(theme, chartConfig));
    compiled = vegaLite.compile(spec, { config: theme }).spec;
  } catch (e) {
    return { error: 'Vega-Lite could not compile the chart: ' + message(e) };
  }
  if (hasImageMark(compiled.marks)) { return { error: 'Image marks are not supported' }; }
  if ((compiled.data || []).some(function (data) { return data && data.url !== undefined; })) {
    return { error: 'External data is not allowed' };
  }
  vega.setRandom(vega.randomLCG(0x5eed));
  const current = budget = { rows: 0, error: null };
  let view = null;
  try {
    const runtime = vega.parse(compiled, null, { ast: true });
    view = new vega.View(runtime, {
      renderer: 'none', loader: offlineLoader, logLevel: vega.Error, expr: vegaInterpreter.expressionInterpreter,
    });
    const svg = await view.toSVG();
    if (current.error) { return { error: current.error }; }
    checkOutput(svg);
    const size = rootSize(svg);
    if (!size || !(size.width > 0) || !(size.height > 0)) { return { error: 'The chart is empty' }; }
    if (size.width > options.maximumDimension || size.height > options.maximumDimension) {
      return { error: 'The chart is larger than ' + options.maximumDimension + ' points' };
    }
    return { svg: canonicalize(svg, options.idPrefix), width: size.width, height: size.height };
  } catch (e) {
    return { error: current.error || 'Vega could not render the chart: ' + message(e) };
  } finally {
    budget = null;
    if (view) { view.finalize(); }
  }
}

// Starts a render and returns its state. JavaScriptCore drains promise jobs before the call returns to the host,
// so `done` is normally true by then; the host checks and reports an engine failure otherwise. Renders run one
// after another, so the row budget always belongs to the chart being rendered.
let queue = Promise.resolve();
globalThis.vegaLiteRender = function (source, options) {
  const state = { done: false, result: null };
  const run = queue.then(function () { return render(source, options); });
  queue = run.then(function () {}, function () {});
  run.then(
    function (result) { state.result = result; state.done = true; },
    function (error) { state.result = { error: 'Vega could not render the chart: ' + message(error) }; state.done = true; });
  return state;
};

globalThis.vegaLiteVersions = function () { return { vega: vega.version, vegaLite: vegaLite.version }; };
