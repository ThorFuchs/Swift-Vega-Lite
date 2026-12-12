// SPDX-License-Identifier: Apache-2.0
import Foundation
@testable import VegaLite
import Testing

/// Option validation, keys and diagnostics, without an engine.
@Suite struct OptionsAndKeys {
    @Test func idPrefixValidation() {
        for valid in ["a", "chart-3", "Fig_12", String(repeating: "x", count: 64)] {
            #expect(VegaLiteOptions.isValidIDPrefix(valid), "\(valid)")
        }
        for invalid in ["", "1a", "-a", "_a", "a b", "a.b", "ä", String(repeating: "x", count: 65)] {
            #expect(!VegaLiteOptions.isValidIDPrefix(invalid), "\(invalid)")
        }
    }

    @Test func invalidOptionsAreRejected() {
        let bytes = Data("{}".utf8)
        let invalid = [
            VegaLiteOptions(fontFamily: "Georgia; color: red"),
            VegaLiteOptions(fontFamily: "x<y"),
            VegaLiteOptions(idPrefix: "1x"),
            VegaLiteOptions(theme: .custom(VegaLiteThemeColors(palette: ["red; }"]))),
            VegaLiteOptions(theme: .custom(VegaLiteThemeColors(text: "url(x)"))),
            VegaLiteOptions(theme: .custom(VegaLiteThemeColors(palette: Array(repeating: "#000", count: 65)))),
        ]
        for options in invalid {
            do {
                _ = try options.engineValue(for: bytes)
                Issue.record("accepted \(options)")
            } catch VegaLiteError.invalidOptions {
            } catch {
                Issue.record("unexpected \(error)")
            }
        }
        #expect(throws: Never.self) { try VegaLiteOptions(fontFamily: #""Iowan Old Style", Georgia, serif"#).engineValue(for: bytes) }
    }

    @Test func keysAreStableAndCoverEveryInput() throws {
        let source = Samples.bar
        let key = try VegaLiteRenderer.artworkKey(source)
        let again = try VegaLiteRenderer.artworkKey(source)
        #expect(key == again && key.digest.count == 64)
        #expect(key.vegaLiteVersion == VegaLiteRenderer.vegaLiteVersion && key.vegaVersion == VegaLiteRenderer.vegaVersion)
        #expect(key.engineVersion == VegaLiteRenderer.engineVersion)
        #expect(key.idPrefix.hasPrefix("vega-lite-") && key.idPrefix.count == 26)
        let variants = [
            VegaLiteOptions(), VegaLiteOptions(theme: .dark),
            VegaLiteOptions(theme: .custom(VegaLiteThemeColors(palette: ["#111111"]))),
            VegaLiteOptions(theme: .custom(VegaLiteThemeColors(palette: ["#222222"]))),
            VegaLiteOptions(fontFamily: "Georgia"), VegaLiteOptions(lockTheme: false), VegaLiteOptions(idPrefix: "fig"),
        ]
        let digests = try variants.map { try VegaLiteRenderer.artworkKey(source, options: $0).digest }
        #expect(Set(digests).count == variants.count)
        #expect(try VegaLiteRenderer.artworkKey(Samples.pie).digest != key.digest)
        let decoded = try JSONDecoder().decode(ArtworkKey.self, from: JSONEncoder().encode(key))
        #expect(decoded == key)
        let options = try JSONDecoder().decode(VegaLiteOptions.self, from: JSONEncoder().encode(variants[2]))
        #expect(options == variants[2])
    }

    @Test func diagnosticsDescribeTheirPosition() {
        let literal: VegaLiteDiagnostic = "Rejected"
        #expect(literal == VegaLiteDiagnostic(message: "Rejected") && literal.description == "Rejected")
        #expect(VegaLiteError.parse("x") == .parse(VegaLiteDiagnostic(message: "x")))
        let located = VegaLiteDiagnostic(message: "m", utf16Offset: 5, in: "{\r\n  x")
        #expect(located.line == 2 && located.column == 3 && located.description == "Line 2, column 3: m")
        #expect(VegaLiteDiagnostic(message: "m", utf16Offset: 99, in: "{}").line == nil)
    }

    @Test func accessibilityUsesTheChartTitle() {
        #expect(VegaLiteView.title(of: Samples.bar) == "Weekly sales")
        #expect(VegaLiteView.title(of: #"{"title": {"text": ["First", "Second"]}}"#) == "First Second")
        #expect(VegaLiteView.title(of: #"{"description": "Sales by day"}"#) == "Sales by day")
        #expect(VegaLiteView.title(of: Samples.pie) == nil)
        #expect(VegaLiteView.title(of: "not json") == nil)
    }
}
