# Translation Languages Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** subtitles, interface and README in Spanish and Brazilian Portuguese beside Russian, with the language found from macOS and changed in the settings.

**Architecture:** `Language` in `TitronCore` holds the three languages and the rule of the first choice. `Session` stores the choice and gives it to `LlamaTranslator` at each start; a change at work ends the run and starts another with the same engines, as a change of the translator does now. `Transcript` keeps the entries of the former language out of new requests.

**Tech Stack:** Swift 6, SwiftUI, llama.cpp, Swift Testing.

**Spec:** [2026-12-27-translation-languages-design.md](../specs/2026-12-27-translation-languages-design.md)

## Global Constraints

- Everything in the repository is in English. Cyrillic only in `ru.lproj`, test data, `README.ru.md` and the links to it in the other README files: `scripts/check_cyrillic.sh`.
- Swift 6, strict concurrency. No new dependency, no telemetry, no text of speech in logs. `TitronCore` and the views import no model libraries.
- No test and no trial touches `~/Library/Application Support/Titron`, `~/Titron` or the defaults of `dev.titron.titron`. No test uses the network. Real models are cloned for a trial (`cp -c -R`).
- Runs on the GPU go one at a time: `lockf benchmarks/stage05/data/gpu.lock <command>`.
- The interface is changed by an agent on Fable, the translations are checked by another one on Fable: the user asked for this model by name. Pass `model: "fable"`.
- The version number does not change. Nothing is pushed or released.
- Tests: `cd Packages/Titron && DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test`. Paths below are from `Packages/Titron` unless they begin with `docs`, `scripts`, `benchmarks` or `README`.
- Commits end with the attribution line of the session.

## Review Focus

- An update from 0.3.0 on a Spanish Mac: the models are on the disk and no language is stored. The subtitles stay Russian (task 4, test).
- The language is changed in a call that is being saved: a phrase after the change gets no previous phrase of the old language, and an old phrase of two people stays whole (task 4, test).
- The second launch of a Spanish user, with the models on the disk now: the subtitles stay Spanish (task 4, test).
- The first launch is interrupted, the languages of macOS are changed, Titron is opened again: the first choice stays (task 4, test).
- A translation loses `%@` or `%lld`, and the text of an error comes out broken: `check_strings.sh` fails (task 6, a deliberate break).

## Files

| File | What changes |
|---|---|
| `Sources/TitronCore/Language.swift`, new | the languages, their names, the first choice |
| `Sources/TranslationLlama/LlamaTranslator.swift` | the language in the prompt |
| `Sources/TitronCore/Transcript.swift` | the border between two languages |
| `Sources/Titron/Session.swift`, `ModelDownload.swift` | the stored choice, the change at work |
| `Sources/Titron/Settings.swift`, `AboutView.swift` | the row, two texts |
| `Sources/titron-models/main.swift` | the language of `phrases` |
| `Localization/es.lproj`, `Localization/pt-BR.lproj`, new | `Localizable.strings`, `InfoPlist.strings` |
| `scripts/app.sh`, `check_strings.sh`, `check_cyrillic.sh` | four languages of the interface, four README files |
| `Tests/TitronCoreTests/LanguageTests.swift`, `Tests/TitronTests/LanguageTests.swift`, new; `VoicesTests.swift` | |

---

### Task 1: Names that do not lie

**Files:** `Engines.swift`, `Pipeline.swift`, `Transcript.swift`, `Usage.swift`, `Captions.swift`, `CaptionPanel.swift`, `Session.swift`, `LlamaTranslator.swift`, `titron-models/main.swift`, all tests that use the names.

**Produces:** `Exchange(english:translation:)`, `Phrase.translation`, `Pipeline.Metrics.translation`, `Transcript.split(_:into translations:)`.

