// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "DreamCoSwiftPlatform",
    products: [.library(name: "DreamCoSwiftPlatform", targets: ["DreamCoSwiftPlatform"])],
    targets: [
        .target(name: "DreamCoSwiftPlatform"),
        .testTarget(name: "DreamCoSwiftPlatformTests", dependencies: ["DreamCoSwiftPlatform"])
    ]
)
