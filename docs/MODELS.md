# Models

Quality and speed: [BENCHMARKS.md](BENCHMARKS.md). The set was approved 24.12.2026, the voice model 25.12.2026.

## Set

English speech becomes text in Russian, Spanish or Brazilian Portuguese; both translators serve all three ([measurement](BENCHMARKS.md)). Russian speech and post-meeting processing are deferred.

| Speech recognition | Translation: draft and final | Memory of the two, GB |
|---|---|---:|
| GigaAM v4, 320 ms | Translate Gemma 4 Sub E4B, recommended from 16 GB of memory | 5.9 |
| GigaAM v4, 320 ms | Translate Gemma 4 Sub E2B, lighter | 3.8 |

Nemotron 3 Diarization tells the voices apart while transcripts are saved.

| Files that Titron downloads | Licence |
|---|---|
| [GigaAM v4](https://huggingface.co/amx-community/GigaAM-v4-GGUF) | MIT |
| [Translate Gemma 4 Sub E4B](https://huggingface.co/17slever17/translate-gemma-4-sub-e4b-GGUF), [E2B](https://huggingface.co/17slever17/translate-gemma-4-sub-e2b-GGUF) | Apache-2.0 |
| [Nemotron 3 Diarization](https://huggingface.co/audio-cpp/Nemotron-3-Diarization-GGUF) | OpenMDW-1.1 |

Yandex-8B remains the option for maximum quality by MetricX: in a blind test it equals E4B, but its license restricts work with personal data. The option for 16 GB was chosen from a slowed-down run and has not been tested on such a Mac. The Sub E2B and E4B weights were trained by a private author, 17slever17, from `google/gemma-4-E2B-it` and `google/gemma-4-E4B-it`. Checked 25.12.2026 on pieces of 222 of about 2,000 tensors of each: all outside the text layers are the same as at Google bit for bit, the weights of the text layers differ by 1–2%, as after further training. The E4B file in the app is closer to the weights of the author than to those of Google in 13 places of 13; the E2B file was not compared. The training data is not named. Script: `benchmarks/stage04/origin.py` on the user's disk.

## All tested models

Size: files on disk in the tested compression. Licenses were checked against the Hugging Face cards on 23.12.2026.

| Model | Role | Languages | Size, GB | License | Decision | Why |
|---|---|---|---:|---|---|---|
| GigaAM v4 RNN-T | speech recognition | RU, EN | 0.3 | MIT | use | fewest errors on calls among the streaming ones, fast text on the fly |
| Whisper Large V3 Turbo | speech recognition | RU, EN | 1.6 | MIT | no | does not improve the final Russian text; return to it for Russian IT speech |
| Parakeet Unified 0.6B | speech recognition | EN | 1.2 | NVIDIA Open Model License | fallback | second place on English IT speech, no Russian |
| GigaAM Multilingual v2 | speech recognition | RU, EN | 1.6 | MIT | fallback | phrases slightly more accurate than v4, slower on the fly |
| Cohere Transcribe 2.0 | speech recognition | EN | 2.6 | Apache-2.0 | no | accurate on ordinary speech, no Russian and no on-the-fly mode |
| Cohere Transcribe 2.0 nano | speech recognition | EN | 0.6 | Apache-2.0 | no | same as the full version: no Russian and no on-the-fly mode |
| Parakeet Ultra | speech recognition | RU, EN | 1.3 | CC-BY-4.0 | no | the dictionary does not help |
| Ribbon 1 | speech recognition | RU, EN | 0.5 | AGPL-3.0 | no | barely better than Whisper on IT speech |
| Qwen3-ASR 1.7B | speech recognition | RU, EN | 2.5 | Apache-2.0 | no | weaker than Whisper on Russian IT speech even with hints |
| Voxtral Realtime 4B | speech recognition | RU, EN | 3.2 | Apache-2.0 | no | 5.8 GB of memory, only 2–3 times faster than speech |
| Nemotron 3.5 ASR 0.6B | speech recognition | RU, EN | 1.3 | OpenMDW-1.1 | no | more errors than GigaAM, especially on Russian |
| Apple SpeechTranscriber | speech recognition | EN | in the system | part of macOS | no | no Russian, poor at recognizing names |
| TinyASR | speech recognition | RU, EN | 0.03 | Apache-2.0 | no | the Russian translation of IT speech is worse than after GigaAM v4, more errors on calls and meetings |
| Fluid Speech Pro | speech recognition | RU, EN | 0.8 | CC-BY-4.0 | deferred | no on-the-fly mode, the final Russian text is no better; keeps English terms in Russian IT speech, for post-meeting processing |
| Nemotron 3 Diarization | telling voices apart | any | 0.2 | OpenMDW-1.1 | use | 97.9% of words get the right person, up to 8 people |
| S1-mini | text cleanup | EN | 0.5 | Apache-2.0 with a condition about the name | no | does not improve the final Russian text |
| Text Edit 4B | editor | EN | 2.7 | AGPL-3.0 | fallback | fixes terms well, but 1 s per fragment and sometimes false replacements |
| Cleanup 1 | text cleanup | RU, EN | 0.6 | Apache-2.0 | no | weaker than S1-mini |
| Gemma 4 26B-A4B | editor and translation | RU, EN | 15.7 | Apache-2.0 | deferred | for post-meeting processing; in live translation on par with Yandex-8B at 15 GB |
| T-lite 2.1 | editor | RU, EN | 5.0 | Apache-2.0 | no | weaker than Gemma 4 |
| GigaChat 3.1 10B-A1.8B | editor and translation | RU, EN | 6.5 | MIT | no | answers in Russian when asked to fix English; translation slower than Yandex-8B |
| Qwen3 4B 2507 | editor and translation | RU, EN | 2.3 | Apache-2.0 | no | changes facts |
| Yandex-8B-WMT26 | translation | EN→RU | 4.9 | YandexGPT-5-Lite-8B | fallback | best by MetricX, but the license restricts personal data and volume |
| Hy-MT3 1.8B | translation | RU↔EN | 1.0 | Apache-2.0 | no | weaker than Translate Gemma 4 Sub E2B |
| Hy-MT3 7B | translation | RU↔EN | 4.4 | Apache-2.0 | deferred | will be needed for RU→EN: Yandex-8B does not translate into English |
| Qingqiu-MT 9B | translation | EN→RU | 5.6 | Apache-2.0 | no | no better than Yandex-8B and slower |
| Translate Gemma 4 Sub E2B | translation | EN, RU | 3.2 | Apache-2.0 | use, lighter option | twice as fast as E4B, lower quality |
| Translate Gemma 4 Sub E4B | translation | EN, RU | 5.1 | Apache-2.0 | use, by default | on par with Yandex-8B in a blind test, free license |
| PLaMo 3 Translate 2B | translation | EN, RU | 1.8 | PLaMo Community License | no | worse than Translate Gemma 4 Sub E2B on IT speech, no Portuguese, free only for non-commercial use |
| Qwen-MT-Lumen 14.8B | translation | EN, RU | 8.3 | Apache-2.0 | no | worse and slower than Yandex-8B |
| Canary 1B v2 | sound → translation | EN, RU | 1.1 | CC-BY-4.0 | no | one model and 0.16 s, but lower quality and it sometimes loops |
| Hikari-medium | sound → translation | EN, RU | 1.5 | MIT | no | much worse than recognition with a translator, breaks off phrases, no Spanish or Portuguese |
| Gemma 4 E4B | sound → translation | EN, RU | 5.2 | Apache-2.0 | no | some responses without Russian text, 2 s |
| Apple Translation | translation | EN, RU | in the system | part of macOS | no | 0.1 s, but many gross errors in IT terms |
| TranslateGemma 4B and 12B | translation | RU↔EN | deleted | Gemma | no | worse than Hy-MT3 |

Not tested yet: Hy-MT3 30B-A3B (download cancelled: too large for a simple set), VibeVoice Streaming 1.5B (speech recognition).

Rejected without a test: GigaChat 4 37B (non-commercial licence), Nemotron 3.5 Transcribe 30B (not streaming, 20 GB), Index-Translate 9B (no independent en→ru evaluation), Qwen4 35B-A3B (31 GB), Hy-SimulMT, Babelfish-SimulST, LIVoice-Simul, Index-Echo-S2TT, Granite Speech 5.0, Confucius4 and dots.scribe (Russian is not declared), voice2text-cleanup-ru (licence only for someone else's app), Spell-Corrector-RU-4B (spelling, not speech recognition mistakes), Nemotron Speech Streaming EN 0.6B (by FluidAudio's measurements Parakeet Unified is more accurate).

People's scores for en→ru at [WMT26](https://aclanthology.org/2026.wmt-main.48/): Lumen 79.8 (with extra processing, not as a single model), GPT 5.5 76.0, Qingqiu 74.9, Gemma 4 31B 73.7, Yandex-8B 73.0, GPT OSS 20B 49.5. Hy-MT3 came out later.

## License terms

- **Yandex-8B:** per the [text of the agreement](https://huggingface.co/yandex/Yandex-8B-WMT26/raw/main/LICENSE), checked 24.12.2026. Non-commercial use and distribution are free (section I.a). The threshold of 10 million output tokens per month is in the clause on commercial purposes (I.b), which also cover work for the needs of your own company. It is forbidden to obtain, yourself or by assisting others, materials with personal data that violate privacy or trade secrets (II.a). Distribution requires a copy of the agreement and the copyright line (III). Sublicensing is not allowed (I.c). The Yandex name outside this line requires written consent (VII). The GGUF file used for the measurements was posted by a private author, AlbedoExit.
- **S1-mini:** the app must state the name "S1-mini" and the author "Superwhisper".
- **Text Edit and Ribbon 1:** AGPL-3.0, the same as the app's license.

The weights of the models with the decision "no", as well as Yandex-8B and Text Edit 4B, were deleted from disk on 24.12.2026. Sources and revisions for downloading again: `benchmarks/stage05/models.txt` (on the user's disk, not in git).

Revisions and SHA-256 are pinned in `TitronCore/ModelFile.swift`. The app downloads the weights from Hugging Face and does not distribute them itself.
