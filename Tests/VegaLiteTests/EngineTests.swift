// SPDX-License-Identifier: Apache-2.0
import Foundation
@testable import VegaLite
import Testing

/// SVG from JavaScriptCore, without WebKit.
@Suite struct EngineOutput {
    let engine = VegaLiteEngine.shared

    @Test func bundledVersionsMatch() throws {
        let versions = try engine.bundledVersions()
        #expect(versions.vega == VegaLiteRenderer.vegaVersion && versions.vegaLite == VegaLiteRenderer.vegaLiteVersion)
    }

    @Test(arguments: Samples.all.map(\.0))
    func everySampleRendersDeterministicSVG(_ name: String) throws {
        let source = try #require(Samples.all.first { $0.0 == name }?.1)
        let options = VegaLiteOptions(idPrefix: "chart")
        let first = try engine.svg(source, options: options)
        _ = try engine.svg(Samples.facet, options: options)
        let again = try engine.svg(source, options: options)
        let other = try VegaLiteEngine().svg(source, options: options)
        #expect(first == again && first == other, "byte-identical across renders and engines")
        #expect(first.hasPrefix(#"<svg id="chart" "#))
        #expect(XMLParser(data: Data(first.utf8)).parse(), "well-formed SVG")
        #expect(!first.contains("<foreignObject"))
        #expect(!first.contains("<image") && !first.contains("<a "))
    }

    @Test func fixedLayoutHasItsSize() throws {
        let rendering = try engine.render(Samples.fixedSize, engineOptions: VegaLiteOptions().engineValue(for: Data(Samples.fixedSize.utf8)))
        #expect(rendering.size == CGSize(width: 480, height: 300))
        #expect(rendering.svg.contains(#"width="480" height="300""#))
    }

