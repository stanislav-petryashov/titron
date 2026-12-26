import Testing
@testable import TitronCore

private func words(_ text: String, step: Double = 1) -> [Word] {
    text.split(separator: " ").enumerated().map { Word(String($1), start: Double($0) * step, end: Double($0) * step + 0.5) }
}

@Test func phraseEnds() {
    #expect(phraseEnd(words("We ship it. Then"), silence: 0) == 3)
    #expect(phraseEnd(words("Yes. We"), silence: 0) == nil)
    #expect(phraseEnd(words("Yes."), silence: 0.8) == 1)
    #expect(phraseEnd(words("We ship"), silence: 0.8) == nil)
    #expect(phraseEnd(words("We ship"), silence: 2) == 2)
    #expect(phraseEnd(words("a b c d e f, g h", step: 2), silence: 0) == 6)
    #expect(phraseEnd(words("a b c d e f g h", step: 2), silence: 0) == 7)
}

@Test func loudness() {
    func level(_ sample: Float) -> Double { AudioChunk(startSample: 0, samples: [sample, -sample]).level }
    #expect(level(0) == 0 && level(1) == 1 && abs(level(0.0316) - 0.5) < 0.01)
}

@Test func aRewriteWaitsForAgreement() {
    #expect(replaces("we ship it now", "we ship", agreed: "we"))          // Only new words.
    #expect(replaces("we ship them now", "we ship it", agreed: "we"))     // One word.
    #expect(!replaces("now they send it", "we ship it", agreed: ""))      // The first draft that says so.
    #expect(replaces("now they send it all", "we ship it", agreed: "now they send"))
    #expect(!replaces("we send it now", "we ship them", agreed: "we"))    // They agree only on what is already shown.
}

@Test func agreement() {
    #expect(agreedWords("мы делаем это", "мы делаем то") == "мы")
    #expect(agreedWords("", "мы") == "")
}

/// Loud 100 ms chunks; a number in the script is seconds of digital silence, nil is lost sound.
private actor Script: AudioSource {
    var chunks: [AudioChunk] = []

    init(_ parts: [Double?]) {
        var position: Int64 = 0
        for part in parts {
            guard let part else { position += 160_000; continue }
            for _ in 0..<Int((abs(part) * 10).rounded()) {
                chunks.append(AudioChunk(startSample: position, samples: [Float](repeating: part > 0 ? 0.5 : 0, count: 1_600)))
                position += 1_600
            }
        }
        chunks.reverse()
    }
    struct Broken: Error {}
    var breaks = false
    func breakAtTheEnd() { breaks = true }
    func start() {}
    func stop() { chunks = [] }
    func next() async throws -> AudioChunk? {
        try await Task.sleep(for: .milliseconds(1))
        if breaks, chunks.isEmpty { throw Broken() }
        return chunks.popLast()
    }
}

/// "Hears" one word of the text every 0.5 s of loud sound.
private actor Speech: SpeechSession {
    nonisolated let lookahead = 0.0
    private var text: [String], heard = 0, spoken = 0.0, clock = 0.0, first = 0
    private(set) var utterances = 0

    struct Broken: Error {}
    let breaks: Bool

    init(_ text: String, breaks: Bool = false) { (self.text, self.breaks) = (text.split(separator: " ").map(String.init), breaks) }
    func append(_ samples: [Float]) -> SpeechUpdate {
        clock += 0.1
        guard samples[0] > 0 else { return update([]) }
        spoken += 0.1
        guard spoken > 0.45, heard < text.count else { return update([]) }
        (spoken, heard) = (0, heard + 1)
        return update(heard - first > 1 ? [word(heard - 2)] : [])
    }
    func finish() throws -> [Word] {
        if breaks { throw Broken() }
        defer { (first, clock, spoken) = (heard, 0, 0); utterances += 1 }
        return heard > first ? [word(heard - 1)] : []
    }
    private func word(_ index: Int) -> Word { Word(text[index], start: max(0, clock - 0.5), end: clock) }
    private func update(_ new: [Word]) -> SpeechUpdate { .init(words: new, pending: heard > first ? text[heard - 1] : "") }
}

private actor Echo: Translator {
    struct Broken: Error {}
    private(set) var requests: [(text: String, previous: [Exchange], fixed: String)] = []
    let delay: Duration, broken: Bool

    init(delay: Duration = .zero, broken: Bool = false) { (self.delay, self.broken) = (delay, broken) }
    func translate(_ text: String, after previous: [Exchange], fixed: String) async throws -> String {
        requests.append((text, previous, fixed))
        try await Task.sleep(for: delay)
        if broken { throw Broken() }
        return text.uppercased()
    }
}

