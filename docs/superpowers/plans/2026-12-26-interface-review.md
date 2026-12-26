# Interface Review Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a shorter and clearer interface of Titron, with updates that are always looked for and saving that can be turned on in the middle of a conversation.

**Architecture:** What the menu, the messages and the settings rows say becomes pure functions of a few values, so it is tested without a window; the views only draw it. `ModelDownload` gets its folder, defaults and free space from outside, so no test touches the real models. The rest changes in place, in the files that have it now.

**Tech Stack:** Swift 6, SwiftUI, AppKit, Sparkle 2.11.1, Swift Testing.

**Spec:** [2026-12-26-interface-review-design.md](../specs/2026-12-26-interface-review-design.md). It has every text, table and state; this plan does not repeat them.

**Russian texts and pictures**, on the user's disk and not in git: `.superpowers/brainstorm/15356-1798279302/texts-ru.md` and `content/ui-final.html` beside it.

## Global Constraints

- Everything in the repository is in English. Cyrillic only in `ru.lproj`, test data and `README.ru.md`: `scripts/check_cyrillic.sh`.
- Each new text of the interface goes into `Localization/ru.lproj/Localizable.strings` from `texts-ru.md`, each one that is no longer used goes out: `scripts/check_strings.sh`.
- Swift 6, strict concurrency. No new dependency, no telemetry, no text of speech in logs.
- An open menu is made anew with every change of what it shows: no percentages and nothing else in it that changes by itself often.
- No test and no trial touches `~/Library/Application Support/Titron`, `~/Titron` or the defaults of `dev.titron.titron`. No test uses the network.
- A test that needs defaults makes its own suite and calls `removePersistentDomain(forName:)` at the end. Tests of `@MainActor` types are `@MainActor`.
- For a trial the real models are cloned (`cp -c -R`), never moved or used in place.
- The version number does not change. Nothing is pushed or released.
- Tests: `cd Packages/Titron && DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test`. All paths below are from `Packages/Titron` unless they begin with `docs` or `scripts`.

## Review Focus

- Titron 0.2.0 was quit after "Pause": the stored translator is not on the disk and nothing runs. After the update the menu must not say "Download Models…", and "Download" and "Delete…" must work (task 5, test).
- The disk is full when the second translator is asked for: a red reason, "Cancel" leads back, the translation goes on (task 5, test).
- The disk refuses the file at the tick of "Save Transcripts": the earlier phrases are written with the next one, in order (task 7, test).
- The found version is the one that has just been installed: no "Update to…" (task 4, test).
- Two problems at once, for example no microphone and a taken hot key: both are seen, and "Turn Off Translation" too (task 1, test).

## Files

| File | What changes |
|---|---|
| `Sources/Titron/MenuState.swift`, new | what the menu says, from plain values |
| `Sources/Titron/TitronApp.swift` | `MenuContent` draws `MenuState`; order and names of the items |
| `Sources/Titron/Session.swift` | menu state, messages, choice of the translator, earlier phrases |
| `Sources/Titron/Captions.swift`, `CaptionPanel.swift` | terms, voice line, edge handle, messages |
| `Sources/Titron/TermsView.swift`, `TitronCore/TermList.swift`, `TitronCore/Terms.swift` | the sheet, the missing built-in terms |
| `Sources/Titron/Updates.swift`, `scripts/app.sh` | the check without a question, the found version |
| `Sources/Titron/ModelDownload.swift`, `Settings.swift` | the choice, the rows, the first launch |
| `TitronCore/Calls.swift`, `TitronCore/Transcript.swift` | borders, earlier phrases |
| `Tests/TitronTests/MenuTests.swift`, `ModelDownloadTests.swift`, `SavingTests.swift`, new | |

## Part 1. Menu, subtitle window, term sheet

### Task 1: The menu

**Files:** create `Sources/Titron/MenuState.swift`, `Tests/TitronTests/MenuTests.swift`; modify `TitronApp.swift:14,130-173`, `Session.swift:132-180`, `Localizable.strings`.

**Produces:**

