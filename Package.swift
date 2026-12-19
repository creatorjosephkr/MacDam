// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "macUSB",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "macUSB", targets: ["macUSB"]),
        .library(name: "macUSBCore", targets: ["macUSBCore"])
    ],
    targets: [
        .target(
            name: "macUSBCore",
            path: "Sources/macUSBCore"
        ),
        .executableTarget(
            name: "macUSB",
            dependencies: ["macUSBCore"],
            path: "Sources/macUSB"
        ),
        .testTarget(
            name: "macUSBCoreTests",
            dependencies: ["macUSBCore"],
            path: "Tests/macUSBCoreTests"
        )
    ]
)
