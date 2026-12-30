import Foundation

/// Parses the JSON format of Xcode String Catalogs (`.xcstrings`).
public struct XCStringsParser: StringCatalogParsing {
    /// Overrides the catalog's own `sourceLanguage` when set.
    public var sourceLanguageOverride: String?

    public init(sourceLanguageOverride: String? = nil) {
        self.sourceLanguageOverride = sourceLanguageOverride
    }

    public enum ParsingError: Error, Equatable, CustomStringConvertible {
        case invalidJSON(String)

        public var description: String {
            switch self {
            case let .invalidJSON(reason): "Invalid String Catalog: \(reason)"
            }
        }
    }

    public func parse(_ data: Data) throws -> StringCatalog {
        let file: CatalogFile
        do {
            file = try JSONDecoder().decode(CatalogFile.self, from: data)
        } catch {
            throw ParsingError.invalidJSON(String(describing: error))
        }

        let language = sourceLanguageOverride ?? file.sourceLanguage
        let entries = file.strings.keys.sorted().map { key -> StringCatalog.Entry in
            let entry = file.strings[key]
            let localization = entry?.localizations?[language]
            return StringCatalog.Entry(
                key: key,
                sourceValue: localization?.representativeValue,
                comment: entry?.comment,
                substitutions: (localization?.substitutions ?? [:]).compactMapValues { substitution in
                    substitution.formatSpecifier.map {
                        StringCatalog.Substitution(
                            argumentNumber: substitution.argNum,
                            formatSpecifier: $0,
                            pluralForms: Self.pluralForms(substitution.variations)
                        )
                    }
                },
                pluralForms: Self.pluralForms(localization?.variations)
            )
        }
        return StringCatalog(sourceLanguage: language, entries: entries)
    }

    private static func pluralForms(_ variations: [String: [String: Localization]]?) -> [String: String] {
        (variations?["plural"] ?? [:]).compactMapValues(\.representativeValue)
    }
}

// MARK: - JSON shape

private struct CatalogFile: Decodable {
    var sourceLanguage: String
    var strings: [String: CatalogEntry]
}

private struct CatalogEntry: Decodable {
    var comment: String?
    var localizations: [String: Localization]?
}

private struct Localization: Decodable {
    var stringUnit: StringUnit?
    /// `{"plural": {"one": {...}, "other": {...}}}`, `{"device": {...}}`, ...
    var variations: [String: [String: Localization]]?
    var substitutions: [String: Substitution]?

    /// The value used for documentation and argument inference.
    var representativeValue: String? {
        if let value = stringUnit?.value { return value }
        guard let variations else { return nil }
        for kind in variations.keys.sorted() {
            guard let cases = variations[kind] else { continue }
            // `other` is mandatory for plurals and the fallback for device variations.
            if let value = cases["other"]?.representativeValue { return value }
            for name in cases.keys.sorted() {
                if let value = cases[name]?.representativeValue { return value }
            }
        }
        return nil
    }
}

private struct StringUnit: Decodable {
    var value: String?
}

private struct Substitution: Decodable {
    var argNum: Int?
    var formatSpecifier: String?
    var variations: [String: [String: Localization]]?
}
