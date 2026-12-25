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

### What a theme sets

A theme sets only these `config` settings; everything else in a chart's
`config` (font sizes, `config.bar`, `config.range.heatmap`, label angles and so
on) applies in every theme.

| Theme color | `config` settings |
| --- | --- |
| Every theme | `font`, `background` (transparent) |
| Palette | `range.category`, `mark.color` |
| Background | `background` |
| Text | `title.color`, `title.subtitleColor`, `axis.labelColor`, `axis.titleColor`, `legend.labelColor`, `legend.titleColor`, `header.labelColor`, `header.titleColor`, `text.color`, `rule.color`, `selection.interval.mark` (the brush) |
| Axis | `axis.domainColor`, `axis.tickColor` |
| Grid | `axis.gridColor`, `view.stroke` |

``VegaLiteTheme/dark`` sets all of them except the background;
``VegaLiteTheme/custom(_:)`` sets those whose ``VegaLiteThemeColors`` property
isn't `nil` or empty; ``VegaLiteTheme/default`` sets only the first row. The
text color also draws rules, error bar whiskers and box plot whiskers, which
Vega-Lite draws black, so they stay visible on a dark background; box plot
whisker ticks get the same color.

With `lockTheme` set to `true`, these settings replace the chart's own, so a
chart's `config.range.category` palette gives way to the dark theme's palette.
To keep a chart's colors in every theme, set them where the theme doesn't
reach: in an encoding's `scale` (`"color": {"field": "kind", "scale": {"range":
["#1f6feb", "#bf3989"]}}`), as a `scheme`, or on the mark (`"mark": {"type":
"rule", "color": "#8250df"}`). With `lockTheme` set to `false`, the chart's
`config` and `background` win over the theme wherever both set a value.

## Draw as in a notebook

Set ``VegaLiteOptions/look`` to `.notebook` for wavering lines and hatched areas on the
same layout, with text in Noteworthy, the handwriting font of the system, unless
``VegaLiteOptions/fontFamily`` names another:

```swift
var options = VegaLiteOptions()
options.look = .notebook
```

Areas stay plain where hatching would harm reading: under light text, with many
fill colors, as in heat maps, and where they are small or very light. The lines
come from rough.js in Swift-DiagramKit, and equal input still gives equal SVG.

## Rely on reproducible output

The same source and options produce byte-identical SVG with the same
``VegaLiteRenderer/engineVersion`` on the same operating system. Text is
measured with CoreText in the chosen font, so labels fit in the PDF and PNG.
Randomness, such as jitter, uses a fixed seed. Generated IDs in the SVG are
scoped by ``VegaLiteOptions/idPrefix``; give each chart inlined in one HTML page
its own prefix.
