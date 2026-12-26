@testable import AudioCapture
import Foundation
import Testing
@testable import Titron
@testable import TitronCore

private struct Broken: Error {}

/// Loud chunks until it is stopped.
private actor FakeSound: MacSound {
    let metrics = CaptureSource.Metrics()
    private let failure: (any Error)?
    private var position: Int64 = 0
    private(set) var isOpen = false, isStopped = false

    init(failure: (any Error)?) { self.failure = failure }
    func hear(_ target: CaptureTarget) {}
    func start() throws {
        if let failure { throw failure }
        isOpen = !isStopped
    }
    func stop() { (isOpen, isStopped) = (false, true) }
    func next() async throws -> AudioChunk? {
        try await Task.sleep(for: .milliseconds(2))
        guard !isStopped else { return nil }
        position += 1_600
        return AudioChunk(startSample: position - 1_600, samples: [Float](repeating: 0.5, count: 1_600))
    }
}

/// Hears a sentence of one word in each second of the sound.
private actor FakeSpeech: Recogniser {
    nonisolated let lookahead = 0.0
    private var chunks = 0
    private(set) var isClosed = false

    func another() -> any Recogniser { FakeSpeech() }
    func close() { isClosed = true }
    func append(_ samples: [Float]) -> SpeechUpdate {
        chunks += 1
        let now = Double(chunks) / 10
        return SpeechUpdate(words: chunks.isMultiple(of: 10) ? [Word("Hello.", start: now - 0.5, end: now)] : [], pending: "")
    }
    func finish() -> [Word] { chunks = 0; return [] }
}

private actor FakeTranslator: LiveTranslator {
    private var isBroken: Bool
    private(set) var language: Language?, terms: Terms?, isClosed = false, failures = 0

    init(isBroken: Bool) { self.isBroken = isBroken }
    func keep(_ terms: Terms) { self.terms = terms }
    func translate(into language: Language) { self.language = language }
    func set(isBroken: Bool) { self.isBroken = isBroken }
    func rest() {}
    func wake() {}
    func close() { isClosed = true }
    func translate(_ text: String, after previous: [Exchange], fixed: String) throws -> String {
        if isBroken { failures += 1; throw Broken() }
        return "\(language?.rawValue ?? "") \(text)"
    }
}

/// Everything the session has asked for, in order. The loading waits while `isHeld`.
private actor Factory {
    private(set) var speeches: [FakeSpeech] = [], translators: [FakeTranslator] = [], sounds: [FakeSound] = []
    private(set) var isLoading = false
    private var isHeld = false, cannotLoad = false, breaks = false

    func hold(_ isHeld: Bool) { self.isHeld = isHeld }
    func breakLoading(_ cannotLoad: Bool) { self.cannotLoad = cannotLoad }
    func breakTranslators() { breaks = true }
    func speech() -> FakeSpeech { speeches.append(FakeSpeech()); return speeches.last! }
    func translator() async throws -> FakeTranslator {
        isLoading = true
        defer { isLoading = false }
        while isHeld { try? await Task.sleep(for: .milliseconds(5)) }
        if cannotLoad { throw Broken() }
        translators.append(FakeTranslator(isBroken: breaks))
        return translators.last!
    }
    func add(_ sound: FakeSound) { sounds.append(sound) }
    var openSounds: Int { get async { var count = 0; for sound in sounds where await sound.isOpen { count += 1 }; return count } }
}

/// The way of a session from a click to the subtitles and back, without models and without the sound of this Mac.
@MainActor struct SessionTests {
    private let sandbox = try! Sandbox(), factory = Factory()

    private func session(soundFailure: (any Error)? = nil) throws -> Session {
        sandbox.defaults.set("ru", forKey: "language")
        let session = Session(models: try sandbox.models(.translatorE4B, whole: [.gigaAM, .translatorE4B]), engines: Engines(
            speech: { [factory] _ in await factory.speech() },
            translator: { [factory] _ in try await factory.translator() },
            sound: { [factory] _, _ in
                let sound = FakeSound(failure: soundFailure)
                Task { await factory.add(sound) }
                return sound
            }))
        // These two are not in the sandbox: turned on, they would open the microphone and write to ~/Titron.
        (session.savesText, session.savesMyWords) = (false, false)
        return session
    }

