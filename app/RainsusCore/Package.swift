// swift-tools-version:6.0
import PackageDescription
let package = Package(
  name: "RainsusCore",
  platforms: [.iOS(.v17), .macOS(.v14)],
  products: [.library(name: "RainsusCore", targets: ["RainsusCore"])],
  targets: [
    .target(name: "RainsusCore", resources: [.copy("Data")]),
    .testTarget(name: "RainsusCoreTests", dependencies: ["RainsusCore"]),
  ],
  swiftLanguageModes: [.v5]
)
