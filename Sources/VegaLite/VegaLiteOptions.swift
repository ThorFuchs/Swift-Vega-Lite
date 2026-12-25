// SPDX-License-Identifier: Apache-2.0
import CryptoKit
import DiagramKitWeb
import Foundation

/// Options that control how ``VegaLiteRenderer`` renders a chart.
///
/// The chart's size comes from its specification (`width`, `height`,
/// `autosize`), as in Vega-Lite. Rendering is deterministic: the same source,
/// options and bundled Vega and Vega-Lite versions on the same operating
/// system produce byte-identical SVG. All options are part of the cache key.
///
/// ```swift
/// var options = VegaLiteOptions(theme: .dark)
/// options.idPrefix = "chart-2"
/// ```
public struct VegaLiteOptions: Hashable, Sendable, Codable {
    /// The color theme. Defaults to ``VegaLiteTheme/default``.
    public var theme: VegaLiteTheme
    /// The CSS font family for chart text, or `nil` for the system font.
    ///
    /// Text is measured with CoreText in this font, so the layout matches the
    /// PDF and PNG output. Values may contain letters, digits, spaces, quotes
    /// and `,.-_`.
    public var fontFamily: String?
    /// Whether the app's theme and font take precedence over the chart's own configuration.
    ///
    /// When `true` (the default), the chart's top-level `background` is ignored
    /// and the theme's colors and font override the same settings in the chart's
    /// `config`. When `false`, the chart's `config` and `background` override the theme.
    /// Colors set on individual marks or encodings, and a scale's `range` or `scheme`,
    /// apply either way; settings of `config` the theme doesn't set always apply.
    /// For example, a locked dark theme replaces a chart's `config.range.category`
    /// palette with its own. See <doc:ChartOptions> for the settings each theme sets.
    public var lockTheme: Bool
    /// The prefix for the SVG's root `id` and its generated gradient and clip
    /// path IDs, or `nil` to derive one from the source and options.
    ///
    /// Give each chart that is embedded inline in the same HTML page its own
    /// prefix. A prefix has 1 to 64 ASCII letters, digits, `-` or `_`, and
    /// starts with a letter; see ``VegaLiteOptions/isValidIDPrefix(_:)``. The
    /// derived prefix is `vega-lite-` followed by 16 hexadecimal digits.
    public var idPrefix: String?
    /// Whether lines and areas are exact or drawn as in a notebook. Defaults to `.normal`.
    ///
    /// The notebook look draws wavering lines and hatched areas on the same
    /// layout, in Noteworthy unless ``fontFamily`` names another
    /// font. Areas stay plain where hatching would harm reading, such as under
    /// light text and in heat maps.
    public var look: DiagramLook {
        get { storedLook ?? .normal }
        set { storedLook = newValue == .normal ? nil : newValue }
    }
    /// Nil for the normal look, so options encoded without a look still decode.
    private var storedLook: DiagramLook?

    private enum CodingKeys: String, CodingKey {
        case theme, fontFamily, lockTheme, idPrefix
        case storedLook = "look"
    }

    /// The largest width or height of a rendered chart, in points.
    ///
    /// A chart whose layout is larger is rejected with ``VegaLiteError/parse(_:)``.
    public static let maximumDimension: Double = 8_192

    /// Creates render options.
    /// - Parameters:
    ///   - theme: The color theme.
    ///   - fontFamily: The CSS font family, or `nil` for the system font.
    ///   - lockTheme: Whether the theme takes precedence over the chart's configuration.
    ///   - idPrefix: The SVG ID prefix, or `nil` to derive one from the input.
    public init(theme: VegaLiteTheme = .default, fontFamily: String? = nil, lockTheme: Bool = true, idPrefix: String? = nil) {
        self.theme = theme
        self.fontFamily = fontFamily
        self.lockTheme = lockTheme
        self.idPrefix = idPrefix
    }

    /// Returns whether a string can be used as ``idPrefix``.
    ///
    /// A valid prefix has 1 to 64 characters from `A`–`Z`, `a`–`z`, `0`–`9`,
    /// `-` and `_`, and starts with a letter.
    /// - Parameter prefix: The candidate prefix.
    /// - Returns: `true` if the renderer accepts the prefix.
    public static func isValidIDPrefix(_ prefix: String) -> Bool {
        let scalars = prefix.unicodeScalars
        guard (1...64).contains(scalars.count), let first = scalars.first, first.isASCII,
              CharacterSet.letters.contains(first) else { return false }
        return scalars.allSatisfy { $0.isASCII && (CharacterSet.alphanumerics.contains($0) || $0 == "-" || $0 == "_") }
    }

    /// The system font stack used when ``fontFamily`` is `nil`.
    static let systemFontFamily = #"-apple-system, "Helvetica Neue", Helvetica, Arial, sans-serif"#
    /// The font stack of the notebook look when ``fontFamily`` is `nil`.
    static let notebookFontFamily = "\(WebNotebook.fontFamily), sans-serif"

    /// The options without the ID prefix, in a stable textual form.
    var digest: String {
        let font = fontFamily ?? ""
        return "v1|theme=\(theme.digest)|font=\(font.utf8.count):\(font)|lock=\(lockTheme)"
            + (look == .notebook ? "|look=notebook.\(WebNotebook.version)" : "")
    }

