// SPDX-License-Identifier: Apache-2.0
import Foundation
@testable import VegaLite
import Testing

/// JSON validation and external-resource rejection, without an engine.
@Suite struct ChartSourceValidation {
    func diagnostic(_ source: String) -> VegaLiteDiagnostic? {
        do {
            try ChartSource.validate(source)
            return nil
        } catch VegaLiteError.parse(let diagnostic) {
            return diagnostic
        } catch {
            Issue.record("unexpected \(error)")
            return nil
        }
    }

    @Test func acceptsEveryRFC8259Construct() throws {
        try ChartSource.validate(#" {"a": [1, -0.5, 2e10, 3E-2, true, false, null, "x\"\né\/"], "b": {}, "c": []} "#)
        for (_, sample) in Samples.all { try ChartSource.validate(sample) }
        try ChartSource.validate(Samples.fixedSize)
    }

    nonisolated static let syntax = "Invalid JSON; a chart can't contain functions, comments or trailing commas"

    @Test(arguments: [
        (#"{"a": }"#, 6, 1, 7, syntax),
        ("{\"a\": 1,\r\n \"b\" 2}", 15, 2, 6, syntax),
        (#"{"a": "x"#, 8, 1, 9, "Unexpected end of the chart"),
        (#"{"a": function () {}}"#, 7, 1, 8, syntax),
        (#"{"a": 1} // comment"#, 9, 1, 10, syntax),
        (#"{"a": [1,]}"#, 9, 1, 10, syntax),
        (#"{"a": NaN}"#, 6, 1, 7, syntax),
        (#"{"a": 1, "a": 2}"#, 9, 1, 10, "Duplicate key in an object"),
        (#"[1, 2]"#, 0, 1, 1, "The chart must be a JSON object with a Vega-Lite specification"),
        ("", 0, 1, 1, "Unexpected end of the chart"),
        ("{\"\u{1F600}\": 1 2}", 9, 1, 10, syntax),
        ("  {\"a\": \"\u{1F600}\u{1}\"}", 11, 1, 12, syntax),
    ])
    func syntaxErrorsHaveUTF16Positions(_ source: String, offset: Int, line: Int, column: Int, message: String) throws {
        let found = try #require(diagnostic(source))
        #expect(found.utf16Offset == offset, "\(source)")
        #expect(found.line == line && found.column == column, "\(source): \(found)")
        #expect(found.message == message)
    }

    @Test func invalidNumbersAreRejected() throws {
        for source in [#"{"a": 01}"#, #"{"a": 1.}"#, #"{"a": -}"#, #"{"a": 1e}"#] {
            #expect(diagnostic(source) != nil, "\(source)")
        }
    }

    @Test(arguments: [
        #"{"data": {"url": "data/cars.json"}, "mark": "point"}"#,
        #"{"data": {"values": [{"a": 1}]}, "mark": "image", "encoding": {"url": {"field": "a"}}}"#,
        #"{"data": {"values": [{"a": 1}]}, "mark": "bar", "encoding": {"href": {"field": "a"}}}"#,
        #"{"mark": {"type": "bar", "href": "https://example.com"}}"#,
        #"{"config": {"mark": {"href": "x"}}}"#,
        #"{"data": {"values": [{"img": "https://example.com/a.png"}]}}"#,
        #"{"a": "  HTTP://example.com"}"#,
        #"{"a": "//example.com/x.png"}"#,
        #"{"a": "file:///etc/hosts"}"#,
        #"{"a": "javascript:alert(1)"}"#,
        #"{"a": "data:image/png;base64,AAAA"}"#,
        #"{"a": "data:,hello"}"#,
        #"{"a": {"fill": "url(#x)"}}"#,
        #"{"layer": [{"$schema": "https://vega.github.io/schema/vega-lite/v6.json"}]}"#,
    ])
    func externalResourcesAndLinksAreRejected(_ source: String) throws {
        let found = try #require(diagnostic(source))
        #expect(found.message.contains("aren't allowed"), "\(found)")
        #expect(found.utf16Offset != nil)
    }

    @Test func rejectedKeyIsLocated() throws {
        let source = "{\n  \"data\": {\"url\": \"x.csv\"}\n}"
        let found = try #require(diagnostic(source))
        #expect(found.line == 2 && found.column == 13)
        let offset = try #require(found.utf16Offset)
        #expect(source[String.Index(utf16Offset: offset, in: source)...].hasPrefix("\"url\""))
    }

    @Test func schemaAndTextMentioningAURLAreAllowed() throws {
        try ChartSource.validate(#"{"$schema": "https://vega.github.io/schema/vega-lite/v6.json", "title": "Source: https://example.com"}"#)
        try ChartSource.validate(#"{"title": "Data: 2026", "description": "data: from the survey"}"#)
    }

    @Test func dataHeavyChartParses() throws {
        let points = (0..<20_000).map { #"{"x": \#($0), "y": \#(Double($0) * 1.5 + 0.125)}"# }.joined(separator: ",")
        let source = #"{"data": {"values": ["# + points + #"]}, "mark": "point"}"#
        try ChartSource.validate(source)
        let rejected = String(source.dropLast(1)) + #", "encoding": {"href": {"field": "x"}}}"#
        let found = try #require(diagnostic(rejected))
        let offset = try #require(found.utf16Offset)
        #expect(rejected[String.Index(utf16Offset: offset, in: rejected)...].hasPrefix(#""href""#))
    }

    @Test func nestingIsBounded() throws {
        let deep = String(repeating: #"{"a":"#, count: 200) + "1" + String(repeating: "}", count: 200)
        #expect(diagnostic(deep)?.message == "The chart is nested too deeply")
        let fine = String(repeating: #"{"a":"#, count: 100) + "1" + String(repeating: "}", count: 100)
        #expect(diagnostic(fine) == nil)
    }
}
