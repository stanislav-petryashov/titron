import AudioCapture
import Foundation
import SpeechAudioCpp
import TitronCore
import TranslationLlama

protocol Recogniser: SpeechSession {
    /// A second one for another track, with the same model in memory.
    func another() async throws -> any Recogniser
    func close() async
}

protocol LiveTranslator: Translator {
    func keep(_ terms: Terms) async
    func translate(into language: Language) async
    /// `rest`: out of the memory until `wake` or the next phrase.
    func rest() async
    func wake() async throws
    func close() async
}

protocol MacSound: AudioSource {
    var metrics: CaptureSource.Metrics { get async }
    func hear(_ target: CaptureTarget) async
}

extension AudioCppSession: Recogniser {
    nonisolated func another() async throws -> any Recogniser { try await AudioCppSession.load(beside: self) }
}
extension LlamaTranslator: LiveTranslator {}
extension CaptureSource: MacSound {}

/// Where a session takes the models and the sound from. The tests give their own.
struct Engines: Sendable {
    var speech: @Sendable (URL) async throws -> any Recogniser = { try await AudioCppSession.load($0) }
    var translator: @Sendable (URL) async throws -> any LiveTranslator = { try await LlamaTranslator.load($0) }
    var sound: @Sendable (CaptureTarget, _ muted: Bool) -> any MacSound = { CaptureSource($0, muted: $1) }
}
