// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "ControlCore",
    products: [.library(name: "ControlCore", targets: ["ControlCore"])],
    targets: [
        .target(name: "ControlCore"),
        .testTarget(name: "ControlCoreTests", dependencies: ["ControlCore"])
    ]
)