    private func wait(_ what: Comment, seconds: Double = 10, until isTrue: () async -> Bool) async throws {
        let end = ContinuousClock.now + .seconds(seconds)
        while !(await isTrue()) {
            try #require(.now < end, what)
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    @Test func quickClicksLeaveOneTranslationAtWork() async throws {
        let session = try session()
        await factory.hold(true)
        session.start()
        try await wait("loading") { await factory.isLoading }
        session.stop()
        session.start()
        session.stop()
        session.start()
        await factory.hold(false)
        try await wait("subtitles") { session.state == .running && session.phrases.contains { $0.stage == .translated } }
        #expect(await factory.translators.count == 1)
        #expect(await factory.speeches.count == 1)
        #expect(await factory.openSounds == 1)

        session.stop()
        session.start()
        try await wait("a new run") { await factory.sounds.count == 2 && session.state == .running }
        #expect(await factory.translators.count == 1, "the models stay in memory")
        #expect(await factory.openSounds == 1)
        await session.close()
        #expect(await factory.openSounds == 0)
        #expect(await factory.translators[0].isClosed)
        #expect(await factory.speeches[0].isClosed)
    }

    @Test func turnedOffDuringTheLoadingItStaysOff() async throws {
        let session = try session()
        await factory.hold(true)
        session.start()
        try await wait("loading") { await factory.isLoading }
        session.stop()
        await factory.hold(false)
        try await wait("the end") { session.state == .stopped }
        #expect(await factory.sounds.isEmpty && !session.isWanted)
        await session.close()
    }

    @Test func anotherLanguageStartsAgainWithTheSameModels() async throws {
        let session = try session()
        session.start()
        try await wait("Russian") { session.phrases.contains { $0.translation.hasPrefix("ru") } }
        session.language = .portuguese
        session.language = .spanish
        try await wait("Spanish") { session.phrases.contains { $0.translation.hasPrefix("es") } }
        #expect(session.phrases.allSatisfy { $0.translation.isEmpty || $0.translation.hasPrefix("es") }, "two languages never meet")
        #expect(session.isWanted && session.state == .running)
        #expect(await factory.translators.count == 1)
        #expect(await factory.openSounds == 1)
        await session.close()
    }

    @Test func termsChangedDuringTheLoadingReachTheTranslator() async throws {
        let session = try session(), before = session.terms
        await factory.hold(true)
        session.start()
        try await wait("loading") { await factory.isLoading }
        _ = session.terms.add("Zanzibar")
        await Task.yield()
        await factory.hold(false)
        try await wait("the start") { session.state == .running }
        #expect(await factory.translators[0].terms?.names(in: "We use Zanzibar here") == ["Zanzibar"])
        session.terms = before
        await session.close()
    }

    @Test func aFailedLoadingIsToldAndTriedAgain() async throws {
        let session = try session()
        await factory.breakLoading(true)
        session.start()
        try await wait("the failure") { session.state == .failed }
        #expect(!session.isWanted)
        #expect(await factory.speeches[0].isClosed, "it would stay in memory")
        await factory.breakLoading(false)
        session.start()
        try await wait("the second try") { session.state == .running }
        await session.close()
    }

    @Test func withoutTheSoundTheModelsStay() async throws {
        let session = try session(soundFailure: CaptureError.noDevice)
        session.start()
        try await wait("the failure") { session.state == .noAccess }
        #expect(!session.isWanted)
        #expect(await !factory.translators[0].isClosed)
        await session.close()
    }

    /// The second one in a minute: a third would not help.
    @Test func aBrokenTranslatorIsReplacedOnce() async throws {
        let session = try session()
        await factory.breakTranslators()
        session.start()
        try await wait("the end of the tries") { session.state == .failed }
        #expect(await factory.translators.count == 2)
        for translator in await factory.translators { #expect(await translator.isClosed) }
        #expect(await factory.openSounds == 0 && !session.isWanted)
        await session.close()
    }

    /// Its failures were seen only after it was stopped, and the next one is healthy.
    @Test func aStoppedRunDoesNotRepairTheNextOne() async throws {
        let session = try session()
        session.start()
        try await wait("subtitles") { session.phrases.contains { $0.stage == .translated } }
        try await Task.sleep(for: .seconds(0.2))  // From now on the session looks for failures once a second, and all below fits between two looks.
        await factory.translators[0].set(isBroken: true)
        try await wait("three failures") { await factory.translators[0].failures >= 3 }
        await factory.translators[0].set(isBroken: false)
        session.stop()
        session.start()
        try await wait("the next run") { await factory.sounds.count == 2 && session.state == .running }
        try await Task.sleep(for: .seconds(0.5))
        #expect(await factory.translators.count == 1)
        #expect(await factory.sounds.count == 2)
        await session.close()
    }

    @Test func aSecondStopKeepsItsMessageForItsOwnTwoSeconds() async throws {
        let session = try session()
        for pause in [1.4, 1.0] {
            session.start()
            try await wait("the start") { session.state == .running }
            session.stop()
            try await wait("the end") { session.state == .stopped }
            try await Task.sleep(for: .seconds(pause))
        }
        #expect(session.message != nil, "the timer of the first stop hid it")
        try await wait("the message goes away") { session.message == nil }
        await session.close()
    }
}
