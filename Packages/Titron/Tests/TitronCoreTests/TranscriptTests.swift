import Foundation
@testable import TitronCore
import Testing

@Test func aLongPauseStartsANewFile() async throws {
    let folder = URL.temporaryDirectory.appending(path: UUID().uuidString), transcript = Transcript(folder: folder), files = FileManager.default
    defer { try? files.removeItem(at: folder) }
    let start = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 14, minute: 5, second: 7)))
    func phrase(_ english: String, _ translation: String, after seconds: Double) -> Phrase {
        var phrase = Phrase(id: 0)
        (phrase.translation, phrase.words) = (translation, [Word(english, start: start.timeIntervalSince1970 + seconds, end: 0)])
        return phrase
    }
    try await transcript.add(phrase("Hello.", "Привет.", after: 0))
    try await transcript.add(phrase("Not translated.", "", after: 599))
    try await transcript.add(phrase("Next call.", "", after: 1_300), by: "Я")
    try await transcript.add(phrase("Да", "Да.", after: 1_301))
    try await transcript.add(phrase("Twenty.", "20.", after: 1_302))
    #expect(try files.contentsOfDirectory(atPath: folder.path).sorted() == ["2026-12-24 14.05.txt", "2026-12-24 14.26.txt"])
    let first = folder.appending(path: "2026-12-24 14.05.txt")
    #expect(try String(contentsOf: first, encoding: .utf8) == "14:05:07\nПривет.\nHello.\n\n14:15:06\nNot translated.\n\n")
    #expect(try String(contentsOf: folder.appending(path: "2026-12-24 14.26.txt"), encoding: .utf8) == "14:26:47  Я\nNext call.\n\n14:26:48\nДа.\n\n14:26:49\n20.\nTwenty.\n\n")
    #expect(try files.attributesOfItem(atPath: first.path)[.posixPermissions] as? Int == 0o600)
    #expect(try files.attributesOfItem(atPath: folder.path)[.posixPermissions] as? Int == 0o700)
}

@Test func anEndStartsANewFileInTheSameMinute() async throws {
    let folder = URL.temporaryDirectory.appending(path: UUID().uuidString), transcript = Transcript(folder: folder)
    defer { try? FileManager.default.removeItem(at: folder) }
    var phrase = Phrase(id: 0)
    phrase.words = [Word("Hello.", start: 1_800_000_000, end: 1_800_000_001)]
    try await transcript.add(phrase)
    try await transcript.add(phrase)
    await transcript.end()
    try await transcript.add(phrase)
    let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted { $0.count < $1.count }
    #expect(names.count == 2)
    #expect(names.last?.hasSuffix(" (2).txt") == true)
}

@Test func aBorderSendsLaterPhrasesToANewFile() async throws {
    let folder = URL.temporaryDirectory.appending(path: UUID().uuidString), transcript = Transcript(folder: folder), start = 1_800_000_000.0
    defer { try? FileManager.default.removeItem(at: folder) }
    func add(_ text: String, at second: Double) async throws {
        var phrase = Phrase(id: 0)
        phrase.words = [Word(text, start: start + second, end: start + second + 1)]
        try await transcript.add(phrase)
    }
    try await add("video", at: 0)
    await transcript.end(at: start + 60)
    try await add("still translated", at: 58)
    await transcript.end(at: start + 120)
    try await add("call", at: 61)
    try await add("call goes on", at: 90)
    try await add("next", at: 125)
    await transcript.end(at: start + 124)
    try await add("next goes on", at: 130)
    let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).sorted { $0.path < $1.path }
    #expect(try files.map { try String(contentsOf: $0, encoding: .utf8).split(separator: "\n").enumerated().filter { $0.offset % 2 == 1 }.map { String($0.element) } } == [["video", "still translated"], ["call", "call goes on"], ["next", "next goes on"]])
}

