# Chart options

Write charts as JSON and choose their theme and font.

## Write a chart

A chart is one [Vega-Lite specification](https://vega.github.io/vega-lite/docs/)
in JSON, the same object a web page would pass to `vegaEmbed`. The bundled
Vega-Lite 6.5.0 supports its marks (`bar`, `line`, `area`, `point`, `arc`,
`rect`, `rule`, `text`, `tick`, `trail`, `geoshape`, `boxplot`, `errorbar` and
`errorband`), layering, concatenation, facets and repeats, and its transforms,
among them aggregation, binning, density, loess, regression, window and fold.

Data must be inline: use `data.values`, `datasets` or a `sequence` generator.
URLs, image marks and links (`href`) are rejected, so a chart never loads
anything. Expressions in `calculate`, `filter` and parameters are evaluated by
Vega's expression interpreter; they can't call JavaScript.

The chart's size comes from its `width`, `height`, `padding` and `autosize`,
as in Vega-Lite; ``Artwork/size`` reports the laid-out size, including axes,
legends and titles.

## Choose a theme

``VegaLiteOptions`` sets the ``VegaLiteTheme`` and the font.
``VegaLiteTheme/custom(_:)`` takes ``VegaLiteThemeColors``: a category palette
and colors for the background, text, axes and grid lines.

```swift
var colors = VegaLiteThemeColors(palette: ["#1f6feb", "#8250df", "#bf3989"])
colors.text = "#1f2328"
colors.grid = "#d0d7de"
let options = VegaLiteOptions(theme: .custom(colors), fontFamily: "Georgia")
```

By default, ``VegaLiteOptions/lockTheme`` keeps the app's style: the chart's
top-level `background` is ignored, and the theme's colors and font override the
same settings in the chart's `config`. Colors on marks and encodings still
apply. The background is transparent unless a custom theme sets one.

## Rely on reproducible output

The same source and options produce byte-identical SVG with the same
``VegaLiteRenderer/engineVersion`` on the same operating system. Text is
measured with CoreText in the chosen font, so labels fit in the PDF and PNG.
Randomness, such as jitter, uses a fixed seed. Generated IDs in the SVG are
scoped by ``VegaLiteOptions/idPrefix``; give each chart inlined in one HTML page
its own prefix.
