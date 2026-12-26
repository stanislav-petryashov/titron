/// The words of the microphone without the other person's voice from the speakers. An echo is a word the Mac played at the same moment:
/// an answer that repeats the question comes later, so it stays. One or two common words may match by chance.
/// One or two words between echoes are mostly misheard echoes, unless the Mac played nothing at that moment.
public func withoutEcho(_ mine: [Word], of played: [Word]) -> [Word] {
    func letters(_ word: Word) -> String { word.text.lowercased().filter { $0.isLetter || $0.isNumber } }
    func near(_ word: Word) -> [Word] { played.filter { abs($0.start - word.start) < 0.5 } }
    let runs = mine.split(omittingEmptySubsequences: false) { word in near(word).contains { letters($0) == letters(word) } }
    let echoes = runs.count - 1
    return echoes < 3 && 2 * echoes < mine.count ? mine : runs.flatMap { run in run.count >= 3 ? Array(run) : run.filter { near($0).isEmpty } }
}
