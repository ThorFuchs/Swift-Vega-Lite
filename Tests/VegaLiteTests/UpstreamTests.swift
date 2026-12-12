// SPDX-License-Identifier: Apache-2.0
#if os(macOS)
import CryptoKit
import Foundation
@testable import VegaLite
import Testing

/// The bundle, lockfile, licences and shared host agree with the code and the contract.
@Suite struct Upstream {
    static let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    static func sha256(_ url: URL) throws -> String {
        SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
    }

    @Test func bundledFilesMatchTheManifestAndLockfile() throws {
        let manifest = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: Self.root.appending(path: "Upstream.json"))) as? [String: Any])
        let pinned = try #require(manifest["packages"] as? [String: [String: String]])
        #expect(pinned["vega"]?["version"] == VegaLiteRenderer.vegaVersion)
        #expect(pinned["vega-lite"]?["version"] == VegaLiteRenderer.vegaLiteVersion)
        let files = try #require(manifest["files"] as? [String: String])
        let dir = Self.root.appending(path: "Sources/VegaLite/Resources/vega")
        let onDisk = Set(try FileManager.default.contentsOfDirectory(atPath: dir.path))
        #expect(onDisk == Set(files.keys))
        for (path, sha) in files { #expect(try Self.sha256(dir.appending(path: path)) == sha, "\(path)") }
        let lock = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: Self.root.appending(path: "Scripts/upstream/package-lock.json"))) as? [String: Any])
        let packages = try #require(lock["packages"] as? [String: Any])
        for (name, entry) in pinned {
            let locked = try #require(packages["node_modules/\(name)"] as? [String: Any], "\(name)")
            #expect(locked["version"] as? String == entry["version"] && locked["integrity"] as? String == entry["npmIntegrity"], "\(name)")
        }
        #expect(VegaLiteEngine.scripts.allSatisfy { VegaLiteEngine.resource($0) != nil })
    }

    @Test func everyBundledComponentIsLicensed() throws {
        let licenses = Self.root.appending(path: "Licenses")
        let notices = try String(contentsOf: licenses.appending(path: "THIRD-PARTY.md"), encoding: .utf8)
        let inventory = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: licenses.appending(path: "inventory.json"))) as? [[String]])
        let permissive: Set<String> = ["MIT", "ISC", "BSD-2-Clause", "BSD-3-Clause", "Apache-2.0", "0BSD", "Unlicense"]
        #expect(inventory.count > 40)
        for row in inventory {
            #expect(row.count == 3 && permissive.contains(row[2]), "\(row)")
            #expect(notices.contains("| \(row[0]) | \(row[1]) | \(row[2]) |") && notices.contains("## \(row[0]) \(row[1])"), "\(row)")
        }
        #expect(notices.contains("| vega | \(VegaLiteRenderer.vegaVersion) | BSD-3-Clause |"))
        #expect(notices.contains("| vega-lite | \(VegaLiteRenderer.vegaLiteVersion) | BSD-3-Clause |"))
        #expect(notices.contains("Esprima") && notices.contains("science.js"), "notices embedded in Vega's sources")
        let notice = try String(contentsOf: Self.root.appending(path: "NOTICE"), encoding: .utf8)
        #expect(notice.contains("Vega-Lite") && notice.contains("University of Washington Interactive Data Lab"))
    }

    @Test func sharedHostMatchesTheContract() throws {
        let contract = try String(contentsOf: Self.root.appending(path: "Documentation/ENGINE-PACKAGE-CONTRACT.md"), encoding: .utf8)
        let pattern = try NSRegularExpression(pattern: "`WebRenderHost.swift` SHA-256: `([0-9a-f]{64})`")
        let match = try #require(pattern.firstMatch(in: contract, range: NSRange(contract.startIndex..., in: contract)))
        let recorded = String(contract[Range(match.range(at: 1), in: contract)!])
        #expect(try Self.sha256(Self.root.appending(path: "Sources/VegaLite/WebRenderHost.swift")) == recorded)
    }
}
#endif
