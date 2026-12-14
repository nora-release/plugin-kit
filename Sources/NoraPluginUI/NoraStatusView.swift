import NoraPluginKit
import SwiftUI

/// A line of status in place of a panel's content, such as while it loads,
/// when it failed, or when there is nothing to show.
public struct NoraStatusView<Icon: View>: View {
    let text: String
    let icon: Icon

    public init(text: String, @ViewBuilder icon: () -> Icon) {
        self.text = text
        self.icon = icon()
    }

    public var body: some View {
        HStack(spacing: 8) {
            icon
                .frame(width: 16, height: 16)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(NoraColor.textSecondary)
                .lineLimit(3)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 16)
    }
}

public extension NoraStatusView where Icon == AnyView {
    /// A status that is still loading.
    static func loading(_ text: String) -> NoraStatusView {
        NoraStatusView(text: text) {
            AnyView(
                ProgressView()
                    .controlSize(.small)
                    .scaleEffect(0.7)
                    .frame(width: 16, height: 16)
            )
        }
    }
}

public extension NoraStatusView where Icon == EmptyView {
    /// A status with no icon, such as a panel with nothing in it.
    init(_ text: String) {
        self.init(text: text) { EmptyView() }
    }
}
