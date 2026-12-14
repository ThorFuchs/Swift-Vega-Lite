# Known upstream issues

Behaviours of the bundled Vega-Lite 6.5.0 (with Vega 6.4.0) that charts run
into. Swift-Vega-Lite doesn't patch the bundled engine, so each entry gives a
minimal reproduction and the workaround a chart can use. The versions are in
[`Upstream.json`](../Upstream.json); check these entries again when the engine
is updated.

## Date-only strings are read as UTC

**Engine:** Vega-Lite 6.5.0, Vega 6.4.0. This is intended behaviour, following
JavaScript's `Date` parsing, not a bug.

**Symptom:** a date written without a time, such as `"2026-03-01"`, is midnight
UTC. Axis labels and time units use local time by default, so on a device west
of UTC the date shows as the day before ("Feb 28").

```json
{
  "data": {"values": [{"day": "2026-03-01"}, {"day": "2026-03-02"}]},
  "mark": "point",
  "encoding": {"x": {"field": "day", "type": "ordinal", "timeUnit": "monthdate"}}
}
```

Rendered with the time zone `America/Los_Angeles`, the axis labels read
"Feb 28" and "Mar 01" instead of "Mar 01" and "Mar 02".

**Workaround:** write dates in local time with a time part,
`"2026-03-01T00:00"`, or keep date-only strings and use UTC time units
(`"timeUnit": "utcmonthdate"`) or a UTC scale (`"scale": {"type": "utc"}`). The
catalogue in `Examples/Catalog` uses local date-times.

## A median sort is dropped when layers union a domain

**Engine:** Vega-Lite 6.5.0.

**Symptom:** when one layer sorts a shared field by `"op": "median"` (or any
operation other than `count`, `min` and `max`) and another layer uses the same
field without that sort, Vega-Lite drops the sort and logs `Dropping sort
property {"field":"v","op":"median"} as unioned domains only support boolean or
op "count", "min", and "max".` The categories appear in alphabetical order.

```json
{
  "data": {"values": [{"k": "a", "v": 9}, {"k": "b", "v": 5}, {"k": "c", "v": 3}]},
  "layer": [
    {"mark": "point", "encoding": {
      "y": {"field": "k", "type": "nominal", "sort": {"op": "median", "field": "v"}},
      "x": {"field": "v", "type": "quantitative"}}},
    {"mark": "tick", "encoding": {
      "y": {"field": "k", "type": "nominal"},
      "x": {"field": "v", "type": "quantitative"}}}
  ]
}
```

**Workaround:** put the sorted channel in the layer's shared top-level
`encoding`, or give every layer the same `sort`. Identical sorts aren't
unioned, so they are kept.

## A sort in one layer conflicts with the default sort of another

**Engine:** Vega-Lite 6.5.0.

**Symptom:** when one layer sorts a shared field (`"sort": "-x"`, a sort array,
or `{"op": "max", ...}`) and another layer leaves `sort` unset, Vega-Lite logs
`Domains that should be unioned has conflicting sort properties. Sort will be
set to true.` and sorts alphabetically. This is typical for a bar layer with a
text layer for its labels.

```json
{
  "data": {"values": [{"k": "a", "v": 1}, {"k": "b", "v": 5}, {"k": "c", "v": 3}]},
  "layer": [
    {"mark": "bar", "encoding": {
      "y": {"field": "k", "type": "nominal", "sort": "-x"},
      "x": {"field": "v", "type": "quantitative", "aggregate": "max"}}},
    {"mark": "text", "encoding": {
      "y": {"field": "k", "type": "nominal"},
      "x": {"field": "v", "type": "quantitative", "aggregate": "max"},
      "text": {"field": "k"}}}
  ]
}
```

**Workaround:** as above, move the channel into the shared `encoding` or repeat
the `sort` in every layer.

## `{"repeat": ...}` in a view title is ignored

**Engine:** Vega-Lite 6.5.0.

**Symptom:** in a `repeat` chart, `"title": {"repeat": "column"}` or
`"title": {"text": {"repeat": "column"}}` in the repeated `spec` renders no
title at all, without a warning. `{"repeat": ...}` is only replaced in field
definitions.

```json
{
  "data": {"values": [{"a": 1, "b": 2}, {"a": 2, "b": 1}]},
  "repeat": {"column": ["a", "b"]},
  "spec": {
    "title": {"text": {"repeat": "column"}},
    "mark": "point",
    "encoding": {"x": {"field": {"repeat": "column"}, "type": "quantitative"}}
  }
}
```

**Workaround:** rely on the axis title, which names the repeated field (set it
with `"title"` in the encoding), or write the views out with `hconcat` and a
literal `title` each.

## Box plot whisker ticks are always black

**Engine:** Vega-Lite 6.5.0.

**Symptom:** a box plot with `"ticks": true` draws its whisker ticks black,
whatever `config.boxplot.ticks.color` or the mark's `color` says. Setting
`config.boxplot.ticks` to an object also turns ticks on for every box plot.

```json
{
  "config": {"boxplot": {"ticks": {"color": "red"}}},
  "data": {"values": [{"v": 1}, {"v": 4}, {"v": 6}, {"v": 9}, {"v": 30}]},
  "mark": "boxplot",
  "encoding": {"y": {"field": "v", "type": "quantitative"}}
}
```

The compiled Vega marks for the ticks have `"fill": {"value": "black"}`.

**Workaround:** set the color on the mark: `"mark": {"type": "boxplot",
"ticks": {"color": "#8250df"}}`. Swift-Vega-Lite does this for box plots that
show ticks without a color of their own, using `config.boxplot.ticks.color`
or, failing that, the rule color (the text color in the dark theme), so whisker
ticks are visible in the dark theme.