private func run(_ parts: [Double?], _ text: String, _ translator: Echo = Echo()) async throws -> (final: [Phrase], all: [Phrase], metrics: Pipeline.Metrics, speech: Speech) {
    let speech = Speech(text), pipeline = Pipeline(source: Script(parts), speech: speech, translator: translator)
    async let shown = pipeline.phrases.reduce(into: [Phrase]()) { $0.append($1) }
    try await pipeline.run()
    let all = await shown
    return (all.filter { $0.stage == .translated }, all, await pipeline.metrics, speech)
}

/// Every draft is quite another text, so no two of them agree.
private actor Fickle: Translator {
    private var count = 0
    func translate(_ text: String, after previous: [Exchange], fixed: String) -> String {
        count += 1
        return text.split(separator: " ").map { "\($0)\(count)" }.joined(separator: " ")
    }
}

@Test func aRewriteIsHeldForOneDraftAtMost() async throws {
    let pipeline = Pipeline(source: Script([6]), speech: Speech("one two three four five six seven eight nine ten eleven twelve"), translator: Fickle())
    async let shown = pipeline.phrases.reduce(into: [Phrase]()) { $0.append($1) }
    try await pipeline.run()
    let drafts = await Set(shown.filter { $0.stage == .speaking }.map(\.translation)).subtracting([""]).count, made = await pipeline.metrics.translations - 1
    #expect(made > 4 && drafts == (made + 1) / 2)
}

@Test func everyWordEndsInOnePhrase() async throws {
    let result = try await run([3, -3, 2], "We ship it. Then we rest and sleep a bit.")
    #expect(result.final.map(\.english) == ["We ship it.", "Then we rest", "and sleep a bit."])
    #expect(result.final.map(\.translation) == ["WE SHIP IT.", "THEN WE REST", "AND SLEEP A BIT."])
    #expect(result.final.map(\.id) == [0, 1, 2])
    #expect(result.metrics.phrases == 3 && result.metrics.english.count == 10 && result.metrics.translation.count == 10 && result.metrics.failures == 0)
    #expect(await result.speech.utterances == 2)
}

@Test func lostSoundEndsThePhraseAndTheContext() async throws {
    let translator = Echo()
    let result = try await run([2, nil, nil, 2, nil, 1], "one two three four five six seven eight nine ten", translator)
    #expect(result.final.map(\.english) == ["one two three four", "five six seven eight", "nine ten"])
    let previous = await translator.requests.map { ($0.text, $0.previous.map(\.english)) }
    #expect(previous.last { $0.0 == "five six seven eight" }?.1 == [])
    #expect(previous.last { $0.0 == "nine ten" }?.1 == ["five six seven eight"])
}

@Test func finalCancelsTheDraftOfASlowTranslator() async throws {
    let started = ContinuousClock.now, translator = Echo(delay: .milliseconds(300))
    let result = try await run([2, -3], "one two three four", translator)
    #expect(result.final.map(\.translation) == ["ONE TWO THREE FOUR"])
    #expect(ContinuousClock.now - started < .seconds(1.5))
}

@Test func finalKeepsNoFixedOpening() async throws {
    let translator = Echo()
    _ = try await run([4, -3], "one two three four five six seven eight", translator)
    let requests = await translator.requests
    #expect(requests.contains { !$0.fixed.isEmpty })
    #expect(requests.last?.text == "one two three four five six seven eight" && requests.last?.fixed == "")
}

@Test func settledWordsStayUntilTheFinal() async throws {
    let result = try await run([4, -3], "one two three four five six seven eight")
    let drafts = result.all.filter { $0.stage == .speaking }
    #expect(drafts.contains { $0.settled > 0 })
    for (before, now) in zip(drafts, drafts.dropFirst()) {
        #expect(now.settled >= before.settled)
        #expect(now.translation.split(separator: " ").starts(with: before.translation.split(separator: " ").prefix(before.settled)))
    }
    #expect(result.final.map(\.settled) == [8])
}

@Test func brokenSoundLosesNoWords() async throws {
    let source = Script([2]), speech = Speech("one two three four"), pipeline = Pipeline(source: source, speech: speech, translator: Echo())
    await source.breakAtTheEnd()
    async let shown = pipeline.phrases.reduce(into: [Phrase]()) { $0.append($1) }
    await #expect(throws: Script.Broken.self) { try await pipeline.run() }
    #expect(await shown.last?.translation == "ONE TWO THREE FOUR")
    #expect(await speech.utterances == 1)  // The same recogniser may be used again.
}

/// Writes its only word when the utterance ends, as the real one does after an alert sound.
private struct Late: SpeechSession {
    let lookahead = 0.0, start: Double
    func append(_ samples: [Float]) -> SpeechUpdate { .init(words: [], pending: "") }
    func finish() -> [Word] { [Word("Да.", start: start, end: start + 0.1)] }
}

