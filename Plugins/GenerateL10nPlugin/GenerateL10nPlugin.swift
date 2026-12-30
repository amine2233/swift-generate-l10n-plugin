import Foundation
import PackagePlugin

/// `swift package --allow-writing-to-package-directory l10n [--target <name>]... [options]`
///
/// For every selected target (all source targets by default) it finds the String Catalogs
/// (`Localizable.xcstrings` by default) and writes `L10n.swift` at the target root.
///
/// Plugin options:
///   --target <name>     Limit to these targets (repeatable).
///   --catalog <name>    Catalog file name to look for (repeatable, default Localizable.xcstrings).
///   --output <path>     Output path relative to the target directory (default L10n.swift).
/// Every other argument (`--access-level package`, `--check`, ...) is forwarded to `l10n-gen`.
@main
struct GenerateL10nPlugin: CommandPlugin {
    func performCommand(context: PluginContext, arguments: [String]) async throws {
        var extractor = ArgumentExtractor(arguments)
        let targetNames = extractor.extractOption(named: "target")
        let catalogNames = extractor.extractOption(named: "catalog")
        let outputName = extractor.extractOption(named: "output").last
        let forwarded = extractor.remainingArguments

        let targets = targetNames.isEmpty
            ? context.package.targets
            : try context.package.targets(named: targetNames)
        let jobs = targets.compactMap { $0 as? SourceModuleTarget }.flatMap { target in
            Self.catalogs(in: target.sourceFiles.map(\.url), names: catalogNames).map { catalog in
                GenerationJob(
                    targetName: target.name,
                    catalog: catalog,
                    output: Self.output(for: catalog, root: target.directoryURL, name: outputName)
                )
            }
        }

        try runJobs(jobs, tool: context.tool(named: "l10n-gen").url, arguments: forwarded)
    }
}

// MARK: - Shared logic (package and Xcode project)

struct GenerationJob {
    let targetName: String
    let catalog: URL
    let output: URL
}

extension GenerateL10nPlugin {
    static func catalogs(in files: [URL], names: [String]) -> [URL] {
        let wanted = Set(names.isEmpty ? ["Localizable.xcstrings"] : names)
        return files.filter { wanted.contains($0.lastPathComponent) }
            .sorted { $0.path < $1.path }
    }

    /// `Localizable.xcstrings` -> `<root>/L10n.swift`; another catalog `Errors.xcstrings` ->
    /// `<root>/L10n+Errors.swift` unless `--output` is given.
    static func output(for catalog: URL, root: URL, name: String?) -> URL {
        if let name { return root.appending(path: name) }
        let base = catalog.deletingPathExtension().lastPathComponent
        return root.appending(path: base == "Localizable" ? "L10n.swift" : "L10n+\(base).swift")
    }

    func runJobs(_ jobs: [GenerationJob], tool: URL, arguments: [String]) throws {
        guard !jobs.isEmpty else {
            Diagnostics.warning("No String Catalog found. Use --target and --catalog to select one.")
            return
        }
        var failures: [String] = []
        for job in jobs {
            let process = Process()
            process.executableURL = tool
            process.arguments = [job.catalog.path(), "--output", job.output.path()] + arguments
            try process.run()
            process.waitUntilExit()
            if process.terminationStatus == 0 {
                Diagnostics.progress("✅ \(job.targetName): \(job.output.lastPathComponent)")
            } else {
                failures.append("\(job.targetName) (\(job.catalog.lastPathComponent))")
            }
        }
        if !failures.isEmpty {
            Diagnostics.error("l10n-gen failed or found outdated files for: \(failures.joined(separator: ", "))")
            throw PluginFailure(message: "l10n generation failed")
        }
    }
}

struct PluginFailure: Error, CustomStringConvertible {
    let message: String
    var description: String { message }
}

#if canImport(XcodeProjectPlugin)
import XcodeProjectPlugin

/// In Xcode: right-click the project > GenerateL10nPlugin. App targets use `Bundle.main` unless
/// `--bundle` is passed, and the file is written next to the catalog.
extension GenerateL10nPlugin: XcodeCommandPlugin {
    func performCommand(context: XcodePluginContext, arguments: [String]) throws {
        var extractor = ArgumentExtractor(arguments)
        let targetNames = Set(extractor.extractOption(named: "target"))
        let catalogNames = extractor.extractOption(named: "catalog")
        let outputName = extractor.extractOption(named: "output").last
        var forwarded = extractor.remainingArguments
        if !forwarded.contains("--bundle") {
            forwarded += ["--bundle", "main"]
        }

        let targets = context.xcodeProject.targets.filter {
            targetNames.isEmpty || targetNames.contains($0.displayName)
        }
        let jobs = targets.flatMap { target in
            Self.catalogs(in: target.inputFiles.map(\.url), names: catalogNames).map { catalog in
                GenerationJob(
                    targetName: target.displayName,
                    catalog: catalog,
                    output: Self.output(for: catalog, root: catalog.deletingLastPathComponent(), name: outputName)
                )
            }
        }
        try runJobs(jobs, tool: context.tool(named: "l10n-gen").url, arguments: forwarded)
    }
}
#endif
