// swift-tools-version: 6.0
import PackageDescription

let swiftSettings: [SwiftSetting] = [
    .enableUpcomingFeature("ExistentialAny"),
]

/// Features só enxergam Domain, DesignSystem e Core (ver AGENTS.md).
let featureDependencies: [Target.Dependency] = ["Domain", "DesignSystem", "Core"]

let package = Package(
    name: "Fit7Kit",
    defaultLocalization: "pt-BR",
    // macOS só para rodar `swift test` no terminal e no CI.
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(
            name: "Fit7Kit",
            targets: [
                "Core", "Domain", "DesignSystem", "Data", "Infrastructure",
                "FeatureDiario", "FeatureSemana", "FeatureRegistro", "FeatureImportacao", "FeatureAjustes",
            ]
        ),
    ],
    targets: [
        .target(name: "Core", swiftSettings: swiftSettings),
        .target(name: "Domain", swiftSettings: swiftSettings),
        .target(name: "DesignSystem", dependencies: ["Core"], swiftSettings: swiftSettings),
        .target(name: "Infrastructure", dependencies: ["Core"], swiftSettings: swiftSettings),
        .target(
            name: "Data",
            dependencies: ["Domain", "Infrastructure", "Core"],
            resources: [.process("Resources")],
            swiftSettings: swiftSettings
        ),

        .target(name: "FeatureDiario", dependencies: featureDependencies, swiftSettings: swiftSettings),
        .target(name: "FeatureSemana", dependencies: featureDependencies, swiftSettings: swiftSettings),
        .target(name: "FeatureRegistro", dependencies: featureDependencies, swiftSettings: swiftSettings),
        .target(name: "FeatureImportacao", dependencies: featureDependencies, swiftSettings: swiftSettings),
        .target(name: "FeatureAjustes", dependencies: featureDependencies, swiftSettings: swiftSettings),

        .testTarget(name: "DomainTests", dependencies: ["Domain"]),
        .testTarget(
            name: "DataTests",
            dependencies: ["Data", "Domain", "Infrastructure"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
