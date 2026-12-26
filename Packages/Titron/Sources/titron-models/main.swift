import AVFAudio
import Foundation
import TitronCore
import SpeechAudioCpp
import TranslationLlama

let usage = """
    titron-models <GigaAM .gguf> <translator .gguf> <seconds per file> <16 kHz mono wav>...
    titron-models <GigaAM .gguf> text <seconds per file> <16 kHz mono wav>...   only recognition, as fast as possible, one JSON line per file
    titron-models phrases <translator .gguf> <live_*.json> <result.json> [\(Language.allCases.map(\.rawValue).joined(separator: " | "))]   only translation, into Russian without the last one, each phrase with the three before it, the same as replay.py --context --previous=3 --digits
    titron-models rest <translator .gguf>   the same phrase before and after the translator left the memory: the text must match
    titron-models download <\(Model.allCases.map(\.rawValue).joined(separator: "|"))> <folder>

    """
let arguments = CommandLine.arguments.dropFirst()
if arguments.count == 3, arguments[1] == "download", let model = Model(rawValue: arguments[2]) {
    let file = model.file
    try await file.download(to: URL(filePath: arguments[3])) { print(file.path, $0 / 1_000_000, "of", file.size / 1_000_000, "MB") }
    exit(0)
}
if 4...5 ~= arguments.count, arguments[1] == "phrases" {
    guard let language = arguments.count == 5 ? Language(rawValue: arguments[5]) : .russian else { print(usage); exit(2) }
    let translator = try await LlamaTranslator.load(URL(filePath: arguments[2]))
    await translator.keep(Terms(Terms.builtIn))
    await translator.translate(into: language)
    let clock = ContinuousClock()
    var run = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(filePath: arguments[3]))) as! [String: Any], phrases = run["phrases"] as! [[String: Any]], before: [Exchange] = []
    for i in phrases.indices {
        if i > 0, phrases[i - 1]["episode"] as! String != phrases[i]["episode"] as! String { before = [] }
        let english = phrases[i]["en"] as! String, start = clock.now, translation = try await translator.translate(english, after: before, fixed: "")
        phrases[i]["ru"] = translation; phrases[i]["mt"] = (clock.now - start) / .seconds(1)
        before = before.suffix(2) + [Exchange(english: english, translation: translation)]
    }
    run["phrases"] = phrases
    try JSONSerialization.data(withJSONObject: run).write(to: URL(filePath: arguments[4]))
    await translator.close()
    exit(0)
}
if arguments.count == 2, arguments[1] == "rest" {
    let translator = try await LlamaTranslator.load(URL(filePath: arguments[2])), clock = ContinuousClock(), phrase = "We do not restart the 42 servers before Monday."
    func translate(_ state: String) async throws -> String {
        let start = clock.now, translation = try await translator.translate(phrase, after: [], fixed: "")
        print(state, (clock.now - start) / .seconds(1), "s,", Usage.now.summary(since: .now, seconds: 1), translation)
        return translation
    }
    let first = try await translate("loaded")
    for _ in 0..<3 {
        await translator.rest()
        await translator.rest()  // Must be harmless.
        print("resting", Usage.now.summary(since: .now, seconds: 1))
        let again = try await translate("after a rest")
        precondition(again == first)
    }
    await translator.close()
    do { try await translator.wake(); preconditionFailure("closed, but loaded again") } catch LlamaTranslator.Failure.closed {}
    exit(0)
}
guard arguments.count >= 4, let limit = Double(arguments[3]) else { print(usage); exit(2) }
setvbuf(stdout, nil, _IOLBF, 0)

func load(_ path: String) throws -> [Float] {
    let file = try AVAudioFile(forReading: URL(filePath: path))
    guard file.processingFormat.sampleRate == 16_000, file.processingFormat.channelCount == 1,
          let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(min(Double(file.length), limit * 16_000)))
    else { throw CocoaError(.fileReadCorruptFile) }
    try file.read(into: buffer, frameCount: buffer.frameCapacity)
    return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
}

let files = try arguments.dropFirst(3).map(load), speech = try await AudioCppSession.load(URL(filePath: arguments[1]))

if arguments[2] == "text" {
    struct Line: Encodable { let file: String, text: String, starts: [Double], ends: [Double] }
    for (path, samples) in zip(arguments.dropFirst(3), files) {
        let words = try await speech.append(samples).words + speech.finish()
        print(String(decoding: try JSONEncoder().encode(Line(file: URL(filePath: path).lastPathComponent, text: words.map(\.text).joined(separator: " "), starts: words.map(\.start), ends: words.map(\.end))), as: UTF8.self))
    }
    await speech.close()
    exit(0)
}

/// Plays the files at the speed of speech, with 20 s of "lost" sound between them, so that nothing is carried over.
actor Files: AudioSource {
    private let files: [[Float]]
    private var file = 0, offset = 0, position: Int64 = 0, due = SuspendingClock.now

    init(_ files: [[Float]]) { self.files = files }
    func start() { due = .now }
    func stop() { file = files.count }
    func next() async throws -> AudioChunk? {
        guard file < files.count else { return nil }
        let samples = Array(files[file][offset..<min(offset + 1_600, files[file].count)])
        due += .seconds(Double(samples.count) / AudioChunk.sampleRate)
        try await SuspendingClock().sleep(until: due, tolerance: .zero)
        defer {
            position += Int64(samples.count)
            offset += samples.count
            if offset == files[file].count { (file, offset, position) = (file + 1, 0, position + 320_000) }
        }
        return AudioChunk(startSample: position, samples: samples, capturedAt: due)
    }
}

let translator = try await LlamaTranslator.load(URL(filePath: arguments[2]))
await translator.keep(Terms(Terms.builtIn))
let pipeline = Pipeline(source: Files(files), speech: speech, translator: translator)
let before = Usage.now, began = ContinuousClock.now
print("from", Date.now.formatted(.iso8601))
async let shown: Void = { for await phrase in pipeline.phrases where phrase.stage == .translated && phrase.id < 4 { print("  EN \(phrase.english)\n  RU \(phrase.translation)") } }()
try await pipeline.run()
await shown
print("to", Date.now.formatted(.iso8601))
print(await pipeline.metrics.summary)
print(Usage.now.summary(since: before, seconds: (ContinuousClock.now - began) / .seconds(1)))
await speech.close()
await translator.close()
