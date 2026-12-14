// SPDX-License-Identifier: Apache-2.0

/// Charts of the common Vega-Lite marks and views, as JSON.
///
/// `Tests/Engine/engine-test.js` renders the same charts with Node in CI.
enum Samples {
    static let bar = #"{"$schema": "https://vega.github.io/schema/vega-lite/v6.json", "title": "Weekly sales", "data": {"values": [{"day": "Mon", "sales": 5}, {"day": "Tue", "sales": 20}, {"day": "Wed", "sales": 36}, {"day": "Thu", "sales": 10}, {"day": "Fri", "sales": 10}]}, "mark": "bar", "encoding": {"x": {"field": "day", "type": "ordinal", "sort": null}, "y": {"field": "sales", "type": "quantitative"}}}"#
    static let line = #"{"data": {"values": [{"date": "2026-01-01", "v": 1.5}, {"date": "2026-02-01", "v": 3.2}, {"date": "2026-03-01", "v": 2.1}, {"date": "2026-04-01", "v": 4.8}]}, "mark": {"type": "line", "point": true}, "encoding": {"x": {"field": "date", "type": "temporal"}, "y": {"field": "v", "type": "quantitative"}}}"#
    static let scatter = #"{"data": {"values": [{"x": 10, "y": 8.04, "g": "a"}, {"x": 8, "y": 6.95, "g": "b"}, {"x": 13, "y": 7.58, "g": "a"}, {"x": 9, "y": 8.81, "g": "b"}]}, "mark": "point", "encoding": {"x": {"field": "x", "type": "quantitative"}, "y": {"field": "y", "type": "quantitative"}, "color": {"field": "g", "type": "nominal"}, "shape": {"field": "g", "type": "nominal"}}}"#
    static let pie = #"{"data": {"values": [{"name": "Search", "value": 1048}, {"name": "Direct", "value": 735}, {"name": "Email", "value": 580}]}, "mark": {"type": "arc", "innerRadius": 40}, "encoding": {"theta": {"field": "value", "type": "quantitative"}, "color": {"field": "name", "type": "nominal"}}}"#
    static let heatmap = #"{"data": {"values": [{"x": "a", "y": "x", "v": 1}, {"x": "a", "y": "y", "v": 5}, {"x": "b", "y": "x", "v": 7}, {"x": "b", "y": "y", "v": 10}]}, "mark": "rect", "encoding": {"x": {"field": "x", "type": "nominal"}, "y": {"field": "y", "type": "nominal"}, "color": {"field": "v", "type": "quantitative"}}}"#
    static let area = #"{"data": {"values": [{"t": 1, "v": 3, "s": "a"}, {"t": 2, "v": 5, "s": "a"}, {"t": 3, "v": 4, "s": "a"}, {"t": 1, "v": 2, "s": "b"}, {"t": 2, "v": 1, "s": "b"}, {"t": 3, "v": 3, "s": "b"}]}, "mark": "area", "encoding": {"x": {"field": "t", "type": "quantitative"}, "y": {"field": "v", "type": "quantitative", "stack": "zero"}, "color": {"field": "s", "type": "nominal"}}}"#
    static let histogram = #"{"data": {"values": [{"v": 1}, {"v": 2}, {"v": 2}, {"v": 3}, {"v": 3}, {"v": 3}, {"v": 4}, {"v": 7}, {"v": 8}, {"v": 9}]}, "mark": "bar", "encoding": {"x": {"field": "v", "bin": {"maxbins": 5}, "type": "quantitative"}, "y": {"aggregate": "count", "type": "quantitative"}}}"#
    static let boxplot = #"{"data": {"values": [{"g": "a", "v": 1}, {"g": "a", "v": 4}, {"g": "a", "v": 6}, {"g": "a", "v": 9}, {"g": "b", "v": 2}, {"g": "b", "v": 3}, {"g": "b", "v": 5}, {"g": "b", "v": 12}]}, "mark": "boxplot", "encoding": {"x": {"field": "g", "type": "nominal"}, "y": {"field": "v", "type": "quantitative"}}}"#
    static let facet = #"{"data": {"values": [{"x": 1, "y": 2, "g": "east"}, {"x": 2, "y": 3, "g": "east"}, {"x": 1, "y": 4, "g": "west"}, {"x": 3, "y": 1, "g": "west"}]}, "mark": "point", "encoding": {"column": {"field": "g"}, "x": {"field": "x", "type": "quantitative"}, "y": {"field": "y", "type": "quantitative"}}}"#
    static let layered = #"{"data": {"values": [{"a": "A", "b": 28}, {"a": "B", "b": 55}, {"a": "C", "b": 43}]}, "encoding": {"y": {"field": "a", "type": "nominal"}, "x": {"field": "b", "type": "quantitative"}}, "layer": [{"mark": "bar"}, {"mark": {"type": "text", "align": "left", "dx": 3}, "encoding": {"text": {"field": "b"}}}]}"#
    static let expressions = #"{"data": {"sequence": {"start": 0, "stop": 20, "as": "i"}}, "transform": [{"calculate": "sin(datum.i / 3) * 10 + (datum.i % 4 == 0 ? 2 : 0)", "as": "y"}, {"filter": "datum.y > -8"}], "mark": "line", "encoding": {"x": {"field": "i", "type": "quantitative"}, "y": {"field": "y", "type": "quantitative"}}}"#
    static let density = #"{"data": {"values": [{"v": 1}, {"v": 2}, {"v": 2}, {"v": 3}, {"v": 5}, {"v": 8}]}, "transform": [{"density": "v", "bandwidth": 1}], "mark": "area", "encoding": {"x": {"field": "value", "type": "quantitative"}, "y": {"field": "density", "type": "quantitative"}}}"#
    /// A chart without axes or padding, whose layout is exactly 480 × 300 points.
    static let fixedSize = #"{"width": 480, "height": 300, "padding": 0, "autosize": {"type": "none"}, "title": "Fixed", "data": {"values": [{"a": 1, "b": 2}, {"a": 2, "b": 4}]}, "mark": "line", "encoding": {"x": {"field": "a", "type": "quantitative", "axis": null}, "y": {"field": "b", "type": "quantitative", "axis": null}}}"#

    /// Rules, error bar whiskers and ticks, and box plot whiskers and ticks without colors of their own.
    static let whiskers = #"{"data": {"values": [{"g": "a", "v": 1}, {"g": "a", "v": 4}, {"g": "a", "v": 6}, {"g": "a", "v": 9}, {"g": "a", "v": 20}, {"g": "b", "v": 2}, {"g": "b", "v": 5}, {"g": "b", "v": 7}, {"g": "b", "v": 8}]}, "hconcat": [{"mark": "rule", "encoding": {"y": {"field": "v", "type": "quantitative"}}}, {"mark": {"type": "errorbar", "ticks": true}, "encoding": {"x": {"field": "g", "type": "nominal"}, "y": {"field": "v", "type": "quantitative"}}}, {"layer": [{"mark": {"type": "boxplot", "ticks": true}, "encoding": {"x": {"field": "g", "type": "nominal"}, "y": {"field": "v", "type": "quantitative"}}}]}]}"#

    static let all: [(String, String)] = [
        ("bar", bar), ("line", line), ("scatter", scatter), ("pie", pie), ("heatmap", heatmap), ("area", area),
        ("histogram", histogram), ("boxplot", boxplot), ("facet", facet), ("layered", layered), ("expressions", expressions),
        ("density", density),
    ]
}
