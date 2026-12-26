import TitronCore
import SwiftUI

/// What is chosen once. What is needed during a call is in the menu.
struct SettingsView: View {
    @Bindable var session: Session
    @State private var asksToDelete = false
    @State private var editsTerms = false
    @State private var unwanted = Model.translatorE2B

    var body: some View {
        Form {
            if session.models.usable == nil {
                Section {
                    Label {
                        Text("Titron shows Russian subtitles for English speech in calls and videos")
                        Text("Download the models, and the translation starts by itself. Then look for this icon in the menu bar: Titron has no icon in the Dock.")
                    } icon: { Image(nsImage: TrayIcon.on.image) }
                }
            }
            Section {
                row(.translatorE4B)
                row(.translatorE2B)
                row(.gigaAM)
                row(.voices)
                if session.models.state == .idle {
                    LabeledContent {
                        Button("Download", action: session.models.start).buttonStyle(.borderedProminent)
                    } label: {
                        Text("All Models")
                        Text("Left to download: \(gigabytes(session.models.total - session.models.bytes)) GB")
                    }
                }
            } header: {
                Text("Translation")
            } footer: {
                Text("Audio is processed on this Mac and is never sent anywhere. The models are downloaded once, after that no internet is needed.")
            }
            Section("Terms") {
                LabeledContent {
                    Button("Edit") { editsTerms = true }.accessibilityLabel("Edit the words kept in English")
                } label: {
                    Text("Words Kept in English")
                    Text("In the list: \(session.terms.all.count)")
                }
            }
            Section("Transcripts") {
                Toggle("Save to File", isOn: $session.savesText)
                Toggle(isOn: $session.savesMyWords) {
                    Text("Include My Words")
                    Text("Uses the microphone, even when you’re muted in the call")
                }.disabled(!session.savesText)
                if session.lacksMicrophone {
                    LabeledContent {
                        Button("Allow Microphone") { session.openPrivacySettings("Microphone") }
                    } label: { Text("No microphone access").foregroundStyle(.red) }
                }
                if session.hasTexts {
                    LabeledContent {
                        Button("Show in Finder", action: session.openTexts)
                    } label: {
                        Text("Folder")
                        Text((session.texts.path as NSString).abbreviatingWithTildeInPath)
                    }
                }
            }
            Section("Updates") {
                Toggle("Check Automatically", isOn: Binding { session.updates.checksByItself } set: { session.updates.checkByItself($0) })
                LabeledContent("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")") {
                    Button("Check Now", action: session.updates.check)
                }
            }
        }
        .formStyle(.grouped)
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: 540)
        .modifier(AsHighAsNeeded())
        .windowMinimizeBehavior(.disabled)
        .onAppear { NSApp.activate() }
        .sheet(isPresented: $editsTerms) { TermsView(terms: $session.terms) }
        .alert("Delete the “\(unwanted.name)” model?", isPresented: $asksToDelete) {
            Button("Delete", role: .destructive) { session.delete(unwanted) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This frees \(gigabytes(session.models.size(unwanted))) GB. You can download the model again.")
        }
    }

    /// The bar, the button and the error belong to the model that is being downloaded, not to the chosen translator.
    private func row(_ model: Model) -> some View {
        let models = session.models, isCurrent = model == models.current
        return HStack {
            let isRecommended = model == .recommended
            let lines = Lines(title: model.name, detail: isRecommended ? String(localized: "\(model.detail), recommended for this Mac") : model.detail, state: state(model), isFailed: isCurrent && isFailed,
                              progress: isCurrent && models.state == .running ? Double(models.size(model)) / Double(model.size) : nil)
            if model.isTranslator {
                let isChosen = model == models.translator
                Button { session.use(model) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: isChosen ? "largecircle.fill.circle" : "circle").foregroundStyle(isChosen ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary)).frame(width: 16)
                        lines
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
                .disabled(session.state == .loading || models.state == .verifying)
            } else {
                lines.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 24)
            }
            if isCurrent {
                switch models.state {
                case .running: Button("Pause", action: models.pause)
                case .failed: Button("Try Again", action: models.start)
                case .idle, .verifying, .ready: EmptyView()
                }
            } else if session.canDelete(model) {
                Button("Delete…") { (unwanted, asksToDelete) = (model, true) }.accessibilityLabel("Delete the “\(model.name)” model")
            }
        }
    }

    private var isFailed: Bool { if case .failed = session.models.state { true } else { false } }

    private func state(_ model: Model) -> String {
        let models = session.models, have = gigabytes(models.size(model)), all = gigabytes(model.size)
        if model == models.current {
            switch models.state {
            case .running:
                let text = String(localized: "Downloading, \(have) of \(all) GB")
                return models.minutesLeft.map { text + ". " + String(localized: "All models in about \($0) min") } ?? text
            case .verifying: return String(localized: "Checking files")
            case .failed(let reason): return reason
            case .idle, .ready: break
            }
        }
        if models.size(model) == 0 { return String(localized: "Not downloaded, \(all) GB") }
        if models.size(model) < model.size { return String(localized: "Downloaded \(have) of \(all) GB") }
        if model == models.usable { return String(localized: "In use, \(all) GB on disk") }
        return model.isTranslator && model != models.translator ? String(localized: "Not in use, \(all) GB on disk") : String(localized: "\(all) GB on disk")
    }
}

/// The whole height of the content, but not more than the screen has: then the content scrolls.
private struct AsHighAsNeeded: ViewModifier, Layout {
    private let highest = (NSScreen.main?.visibleFrame.height ?? 800) - 40  // The title bar.

    func body(content: Content) -> some View { self { content } }
    nonisolated func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews[0].sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: size.width, height: min(size.height, highest))
    }
    nonisolated func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) { subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size)) }
}

private struct Lines: View {
    let title: String, detail: String, state: String
    var isFailed = false, progress: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(detail).font(.callout).foregroundStyle(.secondary)
            Text(state).font(.callout).foregroundStyle(isFailed ? AnyShapeStyle(.red) : AnyShapeStyle(.primary)).monospacedDigit()
            if let progress { ProgressView(value: progress).accessibilityLabel("Model download") }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
