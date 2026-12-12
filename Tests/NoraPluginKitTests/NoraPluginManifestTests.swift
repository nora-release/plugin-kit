import Foundation
import Testing
@testable import NoraPluginKit

@Suite("Native plugin manifest")
struct NoraPluginManifestTests {
    @Test("A complete manifest round trips without losing permissions or contributions")
    func roundTrip() throws {
        let manifest = fixture()
        try manifest.validate()
        #expect(try NoraPluginManifest.decode(JSONEncoder().encode(manifest)) == manifest)
    }

    @Test("The first schema and API version are defaults when absent")
    func defaultVersions() throws {
        let data = Data(#"{"id":"com.example.native","name":"Example","version":"1.0.0","summary":"Native example","publisher":"Example","extensionBundleIdentifier":"com.example.native.extension"}"#.utf8)
        let manifest = try NoraPluginManifest.decode(data)
        #expect(manifest.schemaVersion == 1)
        #expect(manifest.apiVersion == 1)
        #expect(manifest.permissions.isEmpty)
    }

    @Test("Semantic version syntax is strict", arguments: ["1", "v1.2.3", "01.2.3", "1.2.3-01", "1.2.3-", "1.2.3+", "1.2.3\n"])
    func rejectsVersions(_ version: String) {
        #expect(throws: NoraPluginValidationError.self) { try fixture(version: version).validate() }
    }

    @Test("Semantic version prereleases and build labels are accepted", arguments: ["0.0.0", "1.2.3", "1.2.3-0", "1.2.3-alpha.1+build.001"])
    func acceptsVersions(_ version: String) throws {
        try fixture(version: version).validate()
    }

    @Test("Shipped skill folders round trip and are absent from older manifests")
    func skills() throws {
        let manifest = fixture(skills: ["skills/github", "skills/review"])
        try manifest.validate()
        #expect(try NoraPluginManifest.decode(JSONEncoder().encode(manifest)).skills == ["skills/github", "skills/review"])
        #expect(fixture().skills.isEmpty)
    }

    @Test("Skill folders stay inside Contents/Resources and are unique",
          arguments: [["/skills/github"], ["../skills"], ["skills/../github"], ["Contents/Resources/skills"], ["skills", "skills"], [""]])
    func rejectsSkills(_ skills: [String]) {
        #expect(throws: NoraPluginValidationError.self) { try fixture(skills: skills).validate() }
    }

    @Test("A plugin ships at most 32 skill folders")
    func skillLimit() {
        #expect(throws: NoraPluginValidationError.self) {
            try fixture(skills: (0 ... 32).map { "skills/skill-\($0)" }).validate()
        }
    }

