import Testing
@testable import Titron
@testable import TitronCore

@MainActor struct LanguageTests {
    private let sandbox = try! Sandbox()
    private var stored: String? { sandbox.defaults.string(forKey: "language") }

    private func session(hasModels: Bool, _ preferred: String...) throws -> Session {
        Session(models: try sandbox.models(.translatorE4B, whole: hasModels ? [.gigaAM, .translatorE4B, .voices] : []), preferred: preferred)
    }

    @Test func anUpdateKeepsRussian() throws {
        #expect(try session(hasModels: true, "es-MX").language == .russian)
        #expect(stored == "ru")
    }

    @Test func theFirstLaunchFollowsMacOSAndIsRemembered() throws {
        #expect(try session(hasModels: false, "es-MX").language == .spanish)
        #expect(stored == "es")
        #expect(try session(hasModels: false, "pt-BR").language == .spanish, "macOS was changed before the download")
    }

    @Test func aStoredChoiceBeatsTheModels() throws {
        sandbox.defaults.set("es", forKey: "language")
        #expect(try session(hasModels: true, "ru-RU").language == .spanish)
    }

    @Test func anUnknownValueIsChosenAnew() throws {
        sandbox.defaults.set("xx", forKey: "language")
        #expect(try session(hasModels: false, "pt-BR").language == .portuguese)
        #expect(stored == "pt-BR")
    }

    @Test func aChangeIsStoredAndStartsNothing() throws {
        let session = try session(hasModels: true, "ru-RU")
        session.language = .spanish
        #expect(stored == "es")
        #expect(session.state == .stopped && !session.isWanted)
    }
}
