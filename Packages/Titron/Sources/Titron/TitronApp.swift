import AudioCapture
import Carbon.HIToolbox
import TitronCore
import SwiftUI

// Launch arguments: -models <folder>; -texts <folder for saved conversations>; -captured YES lets screen capture see the subtitles;
// for measurements -seconds <n> (print and quit), -rests <seconds without words before the translator leaves the memory>, -pid <process to hear>, -mypid <process instead of the microphone>, -callpid <process whose sound counts as a call> and -muted YES (what Titron hears is not played).
@main struct TitronApp: App {
    @NSApplicationDelegateAdaptor private var delegate: Delegate

    var body: some Scene {
        let session = delegate.session
        MenuBarExtra { MenuContent(session: session) } label: {
            Image(nsImage: session.icon.image).accessibilityLabel(["Titron", session.status, session.statusDetail].filter { !$0.isEmpty }.joined(separator: ", "))
        }
        // Not the `Settings` scene: it does not open reliably in an app without a Dock icon.
        Window("Titron Settings", id: "settings") { SettingsView(session: session) }
            .windowResizability(.contentSize)
            .restorationBehavior(.disabled)
            .defaultLaunchBehavior(session.models.usable != nil ? .suppressed : .presented)  // The first run starts with the download.
        Window("About Titron", id: "about") { AboutView(updates: session.updates) }
            .windowStyle(.hiddenTitleBar)
            .windowResizability(.contentSize)
            .restorationBehavior(.disabled)
            .defaultLaunchBehavior(.suppressed)
    }
}

@MainActor final class Delegate: NSObject, NSApplicationDelegate {
    let session = Session()
    private var captions: CaptionPanel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        captions = CaptionPanel(session: session)
        listenForHotKey()
        if session.models.usable != nil { session.start() }
        session.models.resume()
        let seconds = UserDefaults.standard.double(forKey: "seconds")
        guard seconds > 0 else { return session.updates.start() }
        Task {
            setvbuf(stdout, nil, _IOLBF, 0)
            await session.measure(seconds: seconds)
            await session.close()
            leave()  // `terminate` would wait for the main actor, which is busy here.
        }
    }

    /// Control-Command-M in any app. The old Carbon call is the only one that needs no Accessibility permission.
    /// shortcut: the keys cannot be changed, add a choice when they clash with a program someone uses.
    private func listenForHotKey() {
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)), key: EventHotKeyRef?
        InstallEventHandler(GetApplicationEventTarget(), { _, _, session in
            let session = Unmanaged<Session>.fromOpaque(session!).takeUnretainedValue()
            MainActor.assumeIsolated { session.toggle() }
            return noErr
        }, 1, &pressed, Unmanaged.passUnretained(session).toOpaque(), nil)
        func register(_ options: Int) -> OSStatus { RegisterEventHotKey(UInt32(kVK_ANSI_M), UInt32(controlKey | cmdKey), EventHotKeyID(signature: 0x4D61_6F69, id: 1), GetApplicationEventTarget(), OptionBits(options), &key) }
        // Only this question tells that another program gets the keys alone. Titron itself shares them.
        session.hotKeyIsTaken = register(kEventHotKeyExclusive) == OSStatus(eventHotKeyExistsErr)
        if let key { UnregisterEventHotKey(key) }
        _ = register(kEventHotKeyNoOptions)
    }

    /// macOS hides menu bar icons that do not fit, so opening the app again also starts the translation.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if session.models.usable != nil { session.start() }
        return session.models.usable == nil
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // The phrases are in the file already. Neither a stuck model nor a stuck audio system may keep the Mac from shutting down.
        DispatchQueue.global().asyncAfter(deadline: .now() + 10) { leave() }
        Task { await session.close(); sender.reply(toApplicationShouldTerminate: true) }
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) { leave() }
}

/// Not `exit`: in it llama.cpp aborts if any model still holds GPU memory, for example one that is being replaced.
private func leave() -> Never {
    UserDefaults.standard.synchronize()
    fflush(stdout)
    _exit(0)
}

/// The subtitle window in small, on an 18 pt field: its frame when off, filled while translating, with an exclamation mark when something is wrong.
enum TrayIcon {
    case off, on, alert

    var image: NSImage {
        menuImage {
            func pill(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat) -> NSBezierPath {
                NSBezierPath(roundedRect: NSRect(x: x, y: y, width: width, height: height), xRadius: radius, yRadius: radius)
            }
            let frame = pill(1.75, 3.75, 14.5, 10.5, 2.75), plate = pill(1, 3, 16, 12, 3.5)
            frame.lineWidth = 1.5
            switch self {
            case .off:
                frame.stroke()
                pill(4.5, 6, 5, 1.5, 0.75).fill()
                pill(4.5, 9.5, 9, 2.5, 1.25).fill()
            case .on:
                plate.append(pill(4, 6, 5.5, 2, 1))
                plate.append(pill(4, 10, 10, 2.5, 1.25))
                plate.windingRule = .evenOdd
                plate.fill()
            case .alert:
                frame.stroke()
                pill(8, 5.5, 2, 4.5, 1).fill()
                pill(7.9, 10.65, 2.2, 2.2, 1.1).fill()
            }
        }
    }
}

