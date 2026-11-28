// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "KeyTandem",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "KeyTandem", targets: ["KeyLocale"])
    ],
    targets: [
        .target(
            name: "InputSourceBridge",
            publicHeadersPath: "include",
            cSettings: [.unsafeFlags(["-fobjc-arc"])]
        ),
        .executableTarget(
            name: "KeyLocale",
            dependencies: ["InputSourceBridge"],
            path: "Sources/KeyLocale"
        ),
        .testTarget(
            name: "KeyLocaleTests",
            dependencies: ["KeyLocale"],
            path: "Tests/KeyLocaleTests"
        )
    ]
)
