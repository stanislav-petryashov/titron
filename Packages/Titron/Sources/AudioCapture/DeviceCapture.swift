import AppKit
import AudioToolbox
import CoreAudio
import Foundation
import Synchronization

public enum CaptureTarget: Sendable, Equatable {
    case system
    /// An app and its helper processes.
    case application(bundleID: String)
    /// The whole Mac without these apps and their helpers.
    case allBut(bundleIDs: Set<String>)
    case process(pid_t)
    /// The one another program uses, or else the default one.
    case microphone
}

public enum CaptureError: Error {
    case noDevice
    case noSuchProcess
    case microphoneDenied
    case unsupportedFormat
    case coreAudio(OSStatus)
}

/// One running Core Audio input: the default microphone, or a tap wrapped into a private aggregate device.
/// It never adapts to changes; `needsRestart` tells the owner to build a new one.
final class DeviceCapture {
    let buffer: CaptureBuffer
    let sampleRate: Double
    private let restart = Flag()
    private let device: AudioHardwareDevice
    private var aggregate: AudioHardwareAggregateDevice?
    private var tap: AudioHardwareTap?
    private var ioProc: AudioDeviceIOProcID?
    private var listeners: [PropertyListener] = []

    var needsRestart: Bool { restart.isSet }

    init(_ target: CaptureTarget, muted: Bool) throws {
        let system = AudioHardwareSystem.shared, named = try Self.bundleIDs(of: target)
        if target == .microphone {
            guard let input = try microphoneInUse().map(AudioHardwareDevice.init(id:)) ?? system.defaultInputDevice else { throw CaptureError.noDevice }
            (device, aggregate, tap) = (input, nil, nil)
        } else {
            guard let tap = try system.makeProcessTap(description: Self.description(for: target, named, muted: muted)) else { throw CaptureError.noDevice }
            do {
                let made = try system.makeAggregateDevice(description: [
                    kAudioAggregateDeviceNameKey: "Titron capture",
                    kAudioAggregateDeviceUIDKey: UUID().uuidString,
                    kAudioAggregateDeviceIsPrivateKey: true,
                    kAudioAggregateDeviceTapAutoStartKey: false,
                    kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: try tap.uid]],
                ])
                guard let made else { throw CaptureError.noDevice }
                (device, aggregate, self.tap) = (made, made, tap)
            } catch {
                try? system.destroyProcessTap(tap)
                throw error
            }
        }
        // All stored properties must exist before `stop()` can clean up after a failure below.
        let rate = (try? tap?.format.mSampleRate ?? device.nominalSampleRate) ?? 0
        sampleRate = rate
        buffer = CaptureBuffer(frames: Int(max(rate, 1) * 30))
        do { try run(target, named) } catch { stop(); throw error }
    }

    deinit { stop() }

    private func run(_ target: CaptureTarget, _ named: Set<String>?) throws {
        guard sampleRate > 0 else { throw CaptureError.unsupportedFormat }
        try requireFloat32()
        let system = AudioObjectID(kAudioObjectSystemObject), restart = restart
        if let tap {  // The tap does not depend on the output device, so headphones may come and go.
            listeners = [try PropertyListener(tap.id, kAudioTapPropertyFormat) { restart.set() }]
        } else {
            listeners = [
                try PropertyListener(system, kAudioHardwarePropertyDefaultInputDevice) { restart.set() },
                try PropertyListener(device.id, kAudioDevicePropertyNominalSampleRate) { restart.set() },
            ]
        }
        if let named {  // Browsers start their audio helper with the first sound.
            let look: @Sendable () -> Void = {
                // Unknown counts as changed: an unticked app must not stay heard.
                if (try? Self.bundleIDs(of: target))?.isSubset(of: named) != true { restart.set() }
            }
            listeners.append(try PropertyListener(system, kAudioHardwarePropertyProcessObjectList, look))
            look()  // A helper may have started after the tap was made.
        }
        try check(AudioDeviceCreateIOProcIDWithBlock(&ioProc, device.id, nil, Self.callback(buffer)))
        try device.start(IOProcID: ioProc)
    }

    /// Built outside any actor: the block runs on the real-time thread.
    private static func callback(_ buffer: CaptureBuffer) -> AudioDeviceIOBlock {
        { _, input, time, _, _ in buffer.write(input, at: time.pointee) }
    }

    private func requireFloat32() throws {
        let address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreamFormat, mScope: kAudioObjectPropertyScopeInput, mElement: kAudioObjectPropertyElementMain)
        let format = try device.propertyData(address: address).withUnsafeBytes { $0.loadUnaligned(as: AudioStreamBasicDescription.self) }
        guard format.mFormatID == kAudioFormatLinearPCM, format.mFormatFlags & kAudioFormatFlagIsFloat != 0, format.mBitsPerChannel == 32
        else { throw CaptureError.unsupportedFormat }
    }

    func stop() {
        listeners = []
        if let ioProc {
            try? device.stop(IOProcID: ioProc)
            AudioDeviceDestroyIOProcID(device.id, ioProc)
        }
        ioProc = nil
        if let aggregate { try? AudioHardwareSystem.shared.destroyAggregateDevice(aggregate) }
        if let tap { try? AudioHardwareSystem.shared.destroyProcessTap(tap) }
        (aggregate, tap) = (nil, nil)
    }

    private static func description(for target: CaptureTarget, _ named: Set<String>?, muted: Bool) throws -> CATapDescription {
        let system = AudioHardwareSystem.shared, tap: CATapDescription
        switch target {
        case .process(let pid):
            guard let process = try system.process(for: pid) else { throw CaptureError.noSuchProcess }
            tap = CATapDescription(monoMixdownOfProcesses: [process.id])
        case .application:
            tap = CATapDescription(monoMixdownOfProcesses: [])
        case .system, .allBut, .microphone:
            tap = CATapDescription(monoGlobalTapButExcludeProcesses: [])
        }
        if let named {
            tap.bundleIDs = named.sorted()
            tap.isProcessRestoreEnabled = true
        }
        tap.name = "Titron"
        tap.isPrivate = true
        if muted { tap.muteBehavior = .mutedWhenTapped }
        return tap
    }
}