    @Test("Contribution identifiers cannot claim another plugin namespace")
    func namespace() {
        #expect(throws: NoraPluginValidationError.self) {
            try fixture(panelID: "com.example.native-other.panel").validate()
        }
    }

    @Test("Panels and commands cannot reuse the same identifier")
    func duplicateContributions() {
        #expect(throws: NoraPluginValidationError.self) {
            try fixture(panelID: "com.example.native.echo").validate()
        }
    }

    @Test("Command parameters require an object schema", arguments: ["[]", "true", "{}", #"{"type":"array"}"#, "not JSON"])
    func rejectsSchemas(_ schema: String) {
        #expect(throws: NoraPluginValidationError.self) { try fixture(schema: schema).validate() }
    }

    @Test("Oversized command schemas are rejected before parsing")
    func schemaLimit() {
        let schema = #"{"type":"object","description":""# + String(repeating: "x", count: 65_536) + #""}"#
        #expect(throws: NoraPluginValidationError.self) { try fixture(schema: schema).validate() }
    }

    @Test("Only implemented permissions can be decoded")
    func unknownPermission() {
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(NoraPluginPermission.self, from: Data(#""filesystem""#.utf8))
        }
    }

    @Test("An oversized manifest is rejected before decoding")
    func manifestLimit() {
        #expect(throws: NoraPluginValidationError.self) {
            try NoraPluginManifest.decode(Data(repeating: 0x20, count: NoraPluginManifest.maximumManifestBytes + 1))
        }
    }

    @Test("Native manifests reject script-era fields even when null", arguments: [
        #""runtime":"script""#, #""runtime":"nativeExtension""#, #""runtime":null"#,
        #""entryPoint":"plugin.js""#, #""entryPoint":null"#,
    ])
    func rejectsNonNativeFields(_ field: String) throws {
        let data = try JSONEncoder().encode(fixture())
        let json = String(decoding: data, as: UTF8.self)
        let changed = Data((String(json.dropLast()) + "," + field + "}").utf8)
        #expect(throws: NoraPluginValidationError.self) { try NoraPluginManifest.decode(changed) }
    }

    @Test("Only the native manifest schema and API version are accepted", arguments: [(2, 1), (1, 2), (0, 1)])
    func rejectsVersions(_ versions: (Int, Int)) throws {
        var value = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(fixture())) as? [String: Any])
        value["schemaVersion"] = versions.0
        value["apiVersion"] = versions.1
        let data = try JSONSerialization.data(withJSONObject: value)
        #expect(throws: NoraPluginValidationError.self) { try NoraPluginManifest.decode(data) }
    }

    @Test("Native capabilities retain a bounded exact host allowlist")
    func nativeCapabilities() throws {
        func capable(_ domains: [String], permissions: [NoraPluginPermission] = NoraPluginPermission.allCases) -> NoraPluginManifest {
            NoraPluginManifest(id: "com.example.native", name: "Native", version: "1.0.0", summary: "Native capabilities",
                               publisher: "Example", extensionBundleIdentifier: "com.example.native.extension",
                               permissions: permissions, networkDomains: domains)
        }
        let valid = capable(["api.github.com", "github.com"])
        #expect(try NoraPluginManifest.decode(JSONEncoder().encode(valid)) == valid)
        for domains in [["*.github.com"], ["https://github.com"], ["GitHub.com"], ["github.com:443"], ["github.com\n"], ["github.com", "github.com"]] {
            #expect(throws: NoraPluginValidationError.self) { try capable(domains).validate() }
        }
        #expect(throws: NoraPluginValidationError.self) { try capable(["github.com"], permissions: [.chat]).validate() }
    }

    @Test("A panel is a navigation page at the default order unless it says otherwise")
    func panelPlacementDefaults() throws {
        let page = try JSONDecoder().decode(NoraPluginPanel.self, from: Data(#"{"id":"com.example.native.panel","title":"Example","systemImage":"puzzlepiece"}"#.utf8))
        #expect(page.placement == .navigation)
        #expect(page.order == NoraPluginPanel.defaultOrder)

        let settings = try JSONDecoder().decode(NoraPluginPanel.self, from: Data(#"{"id":"com.example.native.panel","title":"Example","systemImage":"puzzlepiece","placement":"settings"}"#.utf8))
        #expect(settings.placement == .settings)

        let sidebar = try JSONDecoder().decode(NoraPluginPanel.self, from: Data(#"{"id":"com.example.native.panel","title":"Example","systemImage":"puzzlepiece","placement":"sidebar","order":250}"#.utf8))
        #expect(sidebar.placement == .sidebar)
        #expect(sidebar.order == 250)
        #expect(try JSONDecoder().decode(NoraPluginPanel.self, from: JSONEncoder().encode(sidebar)) == sidebar)

        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(NoraPluginPanel.self, from: Data(#"{"id":"com.example.native.panel","title":"Example","systemImage":"puzzlepiece","placement":"window"}"#.utf8))
        }
    }

    @Test("A panel's order stays within the dock's range", arguments: [-1, 10001])
    func rejectsPanelOrder(_ order: Int) {
        let manifest = fixture(panels: [NoraPluginPanel(id: "com.example.native.panel", title: "Example", systemImage: "puzzlepiece", placement: .sidebar, order: order)])
        #expect(throws: NoraPluginValidationError.self) { try manifest.validate() }
    }

    private func fixture(version: String = "1.0.0", panelID: String = "com.example.native.panel", schema: String = #"{"type":"object","properties":{"text":{"type":"string"}}}"#, skills: [String] = [], panels: [NoraPluginPanel]? = nil) -> NoraPluginManifest {
        NoraPluginManifest(id: "com.example.native", name: "Example", version: version,
                           summary: "Native example", publisher: "Example",
                           extensionBundleIdentifier: "com.example.native.extension", permissions: [.hostInfo],
                           panels: panels ?? [NoraPluginPanel(id: panelID, title: "Example", systemImage: "puzzlepiece.extension", placement: .sidebar, order: 500)],
                           commands: [NoraPluginCommand(id: "com.example.native.echo", title: "Echo", description: "Returns text", inputSchemaJSON: schema, readOnly: true)],
                           skills: skills)
    }
}
