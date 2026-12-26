import Foundation

/// What Titron translates into. The raw value is the language code of macOS.
public enum Language: String, CaseIterable, Sendable {
    case russian = "ru", spanish = "es", portuguese = "pt-BR"

    public var nameInPrompt: String {
        switch self { case .russian: "Russian"; case .spanish: "Spanish"; case .portuguese: "Brazilian Portuguese" }
    }

    /// In the language itself.
    public var name: String {
        let locale = Locale(identifier: rawValue)
        return (locale.localizedString(forIdentifier: rawValue) ?? rawValue).capitalized(with: locale)
    }

    /// The first of the user's languages that Titron knows, by the rules of macOS: Portuguese of Portugal gives the Brazilian one. Russian when it knows none.
    public static func first(for preferred: [String]) -> Language {
        Bundle.preferredLocalizations(from: allCases.map(\.rawValue), forPreferences: preferred).first.flatMap(Language.init) ?? .russian
    }
}