```swift
struct MenuLine: Equatable {
    enum Action { case none, settings, soundAccess, microphoneAccess, folder, start, stop }
    var title: String, reason = "", action = Action.none   // `.none` is a disabled item
}
struct MenuState {
    var hasModels = true, download = ModelDownload.State.ready
    var state = Session.State.running, isWanted = true, hearsNothing = false
    var lacksMicrophone = false, microphoneFails = false, cannotSave = false, hotKeyIsTaken = false
    var problems: [MenuLine] { get }      // in the order of the table in the spec
    var translation: MenuLine? { get }    // nil without models
}
```

`Session.menu: MenuState`. `Session.menuStatus` and `downloadStatus` go.

- [ ] **Step 1: Start the branch.** `git switch -c interface-review`, commit the spec and this plan: `Design and plan of the interface review`.
- [ ] **Step 2: Write the failing tests** in `MenuTests.swift`:

```swift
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
    for hasModels in [true, false] { #expect(MenuState(hasModels: hasModels, download: state, state: .stopped, isWanted: false).problems == [MenuLine(title: title, action: .settings)]) }
    #expect(MenuState(hasModels: false, download: state, state: .stopped, isWanted: false).translation == nil)
}
```

- [ ] **Step 3: Run them.** `swift test --filter MenuTests` fails: no `MenuState`.
- [ ] **Step 4: Implement `MenuState`** with `String(localized:)` texts, then `Session.menu` from its own values. `microphoneFails` is `savesText && savesMyWords && myWords.hasFailed`. `Session.status` without models says the title of the download line; "No sound" becomes "Titron can’t hear the apps".
- [ ] **Step 5: `statusDetail`**, only for the label of the icon: "The transcript is not saved", "Your words are not saved" or empty, under the same conditions as now.
- [ ] **Step 6: Draw it in `MenuContent`.** One private view for a `MenuLine`: a `Button` whose label is `Text(title)` and, if there is one, `Text(reason)`; `.none` is disabled. `translation` has the hot key, also as "Try Again". Then the order and the names of the spec; "Settings…" and "Quit Titron" are in one group with the update; the line "Untick an app to leave it out" goes.
- [ ] **Step 7: Strings.** Add and remove in `Localizable.strings`; "Translation is off" gets its new Russian text.
- [ ] **Step 8: Check.** `swift test`, `scripts/check_strings.sh`, `scripts/check_cyrillic.sh` pass.
- [ ] **Step 9: Commit:** `One line in the menu for a problem and its way out`.

### Task 2: The subtitle window and its messages

**Files:** modify `Captions.swift`, `CaptionPanel.swift:89,290-301`, `Session.swift:11-16,180-196`, `TitronCore/Terms.swift`, `Localizable.strings`; test `MenuTests.swift`, `TermsTests.swift:19`.

**Produces:**

```swift
struct Message: Equatable {          // in Session
    enum Way { case retry, soundAccess, settings }
    var title: String, detail = "", ways: [Way] = []
    var isWaiting = false            // the first message: the speaker, and the line about the user's voice
    static func of(_ state: State, justStopped: Bool = false, hearsNothing: Bool = false, hasPhrases: Bool = false, leavesOut: Bool = false) -> Message?
}
```

- [ ] **Step 1: Write the failing test:**

```swift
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
```

- [ ] **Step 2: Run it.** It fails: `Message` has no `of`.
- [ ] **Step 3: Implement** `Message.of` with the texts of the spec; `Session.message` calls it. Buttons: "Try Again", "Allow Audio Recording", "Titron Settings", in the order of `ways`.
- [ ] **Step 4: `MessageView`.** `heardSound` becomes `private(set)`. `isWaiting`: the speaker with its waves and the title, under the title the detail; the waves run by themselves while `heardSound` is false, then follow `loudness`. The microphone goes. All others look like the errors today.
- [ ] **Step 5: "Titron Settings"** opens the window through `openWindow(id: "settings")` and `NSApp.activate()`, one function shared with `MenuContent`. The panel is an `NSHostingView` outside the scenes: if on the screen `openWindow` does nothing there, the label of `MenuBarExtra` gives its `openWindow` to `Session` as a closure, and both use that.
- [ ] **Step 6: Terms.** `RussianColumn` no longer looks for them, `keptTerms` becomes private, and the parameter `isRussian` of `Terms.find` goes with its expectation in `TermsTests.swift:19`.
- [ ] **Step 7: Voice line.** Without a speaker its opacity is 0 and its place stays; the colour appears in 0.4 s.
- [ ] **Step 8: Edge handle.** `isAtLimit` and the calculation of the limit go: 36 pt at rest, 56 pt pulled, the corner tail 4 and 8.
- [ ] **Step 9: Check** as in task 1, the tests of `CaptionPanelTests` included.
- [ ] **Step 10: Commit:** `Calmer subtitles and messages with a way out`.

