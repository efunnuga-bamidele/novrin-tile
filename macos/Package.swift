// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "novrin-tile",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "../../novrin-kit")],
    targets: [
        .target(name: "TileCore", dependencies: [.product(name: "NovrinKit", package: "novrin-kit")]),
        .executableTarget(name: "NovrinTile", dependencies: [
            "TileCore", .product(name: "NovrinKit", package: "novrin-kit"), .product(name: "NovrinUI", package: "novrin-kit"),
        ]),
        .testTarget(name: "TileCoreTests", dependencies: ["TileCore"]),
    ],
    swiftLanguageModes: [.v6]
)
