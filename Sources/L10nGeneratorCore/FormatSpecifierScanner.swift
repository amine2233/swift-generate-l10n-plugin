import Foundation

/// The Swift parameter type generated for a printf-style format specifier.
public enum FormatArgumentType: String, Sendable, Equatable {
    case string = "String"
    case int = "Int"
    case double = "Double"
}

/// The arguments a localized format string expects.
public struct FormatArguments: Sendable, Equatable {
    /// The argument types in call order.
    public var types: [FormatArgumentType]
    /// `true` when a specifier could not be mapped to a Swift type; the key is then generated as a
    /// plain constant so it never crashes at runtime with mismatched arguments.
    public var hasUnsupportedSpecifier: Bool

    public init(types: [FormatArgumentType] = [], hasUnsupportedSpecifier: Bool = false) {
        self.types = types
        self.hasUnsupportedSpecifier = hasUnsupportedSpecifier
    }
}

/// Finds the printf-style specifiers in a localized value.
///
/// Supports `%@`, `%d`, `%lld`, `%.2f`, positional `%2$@`, and String Catalog substitutions
/// (`%#@count@`), whose type comes from the catalog's `substitutions`.
public enum FormatSpecifierScanner {
    // The space flag is deliberately unsupported: "50 % de remise" must stay plain text.
    private static let flags: Set<Character> = ["-", "+", "#", "0"]
    private static let lengthModifiers: Set<Character> = ["h", "l", "q", "z", "t", "j", "L"]

    public static func arguments(
        in value: String,
        substitutions: [String: StringCatalog.Substitution] = [:]
    ) -> FormatArguments {
        let chars = Array(value)
        var positional: [(position: Int, type: FormatArgumentType)] = []
        var sequential: [FormatArgumentType] = []
        var unsupported = false

        var cursor = 0
        while cursor < chars.count {
            guard chars[cursor] == "%" else {
                cursor += 1
                continue
            }
            var index = cursor + 1
            guard index < chars.count else {
                unsupported = true
                break }

            // `%%` is a literal percent sign.
            if chars[index] == "%" {
                cursor = index + 1
                continue
            }

            // Optional `n$` position.
            var position: Int?
            var digitsEnd = index
            while digitsEnd < chars.count, chars[digitsEnd].isASCII, chars[digitsEnd].isNumber {
                digitsEnd += 1
            }
            if digitsEnd > index, digitsEnd < chars.count, chars[digitsEnd] == "$" {
                position = Int(String(chars[index ..< digitsEnd]))
                index = digitsEnd + 1
            }

            // `%#@name@`: a String Catalog substitution.
            if index + 1 < chars.count, chars[index] == "#", chars[index + 1] == "@" {
                var end = index + 2
                while end < chars.count, chars[end] != "@" {
                    end += 1
                }
                guard end < chars.count else {
                    unsupported = true
                    break
                }
                let name = String(chars[(index + 2) ..< end])
                if let substitution = substitutions[name],
                   let type = type(ofSpecifier: substitution.formatSpecifier) {
                    if let number = substitution.argumentNumber ?? position {
                        positional.append((number, type))
                    } else {
                        sequential.append(type)
                    }
                } else {
                    unsupported = true
                }
                cursor = end + 1
                continue
            }

            while index < chars.count, flags.contains(chars[index]) {
                index += 1
            }
            // Width and precision: `*` consumes an extra argument, which we do not model.
            while index < chars.count, chars[index].isASCII, chars[index].isNumber || chars[index] == "." {
                index += 1
            }
            if index < chars.count, chars[index] == "*" {
                unsupported = true
            }
            while index < chars.count, lengthModifiers.contains(chars[index]) {
                index += 1
            }
            guard index < chars.count else {
                unsupported = true
                break
            }

            if let type = type(ofConversion: chars[index]) {
                if let position {
                    positional.append((position, type))
                } else {
                    sequential.append(type)
                }
            } else {
                unsupported = true
            }
            cursor = index + 1
        }

        if positional.isEmpty {
            return FormatArguments(types: sequential, hasUnsupportedSpecifier: unsupported)
        }

        // Positional and sequential specifiers share the 1-based argument list.
        var slots: [Int: FormatArgumentType] = [:]
        for (offset, type) in sequential.enumerated() {
            slots[offset + 1] = type
        }
        for (position, type) in positional {
            if let existing = slots[position], existing != type {
                unsupported = true
            }
            slots[position] = type
        }
        let count = slots.keys.max() ?? 0
        let types = (1 ... max(count, 1)).compactMap { slots[$0] }
        if types.count != count {
            // A gap (`%2$@` without `%1$...`) cannot be called safely.
            unsupported = true
        }
        return FormatArguments(types: types, hasUnsupportedSpecifier: unsupported)
    }

    static func type(ofSpecifier specifier: String) -> FormatArgumentType? {
        guard let conversion = specifier.last else { return nil }
        return type(ofConversion: conversion)
    }

    static func type(ofConversion conversion: Character) -> FormatArgumentType? {
        switch conversion {
        case "@": .string
        case "d", "i", "u", "o", "x", "X": .int
        case "f", "F", "e", "E", "g", "G", "a", "A": .double
        default: nil
        }
    }
}
