// swift-tools-version: 5.6
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "BotApp",
    platforms: [.macOS(.v10_15)],
    products: [
        .executable(name: "BotApp", targets: ["BotApp"])
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-nio", from: "2.60.0"),
//        .package(url: "https://github.com/apple/swift-nio-extras.git", from: "1.20.0")
    ],
    targets: [
        .executableTarget(
            name: "BotApp",
            dependencies: [
                .product(name: "NIOCore", package: "swift-nio"),
//                .product(name: "NIOPosix", package: "swift-nio"),
                .product(name: "NIOHTTP1", package: "swift-nio"),
                .product(name: "NIOWebSocket", package: "swift-nio"),
//                .product(name: "NIOExtras", package: "swift-nio-extras")
//                .product(name: "NIOFoundationCompat", package: "swift-nio")
            ],
            path: "Sources"
        )
    ]
)
