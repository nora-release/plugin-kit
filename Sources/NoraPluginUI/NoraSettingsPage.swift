import NoraPluginKit
import SwiftUI

/// A settings page as Nora draws its own: a grouped form on Nora's background,
/// scrolling across the whole pane while its content keeps a readable width
/// centred in it. Put `Section`s, `Toggle`s, `Picker`s and `LabeledContent` in it.
public struct NoraSettingsPage<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        Form { content }
            .formStyle(.grouped)
            .noraSettingsPageLayout()
    }
}

extension View {
    /// Lays out a settings page that is not a form: it scrolls across the
    /// whole pane, so its scroll bar sits at the pane's edge, while its
    /// content keeps a readable width centred in the pane.
    public func noraSettingsPageLayout() -> some View {
        modifier(NoraSettingsPageLayout())
    }
}

/// The widest a settings page's content is drawn.
public enum NoraSettingsLayout {
    public static let readableWidth: CGFloat = 900

    /// Each side's margin in a pane `width` wide.
    public static func sideMargin(paneWidth width: CGFloat) -> CGFloat {
        max(0, width - readableWidth) / 2
    }
}

private struct NoraSettingsPageLayout: ViewModifier {
    func body(content: Content) -> some View {
        // The pane's width is read from what it offers, not from the page:
        // a form never reports less than its rows plus their margins, so
        // margins taken from its own width would keep it from shrinking.
        GeometryReader { pane in
            content
                .contentMargins(.horizontal, NoraSettingsLayout.sideMargin(paneWidth: pane.size.width), for: .scrollContent)
                .scrollContentBackground(.hidden)
                .background(NoraColor.background)
        }
    }
}
