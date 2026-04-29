// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "OWCESwiftPort",
    platforms: [
        .iOS(.v17),
        .watchOS(.v10),
        .macOS(.v14)
    ],
    products: [
        .library(name: "OWCECore", targets: ["OWCECore"]),
        .library(name: "OWCEBluetooth", targets: ["OWCEBluetooth"]),
        .executable(name: "owce-ride-log", targets: ["OWCERideLogTool"])
    ],
    targets: [
        .target(name: "OWCECore"),
        .target(name: "OWCEBluetooth", dependencies: ["OWCECore"]),
        .executableTarget(name: "OWCERideLogTool", dependencies: ["OWCECore"]),
        .testTarget(name: "OWCECoreTests", dependencies: ["OWCECore"])
    ]
)
