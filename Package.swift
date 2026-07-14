// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "FileSearch",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "FileSearch", targets: ["FileSearch"])
    ],
    targets: [
        .executableTarget(
            name: "FileSearch",
            path: "Sources/FileSearch"
        )
    ]
)
