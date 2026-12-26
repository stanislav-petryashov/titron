import Foundation

/// One subtitle. The same `id` comes again each time its text changes.
public struct Phrase: Sendable, Identifiable, Equatable {
    public enum Stage: Sendable { case speaking, spoken, translated }
    public let id: Int
    public var translation = ""
    /// The English words. Their times are seconds since 1970, so words of two tracks can be compared.
    public var words: [Word] = []
    public var english: String { words.map(\.text).joined(separator: " ") }
    /// How many first words of the translation stay in the next drafts. Only the final translation may replace them.
    public var settled = 0
    /// `spoken`: the English will not change. `translated`: nothing will.
    public var stage = Stage.speaking
}

/// Sound -> English words -> phrases -> translation, for one track.
///
/// The translator runs one request at a time: finished phrases in order, then the newest draft of the open one.
public actor Pipeline {
    public struct Metrics: Sendable {
        /// From the end of a word in the air to the word on the screen, to its first translation, and from the end of a phrase to the final translation.
        public var english = LatencyHistogram(), translation = LatencyHistogram(), final = LatencyHistogram()
        public var phrases = 0, translations = 0, failures = 0
        /// Words of the translation shown and then changed, and those that stayed.
        public var erased = 0, kept = 0
    }
    private struct Job {
        let phrase: Phrase, words: [Word], soundStart: SuspendingClock.Instant
        var seen: [SuspendingClock.Instant] = [], read: [SuspendingClock.Instant] = []
    }

    /// Subtitles in the order they change. Ends with the sound.
    public nonisolated let phrases: AsyncStream<Phrase>
    public private(set) var metrics = Metrics()
    /// Loudness of the last 100 ms, from 0 (-60 dB and quieter) to 1.
    public private(set) var level = 0.0
    /// Translations that failed one after another.
    public private(set) var failuresInARow = 0
    private let output: AsyncStream<Phrase>.Continuation
    private let source: any AudioSource, speech: any SpeechSession, translator: any Translator, copy: AsyncStream<AudioChunk>.Continuation?

    /// Final words of the open phrase, then the word being spoken.
    private var words: [Word] = [], pending: Word?
    /// The pending word already went out with a closed phrase, so it is skipped when it becomes final.
    private var pendingUsed = false
    private var open = Phrase(id: 0)
    private var utteranceStart: Double?, nextSample: Int64 = 0, silence = 0.0
    private var draftTime = 0.0, draftWords = 0
    /// When the sound at position 0 was in the air. Moves when sound is lost.
    private var soundStart = SuspendingClock.now
    /// When each word of the open phrase appeared in English and in the translation.
    private var seen: [SuspendingClock.Instant] = [], read: [SuspendingClock.Instant] = []

    private var finals: [Job] = [], draft: Job?, worker: Task<Void, Never>?
    private var running: (text: String, task: Task<String, any Error>)?
    /// Not a subtitle: gives way to them.
    private var part: Task<String, any Error>?, hasEnded = false
    /// The last translated phrases, oldest first, and the end of the newest one.
    private var previous: [Exchange] = [], previousEnd = -Double.infinity
    /// The last answer for the phrase being translated. `free`: made without a fixed opening.
    private var last = (phrase: -1, source: "", answer: "", free: true), fixed = ""
    /// The last draft was not shown. The next one is, or the words would be late by seconds.
    private var isHeld = false

    /// `copy`: gets the sound too, for the voices, which must never hold the subtitles up.
    public init(source: any AudioSource, speech: any SpeechSession, translator: any Translator, copy: AsyncStream<AudioChunk>.Continuation? = nil) {
        (phrases, output) = AsyncStream.makeStream()
        self.source = source
        self.speech = speech
        self.translator = translator
        self.copy = copy
    }

    /// Returns when the source ends and everything is translated, also when it ends with an error. To end a session early, stop the source.
    public func run() async throws {
        defer { output.finish(); hasEnded = true }
        var failure: (any Error)?
        do {
            try await source.start()
            while let chunk = try await source.next() {
                copy?.yield(chunk)
                try await hear(chunk)
            }
        } catch {
            failure = error
            await source.stop()
        }
        do { try await endUtterance() } catch { failure = failure ?? error }
        while let worker { await worker.value }
        if let failure { throw failure }
    }

    // MARK: Recognition

    private func hear(_ chunk: AudioChunk) async throws {
        let start = Double(chunk.startSample) / AudioChunk.sampleRate, end = start + Double(chunk.samples.count) / AudioChunk.sampleRate
        if chunk.startSample != nextSample { try await endUtterance() }  // Sound was lost.
        nextSample = chunk.startSample + Int64(chunk.samples.count)
        level = chunk.level
        soundStart = chunk.capturedAt - .seconds(end)
        silence = chunk.isSilent ? silence + end - start : 0
        if silence >= phrasePause { return try await endUtterance() }  // Nothing plays: the recogniser rests.
        if utteranceStart == nil { utteranceStart = start }
        let update = try await speech.append(chunk.samples)
        if update.pending != pending?.text ?? "" || !update.words.isEmpty {
            pending = update.pending.isEmpty ? nil : Word(update.pending, start: end - speech.lookahead, end: end - speech.lookahead)
        }
        add(update.words)
        while let last = heard.last, let count = phraseEnd(heard, silence: end - last.end) { close(count) }
        show(heard)
        let count = heard.count
        if count >= 3, count != draftWords, end - draftTime >= 0.5 {
            draftTime = end
            draftWords = count
            draft = Job(phrase: open, words: heard, soundStart: soundStart)
            work()
        }
    }

    private var heard: [Word] { words + (pendingUsed ? [] : [pending].compactMap(\.self)) }

    private func add(_ new: [Word]) {
        guard !new.isEmpty, let utteranceStart else { return }
        words += new.dropFirst(pendingUsed ? 1 : 0).map { Word($0.text, start: $0.start + utteranceStart, end: $0.end + utteranceStart) }
        pendingUsed = false
    }

    private func endUtterance() async throws {
        guard let start = utteranceStart else { return }
        var rest: [Word] = [], failure: (any Error)?
        do { rest = try await speech.finish() } catch { failure = error }  // The words heard before it are still a phrase.
        let soundEnd = Double(nextSample) / AudioChunk.sampleRate - silence
        // After a sound without speech, such as an alert, the recogniser writes "yes" when the utterance ends, long after the sound.
        let isFalse = words.isEmpty && pending == nil && rest.first.map { start + $0.start - soundEnd > 0.5 } ?? false
        if !isFalse { add(rest) }
        utteranceStart = nil
        pending = nil
        pendingUsed = false
        if !words.isEmpty { close(words.count) }
        if let failure { throw failure }
    }

    private func close(_ count: Int) {
        let closed = Array(heard.prefix(count))
        show(closed)
        open.stage = .spoken
        output.yield(open)
        finals.append(Job(phrase: open, words: closed, soundStart: soundStart, seen: Array(seen.prefix(count)), read: Array(read.prefix(count))))
        draft = nil
        if running?.text != open.english { running?.task.cancel() }
        if count > words.count { pendingUsed = true }
        words.removeFirst(min(count, words.count))
        seen.removeFirst(count)
        read.removeFirst(min(count, read.count))
        draftWords = 0
        open = Phrase(id: open.id + 1)
        work()
    }

    private func show(_ words: [Word]) {
        while seen.count < words.count { seen.append(.now) }
        let text = words.map(\.text).joined(separator: " ")
        guard text != open.english else { return }
        let began = Date.now.timeIntervalSince1970 - (SuspendingClock.now - soundStart) / .seconds(1)
        open.words = words.map { Word($0.text, start: began + $0.start, end: began + $0.end) }
        output.yield(open)
    }

    // MARK: Translation

    private func work() {
        guard worker == nil else { return }
        part?.cancel()
        worker = Task { await translateAll() }
    }

    /// Translates the parts of an earlier phrase, one after another, while no subtitle waits. Works also after `run()` has ended.
    /// nil if a translation fails or the task is cancelled.
    public func translate(_ parts: [String], after previous: [Exchange]) async -> [String]? {
        var previous = previous, answers: [String] = []
        while answers.count < parts.count {
            // The first draft comes with the third word: before it there is time, and the prompt cache of the drafts is not spoiled.
            guard worker == nil, hasEnded || heard.count < 3 else {
                do { try await Task.sleep(for: .milliseconds(200)) } catch { return nil }
                continue
            }
            let text = parts[answers.count], task = Task { [translator, previous] in try await translator.translate(text, after: previous, fixed: "") }
            part = task
            do {
                let answer = try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
                if answer.isEmpty { return nil }
                answers.append(answer)
                previous = previous.suffix(contextPhrases - 1) + [Exchange(english: text, translation: answer)]
            } catch is CancellationError where !Task.isCancelled {} catch { return nil }
        }
        return answers
    }

    private func translateAll() async {
        while let job = finals.first ?? draft {
            if finals.isEmpty { draft = nil } else { finals.removeFirst() }
            await translate(job)
        }
        worker = nil
    }

    private func translate(_ job: Job) async {
        let text = job.phrase.english, isFinal = job.phrase.stage == .spoken
        if last.phrase != job.phrase.id { (last, fixed, isHeld) = ((job.phrase.id, "", "", true), "", false) }
        // Words two drafts agreed on open the next draft, so they stop flickering. In a final this costs quality.
        let opening = isFinal ? "" : fixed
        var answer: String?
        if text == last.source, last.free || !isFinal {
            answer = last.answer
        } else {
            if job.words[0].start - previousEnd >= contextLife { previous = [] }
            let task = Task { [translator, previous] in try await translator.translate(text, after: previous, fixed: opening) }
            if !isFinal { running = (text, task) }
            do {
                answer = try await task.value
                metrics.translations += 1
                failuresInARow = 0
            } catch is CancellationError {} catch {
                metrics.failures += 1
                failuresInARow += 1
            }
            running = nil
        }
        var agreed = ""
        if let answer {
            agreed = agreedWords(last.answer, answer)
            if agreed.count > fixed.count { fixed = agreed }
            last = (job.phrase.id, text, answer, opening.isEmpty)
        }
        if isFinal { finish(job, answer) } else if let answer, job.phrase.id == open.id {
            isHeld = !isHeld && !replaces(answer, open.translation, agreed: agreed)
            if isHeld { return }
            count(from: open.translation, to: answer)
            open.translation = answer
            open.settled = fixed.split(separator: " ").count
            while read.count < job.words.count { read.append(.now) }
            output.yield(open)
        }
    }

    /// Without an answer the last draft stays.
    private func finish(_ job: Job, _ answer: String?) {
        var phrase = job.phrase
        if let answer { count(from: phrase.translation, to: answer); phrase.translation = answer }
        phrase.stage = .translated
        phrase.settled = phrase.translation.split(separator: " ").count
        output.yield(phrase)
        if !phrase.translation.isEmpty {
            previous = previous.suffix(contextPhrases - 1) + [Exchange(english: phrase.english, translation: phrase.translation)]
            previousEnd = job.words.last!.end
        }
        let now = SuspendingClock.now
        func delay(_ word: Word, _ shown: SuspendingClock.Instant) -> Double { (shown - job.soundStart) / .seconds(1) - word.end }
        for (index, word) in job.words.enumerated() {
            metrics.english.add(delay(word, job.seen[index]))
            metrics.translation.add(delay(word, index < job.read.count ? job.read[index] : now))
        }
        metrics.final.add(delay(job.words.last!, now))
        metrics.phrases += 1
        metrics.kept += phrase.translation.split(separator: " ").count
    }

    private func count(from old: String, to new: String) {
        metrics.erased += old.split(separator: " ").count - sharedWords(old, new).count
    }
}

