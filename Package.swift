// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PortMaster",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "portmaster", targets: ["portmaster"])
    ],
    dependencies: [
        .package(url: "https://github.com/migueldeicaza/SwiftTerm.git", from: "1.0.0"),
    ],
    targets: [
        .target(
            name: "PortMasterCore",
            dependencies: []
        ),
        .target(
            name: "PortMasterNet",
            dependencies: [
                "PortMasterCore",
            ]
        ),
        .target(
            name: "PortMasterUI",
            dependencies: [
                "PortMasterCore",
                "PortMasterNet",
                .product(name: "SwiftTerm", package: "SwiftTerm"),
            ]
        ),
        .executableTarget(
            name: "portmaster",
            dependencies: [
                "PortMasterUI",
            ]
        ),
    ]
)
