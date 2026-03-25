// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "GreenSwift",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "green-swift", targets: ["green-swift"]),
        .library(name: "GreenSwiftRules", targets: ["GreenSwiftRules"]),
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-syntax.git", from: "600.0.1"),
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.5.0"),
    ],
    targets: [
        .executableTarget(
            name: "green-swift",
            dependencies: [
                "GreenSwiftRules",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ]
        ),
        .target(
            name: "GreenSwiftRules",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftParser", package: "swift-syntax"),
            ]
        ),
        .testTarget(
            name: "GreenSwiftRulesTests",
            dependencies: ["GreenSwiftRules"]
        ),
    ]
)
