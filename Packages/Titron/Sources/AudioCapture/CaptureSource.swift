import AVFoundation
import TitronCore

/// Audio of one track as 100 ms chunks of 16 kHz mono. Rebuilds the capture when the device changes.
public actor CaptureSource: AudioSource {
    public struct Metrics: Sendable {
        /// From the moment the last sample of a chunk was captured until `next()` returned it.
        public var delay = LatencyHistogram()
        public var restarts = 0
        public var overflowSeconds = 0.0
        public var jumpedSeconds = 0.0
        public var blockFrames = 0
        public var deviceRate = 0.0
    }

    private var target: CaptureTarget
    /// The open capture was made for another target.
    private var isOutdated = false
    private let muted: Bool
    private let chunkFrames = 1_600
    private var stopped = false
    private var capture: DeviceCapture?
    private var resampler: Resampler?
    private var pending: [Float] = []
    private var pendingStart: Int64 = 0
    private var pendingHostEnd: UInt64 = 0
    private var expectedBlock: Int64 = 0
    private var origin: UInt64?
    /// A running device sends blocks even in silence. None for 3 s means it died, for example during sleep; this clock counts sleep.
    private var lastBlock = ContinuousClock.now
    /// The Mac cannot fall asleep while a capture runs, so in a long silence it is closed.
    private var lastSound = ContinuousClock.now
    private let restsAfter: Duration
    private var activity: (any NSObjectProtocol)?
    private var totals = Metrics()

    /// `muted`: the captured apps are not heard while the capture runs. No effect on the microphone.
    /// `restsAfter`: how long nothing must play before the capture is closed until the next sound. Not for the microphone.
    public init(_ target: CaptureTarget, muted: Bool = false, restsAfter: Duration = .seconds(60)) {
        self.restsAfter = restsAfter
        self.muted = muted
        self.target = target
    }

    public var isResting: Bool { capture == nil && !stopped }

    public var metrics: Metrics {
        var result = totals
        if let capture { Self.add(capture, to: &result) }
        return result
    }

    public func start() async throws {
        guard !stopped else { return }
        if activity == nil {  // Without this macOS slows the timers of an app in the background. The capture itself keeps the Mac awake.
            activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Live subtitles")
        }
        if target == .microphone, !(await AVCaptureDevice.requestAccess(for: .audio)) { throw CaptureError.microphoneDenied }
        try open()
    }

    /// Changes what is heard with a gap of about 0.1 s and without an end of the sound.
    public func hear(_ target: CaptureTarget) { (self.target, isOutdated) = (target, true) }

    /// Final, also when it comes before `start()`: a microphone must not open after it.
    public func stop() {
        stopped = true
        close()
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
    }

    /// Waits for 100 ms of audio. Returns less before a gap, nil after `stop()`. An error or a cancelled task ends the capture.
    public func next() async throws -> AudioChunk? {
        do { return try await read() } catch { stop(); throw error }
    }

    private func read() async throws -> AudioChunk? {
        while let capture {
            if pending.count >= chunkFrames { return flush() }
            if target != .microphone, ContinuousClock.now - lastSound > restsAfter, !isAnythingPlaying() {
                try await rest { !isAnythingPlaying() }
                continue
            }
            // Unread blocks come first: after a slow reader the device is alive and its sound must not be thrown away.
            let needsRestart = isOutdated || capture.needsRestart, block = needsRestart ? nil : capture.buffer.read()
            if block == nil, needsRestart || ContinuousClock.now - lastBlock > .seconds(3) {
                if !pending.isEmpty { return flush() }
                try await reopen()
                continue
            }
            if let (block, samples) = block {
                lastBlock = .now
                let gap = block.start != expectedBlock || resampler == nil
                let ready = gap && !pending.isEmpty ? flush() : nil
                if gap {
                    resampler = try Resampler(inputRate: capture.sampleRate)
                    pendingStart = max(pendingStart, position(of: block.hostTime))
                }
                expectedBlock = block.start + Int64(block.frames)
                pending += try resampler?.convert(samples) ?? []
                pendingHostEnd = block.hostTime + AVAudioTime.hostTime(forSeconds: Double(block.frames) / capture.sampleRate)
                totals.blockFrames = block.frames
                if let ready { return ready }
            } else {
                // The callback must not wake anyone, so the reader sleeps until the missing part is due.
                try await Task.sleep(for: .seconds(max(0.005, Double(chunkFrames - pending.count) / AudioChunk.sampleRate / 2)))
            }
        }
        return nil
    }

    private func flush() -> AudioChunk {
        let count = min(pending.count, chunkFrames), left = pending.count - count
        let end = AVAudioTime.seconds(forHostTime: pendingHostEnd) - Double(left) / AudioChunk.sampleRate
        let delay = AVAudioTime.seconds(forHostTime: mach_absolute_time()) - end
        totals.delay.add(delay)
        let chunk = AudioChunk(startSample: pendingStart, samples: Array(pending.prefix(count)), capturedAt: .now - .seconds(delay))
        if !chunk.isSilent { lastSound = .now }
        pending.removeFirst(count)
        pendingStart += Int64(count)
        return chunk
    }

    /// Samples since the first audio of the session; keeps counting through restarts.
    private func position(of host: UInt64) -> Int64 {
        let first = origin ?? host
        origin = first
        return Int64((AVAudioTime.seconds(forHostTime: host) - AVAudioTime.seconds(forHostTime: first)) * AudioChunk.sampleRate)
    }

    /// `stop()` may arrive while `start()` or `reopen()` waits, so the only place that turns the capture on checks for it.
    func open() throws {
        guard !stopped else { return }
        let made = try DeviceCapture(target, muted: muted)
        isOutdated = false
        capture = made
        resampler = nil
        lastBlock = .now
        totals.deviceRate = made.sampleRate
    }

    /// The rest of a chunk is silence and is dropped.
    func rest(while isQuiet: () -> Bool) async throws {
        close()
        pending = []
        while !stopped, isQuiet() { try await Task.sleep(for: .milliseconds(50)) }
        lastSound = .now
        try await reopen()
    }

    func reopen() async throws {
        close()
        totals.restarts += 1
        // Headphones need a moment to appear as the new device, so failures are retried for about 5 s.
        for attempt in 0... {
            do { return try open() } catch where attempt < 20 { try await Task.sleep(for: .milliseconds(250)) }
        }
    }

    /// Stops the device itself: `next()` may still hold the capture while it waits.
    private func close() {
        guard let capture else { return }
        Self.add(capture, to: &totals)
        capture.stop()
        self.capture = nil
    }

    private static func add(_ capture: DeviceCapture, to metrics: inout Metrics) {
        metrics.overflowSeconds += Double(capture.buffer.overflowFrames) / capture.sampleRate
        metrics.jumpedSeconds += Double(capture.buffer.jumpedFrames) / capture.sampleRate
    }
}
