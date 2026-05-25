// swift-tools-version: 5.9
import PackageDescription

// NOTE: This environment has Command Line Tools only (no Xcode), so `swift test`
// cannot run (its harness depends on XCTest, which ships with Xcode). Instead we
// run tests via a dedicated EXECUTABLE target that calls swift-testing's entry
// point: `swift run KeyboardAutoSwitchTests` (wired as `make test`).
// The unsafeFlags below locate the swift-testing framework, its macro plugin, and
// its interop dylib inside the Command Line Tools. unsafeFlags are acceptable here
// because this package is a leaf app, never consumed as a dependency.

let cltFrameworks = "/Library/Developer/CommandLineTools/Library/Developer/Frameworks"
let cltInteropLib = "/Library/Developer/CommandLineTools/Library/Developer/usr/lib"
let cltTestingPlugin = "/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing"

let package = Package(
    name: "KeyboardAutoSwitch",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "KeyboardAutoSwitchCore"
        ),
        .executableTarget(
            name: "KeyboardAutoSwitch",
            dependencies: ["KeyboardAutoSwitchCore"]
        ),
        .executableTarget(
            name: "KeyboardAutoSwitchTests",
            dependencies: ["KeyboardAutoSwitchCore"],
            path: "Tests/KeyboardAutoSwitchTests",
            swiftSettings: [
                .unsafeFlags([
                    "-F", cltFrameworks,
                    "-plugin-path", cltTestingPlugin
                ])
            ],
            linkerSettings: [
                .unsafeFlags([
                    "-F", cltFrameworks,
                    "-framework", "Testing",
                    "-Xlinker", "-rpath", "-Xlinker", cltFrameworks,
                    "-Xlinker", "-rpath", "-Xlinker", cltInteropLib
                ])
            ]
        )
    ]
)
