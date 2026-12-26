import Foundation
import NaturalLanguage

/// A phrase with the voice of each word.
struct Said {
    let words: [Word]
    var voices: [Int?]
    /// Names somebody is called by, not only mentioned, and their place among the words.
    let calls: [(name: String, word: Int)]
    /// Said by the user into the microphone.
    let isMine: Bool
}

/// Names the tagger of macOS misses, and words it takes for names.
/// shortcut: only common Russian names, add others when they turn out to be missed in real calls.
private let alsoNames: Set = ["anastasia", "arseny", "boris", "egor", "elena", "evgeny", "gleb", "ilya", "irina", "kirill", "konstantin", "ksenia", "lev", "marina", "nastya", "nikita", "polina", "roman", "ruslan", "semyon", "stanislav", "stas", "timur", "vadim", "valentin", "valeria", "vlad", "vladimir", "vladislav", "vyacheslav", "yegor", "yuri", "zhenya"]
private let notNames: Set = ["sorry", "siri", "claude", "alexa"]

/// "Anna, is it ready?", "What do you think, Anna?", "So, Anna, we...". Not "Anna is here" or "as Anna said".
func calls(in text: String) -> [(name: String, word: Int)] {
    guard text.contains(where: \.isUppercase) else { return [] }
    let tagger = NLTagger(tagSchemes: [.nameType])
    tagger.string = text
    tagger.setLanguage(.english, range: text.startIndex..<text.endIndex)
    var found: [(name: String, word: Int)] = []
    tagger.enumerateTags(in: text.startIndex..<text.endIndex, unit: .word, scheme: .nameType, options: [.omitWhitespace, .omitPunctuation, .joinNames]) { tag, range in
        let word = text[range].lowercased()
        guard text[range].first!.isUppercase, tag == .personalName && !word.contains(" ") && !notNames.contains(word) || alsoNames.contains(word) else { return true }
        let before = text[..<range.lowerBound].last { $0 != " " } ?? ".", after = text[range.upperBound...].first ?? "."
        if ".?!".contains(before) && ",?".contains(after) || before == "," && ",.?!".contains(after) {
            found.append((String(text[range]), text[..<range.lowerBound].filter { $0 == " " }.count))
        }
        return true
    }
    return found
}

/// Whoever starts to speak after somebody was called by name most likely has this name. On six podcasts one such answer named 10 people of 18 and was wrong about one, two answers named 6 and were right.
/// `ignored`: names in lower case that nobody in the sound of the Mac has, such as the name of the user, whose answer is not heard.
func guessNames(in said: [Said], ignoring ignored: Set<String>) -> [Int: (name: String, answers: Int)] {
    var answers: [Int: [String: Int]] = [:], called: [Int: Set<String>] = [:]
    for (index, phrase) in said.enumerated() {
        for call in phrase.calls where !ignored.contains(call.name.lowercased()) {
            guard phrase.voices.indices.contains(call.word), let speaker = phrase.voices[call.word] else { continue }
            called[speaker, default: []].insert(call.name)
            let named = phrase.words[call.word].end
            var end = named
            search: for (offset, later) in said[index...].enumerated() {
                if later.isMine { break }
                for (word, voice) in zip(later.words, later.voices).dropFirst(offset == 0 ? call.word + 1 : 0) {
                    guard let voice else { continue }
                    if voice == speaker { end = word.end; continue }
                    // After a longer silence it may have been the user who answered.
                    if word.start - named <= 30, word.start - end <= 2 { answers[voice, default: [:]][call.name, default: 0] += 1 }
                    break search
                }
            }
        }
    }
    // Nobody calls themselves by name.
    for (voice, names) in called { for name in names { answers[voice]?[name] = nil } }
    var guesses: [Int: (name: String, answers: Int)] = [:]
    for (voice, names) in answers {
        guard let (name, count) = names.max(by: { $0.value < $1.value }), names.values.filter({ $0 == count }).count == 1 else { continue }
        if !answers.contains(where: { $0.key != voice && $0.value[name] ?? 0 >= count }) { guesses[voice] = (name, count) }
    }
    return guesses
}
