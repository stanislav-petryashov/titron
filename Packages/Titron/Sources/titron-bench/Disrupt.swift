import AudioCapture
import AVFoundation
import CoreAudio

/// Breaks a running capture the way unplugged headphones and sleep do, and measures how long the sound is missing.
/// It changes the default devices for a few seconds and puts them back.
func disrupt() async throws {
    let system = AudioHardwareSystem.shared
    let player = Task { try await playThroughDeviceChanges() }
    defer { player.cancel() }
    let sound = Listener(), voice = Listener()
    async let first: Void = sound.run(CaptureSource(.process(getpid()), muted: true))
    async let second: Void = voice.run(CaptureSource(.microphone))
    try await Task.sleep(for: .seconds(3))

    for (name, selector, listener) in [("output", kAudioHardwarePropertyDefaultOutputDevice, sound), ("microphone", kAudioHardwarePropertyDefaultInputDevice, voice)] {
        guard let original = try selector == kAudioHardwarePropertyDefaultOutputDevice ? system.defaultOutputDevice : system.defaultInputDevice,
              let fake = try system.makeAggregateDevice(description: [
                  kAudioAggregateDeviceNameKey: "Titron test device", kAudioAggregateDeviceUIDKey: UUID().uuidString,
                  kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: try original.uid]],
              ]) else { throw CaptureError.noDevice }
        do {
            try setDefault(selector, fake.id)
            await listener.report("\(name) connected", limit: 1)
            try system.destroyAggregateDevice(fake)
            await listener.report("\(name) unplugged", limit: 1)
        } catch { try? system.destroyAggregateDevice(fake); try? setDefault(selector, original.id); throw error }
        try setDefault(selector, original.id)
        try await Task.sleep(for: .seconds(1))
    }
    // The built-in microphone keeps working under the test one, so sound alone does not prove that the capture moved.
    let moves = await voice.source?.metrics.restarts ?? 0
    print(moves >= 2 ? "ok    " : "FAILED", "capture followed the microphone", moves, "times, expected at least 2")
    for device in try system.devices where try device.name == "Titron capture" { AudioHardwareDestroyAggregateDevice(device.id) }
    await sound.report("capture device died", limit: 4.5, wait: 7)
    await sound.source?.stop(); await voice.source?.stop()
    _ = try await (first, second)
}

private actor Listener {
    private(set) var source: CaptureSource?
    private var arrived: [(at: ContinuousClock.Instant, silent: Bool)] = []

    func run(_ source: CaptureSource) async throws {
        self.source = source
        try await source.start()
        while let chunk = try await source.next() { arrived.append((.now, chunk.isSilent)) }
    }

    /// Call right after the event. Chunks must keep coming, and sound must be back at the end.
    /// Silent chunks in between are the test player restarting on the new device, not the capture.
    func report(_ event: String, limit: Double, wait: Double = 4) async {
        let start = ContinuousClock.now
        try? await Task.sleep(for: .seconds(wait))
        let after = arrived.filter { $0.at > start }, sounding = after.filter { !$0.silent }.map(\.at)
        func longest(_ times: [ContinuousClock.Instant]) -> Double { let all = [start] + times + [.now]; return zip(all.dropFirst(), all).map { ($0 - $1) / .seconds(1) }.max() ?? wait }
        let missing = longest(after.map(\.at)), back = sounding.last.map { .now - $0 < .seconds(0.5) } ?? false
        print(missing < limit && back ? "ok    " : "FAILED", event, String(format: "- no chunks for at most %.2f s, allowed %.1f; no sound for %.2f s,", missing, limit, longest(sounding)), back ? "sound is back" : "no sound at the end")
    }
}

private func setDefault(_ selector: AudioObjectPropertySelector, _ device: AudioDeviceID) throws {
    var address = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain), id = device
    let status = AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, UInt32(MemoryLayout<AudioDeviceID>.size), &id)
    if status != noErr { throw CaptureError.coreAudio(status) }
}

/// AVAudioEngine stops when the output device changes, so it is started again.
private func playThroughDeviceChanges() async throws {
    guard let sound = noise(seconds: 60, level: 0.3) else { return }
    while !Task.isCancelled {
        guard let (engine, player) = try? startEngine(sound.format) else { try await Task.sleep(for: .milliseconds(50)); continue }
        defer { engine.stop() }
        queue(sound, on: player)
        player.play()
        while engine.isRunning { try await Task.sleep(for: .milliseconds(20)) }
    }
}
