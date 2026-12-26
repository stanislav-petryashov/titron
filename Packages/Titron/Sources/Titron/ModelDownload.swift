import TitronCore
import SwiftUI

/// The models on disk and their only download.
@MainActor @Observable final class ModelDownload {
    enum State: Equatable { case idle, running, verifying, failed(String), ready }
    private(set) var state = State.idle
    /// The translator that can work now: the chosen one, or another one on disk while it is downloaded. nil: there is none, or no speech recognition.
    private(set) var usable: Model?
    /// The voices are only for the transcripts, so nothing waits for them.
    var canTranslate: Bool { usable == translator }
    /// Bytes of each model on disk.
    private(set) var sizes: [Model: Int] = [:]
    private let root: URL
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let freeSpace: (@MainActor () -> Int)?
    /// The one that is downloaded now or next; when all are complete, the last one.
    private(set) var current = Model.gigaAM
    /// The choice of the user. It differs from `usable` only while the other translator is downloaded or its download has failed.
    let translator: Model
    /// Until all wanted models are on disk, nil while the speed is not known.
    private(set) var minutesLeft: Int?
    private var pace = Pace()
    private var task: Task<Void, Never>?
    /// Tries again by itself after a lost connection.
    private var retry: Task<Void, Never>?
    /// A paused download may still write or check its file, so the next one waits for it.
    private static var last: Task<Void, Never>?
    @ObservationIgnored var onReady: @MainActor () -> Void = {}

    init(root: URL = UserDefaults.standard.string(forKey: "models").map { URL(filePath: $0) } ?? .applicationSupportDirectory.appending(path: "Titron/Models"),
         defaults: UserDefaults = .standard, freeSpace: (@MainActor () -> Int)? = nil) {
        (self.root, self.defaults, self.freeSpace) = (root, defaults, freeSpace)
        translator = Model(rawValue: defaults.string(forKey: "translator") ?? "") ?? .recommended
        var root = root, values = URLResourceValues()
        values.isExcludedFromBackup = true  // The models can always be downloaded again.
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try? root.setResourceValues(values)
        measure()
        if canTranslate, has(.voices) { state = .ready }
    }

    /// The same folder with another choice.
    func choosing(_ translator: Model) -> ModelDownload {
        pause()
        defaults.set(translator.rawValue, forKey: "translator")
        let other = ModelDownload(root: root, defaults: defaults, freeSpace: freeSpace)
        other.onReady = onReady
        return other
    }

    /// What a translator is doing. `ready`: whole and not in use.
    enum Row: Equatable { case active, ready, absent, partial, running, verifying, failed(String) }

    func row(_ translator: Model) -> Row {
        if translator == usable { return .active }
        if translator == self.translator {
            switch state {
            case .running: return size(translator) < translator.size ? .running : .verifying
            case .verifying: return .verifying
            case .failed(let reason): return .failed(reason)
            case .idle, .ready: break
            }
        }
        return has(translator) ? .ready : size(translator) == 0 ? .absent : .partial
    }

    /// Everything missing is downloaded by one row, unless it is the other translator.
    var showsCommonRow: Bool { usable == nil || translator == usable && state != .ready }

    private var wanted: [Model] { [.gigaAM, translator, .voices] }
    func file(_ model: Model) -> URL { model.folder(in: root).appending(path: model.file.path) }
    func has(_ model: Model) -> Bool { FileManager.default.fileExists(atPath: file(model).path) }
    func size(_ model: Model) -> Int { sizes[model] ?? 0 }
    var bytes: Int { wanted.map(size).reduce(0, +) }
    var total: Int { wanted.map(\.size).reduce(0, +) }
    var hasTranslator: Bool { [Model.translatorE4B, .translatorE2B].contains { size($0) == $0.size } }

