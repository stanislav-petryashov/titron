import TitronCore
import SwiftUI

/// What is chosen once. What is needed during a call is in the menu.
struct SettingsView: View {
    @Bindable var session: Session
    @Environment(\.appearsActive) private var isActive
    @State private var asksToDelete = false
    @State private var editsTerms = false
    @State private var unwanted = Model.translatorE2B

    var body: some View {
        Form {
            if isFirstLaunch {
                Section {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Titron translates English speech into subtitles")
                        Text("The sound is never sent anywhere.").font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
            Section {
                Picker("Translation Language", selection: $session.language) {
                    ForEach(Language.allCases, id: \.self) { Text(verbatim: $0.name) }
                }
                .pickerStyle(.menu)
                row(.translatorE4B)
                row(.translatorE2B)
                if session.models.showsCommonRow { commonRow }
                if !isFirstLaunch { terms }
            } header: {
                Text("Translation")
            } footer: {
                if isFirstLaunch {
                    Text("After the download macOS asks for permission to record audio. Allow it, and the translation starts. The Titron icon \(Text(Image(nsImage: TrayIcon.on.image)).baselineOffset(-4)) will be in the menu bar, not in the Dock.")
                } else {
                    Text("Audio is processed on this Mac and is never sent anywhere.")
                }
            }
            if !isFirstLaunch { transcripts }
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

    /// Nothing to translate with: only what leads to the first subtitles.
    private var isFirstLaunch: Bool { session.models.usable == nil }

    /// Only a translator that can be switched to at once has a radio button. At the first launch both have one: the choice is what to download.
    private func row(_ model: Model) -> some View {
        let models = session.models, state = isFirstLaunch ? .ready : models.row(model)
        let isChosen = model == (models.usable ?? models.translator), canChoose = state == .active || state == .ready
        let lines = Lines(title: model.name, product: model.product, detail: model == .recommended ? String(localized: "\(model.detail), recommended for this Mac") : model.detail, state: text(model, state),
                          isFailed: isFailed(state), progress: state == .running ? Double(models.size(model)) / Double(model.size) : nil)
        return HStack {
            if canChoose {
                Button { session.use(model) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: isChosen ? "largecircle.fill.circle" : "circle").foregroundStyle(isChosen && isActive ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary)).frame(width: 16)  // Grey in an inactive window, as the switches of macOS.
                        lines
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
                .disabled(models.state == .verifying)
            } else {
                lines.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 24)
            }
            if !isFirstLaunch { buttons(model, state) }
        }
        .accessibilityElement(children: .contain).accessibilityLabel(model.name)
    }

    @ViewBuilder private func buttons(_ model: Model, _ state: ModelDownload.Row) -> some View {
        if state != .running, state != .verifying, session.canDelete(model) {
            Button("Delete…") { (unwanted, asksToDelete) = (model, true) }.accessibilityLabel("Delete the “\(model.name)” model")
        } else if isFailed(state) {
            Button("Cancel", action: session.cancelDownload)
        }
        switch state {
        case .absent: Button("Download \(gigabytes(model.size)) GB") { session.download(model) }
        case .partial: Button("Continue") { session.download(model) }
        case .running: Button("Pause", action: session.cancelDownload)
        case .failed: Button("Try Again") { session.download(model) }
        case .active, .ready, .verifying: EmptyView()
        }
    }

    /// At the first launch, and later when only the voices are missing.
    private var commonRow: some View {
        let models = session.models, all = gigabytes(models.total), have = gigabytes(models.bytes)
        return LabeledContent {
            switch models.state {
            case .idle: Button("Download", action: models.start).buttonStyle(.borderedProminent)
            case .running: Button("Pause", action: models.pause)
            case .failed: Button("Try Again", action: models.start)
            case .verifying, .ready: EmptyView()
            }
        } label: {
            switch models.state {
            case .idle:
                Text("Download Models")
                if models.bytes == 0 {
                    Text("\(all) GB, once: the translation, GigaAM v4 for speech recognition, Nemotron 3 to tell voices apart")
                } else {
                    Text("\(gigabytes(models.total - models.bytes)) GB left")
                }
            case .running:
                Text("Downloading Models")
                Text(models.minutesLeft.map { String(localized: "\(have) of \(all) GB, about \($0) min left") } ?? String(localized: "\(have) of \(all) GB")).monospacedDigit()
                ProgressView(value: Double(models.bytes), total: Double(models.total)).accessibilityLabel("Model download")
            case .failed(let reason):
                Text("Downloading Models")
                Text(reason).foregroundStyle(.red)
            case .verifying, .ready: Text("Checking files")
            }
        }
    }

    private var terms: some View {
        LabeledContent {
            Button("Edit…") { editsTerms = true }.accessibilityLabel("Edit the words kept in English")
        } label: {
            let all = session.terms.all
            Text("Keep in English")
            if all.contains("Redis"), all.contains("GitHub") { Text("In the list: \(all.count), for example Redis and GitHub") } else { Text("In the list: \(all.count)") }
        }
    }

    private var transcripts: some View {
        Section("Transcripts") {
            Toggle(isOn: $session.savesText) {
                Text("Save to File")
                Text("To the \((session.texts.path as NSString).abbreviatingWithTildeInPath) folder. Each voice gets its own colour in the subtitles.")
            }
            Toggle(isOn: $session.savesMyWords) {
                Text("Include Your Words")
                Text("Uses the microphone, even when you’re muted in the call")
            }.disabled(!session.savesText)
            if session.lacksMicrophone {
                LabeledContent {
                    Button("Allow Microphone") { session.openPrivacySettings("Microphone") }
                } label: { Text("No microphone access").foregroundStyle(.red) }
            }
        }
    }

    private func isFailed(_ state: ModelDownload.Row) -> Bool { if case .failed = state { true } else { false } }

    private func text(_ model: Model, _ state: ModelDownload.Row) -> String {
        let have = gigabytes(session.models.size(model)), all = gigabytes(model.size)
        return switch state {
        case .active, .ready, .absent: ""
        case .partial: String(localized: "Downloaded \(have) of \(all) GB")
        case .running: session.models.minutesLeft.map { String(localized: "Downloading, \(have) of \(all) GB, about \($0) min left. The translation switches by itself.") } ?? String(localized: "Downloading, \(have) of \(all) GB. The translation switches by itself.")
        case .verifying: String(localized: "Checking files")
        case .failed(let reason): reason
        }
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
    let title: String, product: String, detail: String, state: String
    var isFailed = false, progress: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(product).font(.callout)
            Text(detail).font(.callout).foregroundStyle(.secondary)
            if !state.isEmpty { Text(state).font(.callout).foregroundStyle(isFailed ? AnyShapeStyle(.red) : AnyShapeStyle(.primary)).monospacedDigit() }
            if let progress { ProgressView(value: progress).accessibilityLabel("Model download") }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
