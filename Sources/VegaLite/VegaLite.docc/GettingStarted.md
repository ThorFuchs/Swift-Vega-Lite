# Getting started

Add Swift-Vega-Lite to an Apple-platform app and display your first chart.

## Add the package

In Xcode, add `https://github.com/ThorFuchs/Swift-Vega-Lite.git` as a package
dependency and select the `VegaLite` library. For a Swift package, add the
following dependency and product to your manifest:

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Vega-Lite.git", from: "0.1.0")
```

```swift
.product(name: "VegaLite", package: "Swift-Vega-Lite")
```

## Show a chart

Import `VegaLite` and `SwiftUI`, then pass a
[Vega-Lite specification](https://vega.github.io/vega-lite/docs/) in JSON to
``VegaLiteView``:

```swift
import SwiftUI
import VegaLite

struct SalesScreen: View {
    var body: some View {
        VegaLiteView(#"""
        {
          "title": "Weekly sales",
          "data": {"values": [
            {"day": "Mon", "sales": 5}, {"day": "Tue", "sales": 20}, {"day": "Wed", "sales": 36}
          ]},
          "mark": "bar",
          "encoding": {
            "x": {"field": "day", "type": "ordinal", "sort": null},
            "y": {"field": "sales", "type": "quantitative"}
          }
        }
        """#)
    }
}
```

The view renders asynchronously at the size Vega-Lite lays out, scales down to
fit, and follows the environment's light or dark appearance. See
<doc:DisplayingCharts> for themes and layout, and <doc:ChartOptions> for what a
chart may contain.