- [ ] **Step 1:** Rename `russian` to `translation` in these types and in the local names; `TextSize.russian` to `translation`, `RussianColumn` to `TranslationColumn`; "Russian" in comments and in `Metrics.summary` to "the translation" where it means the text shown. Keep `Names.swift` (Russian names of people), the prompt, the texts of the interface and the JSON key `ru` of `titron-models`: the scripts in `benchmarks` read it.
- [ ] **Step 2:** `swift test` passes with no assertion changed except for the names. `grep -rniE russian Packages/Titron/Sources` shows only what step 1 keeps and the comment in `Transcript.entry` about Russian speech.
- [ ] **Step 3: Commit** "The translation is called translation, not Russian".

### Task 2: The language and the prompt

**Files:** create `Sources/TitronCore/Language.swift`, `Tests/TitronCoreTests/LanguageTests.swift`; modify `LlamaTranslator.swift:9-17`, `titron-models/main.swift:6-36`.

**Produces:**

```swift
public enum Language: String, CaseIterable, Sendable {
    case russian = "ru", spanish = "es", portuguese = "pt-BR"
    public var nameInPrompt: String
    public var name: String                                   // in the language itself
    public static func first(for preferred: [String]) -> Language
}
// LlamaTranslator
public func translate(into language: Language)                // from the next request on; Russian until it is called
```

- [ ] **Step 1: Failing tests**

```swift
@Test(arguments: [
    (["ru-RU"], Language.russian), (["en-US", "ru-ES"], .russian), (["es-MX", "en-US"], .spanish), (["es-ES"], .spanish), (["es-419"], .spanish),
    (["pt-BR"], .portuguese), (["pt-PT"], .portuguese), (["en-US", "pt-BR"], .portuguese), (["en-US", "es-US", "ru"], .spanish),
    (["en-US"], .russian), (["de-DE", "en-US"], .russian), ([], .russian),
]) func theFirstLanguageComesFromMacOS(preferred: [String], expected: Language) {
    #expect(Language.first(for: preferred) == expected)
}

@Test func aLanguageHasItsNames() {
    #expect(Language.allCases.map(\.nameInPrompt) == ["Russian", "Spanish", "Brazilian Portuguese"])
    #expect(Language.allCases.map(\.name) == ["\u{420}\u{443}\u{441}\u{441}\u{43A}\u{438}\u{439}", "Español", "Português (Brasil)"])
}
```

- [ ] **Step 2:** `swift test --filter LanguageTests` fails: no `Language`.
- [ ] **Step 3: Implement.** `first`: `Bundle.preferredLocalizations(from:forPreferences:)` over `allCases`; an empty list must give Russian and not the languages of the Mac. `name`: `Locale.localizedString(forIdentifier:)` with `capitalized(with:)`, so no Cyrillic in the code. In `task(_:)` only the word "Russian" becomes `nameInPrompt`.
- [ ] **Step 4:** `titron-models phrases <translator> <live_*.json> <result.json> [ru | es | pt-BR]`, Russian without the last one; an unknown language prints the usage and exits with 2. The other modes do not change.
- [ ] **Step 5:** The tests pass. **Commit** "The translator takes the language".

### Task 3: The check of 412 phrases

**Files:** create `benchmarks/stage05/scripts/faults.swift` (not in git); modify `docs/BENCHMARKS.md`.

**Consumes:** `titron-models phrases … <language>`.

- [ ] **Step 1:** Build `titron-models` in release. Six runs through the lock, on mains power, one after another: `translate-gemma-4-sub-e4b-GGUF/translate_gemma4_sub-E4B-Q4_K_XL.gguf` and `translate-gemma-4-sub-e2b-GGUF/translate_gemma4_sub-E2B-Q4_K_XL.gguf` in `benchmarks/stage05/data/models`, input `benchmarks/stage05/results/live_none_no-repass.json`, languages `ru`, `es` and `pt-BR` (`ru` only for the time), output `benchmarks/stage05/results/app-<e4b | e2b>-<language>.json`.
- [ ] **Step 2:** `faults.swift <result.json> <es | pt>` prints the phrases with: an empty `ru`; a letter that is not Latin; another dominant language by `NLLanguageRecognizer`, for answers of 6 words or more; an answer equal to the English one, for 4 words or more; digits of the English text that are absent. Also p50 and p95 of `mt`.
- [ ] **Step 3:** Read every phrase it names and sort real faults from false alarms. Read 20 more answers in each language, chosen evenly over the file.
- [ ] **Step 4: Decide.** Tell the user before going on if real faults repeat (the same kind in 3 phrases or more of one run), or if p50 is more than 20% above that of the Russian run of the same translator.
- [ ] **Step 5:** Write the result under the table of 27.12.2026 in `docs/BENCHMARKS.md` with the conditions, and remove "The app does not have them". **Commit** "Spanish and Portuguese in the way Titron asks for them".

