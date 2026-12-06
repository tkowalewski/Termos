// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Termos",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Termos", targets: ["Termos"])
    ],
    dependencies: [
        .package(url: "https://github.com/migueldeicaza/SwiftTerm", from: "1.9.0"),
        .package(url: "https://github.com/jpsim/Yams.git", from: "5.1.3"),
        .package(url: "https://github.com/swiftlang/swift-cmark", from: "0.9.0"),
    ],
    targets: [
        .executableTarget(
            name: "Termos",
            dependencies: [
                "SwiftTerm",
                .product(name: "Yams", package: "Yams"),
                .product(name: "cmark-gfm", package: "swift-cmark"),
                .product(name: "cmark-gfm-extensions", package: "swift-cmark"),
            ],
            path: "Sources/Termos",
            exclude: ["Resources/AppIcon.png"],
            resources: [.copy("Resources/AppIcon.icns")],
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
