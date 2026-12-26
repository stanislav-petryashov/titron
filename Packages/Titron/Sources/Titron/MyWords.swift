import AudioCapture
import AVFoundation
import TitronCore
import SpeechAudioCpp

/// What the user says: never on the screen, only in the file, and only while another program, such as a call, uses the microphone.
/// Opened by Titron alone, the microphone would make the sound of AirPods worse and hear people around during a film.
@MainActor @Observable final class MyWords {
    private(set) var areHeard = false { didSet { if oldValue, !areHeard { lastHeard = .now } } }
    private var lastHeard = Date.distantPast
    private(set) var isDenied = false
    /// The microphone does not work although it may be used.
    private(set) var hasFailed = false
    private var nextTry = ContinuousClock.now

    /// The last phrase of a call is translated after the call has ended, so the time of the phrase decides.
    func wereHeard(at phrase: Phrase) -> Bool { areHeard || phrase.words.first.map { $0.start < lastHeard.timeIntervalSince1970 } ?? false }

    func askForAccess() async { isDenied = !(await AVCaptureDevice.requestAccess(for: .audio)) }

    /// Ends when its task is cancelled and the last words are saved.
    func listen(beside speech: AudioCppSession, while isWanted: () -> Bool, save: @escaping @MainActor (Phrase) async -> Void) async {
        let pid = pid_t(UserDefaults.standard.integer(forKey: "mypid"))
        var device: AudioObjectID?, source: CaptureSource?, work: Task<Void, Never>?
        while !Task.isCancelled {
            let denied = pid == 0 && AVCaptureDevice.authorizationStatus(for: .audio) == .denied
            // Off the main actor: the audio system may answer slowly, and the subtitles must not wait.
            let used = !isWanted() || denied ? nil : pid > 0 ? 0 : await Task.detached { microphoneInUse() }.value
            // Not each second after a failure: each try loads a model.
            if used != device || used != nil && !areHeard && .now >= nextTry {
                await source?.stop()
                await work?.value
                (device, source, work) = (used, nil, nil)
                if used != nil {
                    let made = CaptureSource(pid > 0 ? .process(pid) : .microphone, muted: true)
                    (source, areHeard) = (made, true)
                    work = Task { await hear(made, beside: speech, save) }
                }
            }
            if isDenied != denied { isDenied = denied }
            if used == nil, hasFailed { hasFailed = false }
            try? await Task.sleep(for: .seconds(1))
        }
        await source?.stop()
        await work?.value
    }

    private func hear(_ source: CaptureSource, beside speech: AudioCppSession, _ save: @escaping @MainActor (Phrase) async -> Void) async {
        do {
            let mine = try await AudioCppSession.load(beside: speech), pipeline = Pipeline(source: source, speech: mine, translator: NoTranslator())
            let saved = Task { for await phrase in pipeline.phrases where phrase.stage == .translated { hasFailed = false; await save(phrase) } }
            do { try await pipeline.run() } catch { fail() }
            await saved.value
            await mine.close()
        } catch { fail() }
        areHeard = false
    }

    private func fail() { (hasFailed, nextTry) = (true, .now + .seconds(10)) }
}

private struct NoTranslator: Translator {
    func translate(_ text: String, after previous: [Exchange], fixed: String) -> String { "" }
}
