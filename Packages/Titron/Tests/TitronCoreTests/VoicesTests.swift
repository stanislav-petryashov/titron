import Foundation
@testable import TitronCore
import Synchronization
import Testing

private let start = 1_800_000_000.0

private func phrase(_ id: Int, _ english: String, at second: Double, _ translation: String = "") -> Phrase {
    var phrase = Phrase(id: id)
    phrase.words = english.split(separator: " ").enumerated().map { Word(String($1), start: start + second + Double($0), end: start + second + Double($0) + 0.8) }
    phrase.translation = translation
    return phrase
}

private func turn(_ voice: Int, _ from: Double, _ to: Double) -> Turn { Turn(voice: voice, start: start + from, end: start + to) }

@Test func aPhraseBelongsToTheVoicesThatSaidIt() {
    let words = phrase(0, "one two three four five six", at: 0).words
    func who(_ turns: [Turn]) -> [Int] { voices(of: words, in: turns).compactMap(\.self).distinct }
    #expect(who([]) == [])
    #expect(who([turn(7, 0, 1.5)]) == [], "less than half is known")
    #expect(who([turn(7, 0, 5), turn(3, 5, 6)]) == [7], "one word at the border is a mistake")
    #expect(who([turn(3, 4, 6), turn(7, 0, 4)]) == [7, 3])
    #expect(voices(of: words, in: [turn(7, -9, 0.45), turn(3, 0.5, 6)]) == [3, 3, 3, 3, 3, 3], "the end of the turn before is not in this phrase")
    #expect(who([turn(3, 0, 3.9), turn(7, 3.9, 5.9)]) == [3, 7], "a short answer inside the phrase is")
    #expect(voices(of: [words[0]], in: [turn(3, 0, 1)]) == [3])
    #expect(voices(of: Array(words.prefix(4)), in: [turn(1, 0, 1), turn(2, 1, 2), turn(1, 2, 4)]) == [1, 1, 1, 1], "a single word goes to its neighbour, the later ones first")
}

@Test func labelsComeLater() async throws {
    let folder = URL.temporaryDirectory.appending(path: UUID().uuidString), transcript = Transcript(folder: folder)
    defer { try? FileManager.default.removeItem(at: folder) }
    try await transcript.add(phrase(0, "Is it ready now?", at: 0, "Готово?"), by: "Other")
    try await transcript.add(phrase(1, "Almost there.", at: 5), by: "Me", isMine: true)
    try await transcript.add(phrase(2, "Good, thank you.", at: 8), by: "Other")
    let file = try #require(try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).first)
    func text() throws -> String { try String(contentsOf: file, encoding: .utf8).replacing(/\d\d:\d\d:/, with: "") }
    #expect(try text() == "00  Other\nГотово?\nIs it ready now?\n\n05  Me\nAlmost there.\n\n08  Other\nGood, thank you.\n\n")

    // What the user typed into the file stays.
    try Data((String(contentsOf: file, encoding: .utf8) + "note\n").utf8).write(to: file)
    await transcript.heard([turn(5, 0, 4)])
    await transcript.heard([turn(2, 8, 11)])
    #expect(try text() == "00  Voice 1\nГотово?\nIs it ready now?\n\n05  Me\nAlmost there.\n\n08  Voice 2\nGood, thank you.\n\nnote\n")

    #expect(try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int == 0o600)

    await transcript.end()
    try await transcript.add(phrase(3, "Next call.", at: 20))
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).count == 2)
}

/// A transcript in a folder of its own. The text is without hours and minutes.
private struct Folder {
    let url = URL.temporaryDirectory.appending(path: UUID().uuidString)
    var files: [URL] { get throws { try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil).sorted { $0.path < $1.path } } }
    func text(_ index: Int = 0) throws -> String { try String(contentsOf: files[index], encoding: .utf8).replacing(/\d\d:\d\d:/, with: "") }
    func remove() { try? FileManager.default.removeItem(at: url) }
}

private var question: Phrase { var phrase = phrase(0, "Is it ready? Yes it is.", at: 0, "RU"); phrase.stage = .translated; return phrase }

