# Interface

The code: `Captions.swift`, `CaptionPanel.swift`, `TitronApp.swift` (the menu), `Settings.swift`, `ModelDownload.swift` and `Session.swift` in `Packages/Titron/Sources/Titron`. There is no Dock icon (`LSUIElement`); the font and the controls are the system ones.

## Why its own window

Its own subtitle window and a menu in the macOS menu bar. The terminal stays for benchmarks (`scripts/run.sh`, `titron-models`). Two more options were considered:

- **Terminal only.** The audio permission would go to the terminal, not to Titron. For two text sizes and a window above full screen the user would have to configure iTerm2.
- **A window, controlled from the terminal.** Two ways of control instead of one menu, with no benefit for calls and videos.

## Subtitle window

**Window.** `NSPanel`, `styleMask: [.titled, .fullSizeContentView, .resizable, .nonactivatingPanel]`, the title is hidden and transparent, the three buttons are hidden. The system provides the border, the corner radius and the shadow. The window is dragged by any place except the icon, the buttons and the edge: Titron moves the window itself. macOS 27.3 refuses `NSWindow.performDrag` and `WindowDragGesture` for this window. Under the pointer the layout icon and the edge handle appear.

The window has two layouts: "Bar" and "Column". Each has its own size and position.

| Property | Value |
|---|---|
| Level and spaces | `.statusBar`, `[.canJoinAllSpaces, .fullScreenAuxiliary]`, `hidesOnDeactivate = false` |
| Screen sharing | `sharingType = .none` |
| Appearance | `appearance = .darkAqua` in both themes, `isOpaque = false`, background `#121820` 96%, no blur |
| Bar size | 760 × 190 pt at first, from 480 × 160 to 1000 × 320 |
| Column size | 420 × 540 pt at first, from 340 × 280 to 560 × 720, but not taller than the screen |
| Initial position | the bar centered, 96 pt above the bottom edge of `visibleFrame`; the column 24 pt from the right edge, centered vertically |
| Remembered position | `frame-bar` and `frame-column` in `UserDefaults`. If the position ended up off screen, the window moves onto the screen the next time the layout is shown |
| Margins | left 24, right 40 (the icon stands in the middle of this margin), bottom 20, top 16 pt of fade (a mask from 0 to 100%) |
| Text width in the bar | no more than 34 times the size of the Russian font, centered |
| Right click | the same menu as in the menu bar |

Only the user changes the size of the window. Until 25.12.2026 the column began low and grew upward with the text: the window that rose with every phrase drew the eye.

**Layout icon.** An 18 pt drawing shows the layout the window will switch to. Its center is 20 pt from the top and right edges, the click area is a 28 pt circle. White 70%, under the pointer 100% and a 26 pt circle (white 14%, 26% when pressed). It appears in 0.15 s, fades 0.6 s after the pointer leaves, and is hidden during resizing. Its name for VoiceOver is "Show as Column" or "Show as Bar". It has no tooltip: macOS draws one in a window of its own, and the other side sees it during screen sharing. The inset inside the drawing moves in 0.26 s.

**Layout switch.** The window fades out in 0.12 s and fades in in 0.12 s at the saved position of the other layout. With "Reduce Motion" it switches at once.

**Edge handle.** White, 3 pt thick, 5 pt from the edge. Pointer nearby: 36 pt, 50%. The window is being resized: 56 pt, 95%. At the size limit the handle takes the whole edge minus 44 pt. In a corner there is an arc instead.

**The edge is grabbed** in a strip 12 pt inward from the border, 28 pt at a corner. The system grab zone is narrow, and window dragging started right past it.

