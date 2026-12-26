import TitronCore
import SwiftUI

/// The words that stay in English, as one text: the whole list can be copied out and pasted back.
struct TermsView: View {
    @Binding var terms: TermList
    @State private var text: String
    @State private var refused: [String] = []
    @Environment(\.dismiss) private var dismiss

    init(terms: Binding<TermList>) {
        _terms = terms
        _text = State(initialValue: Self.lines(terms.wrappedValue))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextEditor(text: $text)
                .font(.body)
                .autocorrectionDisabled()
                .accessibilityLabel("Words Kept in English")
                .border(.separator)
                .onChange(of: text) { refused = [] }
            Group {
                if refused.isEmpty {
                    Text("These words stay in English in the translation. The list does not help Titron hear them.")
                    Text("One term per line, or separated by commas.").foregroundStyle(.secondary)
                } else {
                    Text("Can’t be terms: \(refused.joined(separator: ", "))").lineLimit(3).foregroundStyle(.red)
                    Text("A term has 3 to 40 characters and up to 5 words: letters, digits and . + # / & - _").foregroundStyle(.secondary)
                }
            }
            .font(.callout)
            .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Restore Built-In Terms", action: restore)
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save", action: save).keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440, height: 520)
    }

    private static func lines(_ list: TermList) -> String { list.all.sorted(using: .localizedStandard).joined(separator: "\n") }

    private func restore() {
        var list = TermList()
        let wrong = list.add(text)
        text = (wrong + [Self.lines(list)]).joined(separator: "\n")
    }

    /// Nothing is saved until every line is a term: a dropped line would go unnoticed.
    private func save() {
        var list = TermList()
        refused = list.replace(with: text)
        guard refused.isEmpty else { return AccessibilityNotification.Announcement("Can’t be terms: \(refused.joined(separator: ", "))").post() }
        terms = list
        dismiss()
    }
}
