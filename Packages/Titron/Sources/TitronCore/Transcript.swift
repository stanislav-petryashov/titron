import Foundation

/// The conversation: who says what. Writes it to a plain text file when the user wants it, one per conversation: 10 minutes without a phrase, or `end(at:)`, end it. The time is that of the first word.
/// The voice of a phrase is known later than its text, so its label is put into the file afterwards. A phrase of several people is then split: each gets an entry.
public actor Transcript {
    /// `number` is 1 for the first voice of the conversation.
    public struct Speaker: Sendable, Equatable {
        public let number: Int, label: String
    }
    /// A phrase of several people, cut where the voice changes. The parts need translations of their own.
    public struct Split: Sendable {
        public let english: [String], previous: [Exchange]
        let id: Int, ranges: [Range<Int>]
    }
    private struct Entry {
        let id: Int, phrase: Phrase
        /// The words of the phrase on the screen, and which of them are here.
        let whole: [Word], range: Range<Int>
        let time: String, lines: [String]
        var said: Said
        /// Written in the file now.
        var speaker: String
        /// By the user, in the file: it stays as they left it.
        var isEdited = false
        /// How it was last offered to be split. The same split is not offered again: it is at work, has failed, or the user has edited the entry.
        var offered: [Range<Int>] = []
        var head: String { time + (speaker.isEmpty ? "" : "  \(speaker)") + "\n\(lines.first ?? "")\n" }
        var block: String { head + lines.dropFirst().map { $0 + "\n" }.joined() + "\n" }
    }

    private let folder: URL, label: @Sendable (Int) -> String, ignored: Set<String>
    private var file: URL?, began = Date.distantPast, last = Date.distantPast
    /// Moments, in seconds since 1970, after which a phrase starts a new conversation.
    private var borders: [Double] = []
    /// Entries the disk did not take. They go before the next one.
    private var unwritten = ""
    /// The name of the file without the people.
    private var title = ""
    private var entries: [Entry] = [], turns: [Turn] = []
    /// How many first entries are in a former language. They stay as they are and are not shown to the translator.
    private var former = 0
    /// Goes on in the next conversation: a split of the last one must not find an entry here.
    private var nextID = 0
    /// The voices of the conversation, in the order they appeared, and their names, guessed from the talk.
    private var known: [Int] = [], guesses: [Int: (name: String, answers: Int)] = [:]

    /// `label`: how the voice number 1, 2 and so on is called. `ignored`: names that are not looked for, such as that of the user.
    public init(folder: URL, ignoring ignored: [String] = [], label: @escaping @Sendable (Int) -> String = { "Voice \($0)" }) {
        (self.folder, self.label, self.ignored) = (folder, label, Set(ignored.map { $0.lowercased() }))
    }

    /// The next phrase said after `time` starts a new conversation.
    public func end(at time: Double = -.infinity) {
        // A call is noticed some seconds after its start. The end of the one before may have begun this conversation already.
        if time < began.timeIntervalSince1970, time.isFinite { return }
        borders.append(time)
        try? write()
    }

    /// Each phrase goes to the disk at once, so a crash loses nothing. `speaker`: until the voice is known. `isMine`: said by the user, so no voice is looked for.
    public func add(_ phrase: Phrase, by speaker: String = "", isMine: Bool = false) throws {
        let start = phrase.words.first.map { Date(timeIntervalSince1970: $0.start) } ?? .now
        let isNext = borders.contains { $0 <= start.timeIntervalSince1970 }
        borders.removeAll { $0 <= start.timeIntervalSince1970 }
        // Each phrase looks through the whole conversation, so one that never pauses is cut after three hours.
        if isNext || start.timeIntervalSince(last) > 600 || start.timeIntervalSince(began) > 10_800 {
            try? write()
            unwritten = ""
            (file, began, entries, former, known, guesses) = (nil, start, [], 0, [], [:])
            turns.removeAll { $0.end < start.timeIntervalSince1970 }
        }
        last = max(last, start)
        let calls = isMine ? [] : calls(in: phrase.english)
        entries.append(entry(phrase, 0..<phrase.words.count, of: phrase.words, calls: calls, by: speaker, isMine: isMine))
        defer { relabel() }
        if file == nil { title = newTitle(text(start, "yyyy-MM-dd HH.mm")) }
        unwritten += entries.last!.block
        try write()
    }

    /// Phrases said before the user turned saving on. One call of the actor, so no newer phrase comes between.
    public func add(earlier phrases: [Phrase]) throws {
        var failure: (any Error)?
        for phrase in phrases { do { try add(phrase) } catch { failure = error } }  // What the disk did not take waits for the next one.
        if let failure { throw failure }
    }

    private func write() throws {
        guard !unwritten.isEmpty else { return }
        let file = file ?? url(title)
        // Closed to other users of this Mac from the first moment.
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let descriptor = open(file.path, O_WRONLY | O_APPEND | O_CREAT | O_NOFOLLOW, 0o600)
        guard descriptor >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        self.file = file
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true), length = try handle.seekToEnd()
        do { try handle.write(contentsOf: Data(unwritten.utf8)) } catch {
            try? handle.truncate(atOffset: length)  // Not half of an entry: all of it is written again.
            throw error
        }
        unwritten = ""
    }

    /// The next phrases are translated into another language.
    public func changeLanguage() { former = entries.count }

    public func heard(_ new: [Turn]) {
        turns += new
        let start = (new.map(\.start).min() ?? .infinity) - 1
        for index in entries.indices where !entries[index].said.isMine && entries[index].whole.last.map({ $0.end >= start }) ?? false {
            entries[index].said.voices = voices(of: entries[index].whole, entries[index].range)
        }
        relabel()
    }

    /// Phrases of several people. Each comes once, and again only if a later turn cuts it differently.
    public func splits() -> [Split] {
        entries.indices.dropFirst(former).compactMap { index in
            let entry = entries[index], ranges = stretches(of: entry.said.voices)
            guard !entry.isEdited, ranges.count > 1, ranges.allSatisfy({ $0.count > 1 }), ranges != entry.offered else { return nil }
            entries[index].offered = ranges
            return Split(english: ranges.map { text(of: entry.phrase.words[$0]) }, previous: phrases(before: index), id: entry.id, ranges: ranges)
        }
    }

    /// Puts one entry for each part in the place of the whole one. `translations`: of `english`.
    /// Nothing changes if the voices are known better by now, or if the user has edited the entry.
    public func split(_ split: Split, into translations: [String]) {
        guard let file, let index = entries.firstIndex(where: { $0.id == split.id }), index >= former, stretches(of: entries[index].said.voices) == split.ranges, translations.count == split.ranges.count, !translations.contains("") else { return }
        let old = entries[index]
        let parts = zip(split.ranges, translations).map { range, translation in
            var phrase = old.phrase
            phrase.words = Array(old.phrase.words[range])
            phrase.translation = translation
            let calls = old.said.calls.filter { range.contains($0.word) }.map { (name: $0.name, word: $0.word - range.lowerBound) }
            let speaker = old.said.voices[range.lowerBound].map(name(of:)) ?? ""
            return entry(phrase, old.range.lowerBound + range.lowerBound..<old.range.lowerBound + range.upperBound, of: old.whole, calls: calls, by: speaker, isMine: false)
        }
        guard var text = try? String(contentsOf: file, encoding: .utf8), let place = text.range(of: old.block, options: [.backwards, .literal]) else { return }
        text.replaceSubrange(place, with: parts.map(\.block).joined())
        guard (try? Data(text.utf8).write(to: file, options: .atomic)) != nil else { return }
        entries.replaceSubrange(index...index, with: parts)
        relabel()
    }

    private func entry(_ phrase: Phrase, _ range: Range<Int>, of whole: [Word], calls: [(name: String, word: Int)], by speaker: String, isMine: Bool) -> Entry {
        func letters(_ text: String) -> String { text.lowercased().filter { $0.isLetter || $0.isNumber } }
        // Russian speech comes back from the translator as it was.
        let original = letters(phrase.translation) == letters(phrase.english) && !phrase.translation.isEmpty ? "" : phrase.english
        let start = phrase.words.first.map { Date(timeIntervalSince1970: $0.start) } ?? .now
        let said = Said(words: phrase.words, voices: isMine ? [] : voices(of: whole, range), calls: calls, isMine: isMine)
        nextID += 1
        return Entry(id: nextID, phrase: phrase, whole: whole, range: range, time: text(start, "HH:mm:ss"), lines: [phrase.translation, original].filter { !$0.isEmpty }, said: said, speaker: speaker)
    }

    /// Always from the whole phrase, so that a split changes no voice. A later turn may move the border by a word: it stays in its part.
    private func voices(of whole: [Word], _ range: Range<Int>) -> [Int?] { withoutSingles(Array(TitronCore.voices(of: whole, in: turns)[range])) }

    private func text(of words: ArraySlice<Word>) -> String { words.map(\.text).joined(separator: " ") }

    /// The same context a phrase gets in the subtitles.
    private func phrases(before index: Int) -> [Exchange] {
        var found: [Exchange] = [], start = entries[index].phrase.words[0].start
        for entry in entries[former..<index].reversed() where !entry.said.isMine {
            guard found.count < contextPhrases, let first = entry.phrase.words.first, let last = entry.phrase.words.last, start - last.end < contextLife else { break }
            if !entry.phrase.translation.isEmpty { found.insert(Exchange(english: entry.phrase.english, translation: entry.phrase.translation), at: 0) }
            start = first.start
        }
        return found
    }

    /// One for each phrase: whoever said most of its words. Nobody while the voice is not known. A phrase that is still being said takes the first turn that has ended in it.
    public func speakers(of phrases: [Phrase]) -> [Int: Speaker] {
        var order = known
        return phrases.reduce(into: [:]) { result, phrase in
            var voices = entries.filter { $0.whole == phrase.words && !$0.said.isMine }.flatMap(\.said.voices).compactMap(\.self)
            // Less than a second is the end of the turn before, or a "yeah".
            if voices.isEmpty, let start = phrase.words.first?.start, let end = phrase.words.last?.end, let turn = turns.first(where: { min($0.end, end) - max($0.start, start) >= 1 }) { voices = [turn.voice] }
            order = (order + voices).distinct
            guard let voice = voices.distinct.max(by: { a, b in voices.count { $0 == a } < voices.count { $0 == b } }) else { return }
            let number = order.firstIndex(of: voice)! + 1
            result[phrase.id] = Speaker(number: number, label: known.contains(voice) ? name(of: voice) : label(number))
        }
    }

    /// One answer to a name can be a coincidence, so it gets a question mark.
    private func name(of voice: Int) -> String {
        guard let guess = guesses[voice] else { return label((known.firstIndex(of: voice) ?? 0) + 1) }
        return guess.name + (guess.answers > 1 ? "" : "?")
    }

    /// Changes only the lines written here: what the user typed into the file stays. A deleted file is not made again.
    private func relabel() {
        known = (known + entries.flatMap { $0.said.voices.compactMap(\.self) }).distinct
        guesses = guessNames(in: entries.map(\.said), ignoring: ignored)
        rename()
        // A label is a localized string: one for each entry of a long call would hold the next subtitle up.
        let names = Dictionary(uniqueKeysWithValues: known.map { ($0, name(of: $0)) })
        var changed = entries
        for index in changed.indices where !changed[index].isEdited {
            let speakers = changed[index].said.voices.compactMap(\.self).distinct.map { names[$0]! }
            if !speakers.isEmpty { changed[index].speaker = speakers.joined(separator: ", ") }
        }
        guard let file, unwritten.isEmpty, zip(entries, changed).contains(where: { $0.speaker != $1.speaker }), var text = try? String(contentsOf: file, encoding: .utf8) else { return }
        for (index, entry) in changed.enumerated() where entry.speaker != entries[index].speaker {
            if let place = text.range(of: entries[index].head, options: [.backwards, .literal]) { text.replaceSubrange(place, with: entry.head) } else {
                changed[index] = entries[index]
                changed[index].isEdited = true
            }
        }
        // After a failure the next turn tries again.
        if (try? Data(text.utf8).write(to: file, options: .atomic)) != nil { entries = changed }
    }

    /// The file is called by the time and the people in it, without guesses that are not sure. A file the user has renamed or deleted is left alone.
    private func rename() {
        guard let file else { return }
        let people = known.compactMap { guesses[$0].flatMap { $0.answers > 1 ? $0.name : nil } }.distinct
        let wanted = url(title + (people.isEmpty ? "" : " " + people.joined(separator: ", ")))
        guard wanted != file, !FileManager.default.fileExists(atPath: wanted.path), (try? FileManager.default.moveItem(at: file, to: wanted)) != nil else { return }
        self.file = wanted
    }

    private func url(_ name: String) -> URL { folder.appending(path: name + ".txt") }

    /// Two conversations may start in one minute.
    private func newTitle(_ name: String) -> String {
        let used = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return ([name] + (2...99).map { "\(name) (\($0))" }).first { title in !used.contains { $0 == title + ".txt" || $0.hasPrefix(title + " ") && !$0.hasPrefix(title + " (") } } ?? name
    }

    private func text(_ date: Date, _ format: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = format
        return formatter.string(from: date)
    }
}
