// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ChromaticFlasher",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "ChromaticFlasher", targets: ["ChromaticFlasher"])],
    targets: [.executableTarget(name: "ChromaticFlasher")]
)
