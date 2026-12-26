import Foundation
import TitronCore
import audiocpp

/// GigaAM v4 RNN-T in audio.cpp, writing words as they are spoken. Runs on its own queue: a piece of sound takes 20 ms, too long for a shared thread.
public actor AudioCppSession: SpeechSession {
    public enum Failure: Error { case audiocpp(String), closed }

    public nonisolated let lookahead = 0.32
    private let queue = DispatchSerialQueue(label: "titron.speech", qos: .userInitiated)
    nonisolated public var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }
    private let model: Model
    private var session: OpaquePointer?
    private let request: OpaquePointer?

    private var position: Int64 = 0
    /// How many words of the utterance are final, and its text from the first word that is not. `late`: final words that `text` still begins with.
    private var given = 0, late = 0, text = "", pending = ""

    /// Reads the model and compiles its shaders, so never on the caller's actor.
    @concurrent public static func load(_ file: URL) async throws -> AudioCppSession { try await start(Model(file, family: "gigaam_asr")) }

    /// For a second track, with a copy of the weights: +0.27 GB.
    @concurrent public static func load(beside other: AudioCppSession) async throws -> AudioCppSession { try await start(other.model) }

    private static func start(_ model: Model) async throws -> AudioCppSession {
        let session = try AudioCppSession(model)
        do {
            for _ in 0..<2 {  // Metal compiles its shaders on first use.
                for _ in 0..<50 {
                    try Task.checkCancellation()
                    _ = try await session.append([Float](repeating: 0, count: 1_600))
                }
                _ = try await session.finish()
            }
        } catch {
            await session.close()
            throw error
        }
        return session
    }

    private init(_ model: Model) throws {
        let options = audiocpp_options_create()
        defer { audiocpp_options_free(options) }
        try check(audiocpp_options_set(options, "gigaam_asr.future_context_ms", "320"))
        var session: OpaquePointer?
        try "metal".withCString {
            var backend = audiocpp_backend_config(backend: $0, device: 0, threads: 4)
            try check(audiocpp_session_create(model.pointer, "asr", "streaming", &backend, options, &session))
        }
        (self.model, self.session, request) = (model, session, audiocpp_request_create())
        audiocpp_request_set_option(request, "return_timestamps", "true")
    }

    /// Must be the last call, before the process exits: audio.cpp aborts in `exit` while a session still holds GPU memory.
    public func close() {
        guard session != nil else { return }
        audiocpp_session_free(session)
        audiocpp_request_free(request)
        session = nil
    }

    public func append(_ samples: [Float]) throws -> SpeechUpdate {
        if session == nil { throw Failure.closed }
        if position == 0 { try check(audiocpp_stream_start(session, request)) }
        var event: OpaquePointer?
        try check(audiocpp_stream_push(session, samples, samples.count, Int32(AudioChunk.sampleRate), 1, position, &event))
        defer { audiocpp_event_free(event) }
        position += Int64(samples.count)
        guard let event, let result = audiocpp_event_as_result(event) else { return SpeechUpdate(words: [], pending: pending) }
        // An event has only the new piece of the text, but all the final words.
        text += string { audiocpp_result_text(result, &$0, nil) }
        let words = newWords(of: result)
        late += words.count
        while late > 0, let end = text.drop(while: { $0 == " " }).firstIndex(of: " ") {
            text.removeSubrange(..<end)
            late -= 1
        }
        pending = text.split(separator: " ").dropFirst(late).joined(separator: " ")
        return SpeechUpdate(words: words, pending: pending)
    }

    public func finish() throws -> [Word] {
        if session == nil { throw Failure.closed }
        guard position > 0 else { return [] }
        defer { (position, given, late, text, pending) = (0, 0, 0, "", "") }
        var result: OpaquePointer?
        try check(audiocpp_stream_finish(session, &result))
        defer { audiocpp_result_free(result) }
        return newWords(of: result)
    }

    private func newWords(of result: OpaquePointer?) -> [Word] {
        let count = audiocpp_result_word_count(result)
        defer { given = max(given, count) }
        return (min(given, count)..<count).map { index in
            var start: Int64 = 0, end: Int64 = 0
            let word = string { audiocpp_result_word(result, index, &$0, &start, &end, nil) }
            return Word(word, start: Double(start) / AudioChunk.sampleRate, end: Double(end) / AudioChunk.sampleRate)
        }
    }

    private func string(_ read: (inout UnsafePointer<CChar>?) -> audiocpp_status) -> String {
        var pointer: UnsafePointer<CChar>?
        _ = read(&pointer)
        return pointer.map { String(cString: $0) } ?? ""
    }

    /// Shared by the sessions of both tracks. Read-only after loading.
    final class Model: @unchecked Sendable {
        let pointer: OpaquePointer?

        init(_ file: URL, family: String) throws {
            audiocpp_log_set({ _, _, _ in }, nil)
            var registry: OpaquePointer?, model: OpaquePointer?
            try check(audiocpp_registry_create(nil, &registry))
            defer { audiocpp_registry_free(registry) }
            try family.withCString {
                var config = audiocpp_model_config(family_hint: $0, config_id: nil, weight_id: nil, model_spec_override: nil)
                try check(audiocpp_model_load(registry, file.path, &config, nil, &model))
            }
            pointer = model
        }

        deinit { audiocpp_model_free(pointer) }
    }
}

func check(_ status: audiocpp_status) throws {
    if status != AUDIOCPP_OK { throw AudioCppSession.Failure.audiocpp(String(cString: audiocpp_last_error())) }
}
