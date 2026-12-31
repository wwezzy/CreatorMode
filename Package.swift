// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "CreatorCore", platforms: [.iOS(.v17), .macOS(.v13)],
    targets: [
        .target(name: "CreatorCore", path: "Core"),
        .testTarget(name: "CreatorTests", dependencies: ["CreatorCore"], path: "Tests")
    ])
