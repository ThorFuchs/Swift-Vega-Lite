# ``VegaLite``

Render Vega-Lite charts in SwiftUI or export them as SVG, vector PDF and PNG.

## Overview

Swift-Vega-Lite bundles [Vega-Lite](https://vega.github.io/vega-lite/) and
[Vega](https://vega.github.io/vega/) and runs them on the device without a
network. A chart is a Vega-Lite specification in JSON. JavaScriptCore turns it
into SVG, from any thread. Swift-VectorKit draws that SVG to vector PDF on
every platform. Display a chart with ``VegaLiteView`` or use ``VegaLiteRenderer``
to obtain ``Artwork`` for export.

```swift
import VegaLite

VegaLiteView(#"""
{"data": {"values": [{"a": "A", "b": 28}, {"a": "B", "b": 55}]}, "mark": "bar",
 "encoding": {"x": {"field": "a", "type": "nominal"}, "y": {"field": "b", "type": "quantitative"}}}
"""#)
```

The package supports macOS 15, iOS 18, and visionOS 2 or later. It requires
Swift 6.4 tools, SwiftUI and JavaScriptCore, and depends on
[Swift-JSON](https://github.com/ThorFuchs/Swift-JSON) for JSON validation and
[Swift-VectorKit](https://github.com/ThorFuchs/Swift-VectorKit) for PDF. It
isn't affiliated with the University of Washington Interactive Data Lab or the
Vega project.

## Topics

### Guides

- <doc:GettingStarted>
- <doc:DisplayingCharts>
- <doc:ChartOptions>
- <doc:RenderingAndExport>
- <doc:ErrorsAndCaching>
- <doc:SecurityAndLimits>

### Display and rendering

- ``VegaLiteView``
- ``SwiftUICore/View/vegaLiteRenderer(_:)``
- ``VegaLiteRenderer``
- ``VegaLiteEngine``
- ``VegaLiteOptions``
- ``VegaLiteTheme``
- ``VegaLiteThemeColors``
- ``Artwork``

### Persisting artwork

- ``ArtworkKey``
- ``ArtworkStore``
- ``MemoryArtworkStore``

### Errors and diagnostics

- ``VegaLiteError``
- ``VegaLiteDiagnostic``
