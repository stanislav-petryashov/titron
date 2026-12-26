import Foundation

/// The built-in terms with the user's changes. Only the changes are stored, so new built-in terms reach everyone.
public struct TermList: Sendable, Equatable {
    public private(set) var added: [String], removed: [String]

    public init(added: [String] = [], removed: [String] = []) { (self.added, self.removed) = (added, removed) }

    /// A term of the user replaces the built-in one with another spelling.
    public var builtIn: [String] {
        let hidden = Set((added + removed).map(Terms.key))
        return Terms.builtIn.filter { !hidden.contains(Terms.key($0)) }
    }
    public var all: [String] { builtIn + added }

    /// Takes one term or many, divided by commas or lines. Returns those that cannot be terms.
    public mutating func add(_ text: String) -> [String] {
        var refused: [String] = []
        for term in Self.entries(text) {
            guard Self.isTerm(term) || Terms.builtIn.contains(term) else { refused.append(term); continue }
            let key = Terms.key(term), isSame = { Terms.key($0) == key }
            removed.removeAll(where: isSame)
            added.removeAll(where: isSame)
            if !Terms.builtIn.contains(term) { added.append(term) }
        }
        return refused
    }

    /// The text is the whole list: a built-in term that is not in it is removed.
    public mutating func replace(with text: String) -> [String] {
        self = TermList(removed: Terms.builtIn)
        return add(text)
    }

    /// Compares sets and does not go through `replace`, so it is quick enough for every key press.
    public static func lacksBuiltIn(_ text: String) -> Bool { !builtInKeys.isSubset(of: entries(text).map(Terms.key)) }
    private static let builtInKeys = Set(Terms.builtIn.map(Terms.key))

    /// A list copied from a chat has bullets, numbers and quotes.
    private static func entries(_ text: String) -> [String] {
        text.split { ",;".contains($0) || $0.isNewline }.map { entry in
            // The search is slow for a list of hundreds of terms, and few of them begin like this.
            let isMarked = entry.first { !$0.isWhitespace }.map { "-*•–".contains($0) || $0.isNumber } ?? false
            return (isMarked ? entry.replacing(/^\s*([-*•–]|\d+[.)])\s+/, with: "") : entry).split(whereSeparator: \.isWhitespace).joined(separator: " ").trimmingCharacters(in: ["`", "*", "\"", "“", "”"])
        }.filter { !$0.isEmpty }
    }

    /// A term goes into the request to the translator, so nothing in it may look like an instruction or markup.
    /// Two letters would match ordinary words: "Go" is also "Go ahead".
    private static func isTerm(_ term: String) -> Bool {
        term.count <= 40 && term.split(separator: " ").count <= 5 && Terms.key(term).count >= 3
            && term.contains(where: \.isLetter) && term.allSatisfy { $0.isLetter || $0.isNumber || " .+#/&-_".contains($0) }
    }
}
