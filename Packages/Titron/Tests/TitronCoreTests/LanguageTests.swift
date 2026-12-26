import Testing
@testable import TitronCore

struct LanguageTests {
    @Test(arguments: [
        (["ru-RU"], Language.russian), (["en-US", "ru-ES"], .russian), (["es-MX", "en-US"], .spanish), (["es-ES"], .spanish), (["es-419"], .spanish),
        (["pt-BR"], .portuguese), (["pt-PT"], .portuguese), (["en-US", "pt-BR"], .portuguese), (["en-US", "es-US", "ru"], .spanish),
        (["en-US"], .russian), (["de-DE", "en-US"], .russian), ([], .russian),
    ]) func theFirstLanguageComesFromMacOS(preferred: [String], expected: Language) {
        #expect(Language.first(for: preferred) == expected)
    }

    @Test func aLanguageHasItsNames() {
        #expect(Language.allCases.map(\.nameInPrompt) == ["Russian", "Spanish", "Brazilian Portuguese"])
        #expect(Language.allCases.map(\.name) == ["Русский", "Español", "Português (Brasil)"])
    }
}