### Task 3: The term sheet

**Files:** modify `TitronCore/TermList.swift`, `TermsView.swift`, `Localizable.strings`; test `TermsTests.swift`.

**Produces:** `public static func lacksBuiltIn(_ text: String) -> Bool` in `TermList`.

- [ ] **Step 1: Write the failing test:**

```swift
@Test func theTextTellsWhetherABuiltInTermIsMissing() {
    let all = Terms.builtIn.joined(separator: "\n")
    #expect(!TermList.lacksBuiltIn(all))
    #expect(!TermList.lacksBuiltIn(all.replacingOccurrences(of: "\n", with: ", ") + ", my term"))
    #expect(!TermList.lacksBuiltIn(all.lowercased()), "another spelling is the choice of the user")
    #expect(TermList.lacksBuiltIn(Terms.builtIn.dropFirst().joined(separator: "\n")))
    #expect(TermList.lacksBuiltIn(""))
}
```

- [ ] **Step 2: Run it.** It fails: no `lacksBuiltIn`.
- [ ] **Step 3: Implement.** Split and clean the text by one private function shared with `add(_:)`, compare sets of `Terms.key`; not through `replace(with:)`, which looks through the whole list for each term and would be slow at every key press.
- [ ] **Step 4: The sheet:** the title "Keep in English" as a header, the one hint, "Restore Built-In Terms" only while `lacksBuiltIn(text)`. The accessibility label of the field is the title.
- [ ] **Step 5: Check** as in task 1.
- [ ] **Step 6: Commit:** `A shorter sheet for the words kept in English`.

## Part 2. Updates, settings, first launch

### Task 4: Updates without a question

**Files:** modify `Updates.swift`, `scripts/app.sh:40`, `TitronApp.swift` (the menu item), `Settings.swift:67-72`, `Localizable.strings`; test `UpdatesTests.swift`.

**Produces:** `Updates.init(defaults: UserDefaults = .standard, version: String = <CFBundleShortVersionString>)`, `private(set) var found: String?`, `func remember(_ version: String?)`. `isAvailable`, `checksByItself`, `checkByItself(_:)` and the observation go.

- [ ] **Step 1: Write the failing tests.** Each with `UserDefaults(suiteName: UUID().uuidString)!`:
  - `remember("0.3.0")` with version `"0.2.0"`: `found == "0.3.0"`, and a second `Updates` with the same defaults has it too; `Updates(defaults:version: "0.3.0").found == nil`, and so for `"0.10.0"`; `remember("0.10.0")` with `"0.9.0"` is found.
  - `chose(.dismiss)` and `chose(.install)` keep it, `chose(.skip)` forgets it, also for the next `Updates`.
  - `updaterDidNotFindUpdate` with `NSError(domain: SUSparkleErrorDomain, code: 1001)` forgets it, with `URLError(.notConnectedToInternet)` keeps it.
  - The test that a scheduled update opens no window stays.
- [ ] **Step 2: Run them.** `swift test --filter UpdatesTests` fails.
- [ ] **Step 3: Implement.** Versions are compared by `SUStandardVersionComparator.default`; the found one is `displayVersionString`, stored under the key `foundVersion`.
- [ ] **Step 4: The check is always on.** `<key>SUEnableAutomaticChecks</key><true/>` in `scripts/app.sh`; `start()` sets `automaticallyChecksForUpdates = true` before `startUpdater()` if it is off, with a comment why: the answer "Don't Check" of 0.2.0 is stored and wins over Info.plist.
- [ ] **Step 5: The texts.** Menu: "Update to %@…" only with `found`. Settings: one section without a header, "Version %@" with "Check Now" or "Update to %@…"; both call `check()`.
- [ ] **Step 6: Check** as in task 1.
- [ ] **Step 7: Commit:** `Always look for updates and remember the found one`.

