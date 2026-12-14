import ExtensionFoundation
import ExtensionKit
import Foundation
import NoraPluginKit
import NoraPluginUI
import SwiftUI

/// The Todo example's pages: the list in Nora's sidebar and its settings
/// page. Both ask the plugin's own process, which keeps the list.
@main @MainActor
final class TodoPages: NSObject, AppExtension {
    static let listPanel = "com.nora.example.todo.list"
    static let settingsPanel = "com.nora.example.todo.settings"

    private let model = TodoModel()

    override required init() {
        super.init()
    }

    var configuration: AppExtensionSceneConfiguration {
        let model = model
        let service = NoraPluginService(
            handler: { request, _ in NoraPluginResponse(error: "Unknown method: \(request.method)") },
            onConnect: { host, _ in
                Task { @MainActor in
                    model.host = host
                    await model.reload()
                }
            }
        )
        return AppExtensionSceneConfiguration(
            TodoScenes(model: model, service: service),
            configuration: service
        )
    }
}

private struct TodoScenes: AppExtensionScene {
    let model: TodoModel
    let service: NoraPluginService

    @AppExtensionSceneBuilder var body: some AppExtensionScene {
        PrimitiveAppExtensionScene(id: TodoPages.listPanel, content: {
            TodoListView(model: model).noraTheme()
        }, onConnection: { service.accept(connection: $0) })
        PrimitiveAppExtensionScene(id: TodoPages.settingsPanel, content: {
            TodoSettingsView(model: model).noraTheme()
        }, onConnection: { service.accept(connection: $0) })
    }
}

struct TodoItem: Codable, Identifiable, Hashable, Sendable {
    var id: Int64
    var title: String
    var done: Bool
}

@MainActor @Observable
final class TodoModel {
    var items: [TodoItem] = []
    var draft = ""
    var problem: String?
    var host: NoraPluginHostClient?

    private struct ItemID: Codable, Sendable { var id: Int64 }
    private struct NewItem: Codable, Sendable { var title: String }
    private struct Listing: Codable, Sendable { var items: [TodoItem] }

    func reload() async {
        await perform { _ in }
    }

    func add() async {
        let title = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        await perform { host in
            _ = try await host.callProcess("add", arguments: NewItem(title: title), as: TodoItem.self)
            self.draft = ""
        }
    }

    func toggle(_ item: TodoItem) async {
        await perform { host in _ = try await host.callProcess("toggle", arguments: ItemID(id: item.id), as: Bool.self) }
    }

    func remove(_ item: TodoItem) async {
        await perform { host in _ = try await host.callProcess("remove", arguments: ItemID(id: item.id), as: Bool.self) }
    }

    func clearDone() async {
        await perform { host in _ = try await host.callProcess("clearDone", as: Bool.self) }
    }

    /// Runs one call against the process, then reads the list again.
    private func perform(_ work: (NoraPluginHostClient) async throws -> Void) async {
        guard let host else { return }
        do {
            try await work(host)
            items = try await host.callProcess("list", as: Listing.self).items
            problem = nil
        } catch {
            problem = error.localizedDescription
        }
    }
}

private struct TodoListView: View {
    @Bindable var model: TodoModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TextField("Add a to-do", text: $model.draft)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { Task { await model.add() } }
                Button("Add") { Task { await model.add() } }
                    .disabled(model.draft.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            if let problem = model.problem {
                Text(problem).foregroundStyle(NoraColor.textSecondary)
            }
            List(model.items) { item in
                HStack {
                    Button {
                        Task { await model.toggle(item) }
                    } label: {
                        Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(item.done ? NoraColor.accent : NoraColor.textTertiary)
                    }
                    .buttonStyle(.plain)
                    Text(item.title)
                        .strikethrough(item.done)
                        .foregroundStyle(item.done ? NoraColor.textTertiary : NoraColor.textPrimary)
                }
                .listRowBackground(Color.clear)
                .contextMenu {
                    Button("Delete", role: .destructive) { Task { await model.remove(item) } }
                }
            }
            .scrollContentBackground(.hidden)
            .overlay {
                if model.items.isEmpty {
                    Text("Nothing to do").foregroundStyle(NoraColor.textSecondary)
                }
            }
        }
        .padding(12)
        .background(NoraColor.background)
        .frame(minWidth: 240, minHeight: 240)
    }
}

private struct TodoSettingsView: View {
    @Bindable var model: TodoModel

    private var doneCount: Int {
        model.items.filter(\.done).count
    }

    var body: some View {
        NoraSettingsPage {
            Section {
                LabeledContent("To-dos", value: "\(model.items.count)")
                LabeledContent("Done", value: "\(doneCount)")
            } header: {
                Text("List")
            } footer: {
                if let problem = model.problem {
                    Text(problem).foregroundStyle(NoraColor.textSecondary)
                }
            }
            Section {
                LabeledContent("Clear done to-dos") {
                    Button("Clear Done") { Task { await model.clearDone() } }
                        .disabled(doneCount == 0)
                }
            }
        }
        .frame(minWidth: 320, minHeight: 200)
    }
}