@Test func aPhraseOfTwoPeopleBecomesTwoEntries() async throws {
    let folder = Folder(), transcript = Transcript(folder: folder.url)
    defer { folder.remove() }
    try await transcript.add(question)
    let file = try folder.files[0]
    try Data((String(contentsOf: file, encoding: .utf8) + "note\n").utf8).write(to: file)
    #expect(await transcript.splits().isEmpty)
    await transcript.heard([turn(1, 0, 3), turn(2, 3, 6)])
    let splits = await transcript.splits(), split = try #require(splits.first)
    #expect(splits.count == 1 && split.english == ["Is it ready?", "Yes it is."] && split.previous.isEmpty)
    #expect(await transcript.splits().isEmpty, "a split is offered once")
    #expect(try folder.text() == "00  Voice 1, Voice 2\nRU\nIs it ready? Yes it is.\n\nnote\n")

    await transcript.split(split, into: ["A", "B"])
    #expect(try folder.text() == "00  Voice 1\nA\nIs it ready?\n\n03  Voice 2\nB\nYes it is.\n\nnote\n")
    #expect(try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int == 0o600)
    #expect(await transcript.speakers(of: [question])[0]?.label == "Voice 1", "the subtitles keep the whole phrase, in the colour of whoever said more")
    #expect(await transcript.splits().isEmpty)
}

@Test func aThirdVoiceSplitsAPartAgain() async throws {
    for comesDuringTheTranslation in [false, true] {
        let folder = Folder(), transcript = Transcript(folder: folder.url)
        defer { folder.remove() }
        try await transcript.add(phrase(0, "one two three four five six seven eight", at: 0, "RU"))
        await transcript.heard([turn(1, 0, 3), turn(2, 3, 5)])
        let first = try #require(await transcript.splits().first)
        #expect(first.english == ["one two three", "four five six seven eight"])
        if comesDuringTheTranslation {
            await transcript.heard([turn(1, 5, 8)])
            let before = try folder.text()
            await transcript.split(first, into: ["A", "B"])
            #expect(try folder.text() == before)
            let second = try #require(await transcript.splits().first)
            #expect(second.english == ["one two three", "four five", "six seven eight"])
            await transcript.split(second, into: ["A", "B", "C"])
        } else {
            await transcript.split(first, into: ["A", "X"])
            await transcript.heard([turn(1, 5, 8)])
            let second = try #require(await transcript.splits().first)
            #expect(second.english == ["four five", "six seven eight"] && second.previous == [Exchange(english: "one two three", translation: "A")])
            await transcript.split(second, into: ["B", "C"])
        }
        #expect(try folder.text() == "00  Voice 1\nA\none two three\n\n03  Voice 2\nB\nfour five\n\n05  Voice 1\nC\nsix seven eight\n\n")
    }
}