/// A shorter pause splits sentences and makes the translation worse.
let phrasePause = 2.0
private let fullStopPause = 0.7
let contextLife = 15.0
/// With one phrase a misheard word is repaired less often: "cash in front of SQL" stayed cash.
let contextPhrases = 3

/// How many words of an unfinished phrase make a finished one: up to a full stop, all of them in a pause, or, after 10 s without either,
/// up to the last comma or the last word but one. The last word may still change, so its own full stop counts only after a short pause.
func phraseEnd(_ words: [Word], silence: Double) -> Int? {
    func ends(_ word: Word, with marks: String) -> Bool { word.text.last.map(marks.contains) ?? false }
    guard let first = words.first, let last = words.last else { return nil }
    let earlier = words.indices.dropLast()
    if let stop = earlier.dropFirst(2).first(where: { ends(words[$0], with: ".?!…") }) { return stop + 1 }
    if silence >= (ends(last, with: ".?!…") ? fullStopPause : phrasePause) { return words.count }
    guard last.end - first.start > 10, words.count > 1 else { return nil }
    return earlier.dropFirst(5).last { ends(words[$0], with: ",") }.map { $0 + 1 } ?? words.count - 1
}

private func sharedWords(_ a: String, _ b: String) -> [Substring] {
    zip(a.split(separator: " "), b.split(separator: " ")).prefix { $0 == $1 }.map(\.0)
}

/// Words two answers share from the start, without the last shared one: it may still change its ending.
func agreedWords(_ a: String, _ b: String) -> String {
    sharedWords(a, b).dropLast().joined(separator: " ")
}

/// A draft that changes two or more words on the screen waits for the next one, which may take the change back.
func replaces(_ answer: String, _ shown: String, agreed: String) -> Bool {
    let same = sharedWords(shown, answer).count
    return shown.split(separator: " ").count - same < 2 || agreed.split(separator: " ").count > same
}