/// The microphone another program is listening to, for example a call. nil: nobody listens.
public func microphoneInUse() -> AudioObjectID? {
    let system = AudioHardwareSystem.shared, used = otherProcesses().flatMap(microphones)
    if let standard = try? system.defaultInputDevice?.id, used.contains(standard) { return standard }
    return used.min()
}

/// The processes that play now and those that listen to a microphone, without Titron.
public func soundPrograms() -> (playing: Set<Int32>, listening: Set<Int32>) {
    let processes = otherProcesses()
    func ids(_ isWanted: (AudioHardwareProcess) -> Bool) -> Set<Int32> { Set(processes.filter(isWanted).compactMap { try? $0.pid }) }
    return (ids { (try? $0.isRunningOutput) == true }, ids { !microphones($0).isEmpty })
}

private func otherProcesses() -> [AudioHardwareProcess] {
    ((try? AudioHardwareSystem.shared.processes) ?? []).filter { (try? $0.bundleID) != Bundle.main.bundleIdentifier }
}

/// The microphones a process listens to now.
private func microphones(_ process: AudioHardwareProcess) -> [AudioObjectID] {
    guard (try? process.isRunningInput) == true else { return [] }
    let address = AudioObjectPropertyAddress(mSelector: kAudioProcessPropertyDevices, mScope: kAudioObjectPropertyScopeInput, mElement: kAudioObjectPropertyElementMain)
    guard let devices = try? process.propertyData(address: address).withUnsafeBytes({ Array($0.bindMemory(to: AudioObjectID.self)) }) else { return [] }
    let standard = try? AudioHardwareSystem.shared.defaultInputDevice?.id
    // A program that captures the sound of the Mac, as Titron does, also has an input, but not a real one.
    return devices.filter { $0 == standard || ![kAudioDeviceTransportTypeAggregate, kAudioDeviceTransportTypeVirtual, nil].contains(try? AudioHardwareDevice(id: $0).transportType) }
}

