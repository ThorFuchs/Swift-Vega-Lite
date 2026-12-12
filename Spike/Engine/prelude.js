// Loaded before vega and vega-lite: web APIs a bare JavaScript context (JavaScriptCore's JSContext,
// Node's vm) lacks. Vega-Lite clones plain specifications and configurations with structuredClone.
'use strict';
if (typeof globalThis.structuredClone !== 'function') {
  globalThis.structuredClone = function clone(value, seen = new Map()) {
    if (value === null || typeof value !== 'object') return value;
    if (seen.has(value)) return seen.get(value);
    if (value instanceof Date) return new Date(value.getTime());
    if (value instanceof RegExp) return new RegExp(value.source, value.flags);
    if (value instanceof Map) {
      const copy = new Map(); seen.set(value, copy);
      for (const [k, v] of value) copy.set(clone(k, seen), clone(v, seen));
      return copy;
    }
    if (value instanceof Set) {
      const copy = new Set(); seen.set(value, copy);
      for (const v of value) copy.add(clone(v, seen));
      return copy;
    }
    if (typeof value === 'function') throw new TypeError('structuredClone: functions cannot be cloned');
    const copy = Array.isArray(value) ? [] : {};
    seen.set(value, copy);
    for (const key of Object.keys(value)) copy[key] = clone(value[key], seen);
    return copy;
  };
}

// Timers without an event loop: callbacks run as microtasks, ignoring the delay. Rendering
// to a string never needs real time; the expression interpreter only lists them as disallowed.
if (typeof globalThis.setTimeout !== 'function') {
  let next = 1;
  const cancelled = new Set();
  globalThis.setTimeout = function (callback, _delay, ...args) {
    const id = next++;
    Promise.resolve().then(() => { if (!cancelled.delete(id) && typeof callback === 'function') callback(...args); });
    return id;
  };
  globalThis.clearTimeout = function (id) { cancelled.add(id); };
  globalThis.setInterval = function () { return 0; };
  globalThis.clearInterval = function () {};
}
