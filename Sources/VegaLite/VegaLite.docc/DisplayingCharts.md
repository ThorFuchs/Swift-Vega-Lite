# Displaying charts

Show charts in SwiftUI with a theme and renderer of your choice.

## Use a chart view

``VegaLiteView`` takes the chart source and optional ``VegaLiteOptions``. Without
options, it uses a light or dark theme for the color scheme. With options, the
theme is fixed. The chart's size comes from its specification.

```swift
import SwiftUI
import VegaLite

struct Dashboard: View {
    @State private var renderer = VegaLiteRenderer()
    let revenue: String

    var body: some View {
        VStack {
            VegaLiteView(revenue, options: VegaLiteOptions(theme: .dark))
                .resizable()
                .onRender { result in
                    if case .failure(let error) = result { print("Chart failed: \(error)") }
                }
            VegaLiteView(#"{"data": {"values": [{"v": 62}]}, "mark": "bar", "encoding": {"x": {"field": "v", "type": "quantitative"}}}"#)
        }
        .vegaLiteRenderer(renderer)
        .task { await renderer.prewarm() }
    }
}
```

The chart fits the offered space and keeps its aspect ratio. It doesn't grow
beyond its size unless you use ``VegaLiteView/resizable()``. The view offers
**Show Source** and **Copy Source** in its context menu, and VoiceOver reads the
chart's title, or its `description` when it has no title.

`.vegaLiteRenderer(_:)` sets the renderer for every chart view below it. Keep
the renderer alive in parent-owned state, and prewarm it before the first chart.
