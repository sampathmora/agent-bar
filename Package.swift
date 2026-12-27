// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Lookout",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "LookoutCore", targets: ["LookoutCore"]),
        .executable(name: "Lookout", targets: ["Lookout"]),
        .executable(name: "agent-bridge", targets: ["AgentBridge"])
    ],
    targets: [
        .target(
            name: "LookoutCore",
            path: "Sources/LookoutCore",
            swiftSettings: [
                .unsafeFlags(["-warnings-as-errors"])
            ]
        ),
        .executableTarget(
            name: "Lookout",
            dependencies: ["LookoutCore"],
            path: "Sources/Lookout",
            exclude: ["Info.plist"],
            swiftSettings: [
                .unsafeFlags(["-warnings-as-errors"])
            ],
            linkerSettings: [
                .linkedFramework("SwiftUI"),
                .linkedFramework("AppKit"),
                .linkedFramework("UserNotifications"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .executableTarget(
            name: "AgentBridge",
            dependencies: ["LookoutCore"],
            path: "Sources/AgentBridge",
            swiftSettings: [
                .unsafeFlags(["-warnings-as-errors"])
            ]
        ),
        .testTarget(
            name: "LookoutCoreTests",
            dependencies: ["LookoutCore"],
            path: "Tests/LookoutCoreTests",
            swiftSettings: [
                .unsafeFlags(["-warnings-as-errors"])
            ]
        )
    ]
)
