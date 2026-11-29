// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Vorrat",
    platforms: [
        .iOS(.v17),
    ],
    products: [
        .library(
            name: "Vorrat",
            targets: ["Vorrat"]
        ),
    ],
    targets: [
        .target(
            name: "Vorrat"
        ),
    ],
    swiftLanguageModes: [.v5]
)
