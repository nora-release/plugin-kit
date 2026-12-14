import Foundation

/// What a page of a plugin installed as a `.na` package sends to ask the
/// plugin's own process: the method of the service named after the plugin,
/// and its arguments. Nora sends it to that plugin's process and to no other.
public struct NoraPluginProcessCall<Arguments: Encodable & Sendable>: Encodable, Sendable {
    public static var hostMethod: String { "plugin.call" }

    public var method: String
    public var arguments: Arguments

    public init(method: String, arguments: Arguments) {
        self.method = method
        self.arguments = arguments
    }

    public func request() throws -> NoraPluginRequest {
        try NoraPluginRequest(method: Self.hostMethod, parameters: self)
    }
}

/// Arguments for a method that takes none.
public struct NoraPluginNoArguments: Codable, Sendable, Equatable {
    public init() {}
}

public extension NoraPluginHostClient {
    /// Asks the plugin's own process: `method` of the service named after
    /// the plugin, answered as `Result`. Fails while the process is off.
    func callProcess<Arguments: Encodable & Sendable, Result: Decodable & Sendable>(
        _ method: String, arguments: Arguments, as resultType: Result.Type = Result.self,
        timeout: Duration = .seconds(30)
    ) async throws -> Result {
        let response = try await request(NoraPluginProcessCall(method: method, arguments: arguments).request(), timeout: timeout)
        if let error = response.error { throw NoraPluginConnectionError.host(error) }
        return try response.result(as: resultType)
    }

    func callProcess<Result: Decodable & Sendable>(
        _ method: String, as resultType: Result.Type = Result.self, timeout: Duration = .seconds(30)
    ) async throws -> Result {
        try await callProcess(method, arguments: NoraPluginNoArguments(), as: resultType, timeout: timeout)
    }
}
