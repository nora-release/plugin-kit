import Testing
@testable import NoraPluginKit

@Suite("A process telling its pages of a change")
struct NoraProcessChangeTests {
    @Test("A topic is held to its length")
    func topic() throws {
        try NoraProcessChange(topic: "items").validate()
        #expect(throws: NoraPluginValidationError.self) {
            try NoraProcessChange(topic: String(repeating: "x", count: 201)).validate()
        }
    }

    @MainActor
    @Test("Each change is counted with the topic it named")
    func counted() {
        let changes = NoraProcessChanges()
        changes.record(NoraProcessChange(topic: "items"))
        changes.record(NoraProcessChange())
        #expect(changes.count == 2)
        #expect(changes.topic == "")
    }
}
