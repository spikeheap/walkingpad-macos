// swift-tools-version: 6.2
import PackageDescription

// Swift 6 maximalist settings: strict memory safety plus the library-hygiene
// upcoming-feature flags (default in Swift 7). Applied to both targets.
let swiftSettings: [SwiftSetting] = [
    .strictMemorySafety(),
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("MemberImportVisibility"),
]

let package = Package(
    name: "WalkingPadKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "WalkingPadKit", targets: ["WalkingPadKit"])
    ],
    targets: [
        .target(name: "WalkingPadKit", swiftSettings: swiftSettings),
        .testTarget(
            name: "WalkingPadKitTests",
            dependencies: ["WalkingPadKit"],
            swiftSettings: swiftSettings
        ),
    ]
)
