import AVFoundation
import TitronCore

/// Streaming conversion of mono Float32 to 16 kHz.
struct Resampler {
    struct Failure: Error { let rate: Double }
    private let converter: AVAudioConverter
    let inputRate: Double

    init(inputRate: Double) throws {
        guard let input = AVAudioFormat(standardFormatWithSampleRate: inputRate, channels: 1),
              let output = AVAudioFormat(standardFormatWithSampleRate: AudioChunk.sampleRate, channels: 1),
              let converter = AVAudioConverter(from: input, to: output)
        else { throw Failure(rate: inputRate) }
        converter.primeMethod = .none  // Output starts at the first input sample instead of waiting for the filter.
        self.converter = converter
        self.inputRate = inputRate
    }

    func convert(_ samples: [Float]) throws -> [Float] {
        let capacity = AVAudioFrameCount(Double(samples.count) * AudioChunk.sampleRate / inputRate) + 32
        guard !samples.isEmpty else { return [] }
        guard let input = AVAudioPCMBuffer(pcmFormat: converter.inputFormat, frameCapacity: AVAudioFrameCount(samples.count)),
              let output = AVAudioPCMBuffer(pcmFormat: converter.outputFormat, frameCapacity: capacity),
              let source = input.floatChannelData?[0], let result = output.floatChannelData?[0]
        else { throw Failure(rate: inputRate) }
        source.update(from: samples, count: samples.count)
        input.frameLength = AVAudioFrameCount(samples.count)
        nonisolated(unsafe) var pending: AVAudioPCMBuffer? = input  // The block runs inside `convert`, on this thread.
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, state in
            defer { pending = nil }
            state.pointee = pending == nil ? .noDataNow : .haveData
            return pending
        }
        if status == .error { throw error ?? Failure(rate: inputRate) as any Error }
        return [Float](UnsafeBufferPointer(start: result, count: Int(output.frameLength)))
    }
}
