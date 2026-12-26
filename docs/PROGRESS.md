# Current status

Updated 27.12.2026. Moving to the next stage requires the user's explicit consent.

| Stage | State |
|---|---|
| 0–1. Research, models, architecture | done |
| 2–5. Sound, speech recognition, translation, pipeline | done |
| 6–7. Interface, first complete version | done |
| 8. Transcripts, voices, names, settings, two languages | done |
| 9. Sleep, memory, stability | done, except the checks below |
| 10. Release | version 0.4.0 is on GitHub, not notarized. The versions from 0.2.0 on update themselves |
| Spanish and Brazilian Portuguese | done, released in 0.4.0 |

**Next step:** the open questions of the release, see below. Version 0.4.0 of 27.12.2026 has the subtitles, the interface and the README in Spanish and Brazilian Portuguese ([design](superpowers/specs/2026-12-27-translation-languages-design.md)). Its signature requirement and update key are those of 0.3.0; the update from 0.3.0 itself was not tried. Version 0.3.0 has the reviewed interface ([design](superpowers/specs/2026-12-26-interface-review-design.md)); the user tried it on a real call on 26.12.2026 before the release, without notes on the program or the length.

On 26.12.2026 a copy with another bundle ID and cloned models went through the states of the menu, the window and the settings on this Mac, with synthetic speech: the first download with a pause and a refusal, the second translator, a choice during the start, the failures with their buttons, a taken hot key, a transcript that cannot be written, saving turned on in the middle of a call. The same copy updated itself from a feed on this Mac, 0.3.0 to 0.4.0: a cancelled and a cut download, a wrong signature, no connection, the restart by the button, quitting without it, also during a translation, and a check in the background that opened no window.

On 27.12.2026 a copy with another bundle ID and cloned models went through the new languages on this Mac, with synthetic speech and the interface in Spanish and Portuguese: the first launch with macOS in Spanish of Mexico and of Spain and in Portuguese of Brazil, the menu, the settings, the terms, About Titron, the messages in the subtitle window. The language was changed in the middle of speech, during the start, twice within one start and during a download, and the translator was switched with Spanish chosen: one file, no phrase in two languages, the last choice wins, quitting is clean ([time](BENCHMARKS.md)).

## Release

`scripts/dmg.sh` builds `.build/Titron-<version>.dmg`, the version number is in `scripts/app.sh`, [README.md](../README.md) and its translations are for the users, the licences of the libraries are inside the app. Titron started from the DMG on this Mac, loaded both models and quit. With the mark of a downloaded file macOS stopped it, because the app is not notarized; "Open Anyway" was not tried.

`scripts/appcast.sh` builds that DMG and `.build/appcast.xml`, by which the installed copies find the version. For a release: raise the version in `scripts/app.sh`, run `scripts/appcast.sh`, attach both files to an ordinary release `v<version>`, not a pre-release. Then run `gh workflow run site.yml -R stanislav-petryashov/titron.app`: [titron.app](https://titron.app) takes the version, the link to the DMG and the notes from the release. Without the command the site does it once a day. The private key is in the login keychain of the author's Mac under the name `titron`. It and the `.signing` folder need a backup, see [ADR 10](adr/0010-sparkle-updates.md).

On 26.12.2026 two test copies with another bundle ID and a feed on this Mac went through an update in `/Applications`: 0.1.1 became 0.1.2 and started again, the signature requirement stayed the same, a damaged archive was refused.

`.github/workflows/build.yml` runs the tests and builds a DMG on GitHub for every change to `main`. That DMG is only for trying: its certificate is new each time, so macOS would forget the audio permission after an update. The DMG of a release is built on the author's Mac.

The three drawn pictures in `docs/images` are made by `benchmarks/pictures/scenes.py`; the column, the bar and the settings are photographs of the app with synthetic voices.

Open: Developer ID or not, the hardened runtime, texts for contributors and for reports of security problems, our own copy of the llama.cpp build and of the translation models.

## Not checked

- **Hardware:** a Mac with 16 GB, M1–M4, macOS 26, AirPods and other outputs, a second display.
- **Calls:** a group call in Zoom, Teams, Meet or a browser: the borders of the files, the voices together with the microphone, saving turned on in the middle of a call, people who interrupt each other, whether the others see the subtitles. Zoom and browsers may hide the microphone behind their own device, then the user's words are not saved.
- **Failures:** a full disk, a GPU failure, a broken microphone, a lost connection during a download, a full download on a clean Mac.
- **Updates:** a release from GitHub, the audio permission after an update, the update of a copy opened from the disk image.
- **Interface:** see [DESIGN.md](DESIGN.md). In the voice line also more than two voices, the large text and VoiceOver.
- **Languages:** no native speaker has read the Spanish and Portuguese interface, README and subtitles.
- **Quality:** the translation was judged by models, not by people. A sheet of 24 phrases for a person: `benchmarks/stage05/results/blind.html`.

## Known

- When the voice model takes two similar voices for one, both get one name, even without a question mark.
- In the file a phrase that began 1–2 s earlier may stand below a later one of the other speaker.
- Accented English is sometimes written in Cyrillic.
- A phrase without a full stop waits up to 2 s for its final translation; the draft is visible.

## Postponed

- Search in the list of terms; a note that the lighter translator downloads sooner.
- Names read from screenshots of the call window.
- Hearing only the call during a call. The code is in `benchmarks/call-detection.patch` on the user's disk: one imitation of three did not notice the call, one lost its sound. Before it returns, `scripts/run.sh titron-bench apps` has to show who listens and who plays in real calls.
- Russian speech, processing after the meeting, VibeVoice Streaming 1.5B.

## Environment

Xcode 27.3 with the Metal Toolchain. `xcode-select` points to the Command Line Tools, so the build needs `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`. `scripts/audiocpp.sh` is needed once before the first tests, `run.sh` calls it itself. The `benchmarks` folder exists only on the user's disk.
