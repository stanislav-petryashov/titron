import Testing
@testable import Titron

@Test func aProblemAndItsWayOutAreOneLine() {
    #expect(MenuState().problems == [])
    #expect(MenuState(hearsNothing: true).problems == [MenuLine(title: "Allow Audio Recording", reason: "Titron can’t hear the apps", action: .soundAccess)])
    #expect(MenuState(state: .noAccess, isWanted: false).problems == [MenuLine(title: "Allow Audio Recording", reason: "Can’t connect to the sound of the Mac", action: .soundAccess)])
    #expect(MenuState(cannotSave: true).problems == [MenuLine(title: "The transcript is not saved", reason: "Can’t write the file. Open the folder", action: .folder)])
    #expect(MenuState(microphoneFails: true).problems == [MenuLine(title: "Your words are not saved", reason: "The microphone does not work")])
    #expect(MenuState(hearsNothing: true, lacksMicrophone: true, cannotSave: true).problems.map(\.action) == [.soundAccess], "as now, saving is not judged without sound")
    #expect(MenuState(state: .stopped, isWanted: false, lacksMicrophone: true, cannotSave: true).problems == [])
}

@Test func theTranslationCanBeTurnedOffWhateverElseIsWrong() {
    let both = MenuState(lacksMicrophone: true, hotKeyIsTaken: true)
    #expect(both.problems.map(\.title) == ["Allow Microphone"])
    #expect(both.translation == MenuLine(title: "Turn Off Translation", reason: "⌃⌘M is taken by another app", action: .stop))
    #expect(MenuState(download: .running).translation?.action == .stop, "the second translator is being downloaded")
    #expect(MenuState(state: .failed, isWanted: false).translation == MenuLine(title: "Try Again", reason: "Can’t start the translation", action: .start))
    #expect(MenuState(state: .loading, hotKeyIsTaken: true).translation == MenuLine(title: "Turn On Translation", reason: "Starting translation"))
    #expect(MenuState(isWanted: false).translation?.title == "Turn On Translation", "the last phrase is still being translated")
}

@Test(arguments: [(ModelDownload.State.idle, "Download Models…"), (.running, "Downloading Models…"), (.verifying, "Checking Files…"), (.failed("no space"), "Download Interrupted…")])
func theDownloadLeadsToTheSettings(state: ModelDownload.State, title: String) {
    for hasModels in [true, false] {
        #expect(MenuState(hasModels: hasModels, download: state, state: .stopped, isWanted: false).problems == [MenuLine(title: title, action: .settings)])
    }
    #expect(MenuState(hasModels: false, download: state, state: .stopped, isWanted: false).translation == nil)
}

@Test func aMessageNamesTheWayOut() {
    typealias Message = Session.Message
    #expect(Message.of(.running) == Message(title: "Waiting for English speech", detail: "Your voice is not translated", isWaiting: true))
    #expect(Message.of(.running, hasPhrases: true) == nil)
    #expect(Message.of(.running, hearsNothing: true, hasPhrases: true) == Message(title: "Titron can’t hear the apps", detail: "If something is playing, allow audio recording.", ways: [.soundAccess]))
    #expect(Message.of(.running, hearsNothing: true, leavesOut: true)?.detail == "If something is playing, allow audio recording or tick the app in Sound from Apps.")
    #expect(Message.of(.noAccess)?.ways == [.retry, .soundAccess])
    #expect(Message.of(.failed)?.ways == [.retry, .settings])
    #expect(Message.of(.loading) == Message(title: "Starting translation"))
    #expect(Message.of(.stopped) == nil)
    #expect(Message.of(.stopped, justStopped: true) == Message(title: "Translation is off"))
}
