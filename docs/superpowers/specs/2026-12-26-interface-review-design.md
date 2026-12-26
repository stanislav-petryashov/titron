# A shorter and clearer interface

Status: approved by the user, 26.12.2026. The size: a project. Target version: 0.3.0.

On 26.12.2026 the user asked for a review of every element: is it needed, can it be simpler or go, is it clear. 73 elements on 11 screens were judged by Opus and by Fable, the user decided. The approved pictures and the Russian texts are on the user's disk, outside git, because the repository has no Cyrillic: `.superpowers/brainstorm/15356-1798279302/content/ui-final.html` and `texts-ru.md` in the folder above it. Where this document and the pictures differ, this document wins.

## Goals

- Each screen shows only what helps to choose, act, understand a state or fix a problem.
- One action has one name everywhere. A name says what will happen.
- A problem and its way out are one line.
- The first launch has one thing to do: download.

**Non-goals.** New settings, a search in the terms, a choice of hot keys, a dot on the menu bar icon, notifications of macOS, a download of a model without switching to it, a new look of the windows of Sparkle. Considered on 26.12.2026 and rejected: buttons for the text size on the subtitle window (the size is chosen once, and each button takes clicks while the window is dragged), a switch "Open at Login" (every launch turns the translation on and loads 5.9 GB; macOS has its own list of login items), an arrow in the DMG window, a settings window that closes by itself.

**A failure is** a call cut into two files, a phrase saved although the user had turned saving off, a second model downloaded by a stray click, a menu that hides "Turn Off Translation" while the translation works, or a window over a call.

## Constraints

The rules of [AGENTS.md](../../../AGENTS.md). The controls are the system ones, no new dependency. An open menu is made anew with every change of what it shows, so nothing in it may change by itself often: no percentages, no list of what plays now.

## Approaches

1. **One version, three parts, a commit for each. Picked by the user.** The interface, the README and the pictures change once. The version waits for the last part; if the third part fails on a real call, its commit is left out.
2. **Two versions, the saving in the second.** The new look comes sooner, with two releases and two checks of the update.

## Part 1. Menu, subtitle window, term sheet

### Menu

Order: "About Titron", a separator, "Settings…" with a gear and "Update to 0.4.0…", a separator (all three moved to the top by the user on 26.12.2026), problem lines, the translation, a separator, "Sound from Apps" and "Subtitles", a separator, "Save Transcripts" and "Open Transcripts Folder", a separator, "Quit Titron".

- "Saving transcript" and "Saving transcript and your words" go: the tick says it. The label of the menu bar icon for VoiceOver keeps the state and the problem, without the two lines about saving.
- A problem is one item: the action, and under it the reason as a second `Text`, as the status line does now.

| State | Item | Reason under it | Click | The item of the translation |
|---|---|---|---|---|
| no usable models, no download | Download Models… | | settings | absent |
| no usable models, download | Downloading Models…, then Checking Files… | | settings | absent |
| no usable models, download failed | Download Interrupted… | | settings | absent |
| usable models, a download runs or failed, or the voices are missing | the same three items | | settings | present |
| no sound | Allow Audio Recording | Titron can’t hear the apps | macOS settings | present |
| no access | Allow Audio Recording | Can’t connect to the sound of the Mac | macOS settings | present |
| failed | Try Again | Can’t start the translation | start | this item replaces it and has the hot key |
| loading | Turn On Translation, disabled | Starting translation | | is this item |
| no microphone access | Allow Microphone | Your words are not saved | macOS settings | present |
| the microphone fails | Your words are not saved, disabled | The microphone does not work | | present |
| the file cannot be written | The transcript is not saved | Can’t write the file. Open the folder | the folder | present |
| the hot key is taken | the item of the translation, on or off | ⌃⌘M is taken by another app | | is this item |

