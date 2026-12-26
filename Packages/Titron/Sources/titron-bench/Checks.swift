import Accelerate
import AudioCapture
import AVFoundation
import TitronCore

/// Prints levels only: the sound itself is neither stored nor written to disk.
func capture(_ name: String, _ target: CaptureTarget, muted: Bool, seconds: Double) async throws {
    let source = CaptureSource(target, muted: muted)
    let stopper = Task { try await Task.sleep(for: .seconds(seconds)); await source.stop() }
    defer { stopper.cancel() }
    try await source.start()
    var received = 0, silent = 0, end: Int64 = 0, gaps = 0, peak: Float = 0, sinceReport = 0
    while let chunk = try await source.next() {
        if chunk.startSample > end + 160 { gaps += 1; print(name, String(format: "gap of %.2f s", Double(chunk.startSample - end) / 16_000)) }
        end = chunk.startSample + Int64(chunk.samples.count)
        received += chunk.samples.count
        if chunk.isSilent { silent += chunk.samples.count }
        peak = max(peak, vDSP.maximumMagnitude(chunk.samples))
        sinceReport += chunk.samples.count
        if sinceReport >= 32_000 {
            print(name, String(format: "%5.1f s  peak %6.1f dB", Double(end) / 16_000, 20 * log10(max(peak, 1e-6))))
            (peak, sinceReport) = (0, 0)
        }
    }
    report(name, await source.metrics)
    print(name, String(format: "received %.1f s in %.0f s, silence %.0f%%, gaps %d", Double(received) / 16_000, seconds, 100 * Double(silent) / Double(max(received, 1)), gaps))
}

func report(_ name: String, _ m: CaptureSource.Metrics) {
    let p = [0.5, 0.95, 0.99].map { m.delay.percentile($0).map(String.init) ?? "-" }.joined(separator: " / ")
    print(name, "delay of a 100 ms chunk p50 / p95 / p99: \(p) ms; device \(Int(m.deviceRate)) Hz, \(m.blockFrames) frames per callback;",
          String(format: "lost: reader %.3f s, device %.3f s; restarts %d", m.overflowSeconds, m.jumpedSeconds, m.restarts))
}

func loopback(seconds: Double) async throws {
    guard let sound = noise(seconds: seconds, level: 0.3), let data = sound.floatChannelData?[0] else { return }
    let (engine, player) = try startEngine(sound.format)

    let source = CaptureSource(.process(getpid()), muted: true)
    try await source.start()
    let begin = AVAudioTime.seconds(forHostTime: mach_absolute_time()) + 0.5
    queue(sound, on: player)
    player.play(at: AVAudioTime(hostTime: AVAudioTime.hostTime(forSeconds: begin)))
    let stopper = Task { try await Task.sleep(for: .seconds(seconds + 1)); await source.stop() }
    defer { stopper.cancel() }

    var heard: [Float] = [], arrivals: [(end: Int, at: Double)] = []
    while let chunk = try await source.next() {
        let start = Int(chunk.startSample)
        if start > heard.count { heard += [Float](repeating: 0, count: start - heard.count) }
        heard += chunk.samples
        arrivals.append((heard.count, AVAudioTime.seconds(forHostTime: mach_absolute_time())))
    }
    player.stop()
    engine.stop()
    report("loopback", await source.metrics)

    let expected = stride(from: 0, to: Int(sound.frameLength) - 2, by: 3).map { (data[$0] + data[$0 + 1] + data[$0 + 2]) / 3 }
    let window = 8_000
    var lags: [Int] = [], worst: Float = 1
    for second in 0..<Int(seconds) - 1 {
        let probe = Array(expected[second * 16_000 + 4_000..<second * 16_000 + 4_000 + window])
        let from = max(0, (lags.last ?? 16_000) - 1_600 + second * 16_000 + 4_000 - (lags.isEmpty ? 16_000 : 0)), to = min(heard.count, from + window + (lags.isEmpty ? 40_000 : 3_200))
        guard to - from > window else { print("loopback: nothing heard at second \(second)"); continue }
        let area = Array(heard[from..<to]), scores = vDSP.correlate(area, withKernel: probe)
        let (index, value) = vDSP.indexOfMaximum(scores)
        let part = area[Int(index)..<Int(index) + window]
        worst = min(worst, value / max(sqrt(vDSP.sumOfSquares(part) * vDSP.sumOfSquares(probe)), 1e-9))
        lags.append(from + Int(index) - (second * 16_000 + 4_000))
    }
    guard let first = lags.first, let last = lags.last else { return print("loopback: the tap returned silence; allow \"System Audio Recording\" for this app") }
    // The signal's sample k leaves the player at begin + k / 16000 and sits at heard[k + first].
    let delays = arrivals.filter { $0.end > first && $0.end - first < expected.count }.map { $0.at - begin - Double($0.end - first) / 16_000 }.sorted()
    print(String(format: "loopback: %d windows, similarity at worst %.3f, position moved by %d samples (first %d, last %d, spread %d)", lags.count, worst, last - first, first, last, lags.max()! - lags.min()!))
    if !delays.isEmpty { print(String(format: "loopback: from the planned playback time to our code p50 %.0f ms, p95 %.0f ms", delays[delays.count / 2] * 1000, delays[delays.count * 95 / 100] * 1000)) }
}

