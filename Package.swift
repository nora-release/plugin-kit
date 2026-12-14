// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "plugin-kit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "NoraPluginKit", targets: ["NoraPluginKit"]),
        .library(name: "NoraPluginUI", targets: ["NoraPluginUI"]),
        .executable(name: "NoraPluginExample", targets: ["NoraPluginExample"]),
        .executable(name: "NoraPluginExampleHost", targets: ["NoraPluginExampleHost"]),
        .executable(name: "NoraPluginSmokeHost", targets: ["NoraPluginSmokeHost"]),
        .executable(name: "NoraPluginShell", targets: ["NoraPluginShell"]),
        .executable(name: "NoraTodoPages", targets: ["NoraTodoPages"]),
    ],
    targets: [
        .target(name: "NoraPluginKit"),
        // Nora's own controls, which Nora's settings pages and every plugin's pages draw with alike.
        .target(name: "NoraPluginUI", dependencies: ["NoraPluginKit"]),
        // Foundation initializes ExtensionKit before dispatching to the Swift @main entry.
        .executableTarget(name: "NoraPluginExample", dependencies: ["NoraPluginKit"], path: "Examples/NativePlugin",
                          swiftSettings: [.unsafeFlags(["-application-extension"])],
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-application_extension", "-Xlinker", "-e", "-Xlinker", "_NSExtensionMain"])]),
        .executableTarget(name: "NoraPluginExampleHost", path: "Examples/ContainingApp"),
        .executableTarget(name: "NoraPluginShell"),
        .executableTarget(name: "NoraTodoPages", dependencies: ["NoraPluginKit", "NoraPluginUI"], path: "Examples/Todo/pages",
                          swiftSettings: [.unsafeFlags(["-application-extension"])],
                          linkerSettings: [.linkedFramework("AppKit"),
                                           .unsafeFlags(["-Xlinker", "-application_extension", "-Xlinker", "-e", "-Xlinker", "_NSExtensionMain"])]),
        .executableTarget(name: "NoraPluginSmokeHost", dependencies: ["NoraPluginKit"], path: "Examples/SmokeHost"),
        .testTarget(name: "NoraPluginKitTests", dependencies: ["NoraPluginKit"]),
        .testTarget(name: "NoraPluginUITests", dependencies: ["NoraPluginUI"]),
    ],
    swiftLanguageModes: [.v6]
)