When "loading" and "the hot key is taken" meet, the reason is "Starting translation". The two lines about the microphone and the one about the file are seen only while the translation works and there is sound, as now. Several problems stand one under another in the order of the table. The hot key without models does nothing, as now.

- "Audio Source" becomes "Sound from Apps". The line "Untick an app to leave it out" goes. The list stays complete: running apps with a Dock icon and the unticked ones.
- The submenu "Subtitles" does not change, its header "Text Size" stays.

### Subtitle window

- Terms have the weight and the colour of the words around them, in the current phrase too. The list of terms goes on working in the translator. This cancels the bold of 24.12.2026.
- The line of the voice appears only when the voice is known, in its colour, with the same fade of 0.4 s. The grey line goes. The text does not move.
- The edge handle has two states, at rest and pulled. The long one at the limit goes, together with `isAtLimit`.

### Messages in the window

| When | Title | Detail | Buttons |
|---|---|---|---|
| no words yet, with or without sound | Waiting for English speech | Your voice is not translated | |
| 15 s of silence while something plays | Titron can’t hear the apps | If something is playing, allow audio recording. | Allow Audio Recording |
| the same, some app is unticked | the same | If something is playing, allow audio recording or tick the app in Sound from Apps. | Allow Audio Recording |
| no access | Can’t connect to the sound of the Mac | If trying again doesn’t help, turn on Titron under System Audio Recording Only. | Try Again, Allow Audio Recording |
| failed | Can’t start the translation | If trying again doesn’t help, choose the other translation. | Try Again, Titron Settings |
| loading | Starting translation | | |
| turned off, 2 s | Translation is off | | |

- The first message keeps the speaker with its waves: they run while there was no sound, then follow the loudness. The crossed-out microphone goes, because with "Include Your Words" the microphone is on in a call. This cancels the picture of 25.12.2026.
- The messages with a button have no speaker and no line about the user's voice. They look like the two messages of an error today, in both layouts.
- "Choose the other translation" is said also when the other one is not on the disk: the settings offer to download it.
- "Titron Settings" opens the settings window. The panel belongs to an app that is not active, so check on the screen that the window comes to the front; the same for "Settings…" in the menu of a right click.

### Term sheet

- It gets a title, "Keep in English". The first sentence of the caption goes, the rest is one paragraph: "One per line, or separated by commas. The list does not help Titron hear the words."
- "Restore Built-In Terms" is seen only while the text in the field lacks a built-in term. What it does is the same.

## Part 2. Settings, first launch, download, updates

### First launch: no usable models

The window has only: a line "Titron shows Russian subtitles for English speech" with "The sound is never sent anywhere." under it; the section "Translation" with the two translators and the download row; under it "After the download macOS asks for permission to record audio. Allow it, and the translation starts. The Titron icon will be in the menu bar, not in the Dock." with the icon drawn in the text. Terms, transcripts and updates are absent.

- Both translators have a radio button. A click changes the choice and the size to download, and starts nothing, as now (except when a whole translator is on the disk already and only the speech recognition is missing). During the first download it goes over to the other model, as now.
- One download row for all the models:

| State | Row | Button |
|---|---|---|
| not started | Download Models / 5.6 GB, once: the translation, GigaAM v4 for speech recognition, Nemotron 3 to tell voices apart. The size follows the choice | Download |
| paused | Download Models / 4.5 GB left | Download |
| running | Downloading Models / 1.1 of 5.6 GB, about 12 min left, and a bar. In the first seconds, while the speed is not known, without the minutes | Pause |
| checking | Checking files | |
| failed | Downloading Models / the reason in red, texts as now | Try Again |

When the translator and the speech recognition are on the disk, the translation starts and the whole settings window appears, even if the voices are still being downloaded. The download row stays in the section until everything wanted is there. It also appears when only the voices are missing, for example after an update.

### Settings: usable models