/// Three rounds: 6 s of silence, of which the capture rests the last ones, then 3 s of noise.
func rest() async throws {
    guard let sound = noise(seconds: 3, level: 0.3) else { return }
    let source = CaptureSource(.system, muted: true, restsAfter: .seconds(2))
    try await source.start()
    let player = Task {
        for round in 1...3 {
            try await Task.sleep(for: .seconds(6))
            let rests = await source.metrics.restarts, isResting = await source.isResting
            let (engine, player) = try startEngine(sound.format)
            queue(sound, on: player)
            player.play()
            print("round \(round): the capture \(isResting ? "rests" : "does NOT rest"), restarts \(rests)")
            try await Task.sleep(for: .seconds(3.5))
            engine.stop()
        }
        await source.stop()
    }
    defer { player.cancel() }
    var heard = 0.0
    while let chunk = try await source.next() {
        if !chunk.isSilent { heard += Double(chunk.samples.count) / 16_000 } else if heard > 0 {
            print(String(format: "lost %.2f s of the start", 3 - heard))
            heard = 0
        }
    }
    if heard > 0 { print(String(format: "lost %.2f s of the start", 3 - heard)) }
}

/// Plays the test noise almost inaudibly, for a capture running in another process.
func play(seconds: Double) async throws {
    guard let sound = noise(seconds: seconds, level: 0.01) else { return }
    let (engine, player) = try startEngine(sound.format)
    queue(sound, on: player)
    player.play()
    try await Task.sleep(for: .seconds(seconds))
    engine.stop()
}

/// Repeatable noise, softened so that most of it survives 16 kHz.
func noise(seconds: Double, level: Float) -> AVAudioPCMBuffer? {
    guard let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1),
          let sound = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(48_000 * seconds)), let data = sound.floatChannelData?[0]
    else { return nil }
    sound.frameLength = sound.frameCapacity
    var state: UInt32 = 1, low: Float = 0
    for i in 0..<Int(sound.frameLength) {
        state = state &* 1_664_525 &+ 1_013_904_223
        low += 0.3 * (Float(state >> 16) / 32_768 - 1 - low)
        data[i] = low * level
    }
    return sound
}

func startEngine(_ format: AVAudioFormat) throws -> (AVAudioEngine, AVAudioPlayerNode) {
    let engine = AVAudioEngine(), player = AVAudioPlayerNode()
    engine.attach(player)
    engine.connect(player, to: engine.mainMixerNode, format: format)
    try engine.start()
    return (engine, player)
}

/// In async code the compiler prefers the overload that waits for the end of playback.
func queue(_ sound: AVAudioPCMBuffer, on player: AVAudioPlayerNode) {
    player.scheduleBuffer(sound, completionHandler: nil)
}
