# GenerateL10nPlugin

A SwiftPM command plugin that turns a String Catalog (`Localizable.xcstrings`) into type-safe Swift accessors:

```swift
Text(L10n.Settings.Account.signOut)                 // "settings.account.sign_out"
label.text = L10n.Greeting.hello("Amine")            // "Hello %@!"
cartBadge.text = L10n.Cart.itemsCount(count)         // plural: "1 item" / "3 items"
summary.text = L10n.Library.summary(photos, albums)  // two plurals in one sentence
```

It started inside [qr-code-editor](https://gitlab.com/intech-consulting-app/applications/qr-editor/qr-code-editor) and is now a standalone package. The generator can also run as a CLI (`l10n-gen`) and be embedded as a library (`L10nGeneratorCore`).

## What it generates

- Dotted keys become nested enums: `settings.account.sign_out` becomes `L10n.Settings.Account.signOut`.
- A value without format specifiers becomes a `static let`.
- A value with format specifiers becomes a `static func` with typed parameters: `%@` maps to `String`, `%d`/`%ld`/`%lld` to `Int`, `%f`/`%.2f` to `Double`. Positional specifiers (`%1$@ … %2$lld`) are supported.
- **Plurals:**
  - With `variations.plural`, the `other` form decides the parameters.
  - With substitutions (`%#@photos@`), each substitution's `formatSpecifier` and `argNum` decide them.
  - The forms are listed in the doc comment, so Quick Help shows them.
- The call goes through `String.localizedStringWithFormat`. Plurals resolve with the rules of the current language, and numbers follow the user's locale (`42,50 €` in French).
- The source-language value and the catalog comment become the doc comment.
- Keywords are escaped and digits get a prefix. Duplicate identifiers are skipped with a warning.
- Unsupported specifiers (`%s`, `%*d`, `% d`, a gap in the positions…) produce a plain constant and a warning, never a crashing format call.
- The file is only rewritten when its contents change.

## Installation

```swift
// Package.swift
dependencies: [
    .package(url: "https://github.com/amine2233/swift-generate-l10n-plugin.git", branch: "main")
]
```

A command plugin needs no wiring into a target: once the package is a dependency, SwiftPM offers the `l10n` command.

The target that owns the catalog needs resources and at least one Swift file. Bootstrap it with `public enum L10n {}` in `L10n.swift`, then let the plugin overwrite it:

```swift
.target(
    name: "MyFeatureLocalization",
    resources: [.process("Resources")]   // Resources/Localizable.xcstrings
)
```

Set `defaultLocalization: "en"` on the package.

## Usage

```sh
# Every target that contains a Localizable.xcstrings
swift package --allow-writing-to-package-directory l10n

# One target, accessors visible to the other modules of the package
swift package --allow-writing-to-package-directory l10n --target MyFeatureLocalization --access-level package

# CI: fail when L10n.swift is out of date with the catalog
swift package --allow-writing-to-package-directory l10n --check
```

| Option | Default | |
|---|---|---|
| `--target <name>` (repeatable) | all targets | Targets to process |
| `--catalog <file>` (repeatable) | `Localizable.xcstrings` | Other catalogs become `L10n+<Name>.swift` with `table: "<Name>"` |
| `--output <path>` | `L10n.swift` | Relative to the target directory |
| `--access-level` | `internal` | `internal`, `package`, `public` |
| `--enum-name` | `L10n` | Root enum |
| `--bundle` | `module` | `module`, `main` or any `Bundle` expression |
| `--source-language` | catalog's `sourceLanguage` | Language used for docs and argument types |
| `--identifier-style` | `preserve` | `legacy` reproduces the qr-code-editor names (`detail.qrCodeTitle` becomes `qrcodetitle`) |
| `--check` | off | Write nothing; fail when outdated |

In an Xcode project (not a package), right-click the project and pick **GenerateL10nPlugin**. App targets default to `--bundle main`, and the file is written next to the catalog.

The CLI accepts the same generator options:

```sh
swift run l10n-gen path/to/Localizable.xcstrings --output path/to/L10n.swift --access-level public
```

## Plurals, step by step

In Xcode, open the catalog, right-click the English value and pick **Vary by Plural**. Fill in `one` and `other`; French also uses `one` for 0. The catalog stores:

```json
"cart.items_count" : {
  "localizations" : {
    "en" : { "variations" : { "plural" : {
      "one"   : { "stringUnit" : { "state" : "translated", "value" : "%lld item" } },
      "other" : { "stringUnit" : { "state" : "translated", "value" : "%lld items" } }
    } } },
    "fr" : { "variations" : { "plural" : {
      "one"   : { "stringUnit" : { "state" : "translated", "value" : "%lld article" } },
      "other" : { "stringUnit" : { "state" : "translated", "value" : "%lld articles" } }
    } } }
  }
}
```

The plugin generates:

```swift
/// %lld items
///
/// - Plural: one "%lld item", other "%lld items"
public static func itemsCount(_ arg1: Int) -> String {
    String.localizedStringWithFormat(String(localized: "cart.items_count", bundle: .module), arg1)
}
```

```swift
L10n.Cart.itemsCount(0)  // en: "0 items"   fr: "0 article"
L10n.Cart.itemsCount(1)  // en: "1 item"    fr: "1 article"
L10n.Cart.itemsCount(3)  // en: "3 items"   fr: "3 articles"
```

**Several plurals in one sentence:** use substitutions. In Xcode, type `%#@photos@ in %#@albums@` and vary each substitution by plural. The plugin generates one `Int` parameter per substitution, in `argNum` order:

```swift
L10n.Library.summary(1, 1)   // "1 photo in 1 album"
L10n.Library.summary(12, 3)  // "12 photos in 3 albums" / "12 photos dans 3 albums"
```

**Plural and other arguments:** keep the plural count as one of the arguments. With `%1$@ has %2$lld photos` you get `summary(_ arg1: String, _ arg2: Int)`, and a translation can reorder the arguments (`%2$lld photos pour %1$@`).

## Example

[`Examples/L10nExample`](Examples/L10nExample) is a runnable package. It contains a localization target with an English and French catalog, the generated `L10n.swift`, and a CLI that prints every case:

```sh
cd Examples/L10nExample
swift package --allow-writing-to-package-directory l10n --target ExampleLocalization --access-level public
swift run l10n-example                                          # system language
swift run l10n-example -AppleLanguages '(en)' -AppleLocale en_US
```

## Architecture

```
L10nGeneratorCore   contracts (StringCatalogParsing, L10nCodeRendering, CatalogReading,
                    GeneratedCodeStoring, DiagnosticsReporting) + XCStringsParser,
                    FormatSpecifierScanner, SwiftL10nRenderer, L10nGenerator use case
l10n-gen            composition root: file system / stderr adapters injected into the core
GenerateL10nPlugin  finds catalogs per target and runs l10n-gen (SwiftPM + Xcode project)
```

```sh
swift test   # core unit tests, works on macOS and Linux
```

The generated code uses `String(localized:bundle:)`, so it targets Apple platforms (iOS 16, macOS 13 and later). The generator and plugin also run on Linux.

## License

MIT
