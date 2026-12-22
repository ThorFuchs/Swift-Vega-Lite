# Example catalogue

The official examples of Swift-Vega-Lite: 122 Vega-Lite charts that cover every
mark the bundled Vega-Lite 6.5.0 can draw with this package, plus the
composition operators (layer, facet, repeat, concat) and the main data
transforms. Each one is a plain JSON file you can paste into `VegaLiteView` or
`VegaLiteRenderer`.

The gallery app of
[Swift-Diagram-Engine](https://github.com/ThorFuchs/Swift-Diagram-Engine)
(`Apps/DiagramGallery`) copies this folder, so this folder is the single source of
truth for the gallery's Vega-Lite examples. It never fetches them at runtime.

## Tiers and variations

Every type starts with exactly one example per tier, in this order:

- **simple**: the smallest chart that shows what the type is for, in the
  default styling. A good starting point to copy.
- **advanced**: a realistic, medium-sized chart that uses the type's important
  features: several series, scales, legends, sorting, labels.
- **showcase**: a polished chart with a `config` block (the shared palette,
  typography and quiet gridlines), titles with subtitles, annotations and
  carefully placed legends.

After the tiers a type can list any number of **variations**: further forms of
the type that the upstream gallery is known for, such as a waterfall under `bar` or a
ridgeline under `facet`. A variation has
no `tier` key, its file is named `variation-<slug>.json`, and its title names the form first.
The upstream gallery only served as a list of forms; charts and data are
our own.

## Manifest

`catalog.json` lists the types from the most common to the most exotic:

```json
{
  "schemaVersion": 1,
  "engine": "vegalite",
  "tiers": ["simple", "advanced", "showcase"],
  "types": [
    {
      "id": "bar",
      "title": "Bar",
      "symbol": "chart.bar",
      "summary": "Rectangles whose length shows a value, for comparing categories.",
      "examples": [
        {
          "file": "bar/simple-market-stall.json",
          "tier": "simple",
          "title": "Crates sold at a market stall",
          "summary": "Five vertical bars from a nominal and a quantitative field.",
          "features": ["bar mark", "nominal x", "quantitative y", "inline values"],
          "darkSafe": true
        }
      ]
    }
  ]
}
```

- `symbol` is an SF Symbols 6 name for the type.
- `features` names the Vega-Lite features an example demonstrates, so you can
  find "how do I do X".
- `darkSafe` is `true` when the example reads well with `VegaLiteTheme.dark`.
  Charts are designed for the default `lockTheme: true`: text colours set in
  `config` (`title`, `axis`, `legend`, `header`, `text`) are replaced by the
  dark theme, and the dark theme's category palette replaces
  `config.range.category`. Colours set on marks or in a scale's `range` stay.
  Rules and error bar and box plot whiskers without a colour of their own are
  drawn in the theme's text colour. The Node engine test checks that no
  dark-safe example draws anything black in the dark theme.
- The chart's size comes from the specification (`width`, `height`), so no
  `size` is listed.

## Rules for examples

- One folder per type; files are named `<tier>-<slug>.json` or
  `variation-<slug>.json` and are pretty-printed with two spaces and a final newline.
- Inline data only (`values`, `sequence`, `sphere`, `graticule`). The package
  rejects the `url` and `href` keys and every string that refers to an external
  resource, and it doesn't draw image marks.
- Dates in temporal fields carry a time (`2026-04-01T00:00`), so they're read
  in local time and land on the same day in every time zone. Most examples use
  ordinal months or day numbers instead.
- Invented data and places; no real companies, brands or people.

## Adding an example

1. Add the JSON file to the type's folder and list it in `catalog.json`, a
   variation after the tiers. A new type needs all three tiers.
2. Run `node Tests/Engine/engine-test.js`, which renders every catalogue file
   in the light and dark themes with the bundled engine.
3. Run `swift test --filter Catalog` on macOS: `CatalogTests` checks the
   manifest against the folder and renders every example to PDF with
   `VegaLiteRenderer`.
