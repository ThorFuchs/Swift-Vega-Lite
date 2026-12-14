// SPDX-License-Identifier: Apache-2.0
import CoreGraphics
import Foundation
import ImageIO
@testable import VegaLite
import PDFKit
import Testing

extension WebKitTestSuite {
@MainActor @Suite(.serialized) struct Rendering {
    @Test func rendersPDFAndSVGAtTheLaidOutSize() async throws {
        let renderer = VegaLiteRenderer()
        let options = VegaLiteOptions(idPrefix: "fixed")
        let artwork = try await renderer.render(Samples.fixedSize, options: options)
        #expect(artwork.pdf.starts(with: Array("%PDF".utf8)))
        #expect(artwork.size == CGSize(width: 480, height: 300) && artwork.baseline == 300)
        let svg = try renderer.svg(Samples.fixedSize, options: options)
        #expect(artwork.svg == svg, "the PDF's SVG is the engine's")
        let page = try #require(PDFDocument(data: artwork.pdf)?.page(at: 0))
        let box = page.bounds(for: .mediaBox)
        #expect(abs(box.width - 480) < 1 && abs(box.height - 300) < 1)
        #expect(page.annotations.isEmpty)
        #expect(artwork.engineVersion == VegaLiteRenderer.engineVersion)

        let bar = try await renderer.render(Samples.bar)
        let barPage = try #require(PDFDocument(data: bar.pdf)?.page(at: 0))
        #expect(barPage.string?.contains("Weekly sales") == true, "text is vector text in the PDF")
        #expect(bar.size.width > 50 && bar.size.height > 50)
    }

    #if canImport(VectorKit)
    @Test func pdfComesFromVectorKitOffTheMainActor() async throws {
        #expect(ArtworkKey.currentRevision == 4 && VegaLiteRenderer.engineVersion.hasSuffix(".4"))
        let artwork = try await VegaLiteRenderer().render(Samples.fixedSize)
        let page = try #require(PDFDocument(data: artwork.pdf)?.page(at: 0))
        let box = page.bounds(for: .mediaBox)
        #expect(abs(box.width - 480) < 0.01 && abs(box.height - 300) < 0.01, "VectorKit gives the exact size")
    }
    #endif

    @Test func everySampleRenders() async throws {
        let renderer = VegaLiteRenderer()
        let results = try await renderer.render(batch: Samples.all.map { VegaLiteRenderer.Request($0.1) })
        for ((name, _), result) in zip(Samples.all, results) {
            let artwork = try result.get()
            #expect(artwork.page != nil, "\(name)")
        }
    }

    @Test func resultsAreCachedAndStored() async throws {
        let store = MemoryArtworkStore()
        let renderer = VegaLiteRenderer(store: store)
        let first = try await renderer.render(Samples.pie)
        #expect(try await renderer.render(Samples.pie) === first)
        #expect(try renderer.cached(Samples.pie)?.get() === first)
        let key = try VegaLiteRenderer.artworkKey(Samples.pie)
        #expect(await store.artwork(for: key) === first)
        renderer.reset()
        #expect(renderer.cached(Samples.pie) == nil)
        #expect(try await renderer.render(Samples.pie) === first, "the store keeps artwork across a reset")
        let other = VegaLiteRenderer(store: store)
        #expect(try await other.render(Samples.pie) === first, "renderers that share a store share artwork")
    }

