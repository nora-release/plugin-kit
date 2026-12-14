import Foundation
import Observation
import SwiftUI

/// The colours Nora draws with now. Nora sends it to a page once the page is connected, and
/// again whenever the person changes the theme or switches between light and dark, so a page
/// drawn with `NoraColor` always looks like the rest of Nora.
public struct NoraTheme: Codable, Hashable, Sendable {
    public static let method = "plugin.theme"
    public static let maximumColors = 256

    public var id: String
    public var name: String
    public var isDark: Bool
    /// Each colour by its name in `NoraColor`.
    public var colors: [String: NoraThemeColor]

    public init(id: String, name: String, isDark: Bool, colors: [String: NoraThemeColor]) {
        self.id = id
        self.name = name
        self.isDark = isDark
        self.colors = colors
    }

    public func validate() throws {
        guard !id.isEmpty, id.utf8.count <= 64, name.utf8.count <= 128 else {
            throw NoraPluginValidationError.invalid("theme", "needs an id of 1–64 bytes and a name of at most 128")
        }
        guard colors.count <= Self.maximumColors,
              colors.keys.allSatisfy({ !$0.isEmpty && $0.utf8.count <= 64 }) else {
            throw NoraPluginValidationError.invalid("theme colors", "must be at most \(Self.maximumColors), each named in 1–64 bytes")
        }
    }
}

/// One colour of a theme: sRGB with an opacity, written `#rrggbb` or `#rrggbbaa`.
public struct NoraThemeColor: Codable, Hashable, Sendable {
    public var rgb: UInt32
    public var alpha: Double

    public init(_ rgb: UInt32, alpha: Double = 1) {
        self.rgb = rgb & 0xFFFFFF
        self.alpha = min(max(alpha, 0), 1)
    }

    public var color: Color {
        Color(.sRGB, red: Double((rgb >> 16) & 0xFF) / 255, green: Double((rgb >> 8) & 0xFF) / 255,
              blue: Double(rgb & 0xFF) / 255, opacity: alpha)
    }

    public init(from decoder: any Decoder) throws {
        let text = try decoder.singleValueContainer().decode(String.self)
        let digits = text.hasPrefix("#") ? text.dropFirst() : Substring(text)
        guard digits.count == 6 || digits.count == 8, let value = UInt32(digits, radix: 16) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath,
                                                    debugDescription: "A theme colour is #rrggbb or #rrggbbaa."))
        }
        self = digits.count == 6 ? NoraThemeColor(value) : NoraThemeColor(value >> 8, alpha: Double(value & 0xFF) / 255)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        let alphaByte = UInt32((alpha * 255).rounded())
        try container.encode("#" + String(format: "%06x%02x", rgb, alphaByte))
    }
}

/// The theme Nora sent last; views that read a `NoraColor` draw again when it changes.
@MainActor
@Observable
public final class NoraThemeStore {
    public static let shared = NoraThemeStore()

    /// `nil` until Nora sends one; `NoraColor` then falls back to the system's colours.
    public private(set) var theme: NoraTheme?

    public init(theme: NoraTheme? = nil) {
        self.theme = theme
    }

    public func update(_ theme: NoraTheme) {
        guard self.theme != theme else { return }
        self.theme = theme
    }

    /// Nora's own colours, for Nora's views drawn with these controls: they
    /// follow each window's appearance as Nora's colours do, ahead of `theme`.
    @ObservationIgnored public var provider: (@MainActor (String) -> Color?)?

    func color(_ name: String) -> Color? {
        provider?(name) ?? theme?.colors[name]?.color
    }
}

/// Nora's colours by name, for a page to draw with as Nora's own views do.
@MainActor
public enum NoraColor {
    /// The colour Nora's theme calls `name`, else `fallback`.
    public static func named(_ name: String, fallback: Color) -> Color {
        NoraThemeStore.shared.color(name) ?? fallback
    }

    // Text, from the strongest to the faintest, and the line between rows.
    public static var textPrimary: Color { named("textPrimary", fallback: .primary) }
    public static var textSecondary: Color { named("textSecondary", fallback: .secondary) }
    public static var textTertiary: Color { named("textTertiary", fallback: Color(nsColor: .tertiaryLabelColor)) }
    public static var textQuaternary: Color { named("textQuaternary", fallback: Color(nsColor: .quaternaryLabelColor)) }
    public static var textPlaceholder: Color { named("textPlaceholder", fallback: Color(nsColor: .placeholderTextColor)) }
    public static var separator: Color { named("separator", fallback: Color(nsColor: .separatorColor)) }

