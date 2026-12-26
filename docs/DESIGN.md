# Interface

The code: `Captions.swift`, `CaptionPanel.swift`, `TitronApp.swift` (the menu), `Settings.swift`, `AboutView.swift`, `Updates.swift`, `ModelDownload.swift` and `Session.swift` in `Packages/Titron/Sources/Titron`. There is no Dock icon (`LSUIElement`); the font and the controls are the system ones.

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
| Text width in the bar | no more than 34 times the size of the translation font, centered |
| Right click | the same menu as in the menu bar |

Only the user changes the size of the window. Until 25.12.2026 the column began low and grew upward with the text: the window that rose with every phrase drew the eye.

**Layout icon.** An 18 pt drawing shows the layout the window will switch to. Its center is 20 pt from the top and right edges, the click area is a 28 pt circle. White 70%, under the pointer 100% and a 26 pt circle (white 14%, 26% when pressed). It appears in 0.15 s, fades 0.6 s after the pointer leaves, and is hidden during resizing. Its name for VoiceOver is "Show as Column" or "Show as Bar". It has no tooltip: macOS draws one in a window of its own, and the other side sees it during screen sharing. The inset inside the drawing moves in 0.26 s.

**Layout switch.** The window fades out in 0.12 s and fades in in 0.12 s at the saved position of the other layout. With "Reduce Motion" it switches at once.

**Edge handle.** White, 3 pt thick, 5 pt from the edge. Pointer nearby: 36 pt, 50%. The window is being resized: 56 pt, 95%. In a corner there is an arc instead.

**The edge is grabbed** in a strip 12 pt inward from the border, 28 pt at a corner. The system grab zone is narrow, and window dragging started right past it.