    @Test func batchKeepsOrderAndIsolatesFailures() async throws {
        let renderer = VegaLiteRenderer()
        let results = try await renderer.render(batch: [
            VegaLiteRenderer.Request(Samples.line),
            VegaLiteRenderer.Request(#"{"a": }"#),
            VegaLiteRenderer.Request(#"{"data": {"url": "cars.json"}, "mark": "point"}"#),
            VegaLiteRenderer.Request(Samples.line, options: VegaLiteOptions(idPrefix: "1x")),
            VegaLiteRenderer.Request(Samples.pie, options: VegaLiteOptions(theme: .dark)),
            VegaLiteRenderer.Request(#"{"mark": "nope"}"#),
        ])
        #expect(results.count == 6)
        #expect(try results[0].get().svg.contains("<path"))
        if case .failure(.parse(let diagnostic)) = results[1] { #expect(diagnostic.utf16Offset == 6) } else { Issue.record("expected a JSON error") }
        if case .failure(.parse(let diagnostic)) = results[2] { #expect(diagnostic.message.contains("External data")) } else { Issue.record("expected a rejected URL") }
        if case .failure(.invalidOptions) = results[3] {} else { Issue.record("expected invalidOptions") }
        #expect(try results[4].get().page != nil)
        #expect(try await renderer.render(batch: []).isEmpty)
        if case .failure(.parse) = results[5] {} else { Issue.record("expected a Vega-Lite error") }
        // Charts the engine rejects are cached; those rejected before it are checked again, which is cheap.
        if case .failure(VegaLiteError.parse)? = renderer.cached(#"{"mark": "nope"}"#) {} else { Issue.record("rejected charts are cached") }
        #expect(renderer.cached(#"{"data": {"url": "cars.json"}, "mark": "point"}"#) == nil)
    }

    @Test func prewarmThenRender() async throws {
        let renderer = VegaLiteRenderer(engine: VegaLiteEngine())
        await renderer.prewarm()
        await renderer.prewarm()
        _ = try await renderer.render(Samples.area)
    }

    @Test func cancellationIsPreserved() async throws {
        let renderer = VegaLiteRenderer()
        _ = try await renderer.render(Samples.scatter)
        let task = Task { @MainActor in try await renderer.render(Samples.scatter) }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
    }

    @Test func pngAndCodable() async throws {
        let artwork = try await VegaLiteRenderer.shared.render(Samples.fixedSize)
        let png = try artwork.png(scale: 2)
        let source = try #require(CGImageSourceCreateWithData(png as CFData, nil))
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        #expect(properties[kCGImagePropertyPixelWidth] as? Int == 960 && properties[kCGImagePropertyPixelHeight] as? Int == 600)
        #expect(abs((properties[kCGImagePropertyDPIWidth] as? Double ?? 0) - 144) < 0.5)
        for scale in [0, -1, CGFloat.nan, 10_000] {
            do {
                _ = try artwork.png(scale: scale)
                Issue.record("accepted scale \(scale)")
            } catch VegaLiteError.invalidOptions {}
        }
        let decoded = try JSONDecoder().decode(Artwork.self, from: JSONEncoder().encode(artwork))
        #expect(decoded.svg == artwork.svg && decoded.pdf == artwork.pdf && decoded.size == artwork.size)
    }
}

/// Prints cold and warm render times when `SWIFT_VEGA_LITE_BENCHMARK` is set.
@MainActor @Suite(.serialized) struct RenderBenchmark {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SWIFT_VEGA_LITE_BENCHMARK"] != nil))
    func measureColdAndWarmRendering() async throws {
        let clock = ContinuousClock()
        func milliseconds(_ duration: Duration) -> String {
            String(format: "%.1f ms", Double(duration.components.seconds) * 1000 + Double(duration.components.attoseconds) / 1e15)
        }
        var lines: [String] = []
        let engine = VegaLiteEngine()
        var start = clock.now
        _ = try engine.svg(Samples.bar)
        lines.append("cold SVG (JavaScriptCore context + Vega evaluation + bar chart): \(milliseconds(start.duration(to: clock.now)))")
        start = clock.now
        for (_, source) in Samples.all { _ = try engine.svg(source) }
        lines.append("warm SVG of \(Samples.all.count) charts: total \(milliseconds(start.duration(to: clock.now)))")

        let cold = VegaLiteRenderer(engine: VegaLiteEngine())
        start = clock.now
        _ = try await cold.render(Samples.bar)
        lines.append("cold artwork (JavaScriptCore + WebKit + PDF): \(milliseconds(start.duration(to: clock.now)))")
        let renderer = VegaLiteRenderer()
        start = clock.now
        await renderer.prewarm()
        lines.append("prewarm(): \(milliseconds(start.duration(to: clock.now)))")
        start = clock.now
        for (_, source) in Samples.all { _ = try await renderer.render(source, options: VegaLiteOptions(theme: .dark)) }
        lines.append("warm artwork of \(Samples.all.count) charts: total \(milliseconds(start.duration(to: clock.now)))")
        start = clock.now
        _ = try await renderer.render(batch: Samples.all.map { VegaLiteRenderer.Request($0.1, options: VegaLiteOptions(fontFamily: "Helvetica")) })
        lines.append("warm batch of \(Samples.all.count) charts: \(milliseconds(start.duration(to: clock.now)))")
        print("SWIFT_VEGA_LITE_BENCHMARK\n" + lines.joined(separator: "\n"))
    }
}
}