**Cursor** per the [HIG](https://developer.apple.com/design/human-interface-guidelines/pointing-devices): resize arrows at the edge, an open hand over the rest of the window, a closed hand while dragging, the regular arrow over the icon and the buttons. macOS does not let an inactive app change the cursor, so Titron turns on `SetsCursorInBackground`, an undocumented system call. If it disappears, the regular cursor remains.

**Text.** `Font.system(size:weight:)`, left aligned, wrapped by words, with no hyphenation inside a word and no line fitting.

| Size | Russian | English |
|---|---|---|
| Small | 20 pt medium, line 27 | 14 pt medium, line 19 |
| Medium (default) | 24 pt medium, line 32 | 16 pt medium, line 22 |
| Large | 30 pt medium, line 40 | 20 pt medium, line 26 |

| Tone | Colour | Contrast over white under the window |
|---|---|---|
| Settled words of the current phrase, finished translation | `#FFFFFF` | 16.2 |
| Previous phrases | `#C8D1DC` | 10.5 |
| Tail of the current phrase, explanation in a message | `#A3AEBC` | 7.2 |
| English: the only coloured text, so that it is not confused with the tail | `#9CCEF2` | 9.6 |
| English of previous phrases in the column | `#8CB7D8` | 7.6 |
| Icon at rest, white 70% | | 8.5 |
| Edge handle, white 50% | | 5.0 |

The contrasts are calculated with the WCAG formula. The norms: 4.5 for text, 3 for icons and controls.

The spacing between Russian letters is +0.2 pt, both languages have the medium weight: thin light text on dark reads worse. Settled words differ from the tail only in colour: a different weight would shift the line.

A previous phrase differs only in tone: the size, the weight and the line breaks are the same.

**Terms** from the list stay in English and are set in bold: white in both the current and the previous phrases, in the tail with the tone of the tail. The default list: `TitronCore/BuiltInTerms.swift`.

**The bar from top to bottom:** Russian phrases with a gap of 12, a gap of 4, the English of the current phrase exactly two lines high, the bottom margin.

**The column from top to bottom:** phrases with a gap of 20, under each one, 4 pt below, its English: whole for the previous ones, two lines for the current one.

The translation stands closer to its original than to the neighbouring phrase. If the original is turned off, the Russian text takes its place.

### Calm text

The only motion in the window: the column rises by a line. A new line always appears at the bottom.

The Russian column is pinned to the bottom of its area. The phrases go one under another, the current one at the bottom. The current one: the last phrase with non-empty Russian text. The number of settled words: `Phrase.settled`.

| Event | What happens | Motion |
|---|---|---|
| A new draft, the same number of lines | the tail is replaced in place instantly. The settled words stay: the start of a line does not depend on the tail. A draft that changes two or more shown words waits until the next draft agrees with it ([measurement](BENCHMARKS.md)) | none |
| A word has settled | its colour changes instantly | none |
| The current phrase got one line longer | the column rises by the height of a line | 200 ms, `easeOut` |
| It got one line shorter | nothing. The height of the current phrase does not decrease while it is current, the bottom line waits empty | none |
| The Russian text of a new phrase arrived | the former phrase gets the tone of a previous one and its real height, the column rises by the height of the new phrase and the gap | 200 ms, `easeOut` |
| The final translation arrived (`translated`) | the text of this phrase changes once, instantly: a cross-fade drew the old and the new words over each other. If the phrase is still current, all words get the tone of settled ones | none |
| A phrase went past the top | it fades in the top 16 pt. The tree holds no more than 16 phrases | together with the column |

In the bar the English text shows the original of the phrase whose English text arrived last. The first two lines fill from top to bottom. From the third line on the bar shows the last two and rises by a line in 150 ms. When the phrase changes, the text is replaced instantly.

**A phrase does not fit.** Nothing is shrunk or cut with an ellipsis. The start of the phrase goes past the top, the last lines are always visible. The minimum window size leaves two Russian lines at the large text size.

**Scrolling back.** Scrolling over the window brings back what went past the top, up to 16 phrases, in both layouts. New words do not move the text while the user looks back. When the pointer leaves the window, the last line returns in 200 ms.

**Reduce Motion** (`accessibilityReduceMotion`): the rises and the return after scrolling back are instant.

**Who is speaking.** No names: they are only in the file. While transcripts are saved and the voice model is on the disk, each phrase has a line 3 pt wide in the left margin, 9 pt from the text, so the text never moves. It is white 22% until the voice is known, then takes its colour in 0.4 s: at the first pause of the speaker, also while the phrase is still being said, if at least 1 s of it is known ([calculation](BENCHMARKS.md)). There is no item for it in the menu. While one voice speaks, the line goes on through the gap between phrases; a break and a new colour mean another person, so the change is seen without the colour too. A phrase always has one colour: of the person who said most of its words, and while it is still being said, of the first one heard in it for 1 s. So the colour may change once, when the phrase ends. In the file such a phrase is split between the people. Eight colours away from the blue of the English, each at least 7:1 on the ground of the window. For VoiceOver the line has the name from the file. Rejected: the name above the phrase, which took the place of a third short phrase in the bar, a line for each phrase, a line with a number, a tinted ground, a line of several colours in one phrase: it could not be read.

**Appearing and silence.** The window appears in 150 ms with the first text and fades in 400 ms after 60 s without new words, or after 5 minutes while something plays, as during a call: this way the other person's question stays visible while the user answers. After that the window is removed from the screen. The next word brings it back with the old phrases; after 10 minutes without words, as in the transcripts, they are gone. The window can be dragged by any point.

**Messages** stand in the same place as the subtitles: at the bottom left. Title semibold `#FFFFFF`, explanation `#A3AEBC`: 14 and 12 pt with small text, 15 and 13 with medium, 19 and 16 with large, `Button` buttons in the `.bordered` style.

## Menu

`MenuBarExtra` with the `.menu` style. The menu bar icon: an 18 pt template drawing made in code (`TrayIcon`), the subtitle window in miniature, with no animation.

| Icon | When |
|---|---|
| filled plate with two lines | the translation is on |
| frame with two lines | stopped, the models are being downloaded or loaded |
| frame with an exclamation mark | the user has to act |

The menu holds what is needed during a call or a video. What is chosen once is in the settings window.

| Item | When | Disabled |
|---|---|---|
| "Downloading models", "Checking files" or "Download interrupted" | a download is running or it failed. The percentage is only in the settings: SwiftUI makes an open menu anew with every change of what it shows | always |
| status line, with a second line of detail under it | only when it tells something new: starting, "No sound", an error, saving the transcript. Whether the translation is on or not is seen from the next item | always |
| "Allow Audio Recording" | no sound or no access, see "App states" | |
| "Allow Microphone" | the user's words are saved, but there is no access to the microphone | |
| "Turn On Translation" or "Turn Off Translation". ⌃⌘M, works in any app | always. Without the models the menu item opens the settings with the download | while the models are being loaded into memory |
| "⌃⌘M is taken by another app" | another program has registered the keys for itself alone. If it only shares them, both get the press, and macOS does not tell | always |
| "Audio Source". Inside: the line "Untick an app to leave it out" and the open apps with icons, a tick means Titron hears the app | always | |
| "Subtitles". Inside: "Bar" and "Column" with a drawing and a check mark, the text size and "English Text" | always | |
| "Save Transcripts", a tick | always. Turned on in the middle of a conversation, it also saves the finished phrases that are still in the window ([ARCHITECTURE.md](ARCHITECTURE.md)) | |
| "Open Transcripts Folder" | saving is on or the `~/Titron` folder exists | |
| "Update Available…" | a new version was found and not skipped. A check in the background opens no window: it could cover a call | |
| "Settings…" ⌘, | always | |
| "Quit Titron" ⌘Q | always | |

- **A system menu, not a panel.** The [HIG](https://developer.apple.com/design/human-interface-guidelines/the-menu-bar) advises showing a menu on a click on the icon, and the same menu opens with a right click on the subtitles. That is why the subtitle layout stayed in the menu.
- **The items have no icons**, except the apps in the list of audio sources and the two window layouts, where the drawing is the same as on the window itself: the [HIG since June 2026](https://developer.apple.com/design/human-interface-guidelines/menus) asks to use them rarely.
- **A tick, not a switch.** In a system menu a `Toggle` is a tick; the sliding switch exists only in windows. An unticked app stays in the list after it quits and stays unticked until the user ticks it. A new app is heard. The change is applied with a gap of 0.1 s, the subtitles stay on the screen.
- **There is no "One App Only".** Removed 25.12.2026 by the user as a complication: two ways to say the same thing in one menu.
- **Titron does not ask which of two sounding apps to leave out**. A notification and a paused player also count as sounding, and the second sound mostly comes in the middle of a call, when there is no time to answer. Music apps are not left out by themselves: an audiobook may play there.
- **The submenus are built from `Toggle`.** `Picker` and `Section` put a separator at the edge of a submenu.

macOS hides the icons that did not fit in the menu bar. That is why the same menu opens with a right click on the subtitles, and launching Titron again turns the translation on.

The choice is stored in `UserDefaults` (`leftOut`, `translator`, `savesText`, `savesMyWords`, `showsOriginal`, `textSize`, `captionLayout`) and is applied at once. A change of the model restarts the translation by itself.

## Settings window

`Window("Titron Settings", id: "settings")`, width 540 pt, one screen with no tabs, a `Form` in the `.grouped` style. It is as high as its content, and scrolls when the screen is lower. The `Settings` scene was not used: according to [Steinberger's article](https://steipete.me/posts/2025/showing-settings-from-macos-menu-bar-items/) it opens unreliably from an app with no Dock icon.

**"Translation":** "More Accurate" and "Lighter" with the cost of the choice and the mark "recommended for this Mac", under them "Speech Recognition", which is always required, and "Telling Voices Apart", which shows who is speaking: the translation does not wait for it. The recommendation: "More Accurate" from 16 GB of memory, "Lighter" below that; it is also what is selected at the first launch. The numbers are from the [benchmarks](BENCHMARKS.md), Macs with 8 and 16 GB were not tested.

| Model state | Line | Button |
|---|---|---|
| running or ready | "In use, 5.1 GB on disk" | none |
| extra | "Not in use, 3.2 GB on disk" | "Delete…" with a confirmation |
| partly downloaded and not selected | "Downloaded 1.1 of 3.2 GB" | "Delete…" |
| not downloaded | "Not downloaded, 3.2 GB". Selecting it starts the download at once | "Download" in the row "All Models", if selected |
| download | "Downloading, 1.1 of 3.2 GB. All models in about 12 min" and a progress bar, then "Checking files" | "Pause" |
| failure | the reason in red. After a lost connection the download goes on by itself; a damaged file is deleted, and the button downloads it anew | "Try Again" |

The progress bar, the button and the failure reason stand at the model that is being downloaded: first the speech recognition, then the translator, then the voices. A size below 1 GB is shown with hundredths: "0.22 of 0.27 GB". The time left follows the speed of the last 30 s, is for all the models together and is absent in the first 5 s.

While the selected model is being downloaded, the translation runs on the former one, also after it is turned off and on or Titron is opened again, and switches to the new one by itself. These cannot be deleted: the speech recognition, the voices, the selected model, the model in memory, and the last working one until the new one is downloaded.

**"Terms":** "Words Kept in English", how many of them are in the list, and the "Edit" button. It opens a 440 × 520 pt sheet that says the list does not help the speech recognition, with one text field: the whole list, one term per line, so that it can be copied to a chat and pasted back. Commas also separate terms; bullets, numbers and quotes around a term are dropped. "Save" takes the text as the whole list: a built-in term that is not in it is removed. "Restore Built-In Terms" adds the missing ones to the text. A term: from 3 to 40 characters, no more than 5 words, letters, digits and `. + # / & - _`, because it goes into the request to the translator. While something does not fit, nothing is saved, and the wrong terms are named in red. The changes take effect from the next phrase and are stored in `termsAdded` and `termsRemoved`.

**"Transcripts":** "Save to File", "Include My Words" (disabled without the first), a line about the unavailable microphone with a button, the folder with the "Show in Finder" button.

**"Updates":** the switch "Check Automatically", the version and the button "Check Now". The switch shows the answer to the question of Sparkle at the second launch. The windows of the update itself are the standard ones of Sparkle ([ADR 10](adr/0010-sparkle-updates.md)).

## Interface language

Russian and English, chosen by macOS. An exception for one app is set in "System Settings → General → Language & Region → Applications", so Titron has no item for it. With other system languages the interface is English. The subtitles are always Russian.

The texts in the code are English, and they are also the keys. The translation: `Packages/Titron/Localization/ru.lproj`. `scripts/check_strings.sh` finds untranslated and unused texts. Each state is a whole sentence: the translation cannot be assembled from pieces. The labels in the transcript file are in the interface language too: "Me", "Other Person" and "Voice 1", with the Russian text in ru.lproj.

## First launch

There is no separate window. While there are no models, the settings window opens at launch. Its first section tells what Titron does, that the translation starts by itself after the download, and shows the icon to look for in the menu bar; it is gone when the translator is on the disk. Below it the recommended translator is selected, the row "All Models" tells how much is left to download and has the "Download" button, the number follows the choice. Under the "Translation" section there is a caption: "Audio is processed on this Mac and is never sent anywhere. The models are downloaded once, after that no internet is needed."

Before the first model is downloaded, choosing a translator does not start the download; later it starts at once. The progress bar, "Pause", "Try Again" and the error texts are the same as at the model line in the settings. Free space: `volumeAvailableCapacityForImportantUsageKey`. Closing the window does not stop the download.

When the models are downloaded, the translation turns on by itself, as at every launch, and at this moment macOS asks for the audio recording permission. A denied access is visible in the subtitle window (the "App states" section): the app cannot read the permission status, so there is no "Access allowed" line.

## App states

| State | When | Icon | Menu line | Subtitle window | Way out |
|---|---|---|---|---|---|
| no models | nothing to translate with | outline | empty | hidden | "Turn On Translation" opens the settings with the download |
| download | it is running or failed | outline | "Downloading models", then "Checking files"; on failure "Download interrupted" and an exclamation mark | hidden or the former translation | wait or "Pause" |
| loading | the models are being read into memory | outline | "Starting translation" | "Starting translation", a small `ProgressView` | by itself |
| translating | the translation is on | filled | empty; when saving, "Saving transcript", "Saving transcript and your words" or "Saving transcript without your words: no microphone access" or "…: the microphone does not work", then Titron tries again every 10 s. A write error: "The transcript is not saved: can’t write the file" and an exclamation mark | two lines, see below: "Waiting for sound from apps", from the first sound "Listening to apps", from the first words the subtitles | "Turn Off Translation" |
| no sound | something has been playing for 15 s, the volume is exactly 0 and there has been no sound yet | exclamation mark | "No sound" | two lines, see below: "No sound from apps", then "Already playing? Allow access to sound." (with an unticked app: "Already playing? Tick the app in Audio Source or allow access to sound.") and the "Open Settings" button. | by itself at the first sound |
| no access | `CaptureError`, `AudioHardwareError` | exclamation mark | "Can’t connect to the sound of the Mac" | the same title and "Click Try Again. If that doesn’t help, check that Titron is on under System Audio Recording Only." The "Open Settings" and "Try Again" buttons | "Try Again" |
| failed | the models did not start | exclamation mark | "Can’t start the translation" | the same title, "The speech recognition or translation model failed. Click Try Again. If that doesn’t help, choose the other translation in Titron’s settings." The "Try Again" button | "Try Again" |
| stopped | the user stopped it | outline | empty | "Translation is off" for 2 s, then it fades | "Turn On Translation" |

**Two lines about the sound.** Until the first words the window shows where the sound comes from, so that nobody starts to talk to it. A speaker (`speaker.wave.3.fill`) stands beside the title, and its waves follow the loudness of the Mac. While Titron waits, the waves run one after another, with "Reduce Motion" they stand still. Under it are a crossed-out microphone and "Your voice is not translated". The text does not say that the microphone is off: during a call Titron may save the user's words. Without words the window fades after a minute.

A failed translation of one phrase is not shown: the last draft remains. The messages about no access and a failure do not fade with time; the one about no sound fades together with the window after a minute but stays in the menu while something plays.

## Accessibility

- **VoiceOver.** The subtitle window: the "Titron Subtitles" group, each phrase is static text. Updates are not announced, so as not to interrupt the sound of the call. Messages with a button are announced once (`AccessibilityNotification.Announcement`). The menu bar icon: "Titron" and the status line.
- **Keyboard.** All actions are in the menu. The subtitle window cannot be moved with the keyboard.
- **Increase Contrast.** Background `#000000` 100%, tones `#FFFFFF`, `#E1E6EC`, `#C8D1DC`, English `#B9DDF8`, the icon and the handle are brighter.
- **Reduce Transparency.** Background `#121820` 100%.

## Not in this version

- **Postponed:** changing the hot key.
- **Rejected:** a shortened translation (it can lose a condition or a negation), seven modes, Inter, a settings file, buttons over the subtitle text, background blur.

## What was taken from research

| Source | Finding | Use |
|---|---|---|
| [Liao, Kruger, Doherty, 2020](https://www.jostrans.org/article/download/8244/8067?inline=1), 20 participants | of two languages the viewer chooses one as the main one | Russian is larger and brighter, the original can be turned off |
| [Kruger et al., subtitle speed](https://www.cambridge.org/core/journals/applied-psycholinguistics/article/abs/why-subtitle-speed-matters-evidence-from-word-skipping-and-rereading/A7DB0CBF5910353143738CF9C1721317), the abstract was read | at 20 and 28 characters per second comprehension is worse than at 12 | the previous phrase stays on the screen |
| [Netflix rules for Russian](https://partnerhelp.netflixstudios.com/hc/en-us/articles/215346638-Russian-Timed-Text-Style-Guide) | up to 17 characters per second, 42 characters per line | window width of about 45 characters |
| [Google, stability of live captions](https://research.google/pubs/modeling-and-improving-text-stability-in-live-captions/), 123 participants | flicker is linked to the viewers' rating | two tones of the draft, the text moves only upward |

## Checked on 24.12.2026, macOS 27.3

- A podcast recording, 26 s, 767 frames of the window: the text rose 10 times, each time by a line or a phrase in 0.2 s, and never moved down.
- The Titron window over a full-screen test app: it is visible, the input stays with the app under it. The window is marked as closed to capture; in the test ScreenCaptureKit did not capture it.
- The two window layouts, in an invisible window of a test app with the same code: the size limits, large text in the 480 × 160 bar, the bar returning to its position, a click on the icon while the app is inactive.
- The right-click menu, stopping, the hidden original, launching again, the message after 15 s of silence.
- The two lines about the sound, 25.12.2026, pictures of the app's own window: waiting, 15 s without sound, a system sound playing, the switch to the subtitles on synthesized English speech. With "Reduce Motion" forced in a temporary build the waves stand still; the system setting itself was not switched.

`-captured YES` allows capturing the window; it is needed for screenshots and checks.

## Not checked

- Zoom, Teams, Safari and Chrome in full screen; screen sharing in them.
- The two window layouts in the app itself on the screen: resizing with the mouse with the wide grab zone, the cursors, the handle, a layout switch during speech.
- A second monitor, VoiceOver by ear, "Increase Contrast", "Reduce Transparency", "Reduce Motion".
- Denied audio access: the 15 s threshold was chosen without a measurement, the link to the settings section was not opened.
- A download with no network, a damaged file and the whole first launch to the end on a clean Mac.
- The 5 minutes until the fade on a real call.
- The short menu and the settings window on the screen: the set of items, both languages and the look of the window were checked in a copy of the app without showing it on the screen. "Settings…", ⌘, and deletion through the confirmation were not clicked.
