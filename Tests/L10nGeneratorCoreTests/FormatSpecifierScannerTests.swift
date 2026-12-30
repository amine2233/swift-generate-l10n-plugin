@testable import L10nGeneratorCore
import Testing

struct FormatSpecifierScannerTests {
    @Test("Plain text has no arguments")
    func plainText() {
        #expect(FormatSpecifierScanner.arguments(in: "Hello") == FormatArguments())
    }

    @Test("Sequential specifiers map to Swift types", arguments: [
        ("%@", [FormatArgumentType.string]),
        ("%d items", [.int]),
        ("%lld items", [.int]),
        ("%ld of %lu", [.int, .int]),
        ("%.2f €", [.double]),
        ("%5.1f%%", [.double]),
        ("%@ has %d new %@", [.string, .int, .string])
    ])
    func sequential(value: String, expected: [FormatArgumentType]) {
        #expect(FormatSpecifierScanner.arguments(in: value) == FormatArguments(types: expected))
    }

    @Test("A literal percent sign is ignored")
    func literalPercent() {
        #expect(FormatSpecifierScanner.arguments(in: "100%% done").types.isEmpty)
    }

    @Test("Positional specifiers are ordered by position")
    func positional() {
        let arguments = FormatSpecifierScanner.arguments(in: "%2$d files in %1$@")
        #expect(arguments == FormatArguments(types: [.string, .int]))
    }

    @Test("A positional gap is unsupported")
    func positionalGap() {
        #expect(FormatSpecifierScanner.arguments(in: "%2$@").hasUnsupportedSpecifier)
    }

    @Test("Unknown conversions and * widths are unsupported", arguments: ["%s", "%c", "%*d", "trailing %"])
    func unsupported(value: String) {
        #expect(FormatSpecifierScanner.arguments(in: value).hasUnsupportedSpecifier)
    }

    @Test("Substitutions take their type from the catalog")
    func substitutions() {
        let arguments = FormatSpecifierScanner.arguments(
            in: "%#@photos@ in %#@albums@",
            substitutions: [
                "photos": .init(argumentNumber: 1, formatSpecifier: "lld"),
                "albums": .init(argumentNumber: 2, formatSpecifier: "lld")
            ]
        )
        #expect(arguments == FormatArguments(types: [.int, .int]))
    }

    @Test("An undeclared substitution is unsupported")
    func undeclaredSubstitution() {
        #expect(FormatSpecifierScanner.arguments(in: "%#@missing@").hasUnsupportedSpecifier)
    }
}