### Task 4: The choice in the session

**Files:** `Session.swift` (properties, `init`, `run`), `ModelDownload.swift:15` (`defaults` stops being private), `Transcript.swift`; create `Tests/TitronTests/LanguageTests.swift`; modify `Tests/TitronCoreTests/VoicesTests.swift`.

**Consumes:** `Language`, `LlamaTranslator.translate(into:)`.
**Produces:** `Session.language: Language` (settable, observed), `Session.init(models:preferred: [String] = Locale.preferredLanguages)`, `Transcript.changeLanguage()`. The key in the defaults is `language`, the value is `rawValue`.

- [ ] **Step 1: Failing tests of the choice.** `Sandbox` is in `ModelDownloadTests.swift`; `whole` is `[.gigaAM, .translatorE4B, .voices]`.

```swift
@Test func anUpdateKeepsRussian()                 // whole models, preferred ["es-MX"]: .russian, stored "ru"
@Test func theFirstLaunchFollowsMacOS()           // no models, ["es-MX"]: .spanish, stored "es"
@Test func theFirstChoiceStays()                  // the same sandbox again with ["pt-BR"]: still .spanish
@Test func anUnknownValueIsChosenAnew()           // stored "xx", no models, ["pt-BR"]: .portuguese
@Test func aStoredChoiceBeatsTheModels()          // stored "es", whole models, ["ru-RU"]: .spanish
@Test func aChangeIsStoredAndStartsNothing()      // whole models; language = .spanish: stored "es", state == .stopped, !isWanted
```

- [ ] **Step 2: Failing test of the transcript**, in `VoicesTests.swift` with its helpers `phrase`, `turn` and `Folder`: add "one two three four five six seven eight" at 0 with the translation "RU"; `changeLanguage()`; `heard([turn(1, 0, 3), turn(2, 3, 8)])`: `splits()` is empty. Add "nine ten eleven twelve thirteen fourteen" at 9 with the translation "ES" and `heard([turn(1, 9, 12), turn(2, 12, 15)])`: one split with `previous == []`. Without `changeLanguage()` the same steps give the old phrase in `previous`: assert this too, or the test proves nothing. The folder still has one file. A second case: a split taken before `changeLanguage()` and answered after it changes nothing in the file.
- [ ] **Step 3:** Both fail to compile.
- [ ] **Step 4: Implement the choice.** In `init`: the stored value, else Russian when `models.usable != nil`, else `Language.first(for: preferred)`; written only when there was no valid value, so that the launch argument `-language es` is not stored. The defaults are those of `models`.
- [ ] **Step 5: Implement the border.** `changeLanguage()` remembers `entries.count`; `splits()`, `split(_:into:)` and `phrases(before:)` do not look before it; a new file sets it to 0.
- [ ] **Step 6: Implement the change at work** in `Session`:
  - `didSet`: store; when `state == .running`, `Task { await halt() }`. `begin()` starts again by itself because `isWanted` is still true, with the engines in memory.
  - `run()`, right after `self.engines = engines` and before `try Task.checkCancellation()` and `guard isWanted`: wait for the cancelled `splitting` and for `backlog`, then the loop below. These two checks must stay the last thing before the synchronous part that ends with `state = .running`: with a wait after them a stopped translation would start and the quit would hang. No test shows this, so it has to be right by construction.
  - `translate(into:)` is called in every run: new engines begin in Russian. Only `changeLanguage()` depends on the last run. The loop takes a change that comes during the start; after it nothing suspends until `.running`, where `didSet` takes over.

