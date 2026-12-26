// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Dobra", platforms: [.iOS(.v18), .macOS(.v14)],
    targets: [
        .target(name: "Dobra", path: "Core"),
        .testTarget(name: "DobraTests", dependencies: ["Dobra"], path: "Tests"),
    ])