    @Test func prefixesKeepGeneratedNamesApart() throws {
        let a = try engine.svg(Samples.heatmap, options: VegaLiteOptions(idPrefix: "first"))
        let b = try engine.svg(Samples.heatmap, options: VegaLiteOptions(idPrefix: "second"))
        func ids(_ svg: String) -> Set<String> {
            let regex = try! NSRegularExpression(pattern: #"\sid="([^"]+)""#)
            return Set(regex.matches(in: svg, range: NSRange(svg.startIndex..., in: svg)).map { String(svg[Range($0.range(at: 1), in: svg)!]) })
        }
        #expect(ids(a).count > 1, "the gradient legend has an id")
        #expect(ids(a).isDisjoint(with: ids(b)))
        #expect(ids(a).allSatisfy { $0.hasPrefix("first") })
        #expect(a.contains("url(#first-1)"))
        let derived = try engine.svg(Samples.bar)
        #expect(derived.hasPrefix(#"<svg id="vega-lite-"#))
    }

    @Test func lockedThemeOverridesTheChartsConfig() throws {
        let source = ##"{"background": "#00ff00", "config": {"range": {"category": ["#ff0000"]}, "mark": {"color": "#ff0000"}}, "##
            + String(Samples.bar.dropFirst())
        let palette = VegaLiteOptions(theme: .custom(VegaLiteThemeColors(palette: ["#123456"])))
        let locked = try engine.svg(source, options: palette)
        #expect(!locked.contains("#ff0000") && !locked.contains("#00ff00") && locked.contains("#123456"))
        let unlocked = try engine.svg(source, options: VegaLiteOptions(lockTheme: false))
        #expect(unlocked.contains("#ff0000") && unlocked.contains("#00ff00"))
    }

    @Test func themesApply() throws {
        let colors = VegaLiteThemeColors(palette: ["#123456"], background: "#fefefe", text: "#abcdef", axis: "#654321", grid: "#eeeeee")
        let custom = try engine.svg(Samples.bar, options: VegaLiteOptions(theme: .custom(colors)))
        for color in ["#123456", "#fefefe", "#abcdef", "#654321", "#eeeeee"] { #expect(custom.contains(color), "\(color)") }
        let light = try engine.svg(Samples.bar)
        let dark = try engine.svg(Samples.bar, options: VegaLiteOptions(theme: .dark))
        #expect(light != dark && dark.contains("#e6e6e6"))
        #expect(!light.contains(#"fill="white""#) && !light.contains("#ffffff"), "charts have a transparent background")
    }

    @Test func darkThemeDrawsRulesAndWhiskersInTheTextColor() throws {
        let light = try engine.svg(Samples.whiskers)
        #expect(light.contains(#"stroke="black""#) && light.contains(#"fill="black""#), "Vega-Lite's defaults in the default theme")
        let dark = try engine.svg(Samples.whiskers, options: VegaLiteOptions(theme: .dark))
        #expect(!dark.contains(#"="black""#), "no black rules, whiskers or ticks on a dark background")
        #expect(dark.contains(##"stroke="#e6e6e6""##) && dark.contains(##"fill="#e6e6e6""##))
        let custom = try engine.svg(Samples.whiskers, options: VegaLiteOptions(theme: .custom(VegaLiteThemeColors(text: "#abcdef"))))
        #expect(!custom.contains(#"="black""#) && custom.contains(##"stroke="#abcdef""##))
    }

    @Test func chartStringsCantAddMarkup() throws {
        let source = ##"{"title": "a<b>&\"c", "config": {"font": "x\" onload=\"alert(1)"}, "data": {"values": [{"k": "a\"b<", "v": 1}]}, "mark": {"type": "bar", "color": "blue\" onmouseover=\"z"}, "encoding": {"x": {"field": "k", "type": "nominal"}, "y": {"field": "v", "type": "quantitative"}}}"##
        let svg = try engine.svg(source, options: VegaLiteOptions(lockTheme: false))
        #expect(XMLParser(data: Data(svg.utf8)).parse(), "well-formed SVG")
        #expect(svg.range(of: #"\son[a-z]+=""#, options: .regularExpression) == nil, "no event-handler attributes")
        #expect(svg.contains("a&lt;b&gt;&amp;"))
    }

    @Test func fontFamilyAndCoreTextMeasurementShapeTheLayout() throws {
        #expect(TextMeasurer.width(of: "WWWW", font: "16px sans-serif") > TextMeasurer.width(of: "iiii", font: "16px sans-serif"))
        let small = TextMeasurer.width(of: "Weekly sales", font: "12px sans-serif")
        let large = TextMeasurer.width(of: "Weekly sales", font: "24px sans-serif")
        let bold = TextMeasurer.width(of: "Weekly sales", font: "bold 24px sans-serif")
        // The system font tracks tighter at display sizes, so twice the size is less than twice the width.
        #expect(large > 1.5 * small && bold > large)
        #expect(TextMeasurer.width(of: "", font: "12px sans-serif") == 0)
        let parsed = TextMeasurer.parse(#"italic bold 18px "Helvetica Neue", Arial"#)
        #expect(parsed.size == 18 && parsed.bold && parsed.italic && parsed.family == "Helvetica Neue")
        let system = try engine.svg(Samples.layered)
        let courier = try engine.svg(Samples.layered, options: VegaLiteOptions(fontFamily: "Courier"))
        #expect(courier.contains("Courier") && system != courier)
    }

    @Test func rejectedChartsAreParseErrors() {
        let rejected = [
            #"{"mark": "nope"}"#,
            #"{"data": {"values": [{"a": 1}]}, "mark": "bar", "encoding": {"x": {"field": "a", "type": "bogus"}}}"#,
            #"{"data": {"values": [{"a": 1}]}, "transform": [{"calculate": "'ht' + 'tp://x'", "as": "u"}], "mark": "image", "encoding": {"x": {"field": "a"}}}"#,
            #"{"data": {"sequence": {"start": 0, "stop": 1e9}}, "mark": "point", "encoding": {"x": {"field": "data", "type": "quantitative"}}}"#,
            #"{"data": {"values": [{"x": 0}, {"x": 1e9}]}, "mark": "point", "encoding": {"x": {"field": "x", "type": "quantitative", "axis": {"tickCount": 1e9}}}}"#,
            #"{"width": 20000, "data": {"values": [{"a": 1}]}, "mark": "point"}"#,
        ]
        for source in rejected {
            do {
                _ = try engine.svg(source)
                Issue.record("accepted \(source)")
            } catch VegaLiteError.parse(let diagnostic) {
                #expect(!diagnostic.message.isEmpty && diagnostic.line == nil, "\(diagnostic)")
            } catch {
                Issue.record("unexpected \(error)")
            }
        }
        #expect(throws: VegaLiteError.tooLong) {
            try engine.svg("{\"a\": \"" + String(repeating: "x", count: VegaLiteRenderer.maximumSourceLength) + "\"}")
        }
        #expect(throws: Never.self) { try engine.svg(Samples.bar) }
    }

    @Test func engineIsSafeAcrossThreads() async throws {
        let engine = VegaLiteEngine()
        let expected = try engine.svg(Samples.line)
        try await withThrowingTaskGroup(of: String.self) { group in
            for _ in 0..<8 { group.addTask { try engine.svg(Samples.line) } }
            for try await svg in group { #expect(svg == expected) }
        }
    }
}
