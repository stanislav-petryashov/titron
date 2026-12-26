/// Terms that stay in English in the translation.
///
/// Neighbouring words are joined and compared with the list without spaces, hyphens, dots, slashes and a plural: the recogniser writes
/// "go routines", "stateful set", "node JS". Ordinary terms may have any case, and so may a long name that is not an English word ("memcached").
/// Not found on purpose: short joined words ("I am" is not IAM), verbs with a particle ("roll back"), and everyday words when nothing shows
/// that a name is meant ("big query", "Rust" at the start of a sentence).
public struct Terms: Sendable {
    private let byKey: [String: String]

    public init(_ list: [String]) { byKey = Dictionary(list.map { (Self.key($0), $0) }) { _, last in last } }

    /// At each word the longest term wins. In a Russian text a word in Latin letters is a name also at the start of a sentence.
    public func find(in text: String, isRussian: Bool = false) -> [(range: Range<String.Index>, term: String)] {
        let words = Self.words(text)
        var found: [(range: Range<String.Index>, term: String)] = [], i = 0
        while i < words.count {
            let match = (i..<min(words.count, i + 5)).reversed().lazy.compactMap { last in term(words[i...last], in: text, isRussian).map { (last, $0) } }.first
            if let (last, term) = match { found.append((words[i].lowerBound..<words[last].upperBound, term)) }
            i = (match?.0 ?? i) + 1
        }
        return found
    }

    /// The terms of one request to the translator, each once.
    public func names(in text: String) -> [String] {
        Array(find(in: text).map(\.term).distinct.prefix(8))
    }

    private func term(_ ranges: ArraySlice<Range<String.Index>>, in text: String, _ isRussian: Bool) -> String? {
        // A comma between words splits a term.
        guard zip(ranges, ranges.dropFirst()).allSatisfy({ text[$0.upperBound..<$1.lowerBound].allSatisfy { $0.isWhitespace || "-–/".contains($0) } }) else { return nil }
        let words = ranges.map { text[$0] }, isOne = words.count == 1, joined = Self.key(words.joined())
        if !isOne, joined.count < 5 || Self.particles.contains(words.last!.lowercased()) { return nil }
        for key in Self.singulars(joined) {
            guard let term = byKey[key] else { continue }
            if Self.everyday.contains(term) {
                let isPlainWord = !term.contains(" ") && term.dropFirst().allSatisfy(\.isLowercase)
                return Self.singulars(words.joined(separator: " ")).contains(term) && !(isPlainWord && !isRussian && Self.startsSentence(ranges.first!, in: text)) ? term : nil
            }
            if !isOne || term == term.lowercased() || key.count >= 7 || words[0].hasPrefix(term) { return term }
        }
        return nil
    }

    /// Node.js, C++ and CI/CD are words, the full stop after them is not.
    private static func words(_ text: String) -> [Range<String.Index>] {
        var words: [Range<String.Index>] = [], rest = text[...]
        while let start = rest.firstIndex(where: isWordCharacter) {
            var word = rest[start...].prefix { isWordCharacter($0) || ".+#/&".contains($0) }
            rest = rest[word.endIndex...]
            while word.last == "." { word.removeLast() }
            words.append(word.startIndex..<word.endIndex)
        }
        return words
    }

    private static func isWordCharacter(_ character: Character) -> Bool { character.isLetter || character.isNumber || character == "_" }

    private static func startsSentence(_ word: Range<String.Index>, in text: String) -> Bool {
        let before = text[..<word.lowerBound], end = before.lastIndex(where: isWordCharacter)
        return end.map { before[$0...].contains { ".!?".contains($0) } } ?? true
    }

    static func key(_ text: String) -> String { text.filter { !$0.isWhitespace && !"-–./".contains($0) }.lowercased() }

    private static func singulars(_ word: String) -> [String] {
        [word] + (word.hasSuffix("s") ? [String(word.dropLast())] : []) + (word.hasSuffix("es") ? [String(word.dropLast(2))] : [])
            + (word.hasSuffix("ies") ? [word.dropLast(3) + "y"] : [])
    }

    private static let particles: Set = ["back", "out", "over", "up", "down", "off", "in", "on"]
    private static let everyday: Set = [
        "Airflow", "Angular", "Bash", "Bedrock", "BigQuery", "Bigtable", "Calico", "Cloud Run", "Compose", "Confluence", "Copilot", "Cortex", "Dagger",
        "Dataflow", "Envoy", "Flannel", "Gatekeeper", "Harbor", "Helm", "Honeycomb", "Lambda", "Longhorn", "Nexus", "OpenSearch", "OpenShift", "Packer",
        "Puppet", "Rancher", "React", "Redshift", "Renovate", "Rook", "Rust", "Sentry", "Snowflake", "Spanner", "Spark", "Spinnaker", "Teleport", "Tempo",
        "Vagrant", "Vault",
    ]
}
