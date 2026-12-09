// swift-tools-version:5.9
// This file tells Swift how to build the project.
//
// The project is split into two parts:
//   - NetWorthCore: the "brain" (data models and calculations). No UI code,
//     so it can be tested on its own and reused later by an iPhone app.
//   - NetWorth: the Mac app (screens only). It uses NetWorthCore.
import PackageDescription

let package = Package(
    name: "NetWorth",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "NetWorth", targets: ["NetWorth"]),
        .library(name: "NetWorthCore", targets: ["NetWorthCore"]),
    ],
    targets: [
        .target(name: "NetWorthCore", path: "Sources/NetWorthCore"),
        .executableTarget(
            name: "NetWorth",
            dependencies: ["NetWorthCore"],
            path: "Sources/NetWorth"
        ),
        .testTarget(
            name: "NetWorthCoreTests",
            dependencies: ["NetWorthCore"],
            path: "Tests/NetWorthCoreTests"
        ),
    ]
)