**Translation**
- "More Accurate" with "Translate Gemma 4 Sub E4B" and under it "5.9 GB of RAM, recommended for this Mac"; "Lighter" with "Translate Gemma 4 Sub E2B" and under it "3.8 GB of RAM, half the energy, more mistakes". The name of the model is seen at the first launch too: the user wants to know what is downloaded. The mark "recommended" follows the memory of the Mac, as now. The Russian name of "Lighter" does not change.
- The rows of the speech recognition and the voices go. So do "In use" and "GB on disk".
- "Keep in English" with "In the list: 550, for example Redis and GitHub" and the button "Edit…". If either of the two words is not in the list, only the number is shown.
- Under the section: "Audio is processed on this Mac and is never sent anywhere."

**The translator that is not in use:**

| On the disk | Row | Buttons |
|---|---|---|
| nothing | no radio button, the text at full contrast | Download 3.2 GB |
| being downloaded | no radio button, "Downloading, 1.1 of 3.2 GB, about 7 min left. The translation switches by itself." and a bar | Pause |
| being checked | no radio button, "Checking files" | |
| a part, paused | no radio button, "Downloaded 1.1 of 3.2 GB" | Delete…, Continue |
| a part, failed | no radio button, the reason in red | Delete…, Try Again |
| nothing, failed: no space, no connection, a damaged file | no radio button, the reason in red | Cancel, Try Again |
| all | a radio button, a click switches | Delete… |

- A click on a row without a radio button does nothing.
- The radio button is on at the translator that can work now (`models.usable`), not at the one being downloaded. After the download the translation switches and the radio button moves.
- **The rule of the choice.** The stored choice differs from the working translator only while the download of the other one runs or has failed. "Pause", "Cancel" and a confirmed "Delete…" return it to the working one; a cancelled confirmation changes nothing. At the launch it is returned too, if no download was running when Titron quit: version 0.2.0 leaves such a choice after "Pause", and by the code both "Download" and "Delete…" would then do nothing.
- The order matters: `pause()` first, then `use(_:)`. `wasRunning` stays true after a failure, and `use(_:)` would start a download of nothing, which fails when the disk is full. After a restart of Titron a running download goes on, a paused one does not.
- The row shows the size of this translator alone. When the voices are missing too, they are in the same task: "Pause" stops them as well, and then the common row "Download Models" with the rest stays in the section. Otherwise the common row is not seen here.
- The confirmation of "Delete…" is the same as now, with the size on the disk. A model in memory cannot be deleted, as now.
- After a lost connection the download goes on by itself every 20 s, as now.
- A translator can be chosen while the translation starts. By the code `run()` calls `reload()` after the models are loaded, so the choice is applied then, at the price of loading twice: the window says "Starting translation" two times. Check it in the app before the lock goes. During the check of the files the lock stays, it has no visible sign.

**Transcripts**
- "Save to File" with "To the ~/Titron folder. Each voice gets its own colour in the subtitles." The path is the real one.
- "Include Your Words" with the caption as now. The interface says "your" everywhere, the label "Me" in the file stays.
- "No microphone access" with its button stays. The row "Folder" goes: the menu opens it.

