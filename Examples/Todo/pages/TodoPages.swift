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
            TodoListView(model: model)
                .noraTheme()
                .onNoraProcessChange { _ in Task { await model.reload() } }
        }, onConnection: { service.accept(connection: $0) })
        PrimitiveAppExtensionScene(id: TodoPages.settingsPanel, content: {
            TodoSettingsView(model: model)
                .noraTheme()
                .onNoraProcessChange { _ in Task { await model.reload() } }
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

    private var canAdd: Bool {
        !model.draft.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                TextField("Add a to-do", text: $model.draft)
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.leading)
                    .onSubmit { Task { await model.add() } }
                NoraIconButton(accessibilityLabel: "Add", isDisabled: !canAdd, action: { Task { await model.add() } }) {
                    Image(systemName: "plus")
                        .font(.system(size: NoraIconButtonMetrics.compactIconSize, weight: .medium))
                        .foregroundStyle(canAdd ? NoraColor.textPrimary : NoraColor.textTertiary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            content
        }
        .background(NoraColor.background)
        .frame(minWidth: 240, minHeight: 240)
    }

    @ViewBuilder
    private var content: some View {
        if let problem = model.problem {
            NoraStatusView(problem)
        } else if model.items.isEmpty {
            NoraStatusView("Nothing to do")
        } else {
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(model.items) { item in
                        row(item)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.bottom, 8)
            }
        }
    }

    private func row(_ item: TodoItem) -> some View {
        NoraSidebarRowButton(action: { Task { await model.toggle(item) } }) {
            HStack(spacing: 8) {
                Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 13))
                    .foregroundStyle(item.done ? NoraColor.accent : NoraColor.textTertiary)
                    .frame(width: NoraSidebarMetrics.rowLeadingSize)
                Text(item.title)
                    .lineLimit(1)
                    .strikethrough(item.done)
                    .foregroundStyle(item.done ? NoraColor.textTertiary : NoraColor.textPrimary)
            }
        }
        .contextMenu {
            Button("Delete", role: .destructive) { Task { await model.remove(item) } }
        }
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
