import NoraPluginKit
import SwiftUI

/// A quiet button with no frame of its own: a soft rounded fill shows under
/// the pointer and deepens while pressed.
public struct NoraGhostButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        GhostButton(configuration: configuration)
    }

    private struct GhostButton: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var isEnabled
        @State private var hovering = false

        var body: some View {
            configuration.label
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(fill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .opacity(isEnabled ? 1 : 0.45)
                .onHover { hovering = $0 && isEnabled }
                .animation(.easeOut(duration: 0.12), value: hovering)
                .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
        }

        private var fill: Color {
            guard isEnabled else { return .clear }
            if configuration.isPressed {
                return NoraColor.textPrimary.opacity(0.14)
            }
            return hovering ? NoraColor.textPrimary.opacity(0.08) : .clear
        }
    }
}

extension ButtonStyle where Self == NoraGhostButtonStyle {
    public static var ghost: NoraGhostButtonStyle {
        NoraGhostButtonStyle()
    }
}
