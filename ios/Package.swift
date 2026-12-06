// swift-tools-version: 5.9
import PackageDescription

// Focused, executable verification seam. Not a replacement for the missing iOS app project.
let package = Package(name: "TelemetryVerification", platforms: [.macOS(.v13)], targets: [
    .target(name: "TelemetryCore", path: "ESCTuner/Sources", sources: [
        "Network/TelemetryClient.swift",
        "Models/DomainModels.swift",
        "Models/LocalStorage.swift"
    ]),
    .testTarget(name: "TelemetryTests", dependencies: ["TelemetryCore"], path: "ESCTuner/Tests", sources: ["TelemetryClientTests.swift", "TelemetrySessionRecordingTests.swift"])
])
