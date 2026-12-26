import Foundation

/// Reports turns with times since 1970 until the sound ends. `load` gives nil while voices are not wanted.
///
/// A voice keeps its number until 10 minutes of silence, a failure or a pause in the wish; then the model starts afresh, as it knows only eight people.
public func followVoices(in sound: AsyncStream<AudioChunk>, while isWanted: @Sendable () async -> Bool, load: @Sendable () async throws -> any VoiceSession, report: @Sendable ([Turn]) async -> Void) async {
    var session: (any VoiceSession)?, first = 0, hasFailed = false
    /// Where in the sound given to the model each unbroken piece starts, and when it was heard.
    var pieces: [(position: Double, time: Double)] = [], position = 0.0
    var told: [Turn] = [], next: Int64 = 0, silence = 0.0, lastSound = 0.0

    func tell(_ turns: [Turn]) async {
        let new = turns.filter { !told.contains($0) }
        told += new
        func time(_ at: Double) -> Double { let piece = pieces.last { $0.position <= at } ?? pieces[0]; return piece.time + at - piece.position }
        if !new.isEmpty { await report(new.map { Turn(voice: first + $0.voice, start: time($0.start), end: time($0.end)) }) }
    }
    func finish() async {
        if let turns = try? await session?.finish() { await tell(turns) }
        (session, told, pieces, position) = (nil, [], [], 0)
    }

    for await chunk in sound {
        guard await isWanted() else { await finish(); hasFailed = false; continue }
        let length = Double(chunk.samples.count) / AudioChunk.sampleRate
        let start = Date.now.timeIntervalSince1970 - (SuspendingClock.now - chunk.capturedAt) / .seconds(1) - length
        silence = chunk.isSilent ? silence + length : 0
        if silence == 0 {
            if start - lastSound > 600 { await finish(); hasFailed = false }
            lastSound = start
        }
        // Two seconds are enough for the model to hear that a turn has ended.
        guard !hasFailed, silence < 2, session != nil || silence == 0 else { continue }
        do {
            if session == nil { (session, first) = (try await load(), Int(start) * 8) }  // No two sessions share a number.
            if pieces.isEmpty || chunk.startSample != next { pieces.append((position, start)) }
            next = chunk.startSample + Int64(chunk.samples.count)
            position += length
            if let turns = try await session?.append(chunk.samples) { await tell(turns) }
        } catch {
            await finish()
            hasFailed = true
        }
    }
    await finish()
}

/// The voice of each word. All nil until at least half of the words belong to someone.
///
/// The time of a word is up to 0.4 s wrong, so at a change of voice the first words fall into the turn before. A turn that reaches less than 0.5 s into the phrase does not count, nor does a single word of another voice: these words go to their neighbours.
func voices(of words: [Word], in turns: [Turn]) -> [Int?] {
    let nobody = [Int?](repeating: nil, count: words.count)
    guard let start = words.first?.start, let end = words.last?.end else { return nobody }
    let near = turns.filter { $0.end > start - 1 && $0.start < end + 1 }
    var said = words.map { word in
        near.map { (turn: $0, shared: min(word.end + 0.1, $0.end) - max(word.start - 0.1, $0.start)) }.filter { $0.shared > 0 }.max { $0.shared < $1.shared }?.turn
    }
    guard said.count(where: { $0 != nil }) * 2 >= words.count else { return nobody }
    func belongs(_ turn: Turn) -> Bool { turn.start >= start - 0.1 && turn.end <= end + 0.1 || min(turn.end, end) - max(turn.start, start) >= 0.5 }
    let sure = Set(said.compactMap(\.self).filter(belongs).map(\.voice))
    if !sure.isEmpty { said = said.map { $0.flatMap { sure.contains($0.voice) ? $0 : nil } } }
    let counts = said.compactMap { $0?.voice }.reduce(into: [:]) { $0[$1, default: 0] += 1 }, least = min(2, counts.values.max() ?? 0)
    var voices = said.map { $0.flatMap { counts[$0.voice]! >= least ? $0.voice : nil } }
    for index in voices.indices.dropFirst() where voices[index] == nil { voices[index] = voices[index - 1] }
    for index in voices.indices.dropLast().reversed() where voices[index] == nil { voices[index] = voices[index + 1] }
    return withoutSingles(voices)
}

/// A single word of another voice goes to its neighbour, if anyone here says more than one word in a row.
func withoutSingles(_ voices: [Int?]) -> [Int?] {
    var voices = voices
    let runs = stretches(of: voices)
    guard runs.contains(where: { $0.count > 1 }) else { return voices }
    for run in runs.dropFirst() where run.count == 1 { voices[run.lowerBound] = voices[run.lowerBound - 1] }
    if voices[0] != voices[1] { voices[0] = voices[1] }
    return voices
}

/// Where each run of equal labels lies.
func stretches<Label: Equatable>(of labels: [Label]) -> [Range<Int>] {
    let starts = labels.indices.filter { $0 == 0 || labels[$0] != labels[$0 - 1] }
    return zip(starts, starts.dropFirst() + [labels.count]).map { $0..<$1 }
}

extension Array where Element: Hashable {
    /// Without repetitions, in the order of appearance.
    var distinct: [Element] { var seen = Set<Element>(); return filter { seen.insert($0).inserted } }
}