    func start() {
        guard task == nil else { return }
        retry?.cancel()
        measure()
        let needed = total - bytes + 1_000_000_000, free = freeSpace?() ?? spaceOnDisk  // The Mac and the transcripts need a gigabyte after it too.
        guard free > needed else { return state = .failed(String(localized: "Not enough space: \(gigabytes(needed)) GB needed, \(gigabytes(free)) GB free.")) }
        state = .running
        (pace, minutesLeft) = (Pace(), nil)
        wasRunning = true
        let previous = Self.last
        task = Task {
            await previous?.value
            let activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "model download")  // The Mac does not fall asleep.
            defer { ProcessInfo.processInfo.endActivity(activity) }
            do {
                for model in wanted {
                    try await model.file.download(to: model.folder(in: root)) { have in Task { @MainActor in self.advance(model, have) } }
                    let could = canTranslate
                    measure()
                    if canTranslate, !could { onReady() }
                }
                state = .ready
                wasRunning = false
            } catch {
                measure()
                state = Task.isCancelled ? .idle : .failed(text(error))
                if !Task.isCancelled, error is URLError {
                    retry = Task {
                        try? await Task.sleep(for: .seconds(20))
                        if !Task.isCancelled { start() }
                    }
                }
            }
            task = nil
        }
        Self.last = task
    }

    func pause() {
        wasRunning = false
        task?.cancel()
        retry?.cancel()
    }

    /// Goes on with the download that was running when Titron quit.
    func resume() { if wasRunning { start() } }

    private(set) var wasRunning: Bool {
        get { defaults.bool(forKey: "downloads") }
        set { defaults.set(newValue, forKey: "downloads") }
    }

    func delete(_ model: Model) throws {
        defer { measure() }
        try model.delete(from: root)
    }

    private func advance(_ model: Model, _ have: Int) {
        guard state == .running else { return }
        sizes[model] = max(size(model), have)  // The reports may arrive out of order.
        findCurrent()
        minutesLeft = pace.secondsLeft(of: total, have: bytes, at: .now).map { Int(($0 / 60).rounded(.up)) }
        if bytes == total { state = .verifying }
    }

    private func measure() {
        for model in Model.allCases { sizes[model] = model.size(in: root) }
        // A file gets its real name only after its checksum matched.
        usable = has(.gigaAM) ? [translator, .translatorE4B, .translatorE2B].first(where: has) : nil
        findCurrent()
    }

    private func findCurrent() { current = wanted.first { size($0) < $0.size } ?? current }

    private var spaceOnDisk: Int {
        Int((try? root.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage) ?? 0)
    }

    private func text(_ error: any Error) -> String {
        switch error {
        case ModelFile.Failure.badResponse(let code): String(localized: "The model server returned error \(code). Try again later.")
        case ModelFile.Failure.damaged: String(localized: "The file was damaged during the download and deleted. Click Try Again to download it anew.")
        case is URLError: String(localized: "No connection. Downloaded data is kept, and the download goes on by itself.")
        default: String(localized: "Download failed. \(error.localizedDescription)")
        }
    }
}

extension Model {
    /// The accurate translator needs 5.9 GB, too much beside the system and a call on a Mac with 8 GB.
    static let recommended = ProcessInfo.processInfo.physicalMemory >> 30 >= 16 ? translatorE4B : translatorE2B
    var isTranslator: Bool { self == .translatorE4B || self == .translatorE2B }

    var name: String {
        switch self {
        case .translatorE4B: String(localized: "More Accurate")
        case .translatorE2B: String(localized: "Lighter")
        case .gigaAM: String(localized: "Speech Recognition")
        case .voices: String(localized: "Telling Voices Apart")
        }
    }
    /// The price of a translator, or what else the model is for.
    var detail: String {
        switch self {
        case .translatorE4B: String(localized: "5.9 GB of RAM")
        case .translatorE2B: String(localized: "3.8 GB of RAM, half the energy, more mistakes")
        case .gigaAM: String(localized: "Always required")
        case .voices: String(localized: "While transcripts are saved: a colour for each voice in the subtitles, a name in the file")
        }
    }
}

/// Below one gigabyte with two decimals, otherwise the number of a small model stands still. The decimal mark follows the language of the interface, not the region of the Mac.
func gigabytes(_ bytes: Int) -> String {
    String(format: bytes < 1_000_000_000 ? "%.2f" : "%.1f", locale: Locale(identifier: Bundle.main.preferredLocalizations.first ?? "en"), Double(bytes) / 1e9)
}
