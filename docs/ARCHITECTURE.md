# Architecture

Status: approved 24.12.2026. One path is being built now: English speech from system audio → text in Russian, Spanish or Brazilian Portuguese. The user's words are recognized from the microphone, only for the transcript file. Reasons for the decisions: [ADR](adr/). Numbers: [BENCHMARKS.md](BENCHMARKS.md).

## Overview

One process, one repository, Swift 6. Arrows show the data flow, dashed lines show control.

```mermaid
flowchart LR
    subgraph capture[AudioCapture]
        TAP[Process tap] --> RB[Ring buffer, 30 s]
    end
    subgraph core[TitronCore]
        TP[Pipeline: words and phrases]
        TS[Pipeline: translation queue]
        EV[Phrase events]
    end
    subgraph engines[Engines]
        ASR[SpeechAudioCpp]
        MT[TranslationLlama]
    end
    subgraph app[App]
        VM[TranscriptModel, MainActor]
        SUB[Subtitle panel]
        BAR[Menu bar]
        SET[Settings]
    end
    RB --> TP
    TP <--> ASR
    TP --> TS
    TS <--> MT
    TP --> EV
    TS --> EV
    EV --> VM --> SUB
    SET -.-> engines
    BAR -.-> core
```

## Sound and text

```mermaid
flowchart TD
    A[Audio callback: copy into preallocated ring] --> B[Reader task: mix to mono, resample to 16 kHz]
    B --> C{Digital silence?}
    C -- longer than the 2 s pause --> D[Skip]
    C -- no --> E[Streaming ASR, 320 ms lookahead]
    E --> F[Original draft]
    F --> G[Draft translation with three previous phrases as context]
    F -- full stop, 2 s pause or 10 s --> I[Final original, same text]
    I --> J[Final translation with three previous phrases as context]
```

## One phrase

```mermaid
sequenceDiagram
    participant R as Ring buffer
    participant P as Pipeline
    participant S as Speech engine
    participant T as Pipeline, translation queue
    participant M as Translation engine
    participant U as TranscriptModel
    loop every 100 ms
        P->>R: next()
        P->>S: append(samples)
        S-->>P: stable + pending
        P-)U: original draft
    end
    P-)T: draft text (replaces the waiting draft)
    T->>M: translate(draft)
    M-->>T: text
    T-)U: translation draft, words agreed by two drafts stay fixed
    Note over P: full stop, 2 s pause or 10 s
    P-)U: final original
    P-)T: final text
    T--xM: cancel the draft of this phrase
    T->>M: translate(final)
    M-->>T: text
    T-)U: final translation
```

## Modules

The thirteen areas from the assignment are split across four SwiftPM targets and the app. A separate target is created if it carries an external dependency or a system API.

| Target | Areas | Depends on |
|---|---|---|
| `TitronCore` | protocols, types, Streaming Pipeline, Transcript Stabilization, Translation (scheduler), the term list and its search (`Terms`, `TermList`), Observability | Foundation |
| `AudioCapture` | Audio Capture, Audio Processing, silence skipping | `TitronCore`, Core Audio, AVFoundation |
| `SpeechAudioCpp` | Speech Recognition | `TitronCore`, XCFramework audio.cpp |
| `TranslationLlama` | Translation (engine) | `TitronCore`, XCFramework llama.cpp |
| `Titron` | the app: subtitle window, menu, settings window, About Titron, first launch ([DESIGN.md](DESIGN.md)). Run with `scripts/run.sh Titron` | everything above, Sparkle |
| `titron-bench` | capture checks | `AudioCapture` |
| `titron-models` | measurements: the same `Pipeline` on recordings | engines |

Settings are stored in `UserDefaults`. `TitronCore/Transcript.swift` writes transcripts to plain files `~/Titron/2026-12-24 14.22.txt`: time, translation, original. Saving is off until the user turns it on. A 10-minute break, turning the translation off, or the start or end of a call ends the file; a second one in the same minute gets "(2)" in its name. The time in the file is the start of the phrase, not the moment of writing. The Documents folder does not fit: it is often copied to iCloud. No database is needed: Finder can search and delete files.

**Saving turned on in the middle of a conversation.** The finished phrases that are still in the window, up to 16, go to the file first, with their own times and without a voice or "Other Person": nobody followed the voices and the microphone before. `Transcript` does not sort, so new phrases wait for them. Not after saving has been turned off since Titron was started, as the phrases could be left out on purpose, and not after 10 minutes of silence.

