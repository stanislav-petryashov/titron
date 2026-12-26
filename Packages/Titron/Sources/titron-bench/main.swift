import AudioCapture
import CoreAudio
import Foundation
import TitronCore

let usage = """
titron-bench apps                          processes known to Core Audio
titron-bench loopback [seconds]            plays noise from this process with the sound muted and checks what the tap returns
titron-bench capture <source>... [muted] [seconds]
                                         source: system, mic, app:<bundle id>, but:<bundle id>, pid:<pid>; muted: silence the captured apps
titron-bench disrupt                       unplugs a test output and microphone and kills the capture device; the sound must return
titron-bench rest                          lets the capture rest in silence, plays noise and measures how much of its start is lost; nothing else may play
titron-bench play [seconds]                plays quiet noise for a capture running in another process
"""
let arguments = CommandLine.arguments.dropFirst()
let seconds = arguments.last.flatMap(Double.init)
setvbuf(stdout, nil, _IOLBF, 0)

do {
    switch arguments.first {
    case "apps":
        for process in try AudioHardwareSystem.shared.processes {
            guard let bundleID = try? process.bundleID, !bundleID.isEmpty else { continue }
            print((try? process.isRunningOutput) == true ? "playing" : "       ", (try? process.isRunningInput) == true ? "listening" : "         ", (try? process.pid) ?? 0, bundleID)
        }
    case "loopback": try await loopback(seconds: seconds ?? 20)
    case "capture":
        let targets = try arguments.dropFirst().filter { Double($0) == nil && $0 != "muted" }.map(target)
        guard !targets.isEmpty else { throw UsageError() }
        try await withThrowingTaskGroup(of: Void.self) { group in
            for (name, target) in targets { group.addTask { try await capture(name, target, muted: arguments.contains("muted"), seconds: seconds ?? 20) } }
            try await group.waitForAll()
        }
    case "disrupt": try await disrupt()
    case "rest": try await rest()
    case "play": try await play(seconds: seconds ?? 10)
    default: throw UsageError()
    }
} catch is UsageError {
    print(usage)
    exit(2)
} catch {
    print("failed:", error)
    exit(1)
}

struct UsageError: Error {}

func target(_ name: String) throws -> (String, CaptureTarget) {
    if name == "system" { return (name, .system) }
    if name == "mic" { return (name, .microphone) }
    if name.hasPrefix("app:") { return (name, .application(bundleID: String(name.dropFirst(4)))) }
    if name.hasPrefix("but:") { return (name, .allBut(bundleIDs: [String(name.dropFirst(4))])) }
    if name.hasPrefix("pid:"), let pid = pid_t(name.dropFirst(4)) { return (name, .process(pid)) }
    throw UsageError()
}