@Test func theFileIsCalledByTheNames() async throws {
    let folder = URL.temporaryDirectory.appending(path: UUID().uuidString), transcript = Transcript(folder: folder, ignoring: ["Peter"]), start = 1_800_000_000.0
    defer { try? FileManager.default.removeItem(at: folder) }
    func name() throws -> String { try FileManager.default.contentsOfDirectory(atPath: folder.path).joined(separator: "|").replacing(/^[\d-]+ [\d.]+\d/, with: "") }
    func say(_ text: String, _ voice: Int, at second: Double) async throws {
        var phrase = Phrase(id: 0)
        phrase.words = text.split(separator: " ").enumerated().map { Word(String($1), start: start + second + Double($0), end: start + second + Double($0) + 0.8) }
        try await transcript.add(phrase)
        await transcript.heard([Turn(voice: voice, start: start + second, end: start + second + Double(phrase.words.count))])
    }
    try await say("Anna, is it ready?", 1, at: 0)
    try await say("Yes it is.", 2, at: 5)
    #expect(try name() == ".txt", "Anna? is only a guess")
    try await say("Thank you, Anna.", 1, at: 9)
    try await say("See you all.", 2, at: 13)
    #expect(try name() == " Anna.txt")
    for second in [17.0, 25] {
        try await say("Peter, are you there?", 1, at: second)
        try await say("Yes I am.", 3, at: second + 4)
    }
    #expect(try name() == " Anna.txt", "the user is left out")
    let file = try #require(try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).first)
    #expect(try String(contentsOf: file, encoding: .utf8).contains("  Anna\nYes it is."))
}

@Test func aDeletedFileIsMadeAgain() async throws {
    let folder = URL.temporaryDirectory.appending(path: UUID().uuidString), transcript = Transcript(folder: folder)
    defer { try? FileManager.default.removeItem(at: folder) }
    try await transcript.add(Phrase(id: 0))
    try FileManager.default.removeItem(at: folder)
    try await transcript.add(Phrase(id: 1))
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).count == 1)
}

@Test func whatCouldNotBeWrittenIsWrittenLater() async throws {
    let folder = URL.temporaryDirectory.appending(path: UUID().uuidString), transcript = Transcript(folder: folder), files = FileManager.default
    defer { try? files.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path); try? files.removeItem(at: folder) }
    func add(_ text: String, at second: Double) async throws {
        var phrase = Phrase(id: 0)
        phrase.words = [Word(text, start: 1_800_000_000 + second, end: 1_800_000_001 + second)]
        try await transcript.add(phrase)
    }
    func written() throws -> [String] {
        try files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).flatMap { try String(contentsOf: $0, encoding: .utf8).split(separator: "\n").map(String.init).filter { !$0.contains(":") } }
    }
    // No file can be made, at the start of a conversation.
    try files.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o500])
    await #expect(throws: (any Error).self) { try await add("one", at: 0) }
    try files.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
    try await add("two", at: 2)
    #expect(try written() == ["one", "two"])

    // The file cannot be opened, in the middle. The last words wait for no next phrase.
    let file = try #require(try files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).first)
    try files.setAttributes([.posixPermissions: 0o400], ofItemAtPath: file.path)
    await #expect(throws: (any Error).self) { try await add("three", at: 4) }
    try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    await transcript.end()
    #expect(try written() == ["one", "two", "three"])
}

@Test func anEndlessTalkGoesOnInANewFile() async throws {
    let folder = URL.temporaryDirectory.appending(path: UUID().uuidString), transcript = Transcript(folder: folder)
    defer { try? FileManager.default.removeItem(at: folder) }
    for minute in stride(from: 0.0, through: 200, by: 5) {
        var phrase = Phrase(id: 0)
        phrase.words = [Word("Hello.", start: 1_800_000_000 + minute * 60, end: 1_800_000_001 + minute * 60)]
        try await transcript.add(phrase)
    }
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).count == 2)
}

@Test(arguments: [true, false]) func phrasesBeforeTheTickComeFirst(folderCanBeMade: Bool) async throws {
    let folder = URL.temporaryDirectory.appending(path: UUID().uuidString), transcript = Transcript(folder: folder)
    defer { try? FileManager.default.removeItem(at: folder) }
    let phrases = ["one", "two", "three"].enumerated().map { index, text in
        var phrase = Phrase(id: index)
        phrase.words = [Word(text, start: 1_800_000_000 + Double(index) * 20, end: 1_800_000_001 + Double(index) * 20)]
        return phrase
    }
    if folderCanBeMade { try await transcript.add(earlier: Array(phrases.prefix(2))) } else {
        try Data().write(to: folder)
        await #expect(throws: (any Error).self) { try await transcript.add(earlier: Array(phrases.prefix(2))) }
        try FileManager.default.removeItem(at: folder)
    }
    try await transcript.add(phrases[2])
    let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
    #expect(files.count == 1)
    let lines = try String(contentsOf: files[0], encoding: .utf8).split(separator: "\n").map(String.init)
    #expect(lines.enumerated().filter { $0.offset % 2 == 1 }.map(\.element) == ["one", "two", "three"])
    #expect(lines.enumerated().filter { $0.offset % 2 == 0 }.map { $0.element.suffix(2) } == ["00", "20", "40"], "their own times and no speaker")
}
