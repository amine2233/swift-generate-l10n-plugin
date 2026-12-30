import Foundation
@testable import L10nGeneratorCore
import Testing

private let catalogJSON = #"""
{
  "sourceLanguage" : "en",
  "version" : "1.0",
  "strings" : {
    "settings.title" : {
      "comment" : "Navigation title",
      "localizations" : {
        "en" : { "stringUnit" : { "state" : "translated", "value" : "Settings" } },
        "fr" : { "stringUnit" : { "state" : "translated", "value" : "Réglages" } }
      }
    },
    "settings.account.greeting" : {
      "localizations" : {
        "en" : { "stringUnit" : { "state" : "translated", "value" : "Hello %@" } }
      }
    },
    "items.count" : {
      "localizations" : {
        "en" : {
          "variations" : {
            "plural" : {
              "one" : { "stringUnit" : { "state" : "translated", "value" : "%lld item" } },
              "other" : { "stringUnit" : { "state" : "translated", "value" : "%lld items" } }
            }
          }
        }
      }
    },
    "Untranslated key" : { }
  }
}
"""#

struct ParserTests {
    @Test("Reads source values, comments and plural variations")
    func parses() throws {
        let catalog = try XCStringsParser().parse(Data(catalogJSON.utf8))
        #expect(catalog.sourceLanguage == "en")
        #expect(catalog.entries.map(\.key) == [
            "Untranslated key", "items.count", "settings.account.greeting", "settings.title"
        ])
        let byKey = Dictionary(uniqueKeysWithValues: catalog.entries.map { ($0.key, $0) })
        #expect(byKey["settings.title"]?.sourceValue == "Settings")
        #expect(byKey["settings.title"]?.comment == "Navigation title")
        #expect(byKey["items.count"]?.sourceValue == "%lld items")
        #expect(byKey["items.count"]?.pluralForms == ["one": "%lld item", "other": "%lld items"])
        #expect(byKey["Untranslated key"]?.sourceValue == nil)
        #expect(byKey["Untranslated key"]?.displayValue == "Untranslated key")
    }

    @Test("The source language can be overridden")
    func languageOverride() throws {
        let catalog = try XCStringsParser(sourceLanguageOverride: "fr").parse(Data(catalogJSON.utf8))
        #expect(catalog.entries.first { $0.key == "settings.title" }?.sourceValue == "Réglages")
    }

    @Test("Invalid JSON throws")
    func invalid() {
        #expect(throws: XCStringsParser.ParsingError.self) {
            try XCStringsParser().parse(Data("{}".utf8))
        }
    }
}

struct RendererTests {
    @Test("Renders nested enums, constants and format functions")
    func rendersSnapshot() throws {
        let catalog = try XCStringsParser().parse(Data(catalogJSON.utf8))
        let rendered = SwiftL10nRenderer().render(catalog, options: GenerationOptions(accessLevel: .package))
        #expect(rendered.source.hasPrefix("// swiftformat:disable all\n"))
        let body = rendered.source.components(separatedBy: "DO NOT EDIT MANUALLY: run `swift package --allow-writing-to-package-directory l10n`.\n")[1]
        #expect(body == """
        package enum L10n {
            /// Untranslated key
            package static let untranslatedKey = String(localized: "Untranslated key", bundle: .module)

            package enum Items {
                /// %lld items
                ///
                /// - Plural: one "%lld item", other "%lld items"
                package static func count(_ arg1: Int) -> String {
                    String.localizedStringWithFormat(String(localized: "items.count", bundle: .module), arg1)
                }
            }

            package enum Settings {
                package enum Account {
                    /// Hello %@
                    package static func greeting(_ arg1: String) -> String {
                        String.localizedStringWithFormat(String(localized: "settings.account.greeting", bundle: .module), arg1)
                    }
                }

                /// Settings
                ///
                /// - Note: Navigation title
                package static let title = String(localized: "settings.title", bundle: .module)
            }
        }

        """)
        #expect(rendered.warnings.isEmpty)
    }

    @Test("Internal access omits the modifier; table and bundle are configurable")
    func options() {
        let catalog = StringCatalog(sourceLanguage: "en", entries: [.init(key: "ok", sourceValue: "OK")])
        let source = SwiftL10nRenderer().render(
            catalog,
            options: GenerationOptions(enumName: "Strings", bundle: .main, table: "Errors")
        ).source
        #expect(source.contains("\nenum Strings {"))
        #expect(source.contains(#"    static let ok = String(localized: "ok", table: "Errors", bundle: .main)"#))
    }

    @Test("A key can be both a value and a group")
    func leafAndGroup() {
        let catalog = StringCatalog(sourceLanguage: "en", entries: [
            .init(key: "settings", sourceValue: "Settings"),
            .init(key: "settings.title", sourceValue: "Title")
        ])
        let source = SwiftL10nRenderer().render(catalog, options: GenerationOptions()).source
        #expect(source.contains("static let settings = "))
        #expect(source.contains("enum Settings {"))
    }

    @Test("Duplicate identifiers are skipped with a warning")
    func duplicates() {
        let catalog = StringCatalog(sourceLanguage: "en", entries: [
            .init(key: "my_key", sourceValue: "A"),
            .init(key: "myKey", sourceValue: "B")
        ])
        let rendered = SwiftL10nRenderer().render(catalog, options: GenerationOptions())
        #expect(rendered.source.components(separatedBy: "static let myKey").count == 2)
        #expect(rendered.warnings.count == 1)
    }

    @Test("Keys with quotes and backslashes are escaped")
    func escaping() {
        #expect(SwiftL10nRenderer.literal(#"say "hi" \(x)"#) == #""say \"hi\" \\(x)""#)
    }
}

// MARK: - Use case with in-memory fakes

private final class InMemoryFiles: CatalogReading, GeneratedCodeStoring, @unchecked Sendable {
    var files: [String: String]
    private(set) var writes = 0

    init(_ files: [String: String]) { self.files = files }

    func read(at path: String) throws -> Data {
        guard let contents = files[path] else { throw CocoaError(.fileNoSuchFile) }
        return Data(contents.utf8)
    }

    func existingContents(at path: String) -> String? { files[path] }

    func write(_ contents: String, to path: String) throws {
        files[path] = contents
        writes += 1
    }
}

private struct SilentDiagnostics: DiagnosticsReporting {
    func info(_: String) {}
    func warning(_: String) {}
}

struct L10nGeneratorTests {
    private func makeGenerator(_ files: InMemoryFiles) -> L10nGenerator {
        L10nGenerator(
            reader: files,
            parser: XCStringsParser(),
            renderer: SwiftL10nRenderer(),
            store: files,
            diagnostics: SilentDiagnostics()
        )
    }

    @Test("Writes once, then reports unchanged without rewriting")
    func idempotent() throws {
        let files = InMemoryFiles(["/c.xcstrings": catalogJSON])
        let generator = makeGenerator(files)
        #expect(try generator.run(catalogPath: "/c.xcstrings", outputPath: "/L10n.swift", options: .init()) == .written)
        #expect(try generator.run(catalogPath: "/c.xcstrings", outputPath: "/L10n.swift", options: .init()) == .unchanged)
        #expect(files.writes == 1)
    }

    @Test("Check mode reports outdated files and never writes")
    func check() throws {
        let files = InMemoryFiles(["/c.xcstrings": catalogJSON, "/L10n.swift": "stale"])
        let outcome = try makeGenerator(files)
            .run(catalogPath: "/c.xcstrings", outputPath: "/L10n.swift", options: .init(), mode: .check)
        #expect(outcome == .outdated)
        #expect(files.files["/L10n.swift"] == "stale")
    }
}
