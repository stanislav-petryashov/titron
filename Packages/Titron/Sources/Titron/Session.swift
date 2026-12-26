import AppKit
import AudioCapture
import CoreAudio
import TitronCore
import OSLog
import SpeechAudioCpp

@MainActor @Observable final class Session {
    enum State: Equatable { case stopped, loading, running, noAccess, failed }
    /// Shown in the subtitle window instead of subtitles.
    struct Message: Equatable {
        enum Way { case retry, soundAccess, settings }
        /// `ways`: the buttons.
        var title: String, detail = "", ways: [Way] = []
        /// Nothing is wrong, there have been no words yet.
        var isWaiting = false

        static func of(_ state: State, justStopped: Bool = false, hearsNothing: Bool = false, hasPhrases: Bool = false, leavesOut: Bool = false) -> Message? {
            switch state {
            case .stopped: justStopped ? Message(title: String(localized: "Translation is off")) : nil
            case .loading: Message(title: String(localized: "Starting translation"))
            case .running where hearsNothing:
                Message(title: String(localized: "Titron can’t hear the apps"), detail: leavesOut ? String(localized: "If something is playing, allow audio recording or tick the app in Sound from Apps.") : String(localized: "If something is playing, allow audio recording."), ways: [.soundAccess])
            // People start to talk to the window.
            case .running: hasPhrases ? nil : Message(title: String(localized: "Waiting for English speech"), detail: String(localized: "Your voice is not translated"), isWaiting: true)
            case .noAccess: Message(title: String(localized: "Can’t connect to the sound of the Mac"), detail: String(localized: "If trying again doesn’t help, turn on Titron under System Audio Recording Only."), ways: [.retry, .soundAccess])
            case .failed: Message(title: String(localized: "Can’t start the translation"), detail: String(localized: "If trying again doesn’t help, choose the other translation."), ways: [.retry, .settings])
            }
        }
    }

    private(set) var models: ModelDownload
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
    private var keptTerms = Terms([])
    /// Of the subtitles. A translation at work starts again with the same models: two languages never meet in one phrase.
    var language: Language {
        didSet {
            models.defaults.set(language.rawValue, forKey: "language")
            if language != oldValue, state == .running { Task { await halt() } }
        }
    }
    /// Of the last run.
    private var lastLanguage: Language?
    private(set) var state = State.stopped
    /// What the user has asked for. `state` follows later: the last phrase is still translated, the models are still loaded.
    private(set) var isWanted = false
    private(set) var phrases: [Phrase] = []
    /// Off until the user turns it on.
    var savesText = UserDefaults.standard.bool(forKey: "savesText") {
        didSet {
            UserDefaults.standard.set(savesText, forKey: "savesText")
            guard savesText != oldValue else { return }
            if savesText { saveEarlier() } else { hasStoppedSaving = true }
        }
    }
    /// Since Titron was started. What was said meanwhile could be left out on purpose.
    private var hasStoppedSaving = false
    /// The phrases from before saving was turned on, on their way to the file. `Transcript` does not sort, so newer ones wait.
    private var backlog: Task<Void, Never>?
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
    private var hidesMessage: Task<Void, Never>?
    /// Something plays and only silence comes. Without the permission macOS sends silence and no error.
    private var hearsNothing = false
    private(set) var heardSound = false
    /// How loud the Mac is, 0...1. Updated only until the first words.
    private(set) var loudness = 0.0

    private var lastChange = ContinuousClock.now
    private var source: (any MacSound)?
    private let transcript: Transcript
    private typealias Loaded = (speech: any Recogniser, translator: any LiveTranslator, model: Model)
    private var engines: Loaded?
    private let makes: Engines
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

