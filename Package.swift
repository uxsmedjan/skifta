// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Skifta",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Skifta"),
        .testTarget(name: "SkiftaTests", dependencies: ["Skifta"])
    ]
)