    /// Checks every value and returns the options object for `engine.js`.
    func engineValue(for source: Data) throws -> [String: Any] {
        if let fontFamily, !VegaLiteThemeColors.isSafeFontFamily(fontFamily) {
            throw VegaLiteError.invalidOptions("Invalid font family")
        }
        var result: [String: Any] = [
            "fontFamily": fontFamily ?? (look == .notebook ? Self.notebookFontFamily : Self.systemFontFamily),
            "lockTheme": lockTheme,
            "idPrefix": try resolvedIDPrefix(for: source),
            "maximumDimension": Self.maximumDimension,
        ]
        if look == .notebook { result["look"] = look.rawValue }
        switch theme {
        case .default: result["theme"] = "default"
        case .dark: result["theme"] = "dark"
        case .custom(let colors):
            result["theme"] = "custom"
            result["colors"] = try colors.engineValue()
        }
        return result
    }

    /// The ID prefix used for `source`, after validation.
    func resolvedIDPrefix(for source: Data) throws -> String {
        if let idPrefix {
            guard Self.isValidIDPrefix(idPrefix) else {
                throw VegaLiteError.invalidOptions("Invalid ID prefix \"\(idPrefix)\": use 1 to 64 ASCII letters, digits, - or _, starting with a letter")
            }
            return idPrefix
        }
        var hasher = SHA256()
        hasher.update(data: Data(digest.utf8))
        hasher.update(data: Data([0]))
        hasher.update(data: source)
        return "vega-lite-" + hasher.finalize().prefix(8).map { String(format: "%02x", $0) }.joined()
    }
}

/// A chart color theme: a light or dark theme, or app-defined colors.
public enum VegaLiteTheme: Hashable, Sendable, Codable {
    /// Vega-Lite's default light theme with a transparent background.
    case `default`
    /// A dark theme with light text, rules and whiskers and dark grid lines, intended for a dark background.
    case dark
    /// App-defined colors on Vega-Lite's default theme.
    case custom(VegaLiteThemeColors)

    /// A stable textual digest of the theme for cache keys.
    var digest: String {
        switch self {
        case .default: "default"
        case .dark: "dark"
        case .custom(let colors): "custom:" + colors.canonicalJSON
        }
    }
}

/// Colors for an ``VegaLiteTheme/custom(_:)`` theme.
///
/// Each color is a CSS color string, such as `"#1f6feb"` or `"rgb(31, 111, 235)"`.
/// Leave a property `nil` to keep Vega-Lite's default. Values may contain letters,
/// digits, spaces and `# ( ) , . % + - /`; others are rejected with
/// ``VegaLiteError/invalidOptions(_:)``.
public struct VegaLiteThemeColors: Hashable, Sendable, Codable {
    /// The category colors, in order; the first also colors marks without a color encoding. Empty keeps Vega-Lite's palette.
    public var palette: [String]
    /// The chart background. Defaults to transparent.
    public var background: String?
    /// Titles, legends, axis labels and text marks; also rules, error bar and box plot
    /// whiskers and the interval selection brush, which Vega-Lite draws black.
    public var text: String?
    /// Axis lines and ticks.
    public var axis: String?
    /// Grid lines and the outline of the plot area.
    public var grid: String?

    /// Creates theme colors.
    /// - Parameters:
    ///   - palette: The category colors, in order.
    ///   - background: The chart background, or `nil` for transparent.
    ///   - text: The color of titles, legends and axis labels.
    ///   - axis: The color of axis lines and ticks.
    ///   - grid: The color of grid lines and the plot outline.
    public init(palette: [String] = [], background: String? = nil, text: String? = nil, axis: String? = nil, grid: String? = nil) {
        self.palette = palette
        self.background = background
        self.text = text
        self.axis = axis
        self.grid = grid
    }

    /// Whether a color uses only characters of CSS colors and refers to nothing outside the chart.
    static func isSafeColor(_ value: String) -> Bool {
        !value.isEmpty && value.count <= 100 && !ChartSource.isExternalReference(value) && value.unicodeScalars.allSatisfy { s in
            s.isASCII && (CharacterSet.alphanumerics.contains(s) || " #(),.%+-/".unicodeScalars.contains(s))
        }
    }

    /// Whether a font family list uses only letters, digits, spaces, quotes and `,.-_`.
    static func isSafeFontFamily(_ value: String) -> Bool {
        !value.isEmpty && value.count <= 200 && value.unicodeScalars.allSatisfy { s in
            s.properties.isAlphabetic || s.properties.numericType != nil || " ,.-_'\"".unicodeScalars.contains(s)
        }
    }

    /// Checks the colors and returns the object for `engine.js`.
    func engineValue() throws -> [String: Any] {
        guard palette.count <= 64 else { throw VegaLiteError.invalidOptions("A palette has at most 64 colors") }
        var result: [String: Any] = [:]
        for color in palette where !Self.isSafeColor(color) {
            throw VegaLiteError.invalidOptions("Invalid palette color \"\(color)\"")
        }
        if !palette.isEmpty { result["palette"] = palette }
        for (name, value) in [("background", background), ("text", text), ("axis", axis), ("grid", grid)] {
            guard let value else { continue }
            guard Self.isSafeColor(value) else { throw VegaLiteError.invalidOptions("Invalid \(name) color \"\(value)\"") }
            result[name] = value
        }
        return result
    }

    /// Every property in a stable order, for cache keys.
    var canonicalJSON: String {
        var object: [String: Any] = ["palette": palette]
        for (name, value) in [("background", background), ("text", text), ("axis", axis), ("grid", grid)] {
            if let value { object[name] = value }
        }
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }
}