@Test(arguments: [(2.8, false), (0.9, true)]) func aWordHeardOnlyInSilenceIsDropped(start: Double, isKept: Bool) async throws {
    let pipeline = Pipeline(source: Script([1, -3]), speech: Late(start: start), translator: Echo())  // 1 s of sound, then silence.
    async let shown = pipeline.phrases.reduce(into: [Phrase]()) { $0.append($1) }
    try await pipeline.run()
    #expect(await shown.isEmpty != isKept)
}

@Test func aBrokenTranslatorStillShowsEnglish() async throws {
    let result = try await run([2, -3], "one two three four", Echo(broken: true))
    #expect(result.final.map(\.english) == ["one two three four"] && result.final[0].translation.isEmpty)
    #expect(result.metrics.failures > 0)
}

@Test func translatorSeesThreePhrasesBefore() async throws {
    let translator = Echo()
    _ = try await run([12], "One is here. Two is here. Three is here. Four is here. Five is here.", translator)
    #expect(await translator.requests.last?.previous.map(\.english) == ["Two is here.", "Three is here.", "Four is here."])
}

@Test func partsAreTranslatedOneAfterAnother() async throws {
    let translator = Echo(), pipeline = Pipeline(source: Script([2, -3]), speech: Speech("one two three four"), translator: translator), before = Exchange(english: "x", translation: "X")
    try await pipeline.run()
    #expect(await pipeline.translate(["one", "two"], after: [before]) == ["ONE", "TWO"])
    let last = await translator.requests.last
    #expect(last?.previous == [before, Exchange(english: "one", translation: "ONE")] && last?.fixed == "")
}

@Test func partsGiveWayToPhrases() async throws {
    /// Seconds until the final translation, and how many times the part was tried.
    func time(withPart: Bool) async throws -> (Double, Int) {
        let translator = Echo(delay: .milliseconds(300)), pipeline = Pipeline(source: Script([2, -3]), speech: Speech("one two three four"), translator: translator)
        let part = Task { withPart ? await pipeline.translate(["part"], after: []) : ["PART"] }
        while withPart, await translator.requests.isEmpty { await Task.yield() }
        let started = ContinuousClock.now
        try await pipeline.run()
        let time = (ContinuousClock.now - started) / .seconds(1)
        #expect(await part.value == ["PART"])
        return (time, await translator.requests.count { $0.text == "part" })
    }
    let alone = try await time(withPart: false), together = try await time(withPart: true)
    #expect(together.1 > 1)
    #expect(together.0 < alone.0 + 0.2)
}

@Test func aBrokenPartGivesNothing() async throws {
    let broken = Pipeline(source: Script([]), speech: Speech(""), translator: Echo(broken: true))
    #expect(await broken.translate(["one"], after: []) == nil)
    #expect(await broken.failuresInARow == 0)

    let slow = Pipeline(source: Script([]), speech: Speech(""), translator: Echo(delay: .seconds(5))), started = ContinuousClock.now
    let part = Task { await slow.translate(["one", "two"], after: []) }
    try await Task.sleep(for: .milliseconds(50))
    part.cancel()
    #expect(await part.value == nil)
    #expect(ContinuousClock.now - started < .milliseconds(500))
}

@Test func partsAreTranslatedAfterABrokenEnd() async throws {
    let source = Script([2]), speech = Speech("one two three four", breaks: true), pipeline = Pipeline(source: source, speech: speech, translator: Echo())
    await #expect(throws: Speech.Broken.self) { try await pipeline.run() }
    #expect(await pipeline.translate(["part"], after: []) == ["PART"], "the words that were never closed do not hold the parts up")
}

/// Hears three words and then breaks for good, as audio.cpp does after a failed GPU command.
private actor Breaking: SpeechSession {
    struct Broken: Error {}
    nonisolated let lookahead = 0.0
    var count = 0
    func append(_ samples: [Float]) throws -> SpeechUpdate {
        count += 1
        if count > 5 { throw Broken() }
        return .init(words: count == 5 ? [Word("one", start: 0, end: 0.1), Word("two", start: 0.1, end: 0.2), Word("three", start: 0.2, end: 0.3)] : [], pending: "")
    }
    func finish() throws -> [Word] { throw Broken() }
}

@Test func wordsHeardBeforeAFailureAreKept() async throws {
    let pipeline = Pipeline(source: Script([2]), speech: Breaking(), translator: Echo())
    async let shown = pipeline.phrases.reduce(into: [Phrase]()) { $0.append($1) }
    await #expect(throws: Breaking.Broken.self) { try await pipeline.run() }
    #expect(await shown.last { $0.stage == .translated }?.translation == "ONE TWO THREE")
}
