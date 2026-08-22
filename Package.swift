// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "K380Fn",
    platforms: [
        .macOS(.v13)
    ],
    targets: [
        .executableTarget(
            name: "K380Fn",
            path: "Sources/K380Fn",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("IOKit"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("UserNotifications")
            ]
        )
    ]
)
