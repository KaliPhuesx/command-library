// swift-tools-version:5.9
import PackageDescription
let package = Package(
    name: "CommandLibraryKit",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "CommandLibraryKit", targets: ["CommandLibraryKit"])],
    targets: [
        .target(name: "CommandLibraryKit"),
        .testTarget(name: "CommandLibraryKitTests", dependencies: ["CommandLibraryKit"]),
    ]
)
