// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "FlyMeAssistant",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "FlyMeAssistant", targets: ["FlyMeAssistant"])
    ],
    targets: [
        .executableTarget(
            name: "FlyMeAssistant",
            path: "Sources"
        ),
        .testTarget(
            name: "FlyMeAssistantTests",
            dependencies: ["FlyMeAssistant"],
            path: "Tests"
        )
    ]
)
