// SPDX-License-Identifier: Apache-2.0
import CoreText
import DiagramKitWeb
import Foundation
import JavaScriptCore

/// Renders Vega-Lite charts to SVG in JavaScriptCore, from any thread.
///
/// The engine runs the bundled Vega and Vega-Lite in one long-lived JavaScript
/// context without WebKit, a DOM or network access. Expressions in a chart are
/// evaluated by Vega's expression interpreter, so no chart is compiled to
/// JavaScript. A lock serializes calls, so one engine can be shared across tasks
/// and threads. Vega measures text through CoreText, so the layout fits the
/// fonts that draw it.
///
/// JavaScriptCore has no execution deadline here.
/// ``VegaLiteRenderer/maximumSourceLength`` and the engine's limits on generated
/// rows, samples, bins and ticks bound the work per chart; see <doc:SecurityAndLimits>.
public final class VegaLiteEngine: @unchecked Sendable {
    /// The engine used by ``VegaLiteRenderer/shared`` and by default renderers.
    public static let shared = VegaLiteEngine()

    private let lock = NSLock()
    /// Guarded by `lock`.
    private var context: JSContext?

    /// The scripts evaluated in order when the context is created.
    static let scripts = ["prelude.js", "vega/vega.min.js", "vega/vega-lite.min.js", "vega/vega-interpreter.js", "engine.js"]

    /// Creates an engine with its own JavaScript context, created on first use.
    public init() {}

    /// Renders a chart as SVG.
    ///
    /// The SVG is deterministic: the same source, options and bundled Vega and
    /// Vega-Lite versions give the same bytes on the same operating system.
    /// - Parameters:
    ///   - source: The chart as a Vega-Lite specification in JSON.
    ///   - options: The theme, font and other render options.
    /// - Returns: An `svg` element with the size Vega laid out.
    /// - Throws: ``VegaLiteError``.
    public func svg(_ source: String, options: VegaLiteOptions = VegaLiteOptions()) throws -> String {
        let job = try VegaLiteRenderer.Job(VegaLiteRenderer.Request(source, options: options))
        return try render(job.source, engineOptions: job.engineOptions).svg
    }

    /// Loads Vega and Vega-Lite ahead of the first chart. Failures are reported by the next render.
    func prewarm() {
        lock.lock()
        defer { lock.unlock() }
        _ = try? loadedContext()
    }

    /// The SVG of a chart and its size in points.
    struct Rendering {
        let svg: String
        let size: CGSize
    }

    /// Renders validated source with the options object for `engine.js`.
    func render(_ source: String, engineOptions: [String: Any]) throws -> Rendering {
        lock.lock()
        defer { lock.unlock() }
        let context = try loadedContext()
        let function: JSValue? = context.objectForKeyedSubscript("vegaLiteRender")
        guard let function, !function.isUndefined else {
            self.context = nil
            throw VegaLiteError.engine("vegaLiteRender is missing")
        }
        // JavaScriptCore runs promise jobs before the call returns, so the render is normally complete.
        let state: JSValue? = function.call(withArguments: [source, engineOptions])
        if let exception = context.exception {
            context.exception = nil
            throw VegaLiteError.engine(exception.toString() ?? "JavaScript exception")
        }
        var attempts = 0
        while state?.objectForKeyedSubscript("done")?.toBool() != true, attempts < 8 {
            // Returning from another evaluation drains any jobs queued after the first.
            context.evaluateScript("undefined")
            attempts += 1
        }
        guard let state, state.objectForKeyedSubscript("done")?.toBool() == true,
              let value = state.objectForKeyedSubscript("result")?.toDictionary() else {
            self.context = nil
            throw VegaLiteError.engine("the render did not complete")
        }
        if let message = value["error"] as? String { throw VegaLiteError.parse(VegaLiteDiagnostic(message: message)) }
        guard let svg = value["svg"] as? String, !svg.isEmpty,
              let width = (value["width"] as? NSNumber)?.doubleValue, let height = (value["height"] as? NSNumber)?.doubleValue,
              width.isFinite, height.isFinite, width > 0, height > 0 else { throw VegaLiteError.engine("no SVG in the result") }
        let size = CGSize(width: width, height: height)
        guard engineOptions["look"] as? String == DiagramLook.notebook.rawValue else { return Rendering(svg: svg, size: size) }
        do { return Rendering(svg: try WebNotebook.shared.svg(svg), size: size) } catch { throw VegaLiteError.engine(String(describing: error)) }
    }

