import Foundation

/// The parts of a String Catalog (`.xcstrings`) the generator needs.
public struct StringCatalog: Sendable, Equatable {
    public var sourceLanguage: String
    public var entries: [Entry]

    public init(sourceLanguage: String, entries: [Entry]) {
        self.sourceLanguage = sourceLanguage
        self.entries = entries
    }

    /// One localized key.
    public struct Entry: Sendable, Equatable {
        /// The key passed to `String(localized:)`, for example `settings.title`.
        public var key: String
        /// The source-language value, or the `other` variation for plurals and device variants.
        /// `nil` when the catalog has no source localization (Xcode then uses the key itself).
        public var sourceValue: String?
        /// The developer comment stored in the catalog.
        public var comment: String?
        /// The `%#@name@` substitutions of the source localization, keyed by name.
        public var substitutions: [String: Substitution]
        /// The source-language plural forms (`one`, `other`, ...) when the value varies by plural.
        public var pluralForms: [String: String]

        public init(
            key: String,
            sourceValue: String? = nil,
            comment: String? = nil,
            substitutions: [String: Substitution] = [:],
            pluralForms: [String: String] = [:]
        ) {
            self.key = key
            self.sourceValue = sourceValue
            self.comment = comment
            self.substitutions = substitutions
            self.pluralForms = pluralForms
        }

        /// The text the accessor documents and whose format specifiers become parameters.
        public var displayValue: String { sourceValue ?? key }
    }

    /// A substitution variable (`%#@count@`) of a localization.
    public struct Substitution: Sendable, Equatable {
        /// The 1-based argument it consumes; `nil` means "next in order".
        public var argumentNumber: Int?
        /// The specifier without `%`, for example `lld`.
        public var formatSpecifier: String
        /// The source-language plural forms of the substitution.
        public var pluralForms: [String: String]

        public init(argumentNumber: Int?, formatSpecifier: String, pluralForms: [String: String] = [:]) {
            self.argumentNumber = argumentNumber
            self.formatSpecifier = formatSpecifier
            self.pluralForms = pluralForms
        }
    }
}

/// How the generated code looks.
public struct GenerationOptions: Sendable, Equatable {
    /// The name of the root namespace enum.
    public var enumName: String
    public var accessLevel: AccessLevel
    public var bundle: BundleReference
    /// The `.strings` table; `nil` means the default `Localizable` table.
    public var table: String?
    public var identifierStyle: IdentifierStyle

    public init(
        enumName: String = "L10n",
        accessLevel: AccessLevel = .internal,
        bundle: BundleReference = .module,
        table: String? = nil,
        identifierStyle: IdentifierStyle = .preserve
    ) {
        self.enumName = enumName
        self.accessLevel = accessLevel
        self.bundle = bundle
        self.table = table
        self.identifierStyle = identifierStyle
    }
}

public enum AccessLevel: String, Sendable, CaseIterable {
    case `internal`
    case `package`
    case `public`
}

/// Where the localized strings are looked up at runtime.
public enum BundleReference: Sendable, Equatable {
    /// `Bundle.module`, for a Swift package target with resources.
    case module
    /// `Bundle.main`, for an app target.
    case main
    /// Any Swift expression evaluating to a `Bundle`, for example `.myFramework`.
    case custom(String)

    public init(argument: String) {
        switch argument {
        case "module": self = .module
        case "main": self = .main
        default: self = .custom(argument)
        }
    }

    var expression: String {
        switch self {
        case .module: ".module"
        case .main: ".main"
        case let .custom(expression): expression
        }
    }
}

/// How catalog key segments become Swift identifiers.
public enum IdentifierStyle: String, Sendable, CaseIterable {
    /// Keeps the camel case already in the key: `detail.qrCodeTitle` -> `Detail.qrCodeTitle`.
    case preserve
    /// The original qr-code-editor behaviour, which lowercases every word:
    /// `designSystem.qrCodeTitle` -> `Designsystem.qrcodetitle`.
    case legacy
}
