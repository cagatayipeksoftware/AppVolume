// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "AppVolume",
    platforms: [.macOS(.v15)],
    products: [.library(name: "AppVolumeCore", targets: ["AppVolumeCore"])],
    targets: [
        .target(name: "AppVolumeCore"),
        .executableTarget(name: "AppVolume", dependencies: ["AppVolumeCore"]),
        .testTarget(name: "AppVolumeCoreTests", dependencies: ["AppVolumeCore"]),
    ],
    swiftLanguageModes: [.v5]
)
