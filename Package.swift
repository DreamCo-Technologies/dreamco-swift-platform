// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "DreamCoSwiftPlatform",
    platforms: [.macOS(.v13), .iOS(.v16)],
    products: [.library(name: "DreamCoSwiftPlatform", targets: ["DreamCoSwiftPlatform"])],
    targets: [
        .target(name: "DreamCoSwiftPlatform"),
        .testTarget(name: "DreamCoSwiftPlatformTests", dependencies: ["DreamCoSwiftPlatform"])
    ]
)
