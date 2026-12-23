// swift-tools-version: 5.9
import PackageDescription

// Exercise the platform-independent configuration code without requiring
// the AppKit/SwiftUI application or Xcode.
let package = Package(
    name: "SCTConfigTests",
    products: [],
    dependencies: [
        .package(url: "https://github.com/jpsim/Yams.git", exact: "5.4.0")
    ],
    targets: [
        .target(name: "RimeYAML", dependencies: ["Yams"], path: "SCT/RimeYAML"),
        .testTarget(name: "RimeYAMLTests", dependencies: ["RimeYAML", "Yams"], path: "Tests/RimeYAMLTests")
    ]
)
