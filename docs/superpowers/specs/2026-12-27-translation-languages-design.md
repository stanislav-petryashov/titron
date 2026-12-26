# Subtitles in Spanish and Brazilian Portuguese

Status: approved by the user, 27.12.2026. The size: a project. Target version: 0.4.0.

Titron translates English speech into Russian only. The user wants two more languages, Spanish and Brazilian Portuguese, with a choice of the language, the interface and the README in both. The picture is on the user's disk, outside git: `.superpowers/brainstorm/74285-1798320150/content/language-choice.html`, variant A. Where this document and the picture differ, this document wins.

## Goals

- A person whose Mac is in Spanish or Portuguese opens Titron and reads everything in that language: the README, the interface, the subtitles, without looking for a setting.
- The language of the subtitles is seen before the download and can be changed at any time without a new download: both translators know all three languages.
- Nothing changes for those who use Titron now: after the update their subtitles stay Russian.

**Non-goals.** Speech in other languages than English, European Portuguese or a separate Spanish for Spain, a language in the menu or on the subtitle window, two languages at once, the site titron.app (another repository), a choice of the interface language inside Titron (macOS has it).

**A failure is** subtitles in Russian for the owner of a Spanish Mac, subtitles that change their language after an update, a phrase in two languages, or a call cut into two files by the change of the language.

## Constraints

The rules of [AGENTS.md](../../../AGENTS.md). No new dependency. No Cyrillic in the code, so the names in the list come from macOS: `Locale(identifier: id).localizedString(forIdentifier: id)` with a capital letter gives the three names in their own languages, checked on 27.12.2026.

## Approaches

**Where the language is chosen.**

1. **The first row of the section "Translation" in the settings. Picked by the user.** The same section is the first launch, so one row serves both. To change the language in a call one opens the settings.
2. A submenu in the menu bar menu: two clicks, but one more item for everybody, and the first launch needs a choice of its own.
3. A button on the subtitle window: the quickest, but it takes clicks while the window is dragged, the reason why the buttons for the text size were rejected on 26.12.2026.

**How the first language is found.**

1. **The list of languages in macOS. Proposed to the user, no objection.** It is what the person has told the system.
2. The region. Wrong on the user's own Mac: the languages are English and Russian, the region is Spain.
3. No guess, an empty choice. One more step for everybody.

**How a change reaches a translation at work.** The builder's side, chosen by Claude.

1. **The translation starts again with the same models, as after a change of the translator now.** The old subtitles leave the screen, a moment of sound may be lost, the file of the call goes on, but its voices are counted anew. The language is chosen once, so this is enough.
2. The language goes with every phrase through the pipeline. No gap, but every stage, the translator protocol and the splitting of phrases have to know the language.

## Part 1. The language

**A type `Language` in `TitronCore`** with three values, `ru`, `es`, `pt-BR`, and the name for the prompt: "Russian", "Spanish", "Brazilian Portuguese". These are the names the measurement of 27.12.2026 used. The prompt changes only in this word.

**The first choice** is made once, when nothing is stored, and is stored at once, so a later change in macOS does not switch the subtitles:

| State | Language |
|---|---|
| a translator and the speech recognition are on the disk: an update from 0.3.0 or older | Russian |
| otherwise | `Bundle.preferredLocalizations(from: ["ru", "es", "pt-BR"], forPreferences: Locale.preferredLanguages).first` |

Checked on 27.12.2026: Spanish of Mexico, Spain and Latin America gives `es`; Portuguese of Brazil and of Portugal gives `pt-BR`; English first and Portuguese second gives `pt-BR`; a list without the three languages gives the first of ours, `ru`. English is not among ours, so it is passed over.

**A change by the user** is stored in `UserDefaults` and applied at once:

- The translation is off or not started: it is used at the next start.
- The translation works: it starts again without loading the models. "Starting translation" may be seen for a moment.
- The translation is starting: the new language is used, without a failure and without a second loading of the models.
- The first download goes on as it was.

**No request mixes two languages.** The previous phrases given to the translator, also for the parts of a phrase split between two people, are only in the language of the request. A phrase already in the file in the old language is not split into parts in the new one; it stays whole. The transcript file goes on in the new language, without a new file and without a mark.

**Names in the code.** `Phrase.russian`, `Exchange.russian`, `Metrics.russian` and the private names with "Russian" would lie, so they become `translation` and the like in a commit of its own that changes nothing else. The size of the text, the colours and the layout stay.

`titron-models phrases` gets an optional language, Russian without it, for the check in part 4.

## Part 2. The interface

**Settings and first launch.** The first row of "Translation" is "Translation Language" with a system `Picker` in the menu style. Three items in their own languages: Russian, Spanish, "Português (Brasil)". No caption. It is enabled always, also during a download.

**Two texts lose the word "Russian"**, because the language is a choice now:

| Now | Becomes |
|---|---|
| Titron shows Russian subtitles for English speech | Titron translates English speech into subtitles |
| Russian subtitles for English speech | Translated subtitles for English speech |

**Two new localizations**, `es.lproj` and `pt-BR.lproj`: 121 texts now, plus the two questions of macOS about the sound and the microphone. macOS chooses the language of the interface itself, so it may differ from the language of the subtitles; that is right.

