import AppKit
import AudioCapture
import CoreAudio
import TitronCore
import OSLog
import SpeechAudioCpp
import TranslationLlama

@MainActor @Observable final class Session {
    enum State: Equatable { case stopped, loading, running, noAccess, failed }
    struct Message: Equatable {
        var title: String, detail = "", opensSettings = false, retries = false
        /// The title is about the sound of the apps: a second line says that the voice of the user is not translated.
        var isAboutSound = false, isWaiting = false
    }

    private(set) var models = ModelDownload()
    /// Bundle IDs of the apps the user does not want to hear. A new app is heard.
    var leftOut = Set(UserDefaults.standard.stringArray(forKey: "leftOut") ?? []) {
        didSet {
            UserDefaults.standard.set(leftOut.sorted(), forKey: "leftOut")
            // Without a restart: the subtitles of a call stay on the screen.
            Task { await source?.hear(.allBut(bundleIDs: leftOut)) }
        }
    }
    var captionLayout = CaptionLayout(rawValue: UserDefaults.standard.string(forKey: "captionLayout") ?? "") ?? .bar {
        didSet { UserDefaults.standard.set(captionLayout.rawValue, forKey: "captionLayout") }
    }
    /// Bundle IDs of the running apps with a Dock icon.
    private(set) var runningApps = dockApps()
    /// Stay in English in the translation.
    var terms = TermList(added: UserDefaults.standard.stringArray(forKey: "termsAdded") ?? [], removed: UserDefaults.standard.stringArray(forKey: "termsRemoved") ?? []) {
        didSet {
            UserDefaults.standard.set(terms.added, forKey: "termsAdded")
            UserDefaults.standard.set(terms.removed, forKey: "termsRemoved")
            keptTerms = Terms(terms.all)
            Task { await engines?.translator.keep(keptTerms) }
        }
    }
    private(set) var keptTerms = Terms([])
    private(set) var state = State.stopped
    /// What the user has asked for. `state` follows later: the last phrase is still translated, the models are still loaded.
    private(set) var isWanted = false
    private(set) var phrases: [Phrase] = []
    /// Off until the user turns it on.
    var savesText = UserDefaults.standard.bool(forKey: "savesText") { didSet { UserDefaults.standard.set(savesText, forKey: "savesText") } }
    /// Also what the user says in a call. Off until the user turns it on.
    var savesMyWords = UserDefaults.standard.bool(forKey: "savesMyWords") {
        didSet {
            UserDefaults.standard.set(savesMyWords, forKey: "savesMyWords")
            guard savesMyWords else { return }
            Task {
                await myWords.askForAccess()  // Now, not in the middle of a call.
                NSApp.activate()  // The question of macOS takes the focus from the settings and does not give it back.
            }
        }
    }
    let myWords = MyWords()
    let updates = Updates()
    /// Not in Documents: that folder is often copied to iCloud.
    let texts = UserDefaults.standard.string(forKey: "texts").map { URL(filePath: $0) } ?? .homeDirectory.appending(path: "Titron")
    private var cannotSave = false
    /// Who said the phrases on the screen, by their `id`.
    private(set) var speakers: [Int: Transcript.Speaker] = [:]
    /// Only while the text is saved: the names are for the file, and the voice model takes memory and energy.
    var tellsVoices: Bool { savesText && models.size(.voices) == Model.voices.size }
    /// No new words for a while: the subtitles are hidden until the next one.
    private var isIdle = false
    private var startsWhenReady = false
    private var justStopped = false
    /// Something plays and only silence comes. Without the permission macOS sends silence and no error.
    private var hearsNothing = false
    private var heardSound = false
    /// How loud the Mac is, 0...1. Updated only until the first words.
    private(set) var loudness = 0.0

