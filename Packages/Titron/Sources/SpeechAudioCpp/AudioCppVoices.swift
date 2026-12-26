import Foundation
import TitronCore
import audiocpp

/// Nemotron 3 Diarization in audio.cpp: who speaks when, up to eight voices. A turn is reported about a second after it has ended.
public actor AudioCppVoices: VoiceSession {
    private let queue = DispatchSerialQueue(label: "titron.voices", qos: .utility)
    nonisolated public var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }
    private let model: AudioCppSession.Model
    private var session: OpaquePointer?
    private var position: Int64 = 0, waiting: [Float] = []
    /// The model works in steps of 0.72 s.
    private let step = 11_520

    @concurrent public static func load(_ file: URL) async throws -> AudioCppVoices { try AudioCppVoices(AudioCppSession.Model(file, family: "nemotron_3_diar")) }

    private init(_ model: AudioCppSession.Model) throws {
        let options = audiocpp_options_create()
        defer { audiocpp_options_free(options) }
        try check(audiocpp_options_set(options, "nemotron_3_diar.latency_profile", "low"))
        var session: OpaquePointer?
        try "metal".withCString {
            var backend = audiocpp_backend_config(backend: $0, device: 0, threads: 4)
            try check(audiocpp_session_create(model.pointer, "diar", "streaming", &backend, options, &session))
        }
        (self.model, self.session) = (model, session)
    }

    public func append(_ samples: [Float]) throws -> [Turn] {
        waiting += samples
        var turns: [Turn] = []
        while waiting.count >= step {
            turns += try push(Array(waiting.prefix(step)))
            waiting.removeFirst(step)
        }
        return turns
    }

    public func finish() throws -> [Turn] {
        defer { close() }
        var turns = waiting.isEmpty ? [] : try push(waiting)
        guard position > 0 else { return turns }
        var result: OpaquePointer?
        try check(audiocpp_stream_finish(session, &result))
        defer { audiocpp_result_free(result) }
        turns += self.turns(of: result)
        return turns
    }

    private func push(_ samples: [Float]) throws -> [Turn] {
        if session == nil { throw AudioCppSession.Failure.closed }
        if position == 0 { try check(audiocpp_stream_start(session, nil)) }
        var event: OpaquePointer?
        try check(audiocpp_stream_push(session, samples, samples.count, Int32(AudioChunk.sampleRate), 1, position, &event))
        defer { audiocpp_event_free(event) }
        position += Int64(samples.count)
        return event.flatMap { audiocpp_event_as_result($0) }.map(turns) ?? []
    }

    private func turns(of result: OpaquePointer?) -> [Turn] {
        (0..<audiocpp_result_speaker_turn_count(result)).compactMap { index in
            var start: Int64 = 0, end: Int64 = 0, name: UnsafePointer<CChar>?
            // The names are speaker_0 to speaker_7.
            guard audiocpp_result_speaker_turn(result, index, &start, &end, &name, nil, nil) == AUDIOCPP_OK, let name, let voice = String(cString: name).split(separator: "_").last.flatMap({ Int($0) }) else { return nil }
            return Turn(voice: voice, start: Double(start) / AudioChunk.sampleRate, end: Double(end) / AudioChunk.sampleRate)
        }
    }

    private func close() {
        audiocpp_session_free(session)
        session = nil
    }
}
