import Foundation
import L10nGeneratorCore

// Composition root of the `l10n-gen` CLI.

let usage = """
USAGE: l10n-gen <catalog.xcstrings> --output <L10n.swift> [options]

OPTIONS:
  --output <path>            File to generate (required).
  --enum-name <name>         Root enum name (default: L10n).
  --access-level <level>     internal | package | public (default: internal).
  --bundle <bundle>          module | main | any Swift Bundle expression (default: module).
  --table <name>             Strings table (default: the catalog file name; Localizable = default table).
  --source-language <code>   Language used for doc comments and arguments (default: catalog's sourceLanguage).
  --identifier-style <style> preserve | legacy (default: preserve).
  --check                    Do not write; exit 1 when the file is out of date.
  -h, --help                 Show this help.
"""

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("error: \(message)\n\n\(usage)\n".utf8))
    exit(64)
}

/// Consumes `--name value` options and flags from the command line.
struct CommandLineArguments {
    private(set) var remaining: [String]

    mutating func option(_ name: String) -> String? {
        guard let index = remaining.firstIndex(of: name) else { return nil }
        guard index + 1 < remaining.count else { fail("missing value for \(name)") }
        let value = remaining[index + 1]
        remaining.removeSubrange(index ... index + 1)
        return value
    }

    mutating func flag(_ name: String) -> Bool {
        guard let index = remaining.firstIndex(of: name) else { return false }
        remaining.remove(at: index)
        return true
    }
}

var arguments = CommandLineArguments(remaining: Array(CommandLine.arguments.dropFirst()))
if arguments.flag("-h") || arguments.flag("--help") {
    print(usage)
    exit(0)
}

guard let outputPath = arguments.option("--output") else { fail("--output is required") }
let enumName = arguments.option("--enum-name") ?? "L10n"
let accessArgument = arguments.option("--access-level") ?? AccessLevel.internal.rawValue
let bundleArgument = arguments.option("--bundle") ?? "module"
let tableArgument = arguments.option("--table")
let sourceLanguage = arguments.option("--source-language")
let styleArgument = arguments.option("--identifier-style") ?? IdentifierStyle.preserve.rawValue
let checkOnly = arguments.flag("--check")

guard let accessLevel = AccessLevel(rawValue: accessArgument) else { fail("invalid --access-level \(accessArgument)") }
guard let identifierStyle = IdentifierStyle(rawValue: styleArgument) else {
    fail("invalid --identifier-style \(styleArgument)")
}
if let unknown = arguments.remaining.first(where: { $0.hasPrefix("-") }) { fail("unknown option \(unknown)") }
guard arguments.remaining.count == 1, let catalogPath = arguments.remaining.first else { fail("expected exactly one catalog path") }

// The table is the catalog's file name; `Localizable` is the default table, so it is omitted.
let catalogName = URL(fileURLWithPath: catalogPath).deletingPathExtension().lastPathComponent
let table = tableArgument ?? (catalogName == "Localizable" ? nil : catalogName)

let generator = L10nGenerator(
    reader: FileCatalogReader(),
    parser: XCStringsParser(sourceLanguageOverride: sourceLanguage),
    renderer: SwiftL10nRenderer(),
    store: FileCodeStore(),
    diagnostics: StandardErrorDiagnostics()
)

do {
    let outcome = try generator.run(
        catalogPath: catalogPath,
        outputPath: outputPath,
        options: GenerationOptions(
            enumName: enumName,
            accessLevel: accessLevel,
            bundle: BundleReference(argument: bundleArgument),
            table: table == "Localizable" ? nil : table,
            identifierStyle: identifierStyle
        ),
        mode: checkOnly ? .check : .write
    )
    exit(outcome == .outdated ? 1 : 0)
} catch {
    FileHandle.standardError.write(Data("error: \(error)\n".utf8))
    exit(1)
}
