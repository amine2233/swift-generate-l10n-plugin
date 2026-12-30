# L10nExample

A minimal integration of GenerateL10nPlugin:

- `Sources/ExampleLocalization/Resources/Localizable.xcstrings`: the String Catalog (en, fr), with:
  - a constant
  - a `%@` argument
  - a plural (`cart.items_count`)
  - two plurals in one sentence through substitutions (`library.summary`)
  - a `%.2f` value
  - positional arguments
- `Sources/ExampleLocalization/L10n.swift`: generated, do not edit.
- `Sources/l10n-example/main.swift`: the consumer.

```sh
swift package --allow-writing-to-package-directory l10n --target ExampleLocalization --access-level public
swift run l10n-example -AppleLanguages '(fr)' -AppleLocale fr_FR
```

Output with French:

```
Exemple L10n
Bonjour Amine !
0 article
1 article
3 articles
1 photo dans 1 album
12 photos dans 3 albums
Total : 42,50 €
12 photos pour Amine
Se déconnecter
```

In English, the same calls give `0 items`, `1 item` and `3 items`.

`Sources/l10n-example/Info.plist` is only needed because a command-line tool has no app bundle to declare its localizations. In an app, the project's localizations cover this.