@Test func aBorderThatMovesByAWordLeavesOneNameInAPart() async throws {
    let folder = Folder(), transcript = Transcript(folder: folder.url)
    defer { folder.remove() }
    try await transcript.add(phrase(0, "one two three four five six seven eight", at: 0, "RU"))
    await transcript.heard([turn(1, 0, 3), turn(2, 5, 8)])
    await transcript.split(try #require(await transcript.splits().first), into: ["A", "B"])
    await transcript.heard([turn(2, 4, 5)])
    #expect(await transcript.splits().isEmpty)
    #expect(try folder.text() == "00  Voice 1\nA\none two three four five\n\n05  Voice 2\nB\nsix seven eight\n\n")
}

@Test(arguments: [false, true]) func aChangeOfTheLanguageKeepsTheOldPhrasesApart(changes: Bool) async throws {
    let folder = Folder(), transcript = Transcript(folder: folder.url)
    defer { folder.remove() }
    try await transcript.add(phrase(0, "one two three four five six seven eight", at: 0, "RU"))
    if changes { await transcript.changeLanguage() }
    await transcript.heard([turn(1, 0, 3), turn(2, 3, 8)])
    #expect(await transcript.splits().isEmpty == changes)
    try await transcript.add(phrase(1, "nine ten eleven twelve thirteen fourteen", at: 9, "ES"))
    await transcript.heard([turn(1, 9, 12), turn(2, 12, 15)])
    let split = try #require(await transcript.splits().first)
    #expect(split.english == ["nine ten eleven", "twelve thirteen fourteen"])
    #expect(split.previous == (changes ? [] : [Exchange(english: "one two three four five six seven eight", translation: "RU")]))
    #expect(try folder.files.count == 1)
}

@Test func anAnswerInTheOldLanguageComesTooLate() async throws {
    let folder = Folder(), transcript = Transcript(folder: folder.url)
    defer { folder.remove() }
    try await transcript.add(phrase(0, "one two three four five six seven eight", at: 0, "RU"))
    await transcript.heard([turn(1, 0, 3), turn(2, 3, 8)])
    let split = try #require(await transcript.splits().first), before = try folder.text()
    await transcript.changeLanguage()
    await transcript.split(split, into: ["A", "B"])
    #expect(try folder.text() == before)
}

@Test func whatCannotBeSplitStaysWhole() async throws {
    let folder = Folder(), transcript = Transcript(folder: folder.url)
    defer { folder.remove() }
    try await transcript.add(phrase(0, "one two three four", at: 0))
    try await transcript.add(phrase(1, "This is what I say.", at: 10), by: "Me", isMine: true)
    await transcript.heard([turn(1, 0, 3), turn(2, 3, 4), turn(1, 10, 12), turn(2, 12, 15)])
    #expect(await transcript.splits().isEmpty, "one word, the words of the user")

    try await transcript.add(phrase(3, "Is it ready? Yes it is.", at: 30, "RU"))
    await transcript.heard([turn(1, 30, 33), turn(2, 33, 36)])
    let split = try #require(await transcript.splits().first), before = try folder.text()
    await transcript.split(split, into: ["A"])
    await transcript.split(split, into: ["A", ""])
    #expect(try folder.text() == before)
    let file = try folder.files[0], edited = try String(contentsOf: file, encoding: .utf8).replacing("RU\n", with: "EDITED\n")
    try Data(edited.utf8).write(to: file)
    await transcript.split(split, into: ["A", "B"])
    #expect(try String(contentsOf: file, encoding: .utf8) == edited)
}

/// Looked for anew at each phrase, it would make the file be written again until the end of the call.
@Test func anEntryTheUserEditedStays() async throws {
    let folder = Folder(), transcript = Transcript(folder: folder.url)
    defer { folder.remove() }
    try await transcript.add(phrase(0, "Is it ready now?", at: 0))
    await transcript.heard([turn(1, 0, 4)])
    let file = try folder.files[0], edited = try String(contentsOf: file, encoding: .utf8).replacing("Voice 1", with: "Kate from sales")
    try Data(edited.utf8).write(to: file)
    // The voice gets a name: the label of the entry would change.
    try await transcript.add(phrase(1, "Anna, is it ready?", at: 10))
    await transcript.heard([turn(2, 10, 14)])
    try await transcript.add(phrase(2, "Yes it is.", at: 15))
    await transcript.heard([turn(1, 15, 18)])
    #expect(try folder.text() == "00  Kate from sales\nIs it ready now?\n\n10  Voice 2\nAnna, is it ready?\n\n15  Anna?\nYes it is.\n\n")
    let before = try FileManager.default.attributesOfItem(atPath: file.path)[.systemFileNumber] as? Int
    await transcript.heard([turn(2, 30, 31)])
    #expect(try FileManager.default.attributesOfItem(atPath: file.path)[.systemFileNumber] as? Int == before, "nothing to write")
}

@Test func aSplitKnowsThePhrasesBefore() async throws {
    for (gap, expected) in [(0.0, ["b", "c", "d"]), (20, [])] {
        let folder = Folder(), transcript = Transcript(folder: folder.url)
        defer { folder.remove() }
        for (index, text) in ["a", "b", "mine", "c", "d"].enumerated() { try await transcript.add(phrase(index, text, at: Double(index) * 2, text.uppercased()), isMine: text == "mine") }
        try await transcript.add(phrase(5, "Is it ready? Yes it is.", at: 10 + gap, "RU"))
        await transcript.heard([turn(1, 10 + gap, 13 + gap), turn(2, 13 + gap, 16 + gap)])
        #expect(await transcript.splits().first?.previous.map(\.english) == expected)
    }
}

@Test func anOldSplitDoesNotTouchTheNextFile() async throws {
    let folder = Folder(), transcript = Transcript(folder: folder.url)
    defer { folder.remove() }
    try await transcript.add(question)
    await transcript.heard([turn(1, 0, 3), turn(2, 3, 6)])
    let split = try #require(await transcript.splits().first)
    await transcript.end()
    try await transcript.add(phrase(1, "Is it ready? Yes it is.", at: 100, "RU"))
    let before = try [folder.text(0), folder.text(1)]
    await transcript.split(split, into: ["A", "B"])
    #expect(try [folder.text(0), folder.text(1)] == before)
}

@Test func namesAreGuessedTheSameAfterASplit() async throws {
    let folder = Folder(), transcript = Transcript(folder: folder.url)
    defer { folder.remove() }
    try await transcript.add(phrase(0, "Anna, is it ready? Yes it is.", at: 0, "RU"))
    await transcript.heard([turn(1, 0, 4), turn(2, 4, 7)])
    #expect(try folder.text().hasPrefix("00  Voice 1, Anna?\n"))
    await transcript.split(try #require(await transcript.splits().first), into: ["A", "B"])
    #expect(try folder.text() == "00  Voice 1\nA\nAnna, is it ready?\n\n04  Anna?\nB\nYes it is.\n\n")
}

@Test func onlyCallsCountAsNames() {
    func names(_ text: String) -> [String] { calls(in: text).map(\.name) }
    #expect(names("Anna, is it ready?") == ["Anna"] && calls(in: "So what do you think, Michael?").first?.word == 5)
    #expect(names("I'm wondering, Andrea, how did you go from this.") == ["Andrea"])
    #expect(names("Ryan is here and it is like Johnny was saying.") == [] && names("Sorry, what?") == [])
    #expect(names("What do you think, Vladimir?") == ["Vladimir"])
}

@Test func whoeverAnswersToANameHasIt() async throws {
    let folder = Folder(), transcript = Transcript(folder: folder.url, ignoring: ["Peter"])
    defer { folder.remove() }
    var phrases = [phrase(0, "Anna, is it ready?", at: 0), phrase(1, "Yes it is.", at: 5), phrase(2, "Peter, and yours?", at: 10), phrase(3, "Mine is not, Michael.", at: 14)]
    for index in phrases.indices { phrases[index].stage = .translated; try await transcript.add(phrases[index]) }
    await transcript.heard([turn(1, 0, 4), turn(2, 5, 8), turn(1, 10, 13), turn(2, 14, 18)])
    func labels() async -> [String] { await transcript.speakers(of: phrases).sorted { $0.key < $1.key }.map(\.value.label) }
    #expect(await labels() == ["Voice 1", "Anna?", "Voice 1", "Anna?"], "Peter is the user, nobody answered to Michael yet")

    var more = [phrase(4, "Good.", at: 19), phrase(5, "Thank you, Anna.", at: 21), phrase(6, "See you all.", at: 25)]
    for index in more.indices { more[index].stage = .translated; try await transcript.add(more[index]) }
    await transcript.heard([turn(1, 19, 20), turn(1, 21, 24), turn(2, 25, 28)])
    phrases += more
    #expect(await labels() == ["Michael?", "Anna", "Michael?", "Anna", "Michael?", "Michael?", "Anna"], "a second answer removes the question mark")
    #expect(await transcript.speakers(of: phrases)[1]?.number == 2)

    // The user may have answered during a long silence.
    #expect(guessNames(in: [Said(words: phrases[0].words, voices: [1, 1, 1, 1], calls: [("Anna", 0)], isMine: false), Said(words: phrase(1, "Next one.", at: 9).words, voices: [2, 2], calls: [], isMine: false)], ignoring: []).isEmpty)
}

@Test func aPhraseHasOneVoice() async throws {
    let folder = Folder(), transcript = Transcript(folder: folder.url), long = phrase(1, "one two three four five six seven eight nine ten", at: 10)
    defer { folder.remove() }
    var first = phrase(0, "Is it ready now?", at: 0)
    first.stage = .translated
    try await transcript.add(first)
    func voice(_ phrase: Phrase) async -> String? { await transcript.speakers(of: [phrase])[phrase.id]?.label }
    await transcript.heard([turn(5, 0, 4), turn(5, 7, 10.9)])
    #expect(await voice(long) == nil, "less than a second is the end of the turn before")
    await transcript.heard([turn(3, 11, 12)])
    #expect(await voice(long) == "Voice 2", "the phrase is still being said")
    await transcript.heard([turn(5, 12, 18)])
    #expect(await voice(long) == "Voice 2", "the colour does not change under the words")

    // Once the phrase is in the transcript, whoever said more has it.
    var said = long
    said.stage = .translated
    try await transcript.add(said)
    #expect(await voice(said) == "Voice 1")
    await transcript.heard([turn(3, 18, 20)])
    #expect(await voice(said) == "Voice 1", "a few words of another person change nothing")
}

/// Every second of sound that is not silent is a turn of voice 1.
private actor FakeVoices: VoiceSession {
    private var position = 0.0
    private let ended: @Sendable (Int) -> Void
    init(ended: @escaping @Sendable (Int) -> Void = { _ in }) { self.ended = ended }
    func append(_ samples: [Float]) -> [Turn] {
        defer { position += 1 }
        return samples[0] == 0 ? [] : [Turn(voice: 1, start: position, end: position + 1)]
    }
    func finish() -> [Turn] { ended(Int(position)); return [] }
}

@Test func voicesKeepTheirTimesThroughGapsAndSilence() async {
    let (sound, input) = AsyncStream.makeStream(of: AudioChunk.self), now = SuspendingClock.now, heard = Mutex<[Turn]>([]), (ends, end) = AsyncStream.makeStream(of: Int.self)
    // Seconds of sound: speech, a gap, speech, long silence, speech, 11 minutes of nothing, speech.
    let seconds = [0, 1, 5] + Array(6..<16) + [16, 700]
    for second in seconds {
        let isSilent = (6..<16).contains(second)
        input.yield(AudioChunk(startSample: Int64(second) * 16_000, samples: Array(repeating: isSilent ? 0 : 0.5, count: 16_000), capturedAt: now + .seconds(second + 1)))
    }
    input.finish()
    let began = Date.now.timeIntervalSince1970 - (SuspendingClock.now - now) / .seconds(1)
    await followVoices(in: sound, while: { true }, load: { FakeVoices { end.yield($0) } }) { turns in heard.withLock { $0 += turns } }
    let turns = heard.withLock { $0 }
    #expect(turns.map { Int(($0.start - began).rounded()) } == [0, 1, 5, 16, 700])
    #expect(Set(turns.prefix(4).map(\.voice)).count == 1 && turns[4].voice != turns[0].voice, "a new session has new numbers")
    end.finish()
    #expect(await ends.reduce(into: []) { $0.append($1) } == [5, 1], "silence is skipped after its first second")
}

@Test func voicesAreLookedForOnlyWhileWanted() async {
    let (sound, input) = AsyncStream.makeStream(of: AudioChunk.self), now = SuspendingClock.now, asked = Mutex(0), loads = Mutex(0), heard = Mutex<[Turn]>([])
    for second in 0..<9 { input.yield(AudioChunk(startSample: Int64(second) * 16_000, samples: Array(repeating: 0.5, count: 16_000), capturedAt: now + .seconds(second + 1))) }
    input.finish()
    let began = Date.now.timeIntervalSince1970 - (SuspendingClock.now - now) / .seconds(1)
    // Saving is turned on after 3 s, off after 5 s and on again after 7 s.
    await followVoices(in: sound, while: { asked.withLock { defer { $0 += 1 }; return [3, 4, 7, 8].contains($0) } }, load: { loads.withLock { $0 += 1 }; return FakeVoices() }) { turns in heard.withLock { $0 += turns } }
    #expect(heard.withLock { $0 }.map { Int(($0.start - began).rounded()) } == [3, 4, 7, 8])
    #expect(loads.withLock { $0 } == 2, "the model is in memory only while it is wanted")
}
