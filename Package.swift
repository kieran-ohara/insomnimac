// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "insomnimac",
    platforms: [.macOS(.v15)],
    dependencies: [
        // The Command Line Tools' own Testing framework cannot be imported
        // alongside Foundation. This is the swift-6.2.3-RELEASE tag, matching
        // the toolchain.
        .package(
            url: "https://github.com/swiftlang/swift-testing.git",
            revision: "48a471ab313e858258ab0b9b0bf2cea55a50cefb"
        ),
    ],
    targets: [
        .target(name: "InsomnimacCore"),
        .executableTarget(
            name: "insomnimac",
            dependencies: ["InsomnimacCore"]
        ),
        .testTarget(
            name: "InsomnimacCoreTests",
            dependencies: [
                "InsomnimacCore",
                .product(name: "Testing", package: "swift-testing"),
            ]
        ),
    ]
)
