// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Fonsterskift",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Fonsterskift"),
        .testTarget(name: "FonsterskiftTests", dependencies: ["Fonsterskift"])
    ]
)