/// Drawn on an 18 pt field from the top left corner. macOS gives it the colour of the menu.
func menuImage(_ draw: @escaping () -> Void) -> NSImage {
    let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
        NSColor.black.set()
        draw()
        return true
    }
    image.isTemplate = true
    return image
}

extension OpenWindowAction {
    @MainActor func settings() { self(id: "settings"); NSApp.activate() }
    @MainActor func about() { self(id: "about"); NSApp.activate() }
}

/// The menu of the menu bar icon and of a right click on the subtitles.
struct MenuContent: View {
    @Bindable var session: Session
    @AppStorage("showsOriginal") private var showsOriginal = true
    @AppStorage("textSize") private var textSize = TextSize.normal
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("About Titron") { openWindow.about(); session.updates.look() }
        Divider()
        // Icons for the whole group or for none of it: the rule of Apple for menus. macOS 27 hides them without the style.
        Group {
            Button("Settings…", systemImage: "gear", action: openWindow.settings).keyboardShortcut(",")
            if let version = session.updates.found {
                Button("Update to \(version)…", systemImage: "arrow.down.circle") { openWindow.about(); session.updates.install() }
            }
        }.labelStyle(.titleAndIcon)
        Divider()
        let menu = session.menu
        ForEach(menu.problems, id: \.title) { item($0) }
        if let line = menu.translation { item(line).keyboardShortcut(hotKey) }
        Divider()
        // Not `Picker` and `Section`: they put a separator at the edge of a submenu.
        Menu("Sound from Apps") {
            ForEach(apps, id: \.id) { app in
                Toggle(isOn: hears(app.id)) { Label { Text(app.name) } icon: { Image(nsImage: appIcon(app.id)) } }
            }
        }
        Menu("Subtitles") {
            ForEach(CaptionLayout.allCases, id: \.self) { layout in
                Toggle(isOn: choice(layout, of: $session.captionLayout)) { Label { Text(layout.title) } icon: { Image(nsImage: LayoutIcon(layout).image) } }
            }
            Divider()
            Text("Text Size")
            ForEach(TextSize.allCases, id: \.self) { Toggle($0.title, isOn: choice($0, of: $textSize)) }
            Divider()
            Toggle("English Text", isOn: $showsOriginal)
        }
        Divider()
        Toggle("Save Transcripts", isOn: $session.savesText)
        if session.hasTexts { Button("Open Transcripts Folder", action: session.openTexts) }
        Divider()
        Button("Quit Titron") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }

    private func item(_ line: MenuLine) -> some View {
        Button { choose(line.action) } label: {
            Text(line.title)
            if !line.reason.isEmpty { Text(line.reason) }
        }.disabled(line.action == .none)
    }

    private func choose(_ action: MenuLine.Action) {
        switch action {
        case .none: break
        case .settings: openWindow.settings()
        case .soundAccess: session.openPrivacySettings()
        case .microphoneAccess: session.openPrivacySettings("Microphone")
        case .folder: session.openTexts()
        case .start: session.start()
        case .stop: session.stop()
        }
    }

    private var hotKey: KeyboardShortcut? { session.hotKeyIsTaken ? nil : KeyboardShortcut("m", modifiers: [.control, .command]) }

    private func choice<Value: Equatable>(_ value: Value, of selection: Binding<Value>) -> Binding<Bool> {
        Binding { selection.wrappedValue == value } set: { if $0 { selection.wrappedValue = value } }
    }

    private func hears(_ app: String) -> Binding<Bool> {
        Binding { !session.leftOut.contains(app) } set: { if $0 { session.leftOut.remove(app) } else { session.leftOut.insert(app) } }
    }

    private func appIcon(_ bundleID: String) -> NSImage {
        let icon = applicationURL(bundleID).map { NSWorkspace.shared.icon(forFile: $0.path) } ?? NSImage()
        icon.size = NSSize(width: 16, height: 16)
        return icon
    }

    /// The left out ones even when they are closed.
    private var apps: [(id: String, name: String)] {
        // The system is asked for each name once, not in every comparison.
        Set(session.runningApps + session.leftOut).subtracting(["", Bundle.main.bundleIdentifier ?? ""]).map { (id: $0, name: appName($0)) }.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }
}