**Calls.** While transcripts are saved, once a second `soundPrograms()` tells which processes play and which listen to a microphone, and `CallWatch` (`TitronCore/Calls.swift`) finds the borders. A call: one process does both for 5 s. It ends 5 s after the process stopped playing. The border is put at the moment it happened, not when it was noticed. In doubt nothing is cut: a call joined muted for more than 10 s has no border at its start, nor has one that goes on already at the first or the second question of `CallWatch` (saving was turned on in it, and its first phrases are in the file), and in a browser that goes on playing after a call there is no border at its end. A talk without a pause goes on in a new file after three hours, because each phrase looks through the whole conversation. After a call the voice model starts afresh.

**The name of the file.** `2026-12-25 14.22 Anna, Michael.txt`: the people whose names two answers confirmed, in the order they spoke. The user and guesses with a question mark are left out. `Transcript` renames the file when the names change; a file the user renamed or deleted is left alone.

**Voices.** `Pipeline` gives a copy of the sound to `followVoices` (`TitronCore/Voices.swift`), so the voice model never holds the subtitles up. `AudioCppVoices` runs Nemotron 3 Diarization in audio.cpp while the translation is on, transcripts are saved and its file is on the disk. A phrase is written as soon as it is translated. A turn is reported about a second after it has ended, then `Transcript` finds the phrases said in it by the times of their words, changes their labels and replaces the file. A name guessed from the talk (`TitronCore/Names.swift`) goes the same way. The subtitles take the voices from `Transcript.speakers(of:)`; for a phrase that is not in the transcript yet it looks at the turns themselves. An entry the user has edited in the file is left alone from then on.

A phrase that holds two people is split in the file, not on the screen. `Transcript.splits()` offers it once its voices are known, `Pipeline.translate(_:after:)` translates the parts while no subtitle waits and gives way when one comes, and `Transcript.split(_:into:)` replaces the entry in one step. Until then, and after a failure, the entry stays whole with both names. After the translation is turned off the waiting parts are finished in the background; quitting, turning it on again and changing the translator drop them. A later turn can split a part again, parts are never joined ([measurement](BENCHMARKS.md)).

The model knows eight people at most and starts afresh after 10 minutes of silence.

A phrase gets the voices that said at least two of its words, and no label until half of the words are covered. A turn that reaches less than 0.5 s into the phrase does not count: word times are not exact.

Names: somebody is called by name ("Anna, is it ready?") and another voice starts within 30 s, less than 2 s after the caller stops, so this voice is "Anna?". A second such answer removes the question mark. The tagger of macOS (`NaturalLanguage`) finds the names. The user's own name is not looked for: the answer comes through the microphone, so the next voice would get it.

Rejected: holding a phrase until its voice is known (up to 80 s, and a crash would lose the text); rewriting the file from memory (it would wipe what the user typed into it); splitting the whole file after the call (nothing is split if Titron quits earlier); splitting only the English; cutting phrases at pauses or asking the translator to tell the speakers apart ([measurement](BENCHMARKS.md)).

The user's words (`Titron/MyWords.swift`) go as a second track: its own `Pipeline` without a translator and a second stream of the same GigaAM model. The microphone is open only while another program is listening to it (`microphoneInUse()`): otherwise watching a video would degrade the AirPods sound and record people nearby. `withoutEcho` removes the other person's voice coming from the speakers: words that the Mac spoke at the same moment are struck out. The answer waits in the file for the translation of the question. A microphone failure does not stop the subtitles. Mute in the call program cannot be detected, the settings say so.

`TitronCore` and the UI files do not import model libraries. Only the app's composition point knows the concrete engines.

## Repository

```text
Packages/Titron/       local SwiftPM package
  Sources/<target>/
  Tests/<target>Tests/
benchmarks/stage05/  Python bench for choosing models (on the user's disk, not in git)
docs/
```

Directories are created at the stage where their code appears.

## Protocols and types

The audio source, speech recognition and translation have protocols: tests and measurements need stubs and recordings instead of live sound.

Code: `TitronCore/Audio.swift` (`AudioSource`, `AudioChunk`), `TitronCore/Engines.swift` (`SpeechSession`, `Translator`), `TitronCore/Pipeline.swift` (`Phrase`, `Pipeline`). `Session` takes the models and the sound from `Titron/Engines.swift`, and its tests give it their own.

## Concurrency

| Executor | Work | Rules |
|---|---|---|
| Core Audio thread | copy into the ring buffer | no allocations, locks, Swift Concurrency or logs; one writer and one reader, indices on `Atomic` |
| `Pipeline`, actor | reading, silence skipping, phrase boundaries, translation queue | one `next()` loop; one translation is computed at a time |
| audio.cpp queues | speech recognition, each track has its own | executor of the `AudioCppSession` actor |
| llama.cpp queue | translation | executor of the `LlamaTranslator` actor, cancellation between tokens |
| `MainActor` | state and drawing | finished events only |

**Start after a pause.** The context of previous phrases is forgotten after 15 s.