    private var lastChange = ContinuousClock.now
    private var source: CaptureSource?
    private let transcript: Transcript
    private typealias Engines = (speech: AudioCppSession, translator: LlamaTranslator, model: Model)
    private var engines: Engines?
    /// The engines are broken or have the wrong translator, so the next start loads new ones.
    private var isOutdated = false
    /// New ones have just failed too.
    private var isHopeless = false
    private var work: Task<Void, Never>?
    private var mine: Task<Void, Never>?
    /// Phrases of several people on their way to the translator, nil when nobody takes them. The work goes on after the translation is turned off.
    private var splits: AsyncStream<Transcript.Split>.Continuation?
    private var splitting: Task<Void, Never>?
    /// Not of one start: changing the translator in a call does not cut its file.
    private var calls = CallWatch()
    private var lastLook = ContinuousClock.now
    /// People in the next call are other people.
    private var forgetsVoices = false
    private var lastRepair = ContinuousClock.now - .seconds(3600)
    private var report: () async -> String = { "" }

    init() {
        // The answers of the user are not in the sound of the Mac, so nobody there has this name. The names of products look like names of people.
        let user = NSFullUserName(), names = [user, user.applyingTransform(.toLatin, reverse: false) ?? ""].flatMap { $0.split(separator: " ").map(String.init) }
        transcript = Transcript(folder: texts, ignoring: names + TermList().all) { String(localized: "Voice \($0)") }
        keptTerms = Terms(terms.all)
        models.onReady = ready
        startsWhenReady = models.usable == nil
        for change in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: change, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    let now = Self.dockApps()
                    if let self, now != self.runningApps { self.runningApps = now }  // A change makes an open menu anew.
                }
            }
        }
    }

    private static func dockApps() -> [String] {
        NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.compactMap(\.bundleIdentifier)
    }

    var hasTexts: Bool { savesText || FileManager.default.fileExists(atPath: texts.path) }

    /// The folder appears with the first phrase, so it may be missing.
    func openTexts() {
        try? FileManager.default.createDirectory(at: texts, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        NSWorkspace.shared.open(texts)
    }

    var lacksSound: Bool { state == .noAccess || state == .running && hearsNothing }

    var icon: TrayIcon {
        if state == .failed { return .alert }
        if case .failed = models.state { return .alert }
        return lacksSound || state == .running && savesText && cannotSave ? .alert : state == .running ? .on : .off
    }

    /// nil when the chosen models are on disk. No percentage: an open menu is made anew with every change of what it shows, and nothing in it can be chosen.
    var downloadStatus: String? {
        switch models.state {
        case .running: String(localized: "Downloading models")
        case .verifying: String(localized: "Checking files")
        case .failed: String(localized: "Download interrupted")
        case .idle: String(localized: "Models not downloaded")
        case .ready: nil
        }
    }

    /// A translation at work with the old translator is not hidden by the download of the new one.
    var status: String {
        if state == .stopped, models.usable == nil, let downloadStatus { return downloadStatus }
        return switch state {
        case .stopped: String(localized: "Translation is off")
        case .loading: String(localized: "Starting translation")
        case .running: hearsNothing ? String(localized: "No sound") : String(localized: "Translation is on")
        case .noAccess: String(localized: "Can’t connect to the sound of the Mac")
        case .failed: String(localized: "Can’t start the translation")
        }
    }

    /// What the menu says above its commands. Nothing when the command to turn the translation on or off already tells the state.
    var menuStatus: [String] {
        let isPlain = state == .stopped || state == .running && !lacksSound
        return [isPlain ? "" : status, statusDetail].filter { !$0.isEmpty }
    }

    /// The second line of the status, empty when there is nothing to add.
    var statusDetail: String {
        guard state == .running else { return "" }
        guard !hearsNothing, savesText else { return "" }
        if cannotSave { return String(localized: "The transcript is not saved: can’t write the file") }
        if lacksMicrophone { return String(localized: "Saving transcript without your words: no microphone access") }
        if savesMyWords, myWords.hasFailed { return String(localized: "Saving transcript without your words: the microphone does not work") }
        return myWords.areHeard ? String(localized: "Saving transcript and your words") : String(localized: "Saving transcript")
    }

    var lacksMicrophone: Bool { savesText && savesMyWords && myWords.isDenied }
    /// Another program keeps the hot key for itself, so Titron never gets it.
    var hotKeyIsTaken = false

    /// Shown in the subtitle window instead of subtitles.
    var message: Message? {
        switch state {
        case .stopped: justStopped ? Message(title: status) : nil
        case .loading: Message(title: status)
        case .running where hearsNothing:
            Message(title: String(localized: "No sound from apps"), detail: leftOut.isEmpty ? String(localized: "Already playing? Allow access to sound.") : String(localized: "Already playing? Tick the app in Audio Source or allow access to sound."), opensSettings: true, isAboutSound: true)
        case .running where !phrases.isEmpty: nil
        case .running where heardSound:
            Message(title: String(localized: "Listening to apps"), isAboutSound: true)
        case .running:
            Message(title: String(localized: "Waiting for sound from apps"), isAboutSound: true, isWaiting: true)
        case .noAccess: Message(title: status, detail: String(localized: "Click Try Again. If that doesn’t help, check that Titron is on under System Audio Recording Only."), opensSettings: true, retries: true)
        case .failed: Message(title: status, detail: String(localized: "The speech recognition or translation model failed. Click Try Again. If that doesn’t help, choose the other translation in Titron’s settings."), retries: true)
        }
    }

    var showsCaptions: Bool { (state != .running || !isIdle) && (message != nil || state == .running && !phrases.isEmpty) }

    func start() {
        isWanted = true
        begin()
    }

    private func begin() {
        guard work == nil else { return }  // Its end looks at `isWanted`.
        state = .loading
        work = Task {
            var ending = State.stopped
            do { try await run() } catch let error where error is CaptureError || error is AudioHardwareError {
                ending = .noAccess
            } catch {
                Logger().error("\(error)")
                (ending, isOutdated) = (.failed, true)  // After a failed GPU command audio.cpp refuses all others.
            }
            if isHopeless { ending = .failed }
            if ending != .stopped { isWanted = false }
            if isOutdated { await closeEngines() }
            (source, isHopeless) = (nil, false)
            state = ending
            work = nil
            if isWanted { return begin() }
            if ending == .stopped {
                justStopped = true
                Task { try? await Task.sleep(for: .seconds(2)); justStopped = false }
            }
            await splitting?.value
            // By now the user may have turned the translation on again.
            if work == nil { await engines?.translator.rest() }
        }
    }

    /// By the user: the conversation is over, the next start makes a new file.
    func stop() {
        isWanted = false
        Task {
            let ending = work
            await halt()
            await ending?.value
            await transcript.end()
        }
    }

    /// The microphone first: the last translation takes seconds, and nothing said in them may be saved.
    private func halt() async {
        mine?.cancel()
        await source?.stop()
    }

    func toggle() {
        if isWanted { stop() } else if models.usable != nil { start() }
    }

    /// If the file of this translator is not on disk, the old one goes on until it is downloaded. On the first run a choice does not start a download.
    func use(_ translator: Model) {
        guard translator != models.translator else { return }
        UserDefaults.standard.set(translator.rawValue, forKey: "translator")
        let wasDownloading = models.wasRunning
        models.pause()
        models = ModelDownload()
        models.onReady = ready
        if models.canTranslate { ready() }
        if !models.canTranslate && models.hasTranslator || wasDownloading { models.start() }
    }

    /// Not the last one that works, and not one still in memory.
    func canDelete(_ model: Model) -> Bool {
        models.canTranslate && model.isTranslator && model != models.translator && model != engines?.model && models.size(model) > 0
    }

    func delete(_ model: Model) {
        guard canDelete(model) else { return }
        do { try models.delete(model) } catch { NSApp.presentError(error) }
    }

    /// After the first download the translation starts as it does at every launch. After a failure the other translator is what the message advises.
    private func ready() {
        reload()
        if startsWhenReady || state == .failed { start() }
        startsWhenReady = false
    }

    private func reload() {
        if let engines, models.canTranslate, engines.model != models.translator { replaceEngines() }
    }

    /// A translation at work goes on with the new ones.
    private func replaceEngines(isHopeless: Bool = false) {
        (isOutdated, self.isHopeless) = (true, isHopeless)
        Task { if work != nil { await halt() } else { await closeEngines() } }
    }

    private func closeEngines() async {
        isOutdated = false
        guard let old = engines else { return }
        engines = nil
        splitting?.cancel()  // Their entries stay whole.
        await splitting?.value
        await old.speech.close()
        await old.translator.close()
    }

    func close() async {
        isWanted = false
        if state == .loading { work?.cancel() }
        splitting?.cancel()  // `work` waits for it.
        await halt()
        await work?.value
        await closeEngines()
    }

    func openPrivacySettings(_ section: String = "AudioCapture") {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_\(section)")!)
    }

    private func run() async throws {
        splitting?.cancel()  // What is said now matters more.
        if isOutdated { await closeEngines() }
        let engines = if let engines { engines } else { try await load() }
        self.engines = engines
        try Task.checkCancellation()
        guard isWanted else { return }  // Turned off while the models were loaded.
        let pid = pid_t(UserDefaults.standard.integer(forKey: "pid"))
        let source = CaptureSource(pid > 0 ? .process(pid) : .allBut(bundleIDs: leftOut), muted: UserDefaults.standard.bool(forKey: "muted"))
        self.source = source
        let (sound, copy) = AsyncStream.makeStream(of: AudioChunk.self, bufferingPolicy: .bufferingNewest(600))
        let pipeline = Pipeline(source: source, speech: engines.speech, translator: engines.translator, copy: copy), before = Usage.now, began = ContinuousClock.now
        report = {
            let sound = await source.metrics
            return await pipeline.metrics.summary + "\n" + Usage.now.summary(since: before, seconds: (ContinuousClock.now - began) / .seconds(1))
                + String(format: "\nlost sound %.2f s, restarts %d", sound.overflowSeconds + sound.jumpedSeconds, sound.restarts)
        }
        (phrases, speakers, isIdle, heardSound, hearsNothing, loudness, lastChange) = ([], [:], false, false, false, 0, began)
        state = .running
        reload()  // The chosen translator may have come while the old one was being loaded.
        let (waiting, splits) = AsyncStream.makeStream(of: Transcript.Split.self)
        self.splits = splits
        splitting = Task { [transcript] in
            for await split in waiting {
                if let russian = await pipeline.translate(split.english, after: split.previous) { await transcript.split(split, into: russian) }
            }
        }
        Task { try? await engines.translator.wake() }  // An error comes again with the first phrase and is handled there.
        let resting = UserDefaults.standard.double(forKey: "rests"), restsAfter = Duration.seconds(resting > 0 ? resting : 300)
        let watch = Task {
            var lastQuiet = began
            while !Task.isCancelled {
                let showsLoudness = phrases.isEmpty && !isIdle
                try? await Task.sleep(for: showsLoudness ? .milliseconds(100) : .seconds(1))
                // Off the main actor: the audio system may answer slowly.
                let level = await pipeline.level, plays = await Task.detached { isAnythingPlaying() }.value, now = ContinuousClock.now
                heardSound = heardSound || level > 0 || !phrases.isEmpty  // A quiet moment may hit every sample.
                if showsLoudness { loudness = level }
                if !plays || heardSound { lastQuiet = now }
                hearsNothing = now - lastQuiet > .seconds(15)
                // A call plays all the time: the question stays while the user answers.
                isIdle = now - lastChange > .seconds(plays && !phrases.isEmpty ? 300 : 60)
                if now - lastChange > restsAfter { await engines.translator.rest() }
                if now - lastLook >= .seconds(1) { lastLook = now; await lookForCalls() }
                if await pipeline.failuresInARow >= 3 {
                    defer { lastRepair = now }
                    return replaceEngines(isHopeless: now - lastRepair < .seconds(60))
                }
            }
        }
        defer { watch.cancel() }
        let shown = Task {
            for await phrase in pipeline.phrases {
                show(phrase)
                if phrase.stage == .translated, savesText { await save(phrase, by: myWords.wereHeard(at: phrase) ? String(localized: "Other Person") : "") }
            }
        }
        let voices = Task {
            await followVoices(in: sound, while: { @MainActor in
                defer { self.forgetsVoices = false }
                return self.savesText && self.models.has(.voices) && !self.forgetsVoices
            }) { try await AudioCppVoices.load(self.models.file(.voices)) } report: { await self.heard($0) }
        }
        mine = Task { await myWords.listen(beside: engines.speech, while: { self.savesText && self.savesMyWords }, save: saveMine) }
        var failure: (any Error)?
        do { try await pipeline.run() } catch { failure = error }
        copy.finish()
        await shown.value
        await voices.value
        splits.finish()
        self.splits = nil
        mine?.cancel()
        await mine?.value
        if let failure { throw failure }
    }

    private func save(_ phrase: Phrase, by speaker: String, isMine: Bool = false) async {
        do { try await transcript.add(phrase, by: speaker, isMine: isMine); cannotSave = false } catch { cannotSave = true }
        await lookForVoices()
    }

    private func lookForCalls() async {
        guard savesText else { return calls = CallWatch() }
        let pid = pid_t(UserDefaults.standard.integer(forKey: "callpid"))
        let programs = await Task.detached { soundPrograms() }.value
        for border in calls.borders(playing: programs.playing, listening: pid > 0 ? programs.playing.intersection([pid]) : programs.listening, at: Date.now.timeIntervalSince1970) {
            await transcript.end(at: border.time)
            // Not at the start: the first words of the call have been heard by now.
            if border.isEnd { forgetsVoices = true }
        }
    }

    private func heard(_ turns: [Turn]) async {
        await transcript.heard(turns)
        await lookForVoices()
    }

    private func lookForVoices() async {
        let now = await transcript.speakers(of: phrases)
        if now != speakers { speakers = now }
        if let splits { for split in await transcript.splits() { splits.yield(split) } }
    }

    private func saveMine(_ phrase: Phrase) async {
        guard let start = phrase.words.first?.start else { return }
        // An answer waits in the file for its question, which may still be in translation.
        for _ in 0..<50 where phrases.contains(where: { $0.stage != .translated && $0.words.first.map { $0.start < start } ?? false }) { try? await Task.sleep(for: .milliseconds(200)) }
        guard savesText, savesMyWords else { return }  // Turned off while the phrase was on its way.
        var mine = phrase
        mine.words = withoutEcho(phrase.words, of: phrases.flatMap(\.words))
        if !mine.words.isEmpty { await save(mine, by: String(localized: "Me"), isMine: true) }
    }

    private func show(_ phrase: Phrase) {
        if .now - lastChange > .seconds(600) { phrases = [] }  // Another conversation, as in the file.
        (lastChange, isIdle) = (.now, false)
        if let index = phrases.lastIndex(where: { $0.id == phrase.id }) { phrases[index] = phrase } else { phrases.append(phrase) }
        if phrases.count > 16 { phrases.removeFirst() }  // About two minutes to scroll back to.
    }

    private func load() async throws -> Engines {
        // While the chosen translator is downloaded, the old one works.
        let model = models.usable ?? models.translator, speech = try await AudioCppSession.load(models.file(.gigaAM))
        do {
            let translator = try await LlamaTranslator.load(models.file(model))
            await translator.keep(keptTerms)
            return (speech, translator, model)
        } catch {
            await speech.close()
            throw error
        }
    }

    /// Prints only numbers: the text of speech never leaves the window.
    func measure(seconds: Double) async {
        while state == .loading { try? await Task.sleep(for: .milliseconds(100)) }
        let end = ContinuousClock.now + .seconds(seconds)
        print("from", Date.now.formatted(.iso8601))
        while state == .running, ContinuousClock.now < end {
            try? await Task.sleep(for: .seconds(min(600, max(0, (end - .now) / .seconds(1)))))
            print(Date.now.formatted(.iso8601), await report(), separator: "\n")
        }
        stop()
        await work?.value
        let stopped = ContinuousClock.now
        await splitting?.value
        print(String(format: "phrases of several people were split for %.1f s more", (ContinuousClock.now - stopped) / .seconds(1)))
        print("to", Date.now.formatted(.iso8601), "state", state, String(format: "mapped files %.2f GB", Usage.now.mapped))
    }
}

@MainActor func appName(_ bundleID: String) -> String {
    applicationURL(bundleID).map { FileManager.default.displayName(atPath: $0.path) } ?? bundleID
}
