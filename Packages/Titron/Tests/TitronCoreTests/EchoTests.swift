import TitronCore
import Testing

@Test func onlyWordsOfTheSameMomentAreAnEcho() {
    func words(_ text: String, at start: Double) -> [Word] { text.split(separator: " ").enumerated().map { Word(String($1), start: start + 0.4 * Double($0), end: 0) } }
    func left(_ mine: [Word], _ played: [Word]) -> String { withoutEcho(mine, of: played).map(\.text).joined(separator: " ") }
    let question = words("Is the build ready?", at: 10)
    #expect(left(words("is the bill ready", at: 10.2), question) == "")
    #expect(left(words("is the bill ready it needs an hour", at: 10.2), question) == "it needs an hour")
    #expect(left(words("is the build ready Yes", at: 10.2), words("Is the build already", at: 10)) == "Yes")
    #expect(left(words("The build is ready.", at: 12), question) == "The build is ready.")
    #expect(left(words("So the thing is done", at: 10.1), question) == "So the thing is done")
    #expect(left(words("Yes.", at: 12), []) == "Yes.")
}