**Queues and overload**
- Sound: only the 30-second ring buffer. An overflow increments the loss counter and creates a gap in `startSample`; sound is never lost silently.
- Translation drafts: one slot, new text replaces the waiting one.
- The final translation goes before drafts and is not dropped.
- Phrases are not merged and drafts are not paused under load: the two models keep up with speech ([measurement](BENCHMARKS.md)).

**Cancellation.** Stopping the session cancels the task tree. The final cancels the draft of the same phrase. If the text of the final matches a draft that was translated without a fixed opening, the ready translation is used. A response with an outdated phrase revision is dropped.

**Silence.** Speech recognition skips only digital silence: all samples of the chunk are quieter than −80 dB, and it lasts longer than the 2 s pause. The loudness-based voice detector was removed: on steady noise with SNR below 5 dB it lost speech.

**Phrase boundaries.** A full stop, question mark or exclamation mark; a 2 s pause; 10 s of continuous speech. A full stop inside speech cuts the phrase at the finished words, the recognition stream is not interrupted: `finish()` resets its memory and the word time count, so it is called only in a pause, and an offset is added to the times of the following words. A shorter pause makes the translation worse: [BENCHMARKS.md](BENCHMARKS.md), "Improved scheme" and "A shorter pause at the end of a phrase".

**Translation guard.** The length of the response is limited by the length of the phrase. Brackets are forbidden if the original has none.

**Translation direction.** English → Russian, Spanish or Brazilian Portuguese. Russian speech and reverse translation are deferred.

**The language of the translation.** `TitronCore/Language.swift` has the three languages and their names for the prompt; nothing else in the request depends on the language, and both translators serve all three. The first choice is made and stored when nothing is stored yet: Russian when the translator and the speech recognition are already on the disk (an update from 0.3.0), otherwise the first of the three in the language list of macOS, Russian if none is there. The region is not looked at.

A change while the translation works ends the run as a change of the translator does, and the next run tells the same `LlamaTranslator` the language, so the models stay in memory. First the run cancels the splitting of earlier phrases and waits until it has ended; those phrases stay whole. `Transcript.changeLanguage()` puts a border: a phrase from before it is neither split nor given to the translator as a previous one, so no request has two languages. The file goes on without a mark; the voices are counted anew.

## Latency budget

The app on live sound, M5 Pro. Conditions: [BENCHMARKS.md](BENCHMARKS.md), stage 5.

| Goal | Measured p50 / p95 |
|---|---:|
| Word on screen < 0.5 s | 0.23 / 0.39 s |
| Translation draft < 1 s | 0.60–0.69 / 1.19–1.41 s, six recordings |
| Final translation < 2 s | 0.91 / 5.98 s |

The draft goal is not met at p95 since 25.12.2026: a draft that rewrites the text waits for the next one ([measurement](BENCHMARKS.md)); before it was 0.55 / 0.95 s. The last goal is not met at p95: without a full stop the phrase waits for the 2 s pause or the 10 s limit. The full draft is already visible by then (0.33 / 1.10 s). Translating the phrase after only 0.7 s of silence was tested and rejected: [BENCHMARKS.md](BENCHMARKS.md), stage 5.

## Memory and resources

| Mac | Translator | Memory of the two models |
|---|---|---:|
| 48 GB | Translate Gemma 4 Sub E4B | 5.9 GB, of which 5.1 GB are weights from the file |
| 16 GB | Translate Gemma 4 Sub E4B | the same |
| 16 GB, lighter option | Translate Gemma 4 Sub E2B | 3.8 GB, of which 3.2 GB are weights from the file |

- Models are warmed up at the first start. After 5 minutes without words, and when the translation is turned off, `LlamaTranslator.rest()` gives back the memory of the translator; the next phrase, or turning the translation on, reads it again. Until then the English words are already on the screen. Speech recognition stays in memory: otherwise any sound, a notification too, would load it, and the first words would be late ([measurement](BENCHMARKS.md)). There is no reaction to a low-memory signal.
- Raw sound lives only in memory: the ring buffer and the current phrase. It is not written to disk.
- Operation on M1–M4 and on 8 GB has not been tested.

## Model download

There are four models: GigaAM, the E4B translator, the lighter E2B and the voice model. Their files, revisions, sizes and SHA-256 are recorded in `TitronCore/ModelFile.swift`, along with the downloader that resumes. After a lost connection the download goes on by itself, trying every 20 s, and after a restart of Titron too. While it runs, the Mac does not fall asleep. After the download no network is needed for the translation.

## Updates of the app