    init(models: ModelDownload = ModelDownload(), preferred: [String] = Locale.preferredLanguages, engines makes: Engines = Engines()) {
        self.makes = makes
        // Titron 0.2.0 kept the choice of a translator whose download was paused.
        self.models = if !models.wasRunning, let usable = models.usable, usable != models.translator { models.choosing(usable) } else { models }
        // Before 0.4.0 there was only Russian, so whoever has the models keeps it.
        let stored = Language(rawValue: models.defaults.string(forKey: "language") ?? "")
        let language = stored ?? (models.usable != nil ? .russian : .first(for: preferred))
        self.language = language
        // Once: a later change in macOS does not switch the subtitles.
        if stored == nil { models.defaults.set(language.rawValue, forKey: "language") }
        // The answers of the user are not in the sound of the Mac, so nobody there has this name. The names of products look like names of people.
        let user = NSFullUserName(), names = [user, user.applyingTransform(.toLatin, reverse: false) ?? ""].flatMap { $0.split(separator: " ").map(String.init) }
        transcript = Transcript(folder: texts, ignoring: names + TermList().all) { String(localized: "Voice \($0)") }
        keptTerms = Terms(terms.all)
        self.models.onReady = ready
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

    private var lacksSound: Bool { state == .noAccess || state == .running && hearsNothing }

    var icon: TrayIcon {
        if state == .failed { return .alert }
        if case .failed = models.state { return .alert }
        return lacksSound || state == .running && savesText && cannotSave ? .alert : state == .running ? .on : .off
    }

    var menu: MenuState {
        MenuState(hasModels: models.usable != nil, download: models.state, state: state, isWanted: isWanted, hearsNothing: hearsNothing, lacksMicrophone: lacksMicrophone,
                  microphoneFails: savesText && savesMyWords && myWords.hasFailed, cannotSave: savesText && cannotSave, hotKeyIsTaken: hotKeyIsTaken)
    }

    /// For VoiceOver. A translation at work with the old translator is not hidden by the download of the new one.
    var status: String {
        if state == .stopped, models.usable == nil, let download = menu.problems.first { return download.title }
        return switch state {
        case .stopped: String(localized: "Translation is off")
        case .loading: String(localized: "Starting translation")
        case .running: hearsNothing ? String(localized: "Titron can’t hear the apps") : String(localized: "Translation is on")
        case .noAccess: String(localized: "Can’t connect to the sound of the Mac")
        case .failed: String(localized: "Can’t start the translation")
        }
    }

    /// What of a transcript does not get into the file, empty when all does. For VoiceOver too.
    var statusDetail: String {
        guard state == .running, !hearsNothing else { return "" }
        if menu.cannotSave { return String(localized: "The transcript is not saved") }
        return menu.lacksMicrophone || menu.microphoneFails ? String(localized: "Your words are not saved") : ""
    }

    var lacksMicrophone: Bool { savesText && savesMyWords && myWords.isDenied }
    /// Another program keeps the hot key for itself, so Titron never gets it.
    var hotKeyIsTaken = false

    var message: Message? { .of(state, justStopped: justStopped, hearsNothing: hearsNothing, hasPhrases: !phrases.isEmpty, leavesOut: !leftOut.isEmpty) }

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
                hidesMessage?.cancel()
                hidesMessage = Task { if (try? await Task.sleep(for: .seconds(2))) != nil { justStopped = false } }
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
            await backlog?.value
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
        // The one at work is on already: the download of the other one goes on.
        guard translator != models.translator, translator != models.usable else { return }
        let wasDownloading = models.wasRunning
        models = models.choosing(translator)
        if models.canTranslate { ready() }
        if !models.canTranslate && models.hasTranslator || wasDownloading { models.start() }
    }

    func download(_ model: Model) {
        use(model)
        models.start()
    }

    /// The translator that works stays chosen.
    func cancelDownload() {
        models.pause()
        if let usable = models.usable, usable != models.translator { models = models.choosing(usable) }
    }

    /// Not the last one that works, and not one in memory or on its way there.
    func canDelete(_ model: Model) -> Bool {
        models.usable != nil && model.isTranslator && model != models.usable && model != engines?.model && state != .loading && models.size(model) > 0
    }

    func delete(_ model: Model) {
        guard canDelete(model) else { return }
        if model == models.translator { cancelDownload() }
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
        await backlog?.value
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
        await engines.translator.keep(keptTerms)  // Only now: a change during the loading had no translator to go to.
        await splitting?.value  // Its answers are in the language of the last run.
        await backlog?.value
        var given: Language?
        while given != language {  // It may change meanwhile.
            let next = language
            given = next
            await engines.translator.translate(into: next)
            if lastLanguage != next { lastLanguage = next; await transcript.changeLanguage() }
        }
        // Nothing may wait between these two and `state = .running`: `stop` and `close` would not be noticed.
        try Task.checkCancellation()
        guard isWanted else { return }  // Turned off while the models were loaded.
        let pid = pid_t(UserDefaults.standard.integer(forKey: "pid"))
        let source = makes.sound(pid > 0 ? .process(pid) : .allBut(bundleIDs: leftOut), UserDefaults.standard.bool(forKey: "muted"))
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
                if let translation = await pipeline.translate(split.english, after: split.previous) { await transcript.split(split, into: translation) }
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
                if Task.isCancelled { return }  // The next run may have begun, its state is not for this one.
                heardSound = heardSound || level > 0 || !phrases.isEmpty  // A quiet moment may hit every sample.
                if showsLoudness { loudness = level }
                if !plays || heardSound { lastQuiet = now }
                hearsNothing = now - lastQuiet > .seconds(15)
                // A call plays all the time: the question stays while the user answers.
                isIdle = now - lastChange > .seconds(plays && !phrases.isEmpty ? 300 : 60)
                if now - lastChange > restsAfter { await engines.translator.rest() }
                if now - lastLook >= .seconds(1) { lastLook = now; await lookForCalls() }
                if await pipeline.failuresInARow >= 3, !Task.isCancelled {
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

    /// What goes to the file when saving is turned on in the middle of a conversation.
    static func earlier(_ phrases: [Phrase], isRunning: Bool, hasStoppedSaving: Bool, silence: Duration) -> [Phrase] {
        isRunning && !hasStoppedSaving && silence <= .seconds(600) ? phrases.filter { $0.stage == .translated } : []
    }

    private func saveEarlier() {
        let earlier = Self.earlier(phrases, isRunning: state == .running && isWanted, hasStoppedSaving: hasStoppedSaving, silence: .now - lastChange)
        guard !earlier.isEmpty else { return }
        backlog = Task {
            do { try await transcript.add(earlier: earlier); cannotSave = false } catch { cannotSave = true }
            await lookForVoices()
        }
    }

    private func save(_ phrase: Phrase, by speaker: String, isMine: Bool = false) async {
        await backlog?.value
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

    private func load() async throws -> Loaded {
        // While the chosen translator is downloaded, the old one works.
        let model = models.usable ?? models.translator, speech = try await makes.speech(models.file(.gigaAM))
        do {
            let translator = try await makes.translator(models.file(model))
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
