// swift-tools-version: 6.0
import CompilerPluginSupport
import PackageDescription

let package = Package(
    name: "swift-draftable-macro",
    platforms: [
        .iOS("13.0"),
        .macOS("10.15"),
        .tvOS("13.0"),
        .watchOS("6.0"),
        .visionOS("1.0"),
        .macCatalyst("13.0"),
    ],
    products: [
        .library(name: "Draftable", targets: ["Draftable"]),
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-syntax", "600.0.0"..<"700.0.0"),
    ],
    targets: [
        .macro(
            name: "DraftableMacros",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
            ]
        ),
        .target(name: "Draftable", dependencies: ["DraftableMacros"]),
        .testTarget(name: "DraftableTests", dependencies: ["Draftable"]),
    ],
    swiftLanguageModes: [.v6]
)