- Spanish is one neutral text for Latin America and Spain, with "tú". Portuguese is Brazilian, with "você".
- The names of places in macOS, such as "System Audio Recording Only", "Privacy & Security" and "Open Anyway", are taken from macOS itself in that language, not translated. Spanish has two sets of them, for Spain and for Latin America. Where they differ in a word, the interface has the form that both readers recognise, and the README gives both: "Abrir igualmente" and "Abrir de todos modos" for "Open Anyway".
- One word for one thing in all texts, by a short list made before the translation: subtitles, transcript, term, model, voice, bar, column.
- The labels in the transcript file ("Me", "Other Person", "Voice 1") follow the interface, as now.
- "Privacy" in the window About Titron leads to the README in the language of the interface.

`CFBundleLocalizations` gets both languages. `scripts/check_strings.sh` checks every `.lproj`, and also that each translation has the same placeholders as its key: a lost `%@` is a wrong or broken text.

## Part 3. README and pictures

- `README.es.md` and `README.pt-BR.md` say the same as the two existing ones. Each of the four links to the other three.
- All four say that Titron translates into three languages. The heading of each speaks to its reader: Spanish subtitles in the Spanish one.
- **Numbers.** The speed of the subtitles and "13 translation models" were measured for Russian. For Spanish and Portuguese three translators were compared. The new README files give the speed as measured, without naming the language, as the user decided on 27.12.2026; [BENCHMARKS.md](../../BENCHMARKS.md) keeps the conditions. The check in part 4 also gives the time of a translation in each language: if it is noticeably longer than in Russian, the user is told before the README is written.
- **Pictures.** The new ones have their own subtitles and interface: the call, the interview and the film are drawn by `benchmarks/pictures/scenes.py`, the bar, the column and the settings are photographs of the app with synthetic voices. The settings pictures in English and Russian are taken anew because of the new row.
- `AGENTS.md`, `.coderabbit.yaml` and `scripts/check_cyrillic.sh` know the four README files. Cyrillic in the new ones is allowed only in the link to the Russian one.

## Part 4. Checks of the translation

**The subtitles.** The translators were compared on 27.12.2026 and are not measured again, as the user decided. That run had no previous phrases and no list of terms, and Titron gives both. So when part 1 is ready, the 412 phrases used for Russian go once through `titron-models phrases` in each language with both translators, to find faults and not to rate quality: answers in a wrong language, empty answers, lost numbers. Each one found is read. If they repeat, the user is told before the work goes on. The result goes to [BENCHMARKS.md](../../BENCHMARKS.md).

**The interface and the README, by Fable, as the user asked.** The Fable that checks is a fresh one and has not written the translation. It gets the English text, the translation, the place on the screen and the list of words, and looks for: a changed meaning, unnatural phrases, words of European Portuguese or of one Spanish country only, two words for one thing, names that differ from macOS, a text that is too long for its place. Each remark is fixed or answered in writing, then a second round looks at what was changed.

This is a check by a model. No native speaker has read the texts, and PROGRESS.md says so under "Not checked".

**Tests** without models: the first choice for the lists of languages above, for an update with models on the disk and for a stored value; the name in the prompt; the change of the language while the translation is off; no mixed languages in the previous phrases and in the split parts. `Session` starts the real engines, so a change at work and during the start is checked on the screen.

**On the screen**, in a copy with another bundle ID and its own `UserDefaults`, `-models` and `-texts`: the first launch, the settings, the menu, the messages in the subtitle window and the window About Titron in Spanish and Portuguese; the change of the language in the middle of speech, with saving on: one file, no mixed phrase. The scripts `check_strings.sh`, `check_cyrillic.sh`, `check_quit.sh`.

## Who does what

Fable changes the interface in SwiftUI (part 2, the row and the two texts), as the user asked. Another Fable checks the translations. The rest is done by the main session.

Order: part 1 with the check of the subtitles, part 2, part 3. A commit for each, and one for the renaming.

## Documents

[ARCHITECTURE.md](../../ARCHITECTURE.md) (the direction of the translation, the change of the language), [DESIGN.md](../../DESIGN.md) (settings, first launch, interface language), [MODELS.md](../../MODELS.md), [BENCHMARKS.md](../../BENCHMARKS.md) ("The app does not have them" is no longer true), [DECISIONS.md](../../DECISIONS.md), [PROGRESS.md](../../PROGRESS.md).

The number of the version is raised and a release is made only with the user's separate permission.

## Known limits

- A Mac with only English in its list gets Russian at the first launch, also in Brazil. The row stands above the download.
- Accented English is sometimes recognised in Cyrillic ([PROGRESS.md](../../PROGRESS.md#known)). For a reader of Spanish or Portuguese it is worse than for a Russian one. How often it reaches the subtitles was not counted; a repair is not part of this work.
- After a change of the language in a call the voices get new numbers and colours in the same file, and a guessed name has to be earned again. A change of the translator does the same now.

## Left to the builder

The structure of the code, the names, the way the running translation is started again, the sizes of the pictures, the exact Spanish and Portuguese texts within the rules above.