```swift
var given: Language?
while given != language {
    let next = language
    given = next
    await engines.translator.translate(into: next)
    if lastLanguage != next { lastLanguage = next; await transcript.changeLanguage() }
}
```

- [ ] **Step 7:** `swift test` passes. **Commit** "The language is found from macOS and can be changed at work".

### Task 5: The row in the settings

**By an agent on Fable**, with the skills `macos-golden-gate-design` and `swiftui-expert`. It reads parts 2 and "Settings window" of `docs/DESIGN.md` and the mockup, variant A.

**Files:** `Settings.swift:11-35`, `AboutView.swift:12`, `Localization/ru.lproj/Localizable.strings`.

**Consumes:** `session.language`, `Language.allCases`, `Language.name`.

- [ ] **Step 1:** The first row of the section "Translation", at the first launch too: `Picker("Translation Language", selection: $session.language)` in the menu style, items `Text(verbatim: language.name)`. No caption, never disabled.
- [ ] **Step 2:** The two texts of the spec: "Titron translates English speech into subtitles", "Translated subtitles for English speech". Their Russian translations are neutral too; the Russian name of the row is the one in the mockup.
- [ ] **Step 3:** `swift test` and `scripts/check_strings.sh` pass. **Commit** "The language of the translation in the settings".

### Task 6: The interface in Spanish and Portuguese

**Files:** create `Localization/{es,pt-BR}.lproj/{Localizable,InfoPlist}.strings`; modify `scripts/check_strings.sh`, `scripts/app.sh:31`, `.coderabbit.yaml` (the rules that name `ru.lproj`).

- [ ] **Step 1: The scripts first.** `check_strings.sh` goes over every `.lproj`, names the language in each line, and also fails when the placeholders of a value differ from those of its key (`%1$@` counts as `%@`, the order is free) or when `InfoPlist.strings` lacks one of the two keys. Run: `ru` passes. Break one `%@` in `ru`: it fails and names the text; put it back.
- [ ] **Step 2: The list of words** in `.superpowers/brainstorm/74285-1798320150/words-es-pt.md`: subtitles, transcript, term, model, voice, bar, column, call, menu bar, settings. Names of macOS come from the `.loctable` files of `SecurityPrivacyExtension.appex` (`plutil -convert json`), `es`, `es_419` and `pt_BR`. For "System Audio Recording Only" Spanish has "Solo grabación de audio del sistema", between the two forms of macOS.
- [ ] **Step 3:** Translate all texts of `Localizable.strings` and the two of `InfoPlist.strings` by the rules of part 2 of the spec ("tú", "você", decimal commas in the sizes). "README.md#privacy" becomes "README.es.md#privacidad" and "README.pt-BR.md#privacidade". `CFBundleLocalizations` gets `es` and `pt-BR`.
- [ ] **Step 4: The check by a fresh agent on Fable** that has written none of it. It gets the English and both translations, the place of each text from the comments and `docs/DESIGN.md`, and the list of words; it looks for what part 4 of the spec names and returns the key, the fault and the repair. Fix or answer each remark in writing, then the same agent reads what was changed.
- [ ] **Step 5:** `check_strings.sh`, `check_cyrillic.sh` and `swift test` pass. **Commit** "The interface in Spanish and Portuguese".

### Task 7: On the screen

**Files:** only what has to be repaired.

