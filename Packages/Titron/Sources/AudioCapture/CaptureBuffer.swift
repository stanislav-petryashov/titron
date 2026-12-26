import Accelerate
import CoreAudio
import Synchronization

/// Lock-free queue between the Core Audio thread (only writer) and one reader. All memory is allocated up front.
final class CaptureBuffer: @unchecked Sendable {
    struct Block {
        /// Device frames since the first callback; a jump marks missing audio.
        var start: Int64
        var frames: Int
        /// Host time of the first frame.
        var hostTime: UInt64
    }

    private let samples: UnsafeMutableBufferPointer<Float>
    private let blocks: UnsafeMutableBufferPointer<Block>
    private let samplesWritten = Atomic(0), samplesRead = Atomic(0)
    private let blocksWritten = Atomic(0), blocksRead = Atomic(0)
    private let overflow = Atomic(0), jumped = Atomic(0)

    // Touched only by the writer.
    private var firstSampleTime = Double.nan
    private var nextStart: Int64 = 0

    init(frames: Int) {
        samples = .allocate(capacity: frames)
        samples.initialize(repeating: 0)
        blocks = .allocate(capacity: 16_384)
        blocks.initialize(repeating: Block(start: 0, frames: 0, hostTime: 0))
    }

    deinit {
        samples.deallocate()
        blocks.deallocate()
    }

    /// Frames dropped because the reader fell behind.
    var overflowFrames: Int { overflow.load(ordering: .relaxed) }
    /// Frames missing between callbacks according to the device clock.
    var jumpedFrames: Int { jumped.load(ordering: .relaxed) }

    /// Real-time thread: no allocation, locks or logging. Expects Float32 and mixes all channels to mono.
    func write(_ list: UnsafePointer<AudioBufferList>, at time: AudioTimeStamp) {
        let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: list))
        var channels = 0, frames = Int.max
        for buffer in buffers where buffer.mNumberChannels > 0 && buffer.mData != nil {
            channels += Int(buffer.mNumberChannels)
            frames = min(frames, Int(buffer.mDataByteSize) / (4 * Int(buffer.mNumberChannels)))
        }
        guard channels > 0, frames > 0, frames < Int.max else { return }

        if firstSampleTime.isNaN { firstSampleTime = time.mSampleTime }
        var start = Int64((time.mSampleTime - firstSampleTime).rounded())
        if start < nextStart {  // The device restarted its clock.
            firstSampleTime = time.mSampleTime - Double(nextStart)
            start = nextStart
        }
        if start > nextStart { jumped.wrappingAdd(Int(start - nextStart), ordering: .relaxed) }
        nextStart = start + Int64(frames)

        let written = samplesWritten.load(ordering: .relaxed), block = blocksWritten.load(ordering: .relaxed)
        guard written - samplesRead.load(ordering: .acquiring) + frames <= samples.count,
              block - blocksRead.load(ordering: .acquiring) < blocks.count
        else {
            overflow.wrappingAdd(frames, ordering: .relaxed)
            return
        }
        let offset = written % samples.count, head = min(frames, samples.count - offset)
        mix(buffers, channels, from: 0, count: head, to: offset)
        mix(buffers, channels, from: head, count: frames - head, to: 0)
        blocks[block % blocks.count] = Block(start: start, frames: frames, hostTime: time.mHostTime)
        samplesWritten.store(written + frames, ordering: .releasing)
        blocksWritten.store(block + 1, ordering: .releasing)
    }

    private func mix(_ buffers: UnsafeMutableAudioBufferListPointer, _ channels: Int, from first: Int, count: Int, to offset: Int) {
        guard count > 0, let target = samples.baseAddress.map({ $0 + offset }) else { return }
        vDSP_vclr(target, 1, vDSP_Length(count))
        for buffer in buffers {
            guard let data = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
            let stride = Int(buffer.mNumberChannels)
            for channel in 0..<stride {
                vDSP_vadd(data + first * stride + channel, stride, target, 1, target, 1, vDSP_Length(count))
            }
        }
        var scale = 1 / Float(channels)
        if channels > 1 { vDSP_vsmul(target, 1, &scale, target, 1, vDSP_Length(count)) }
    }

    /// Oldest unread block, or nil.
    func read() -> (block: Block, samples: [Float])? {
        let index = blocksRead.load(ordering: .relaxed)
        guard index < blocksWritten.load(ordering: .acquiring) else { return nil }
        let block = blocks[index % blocks.count], from = samplesRead.load(ordering: .relaxed)
        let offset = from % samples.count, head = min(block.frames, samples.count - offset)
        let copy = [Float](samples[offset..<offset + head]) + samples[0..<block.frames - head]
        samplesRead.store(from + block.frames, ordering: .releasing)
        blocksRead.store(index + 1, ordering: .releasing)
        return (block, copy)
    }
}
