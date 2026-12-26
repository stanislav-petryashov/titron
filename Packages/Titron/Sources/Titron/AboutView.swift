import SwiftUI

/// Who made the app, its version and the update, which goes on in this window from the check to the restart.
struct AboutView: View {
    let updates: Updates
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        VStack(spacing: 0) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96).accessibilityHidden(true)
            Text("Titron").font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader).padding(.top, 8)
            Text("Translated subtitles for English speech").padding(.top, 2)
            Text("Version \(updates.version)").foregroundStyle(.secondary).textSelection(.enabled).padding(.top, 8)
            update.frame(height: 60)  // One height, or the links would jump under the pointer.
            VStack(spacing: 7) {
                // The pages of the running version: the newest ones tell of what it does not have yet.
                if let version = updates.found { Link("What’s New in \(version)", destination: page("releases/tag/v\(version)")) } else { Link("What’s New", destination: page("releases/tag/v\(updates.version)")) }
                Link("Source Code", destination: page(""))
                Link("Report a Problem", destination: page("issues"))
                Link("Privacy", destination: page("blob/v\(updates.version)/" + String(localized: "README.md#privacy")))
                file("ThirdPartyLicenses", "Third-Party Licences")
            }
            VStack(spacing: 2) {
                Text(verbatim: "© 2026 Stanislav Petryashov").foregroundStyle(.secondary)
                file("LICENSE", "GNU AGPL 3.0 Licence")
            }
            .font(.callout).padding(.top, 18)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24).padding(.bottom, 22)
        .frame(width: 300)
        .windowMinimizeBehavior(.disabled)
        // `onExitCommand` needs something in focus, and here nothing is.
        .background { Button("") { dismissWindow(id: "about") }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) }
        .onAppear { NSApp.activate() }
    }

    @ViewBuilder private var update: some View {
        switch updates.state {
        case .idle: if let version = updates.found { Button("Update to \(version)", action: updates.install).buttonStyle(.borderedProminent) }
        case .checking: waiting("Checking for updates…")
        case .latest: Label { Text("Titron is up to date") } icon: { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
        case .downloading(let part):
            VStack(spacing: 6) {
                ProgressView(value: part).frame(width: 200).accessibilityLabel("Update download")
                HStack(spacing: 10) {
                    Text("Downloading, \(Int(part * 100))%").foregroundStyle(.secondary).monospacedDigit()
                    Button("Cancel", action: updates.cancel).buttonStyle(.link)
                }.font(.callout)
            }
        case .preparing: waiting("Preparing the update…")
        case .ready: Button("Restart Titron", action: updates.restart).buttonStyle(.borderedProminent)
        case .restarting: waiting("Restarting…")
        case .failed(.place): Text("To update, move Titron to the Applications folder and open it from there").foregroundStyle(.red)
        case .failed(.check): failure("Couldn’t check for updates", retry: updates.look)
        case .failed(.update): failure("Couldn’t update Titron", retry: updates.install)
        }
    }

    private func waiting(_ text: LocalizedStringKey) -> some View {
        HStack(spacing: 7) { ProgressView().controlSize(.small); Text(text) }.accessibilityElement(children: .combine)
    }

    private func failure(_ text: LocalizedStringKey, retry: @escaping () -> Void) -> some View {
        VStack(spacing: 7) { Text(text); Button("Try Again", action: retry) }
    }

    /// Not `Link`: on macOS 27.3 it opened no file.
    private func file(_ name: String, _ title: LocalizedStringKey) -> some View {
        Button(title) { if let url = Bundle.main.url(forResource: name, withExtension: "txt") { NSWorkspace.shared.open(url) } }.buttonStyle(.link)
    }

    private func page(_ path: String) -> URL { URL(string: "https://github.com/stanislav-petryashov/titron/" + path)! }
}
