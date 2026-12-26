import Testing
@testable import Titron
@testable import TitronCore

@MainActor struct SavingTests {
    private let phrases = [Phrase.Stage.translated, .translated, .spoken].enumerated().map { Phrase(id: $0, stage: $1) }

    @Test func onlyFinishedPhrasesOfThisConversationAreSavedLater() {
        func ids(isRunning: Bool = true, hasStoppedSaving: Bool = false, silence: Duration = .seconds(600)) -> [Int] {
            Session.earlier(phrases, isRunning: isRunning, hasStoppedSaving: hasStoppedSaving, silence: silence).map(\.id)
        }
        #expect(ids() == [0, 1])
        #expect(ids(isRunning: false) == [])
        #expect(ids(hasStoppedSaving: true) == [], "they could be left out on purpose")
        #expect(ids(silence: .seconds(601)) == [], "another conversation")
    }
}
