import Observation
import SwiftUI

/// Nora telling a page that its plugin's process changed what the page
/// shows: the process called `nora.pages` `changed`, naming a topic or none.
public struct NoraProcessChange: Codable, Equatable, Sendable {
    public static let method = "plugin.changed"
    public static let maximumTopicBytes = 200

    public var topic: String

    public init(topic: String = "") {
        self.topic = topic
    }

    public func validate() throws {
        guard topic.utf8.count <= Self.maximumTopicBytes else {
            throw NoraPluginValidationError.invalid("change topic", "must be at most \(Self.maximumTopicBytes) bytes")
        }
    }
}

/// The changes Nora has told this page of, counted.
@MainActor
@Observable
public final class NoraProcessChanges {
    public static let shared = NoraProcessChanges()

    /// How many changes the page has been told of.
    public private(set) var count = 0
    /// The topic the latest one named.
    public private(set) var topic = ""

    public init() {}

    public func record(_ change: NoraProcessChange) {
        topic = change.topic
        count += 1
    }
}

extension View {
    /// Runs `action` with the topic each time the plugin's process says
    /// that what its pages show has changed; read the process again there.
    public func onNoraProcessChange(perform action: @escaping @MainActor (String) -> Void) -> some View {
        modifier(NoraProcessChangeModifier(action: action))
    }
}

private struct NoraProcessChangeModifier: ViewModifier {
    let action: @MainActor (String) -> Void
    @State private var changes = NoraProcessChanges.shared

    func body(content: Content) -> some View {
        content.onChange(of: changes.count) { _, _ in action(changes.topic) }
    }
}
