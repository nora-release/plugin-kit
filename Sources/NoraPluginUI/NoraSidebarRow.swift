// Sidebar rows adapted from PiCode. Copyright (c) 2026 hieunc229. Licensed under MIT.

import NoraPluginKit
import SwiftUI

/// The measures of a row in the window's sidebars, Nora's own and a page's.
public enum NoraSidebarMetrics {
    public static let rowFontSize: CGFloat = 14
    public static let rowHorizontalPadding: CGFloat = 12
    public static let rowVerticalPadding: CGFloat = 7
    public static let rowCornerRadius: CGFloat = 10
    public static let rowLeadingSize: CGFloat = 16
    /// Behind a row while it is hovered or selected.
    @MainActor public static var rowHighlight: Color {
        NoraColor.sidebarRowHighlight
    }
}

/// A row of a sidebar: highlighted while hovered or selected.
public struct NoraSidebarRowButton<Content: View>: View {
    var isSelected: Bool
    var foregroundStyle: AnyShapeStyle
    var horizontalPadding: CGFloat
    var contentLeadingIndent: CGFloat
    let action: () -> Void
    let content: () -> Content

    @State private var isHovered = false

    public init(
        isSelected: Bool = false,
        foregroundStyle: AnyShapeStyle? = nil,
        horizontalPadding: CGFloat = NoraSidebarMetrics.rowHorizontalPadding,
        contentLeadingIndent: CGFloat = 0,
        action: @escaping () -> Void,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.isSelected = isSelected
        self.foregroundStyle = foregroundStyle ?? AnyShapeStyle(NoraColor.textPrimary)
        self.horizontalPadding = horizontalPadding
        self.contentLeadingIndent = contentLeadingIndent
        self.action = action
        self.content = content
    }

    public var body: some View {
        Button(action: action) {
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .font(.system(size: NoraSidebarMetrics.rowFontSize, weight: .regular))
                .foregroundStyle(foregroundStyle)
                .padding(.leading, horizontalPadding + contentLeadingIndent)
                .padding(.trailing, horizontalPadding)
                .padding(.vertical, NoraSidebarMetrics.rowVerticalPadding)
                .background {
                    RoundedRectangle(cornerRadius: NoraSidebarMetrics.rowCornerRadius, style: .continuous)
                        .fill(isHovered || isSelected ? NoraSidebarMetrics.rowHighlight : .clear)
                }
                .contentShape(Rectangle())
                .onHover { isHovered = $0 }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
