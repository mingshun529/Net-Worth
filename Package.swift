// swift-tools-version:5.9
// This file tells Swift how to build the app: its name, the minimum macOS
// version, and where the source code lives.
import PackageDescription

let package = Package(
    name: "NetWorth",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "NetWorth", path: "Sources/NetWorth")
    ]
)
