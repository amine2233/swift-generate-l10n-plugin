// swift-tools-version: 6.1
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "generate-l10n-plugin",
    platforms: [.macOS(.v13)],
    products: [
        // The command plugin: `swift package --allow-writing-to-package-directory l10n`.
        .plugin(name: "GenerateL10nPlugin", targets: ["GenerateL10nPlugin"]),
        // The generator as a standalone CLI (CI checks, scripts, Makefiles).
        .executable(name: "l10n-gen", targets: ["l10n-gen"]),
        // The pure generation logic, for tools that want to embed it.
        .library(name: "L10nGeneratorCore", targets: ["L10nGeneratorCore"])
    ],
    targets: [
        // Domain + use case: contracts, string catalog model, parser, renderer. Foundation only.
        .target(name: "L10nGeneratorCore"),
        // Composition root: wires the file system adapters into the core use case.
        .executableTarget(
            name: "l10n-gen",
            dependencies: [.target(name: "L10nGeneratorCore")]
        ),
        .plugin(
            name: "GenerateL10nPlugin",
            capability: .command(
                intent: .custom(
                    verb: "l10n",
                    description: "Generate type-safe L10n.swift accessors from String Catalogs (.xcstrings)"
                ),
                permissions: [
                    .writeToPackageDirectory(reason: "Write the generated L10n.swift next to each String Catalog")
                ]
            ),
            dependencies: [.target(name: "l10n-gen")]
        ),
        .testTarget(
            name: "L10nGeneratorCoreTests",
            dependencies: [.target(name: "L10nGeneratorCore")]
        )
    ]
)
