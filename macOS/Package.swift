// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "XColumnMac",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "XColumnMac", targets: ["XColumnMac"])],
    targets: [.executableTarget(name: "XColumnMac", path: "Sources/XColumnMac")]
)
