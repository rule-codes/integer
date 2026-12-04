// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "integer",
    platforms: [.macOS(.v27), .iOS(.v27), .tvOS(.v27), .watchOS(.v27), .visionOS(.v27)],
    products: [
        .library(name: "Integer", targets: ["Integer"])
    ],
    dependencies: [.package(url: "https://github.com/rule-codes/rounding", branch: "main")],
    targets: [
        .target(name: "Integer", dependencies: [.product(name: "Rounding", package: "rounding")], path: "Sources/Integer"),
        .testTarget(name: "Integer Tests", dependencies: [.target(name: "Integer")], path: "Tests/Integer Tests"),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
