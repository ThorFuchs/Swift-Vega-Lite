// SPDX-License-Identifier: Apache-2.0
// Web APIs that Vega and Vega-Lite expect but a bare JavaScriptCore context lacks. Loaded before the engines.
// Nothing here schedules real work: timers run their callbacks as microtasks, which JavaScriptCore drains
// before a call from the host returns, so rendering finishes within that call.
'use strict';

if (typeof console === 'undefined') {
  globalThis.console = { log() {}, warn() {}, error() {}, info() {}, debug() {} };
}

// Vega-Lite clones specifications and configurations, which are plain JSON values.
if (typeof globalThis.structuredClone !== 'function') {
  globalThis.structuredClone = function clone(value, seen = new Map()) {
    if (value === null || typeof value !== 'object') { return value; }
    if (seen.has(value)) { return seen.get(value); }
    if (value instanceof Date) { return new Date(value.getTime()); }
    if (value instanceof RegExp) { return new RegExp(value.source, value.flags); }
    if (value instanceof Map) {
      const copy = new Map();
      seen.set(value, copy);
      for (const [k, v] of value) { copy.set(clone(k, seen), clone(v, seen)); }
      return copy;
    }
    if (value instanceof Set) {
      const copy = new Set();
      seen.set(value, copy);
      for (const v of value) { copy.add(clone(v, seen)); }
      return copy;
    }
    if (typeof value === 'function') { throw new TypeError('structuredClone: functions cannot be cloned'); }
    const copy = Array.isArray(value) ? [] : {};
    seen.set(value, copy);
    for (const key of Object.keys(value)) { copy[key] = clone(value[key], seen); }
    return copy;
  };
}

if (typeof globalThis.setTimeout !== 'function') {
  let next = 1;
  const cancelled = new Set();
  globalThis.setTimeout = function (callback, _delay, ...args) {
    const id = next++;
    Promise.resolve().then(function () {
      if (!cancelled.delete(id) && typeof callback === 'function') { callback(...args); }
    });
    return id;
  };
  globalThis.clearTimeout = function (id) { cancelled.add(id); };
  globalThis.setInterval = function () { return 0; };
  globalThis.clearInterval = function () {};
}
if (typeof globalThis.requestAnimationFrame !== 'function') {
  globalThis.requestAnimationFrame = function () { return 0; };
  globalThis.cancelAnimationFrame = function () {};
}
