@testable import L10nGeneratorCore
import Testing

struct IdentifierFormatterTests {
    let preserve = IdentifierFormatter(style: .preserve)
    let legacy = IdentifierFormatter(style: .legacy)

    @Test("Preserve keeps existing camel case", arguments: [
        ("title", "title"),
        ("qrCodeAccessibility", "qrCodeAccessibility"),
        ("Title", "title"),
        ("QRCode", "qrCode"),
        ("URL", "url"),
        ("snake_case_key", "snakeCaseKey"),
        ("kebab-case key", "kebabCaseKey")
    ])
    func preserveMembers(segment: String, expected: String) {
        #expect(preserve.memberName(segment) == expected)
    }

    @Test("Preserve type names", arguments: [
        ("designSystem", "DesignSystem"),
        ("qr_kind", "QrKind"),
        ("settings", "Settings")
    ])
    func preserveTypes(segment: String, expected: String) {
        #expect(preserve.typeName(segment) == expected)
    }

    @Test("Legacy reproduces the original qr-code-editor plugin")
    func legacyNames() {
        #expect(legacy.memberName("editorAccessibilityHint") == "editoraccessibilityhint")
        #expect(legacy.memberName("snake_case") == "snakeCase")
        #expect(legacy.typeName("designSystem") == "Designsystem")
    }

    @Test("Keywords, digits and empty segments become valid identifiers")
    func escaping() {
        #expect(preserve.memberName("default") == "`default`")
        #expect(preserve.memberName("self") == "`self`")
        #expect(preserve.typeName("type") == "`Type`")
        #expect(preserve.memberName("404") == "_404")
        #expect(preserve.memberName("--") == "_")
    }
}