/// Whether any app plays through any output, also when it plays silence. Costs 0.04 ms, asking every process 3 ms.
public func isAnythingPlaying() -> Bool {
    let streams = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams, mScope: kAudioObjectPropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    // Unknown counts as playing: a needless capture is better than lost speech.
    guard let devices = try? AudioHardwareSystem.shared.devices else { return true }
    return devices.contains { ((try? $0.propertyDataSize(address: streams)) ?? 0) > 0 && (try? $0.isRunningInAProcess) == true }
}

/// The running copy first: macOS may know another one, or none.
public func applicationURL(_ bundleID: String) -> URL? {
    NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first?.bundleURL ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
}

private extension DeviceCapture {
    /// What the tap includes, or for `allBut` leaves out. nil: the target does not name apps.
    static func bundleIDs(of target: CaptureTarget) throws -> Set<String>? {
        switch target {
        case .application(let bundleID): try bundleIDs(of: bundleID)
        case .allBut(let apps): try apps.reduce(into: []) { $0.formUnion(try bundleIDs(of: $1)) }
        case .system, .process, .microphone: nil
        }
    }

    /// The app and its running helpers.
    static func bundleIDs(of app: String) throws -> Set<String> {
        let folder = applicationURL(app).map { $0.path + "/" }
        // A helper is found by its place inside the app: its bundle ID may be unrelated, as in the Dia browser.
        let helpers = try AudioHardwareSystem.shared.processes.filter { process in
            guard let folder, let pid = try? process.pid else { return false }
            var path = [UInt8](repeating: 0, count: 4 * Int(MAXPATHLEN))
            let length = Int(proc_pidpath(pid, &path, UInt32(path.count)))
            return String(decoding: path.prefix(length), as: UTF8.self).hasPrefix(folder)
        }.compactMap { try? $0.bundleID }
        // Some apps play through a system process. That of Safari is shared by all WebKit apps, so they go with it.
        let system = ["com.apple.Safari": "com.apple.WebKit.GPU", "com.apple.FaceTime": "com.apple.avconferenced"]
        return Set(helpers + [app] + [system[app]].compactMap(\.self))
    }
}

private func check(_ status: OSStatus) throws {
    if status != noErr { throw CaptureError.coreAudio(status) }
}

final class Flag: Sendable {
    private let value = Atomic(false)
    var isSet: Bool { value.load(ordering: .acquiring) }
    func set() { value.store(true, ordering: .releasing) }
}

/// Calls back when a Core Audio property changes; stops listening on deinit.
/// Not with a block: Swift wraps it anew for each call, so Core Audio does not find it to remove and calls it for ever.
final class PropertyListener {
    private let object: AudioObjectID
    private var address: AudioObjectPropertyAddress
    private let context: Unmanaged<Box>

    private final class Box {
        let changed: @Sendable () -> Void
        init(_ changed: @escaping @Sendable () -> Void) { self.changed = changed }
    }

    private static let call: AudioObjectPropertyListenerProc = { _, _, _, context in
        let changed = Unmanaged<Box>.fromOpaque(context!).takeUnretainedValue().changed
        DispatchQueue.global().async(execute: changed)
        return noErr
    }

    init(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ changed: @escaping @Sendable () -> Void) throws {
        self.object = object
        address = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        context = .passRetained(Box(changed))
        try check(AudioObjectAddPropertyListener(object, &address, Self.call, context.toOpaque()))
    }

    deinit {
        AudioObjectRemovePropertyListener(object, &address, Self.call, context.toOpaque())
        // A call may be on its way now.
        let address = UInt(bitPattern: context.toOpaque())
        DispatchQueue.global().asyncAfter(deadline: .now() + 10) { Unmanaged<Box>.fromOpaque(UnsafeRawPointer(bitPattern: address)!).release() }
    }
}