`Updates` wraps Sparkle ([ADR 10](adr/0010-sparkle-updates.md)) and is its user driver: Sparkle reports each step to it, and `AboutView` shows the state. A found version is always answered with "later", and the click on "Update to…" asks Sparkle again: a question left open would stop the daily checks. `scripts/app.sh` writes the address of the feed and the public key into Info.plist, `scripts/appcast.sh` makes the DMG and the signed feed of a release. Titron looks for a version once a day, always: `Updates` turns the check on at the start, because the answer "Don't Check" given to 0.2.0 is stored and wins over Info.plist. The number of the found version is kept in `UserDefaults` until it is installed or gone from the feed; a check without a network does not forget it. The updater is not started in a measurement (`-seconds`).

## Failures

| Failure | Response |
|---|---|
| Change of the microphone or its sample rate, change of the tap format, a new helper of an unticked app | recreate the capture completely |
| No blocks for 3 s, for example after sleep | the same: a working device sends blocks in silence too |
| The tap returns only zeros while something plays | the window and the menu say "Titron can’t hear the apps" |
| Translation error | the English text and the last draft remain; after three errors in a row the models are loaded again |
| The transcript cannot be written | the menu says so, the entry is kept and written with the next one |
| Speech recognition error | the words heard so far are kept, the session ends with a message, the text stays on screen |
| Damaged model file | deleted after the check of its SHA-256, "Try Again" downloads it anew |
| No permission for sound | a screen with a button that opens system settings |

The aggregate device contains only the tap, without an output device. So the capture does not depend on the headphone sample rate: in [Sozvon](https://github.com/Able1991/sozvon) the binding to a device degrades the sound when AirPods switch to 16 kHz during a call. In silence it keeps returning zeros, so pauses are visible in the sound itself. The app is specified by bundle ID together with its helper processes. The apps the user has unticked are left out of the sound of the whole Mac in the same way, with their helpers (`CaptureTarget.allBut`). Two tabs of one browser cannot be told apart. Apps on WebKit other than Safari, among them Safari web apps in the Dock, play through the shared `com.apple.WebKit.GPU`: unticking such an app does not silence it, unticking Safari silences them all. Safari plays through `com.apple.WebKit.GPU`, shared by all WebKit apps.

**Sleep.** While a capture runs, coreaudiod keeps the Mac awake, in silence too. So after 60 s of silence `CaptureSource` closes the capture if no output device is running, and opens it again when one starts. If an app plays silence without a break, the capture stays open: that app keeps the Mac awake anyway. The microphone does not rest: it is open only during a call. By the power log of 25.12.2026 the Mac fell asleep from idleness with Titron on, and the subtitles went on after waking.

**Quitting.** llama.cpp aborts in `exit` while a model still holds GPU memory. So Titron leaves with `_exit` after the transcript is written, and after 10 s even if something hangs.

`Resampler` is needed although audio.cpp accepts any sample rate: it returns an error if the rate changes in the middle of a phrase, for example when AirPods are connected.

Core Audio does not distinguish a denial from silence: zeros arrive in both cases. So the hint is shown as a guess.

## Observability

`Pipeline.Metrics` keeps p50/p95/p99 of the latencies from sound to screen, the number of changed words and failures, `CaptureSource.Metrics` keeps sound losses, `Usage` keeps memory and CPU power. The data is not sent anywhere, the text of speech does not get into logs.

## Testing

`swift test` in `Packages/Titron` needs no models, sound or permissions: the engines are stubs. It covers the ring buffer, the pipeline and its cancellations, the transcript file, voices, names, calls, echo, terms, the download, and dragging the real subtitle window.

By hand, on the user's Mac:

| Check | Command |
|---|---|
| Played noise comes back whole; devices come and go, the capture dies | `scripts/bench.sh loopback`, `scripts/bench.sh disrupt` |
| Recordings through the real models: text, latency, memory | `titron-models` |
| The app quits cleanly at seven moments, from the start to after the models are loaded | `scripts/check_quit.sh` |
| Texts without a translation, Cyrillic outside its places | `scripts/check_strings.sh`, `scripts/check_cyrillic.sh` |

## Risks

| Risk | What we do |
|---|---|
| The author of the Translate Gemma 4 Sub weights may delete them, then new users cannot download the translator | the licence, Apache 2.0, allows a copy of our own; the revision and SHA-256 are pinned, so the file cannot be changed unnoticed |
| audio.cpp has existed since June 2026, version below 1.0 | version and SHA-256 are pinned in `scripts/audiocpp.sh`; the Apache 2.0 license allows a fork; the `SpeechSession` protocol isolates a replacement |
| An error inside audio.cpp or llama.cpp terminates the whole app | no crashes in 42 minutes of continuous speech; if they appear, move the engines to XPC |
| IT terms are distorted in ASR and translation | three previous phrases in the translator request |
| Without a Developer ID the system warns about the app and may reset permissions | one permanent certificate for all builds, the releases included; the Developer ID is an open question |
