// swift-tools-version: 5.9
import PackageDescription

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
        .testTarget(
            name: "KeyboardAutoSwitchTests",
            dependencies: ["KeyboardAutoSwitchCore"],
            swiftSettings: [
                .unsafeFlags([
                    "-F", "/Library/Developer/CommandLineTools/Library/Developer/Frameworks",
                    "-plugin-path", "/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing"
                ])
            ],
            linkerSettings: [
                .unsafeFlags([
                    "-F", "/Library/Developer/CommandLineTools/Library/Developer/Frameworks",
                    "-framework", "Testing",
                    "-Xlinker", "-rpath",
                    "-Xlinker", "/Library/Developer/CommandLineTools/Library/Developer/Frameworks",
                    "-Xlinker", "-rpath",
                    "-Xlinker", "/Library/Developer/CommandLineTools/Library/Developer/usr/lib"
                ])
            ]
        )
    ]
)
