/// Finds where calls begin and end, for a transcript of each. A call: a program plays and listens to the microphone at once.
///
/// In doubt nothing is cut: a call torn in two is worse than one that shares its file with a video.
public struct CallWatch: Sendable {
    public struct Border: Sendable, Equatable { public let time: Double, isEnd: Bool }
    private struct Program { let since: Double; var last: Double, both: Double? = nil, isCall = false }
    /// By process, those that play now or have just played.
    private var programs: [Int32: Program] = [:]
    /// The time of the last question: a program that is new now has begun after it.
    private var last: Double?
    /// The time of the first question. A call that goes on by then has no border at its start: its first phrases may be in the file already.
    private var first: Double?

    public init() {}

    /// Call about once a second. `now`: seconds since 1970. Returns the calls that have begun or ended, with the time.
    public mutating func borders(playing: Set<Int32>, listening: Set<Int32>, at now: Double) -> [Border] {
        var borders: [Border] = []
        let first = first ?? now
        defer { (self.first, last) = (first, now) }
        for id in playing.union(programs.keys) {
            var program = programs[id] ?? Program(since: last ?? now, last: now)
            let plays = playing.contains(id), listens = listening.contains(id)
            if plays || program.isCall && listens { program.last = now }  // Alone in a call, or muted in one.
            // Longer than the beep of a dictation program.
            program.both = plays && listens ? program.both ?? now : nil
            if !program.isCall, let both = program.both, now - both >= 5 {
                program.isCall = true
                // Later it is a call that was joined muted: it already has its text in the file.
                if both - program.since <= 10, program.since > first { borders.append(Border(time: program.since, isEnd: false)) }
            }
            // Headphones being connected stop the sound for a moment.
            let isOver = now - program.last > 5
            if isOver, program.isCall { borders.append(Border(time: program.last, isEnd: true)) }
            programs[id] = isOver ? nil : program
        }
        return borders
    }
}