    // The accent, a selection, and text laid on the accent.
    public static var accent: Color { named("accent", fallback: .accentColor) }
    public static var selection: Color { named("selection", fallback: Color(nsColor: .selectedContentBackgroundColor)) }
    public static var onAccent: Color { named("onAccent", fallback: .white) }
    /// The foreground's own ink, for washes and hairlines laid at an opacity.
    public static var ink: Color { named("ink", fallback: .primary) }

    // Where a page sits: behind a sidebar panel or a settings page, and a settings section.
    public static var background: Color { named("background", fallback: Color(nsColor: .windowBackgroundColor)) }
    public static var sidebarRowHighlight: Color { named("sidebarRowHighlight", fallback: Color(nsColor: .quaternaryLabelColor)) }
    public static var panel: Color { named("panel", fallback: Color(nsColor: .windowBackgroundColor)) }
    public static var formSection: Color { named("formSection", fallback: Color(nsColor: .controlBackgroundColor)) }
    public static var cardStroke: Color { named("cardStroke", fallback: Color(nsColor: .separatorColor)) }
    public static var textBackground: Color { named("textBackground", fallback: Color(nsColor: .textBackgroundColor)) }

    // Controls and content.
    public static var surface: Color { named("surface", fallback: Color(nsColor: .controlBackgroundColor)) }
    public static var controlBackground: Color { named("controlBackground", fallback: Color(nsColor: .controlColor)) }
    public static var controlHover: Color { named("controlHover", fallback: Color(nsColor: .controlColor)) }
    public static var controlActive: Color { named("controlActive", fallback: Color(nsColor: .controlColor)) }
    public static var border: Color { named("border", fallback: Color(nsColor: .separatorColor)) }
    public static var strongBorder: Color { named("strongBorder", fallback: Color(nsColor: .gridColor)) }
    public static var divider: Color { named("divider", fallback: Color(nsColor: .separatorColor)) }
    public static var primary: Color { named("primary", fallback: .accentColor) }
    public static var primaryHover: Color { named("primaryHover", fallback: .accentColor) }
    public static var primaryText: Color { named("primaryText", fallback: .white) }

    // What a status means.
    public static var success: Color { named("success", fallback: .green) }
    public static var warning: Color { named("warning", fallback: .orange) }
    public static var error: Color { named("error", fallback: .red) }
    public static var link: Color { named("link", fallback: .blue) }
    public static var focusRing: Color { named("focusRing", fallback: Color(nsColor: .keyboardFocusIndicatorColor)) }

    // The hues, for labels, charts and icons.
    public static var red: Color { named("red", fallback: .red) }
    public static var orange: Color { named("orange", fallback: .orange) }
    public static var yellow: Color { named("yellow", fallback: .yellow) }
    public static var green: Color { named("green", fallback: .green) }
    public static var mint: Color { named("mint", fallback: .mint) }
    public static var teal: Color { named("teal", fallback: .teal) }
    public static var cyan: Color { named("cyan", fallback: .cyan) }
    public static var blue: Color { named("blue", fallback: .blue) }
    public static var indigo: Color { named("indigo", fallback: .indigo) }
    public static var purple: Color { named("purple", fallback: .purple) }
    public static var pink: Color { named("pink", fallback: .pink) }
    public static var brown: Color { named("brown", fallback: .brown) }
    public static var gray: Color { named("gray", fallback: .gray) }
}

extension View {
    /// Draws the page in Nora's appearance and accent; put it once around each page.
    public func noraTheme() -> some View {
        modifier(NoraThemeModifier())
    }
}

private struct NoraThemeModifier: ViewModifier {
    @Environment(\.colorScheme) private var systemScheme

    func body(content: Content) -> some View {
        let theme = NoraThemeStore.shared.theme
        content
            .environment(\.colorScheme, theme.map { $0.isDark ? .dark : .light } ?? systemScheme)
            .tint(NoraColor.accent)
            .foregroundStyle(NoraColor.textPrimary)
    }
}
