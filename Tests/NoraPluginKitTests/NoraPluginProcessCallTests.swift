import Foundation
import Testing
@testable import NoraPluginKit

@Suite("A page asking its plugin's process")
struct NoraPluginProcessCallTests {
    private struct Query: Codable, Sendable, Equatable {
        var done: Bool
    }

    @Test("The call names the host method, the process method and its arguments")
    func request() throws {
        let request = try NoraPluginProcessCall(method: "list", arguments: Query(done: false)).request()
        #expect(request.method == "plugin.call")
        let parameters = try JSONSerialization.jsonObject(with: Data(request.parametersJSON.utf8)) as? [String: Any]
        #expect(parameters?["method"] as? String == "list")
        #expect(parameters?["arguments"] as? [String: Bool] == ["done": false])
        #expect(try NoraPluginWire.decodeRequest(NoraPluginWire.encode(request)) == request)
    }

    @Test("A method that takes nothing sends an empty object")
    func noArguments() throws {
        let request = try NoraPluginProcessCall(method: "count", arguments: NoraPluginNoArguments()).request()
        let parameters = try JSONSerialization.jsonObject(with: Data(request.parametersJSON.utf8)) as? [String: Any]
        #expect((parameters?["arguments"] as? [String: Any])?.isEmpty == true)
    }
}
