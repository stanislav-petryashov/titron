/// Fixed memory however long the session runs: 1 ms bins up to 10 s, the last bin holds everything longer.
public struct LatencyHistogram: Sendable {
    private var bins = [Int](repeating: 0, count: 10_001)
    public private(set) var count = 0

    public init() {}

    public mutating func add(_ seconds: Double) {
        bins[Int(min(max(0, seconds) * 1000, 10_000).rounded())] += 1
        count += 1
    }

    /// Milliseconds, nil while empty.
    public func percentile(_ share: Double) -> Int? {
        guard count > 0 else { return nil }
        let rank = max(1, Int((share * Double(count)).rounded(.up)))
        var seen = 0
        return bins.firstIndex { seen += $0; return seen >= rank }
    }
}
