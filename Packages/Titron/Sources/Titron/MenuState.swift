import Foundation

/// An item of the menu. `reason` stands under the title, small.
struct MenuLine: Equatable {
    /// `none` cannot be chosen.
    enum Action { case none, settings, soundAccess, microphoneAccess, folder, start, stop }
    var title: String, reason = "", action = Action.none
}

/// What the menu says of the state of Titron.
struct MenuState {
    /// There is something to translate with.
    var hasModels = true
    var download = ModelDownload.State.ready
    var state = Session.State.running, isWanted = true, hearsNothing = false
    var lacksMicrophone = false, microphoneFails = false, cannotSave = false, hotKeyIsTaken = false

    /// Each with its way out.
    var problems: [MenuLine] {
        var lines: [MenuLine] = []
        // No percentage: an open menu is made anew with every change of what it shows, and nothing in it can be chosen.
        switch download {
        case .idle: lines.append(MenuLine(title: String(localized: "Download Models…"), action: .settings))
        case .running: lines.append(MenuLine(title: String(localized: "Downloading Models…"), action: .settings))
        case .verifying: lines.append(MenuLine(title: String(localized: "Checking Files…"), action: .settings))
        case .failed: lines.append(MenuLine(title: String(localized: "Download Interrupted…"), action: .settings))
        case .ready: break
        }
        if state == .noAccess { lines.append(MenuLine(title: String(localized: "Allow Audio Recording"), reason: String(localized: "Can’t connect to the sound of the Mac"), action: .soundAccess)) }
        guard state == .running else { return lines }
        if hearsNothing { return lines + [MenuLine(title: String(localized: "Allow Audio Recording"), reason: String(localized: "Titron can’t hear the apps"), action: .soundAccess)] }
        if lacksMicrophone {
            lines.append(MenuLine(title: String(localized: "Allow Microphone"), reason: String(localized: "Your words are not saved"), action: .microphoneAccess))
        } else if microphoneFails {
            lines.append(MenuLine(title: String(localized: "Your words are not saved"), reason: String(localized: "The microphone does not work")))
        }
        if cannotSave { lines.append(MenuLine(title: String(localized: "The transcript is not saved"), reason: String(localized: "Can’t write the file. Open the folder"), action: .folder)) }
        return lines
    }

    /// Turns the translation on or off. nil: there is nothing to translate with.
    var translation: MenuLine? {
        guard hasModels else { return nil }
        let taken = hotKeyIsTaken ? String(localized: "⌃⌘M is taken by another app") : ""
        return switch state {
        case .running where isWanted: MenuLine(title: String(localized: "Turn Off Translation"), reason: taken, action: .stop)
        case .loading: MenuLine(title: String(localized: "Turn On Translation"), reason: String(localized: "Starting translation"))
        case .failed: MenuLine(title: String(localized: "Try Again"), reason: String(localized: "Can’t start the translation"), action: .start)
        case .running, .stopped, .noAccess: MenuLine(title: String(localized: "Turn On Translation"), reason: taken, action: .start)
        }
    }
}
