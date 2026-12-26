import Foundation

/// 16 kHz mono. A jump in `startSample` means audio was lost or the source was silent and sent nothing.
public struct AudioChunk: Sendable {
    public static let sampleRate = 16_000.0
    public let startSample: Int64
    public let samples: [Float]
    /// When the last sample was captured.
    public let capturedAt: SuspendingClock.Instant

    public init(startSample: Int64, samples: [Float], capturedAt: SuspendingClock.Instant = .now) {
        self.startSample = startSample
        self.samples = samples
        self.capturedAt = capturedAt
    }

    /// Nothing plays. Quiet speech and comfort noise are louder than -80 dB, so skipping such chunks cannot lose words.
    public var isSilent: Bool { samples.allSatisfy { abs($0) < 1e-4 } }
}

public extension AudioChunk {
    /// Loudness from 0 (-60 dB and quieter) to 1.
    var level: Double {
        let power = samples.reduce(0.0) { $0 + Double($1 * $1) } / Double(max(1, samples.count))
        return min(1, max(0, 1 + log10(max(power, 1e-12)) / 6))
    }
}

/// Pull-based: the capture ring buffer is the only audio queue.
public protocol AudioSource: Sendable {
    func start() async throws
    func next() async throws -> AudioChunk?
    func stop() async
}
