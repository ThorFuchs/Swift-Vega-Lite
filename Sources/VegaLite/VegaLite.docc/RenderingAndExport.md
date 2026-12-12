# Rendering and exporting artwork

Render charts without a view, and export SVG, PDF and PNG.

## Render artwork

``VegaLiteRenderer/render(_:options:)`` returns ``Artwork`` with the SVG, a
one-page vector PDF and the size in points. ``Artwork/png(scale:)`` rasterizes
the PDF into a transparent sRGB PNG whose resolution metadata keeps the size in
points. Use ``VegaLiteRenderer/render(batch:)`` for many charts at once.

```swift
import Foundation
import VegaLite

@MainActor
func exportChart(_ source: String) async throws -> (svg: String, pdf: Data, png: Data) {
    let options = VegaLiteOptions(fontFamily: "Helvetica")
    let artwork = try await VegaLiteRenderer.shared.render(source, options: options)
    let png = try artwork.png(scale: 2)
    return (artwork.svg, artwork.pdf, png)
}
```

## Make SVG on any thread

When you need only SVG, ``VegaLiteEngine/svg(_:options:)`` and the renderer's
``VegaLiteRenderer/svg(_:options:)`` run Vega-Lite in JavaScriptCore on the
calling thread, without WebKit and without the main actor. The SVG is the same
as ``Artwork/svg``.

## Choose a format

The PDF suits print, Typst and office documents. The SVG contains no HTML and
no external references, so usvg (used by Typst), EPUB readers and browsers can
draw it. PNG suits destinations that don't accept vector images. To keep
artwork across launches, give the renderer an ``ArtworkStore``.