### Task 5: The choice of the translator

**Files:** modify `ModelDownload.swift`, `Session.swift:97-104,250-275`, `Tests/TitronTests/CaptionPanelTests.swift:28`; test `Tests/TitronTests/ModelDownloadTests.swift`, new.

**Produces:**

```swift
ModelDownload.init(root: URL = <as now>, defaults: UserDefaults = .standard, freeSpace: (@MainActor () -> Int)? = nil)
func choosing(_ translator: Model) -> ModelDownload   // pauses this one, stores the choice; same root, defaults, freeSpace, onReady
enum Row: Equatable { case active, ready, absent, partial, running, verifying, failed(String) }
func row(_ translator: Model) -> Row
var showsCommonRow: Bool { get }                      // usable == nil || translator == usable && state != .ready

Session.init(models: ModelDownload = ModelDownload())
Session.download(_ model: Model)                      // "Download", "Continue", "Try Again"
Session.cancelDownload()                              // "Pause", "Cancel"
Session.delete(_ model: Model)                        // after the confirmation
```

- [ ] **Step 1: Write the failing tests.** A helper makes a folder in `URL.temporaryDirectory` with sparse files of the full size (`truncate(atOffset:)`) under the real names, or a `.part`; `freeSpace: { 0 }` everywhere, so a download that starts by mistake fails at once and never reaches the network. It always writes `translator` into its defaults: without it the choice depends on the memory of the Mac.
  - `row`: with E4B whole and chosen: `.active`; E2B nothing `.absent`, a part `.partial`, whole `.ready`.
  - After `download(.translatorE2B)` without space: `row(.translatorE2B)` is `.failed`, `row(.translatorE4B)` stays `.active`, `showsCommonRow` is false, `usable == .translatorE4B`.
  - `use(.translatorE4B)` after it, a click on the radio button that is on already: nothing changes, the choice is still E2B and the reason is still seen.
  - `cancelDownload()` after it: `translator == .translatorE4B`, `state == .ready`, the stored choice is E4B, `wasRunning` is false.
  - A session that starts with the stored choice E2B, a part of it, E4B whole, `downloads` false: the choice is E4B. With `downloads` true it stays E2B.
  - `delete(.translatorE2B)` after a failure with a part on the disk: the folder is gone, E4B is chosen and whole. `canDelete(.translatorE4B)` is false throughout.
  - Voices missing, E4B whole and chosen: `showsCommonRow` is true. No model at all: `use(.translatorE2B)` changes `total` and `state` stays `.idle`.
- [ ] **Step 2: Run them.** `swift test --filter ModelDownloadTests` fails.
- [ ] **Step 3: `ModelDownload`.** Take root, defaults and free space from the initializer, `downloads` and `translator` included. `row`: `usable` is `.active`; the chosen one that is not usable follows `state`, and is `.verifying` when its size is full but `has` is false; the others go by the size.
- [ ] **Step 4: `Session`.** `cancelDownload()` pauses first, then `choosing(usable)` if the choice differs, and does not call `ready()`: it must not start a stopped translation. `download` is `use` and `start`. `use` also returns when the model is `usable`: a stray click on the working translator neither stops the download of the other one nor starts one of nothing. `delete` calls `cancelDownload()` first when the model is the chosen one. `canDelete` compares with `usable` instead of `translator`. `init` returns the choice when `!wasRunning`.
- [ ] **Step 5: `CaptionPanelTests`** make their `Session` with `ModelDownload` of an empty temporary folder, not the real one.
- [ ] **Step 6: Check** as in task 1.
- [ ] **Step 7: Commit:** `A paused or failed download leaves the working translator chosen`.

### Task 6: The settings window and the first launch

**Files:** modify `Settings.swift`, `ModelDownload.swift:132-156` (names), `TitronCore/ModelFile.swift`, `Localizable.strings`.

