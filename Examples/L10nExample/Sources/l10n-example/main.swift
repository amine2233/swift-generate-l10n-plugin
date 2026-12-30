import ExampleLocalization

// Run in French on macOS: swift run l10n-example -AppleLanguages '(fr)'
print(L10n.App.title)
print(L10n.Greeting.hello("Amine"))

// Plurals: one Int parameter, the catalog picks "one" / "other" for the current language.
for count in [0, 1, 3] {
    print(L10n.Cart.itemsCount(count))
}

// Two plurals in one sentence (substitutions %#@photos@ / %#@albums@): one Int per substitution.
print(L10n.Library.summary(1, 1))
print(L10n.Library.summary(12, 3))

print(L10n.Cart.total(42.5))
print(L10n.Profile.summary("Amine", 12))
print(L10n.Settings.Account.signOut)
