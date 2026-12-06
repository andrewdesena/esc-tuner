// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ESCTuner",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "ESCTuner", targets: ["ESCTuner"])
    ],
    targets: [
        .target(
            name: "ESCTuner",
            dependencies: [],
            path: "ESCTuner/Sources"
        ),
        .testTarget(
            name: "ESCTunerTests",
            dependencies: ["ESCTuner"],
            path: "ESCTuner/Tests"
        )
    ]
)