**Consumes:** `row(_:)`, `showsCommonRow`, `download`, `cancelDownload`, `delete` of task 5; `found` of task 4.

- [ ] **Step 1: Names.** `Model.product`: "Translate Gemma 4 Sub E4B" and "… E2B", public, in `TitronCore/ModelFile.swift`: in `Sources/Titron` `check_strings.sh` would ask for its translation. `name` and `detail` stay only for the translators.
- [ ] **Step 2: The rows of the translators:** title, product, detail, then the state and the bar. A radio button when `usable == nil`, or for `.active` and `.ready`; otherwise an empty place of the same width and no action on a click. Buttons and texts by the table of the spec; `.failed` has "Delete…" with a size above 0 and "Cancel" without. The time left is absent while `minutesLeft` is nil.
- [ ] **Step 3: The common row** when `showsCommonRow`, by the table of the first launch. "5.6 GB, once: …" only while nothing is on the disk, otherwise what is left.
- [ ] **Step 4: The first launch** (`usable == nil`): the two lines, the section, the caption with `TrayIcon.on` inside the `Text`; no terms, transcripts and updates.
- [ ] **Step 5: The other rows:** "Keep in English" with the examples only if both "Redis" and "GitHub" are in `terms.all`; "Save to File" with the real path; "Include Your Words"; the row "Folder" goes.
- [ ] **Step 6: The lock.** `.disabled(session.state == .loading …)` stays until task 8 has shown that a choice during the start works. The lock of `.verifying` stays for good.
- [ ] **Step 7: Check** as in task 1, and `texts-ru.md` has no text that is missing in `Localizable.strings`.
- [ ] **Step 8: Commit:** `Settings with only what is chosen, and one step at the first launch`.

## Part 3. Saving in the middle of a conversation

### Task 7: Earlier phrases, one file

One commit, so that it can be left out of the version.

**Files:** modify `TitronCore/Calls.swift`, `TitronCore/Transcript.swift`, `Session.swift`; test `CallsTests.swift`, `TranscriptTests.swift`, `Tests/TitronTests/SavingTests.swift`, new, with `@testable import TitronCore` for `Phrase`; `docs/ARCHITECTURE.md`, `DESIGN.md`, `PROGRESS.md`, both README.

**Produces:** `Transcript.add(earlier phrases: [Phrase]) throws`; `Session.earlier(_ phrases: [Phrase], isRunning: Bool, hasStoppedSaving: Bool, silence: Duration) -> [Phrase]`, static.

- [ ] **Step 1: Write the failing tests.**

```swift
@Test func aCallThatGoesOnAlreadyHasNoStart() {
    #expect(borders(playing: [0..<100], listening: [0..<100]) == [-99], "at the first question")
    #expect(borders(playing: [1..<100], listening: [1..<100]) == [-99], "at the second: the sound was interrupted at the tick")
    #expect(borders(playing: [2..<100], listening: [2..<100]) == [1, -99])
}
```

  - `earlier`: of three phrases, `translated`, `translated`, `spoken`, the first two in their order; none when `isRunning` is false, when `hasStoppedSaving` is true, or when `silence` is over 600 s.
  - `add(earlier:)` with two phrases and then `add` of a third: one file, three entries in this order, with their own times and no speaker.
  - The same with a plain file in the place of the folder: `add(earlier:)` throws; after the file is removed the next `add` writes all three in order.
- [ ] **Step 2: Run them.** They fail.
- [ ] **Step 3: `CallWatch`** keeps the time of its first question; a start border is given only if `program.since` is later than it.
- [ ] **Step 4: `Transcript.add(earlier:)`** adds every phrase even if one throws, and throws the last error at the end: it is one call of the actor, so nothing comes between.
- [ ] **Step 5: `Session`.** `savesText.didSet`, only on a real change: off sets `hasStoppedSaving`; on takes `earlier(…)` at once, on the main actor, and starts a task `backlog` that waits for the one before it, adds them, sets `cannotSave` and looks for voices. `save(_:by:isMine:)` awaits `backlog` first; so do `stop()` before `transcript.end()` and `close()`. `isRunning` is `state == .running && isWanted`.
- [ ] **Step 6: Check** as in task 1.
- [ ] **Step 7: Documents of this part,** here and not in task 8: the earlier phrases and the first question of `CallWatch` in `ARCHITECTURE.md` and, where it speaks of saving, `DESIGN.md` and `PROGRESS.md`. One sentence in `README.md` and `README.ru.md` at "Save Transcripts": turned on during a conversation, it also saves the phrases that are still in the window.
- [ ] **Step 8: Commit:** `Save the phrases before the tick and keep a call in one file`.

