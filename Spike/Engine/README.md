# Engine spike: Vega-Lite without a DOM, eval or network

This spike checks whether Vega-Lite can run as a pure data-in, SVG-out engine inside
JavaScriptCore, without WebKit. Node's `vm` stands in for JavaScriptCore. Each context is
created with `codeGeneration: { strings: false, wasm: false }`, so any `eval`,
`new Function` or WebAssembly compilation would throw.

## Run

```sh
Spike/Engine/fetch-packages.sh /tmp/vega-pkg   # pinned tarballs, sha512 verified
node Spike/Engine/run.js /tmp/vega-pkg /tmp/vega-out
```

## Pinned engines

| Package | Version | Published | License |
| --- | --- | --- | --- |
| vega | 6.4.0 | 2026-08-14 | BSD-3-Clause |
| vega-lite | 6.5.0 | 2026-10-08 | BSD-3-Clause |
| vega-interpreter | 2.3.2 | 2026-08-14 | BSD-3-Clause |

## Pipeline (`engine.js`)

1. Parse the JSON, then reject `url` (data, images) and `href` (links) anywhere in the spec,
   with a JSON pointer in the message.
2. Compile Vega-Lite to Vega. A spec whose `$schema` is Vega passes through unchanged.
3. Seed Vega's random source (`randomLCG`) so that jitter and sampling are reproducible.
4. Parse with `ast: true` and evaluate expressions with `vega-interpreter` (no code generation).
5. Create the view with `renderer: 'none'` and a loader that refuses every request, then call `toSVG()`.
6. Rename generated ids (gradients, clip paths) to `<prefix>-N` in document order, and update their
   `url(#…)` and `href="#…"` references. The same input then gives byte-identical SVG across contexts,
   and several charts can share one page.

`prelude.js` provides `structuredClone` and microtask-based timers. JavaScriptCore has neither
without a DOM. `vega-interpreter.global.js` wraps the ESM interpreter for script loading.

## Results

Eleven chart specs cover bar, temporal line, expressions, layered text, facet, arc, heatmap with a
gradient legend, stacked area, inline GeoJSON, loess regression and hostile text. All of them:

- render in 8–42 ms (warm context),
- are byte-identical across repeated runs and across separate contexts,
- contain no `<a>`, `<image>`, `<foreignObject>`, event attributes or `javascript:` URLs,
- are well-formed XML. Quotes and `<script>` in data and titles come out escaped as text,
- convert to vector PDF with usvg 0.47 and krilla-svg 0.8 (the Swift-VectorKit pipeline) in 1–7 ms each.

Hostile specs:

| Spec | Outcome |
| --- | --- |
| `data.url` | Rejected: `External data or images are not allowed (/data/url)` |
| `encoding.href` with `javascript:` | Rejected: `Links are not allowed (/encoding/href)` |
| Expression calling a function result | Rejected by the interpreter: `Illegal callee type: CallExpression` |

## Findings that shape the package

- Without the `href` check, Vega's href handling under `renderer: 'none'` raises an uncaught
  asynchronous `TypeError`. The Swift validation must reject `href` before the engine sees it.
- Without the `url` check, a remote data source yields a silently empty chart. Rejecting it up front
  gives callers a clear error.
- Vega numbers gradient and clip ids per context, so canonicalizing ids is required for determinism.
- GeoJSON follows d3's spherical winding: exterior rings must be clockwise. A counter-clockwise
  ring fills the whole projection. This is upstream behaviour, worth a note in the documentation.

## Conclusion

Vega-Lite fits the JavaScriptCore runtime class: no DOM, no eval and no network, with deterministic
SVG that Swift-VectorKit turns into PDF and PNG on every platform it supports.