- [ ] **Step 1: A trial copy** as in task 8, step 1, of the [interface review plan](2026-12-26-interface-review.md): bundle ID `dev.titron.trial`, signed again, its own `models` (a clone) and `texts`. The user's Titron must be closed: ask, do not close it.
- [ ] **Step 2:** With `-AppleLanguages "(es-MX)"`, `"(es-ES)"` and `"(pt-BR)"`, a picture of each: the first launch with an empty `-models` (the language is chosen already; `defaults delete dev.titron.trial language` before each, because the first choice is stored), the settings, the term sheet, the menu, the waiting message and "can't hear" in both layouts, About Titron. Nothing is cut or wrapped badly. The link "Privacy" leads to a page that does not exist before the release of 0.4.0: expected. The fresh Fable of task 6 sees the pictures.
- [ ] **Step 3: The change at work.** Saving is on, `say` reads a long English text with two voices; Russian → Spanish → Portuguese in the middle of speech. One file; no phrase with two languages; subtitles in the new language after the restart; the memory does not grow by a second translator. The gap in the subtitles is timed and written down. Then, with Spanish chosen, the translator is switched at work between E4B and E2B: the subtitles stay Spanish.
- [ ] **Step 4: The change during the start**, three times, also twice in one start: the last choice wins, no failure message.
- [ ] **Step 5:** The change while the second translator is being downloaded: the download goes on. `scripts/check_quit.sh <the trial copy>`.
- [ ] **Step 6: Commit** the repairs, if any. The trial copy stays for the pictures of task 8.

### Task 8: README and pictures

**Files:** create `README.es.md`, `README.pt-BR.md`, `docs/images/{call,interview,film,bar,column,settings}-{es,pt}.webp`; modify `README.md`, `README.ru.md`, `docs/images/settings-{en,ru}.webp`, `AGENTS.md`, `.coderabbit.yaml` (the rule for `README*.md`), `scripts/check_cyrillic.sh`; `benchmarks/pictures/scenes.py` (not in git).

- [ ] **Step 1:** `README.md` and `README.ru.md`: three languages in the first line and in "Good to know"; the choice of the language in "Install" or "Use"; the speed is of "the translation" and names no language; links to all four files.
- [ ] **Step 2:** The two new ones from `README.md`, with the list of words of task 6 and the names of the buttons as in the interface of that language. The first line speaks to its reader: Spanish subtitles in the Spanish one, Portuguese in the other. The headings of the privacy section give the anchors `#privacidad` and `#privacidade`. The Spanish one names both forms of "Open Anyway" and of the section of macOS where they differ. The speed is given as measured, without a language: the decision of the user. The link to the site is `https://titron.app/`.
- [ ] **Step 3: Pictures.** `scenes.py <folder> [es | pt]` draws the three scenes with subtitles in that language; the bar, the column and the settings are photographs of the trial copy with synthetic voices, `-captured YES` and `-language es` or `-language pt-BR`: with cloned models and nothing stored it would take Russian. Sizes and format of the present ones. The settings in English and Russian are taken anew.
- [ ] **Step 4:** The fresh Fable checks both README files against `README.md` as in task 6, with the second round.
- [ ] **Step 5:** `check_cyrillic.sh` leaves out the README files only for the line with the link to `README.ru.md` in the new ones: a Cyrillic word elsewhere in `README.es.md` makes it fail (try it, put it back). `AGENTS.md` and `.coderabbit.yaml` name the four files. Every link and picture of the four files exists.
- [ ] **Step 6: Commit** "README in Spanish and Portuguese". Delete the trial copy, its defaults and the cloned models.

### Task 9: Documents

**Files:** `docs/ARCHITECTURE.md`, `docs/DESIGN.md`, `docs/MODELS.md`, `docs/DECISIONS.md`, `docs/PROGRESS.md`.

- [ ] **Step 1:** ARCHITECTURE: the direction of the translation, the change of the language, the border in the transcript. DESIGN: the row, the first launch, "Interface language", `language` among the stored keys; "Russian" where it means the shown text. MODELS: the three languages of the two translators. DECISIONS: the place, the list of macOS and not the region, no second measurement, the speed without a language in the README. PROGRESS: the state, and under "Not checked": no native speaker has read the Spanish and Portuguese texts.
- [ ] **Step 2:** `swift test`, `check_strings.sh`, `check_cyrillic.sh`, `scripts/dmg.sh`. **Commit** "Documents of the new languages".
