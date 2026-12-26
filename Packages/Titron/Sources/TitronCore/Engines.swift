/// Times are seconds: from the start of the utterance in what `SpeechSession` returns, of the sound in `Pipeline`, since 1970 in a `Phrase`.
public struct Word: Sendable, Equatable {
    public let text: String, start: Double, end: Double

    public init(_ text: String, start: Double, end: Double) {
        self.text = text
        self.start = start
        self.end = end
    }
}

/// `words` are new and never change again; `pending` is the word being spoken.
public struct SpeechUpdate: Sendable {
    public let words: [Word], pending: String

    public init(words: [Word], pending: String) {
        self.words = words
        self.pending = pending
    }
}

public protocol SpeechSession: Sendable {
    /// Seconds of sound the model hears after a word before it writes the word.
    var lookahead: Double { get }
    func append(_ samples: [Float]) async throws -> SpeechUpdate
    /// Ends the utterance and returns its last words. The next samples start a new one.
    func finish() async throws -> [Word]
}

public struct Exchange: Sendable, Equatable {
    public let english: String, translation: String

    public init(english: String, translation: String) {
        self.english = english
        self.translation = translation
    }
}

public protocol Translator: Sendable {
    /// `previous`: the last phrases, oldest first. `fixed` opens the answer. Throws `CancellationError` soon after its task is cancelled.
    func translate(_ text: String, after previous: [Exchange], fixed: String) async throws -> String
}

/// One voice speaks without a break.
public struct Turn: Sendable, Equatable {
    public let voice: Int, start: Double, end: Double

    public init(voice: Int, start: Double, end: Double) { (self.voice, self.start, self.end) = (voice, start, end) }
}

public protocol VoiceSession: Sendable {
    /// The turns that have ended. Their times are seconds of the sound given so far.
    func append(_ samples: [Float]) async throws -> [Turn]
    /// The last turns. Must be the last call: it frees the model.
    func finish() async throws -> [Turn]
}
