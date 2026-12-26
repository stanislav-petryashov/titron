import AVFoundation
import CoreAudio
import TitronCore
import Synchronization
import Testing
@testable import AudioCapture

private func feed(_ buffer: CaptureBuffer, _ samples: [Float], channels: Int = 1, at time: Double, host: UInt64 = 0) {
    var samples = samples
    samples.withUnsafeMutableBytes { bytes in
        var list = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(mNumberChannels: UInt32(channels), mDataByteSize: UInt32(bytes.count), mData: bytes.baseAddress))
        var stamp = AudioTimeStamp()
        stamp.mSampleTime = time
        stamp.mHostTime = host
        buffer.write(&list, at: stamp)
    }
}

@Test func keepsOrderAcrossTheEndOfTheRing() {
    let buffer = CaptureBuffer(frames: 10)
    for i in 0..<20 {
        feed(buffer, [Float(i), Float(i) + 0.25, Float(i) + 0.5], at: Double(i * 3))
        let got = buffer.read()
        #expect(got?.samples == [Float(i), Float(i) + 0.25, Float(i) + 0.5])
        #expect(got?.block.start == Int64(i * 3))
    }
    #expect(buffer.read() == nil)
    #expect(buffer.overflowFrames == 0 && buffer.jumpedFrames == 0)
}

@Test func mixesChannelsToMono() {
    let buffer = CaptureBuffer(frames: 8)
    feed(buffer, [1, 0, 0.5, 0.5, -1, 1], channels: 2, at: 0)
    #expect(buffer.read()?.samples == [0.5, 0.5, 0])
}

@Test func countsOverflowAndKeepsOldAudio() {
    let buffer = CaptureBuffer(frames: 4)
    feed(buffer, [1, 2, 3], at: 0)
    feed(buffer, [4, 5, 6], at: 3)
    #expect(buffer.overflowFrames == 3)
    #expect(buffer.read()?.samples == [1, 2, 3])
    feed(buffer, [7, 8], at: 6)
    #expect(buffer.read()?.block.start == 6)
}

@Test func reportsMissingFramesAndSurvivesAClockReset() {
    let buffer = CaptureBuffer(frames: 100)
    feed(buffer, [1, 2], at: 1000)
    feed(buffer, [3, 4], at: 1010)
    feed(buffer, [5, 6], at: 0)
    #expect([buffer.read(), buffer.read(), buffer.read()].map { $0?.block.start } == [0, 10, 12])
    #expect(buffer.jumpedFrames == 8)
}

@Test func losesNothingBetweenThreads() async {
    let buffer = CaptureBuffer(frames: 4_096), blocks = 20_000
    let writer = Thread {
        for i in 0..<blocks {
            feed(buffer, [Float](repeating: Float(i), count: 64), at: Double(i * 64))
            if i % 16 == 0 { usleep(100) }
        }
    }
    writer.start()
    var expected: Float = 0, intact = true, seen = 0
    while seen + buffer.overflowFrames / 64 < blocks {
        guard let (block, samples) = buffer.read() else { await Task.yield(); continue }
        expected = Float(block.start / 64)
        intact = intact && samples.count == 64 && samples.allSatisfy { $0 == expected }
        seen += 1
    }
    #expect(intact)
    #expect(seen > 0)
}

@Test(arguments: [16_000.0, 24_000, 44_100, 48_000])
func resamplesWithoutDrift(rate: Double) throws {
    let resampler = try Resampler(inputRate: rate)
    var out: [Float] = [], phase = 0
    for _ in 0..<Int(rate * 5 / 480) {
        out += try resampler.convert((0..<480).map { sin(2 * .pi * 440 * Float(phase + $0) / Float(rate)) * 0.5 })
        phase += 480
    }
    #expect(abs(Double(out.count) - Double(phase) * 16_000 / rate) < 40)
    let crossings = zip(out, out.dropFirst()).count { $0 < 0 && $1 >= 0 }
    #expect(abs(Double(crossings) / (Double(out.count) / 16_000) - 440) < 1)
}

@Test func percentiles() {
    var histogram = LatencyHistogram()
    #expect(histogram.percentile(0.5) == nil)
    for ms in 1...100 { histogram.add(Double(ms) / 1000) }
    #expect([0.5, 0.95, 0.99].map { histogram.percentile($0) } == [50, 95, 99])
}

@Test func staysOffWhenStoppedBeforeOpening() async throws {
    let source = CaptureSource(.system)
    await source.stop()
    try await source.start()
    try await source.open()  // What `start()` and `reopen()` do after waiting.
    #expect(try await source.next() == nil)
}

@Test func stopEndsTheWaitForADevice() async throws {
    let source = CaptureSource(.process(-1))
    await #expect(throws: (any Error).self) { try await source.start() }
    let waiting = Task { try await source.reopen() }
    try await Task.sleep(for: .milliseconds(300))
    await source.stop()
    try await waiting.value  // Would throw after 5 s of retries if it ignored `stop()`.
    #expect(try await source.next() == nil)
}

@Test func stopEndsTheRest() async throws {
    let source = CaptureSource(.process(-1))
    let resting = Task { try await source.rest { true } }
    try await Task.sleep(for: .milliseconds(200))
    await source.stop()
    try await resting.value  // Would never end if it ignored `stop()`, and would throw if it opened the device.
    #expect(try await source.next() == nil)
}

@Test func aRemovedListenerIsNotCalled() async throws {
    let system = AudioHardwareSystem.shared, calls = Atomic(0)
    /// A private device: only this process sees it.
    func change() async throws {
        let device = try #require(try system.makeAggregateDevice(description: [kAudioAggregateDeviceNameKey: "Titron test", kAudioAggregateDeviceUIDKey: UUID().uuidString, kAudioAggregateDeviceIsPrivateKey: true]))
        try await Task.sleep(for: .milliseconds(300))
        try system.destroyAggregateDevice(device)
        try await Task.sleep(for: .milliseconds(300))
    }
    var listener: PropertyListener? = try PropertyListener(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDevices) { calls.add(1, ordering: .relaxed) }
    try await change()
    let heard = calls.load(ordering: .relaxed)
    #expect(heard > 0)
    withExtendedLifetime(listener) {}
    listener = nil
    try await change()
    #expect(calls.load(ordering: .relaxed) == heard)
}
