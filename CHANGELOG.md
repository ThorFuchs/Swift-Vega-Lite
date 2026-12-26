# Changelog

## 0.3.0 (2026-12-26)

- `VegaLiteOptions.look = .notebook` draws charts as in a notebook: wavering lines
  and hatched areas on the same layout, with text in the system's handwriting
  font, Noteworthy, unless `fontFamily` names another font. The lines come from
  rough.js in Swift-DiagramKit (`WebNotebook`). The default, `.normal`, draws
  as before, with the same SVG, IDs and cache keys.

## 0.2.1 (2026-12-23)

- The example catalogue grows from 63 to 122 charts. After its three tiers a
  type can list variations, entries without a `tier` key; 59 of them cover
  further forms of the Vega-Lite gallery, all original.
- Requires Swift-JSON 2 (`from: "2.0.0"`, before 1.11 or later). The API of this package
  and its drawings do not change. An app that also uses Swift-JSON directly
  moves to 2.x with this update.

## 0.2.0 (2026-12-19)

- WebKit is gone. Swift-VectorKit 0.3.0 builds its Rust bridge for visionOS
  (Rust 1.95 made the visionOS targets tier 2), so visionOS draws PDF artwork
  with VectorKit like macOS and iOS. `WebRenderHost`, `render.html` and
  `render.js` are removed, and the package no longer imports WebKit.
- Requires Swift-VectorKit 0.3.0 on every platform.
- `ArtworkKey.currentRevision` is 4 on every platform, so artwork stored on
  visionOS at revision 3 is drawn again.
- `VegaLiteRenderer.reset()` only empties the cache; there is no WebKit view to
  release.

## 0.1.1 (2026-12-14)

- The dark theme, and a custom theme with a text color, draw rules, error bar
  whiskers, box plot whiskers and whisker ticks and the interval selection brush
  in the text color instead of Vega-Lite's black, which was nearly invisible on
  a dark background. Colors set on the mark still win. All 63 catalogue
  examples are now dark-safe.
- The Chart options guide and the README list the `config` settings each theme
  sets, and so what `lockTheme` overrides and what a chart keeps.
- `Documentation/KNOWN-UPSTREAM-ISSUES.md` lists the Vega-Lite 6.5.0 behaviours
  that charts need to work around.
- An example catalogue in `Examples/Catalog`: 63 charts in three tiers
  (simple, advanced, showcase) for every mark the package draws and for the
  composition operators and transforms, with a `catalog.json` manifest.
  `CatalogTests` and the Node engine test render every example in CI;
  Swift-Diagram-Gallery copies the folder.
- On macOS and iOS, the PDF of `Artwork` comes from
  [Swift-VectorKit](https://github.com/ThorFuchs/Swift-VectorKit) 0.1.0: drawn
  off the main actor, with searchable text, and without starting a web view.
  visionOS keeps the WebKit path, because VectorKit's Rust bridge isn't built
  for it.

## 0.1.0 (2026-12-14)

First version, following the [engine package contract](Documentation/ENGINE-PACKAGE-CONTRACT.md)
shared with Swift-Mermaid, Swift-KaTeX and Swift-ECharts.

- `VegaLiteEngine` renders a Vega-Lite specification in JSON to SVG in
  JavaScriptCore, from any thread, with CoreText text measurement, a fixed
  random seed and generated IDs scoped by an ID prefix, so output is
  deterministic.
- Expressions run in Vega's expression interpreter, never as generated
  JavaScript; a loader refuses every request; image marks are rejected; and the
  SVG is checked to contain no links, images, scripts or external references.
- Transforms are bounded: rows created, `sequence` length, density, loess and
  regression samples, bins, and axis ticks and legend entries.
- `VegaLiteRenderer` turns that SVG into `Artwork` with a vector PDF drawn by an
  offscreen WebKit view, with `render(_:options:)`, `render(batch:)`,
  `svg(_:options:)`, `cached(_:options:)`, `artworkKey(_:options:)`, an
  `ArtworkStore`, `prewarm()` and `reset()`. The artwork size is the size Vega
  lays out.
- `VegaLiteOptions` with `VegaLiteTheme` (`default`, `dark`, `custom`), font
  family, `lockTheme` and `idPrefix`.
- JSON-only input: [Swift-JSON](https://github.com/ThorFuchs/Swift-JSON) 1.11
  parses the chart as strict JSON with finite limits and rejects duplicate
  keys; the package then rejects the `url` and `href` keys and strings that
  refer to external resources. Errors carry UTF-16 positions.
- `VegaLiteError` and `VegaLiteDiagnostic`.
- `Artwork` with SVG, PDF, `png(scale:)`, `engineVersion` and `Codable`.
- `VegaLiteView` for SwiftUI and `.vegaLiteRenderer(_:)`.
- Bundles Vega 6.4.0, Vega-Lite 6.5.0 and vega-interpreter 2.3.2 from npm,
  pinned by integrity in `Scripts/upstream/package-lock.json`.
