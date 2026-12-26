# Decisions

## Approved by the user

| Date | Decision |
|---|---|
| 22.12.2026 | Write the app from scratch, using ready-made ML libraries |
| 23.12.2026 | Speech recognition: GigaAM v4 RNN-T. Translation: Hy-MT3 1.8B, 7B as an option |
| 23.12.2026 | MLX runtime, minimum macOS 26 |
| 23.12.2026 | The app is not sold, the licence is AGPL-3.0 |
| 24.12.2026 | English speech → Russian text: GigaAM v4 RNN-T; Translate Gemma 4 Sub E4B on 48 GB, E2B on 16 GB. Cancels the choice of Hy-MT3 |
| 24.12.2026 | Architecture and ADR 1–7, start of stage 2 |
| 24.12.2026 | Start of stage 3 with a check of two models in one process |
| 24.12.2026 | Start of stage 4, deletion of downloaded models that are not needed |
| 24.12.2026 | The translator runs in llama.cpp, not in MLX: the GGUF weights are already published |
| 24.12.2026 | Translate Gemma 4 Sub E4B is the main model on 16 GB too, E2B is the lighter option. Start of stage 5 |
| 24.12.2026 | Stage 5 accepted. Our own subtitle window and menu instead of the terminal ([plan](DESIGN.md)). Start of stage 6. |
| 24.12.2026 | Stage 6 accepted. Start of stage 7 with mistakes like "cache / cash" |
| 24.12.2026 | Stage 7 accepted. A Dock icon is not needed, the subtitle window still hides after a minute without words |
| 24.12.2026 | Start of stage 8 with saving transcripts to files, off by default |
| 24.12.2026 | Speaker labels and grammatical gender in the translation are not done for now. Come back after a group call: if the file does not make clear who is speaking, mark the change of voice in it ([measurement](BENCHMARKS.md)). We will not detect sex by voice |
| 24.12.2026 | The user's words from the microphone are saved to the transcript file, they are not on the screen, off by default. We do not use Apple voice processing: by Anarlog's measurements it makes the call 8 dB quieter. Echo is removed by comparing words by time ([measurement](BENCHMARKS.md)) |
| 24.12.2026 | A short menu and a separate settings window, the interface in Russian and English ([design](DESIGN.md)). Two steps: first the menu, the window, the languages and deletion of the model that is not needed, then updates of the app and the models |
| 24.12.2026 | Two views of the subtitle window, bar and column, with a switch icon on the window and items in the menu ([design](DESIGN.md)) |
| 24.12.2026 | Names and IT words stay in English in the translation and are shown in bold. One shared list with a default set, the user can change it. Words with a familiar Russian translation (latency, deployment) stay in the set ([measurement](BENCHMARKS.md)) |
| 24.12.2026 | Speech recognition moves from MLX to audio.cpp ([ADR 9](adr/0009-audio-cpp-speech.md)). |
| 24.12.2026 | Icons: the "Two Lines" variant of three ([design](DESIGN.md)) |
| 25.12.2026 | No first launch window: the models are downloaded from the settings. The menu has one item to turn the translation on or off ([design](DESIGN.md)) |
| 25.12.2026 | The repository is in English, Cyrillic stays only in the Russian localization and in test data. The `benchmarks` folder leaves git and stays on the user's disk |
| 25.12.2026 | Start of stage 9 with sleep. No meeting summary in the app for now: Claude Code can make it from the transcript file |
| 25.12.2026 | While there are no words, the window shows a speaker and a crossed-out microphone, the "Two Lines" variant of three ([design](DESIGN.md)) |
| 25.12.2026 | After 5 minutes without words and when the translation is off, the translator leaves the memory, speech recognition stays ([measurement](BENCHMARKS.md)) |
| 25.12.2026 | Titron hears all apps, the user unticks the ones not to hear, the choice is remembered. The choice of one app only is removed. Music apps are not left out by themselves: an audiobook may play there. Hearing only the call during a call waits for a check on real calls ([design](DESIGN.md)) |
| 25.12.2026 | Voices are told apart in the transcripts: "Voice 1", "Voice 2" ([how](ARCHITECTURE.md)). Giving them names by hand was made and removed the same day as a complication. Names read from screenshots of the call window are a separate feature |
| 25.12.2026 | A name is guessed when somebody is called by it and answers, with a question mark until the second time. Names are only in the file, in the window a coloured line marks the voices ([design](DESIGN.md)) |
| 25.12.2026 | A phrase of two people is split in the file soon after it is said, so that a summary can tell who said what. 61 borders of 64 are accepted ([measurement](BENCHMARKS.md)) |
| 25.12.2026 | A file for each call, with the names of the people in the name of the file |
| 25.12.2026 | Voices are told apart only while transcripts are saved, without a setting of its own |
| 26.12.2026 | Titron updates itself through Sparkle, new models come with a new version of the app ([ADR 10](adr/0010-sparkle-updates.md)) |
| 26.12.2026 | Review of the whole interface for 0.3.0 ([design](superpowers/specs/2026-12-26-interface-review-design.md)). It cancels the bold terms of 24.12, the crossed-out microphone of 25.12 and the question about updates: Titron always looks for new versions |
| 26.12.2026 | A window About Titron with the author, the links and the whole update inside, as in Chrome. In the menu it is the first item, "Settings…" with a gear is the second, "Update to…" the third. The words "no warranty" are not in it: an author is not bound by their own licence, and its text has them |
| 26.12.2026 | Saving turned on in the middle of a conversation also saves the phrases that are still in the window. The names of the files stay as they are |
| 26.12.2026 | No versions for tablets and phones now |
| 27.12.2026 | Spanish and Brazilian Portuguese besides Russian, in the subtitles, the interface and the README ([design](superpowers/specs/2026-12-27-translation-languages-design.md)). The language is the first row of the settings, variant A of three; the first choice follows the language list of macOS, not the region |
| 27.12.2026 | The translators are not measured again for the new languages: the comparison of the same day is enough. The README gives the speed without the language it was measured in |

## ADR

- [1. Swift without Rust](adr/0001-swift.md)
- [2. MLX as the model runtime](adr/0002-mlx.md)
- [3. Core Audio taps and minimum macOS 26](adr/0003-audio-taps.md)
- [4. Single-pass speech recognition](adr/0004-single-pass-asr.md)
- [5. Translation scheduling](adr/0005-translation-scheduling.md)
- [6. One process and several targets](adr/0006-single-process.md)
- [7. Distribution outside the App Store](adr/0007-direct-distribution.md)
- [8. Translator in llama.cpp](adr/0008-llama-cpp-translator.md)
- [9. Speech recognition in audio.cpp](adr/0009-audio-cpp-speech.md)
- [10. Updates of the app through Sparkle](adr/0010-sparkle-updates.md)
