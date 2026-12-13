# Errors, caching, and the renderer's lifecycle

Handle rejected charts, use the caches, and keep a renderer warm.

## Handle errors

Rendering throws ``VegaLiteError``: `parse` when the chart isn't valid JSON,
refers to an external resource or a link, exceeds the engine's limits, or
Vega-Lite can't compile or render it; `tooLong`; `invalidOptions` for a color,
font, ID prefix or PNG scale; and `engine` for transient failures.
Cancellation is `CancellationError`.

```swift
import VegaLite

@MainActor
func renderChart(_ source: String) async {
    do {
        let artwork = try await VegaLiteRenderer.shared.render(source)
        _ = artwork
    } catch is CancellationError {
        // The caller no longer needs the result.
    } catch VegaLiteError.parse(let diagnostic) {
        // JSON errors and rejected resources have diagnostic.line and .column.
        print("Rejected chart: \(diagnostic)")
    } catch VegaLiteError.invalidOptions(let reason) {
        print("Invalid options: \(reason)")
    } catch {
        print("Rendering failed: \(error)")
    }
}
```

## Use the caches

Each renderer caches artwork and rejected charts in memory, keyed by the exact
UTF-8 bytes of the source and every option; engine failures and invalid
options aren't cached. ``VegaLiteRenderer/cached(_:options:)`` reads that cache.
Before drawing, the renderer also asks its ``VegaLiteRenderer/store``, and it
saves every new artwork there. ``VegaLiteRenderer/artworkKey(_:options:)``
returns the ``ArtworkKey`` it uses; its ``ArtworkKey/digest`` suits a file name.

## Keep one renderer

Creating the JavaScriptCore context, evaluating Vega and Vega-Lite and loading
fonts (or, on visionOS, starting WebKit) take much longer than rendering a chart. Keep one long-lived renderer,
call ``VegaLiteRenderer/prewarm()`` early, and ``VegaLiteRenderer/reset()``
under memory pressure; reset keeps the store and the JavaScriptCore engine.
