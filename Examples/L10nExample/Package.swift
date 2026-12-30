// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "l10n-example",
    defaultLocalization: "en",
    platforms: [.macOS(.v13), .iOS(.v16)],
    dependencies: [
        // In your project: .package(url: "https://github.com/amine2233/swift-generate-l10n-plugin.git", from: "1.0.0")
        .package(name: "generate-l10n-plugin", path: "../..")
    ],
    targets: [
        // A feature/localization module: owns the String Catalog and the generated `L10n.swift`.
        .target(
            name: "ExampleLocalization",
            resources: [.process("Resources")]
        ),
        // A consumer that only sees the type-safe accessors.
        .executableTarget(
            name: "l10n-example",
            dependencies: [.target(name: "ExampleLocalization")],
            exclude: ["Info.plist"],
            linkerSettings: [
                // Embeds Info.plist so the CLI declares its localizations (see the file).
                .unsafeFlags(
                    ["-Xlinker", "-sectcreate", "-Xlinker", "__TEXT", "-Xlinker", "__info_plist",
                     "-Xlinker", "Sources/l10n-example/Info.plist"],
                    .when(platforms: [.macOS])
                )
            ]
        )
    ]
)
