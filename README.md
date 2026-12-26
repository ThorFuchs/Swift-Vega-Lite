# Swift-Vega-Lite

[![Version](https://img.shields.io/github/v/tag/ThorFuchs/Swift-Vega-Lite?sort=semver&filter=%21bridge-%2A&label=version)](https://github.com/ThorFuchs/Swift-Vega-Lite/tags)
[![CI](https://github.com/ThorFuchs/Swift-Vega-Lite/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ThorFuchs/Swift-Vega-Lite/actions/workflows/ci.yml)
[![Swift 6.4](https://img.shields.io/badge/Swift-6.4-orange.svg)](https://www.swift.org)
[![Platforms](https://img.shields.io/badge/platforms-macOS%2015%20%7C%20iOS%2018%20%7C%20visionOS%202-lightgrey.svg)](#requirements)
[![License: Apache-2.0](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](LICENSE)

Charts for SwiftUI and document export, drawn by the bundled
[Vega-Lite](https://vega.github.io/vega-lite/) 6.5.0 and
[Vega](https://vega.github.io/vega/) 6.4.0 entirely on the device:

- **SVG from JavaScriptCore**, callable from any thread, with text measured by
  CoreText so labels fit the fonts that draw them.
- **Vector PDF and PNG artwork** drawn from that SVG by Swift-VectorKit on every
  platform, without WebKit.
- **A SwiftUI view** that follows light and dark mode.
- **Data, not code**: charts are JSON with inline data; expressions are
  interpreted, never compiled to JavaScript, and nothing is loaded.
- **Deterministic, content-keyed, `Codable` artwork** with a pluggable store.

Swift-Vega-Lite is an independent package. It isn't affiliated with or endorsed
by the University of Washington Interactive Data Lab or the Vega project.

## Installation

Add `https://github.com/ThorFuchs/Swift-Vega-Lite.git` in Xcode and select the
`VegaLite` library, or add it to a Swift package:

```swift
dependencies: [
    .package(url: "https://github.com/ThorFuchs/Swift-Vega-Lite.git", from: "0.3.0"),
],
targets: [
    .target(name: "YourTarget", dependencies: [
        .product(name: "VegaLite", package: "Swift-Vega-Lite"),
    ]),
]
```

## Usage

A chart is a [Vega-Lite specification](https://vega.github.io/vega-lite/docs/) in JSON:

```swift
import VegaLite

VegaLiteView(#"""
{
  "title": "Weekly sales",
  "data": {"values": [{"day": "Mon", "sales": 5}, {"day": "Tue", "sales": 20}, {"day": "Wed", "sales": 36}]},
  "mark": "bar",
  "encoding": {
    "x": {"field": "day", "type": "ordinal", "sort": null},
    "y": {"field": "sales", "type": "quantitative"}
  }
}
"""#)

// In an async, main-actor context:
let options = VegaLiteOptions(theme: .dark)
let artwork = try await VegaLiteRenderer.shared.render(source, options: options)
artwork.size           // the laid-out size in points
artwork.svg            // SVG without HTML or external references
artwork.pdf            // one-page vector PDF with a transparent background
try artwork.png(scale: 2)

// Anywhere, without WebKit:
let svg = try VegaLiteEngine.shared.svg(source, options: options)
```

- **Themes.** `.default`, `.dark`, or `.custom(VegaLiteThemeColors(palette:background:text:axis:grid:))`.
  `lockTheme` (default `true`) lets the theme's colors and font override the
  chart's `config` and ignores its `background`, so the app's style applies.
  A theme sets only the font, the category palette and the colors of text,
  rules, axes and grid lines; the rest of a chart's `config` always applies.
  A locked dark theme therefore replaces a chart's `config.range.category`; to
  keep a chart's own colors in every theme, put them in an encoding's
  `scale.range` or on the mark. Rules and error bar and box plot whiskers,
  black in Vega-Lite, take the theme's text color. The
  [Chart options](Sources/VegaLite/VegaLite.docc/ChartOptions.md)
  guide lists every setting.
- **Diagnostics.** `VegaLiteError.parse` carries a `VegaLiteDiagnostic`; JSON
  errors and rejected resources have a line, column and UTF-16 offset.
- **Caching.** Artwork and rejected charts are cached by the exact source bytes
  and options; pass an `ArtworkStore` to `VegaLiteRenderer(store:)` to keep
  artwork across renderers and launches.
- **Lifecycle.** Keep one renderer, call `prewarm()` early and `reset()` under
  memory pressure. `render(batch:)` renders many charts in one turn.

Data must be inline (`values`, `datasets` or `sequence`). Data URLs, image marks
and links are rejected.

## Examples

[`Examples/Catalog`](Examples/Catalog) holds 122 ready-to-use charts: a simple,
an advanced and a showcase example for each of 16 mark types (from bar, line
and area to errorband, trail and geoshape) and for layer, facet, repeat,
concatenation and data transforms, plus 59 variations such as waterfall,
streamgraph, violin, mosaic and ternary charts. CI renders every one, and the
gallery app of [Swift-Diagram-Engine](https://github.com/ThorFuchs/Swift-Diagram-Engine)
shows them.

## How it works

1. Swift validates the JSON with exact positions and rejects the `url` and
   `href` keys and strings that refer to external resources.
2. A long-lived JavaScriptCore context compiles the chart with Vega-Lite and
   renders it with Vega's SVG renderer: expressions run in Vega's expression
   interpreter, a loader refuses every request, random numbers use a fixed
   seed, text is measured with CoreText, and transforms are bounded. Generated
   IDs are renamed under the chart's ID prefix, and the SVG is checked to refer
   only to itself.
3. [Swift-VectorKit](https://github.com/ThorFuchs/Swift-VectorKit) draws that SVG to a
   vector PDF off the main actor, on macOS, iOS and visionOS.

Swift-Vega-Lite follows the [engine package contract](Documentation/ENGINE-PACKAGE-CONTRACT.md)
shared with Swift-Mermaid, Swift-KaTeX and Swift-ECharts.

[Known upstream issues](Documentation/KNOWN-UPSTREAM-ISSUES.md) lists the
behaviours of the bundled Vega-Lite that charts need to work around, such as
date-only strings being read as UTC.

## Performance

Release build on the GitHub Actions `xcode-27` macOS runner, measured by
`SWIFT_VEGA_LITE_BENCHMARK=1 swift test -c release --filter RenderBenchmark`.
The numbers are published with the first release.

## Requirements

- Swift 6.4 tools and Xcode 27.2 or newer.
- macOS 15, iOS 18 or visionOS 2. CI runs the tests on macOS and the iOS
  Simulator and builds for the visionOS Simulator.
- SwiftUI and JavaScriptCore; Linux and tvOS aren't supported.

## Security and limits

Charts are strict JSON, so they can't contain JavaScript functions. The `url`
and `href` keys and strings that refer to an external resource are rejected,
expressions are interpreted by Vega's interpreter instead of being compiled to
JavaScript, and data loading refuses every request. The SVG is checked to
contain no links, images, scripts or style sheets.

See the [security guide](Sources/VegaLite/VegaLite.docc/SecurityAndLimits.md)
for the details and their limits, and report vulnerabilities privately as
described in [SECURITY.md](SECURITY.md).

## Documentation

The DocC reference and guides are published on the
[Swift Package Index](https://swiftpackageindex.com/ThorFuchs/Swift-Vega-Lite).
Run `Scripts/build-docc.sh` to validate and build them locally.

## Related projects

Swift-Vega-Lite is one engine of the Swift diagram family.
[Swift-Diagrams](https://github.com/ThorFuchs/Swift-Diagrams) puts it and the
other engines behind one API, and
[Swift-Diagram-Gallery](https://github.com/ThorFuchs/Swift-Diagram-Gallery)
shows them side by side.

| Package | What it is |
| --- | --- |
| [Swift-Diagrams](https://github.com/ThorFuchs/Swift-Diagrams) | One API for every engine below: a registry that finds the engine by fence or file extension, shared request, artwork and error types, and the adapters. Apps that show more than one kind of diagram depend on this. |
| [Swift-Mermaid](https://github.com/ThorFuchs/Swift-Mermaid) | Mermaid diagrams (flowcharts, sequence, class, state, Gantt and more), drawn by bundled Mermaid in offscreen WebKit. |
| [Swift-PlantUML](https://github.com/ThorFuchs/Swift-PlantUML) | PlantUML diagrams, drawn by PlantUML's JavaScript build in JavaScriptCore with Graphviz from Swift-GraphViz. |
| [Swift-GraphViz](https://github.com/ThorFuchs/Swift-GraphViz) | DOT graphs with all eight Graphviz layout engines, from a Rust port of Graphviz linked into the app. |
| [Swift-ECharts](https://github.com/ThorFuchs/Swift-ECharts) | Apache ECharts charts from JSON, drawn in JavaScriptCore. |
| [Swift-AntV](https://github.com/ThorFuchs/Swift-AntV) | AntV G2 charts from JSON, drawn in JavaScriptCore. |
| [Swift-VectorKit](https://github.com/ThorFuchs/Swift-VectorKit) | SVG to vector PDF and PNG without WebKit; the shared rendering core of the engines. |
| [Swift-Diagram-Gallery](https://github.com/ThorFuchs/Swift-Diagram-Gallery) | A macOS demo app with every engine's examples side by side and a playground. |

Beyond diagrams:

| Package | Relationship |
| --- | --- |
| [Swift-KaTeX](https://github.com/ThorFuchs/Swift-KaTeX) | TeX mathematics for SwiftUI with the same design and contract. |
| [Swift-JSON](https://github.com/ThorFuchs/Swift-JSON) | The strict, bounded JSON parser that validates every chart. |
| [Swift-Typst](https://github.com/ThorFuchs/Swift-Typst) | Embedded Typst for PDF generation, which can place this package's SVG, PDF or PNG artwork. |

## Contributing and support

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request, ask
questions and report bugs as described in [SUPPORT.md](SUPPORT.md), and report
vulnerabilities privately as described in [SECURITY.md](SECURITY.md). Everyone
taking part follows the [Code of Conduct](CODE_OF_CONDUCT.md).

## License

Swift-Vega-Lite is licensed under [Apache-2.0](LICENSE). The bundled Vega,
Vega-Lite and vega-interpreter are BSD-3-Clause licensed; Vega bundles d3 and
other packages under the ISC, MIT, BSD-3-Clause, 0BSD and Unlicense licences.
[Licenses/THIRD-PARTY.md](Licenses/THIRD-PARTY.md) lists each with its licence
text and the notices embedded in Vega's sources, and [NOTICE](NOTICE) summarizes
them. Apps that ship Swift-Vega-Lite must reproduce these notices.