    /// Call with `lock` held.
    private func loadedContext() throws -> JSContext {
        if let context { return context }
        let created: JSContext? = JSContext()
        guard let context = created else { throw VegaLiteError.engine("unable to create a JavaScript context") }
        let measure: @convention(block) (String, String) -> Double = { text, font in
            TextMeasurer.width(of: text, font: font)
        }
        context.setObject(measure, forKeyedSubscript: "__measureText" as NSString)
        for path in Self.scripts {
            guard let url = Self.resource(path), let script = try? String(contentsOf: url, encoding: .utf8) else {
                throw VegaLiteError.engine("a bundled script is missing: \(path)")
            }
            context.evaluateScript(script, withSourceURL: url)
            if let exception = context.exception {
                throw VegaLiteError.engine("loading \(path): \(exception.toString() ?? "exception")")
            }
        }
        self.context = context
        return context
    }

    /// The bundled Vega and Vega-Lite versions, as reported by the scripts.
    func bundledVersions() throws -> (vega: String, vegaLite: String) {
        lock.lock()
        defer { lock.unlock() }
        let context = try loadedContext()
        let versions = context.evaluateScript("vegaLiteVersions()")
        return (versions?.objectForKeyedSubscript("vega")?.toString() ?? "", versions?.objectForKeyedSubscript("vegaLite")?.toString() ?? "")
    }

    static func resource(_ path: String) -> URL? {
        let url = Bundle.module.resourceURL?.appending(path: path)
        return url.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil }
    }
}

/// Measures text with CoreText for Vega's layout.
enum TextMeasurer {
    private static let lock = NSLock()
    /// Guarded by `lock`. Fonts by CSS font string.
    nonisolated(unsafe) private static var fonts: [String: CTFont] = [:]

    /// The advance width of `text` in the CSS `font` (such as `bold 11px sans-serif`), in points.
    static func width(of text: String, font: String) -> Double {
        guard !text.isEmpty else { return 0 }
        let ctFont = self.font(for: font)
        let attributed = NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): ctFont])
        let line = CTLineCreateWithAttributedString(attributed)
        let width = CTLineGetTypographicBounds(line, nil, nil, nil)
        return width.isFinite ? width : 0
    }

    /// The CoreText font for a CSS font shorthand, cached.
    static func font(for css: String) -> CTFont {
        lock.lock()
        defer { lock.unlock() }
        if let cached = fonts[css] { return cached }
        let parsed = parse(css)
        var font: CTFont
        let generic: Set<String> = ["", "sans-serif", "-apple-system", "system-ui", "blinkmacsystemfont", "serif", "monospace"]
        if generic.contains(parsed.family.lowercased()) {
            let type: CTFontUIFontType = parsed.family.lowercased() == "monospace" ? .userFixedPitch : .system
            font = CTFontCreateUIFontForLanguage(type, parsed.size, nil) ?? CTFontCreateWithName("Helvetica" as CFString, parsed.size, nil)
        } else {
            font = CTFontCreateWithName(parsed.family as CFString, parsed.size, nil)
        }
        var traits: CTFontSymbolicTraits = []
        if parsed.bold { traits.insert(.traitBold) }
        if parsed.italic { traits.insert(.traitItalic) }
        if !traits.isEmpty, let styled = CTFontCreateCopyWithSymbolicTraits(font, parsed.size, nil, traits, traits) {
            font = styled
        }
        if fonts.count > 256 { fonts.removeAll() }
        fonts[css] = font
        return font
    }

    /// Parses `[style] [variant] [weight] size[/line-height] family[, family…]`.
    static func parse(_ css: String) -> (size: CGFloat, bold: Bool, italic: Bool, family: String) {
        let tokens = css.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        var size: CGFloat = 11
        var bold = false
        var italic = false
        var familyStart = tokens.count
        for (index, token) in tokens.enumerated() {
            let lower = token.lowercased()
            if lower.hasSuffix("px"), let value = Double(lower.split(separator: "/")[0].dropLast(2)), value.isFinite, value > 0 {
                size = CGFloat(min(value, 1_000))
                familyStart = index + 1
                break
            }
            if lower == "bold" || lower == "bolder" || (Int(lower).map { $0 >= 600 } ?? false) { bold = true }
            if lower == "italic" || lower == "oblique" { italic = true }
        }
        let rest = tokens[min(familyStart, tokens.count)...].joined(separator: " ")
        let first = rest.split(separator: ",").first.map(String.init) ?? ""
        let family = first.trimmingCharacters(in: CharacterSet(charactersIn: " \"'"))
        return (size, bold, italic, family)
    }
}
