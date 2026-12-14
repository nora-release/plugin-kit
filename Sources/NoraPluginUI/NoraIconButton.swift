import NoraPluginKit
import SwiftUI

public enum NoraIconButtonMetrics {
    public static let compactButtonSize: CGFloat = 24
    public static let compactIconSize: CGFloat = 12
    public static let hoverOpacity = 0.075
    public static let roundedCornerRadius: CGFloat = 6
    public static let animationDuration = 0.12
}

public enum NoraIconButtonBackgroundShape: Sendable {
    case circle
    case roundedRectangle(cornerRadius: CGFloat)
}

/// A small button that is only an icon, as in a panel's toolbar: a soft fill
/// shows under the pointer.
public struct NoraIconButton<Icon: View>: View {
    let accessibilityIdentifier: String?
    let accessibilityLabel: String
    let help: String
    let isDisabled: Bool
    let action: () -> Void
    let buttonSize: CGFloat
    let hoverBackgroundSize: CGFloat
    let hoverOpacity: Double
    let backgroundShape: NoraIconButtonBackgroundShape

    private let icon: Icon
    @State private var isHovered = false

    public init(
        accessibilityIdentifier: String? = nil,
        accessibilityLabel: String,
        help: String? = nil,
        isDisabled: Bool = false,
        action: @escaping () -> Void,
        buttonSize: CGFloat = NoraIconButtonMetrics.compactButtonSize,
        hoverBackgroundSize: CGFloat? = nil,
        hoverOpacity: Double = NoraIconButtonMetrics.hoverOpacity,
        backgroundShape: NoraIconButtonBackgroundShape = .roundedRectangle(
            cornerRadius: NoraIconButtonMetrics.roundedCornerRadius
        ),
        @ViewBuilder icon: () -> Icon
    ) {
        self.accessibilityIdentifier = accessibilityIdentifier
        self.accessibilityLabel = accessibilityLabel
        self.help = help ?? accessibilityLabel
        self.isDisabled = isDisabled
        self.action = action
        self.buttonSize = buttonSize
        self.hoverBackgroundSize = hoverBackgroundSize ?? buttonSize
        self.hoverOpacity = hoverOpacity
        self.backgroundShape = backgroundShape
        self.icon = icon()
    }

    public var body: some View {
        Button(action: action) {
            icon
                .frame(width: buttonSize, height: buttonSize)
                .background { hoverBackground }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .onHover { isHovered = $0 }
        .animation(.easeInOut(duration: NoraIconButtonMetrics.animationDuration), value: isHovered)
        .help(help)
        .accessibilityLabel(accessibilityLabel)
        .modifier(OptionalAccessibilityIdentifier(identifier: accessibilityIdentifier))
    }

    @ViewBuilder
    private var hoverBackground: some View {
        let fill = NoraColor.textPrimary.opacity(isHovered && !isDisabled ? hoverOpacity : 0)
        switch backgroundShape {
        case .circle:
            Circle()
                .fill(fill)
                .frame(width: hoverBackgroundSize, height: hoverBackgroundSize)
        case let .roundedRectangle(cornerRadius):
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(fill)
                .frame(width: hoverBackgroundSize, height: hoverBackgroundSize)
        }
    }
}

private struct OptionalAccessibilityIdentifier: ViewModifier {
    let identifier: String?

    func body(content: Content) -> some View {
        if let identifier {
            content.accessibilityIdentifier(identifier)
        } else {
            content
        }
    }
}
