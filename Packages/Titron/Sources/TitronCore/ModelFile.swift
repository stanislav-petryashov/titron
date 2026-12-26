import CryptoKit
import Foundation
import Synchronization

/// One file of a model at a fixed revision. `size` and `sha256` come from the app, not from the server.
public struct ModelFile: Sendable {
    public enum Failure: Error { case badResponse(Int), damaged(String) }

    public let url: URL
    /// Where the file lies in the model's folder.
    public let path: String
    public let size: Int
    public let sha256: String

    public init(in repository: URL, path: String, size: Int, sha256: String) {
        url = repository.appending(path: path)
        self.path = path
        self.size = size
        self.sha256 = sha256
    }

    /// Continues where the last attempt stopped. The file gets its real name only after the checksum matched, so a file with that name is complete.
    /// - Parameter progress: called with the number of bytes received, also inside a step: on a slow line one takes half a minute.
    public func download(to folder: URL, session: URLSession = .shared, step: Int = 32 << 20, pause: Duration = .seconds(2), progress: @escaping @Sendable (Int) -> Void = { _ in }) async throws {
        let files = FileManager.default, finished = folder.appending(path: path), partial = finished.appendingPathExtension("part")
        if files.fileExists(atPath: finished.path) { return progress(size) }
        try files.createDirectory(at: finished.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !files.fileExists(atPath: partial.path) { try Data().write(to: partial) }
        let file = try FileHandle(forUpdating: partial)
        defer { try? file.close() }
        var have = Int(try file.seekToEnd()), failures = 0
        while have < size {
            let end = min(have + step, size)
            var request = URLRequest(url: url)
            request.setValue("bytes=\(have)-\(end - 1)", forHTTPHeaderField: "Range")
            do {
                let start = have, watcher = Watcher(every: max(1, step / 32)) { progress(min(start + $0, end)) }
                let (data, response) = try await session.data(for: request, delegate: watcher)
                guard data.count == end - have, (response as? HTTPURLResponse)?.statusCode == 206
                else { throw Failure.badResponse((response as? HTTPURLResponse)?.statusCode ?? 0) }
                try file.write(contentsOf: data)
                (have, failures) = (end, 0)
                progress(have)
            } catch where failures < 5 && !Task.isCancelled && (error is URLError || error is Failure) {
                failures += 1
                try await Task.sleep(for: pause)
            }
        }
        try file.seek(toOffset: 0)
        var hash = SHA256()
        // Without the pool every part that was read stays in memory until the end: 5 GB for the translator.
        while try autoreleasepool(invoking: {
            guard let data = try file.read(upToCount: 8 << 20), !data.isEmpty else { return false }
            hash.update(data: data)
            return true
        }) { try Task.checkCancellation() }
        guard hash.finalize().map({ String(format: "%02x", $0) }).joined() == sha256 else {
            try files.removeItem(at: partial)
            throw Failure.damaged(path)
        }
        try files.moveItem(at: partial, to: finished)
    }
}

/// How long the rest of a download takes, from the speed of its last half a minute.
public struct Pace: Sendable {
    private var marks: [(at: ContinuousClock.Instant, bytes: Int)] = []

    public init() {}

    /// nil in the first 5 s and while nothing arrives.
    public mutating func secondsLeft(of total: Int, have: Int, at now: ContinuousClock.Instant) -> Double? {
        marks.removeAll { now - $0.at > .seconds(30) }
        marks.append((now, have))
        let seconds = (now - marks[0].at) / .seconds(1), speed = Double(have - marks[0].bytes) / seconds
        return seconds >= 5 && speed > 0 ? Double(total - have) / speed : nil
    }
}

/// Reports the bytes of one request while they arrive.
private final class Watcher: NSObject, URLSessionTaskDelegate {
    private let every: Int, report: @Sendable (Int) -> Void
    private let state = Mutex<(watch: NSKeyValueObservation?, told: Int)>((nil, 0))

    init(every: Int, report: @escaping @Sendable (Int) -> Void) { (self.every, self.report) = (every, report) }

    func urlSession(_ session: URLSession, didCreateTask task: URLSessionTask) {
        let watch = task.observe(\.countOfBytesReceived) { [weak self] task, _ in self?.received(Int(task.countOfBytesReceived)) }
        state.withLock { $0.watch = watch }
    }

    private func received(_ count: Int) {
        let isNews = state.withLock { state in
            guard count >= state.told + every else { return false }
            state.told = count
            return true
        }
        if isNews { report(count) }
    }
}

/// Every model the app can download, at the revision that was measured.
public enum Model: String, CaseIterable, Sendable {
    case gigaAM = "gigaam-v4-rnnt-gguf", translatorE4B = "translate-gemma-4-sub-e4b", translatorE2B = "translate-gemma-4-sub-e2b", voices = "nemotron-3-diarization"

    public var file: ModelFile {
        func file(_ repository: String, _ path: String, _ size: Int, _ sha256: String) -> ModelFile {
            ModelFile(in: URL(string: "https://huggingface.co/\(repository)")!, path: path, size: size, sha256: sha256)
        }
        switch self {
        case .gigaAM:
            return file("amx-community/GigaAM-v4-GGUF/resolve/02bb829817f9ae563a8ca8c6b91bb42f62e11524", "gigaam-v4-rnnt-q8_0.gguf",
                         270_912_032, "14ad051b9e61a732aca2b7de8466553a64a6d6749341f2440cc5afa59c4ebe53")
        case .translatorE4B:
            return file("17slever17/translate-gemma-4-sub-e4b-GGUF/resolve/10d94e65ab684c0a6d22f3417604b6a7999aff3d", "translate_gemma4_sub-E4B-Q4_K_XL.gguf",
                         5_126_307_008, "0b3d302f371fefa42945371635cbb2355a74c1c8a5ecf80670b21ccf421027d9")
        case .translatorE2B:
            return file("17slever17/translate-gemma-4-sub-e2b-GGUF/resolve/dc7285667d34af7679d4d6b824d6565e7b69ec84", "translate_gemma4_sub-E2B-Q4_K_XL.gguf",
                         3_184_494_816, "ade14eaefcd3f70051f87a359b48e284b456d757b3d63ce7c8b397991b5b9d8d")
        case .voices:
            return file("audio-cpp/Nemotron-3-Diarization-GGUF/resolve/647d39feaa0e91dca5ce355a95403837b76dff56", "nemotron-3-diarization-bf16.gguf",
                         198_720_928, "84f6f0f12b9ecf2615548427e884534a72fedbca32d00872d95c0f72a078c953")
        }
    }
}

extension Model {
    public var size: Int { file.size }

    /// Its own name, not translated.
    public var product: String {
        switch self {
        case .translatorE4B: "Translate Gemma 4 Sub E4B"
        case .translatorE2B: "Translate Gemma 4 Sub E2B"
        case .gigaAM: "GigaAM v4"
        case .voices: "Nemotron 3"
        }
    }

    /// The folder of the model among the others in `root`.
    public func folder(in root: URL) -> URL { root.appending(path: rawValue) }

    /// Bytes on disk, a file that is only partly downloaded included.
    public func size(in root: URL) -> Int {
        let url = folder(in: root).appending(path: file.path)
        func size(_ path: String) -> Int? { try? FileManager.default.attributesOfItem(atPath: path)[.size] as? Int }
        return size(url.path) ?? size(url.appendingPathExtension("part").path) ?? 0
    }

    /// With everything in its folder, unfinished files too.
    public func delete(from root: URL) throws { try FileManager.default.removeItem(at: folder(in: root)) }
}
