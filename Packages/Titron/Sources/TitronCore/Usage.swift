import Foundation

/// Memory and CPU energy of this process. The GPU's energy is not included.
public struct Usage: Sendable {
    /// `memory` is what Activity Monitor shows. The translator's weights are read from a mapped file, so they are only in `mapped`.
    public let memory: Double, peak: Double, mapped: Double, joules: Double

    public static var now: Usage {
        var memory = task_vm_info_data_t(), count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size), energy = rusage_info_v6()
        _ = withUnsafeMutablePointer(to: &memory) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) } }
        _ = withUnsafeMutablePointer(to: &energy) { $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(getpid(), RUSAGE_INFO_V6, $0) } }
        return Usage(memory: Double(memory.phys_footprint) / 1e9, peak: Double(memory.ledger_phys_footprint_peak) / 1e9, mapped: Double(memory.external) / 1e9, joules: Double(energy.ri_energy_nj) / 1e9)
    }

    public func summary(since start: Usage, seconds: Double) -> String {
        String(format: "memory %.2f GB, peak %.2f, mapped files %.2f; CPU %.2f W", memory, peak, mapped, (joules - start.joules) / max(1, seconds))
    }
}

public extension Pipeline.Metrics {
    /// Milliseconds.
    var summary: String {
        func line(_ delays: LatencyHistogram) -> String {
            "p50 \(delays.percentile(0.5) ?? 0), p95 \(delays.percentile(0.95) ?? 0), p99 \(delays.percentile(0.99) ?? 0) ms, n = \(delays.count)"
        }
        return """
            word -> English \(line(english))
            word -> translation \(line(translation))
            phrase end -> final translation \(line(final))
            phrases \(phrases), translations \(translations), failures \(failures), translated words changed after they appeared: \(erased) for \(kept) kept
            """
    }
}