**Updates** are not in the settings: the user moved the version and the update to the window About Titron on 26.12.2026, see [DESIGN.md](../../DESIGN.md#about-titron). The switch goes.

### Updates

- Titron always looks for new versions by itself, once a day (the default of Sparkle). It cannot be turned off, and nothing asks about it. This cancels the question at the second launch and the switch, both accepted on 26.12.2026.
- `SUEnableAutomaticChecks` is `true` in Info.plist: with it Sparkle does not ask. An answer "Don't Check" given in 0.2.0 is stored in `UserDefaults` and wins over Info.plist, so the check is also turned on in the code at the start. `checksByItself` and its observation go.
- Only the check is automatic. The download and the installation begin with a click, `SUAllowsAutomaticUpdates` stays `false`.
- Both README, [ADR 10](../../adr/0010-sparkle-updates.md) and DESIGN.md promise a check "only after the user agrees". This becomes: once a day Titron asks GitHub for new versions, and this cannot be turned off. The notes of the release say it too.
- `Updates` keeps the number of the found version instead of `isAvailable`, also in `UserDefaults`, so the item is there after a restart, before the next check.
- It is forgotten when the user skips the version, when a check finds nothing, and when the running version is the same or newer. A check that failed, for example without a network, does not forget it. Versions are compared by the comparator of Sparkle. `updaterDidNotFindUpdate` forgets it only with the error code "no update" (`SUNoUpdateError`): it was not checked whether Sparkle calls it after a lost connection.
- The menu item opens the window About Titron, where the whole update goes on. No window, notification or mark on the icon appears by itself.

## Part 3. Saving turned on in the middle of a conversation

- When saving is turned on while the translation works (not while it is off, starting or without access), the finished phrases still in memory (`Session.phrases`, up to 16) go to the file first, in their order and with their own times. A phrase whose translation is not finished is saved when it is, as now. No phrase is written twice, and none that is finished meanwhile stands before the older ones: `Transcript.add` does not sort, so the old phrases are taken at the moment of the tick and the new ones, the user's own words included, wait for them.
- Only if saving has not been turned off since Titron was started. Otherwise only new phrases are saved: the ones before could be left out on purpose.
- Only if the last phrase is not older than 10 minutes: after that it is another conversation, by the rule of the window and the file.
- These phrases are written without a voice and without "Other Person": neither the voices nor the microphone were followed. If the sound after the tick gives a voice to the last of them, it stays. The user's own words are not among them.
- The interface does not explain it. One sentence in both README.
- **The file is not cut.** While saving is off, `CallWatch` is made anew every second, so a call that already goes on looks new and gets a border at the moment of the tick. A program that already plays at the first or the second question of `CallWatch` gets no border at its start (the sound of a call may be interrupted in the very second of the tick). The same holds for a call that goes on when Titron is started, where the file is new anyway. A call that begins later keeps its border, and so does every end.

## Checks

- Tests: the borders when the first question finds a call; the phrases before the tick: order, no copies, off and on again, older than 10 minutes, one file; the found version: kept, skipped, gone, older than the running one; the states of the row of the second translator, the pause included, as far as they can be asked without a window. The existing tests go on passing.
- `scripts/check_strings.sh`, `scripts/check_cyrillic.sh`, `scripts/check_quit.sh`.
- On the screen, in both languages: the menu in each state that can be made without breaking the Mac, a menu item with a reason under it and a hot key, both layouts with each message, the settings in each state of the second translator, the first launch with an empty `-models` folder. The real models and transcripts of the user are not touched: `-models` and `-texts` with other folders. A separate `UserDefaults` too, for example by another bundle ID.
- A choice during the start of the translation, with both models on the disk.
- What was not checked is written in [PROGRESS.md](../../PROGRESS.md).

## Documents

[DESIGN.md](../../DESIGN.md) (menu, window, messages, settings, first launch, states), [DECISIONS.md](../../DECISIONS.md) (the review; the bold of 24.12, the microphone picture of 25.12 and the question about updates of 26.12 are cancelled), ADR 10 (the check without a question), [ARCHITECTURE.md](../../ARCHITECTURE.md) (calls, saving, updates, failures), PROGRESS.md, both README with their names of menu items, the sentence about saving, the links to the download (at the top and in step 1 of the installation) that lead to `../../releases/latest` instead of the list of releases, and the pictures: the column, the bar, the settings in two languages, and the three drawn ones, where terms are bold too. SCENARIOS.md describes past runs and stays.

The number of the version is raised and a release is made only with the user's separate permission.

## Left to the builder

The structure of the code, how the phrases before the tick are kept in order with the new ones, the names of the keys, the exact way to draw the icon inside the caption, the order of work inside a part.