**Cursor** per the [HIG](https://developer.apple.com/design/human-interface-guidelines/pointing-devices): resize arrows at the edge, an open hand over the rest of the window, a closed hand while dragging, the regular arrow over the icon and the buttons. macOS does not let an inactive app change the cursor, so Titron turns on `SetsCursorInBackground`, an undocumented system call. If it disappears, the regular cursor remains.

**Text.** `Font.system(size:weight:)`, left aligned, wrapped by words, with no hyphenation inside a word and no line fitting.

| Size | Translation | English |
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

The spacing between the letters of the translation is +0.2 pt, both texts have the medium weight: thin light text on dark reads worse. Settled words differ from the tail only in colour: a different weight would shift the line.

A previous phrase differs only in tone: the size, the weight and the line breaks are the same.

**Terms** from the list stay in English and look like the words around them. The default list: `TitronCore/BuiltInTerms.swift`.

**The bar from top to bottom:** translated phrases with a gap of 12, a gap of 4, the English of the current phrase exactly two lines high, the bottom margin.

**The column from top to bottom:** phrases with a gap of 20, under each one, 4 pt below, its English: whole for the previous ones, two lines for the current one.

The translation stands closer to its original than to the neighbouring phrase. If the original is turned off, the translation takes its place.

### Calm text

The only motion in the window: the column rises by a line. A new line always appears at the bottom.

The column of translations is pinned to the bottom of its area. The phrases go one under another, the current one at the bottom. The current one: the last phrase with a non-empty translation. The number of settled words: `Phrase.settled`.

| Event | What happens | Motion |
|---|---|---|
| A new draft, the same number of lines | the tail is replaced in place instantly. The settled words stay: the start of a line does not depend on the tail. A draft that changes two or more shown words waits until the next draft agrees with it ([measurement](BENCHMARKS.md)) | none |
| A word has settled | its colour changes instantly | none |
| The current phrase got one line longer | the column rises by the height of a line | 200 ms, `easeOut` |
| It got one line shorter | nothing. The height of the current phrase does not decrease while it is current, the bottom line waits empty | none |
| The translation of a new phrase arrived | the former phrase gets the tone of a previous one and its real height, the column rises by the height of the new phrase and the gap | 200 ms, `easeOut` |
| The final translation arrived (`translated`) | the text of this phrase changes once, instantly: a cross-fade drew the old and the new words over each other. If the phrase is still current, all words get the tone of settled ones | none |
| A phrase went past the top | it fades in the top 16 pt. The tree holds no more than 16 phrases | together with the column |

In the bar the English text shows the original of the phrase whose English text arrived last. The first two lines fill from top to bottom. From the third line on the bar shows the last two and rises by a line in 150 ms. When the phrase changes, the text is replaced instantly.

**A phrase does not fit.** Nothing is shrunk or cut with an ellipsis. The start of the phrase goes past the top, the last lines are always visible. The minimum window size leaves two lines of the translation at the large text size.

**Scrolling back.** Scrolling over the window brings back what went past the top, up to 16 phrases, in both layouts. New words do not move the text while the user looks back. When the pointer leaves the window, the last line returns in 200 ms.

**Reduce Motion** (`accessibilityReduceMotion`): the rises and the return after scrolling back are instant.

**Who is speaking.** No names: they are only in the file. While transcripts are saved and the voice model is on the disk, each phrase has a line 3 pt wide in the left margin, 9 pt from the text, so the text never moves. Its place is empty until the voice is known, then its colour appears in 0.4 s: at the first pause of the speaker, also while the phrase is still being said, if at least 1 s of it is known ([calculation](BENCHMARKS.md)). There is no item for it in the menu. While one voice speaks, the line goes on through the gap between phrases; a break and a new colour mean another person, so the change is seen without the colour too. A phrase always has one colour: of the person who said most of its words, and while it is still being said, of the first one heard in it for 1 s. So the colour may change once, when the phrase ends. In the file such a phrase is split between the people. Eight colours away from the blue of the English, at 60% over the ground so that they do not draw the eye from the text: each at least 3.4:1, the norm is 3 (calculated). With "Increase Contrast" they are at 100%. The colour is mixed with the ground, because the lines of one person overlap and transparent ones would show the seams. For VoiceOver the line has the name from the file. Rejected: the name above the phrase, which took the place of a third short phrase in the bar, a line for each phrase, a line with a number, a tinted ground, a line of several colours in one phrase: it could not be read.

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
| "About Titron", a separator under it | always | |
| "Settings…" with a gear, ⌘, | always | |
| "Update to 0.4.0…" with an arrow | a newer version was found, also after a restart. Opens the window About Titron and starts the download. A check in the background opens no window: it could cover a call | |
| "Download Models…", "Downloading Models…", "Checking Files…" or "Download Interrupted…" | not everything wanted is on the disk. Opens the settings. The percentage is only there: SwiftUI makes an open menu anew with every change of what it shows | |
| "Allow Audio Recording" | no sound or no access, see "App states" | |
| "Allow Microphone", under it "Your words are not saved" | the user's words are saved, but there is no access to the microphone | |
| "Your words are not saved", under it "The microphone does not work" | the microphone fails, Titron tries again every 10 s | always |
| "The transcript is not saved", under it "Can’t write the file. Open the folder" | the disk did not take an entry | |
| "Turn On Translation", "Turn Off Translation" or "Try Again" after a failure. ⌃⌘M, works in any app | there is something to translate with | while the models are being loaded into memory |
| "Sound from Apps". Inside: the open apps with icons, a tick means Titron hears the app | always | |
| "Subtitles". Inside: "Bar" and "Column" with a drawing and a check mark, the text size and "English Text" | always | |
| "Save Transcripts", a tick | always. Turned on in the middle of a conversation, it also saves the finished phrases that are still in the window ([ARCHITECTURE.md](ARCHITECTURE.md)) | |
| "Open Transcripts Folder" | saving is on or the `~/Titron` folder exists | |
| "Quit Titron" ⌘Q | always | |

- **One line for a problem and its way out.** The title is the action, the reason stands under it. What goes well is not told: whether the translation is on is seen from its item. If another program has registered ⌃⌘M for itself alone, that stands under the item of the translation; if it only shares the keys, both get the press, and macOS does not tell.
- **A system menu, not a panel.** The [HIG](https://developer.apple.com/design/human-interface-guidelines/the-menu-bar) advises showing a menu on a click on the icon, and the same menu opens with a right click on the subtitles. That is why the subtitle layout stayed in the menu.
- **The items have no icons**, except the settings with the update, as the user asked, the apps in the list of apps and the two window layouts, where the drawing is the same as on the window itself: the [HIG since June 2026](https://developer.apple.com/design/human-interface-guidelines/menus) asks to use them rarely.
- **A tick, not a switch.** In a system menu a `Toggle` is a tick; the sliding switch exists only in windows. An unticked app stays in the list after it quits and stays unticked until the user ticks it. A new app is heard. The change is applied with a gap of 0.1 s, the subtitles stay on the screen.
- **There is no "One App Only".** Removed 25.12.2026 by the user as a complication: two ways to say the same thing in one menu.
- **Titron does not ask which of two sounding apps to leave out**. A notification and a paused player also count as sounding, and the second sound mostly comes in the middle of a call, when there is no time to answer. Music apps are not left out by themselves: an audiobook may play there.
- **The submenus are built from `Toggle`.** `Picker` and `Section` put a separator at the edge of a submenu.

macOS hides the icons that did not fit in the menu bar. That is why the same menu opens with a right click on the subtitles, and launching Titron again turns the translation on.

The choice is stored in `UserDefaults` (`leftOut`, `language`, `translator`, `savesText`, `savesMyWords`, `showsOriginal`, `textSize`, `captionLayout`) and is applied at once. A change of the model restarts the translation by itself.

## Settings window

`Window("Titron Settings", id: "settings")`, width 540 pt, one screen with no tabs, a `Form` in the `.grouped` style. It is as high as its content, and scrolls when the screen is lower. The `Settings` scene was not used: according to [Steinberger's article](https://steipete.me/posts/2025/showing-settings-from-macos-menu-bar-items/) it opens unreliably from an app with no Dock icon.

**"Translation"** begins with "Translation Language", a menu of the three languages, each named in itself: "Español", "Português (Brasil)". How the first choice is made: [ARCHITECTURE.md](ARCHITECTURE.md). It is never disabled, also during a download, and a change is applied at once, the translation starts again without loading the models. The place was picked by the user from three on 27.12.2026: an item in the menu would be one more for everybody, and a button on the subtitles takes clicks while the window is dragged.

Under it "More Accurate" and "Lighter", each with the name of its model, which the user wants to know before the download, the cost of the choice and the mark "recommended for this Mac". The recommendation: "More Accurate" from 16 GB of memory, "Lighter" below that; it is also what is selected at the first launch. The numbers are from the [benchmarks](BENCHMARKS.md), Macs with 8 and 16 GB were not tested. Only a translator that can be switched to at once has a radio button, and the button is on at the one that works now. A click on the other row does nothing.

| The other translator on the disk | Line | Buttons |
|---|---|---|
| nothing | none | "Download 3.2 GB" |
| being downloaded | "Downloading, 1.1 of 3.2 GB, about 7 min left. The translation switches by itself." and a progress bar | "Pause" |
| being checked | "Checking files" | none |
| a part | "Downloaded 1.1 of 3.2 GB" | "Delete…", "Continue" |
| the download failed | the reason in red. After a lost connection the download goes on by itself; a damaged file is deleted, and the button downloads it anew | "Try Again" with "Delete…", or with "Cancel" when nothing is on the disk |
| all | none, a radio button | "Delete…" with a confirmation |

A size below 1 GB is shown with hundredths: "0.22 of 0.27 GB". The time left follows the speed of the last 30 s and is absent in the first 5 s.

**The rule of the choice.** While the other translator is downloaded, the former one works, also after the translation is turned off and on or Titron is opened again, and the switch happens by itself. The stored choice differs from the working translator only while that download runs or has failed. "Pause", "Cancel" and "Delete…" return it, and so does a launch without a running download: 0.2.0 left such a choice after "Pause". The working translator and the one in memory cannot be deleted. A translator can be chosen while the translation starts: it is applied after the start, so the window says "Starting translation" twice. Checked on 26.12.2026 by six choices during the start.

When only the voices are missing, for example after an update, the row "Download Models" of the first launch stands under the translators.

**"Keep in English"** in the same section: how many words are in the list, two examples, and the "Edit…" button. It opens a 440 × 520 pt sheet that says the list does not help Titron hear the words, with one text field: the whole list, one term per line, so that it can be copied to a chat and pasted back. Commas also separate terms; bullets, numbers and quotes around a term are dropped. "Save" takes the text as the whole list: a built-in term that is not in it is removed. "Restore Built-In Terms" is seen only while a built-in one is missing and adds the missing ones to the text. A term: from 3 to 40 characters, no more than 5 words, letters, digits and `. + # / & - _`, because it goes into the request to the translator. While something does not fit, nothing is saved, and the wrong terms are named in red. The changes take effect from the next phrase and are stored in `termsAdded` and `termsRemoved`.

**"Transcripts":** "Save to File" with the folder, "Include Your Words" (disabled without the first), a line about the unavailable microphone with a button. The menu opens the folder.

## About Titron

`Window("About Titron", id: "about")`, width 300 pt, without a title on the screen. From the top: the icon, the name, what the app does, the version, the update, the links, the author and the licence. Esc and ⌘W close it.

**The update goes on in this window**, as in Chrome: no window of Sparkle appears. Opening the window from the menu starts a check, so there is no button for it.

| State | What stands under the version |
|---|---|
| checking | "Checking for updates…" |
| no newer version | "Titron is up to date" with a green check mark |
| found | "Update to 0.4.0". Nothing is downloaded before the click |
| downloading | a progress bar, "Downloading, 45%", "Cancel" |
| unpacking | "Preparing the update…" |
| downloaded | "Restart Titron". Without the click the update is installed when Titron quits |
| the check or the update failed | "Couldn’t check for updates" or "Couldn’t update Titron", "Try Again" |
| Titron runs from the disk image | "To update, move Titron to the Applications folder and open it from there" |

This place always has one height, so the links do not jump. A closed window does not stop the download.

**The links:** "What’s New", "Source Code", "Report a Problem", "Privacy", "Third-Party Licences", and the licence of Titron under the name of the author. "What’s New" and "Privacy" open the pages of the running version, because the newest ones tell of what it does not have; with a found version the first one is "What’s New in 0.4.0". Both licences are files inside the app and open without a network.

## Interface language

English, Russian, Spanish and Brazilian Portuguese, chosen by macOS. An exception for one app is set in "System Settings → General → Language & Region → Applications", so Titron has no item for it. With other system languages the interface is English. The language of the subtitles is another choice, in the settings.

Spanish is one neutral text for Spain and Latin America, with «tú»; where macOS uses different words in the two, the text avoids both or takes the one everybody understands. Portuguese is Brazilian, with «você»; as in macOS, the main words of menu items and buttons begin with capitals. Both were written by Claude Opus and checked in two rounds by Claude Fable, not by a native speaker.

The texts in the code are English, and they are also the keys. The translations: `Packages/Titron/Localization/*.lproj`. `scripts/check_strings.sh` finds untranslated and unused texts and lost placeholders in each. Each state is a whole sentence: the translation cannot be assembled from pieces. The labels in the transcript file are in the interface language too: "Me", "Other Person" and "Voice 1".

## First launch

There is no separate window. While there is nothing to translate with, the settings window opens at launch and has only what leads to the first subtitles: what Titron does, the language of the translation, already chosen, the two translators with radio buttons, one row "Download Models" for all the models and a caption about the permission and the icon in the menu bar. Terms, transcripts and the version appear with the first translation.

| State | Row | Button |
|---|---|---|
| not started | "Download Models", "5.6 GB, once: the translation, GigaAM v4 for speech recognition, Nemotron 3 to tell voices apart". The size follows the choice | "Download" |
| paused | "Download Models", "4.5 GB left" | "Download" |
| running | "Downloading Models", "1.1 of 5.6 GB, about 12 min left" and a progress bar | "Pause" |
| checking | "Checking files" | none |
| failed | "Downloading Models" and the reason in red | "Try Again" |

Choosing a translator does not start the download; during it the download goes over to the other model. Free space: `volumeAvailableCapacityForImportantUsageKey`. Closing the window does not stop the download.

When the translator and the speech recognition are on the disk, the translation turns on by itself, as at every launch, without waiting for the voices, and at this moment macOS asks for the audio recording permission. A denied access is visible in the subtitle window (the "App states" section): the app cannot read the permission status, so there is no "Access allowed" line.

## App states

| State | When | Icon | Menu | Subtitle window |
|---|---|---|---|---|
| no models | nothing to translate with | outline | "Download Models…", no item for the translation | hidden |
| download | it is running or failed | outline, with an exclamation mark after a failure | "Downloading Models…", "Checking Files…" or "Download Interrupted…" | hidden or the former translation |
| loading | the models are being read into memory | outline | "Turn On Translation", under it "Starting translation" | "Starting translation", a small `ProgressView` |
| translating | the translation is on | filled, with an exclamation mark when the transcript cannot be written | "Turn Off Translation" and what of the transcript is not saved | the first message, see below, then the subtitles |
| no sound | something has been playing for 15 s, the volume is exactly 0 and there has been no sound yet | exclamation mark | "Allow Audio Recording", under it "Titron can’t hear the apps" | "Titron can’t hear the apps", "If something is playing, allow audio recording." (with an unticked app: "… or tick the app in Sound from Apps.") and "Allow Audio Recording". Goes by itself at the first sound |
| no access | `CaptureError`, `AudioHardwareError` | exclamation mark | "Allow Audio Recording", under it "Can’t connect to the sound of the Mac" | the same reason, "If trying again doesn’t help, turn on Titron under System Audio Recording Only.", "Try Again" and "Allow Audio Recording" |
| failed | the models did not start | exclamation mark | "Try Again", under it "Can’t start the translation" | the same reason, "If trying again doesn’t help, choose the other translation.", "Try Again" and "Titron Settings" |
| stopped | the user stopped it | outline | "Turn On Translation" | "Translation is off" for 2 s, then it fades |

**The first message.** Until the first words the window says "Waiting for English speech" and under it "Your voice is not translated", so that nobody starts to talk to it. A speaker (`speaker.wave.3.fill`) stands beside the title. Its waves run one after another until the first sound, with "Reduce Motion" they stand still, then they follow the loudness of the Mac. The text does not say that the microphone is off: during a call Titron may save the user's words. Without words the window fades after a minute.

A failed translation of one phrase is not shown: the last draft remains. The messages about no access and a failure do not fade with time; the one about no sound fades together with the window after a minute but stays in the menu while something plays.

## Accessibility

- **VoiceOver.** The subtitle window: the "Titron Subtitles" group, each phrase is static text. Updates are not announced, so as not to interrupt the sound of the call. Messages with a button are announced once (`AccessibilityNotification.Announcement`). The menu bar icon: "Titron", the state of the translation and what of the transcript is not saved.
- **Keyboard.** All actions are in the menu. The subtitle window cannot be moved with the keyboard.
- **Increase Contrast.** Background `#000000` 100%, tones `#FFFFFF`, `#E1E6EC`, `#C8D1DC`, English `#B9DDF8`, the icon and the handle are brighter.
- **Reduce Transparency.** Background `#121820` 100%.

## Not in this version

- **Postponed:** changing the hot key.
- **Rejected:** a shortened translation (it can lose a condition or a negation), seven modes, Inter, a settings file, buttons over the subtitle text, background blur.

## What was taken from research

| Source | Finding | Use |
|---|---|---|
| [Liao, Kruger, Doherty, 2020](https://www.jostrans.org/article/download/8244/8067?inline=1), 20 participants | of two languages the viewer chooses one as the main one | the translation is larger and brighter, the original can be turned off |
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
- "Settings…" and "Quit Titron" by their keys, "Your words are not saved" with a broken microphone, the message about the denied access itself: it was made with a program that has no sound.
