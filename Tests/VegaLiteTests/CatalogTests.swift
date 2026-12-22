// SPDX-License-Identifier: Apache-2.0
#if os(macOS)
import Foundation
import PDFKit
import Testing
import VegaLite

/// The example catalogue in `Examples/Catalog`: its manifest is complete and every example renders.
enum ExampleCatalog {
    static let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appending(path: "Examples/Catalog")

    struct Manifest: Decodable {
        let schemaVersion: Int
        let engine: String
        let tiers: [String]
        let types: [ChartType]
    }

    struct ChartType: Decodable {
        let id: String
        let title: String
        let symbol: String
        let summary: String
        let examples: [Example]
    }

    struct Example: Decodable {
        let file: String
        let tier: String?
        let title: String
        let summary: String
        let features: [String]
        let darkSafe: Bool
    }

    static func manifest() throws -> Manifest {
        try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: root.appending(path: "catalog.json")))
    }

    static func source(_ example: Example) throws -> String {
        try String(contentsOf: root.appending(path: example.file), encoding: .utf8)
    }
}

@Suite struct CatalogManifest {
    @Test func manifestIsComplete() throws {
        let manifest = try ExampleCatalog.manifest()
        #expect(manifest.schemaVersion == 1 && manifest.engine == "vegalite")
        #expect(manifest.tiers == ["simple", "advanced", "showcase"])
        #expect(Set(manifest.types.map(\.id)).count == manifest.types.count, "type ids are unique")
        var listed = Set<String>()
        for type in manifest.types {
            #expect(!type.title.isEmpty && !type.symbol.isEmpty && !type.summary.isEmpty, "\(type.id)")
            #expect(type.examples.prefix(manifest.tiers.count).map(\.tier) == manifest.tiers.map(Optional.some), "\(type.id) has one example per tier, in order")
            #expect(type.examples.dropFirst(manifest.tiers.count).allSatisfy { $0.tier == nil }, "\(type.id) lists its variations after the tiers")
            for example in type.examples {
                listed.insert(example.file)
                #expect(example.file.hasPrefix("\(type.id)/\(example.tier ?? "variation")-") && example.file.hasSuffix(".json"), "\(example.file)")
                #expect((2...6).contains(example.features.count), "\(example.file)")
                #expect(!example.title.isEmpty && !example.summary.isEmpty, "\(example.file)")
                #expect(FileManager.default.fileExists(atPath: ExampleCatalog.root.appending(path: example.file).path), "\(example.file)")
            }
        }
        let folders = try FileManager.default.contentsOfDirectory(at: ExampleCatalog.root, includingPropertiesForKeys: [.isDirectoryKey])
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
        var onDisk = Set<String>()
        for folder in folders {
            for file in try FileManager.default.contentsOfDirectory(atPath: folder.path) { onDisk.insert("\(folder.lastPathComponent)/\(file)") }
        }
        #expect(onDisk == listed, "every file in the catalogue is listed in catalog.json")
    }
}

extension WebKitTestSuite {
@MainActor @Suite(.serialized) struct CatalogRendering {
    @Test func everyExampleRendersInBothThemes() async throws {
        let examples = try ExampleCatalog.manifest().types.flatMap(\.examples)
        let sources = try examples.map(ExampleCatalog.source)
        let renderer = VegaLiteRenderer()
        let results = try await renderer.render(batch: sources.map { VegaLiteRenderer.Request($0) })
        #expect(results.count == examples.count)
        for (example, result) in zip(examples, results) {
            switch result {
            case .success(let artwork):
                #expect(artwork.pdf.starts(with: Array("%PDF".utf8)), "\(example.file)")
                #expect(PDFDocument(data: artwork.pdf)?.pageCount == 1, "\(example.file)")
                #expect(artwork.size.width > 50 && artwork.size.height > 50, "\(example.file)")
                #expect(artwork.svg.hasPrefix("<svg"), "\(example.file)")
            case .failure(let error):
                Issue.record("\(example.file): \(error)")
            }
        }
        for (example, source) in zip(examples, sources) {
            let svg = try renderer.svg(source, options: VegaLiteOptions(theme: .dark))
            #expect(svg.hasPrefix("<svg"), "\(example.file) in the dark theme")
        }
    }
}
}
#endif
