import Foundation

/// Turns catalog key segments into valid Swift identifiers.
public struct IdentifierFormatter: Sendable {
    public var style: IdentifierStyle

    public init(style: IdentifierStyle = .preserve) {
        self.style = style
    }

    /// `snake_case`, `kebab-case` or `camelCase` segment -> `lowerCamelCase` member name.
    public func memberName(_ segment: String) -> String {
        let words = words(in: segment)
        let raw: String
        switch style {
        case .preserve:
            raw = words.enumerated()
                .map { index, word in index == 0 ? lowercasingLeadingWord(word) : uppercasingFirst(word) }
                .joined()
        case .legacy:
            raw = words.enumerated()
                .map { index, word in index == 0 ? word.lowercased() : word.capitalized }
                .joined()
        }
        return escaped(raw, isType: false)
    }

    /// Segment -> `UpperCamelCase` enum name.
    public func typeName(_ segment: String) -> String {
        let words = words(in: segment)
        let raw = switch style {
        case .preserve: words.map(uppercasingFirst).joined()
        case .legacy: words.map(\.capitalized).joined()
        }
        return escaped(raw, isType: true)
    }

    // MARK: - Helpers

    private func words(in segment: String) -> [String] {
        let separators: (Character) -> Bool = switch style {
        // The original plugin only split on `_`.
        case .legacy: { $0 == "_" }
        case .preserve: { !($0.isLetter || $0.isNumber) }
        }
        return segment.split(whereSeparator: separators).map(String.init)
    }

    private func uppercasingFirst(_ word: String) -> String {
        guard let first = word.first else { return word }
        return first.uppercased() + word.dropFirst()
    }

    /// `Title` -> `title`, `QRCode` -> `qrCode`, `URL` -> `url`.
    private func lowercasingLeadingWord(_ word: String) -> String {
        let chars = Array(word)
        var upperRun = 0
        while upperRun < chars.count, chars[upperRun].isUppercase {
            upperRun += 1
        }
        guard upperRun > 0 else { return word }
        // Keep the last capital of an acronym when it starts the next word ("QRCode": "C").
        let lowered = upperRun == chars.count || upperRun == 1 ? upperRun : upperRun - 1
        return String(chars[..<lowered]).lowercased() + String(chars[lowered...])
    }

    private func escaped(_ raw: String, isType: Bool) -> String {
        var name = raw.isEmpty ? "_" : raw
        if let first = name.first, first.isNumber {
            name = "_" + name
        }
        let reserved = isType ? Self.reservedTypeNames : Self.keywords
        return reserved.contains(name) ? "`\(name)`" : name
    }

    private static let keywords: Set<String> = [
        "associatedtype", "class", "deinit", "enum", "extension", "fileprivate", "func", "import", "init",
        "inout", "internal", "let", "open", "operator", "private", "precedencegroup", "protocol", "public",
        "rethrows", "static", "struct", "subscript", "typealias", "var", "break", "case", "catch", "continue",
        "default", "defer", "do", "else", "fallthrough", "for", "guard", "if", "in", "repeat", "return",
        "throw", "switch", "where", "while", "Any", "as", "await", "false", "is", "nil", "self", "Self",
        "super", "throws", "true", "try", "package", "consume", "borrowing", "consuming"
    ]

    /// Nested types may not be named after these without backticks.
    private static let reservedTypeNames: Set<String> = keywords.union(["Type", "Protocol"])
}
