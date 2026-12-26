@testable import TitronCore
import Testing

/// Seconds in which the program 1 plays and listens. An end has a minus, a start is the second before.
private func borders(playing: [Range<Int>], listening: [Range<Int>], other: Range<Int> = 0..<0, until end: Int = 200) -> [Double] {
    var watch = CallWatch()
    return (0..<end).flatMap { second in
        let on = { (ranges: [Range<Int>]) in ranges.contains { $0.contains(second) } }
        return watch.borders(playing: Set((on(playing) ? [1] : []) + (other.contains(second) ? [2] : [])), listening: on(listening) ? [1] : [], at: Double(second)).map { $0.isEnd ? -$0.time : $0.time }
    }
}

@Test func aCallHasItsBorders() {
    #expect(borders(playing: [20..<100], listening: [20..<100], other: 0..<150) == [19, -99], "a video plays before and after")
    #expect(borders(playing: [20..<60, 70..<100], listening: [22..<60, 70..<100]) == [19, -59, 69, -99], "two calls in a row")
    #expect(borders(playing: [0..<200], listening: []) == [], "a video")
}

@Test func aCallIsNotTornInTwo() {
    #expect(borders(playing: [20..<100], listening: [20..<40, 60..<80]) == [19, -99], "muted for a while")
    #expect(borders(playing: [20..<50, 54..<100], listening: [20..<50, 54..<100]) == [19, -99], "headphones were connected")
    #expect(borders(playing: [20..<30, 60..<100], listening: [20..<100]) == [19, -99], "nobody else was there")
    #expect(borders(playing: [20..<100], listening: [50..<100]) == [-99], "joined muted")
    #expect(borders(playing: [20..<22, 40..<42], listening: [20..<30, 40..<50]) == [], "beeps of a dictation program")
}

@Test func aCallThatGoesOnAlreadyHasNoStart() {
    #expect(borders(playing: [0..<100], listening: [0..<100]) == [-99], "at the first question")
    #expect(borders(playing: [1..<100], listening: [1..<100]) == [-99], "at the second: the sound was interrupted at the tick")
    #expect(borders(playing: [2..<100], listening: [2..<100]) == [1, -99])
}