## The whole

### Task 8: On the screen, documents, pictures

**Files:** `docs/DESIGN.md`, `DECISIONS.md`, `ARCHITECTURE.md`, `PROGRESS.md`, `docs/adr/0010-sparkle-updates.md`, `README.md`, `README.ru.md`, `docs/images/*`; `Settings.swift` (the lock).

- [ ] **Step 1: A trial copy.** The user's Titron is closed for the whole task: both would hold a set of models in the memory and answer to ⌃⌘M. Ask the user, do not close it. `scripts/app.sh Titron`; `plutil -extract SUEnableAutomaticChecks raw` on its Info.plist prints `true`; copy the app to the scratchpad, bundle ID `dev.titron.trial`, sign it again with the certificate of `scripts/signing.sh`. Before the first start `defaults write dev.titron.trial models <a clone of the real folder, cp -c -R>` and `… texts <an empty folder>`: `check_quit.sh` starts the app without arguments, and by default it would take the real ones. The arguments `-models` and `-texts` are only for single states. The feed is turned off with `-SUEnableAutomaticChecks NO`. macOS asks for the audio permission of the copy: the user allows it once.
- [ ] **Step 2: Look at each state in both languages** (`-AppleLanguages "(ru)"`, `"(en)"`), with a picture of each: the menu at rest, translating, with a taken hot key, with the file refused (a read-only `-texts`), with a second download; both layouts with the waiting message, "can't hear" and an unticked app; the settings in each row of the table; the first launch with an empty `-models`; the term sheet with and without a missing term; "Update to 0.3.0…" in the menu and in the settings, after `defaults write dev.titron.trial foundVersion 0.3.0`. Compare with `ui-final.html`. What cannot be made without breaking the Mac goes to "Not checked".
- [ ] **Step 3: "Titron Settings" and "Settings…"** from the subtitle window bring the window to the front while another app is active.
- [ ] **Step 4: A choice during the start,** both models on the disk: choose the other one while "Starting translation" is seen, five times, at different moments. Each time the translation ends up with the chosen one. If so, remove the lock of `.loading`; if not, leave it and write why in `DESIGN.md`.
- [ ] **Step 5: Saving in the middle of a call:** speech from `afplay`, the copy started with `-callpid <its pid>`, so that it counts as a call; the tick after four phrases: one file, in order, nothing twice. Without `-callpid` `CallWatch` would not take part. Off and on again: only new phrases.
- [ ] **Step 6: The answer of 0.2.0:** `defaults write dev.titron.trial SUEnableAutomaticChecks -bool NO`, a start without the argument; then `defaults read` gives 1 and no question was asked. This start may ask the real feed once. After it `scripts/check_quit.sh <the trial copy>`.
- [ ] **Step 7: Documents** as listed in the spec, without part 3: it has its own in task 7. ADR 10: a dated note that the check no longer asks, by the user's decision of 26.12.2026. Both README: names of the items, the sentence about updates at "Install", the one about the network at "Privacy", the links `../../releases/latest` at the top and in step 1.
- [ ] **Step 8: Pictures.** The column, the bar and the settings in two languages are photographs of the trial copy with synthetic voices and `-captured YES`; in `benchmarks/pictures/scenes.py` the terms lose their bold, then the three drawn ones are made anew. Same sizes and format as now.
- [ ] **Step 9: Check** all: `swift test`, `check_strings.sh`, `check_cyrillic.sh`, `scripts/dmg.sh`. Delete the trial copy, its defaults and the cloned models.
- [ ] **Step 10: Commit:** `Documents and pictures of the new interface`. Then the branch waits for the user: how to merge, the number of the version and the release are their decision. When merging, the commits of each part become one, as the spec says.
