// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

let package = Package(
    name: "Swift-Vega-Lite",
    platforms: [.macOS(.v15), .iOS(.v18), .visionOS(.v2)],
    products: [
        .library(name: "VegaLite", targets: ["VegaLite"]),
    ],
    dependencies: [
        .package(url: "https://github.com/ThorFuchs/Swift-DiagramKit.git", from: "0.2.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-JSON.git", from: "1.11.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-VectorKit.git", from: "0.3.0"),
    ],
    targets: [
        .target(name: "VegaLite", dependencies: [
            .product(name: "JSON", package: "Swift-JSON"),
            .product(name: "VectorKit", package: "Swift-VectorKit"),
            .product(name: "DiagramKitWeb", package: "Swift-DiagramKit"),
        ], resources: [
            .copy("Resources/prelude.js"),
            .copy("Resources/engine.js"), .copy("Resources/vega"),
        ]),
        .testTarget(name: "VegaLiteTests", dependencies: ["VegaLite"]),
    ],
    swiftLanguageModes: [.v6]
)
