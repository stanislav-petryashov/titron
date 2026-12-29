# Benchmarks

How well and how fast Titron works, and what the choice of its parts rests on. The scripts, data and raw model answers named here are in `benchmarks` on the user's disk, not in git. Russian words in «» are model output. For WER, MetricX and lost terms lower is better, for chrF and passed checks higher.

**In short,** MacBook Pro M5 Pro, 48 GB: an English word is on the screen after 0.23 s, a Russian word after 0.6–0.7 s, the final translation 0.9 s after the end of a phrase (medians). The two models take 5.9 GB with the accurate translator and 3.8 GB with the lighter one. Other Macs were not measured.

## Stage 5: the app on live audio (24.12.2026)

MacBook Pro M5 Pro, 48 GB, on mains power, release build of `Titron`, Translate Gemma 4 Sub E4B, llama.cpp b13368. The podcasts are played by `afplay`, the app hears them through a Core Audio tap and mutes them. Time is counted from the sound in the air to the ready text in the app, rendering is not included. Command: `scripts/run.sh Titron -seconds <s> -pid <pid>`.

| Metric, p50 / p95 / p99 | Live audio, 7 min 45 s | Live audio, 60 min |
|---|---:|---:|
| English word, s | 0.23 / 0.39 / 0.41 | 0.23 / 0.39 / 0.42 |
| Russian for a word, draft or final, s | 0.55 / 0.95 / 1.47 | 0.56 / 0.96 / 1.34 |
| Final translation after the end of the phrase, s | 0.91 / 5.98 / 9.20 | 0.95 / 5.17 / 7.93 |
| Process memory + weights from the file, GB | 1.4 + 5.2 = 6.6 | 1.4 + 5.2 = 6.6 |
| GPU power of the whole computer, W, average / peak over 5 s | 8.1 / 21.2 | 8.2 / 31.9 |
| Audio lost, s | 0 | 0 |

- 7 min 45 s: 1269 words, 74 phrases, 749 translations, no failures. The p95 of the final translation is set by the 4 longest phrases: they wait for the 2 s pause or the 10 s limit, the draft is visible all that time.
- 60 min (42 min of speech, 3 min of silence, speech again): 10,126 words, 551 phrases, 5856 translations, no failures and no capture restarts. Memory stayed at 1.42 GB in all six reports, one every 10 minutes. The computer may have been in use during this time, so the GPU peak may belong to something else.
- Showing the draft, a recording of pipeline events, 6 podcasts of 45 s each, 46 phrases. Changed words per final word: the whole draft 1.75; only the words on which two drafts in a row agreed, 0.52, of which 0.50 is changed by the final translation. A settled word appears later than the first display by 1.25 s (p50) and 3.07 s (p95), so we do not hide the other words, we show them in grey.
- Reading speed on the same phrases: 15.5 characters of Russian text per second (p50), 22.3 (p90); 31% of the phrases are faster than 17 characters per second, 43% of the translations are longer than 84 characters.
- Translating already after 0.7 s of silence is rejected. Recordings, 6 of 45 s each, 46 phrases: final translation 0.74 s instead of 0.75 s (p50), 4.22 s in both cases (p95), changed words 1741 instead of 1019, requests 470 instead of 411. If the locked beginning is forgotten after a pause, changed words 1257.

## Calmer text and false words (25.12.2026)

MacBook Pro M5 Pro, release build of `titron-models`, Translate Gemma 4 Sub E4B, 6 podcasts of at most 60 s at the pace of speech, 58 phrases, 780 Russian words in the finals. A big change: 4 or more shown words replaced at once. Times are the range of the six recordings.

| Drafts | Changed words per final word | Big changes a minute | Russian for a word, p50 | p95 |
|---|---:|---:|---:|---:|
| shown at once, as before | 1.77 | 19.8 | 0.52–0.61 s | 0.87–1.11 s |
| a change of 2 or more words waits until two drafts agree | 1.17 | 10.4 | 0.63–0.74 s | 1.54–3.34 s |
| the same, but for one draft at most, chosen | 1.32 | 12.8 | 0.60–0.69 s | 1.19–1.41 s |

- About 6.5 of the big changes a minute come from the final translation. They stay: a final with a fixed opening is worse.
- Hiding the last word of a draft, calculated from the first recording: 1.17 changed words and 13.4 big changes a minute, but a word comes 0.32 s later on average, against 0.10 s with the chosen rule.
- False words: 142 system sounds of macOS, each once and three times in a row, then digital silence, 282 files, recognition without the translator. 32 gave a phrase, mostly «Да.». All of them come only when the utterance ends, 1.7–2.1 s after the sound. Dropped now when nothing was heard before: 0 of 282.
- The price: 150 cuts of podcasts of 0.6–8 s lost one word, "Okay."; 60 answers of one word by synthetic voices, cut to the sound itself, lost 8, all of them misheard. In a call the sound rarely turns into digital silence right after a word.
- The subtitle window, pictures about 10 times a second for 40 s of played speech, column: old text mixed with new on 3 of 408 before and 0 of 405 after; Russian over English on 2 and 0.

## Stage 9: resources in silence (25.12.2026)

MacBook Pro M5 Pro, 48 GB, macOS 27.3, on battery, release build, E4B, saving off, podcasts through `afplay`, muted by the tap. CPU is `top` and `ps`, percent of one core; GPU is the load of the whole Mac from `ioreg`. The weights are in the file cache; reading them from a cold disk was not measured.

| State, before the change | CPU, % | Memory, GB | Weights in memory, GB | GPU, % |
|---|---:|---:|---:|---:|
| Speech, 1 min | 9–14 | 0.68–0.70 | 5.1 | 83–90 |
| Silence, the capture is open | 1.6 | 0.63 | 5.1 | 5 |
| Silence, the capture is closed | 1.1–1.2 | 0.63 | 5.1 | from 3, as before the start |

- **The translator leaves the memory,** `-rests 10`, 22 s of speech, 38 s of silence, speech again: resident memory 6.01 → 0.87 GB, the app's own memory 0.63 → 0.39 GB. Speech brought it back, no sound was lost, no translation failed. CPU in silence with the capture open stayed at 1.6%.
- `titron-models rest <E4B>`, 3 rounds: the same phrase takes 0.27 s with the model in memory and 0.56–0.57 s together with reading it again; the text matches.
- **An unticked app is left out,** `titron-bench capture but:<bundle ID>`, quiet noise from a test app and from its helper with an unrelated bundle ID: −120 dB, while the whole Mac gives −64 dB at the same time. Changed in the middle of a capture and back: gaps of 0.11 and 0.07 s, the capture goes on. An app that macOS does not know, for example in a temporary folder, is left out without its helpers.
- Not checked: battery drain of the whole Mac (the sensor gave no usable values), CPU after the translator has left the memory and the capture is closed, a Mac with 16 GB, real songs.

## Scenario runs (25.12.2026)

MacBook Pro M5 Pro, macOS 27.3.1, commit `2f2cb9a`, the E4B translator, one run of each scenario. The other people were synthetic voices played on the Mac, except two real podcasts and a short FaceTime call. The testers polled the text of the window every 0.4–1 s and did not subtract the start of the player, so the delays are upper estimates, not the pipeline's own latency.

| What | Result |
|---|---|
| End of a phrase or question to its final Russian: call with a client, 10 phrases | median 2.3 s |
| The same: short commands, 20 plays | median 1.05 s, 0.6–2.6 s |
| The same: lecture, 22 same sentences at the start and after 33 min of speech | median 1.2 s and 1.5 s, median difference per sentence 0.1 s |
| Launch during speech to the first Russian text | 5.5 s and 3.9 s, one try each |
| Reading speed of real speech, letters per second | 15.7 at 1×, 20.5 at 1.5× |
| Daily call, 66 phrases, 42 gaps under 0.3 s: phrases without a wrong number, name, term or speaker | 43, one reader |
| Footprint over 38 min of speech | 702 MB at the start, 719–741 MB later |
| RSS before and after 5 min of silence | 6.07 GB and 0.90 GB |
| Download of the models | 4.9 MB/s over 103 s |

## Stage 2: audio capture (24.12.2026)

MacBook Pro M5 Pro, macOS 27.3.1, built-in speakers and microphone, 48 kHz, 512 frames per call. Command: `scripts/bench.sh`. Delay: from the capture of the last sample to the delivery of a 100 ms chunk at 16 kHz. Accumulating the chunk itself (up to 100 ms) is not included.

| Source | Duration | Delay p50 / p95 / p99, ms | Lost, s |
|---|---:|---:|---:|
| System audio | 60 s | 8 / 14 / 15 | 0 |
| Microphone, together with system audio | 60 s | 9 / 15 / 16 | 0 |
| A single app | 10 s | 8 / 14 / 15 | 0 |
| System audio, with builds and model benchmarks running alongside | 2 h | 8 / 13 / 15 | 0 |

- Noise played by the same program for 20 s came back whole: the drift over the recording is 2 samples out of 16,000 per second. From scheduled playback to the code 8 ms, p95 14 ms.
- In 2 hours 7199.9 s of 7200 were received, with no gaps and no restarts. For 69% of the time no sound was playing. The Mac ran on battery at first, then on mains power.
- Speakers at 44.1, 48 and 96 kHz: the tap gives 48 kHz every time, the test noise comes back whole. The 16 kHz rate, as with AirPods during a call, cannot be checked without them.
- Rest in silence, 25.12.2026, `scripts/bench.sh rest`, sound of the whole Mac, MacBook Pro speakers, nothing else playing: the capture closed in 3 rounds of 3, and at most 0.1 s of the start of the noise was lost after it opened again (the accuracy is one chunk, 0.1 s). While it was closed, coreaudiod held no sleep assertion (`pmset -g assertions`, once a second).
- `titron-bench disrupt`, temporary devices on top of the built-in ones, 4 runs: the longest break in the audio chunks is 0.34 s when an output is connected and 0.20 s for a microphone; after the capture device is destroyed the sound comes back in 3.0 s.
- Changing the speaker rate does not interrupt the capture. Changing the microphone rate recreates it with a gap of 0.17 s.
- Not checked: AirPods and Bluetooth, a live call, sleep and wake, the echo of the other person in the microphone, capture of Safari alone.

## Stage 8: the user's words from the microphone (24.12.2026)

MacBook Pro M5 Pro, on mains power. Recordings instead of a microphone: the voice of the other person with a delay of 60 ms, room reflections (0.35 s) and noise, loudness −35 and −50 dB. A real microphone was not checked. The rule was chosen on these same recordings. Harness: `scripts/echo.py`.

**The voice of the other person from the speakers.** 6 podcasts of 5 minutes each, only the other person speaks: GigaAM hears 5143 (−35 dB) and 5114 (−50 dB) words of 5189 in the microphone, the word times differ from the original by 0.04 s (p95 0.20). In 5 minutes of noise alone at −55 dB 1 word was recognised.

Quick answers: 6 pairs of recordings, the other person speaks for 10 s, 0.5 s later the user answers with one or two words or for 6 s. Echo −42 dB with a delay of 60 ms (Mac speakers) and 250 ms (Bluetooth speaker).

| Rule | Words of short answers kept, 60 / 250 ms | Words of long answers, % | Other person's words left, % |
|---|---:|---:|---:|
| drop the phrase if half of the words matched in time (±0.5 s) | 2 / 15, 0 / 16 | 74.5 / 69.1 | 7.0 / 4.2 |
| strike out the matched words, keep runs of 3 words or more | 5 / 15, 10 / 16 | 97.0 / 97.2 | 1.6 / 3.1 |
| the same, and keep the words during which the Mac was not saying anything (chosen) | 15 / 15, 16 / 16 | 100 / 100 | 1.7 / 3.1 |

A phrase with 1–2 matches is not changed: identical frequent words match by chance. If both speak at once and there is no echo (headphones), 99.4% of the user's own words are kept. A delay longer than 0.5 s (AirPlay) breaks the rule: the voice of the other person is recorded as the user's words.

**The cost of the second track.** The whole program, 62 s, both tracks speak without stopping:

| | One track | Two |
|---|---:|---:|
| Word in English, p50 / p95, ms | 215 / 355 | 237 / 382 |
| Word in Russian, p50 / p95, ms | 538 / 894 | 552 / 935 |
| Program memory, GB | 1.49 | 1.52 |
| CPU power, W | 0.17 | 0.26 |

One run each, GPU power was not measured. The check of whether the microphone is busy takes 7 ms once a second.

## Stage 8: who is speaking (24.12.2026)

Model [Nemotron 3 Diarization](https://huggingface.co/nvidia/Nemotron-3-Diarization) (NVIDIA, OpenMDW-1.1, up to 8 voices), [BF16 GGUF](https://huggingface.co/audio-cpp/Nemotron-3-Diarization-GGUF), 199 MB, in audio.cpp 0.9.9 on Metal, latency profile `low`, 0.72 s of sound per call. MacBook Pro M5 Pro. Recordings: 6 podcasts of 10 minutes each (5:00–15:00), the speaker names are from the reference transcripts.

- Words attributed correctly: 97.9% of 9222; in turns of up to 10 words 92.7% of 109. In one podcast the model merged two people. In MLX, after Opus at 16 kbit/s, the share is the same: 97.9%.
- 10 minutes of sound take 19–21 s of work, one call 23 ms. Memory +375 MB with the 58 MB of the recording itself; in one stream of an hour it does not grow. With more than eight people the model gives several of them one number.
- The library reports a turn only when it has ended: a change of the voice is known 6.3 s after the first word of the new person (median), up to 80 s. The label comes within 2.6 s after the end of a phrase for half of 497 phrases, within 10 s for three quarters. With the profile `ultra_low` half come within 0.6 s, at three times the work.
- Borders between people: the model finds 63 of 64. A pause of 1 s finds 7 of the 25 borders without a full stop and cuts 122 sentences in the middle.
- In the app, 170 s with four people, one run with the model and one without: a word in Russian after 568 and 573 ms (p50), 965 and 969 ms (p95); memory 0.98 and 0.75 GB beside the mapped files, CPU 0.18 and 0.15 W.
- Not measured: real calls, interruptions, power of the GPU.

**Five voices and two (25.12.2026).** Recordings with a known answer, sent through Opus at 16 kbit/s and played to the app without sound, one run each. A phrase is right when its labels are exactly the people whose words are in it. A turn that reaches less than 0.5 s into a phrase is ignored: without this rule 14 of 22 were right in the first row. Harness: `stage08/calls.py`, `stage08/judge.py`.

| Recording | People | Voices found | Right phrases |
|---|---:|---:|---:|
| glued sentences of five real people, 116 s | 5 | 5 | 16 of 20 |
| part of a podcast, two real people, 85 s | 2 | 2 | 15 of 17 |
| script, two synthetic voices, 44 s | 2 | 2 | 13 of 14 |
| script, five synthetic voices, 79 s | 5 | 5 | 16 of 20 |

The model takes similar synthetic voices for one: in five sets of voices it always mixed at least two people.

**Names guessed from the talk (25.12.2026).** Six full podcasts, 18 people, perfect text.

| Rule | Named right | Wrong at the end | Wrong for some time |
|---|---:|---:|---:|
| one answer | 10 | 1 | 2 |
| two answers | 6 | 0 | 1 |

**One person per entry (25.12.2026).** The six podcasts, recorded words and turns, went through the real `Transcript` with dummy Russian; 9222 words matched the reference. A border is found when an entry starts within one word of it. Harness: `stage08/replay`.

| | Whole phrases | Split |
|---|---:|---:|
| borders between people at the start of an entry | 44 of 64 | 61 of 64 |
| words under the name of the right person alone | 94.3% | 98.1% |
| entries with two names | 19 of 584 | 0 of 607 |
| entries with two words or more of another person | 20 | 4 |
| cuts inside the speech of one person | | 1 |

- The three missed borders have two words of a person at the edge of a phrase or two people speaking at once. The 0.5 s rule is not the reason: with 0, 0.2 and 0.3 s also 61.
- All words stayed in the same order, the guessed names did not change. The slowest step of `Transcript` took 12 ms, with plain labels instead of the localized ones of the app. With localized labels a step after an hour of made-up talk of four voices takes 28 ms (`-O`).
- In the app, the recordings above, one run each. Word in Russian, p50 / p95, before and after: glued 565 / 1171 and 565 / 1120 ms, two real people 565 / 964 and 552 / 942 ms, two synthetic voices 496 / 982 and 499 / 948 ms. All parts were translated before the end of the sound.

## When the voice line takes its colour (25.12.2026)

Calculated from streaming runs of the voice model on ten recordings and the recorded times of the words, not measured in the app. The final translation is taken to come 0.8 s after the last word. From the first word of a phrase to its colour, median / p95.

| | After the final translation, as before | At the first turn of 1 s or more inside the phrase |
|---|---:|---:|
| Calls, 92 phrases | 3.9 / 10.3 s | 3.3 / 7.2 s |
| Podcasts, 351 phrases | 12.8 / 46.4 s | 6.5 / 40.4 s |

- Coloured while still being said: 21 of 92 and 131 of 351, before none. Wrong first colour: 0 and 3, as before.
- The model tells only about turns that have ended. Ways to make it answer sooner merge people: with 3–6 short mutes in a call the right share of the time falls from 100% to 69–73%.
- In the app, one recorded call: 908 MB with saving on and 679 MB with saving off, when the voice model is not loaded.

## English terms in the translation (24.12.2026)

Question: will the terms stay in English if they are named to the translator, and what does it cost. MacBook Pro M5 Pro, 48 GB, llama.cpp b13368, three previous phrases. Some of the runs were on battery. Harness: `scripts/terms_mt.py`, term search `scripts/terms.py`, list `Packages/Titron/Sources/TitronCore/BuiltInTerms.swift` (551 terms then). "Dense set": 56 written phrases with frequent terms (`term_cases.json`).

| Model and phrases | Without a hint, terms kept | With the terms of the phrase in the rules | p50 / p95 without | p50 / p95 with |
|---|---:|---:|---:|---:|
| E4B, 412 podcast phrases | 101 of 136 | 132 of 136 | 0.45 / 0.78 s | 0.50 / 0.83 s |
| E2B, 412 podcast phrases | 101 of 136 | 129 of 136 | 0.23 / 0.41 s | 0.25 / 0.43 s |
| E4B, dense set | 31 of 92 | 80 of 92 | 0.40 / 0.54 s | 0.38 / 0.52 s |
| E2B, dense set | 30 of 92 | 78 of 92 | 0.22 / 0.29 s | 0.20 / 0.26 s |

- The app (`titron-models phrases`, E4B): 132 of 136 and 81 of 92. The search in Swift and Python matched on 2656 texts, 0.04 ms per text. Do not compare the speed of this run: builds were running alongside.
- MetricX on 412 phrases is worse by 0.20 (+0.02..+0.39). The windows that gained English words became worse; the other changed windows are better by 0.11.
- Side effects: «drain'ить», a lost plural ("worker node"), one question became a statement. In "Not that I have personally used Redis", heard as "know that", the previous translation guessed the negation, the new one did not.
- Without a hint names were kept in 97 cases of 104, ordinary IT words in 1 of 29; with it 104 and 25.
- Not checked: a human reading the translation, a Mac with 16 GB.

## Stage 7: misheard words (24.12.2026)

GigaAM sometimes writes cash instead of cache. Harness: `scripts/misheard.py` (the phrases and control cases were written before the run) and 412 podcast phrases through `titron-models phrases`.

| Hint in the prompt, Sub E4B, one previous phrase | Fixed, of 26 | Control, of 14 |
|---|---:|---:|
| without a hint | 14 | 13 |
| "the speech was recognised on the fly, correct by meaning" | 14 | 13 |
| topic "software development" | 17 | 12 |
| both | 18 | 12 |

- The hints are not turned on: the general one does not help, the topic spoils ordinary speech ("no python at the zoo" → Python).
- Three previous phrases instead of one, 412 phrases: cash is understood correctly in 6 places of 6 instead of 5, "mangurs" → «главной горутине» instead of «мангурам». "Risk conditions" (race) and "a test" (Vitess) are not fixed. MetricX 7.05 instead of 7.40, difference −0.34 (−0.75..+0.05), unreliable. No numbers were lost. One phrase became worse: "why don't I just use" → «зачем мне использовать».
- Speed, on battery, 6 podcasts of 30 s each, 441 words, 25 phrases, three phrases and one, p50 / p95: Russian for a word 0.55 / 0.95 and 0.55 / 0.94 s; final translation 0.81 / 4.22 and 0.82 / 4.22 s. Process memory 1.50 and 1.41 GB.
- Without context, at the start of a conversation, cash is still translated as money.

## Stage 4: the translator in llama.cpp (24.12.2026)

MacBook Pro M5 Pro, 48 GB, on mains power, release build of `titron-models`, llama.cpp b13368, 6 podcasts of 80 s each at the pace of speech, 1311 words, 76 phrases, a draft every 0.5 s. Q4_K_XL files.

| Metric, p50 / p95 / p99 | Translate Gemma 4 Sub E4B | Translate Gemma 4 Sub E2B |
|---|---:|---:|
| English word on screen, s | 0.22 / 0.38 / 0.41 | 0.22 / 0.38 / 0.41 |
| Russian for a word, draft or final, s | 0.58 / 1.01 / 1.28 | 0.49 / 0.86 / 1.04 |
| Final translation after the end of the phrase, s | 0.81 / 4.45 / 8.90 | 0.66 / 4.37 / 8.83 |
| Process memory + weights from the file, GB | 1.4 + 5.1 = 6.5 | 1.4 + 3.2 = 4.6 |
| GPU power of the whole computer, W, average / peak over 5 s | 7.2 / 15.7 | 3.7 / 7.5 |
| CPU power of this process, W | 0.15 | 0.12 |
| MetricX, 412 phrases, lower is better | 7.40 | 8.21 |
| Obvious errors in numbers, 40 phrases | 0 | 4 |

- The weights are read from the file through memory mapping, so the system's "Memory" counter does not show them. The second term: the resident part of the mapped files (`task_vm_info.external`), it matches `vmmap`.
- GigaAM and llama.cpp do not get in each other's way: the first 135 translations take 176 / 305 ms together with GigaAM and 185 / 307 ms without it, the recognition delay does not change (a separate run, 8 minutes). GPU power with GigaAM alone 0.2 W.
- Personal and product names, 117 phrases, by reading: E4B lost nothing, wrote "Kafka" as «Кафка» five times, once «Рян» instead of «Райан». E2B once took a name for a place.
- E2B errors in numbers: "3 times a year" → «каждые 3 месяца», "around 20" → «в 2020 году», "year, 2 years" → «год или два назад», a question about three machines became a statement. Once a negation became its opposite ("caching would not get you there").
- Names, numbers and negations were read by one judge, a language model. All the phrases are from podcasts about programming.

## GigaAM v4 in audio.cpp instead of MLX (24.12.2026)

Question: can recognition work without MLX. MacBook Pro M5 Pro, 48 GB, on mains power. [audio.cpp](https://github.com/0xShug0/audio.cpp) v0.9.9 (ggml, Apache 2.0), prebuilt library for Mac, Metal, file `gigaam-v4-rnnt-q8_0.gguf` from [amx-community/GigaAM-v4-GGUF](https://huggingface.co/amx-community/GigaAM-v4-GGUF). MLX: `gigaam-swift` 0.4.1, as in the app. Both runtimes in one trial program, 320 ms, packets of 100 ms. The program is not in the repository.

| Metric | MLX | audio.cpp, Q8 |
|---|---:|---:|
| WER, English IT speech, 42 min | 12.22 | 12.29 |
| WER, FLEURS EN / Earnings22 / AMI / FLEURS RU | 9.36 / 9.61 / 12.52 / 8.29 | 9.30 / 9.71 / 12.52 / 8.18 |
| WER, Russian IT speech, 35 min | 28.4 | 28.3 |
| Word on screen, s, p50 / p95 / p99, 177 words | 0.21 / 0.38 / 0.41 | 0.21 / 0.37 / 0.41 |
| Memory, one track / two, GB | 1.14 / 1.15 | 0.38 / 0.64 |
| Model file, MB | 486 | 271 |
| Together with the E4B translator, 3 podcasts of 80 s each: memory, GB | 1.49 | 0.74 |
| the same: Russian for a word, s, p50 / p95 | 0.53 / 0.93 | 0.52 / 0.92 |
| the same: end of phrase → final translation, s, p50 / p95 | 0.77 / 4.46 | 0.77 / 4.47 |
| the same: GPU power of the whole computer, W | 7.1 | 6.9 |

- The texts differ from MLX in 0.25–0.42% of the words. The F16 file: 0.07–0.15%, WER 12.19 on English IT speech, memory 0.59 GB.
- Without the GPU (`cpu`, Q8, 4 threads): word 0.20 / 0.36 s, memory 0.30 GB, CPU 0.20 W against 0.06 W for MLX and 0.01 W for audio.cpp on Metal. The GPU power of recognition is 0.1–0.3 W, this is the idle level, it cannot be compared.
- audio.cpp and llama.cpp work in one process, the ggml symbols of audio.cpp are hidden.
- Not checked: a Mac with 16 GB and an M1, a real microphone, the signature of the library inside the app, several hours in a row.

## Stage 3: both models in one Swift process (24.12.2026)

MLX, later replaced by audio.cpp and llama.cpp. MacBook Pro M5 Pro, 48 GB, on mains power, 6 podcasts of 80 s each at the pace of speech.

- The two models do not get in each other's way: the first 133 translations take 137 / 216 ms (p50 / p95) together with GigaAM and 135 / 219 ms without it.
- GigaAM in Swift and Python matches: on 42 minutes of IT speech 7 words of 7316 differ, the WER is the same (12.25%).
- Translate Gemma 4 Sub E4B, 412 phrases: MetricX 7.45 in MLX (4 bits, 3.9 GB) and 7.39 in llama.cpp (Q4_K_XL, 5.1 GB), difference +0.06 (−0.28..+0.44). Numbers, 40 phrases: MLX made errors in 4, GGUF gave no obvious errors; too few for a conclusion.

## TinyASR instead of GigaAM v4 (29.12.2026)

Question: can a 32 MB recogniser replace GigaAM v4. [TinyASR](https://huggingface.co/TelegramMessenger/TinyASR) only recognises speech, it does not translate. MacBook Pro M5 Pro, 48 GB, CPU, 4 threads, Python package `tinyasr` 0.2.0 with the published INT4 pack `en-ru-uk`, packets of 100 ms, virtual clock. The Mac went from battery to mains power between the runs, so the speed is approximate. GigaAM: the saved run of 23.12.2026, 320 ms, MLX. The clips are those of stage 0.5. Script: `asr_tiny.py`.

| On the fly | TinyASR | GigaAM v4 |
|---|---:|---:|
| WER, FLEURS EN / FLEURS RU | 9.52 / 8.92 | 9.33 / 8.24 |
| WER, calls (Earnings22) / meetings (AMI) | 12.73 / 16.97 | 9.40 / 12.52 |
| WER, English IT speech, 42 min | 9.82 | 12.25 |
| the same: substitutions + deletions / insertions | 4.3 / 5.5 | 4.2 / 8.1 |
| the same: names recognised, of 106 | 76 | 83 |
| WER, Russian IT speech, 35 min | 25.1 | 28.4 |
| Word first shown, calls, s, p50 / p95 | 0.08 / 0.95 | 0.31 / 0.59 |
| Word no longer changes, calls, s, p95 | 1.82 | 0.59 |
| MetricX after Translate Gemma 4 Sub E4B, IT | 6.75 | 6.10 |
| the same, FLEURS | 2.83 | 2.73 |

- The Russian text is worse with TinyASR on IT speech by 0.65 (+0.23..+1.06); on FLEURS no difference is visible (−0.29..+0.52).
- The lower WER on English IT speech comes from the insertions: TinyASR leaves out "you know" and repeated words, and the reference is edited for reading. Without fillers and repeats the calls are still worse by 0.8 to 2.9 points and the meetings by 0.2 to 4.7 (`score_clean.py`).
- On the whole clip TinyASR is not better than on the fly: 13.10 on calls, 23.10 on meetings, 24 empty answers of 700, almost all on clips of about 2 s. The pack `en-es-it-pt` is weaker in English: 15.29 / 18.31 / 31.23 on FLEURS, calls and meetings.
- The scorer counted "..." as a word. Corrected on 29.12.2026, here and for GigaAM: on calls it has 9.40 instead of 9.55. The older tables keep the old count.
- Not checked: the power draw, the app, a blind rating of the translations.

## Hikari, Fluid Speech Pro and PLaMo 3 Translate (30.12.2026)

Question: does any of the three models found on 29.12.2026 improve the app. MacBook Pro M5 Pro, 48 GB, on mains power. The clips and the scores are those of the simple chain below. The interval is the difference from the first row, on the same clips.

| Chain, English speech → Russian text | MetricX, IT | MetricX, FLEURS |
|---|---:|---:|
| GigaAM v4, whole phrase → Translate Gemma 4 Sub E4B | 5.98 | 1.99 |
| Fluid Speech Pro, whole phrase → Sub E4B | 6.19 (−0.16..+0.56) | 1.89 (−0.35..+0.16) |
| GigaAM v4, whole phrase → Sub E2B | 6.43 (+0.05..+0.84) | 2.38 (+0.09..+0.69) |
| GigaAM v4, whole phrase → PLaMo 3 Translate 2B | 6.71 (+0.25..+1.16) | 2.39 (+0.15..+0.64) |
| Hikari-medium, audio → Russian on the fly | 11.34 (+4.60..+6.13) | 9.24 (+6.36..+8.09) |

- **Hikari-medium** (MLX, exact mode, context 337, the penalties of the authors' client, `speech_hikari.py`): computing takes 0.51 of the length of the sound, memory 2.4 GB, the first text 1.3 s after the start of a clip (median). It breaks off: 9 empty answers of 317, 24 shorter than half of the E4B translation. It confuses words: cache → cash, tiger can climb → climbing on tigers. Without the penalties, on 60 clips, no difference is visible (IT −0.88..+2.66, FLEURS −1.63..+1.75).
- **Fluid Speech Pro** (MLX, 8 bits, `asr_fluid.py`) has no mode on the fly. WER against GigaAM v4 on the whole phrase: FLEURS EN 6.05 and 6.51, calls 10.13 and 8.15, meetings 10.89 and 10.05, FLEURS RU 7.87 and 7.08, English IT speech 12.53 and 10.72, Russian IT speech 26.5 and 27.0. In Russian IT speech it writes 109 of 245 English terms in Latin letters and loses 46; GigaAM v4 writes 34 and loses 99.
- **PLaMo 3 Translate 2B** (Q4_K_M, llama.cpp b13368): 1.06 s for a Russian fragment (median), 2.1 GB. Spanish: MetricX 6.74 on IT speech against 5.62 for E4B and 6.19 for E2B, 2.50 on FLEURS against 2.38 and 2.65. It has no Portuguese: asked for it, it answered in Indonesian.
- Not checked: a blind rating, the app, an hour in a row.

## English speech → Spanish and Portuguese (27.12.2026)

Question: which translator to take for these languages. MacBook Pro M5 Pro, 48 GB, on mains power, llama.cpp b13368, Hy-MT3 in MLX (4 bits). The input is the saved text of GigaAM v4, whole phrases, no previous phrases: the conditions of the chain table below. The prompts name "Spanish" and "Brazilian Portuguese". Harness: `lang.sh`, `lang.py`, `e2e_score.py --lang`, `blind_merge.py`.

MetricX as below: 0 is best. FLEURS: 148 phrases with a Latin American Spanish reference, 149 with a Brazilian one. Blind rating: 40 IT clips, 0–100, the average of two judges (Claude Opus and Sonnet). No person has read the translations.

| Language | Translator | MetricX, IT | MetricX, FLEURS | Blind rating | Time, s, p50 / p95 | IT terms left in English |
|---|---|---:|---:|---:|---:|---:|
| Spanish | Translate Gemma 4 Sub E4B | 5.62 | 2.38 | 76.3 | 0.91 / 1.30 | 109 of 141 |
| Spanish | Translate Gemma 4 Sub E2B | 6.19 | 2.65 | 73.8 | 0.50 / 0.72 | 114 of 141 |
| Spanish | Hy-MT3 7B | 6.66 | 2.34 | 74.5 | 1.16 / 1.80 | 111 of 141 |
| Portuguese | Translate Gemma 4 Sub E4B | 5.84 | 2.25 | 76.7 | 0.94 / 1.31 | 113 of 141 |
| Portuguese | Translate Gemma 4 Sub E2B | 6.07 | 2.51 | 72.7 | 0.53 / 0.76 | 119 of 141 |
| Portuguese | Hy-MT3 7B | 6.83 | 2.13 | 74.5 | 1.24 / 1.89 | 114 of 141 |

- E4B is first in both languages by MetricX on IT speech and by the blind rating. Hy-MT3 7B is worse on IT speech by 1.04 (+0.73..+1.34) in Spanish and 0.99 (+0.63..+1.37) in Portuguese; on FLEURS no difference is visible.
- Blind rating over both languages, against E4B: E2B −3.3 (−5.4..−1.2), Hy-MT3 7B −2.1 (−4.4..+0.2).
- Common serious errors: misheard words that all three translate as heard (Go → code, evolved → Volved, Vitess → tests), and literal IT terms (hits, pages, swarm mode).

**The way Titron asks, 27.12.2026.** A search for faults, not a measurement of quality: the run above had neither previous phrases nor the list of terms, and Titron gives both. 412 phrases of IT podcasts, `titron-models phrases`, Q4_K_XL, the same Mac on battery power, one run each. A script flagged empty answers, other alphabets, another language and lost digits; every flagged phrase was read, and 21 even ones of each run. Another program loaded the processor now and then, so small differences in time mean nothing.

| Translator | Language | Flagged | Real faults among them | Time, s, p50 / p95 |
|---|---|---:|---:|---:|
| E4B | Spanish | 13 | 0 | 0.48 / 1.05 |
| E4B | Portuguese | 12 | 0 | 0.42 / 0.75 |
| E4B | Russian | not read | | 0.48 / 0.86 |
| E2B | Spanish | 12 | 1 | 0.26 / 0.65 |
| E2B | Portuguese | 11 | 0 | 0.31 / 0.74 |
| E2B | Russian | not read | | 0.27 / 0.49 |

- No empty answer and none in a wrong language. The false flags are numbers written as words and two wrong guesses of the language detector.
- The fault: "3 times a year" became "cada tres meses", every three months.
- Seen in the trial of the app: E4B wrote "desplegémoslo" for "despleguémoslo", both times the phrase was played.
- Changing the language in live speech, the same Mac, one time: the English text is back after 0.7 s, the first translation in the new language after 2.3 s.

## English speech → Chinese (27.12.2026)

Question: how well the translators do Simplified Chinese. Titron does not offer this language yet. The Mac, the input, the harness and the judges are those of the Spanish and Portuguese comparison above, on mains power; the prompt names "Simplified Chinese". FLEURS: 149 phrases with a Mandarin reference. No person has read the translations.

| Translator | MetricX, IT | MetricX, FLEURS | Blind rating | Rated below 50, of 40 | Time, s, p50 / p95 | IT terms left in English |
|---|---:|---:|---:|---:|---:|---:|
| Hy-MT3 7B | 4.11 | 1.71 | 79.0 | 0 | 0.83 / 1.30 | 108 of 141 |
| Translate Gemma 4 Sub E4B | 3.84 | 1.88 | 73.5 | 3 | 0.71 / 1.03 | 104 of 141 |
| Translate Gemma 4 Sub E2B | 4.15 | 2.15 | 66.9 | 6 | 0.45 / 0.67 | 105 of 141 |

- The measures disagree on the first place. Against E4B, Hy-MT3 7B has a blind rating of +5.5 (+1.3..+10.0), each judge puts it first; by MetricX it is worse on IT speech by 0.27 (+0.05..+0.50) and better on FLEURS by 0.17 (−0.34..−0.01).
- E2B is last in both: blind rating −6.6 (−10.1..−3.4) against E4B.
- MetricX of different languages cannot be compared, so these numbers do not say that Chinese is better than Spanish.
- Serious errors of E4B: "explicit" as indecent, "outages" as power cuts, Kafka as the writer. Misheard words spoil all three, as in the other languages.

The way Titron asks, with three previous phrases and the list of terms, 412 phrases, `titron-models phrases` from a copy with Chinese added, one run each, the flagged phrases and 21 even ones read by a model. E4B: 0.33 / 0.55 s, E2B: 0.17 / 0.30 s (p50 / p95). No empty answer, no traditional characters found. E2B made plain errors: "miners" (minor releases) as mine workers, "early 1900s" as the early 19th century.

**Hy-MT3 7B the way Titron asks.** The same 412 phrases, in 126 windows of about 20 s as in "Improved scheme". The official GGUF, Q4_K_M, in the same llama.cpp and the same code; only the prompt is from the README of Hy-MT3: the three previous phrases with their translations as background information, the terms as a glossary. Blind rating: 40 windows, a new sheet, the same two judges.

| Translator | MetricX | Blind rating | Rated below 50, of 40 | Time, s, p50 / p95 |
|---|---:|---:|---:|---:|
| Translate Gemma 4 Sub E4B | 4.75 | 75.4 | 3 | 0.33 / 0.55 |
| Hy-MT3 7B, with previous phrases | 5.36 | 74.5 | 2 | 0.56 / 0.90 |
| Hy-MT3 7B, without them | 6.00 | 69.1 | 7 | 0.54 / 0.97 |

- Against E4B, Hy-MT3 7B with previous phrases is worse by MetricX by 0.60 (+0.32..+0.92); in the blind rating no difference is visible, −0.9 (−5.3..+3.2). Its lead on whole clips does not hold in the app, so E4B is the choice for Chinese too.
- Previous phrases as turns of a dialogue instead of background: MetricX 5.93, no better than none.
- Not checked: other wordings of the prompt, the sampling its README recommends (the runs were greedy), drafts.

## The simple chain: English speech → Russian text (23.12.2026)

Question: which simplest combination gives the best Russian text.

### Quality of whole chains

163 fragments of IT podcasts of 10–20 s each. MetricX-24 hybrid large v2p6: 0 is best, 25 is worst; the source is a human transcription, so recognition errors are penalised too. FLEURS: 150 recordings with a human translation. Blind rating: 40 fragments, 0–100, the judge Claude Opus did not know which translation was whose; for the models marked * it is the average of two judges (Claude Opus and Sonnet) on the second sheet. A human has not rated yet. Memory: the sum of separate measurements. Time: the median of translating a whole fragment, for the "audio → Russian" models the whole processing.

| Chain | Models | MetricX, IT | MetricX, FLEURS | Blind rating | Time, s | Memory, GB |
|---|---:|---:|---:|---:|---:|---:|
| GigaAM v4 → Yandex-8B | 2 | 5.19 | 1.69 | 81.0 | 1.08 | 6.1 |
| GigaAM v4 on the fly → Yandex-8B* | 2 | 5.38 | 2.01 | 75.8 | 1.08 | 6.1 |
| Whisper with the vocabulary → S1-mini → Yandex-8B, checked against GigaAM | 4 | 5.20 |  |  | 1.24 |  |
| GigaAM v4 → S1-mini → Yandex-8B | 3 | 5.25 | 1.59 |  | 1.21 |  |
| Whisper → Yandex-8B | 2 | 5.32 | 1.58 |  | 1.08 |  |
| GigaAM v4 → Translate Gemma 4 Sub E4B | 2 | 5.98 | 1.99 | 77.2 | 1.02 | 5.8 |
| GigaAM v4 → Translate Gemma 4 Sub E2B | 2 | 6.43 | 2.38 | 69.1 | 0.54 | 3.8 |
| GigaAM v4 → Hy-MT3 7B | 2 | 6.57 | 1.74 | 74.3 | 1.85 | 5.2 |
| GigaAM v4 → Gemma 4 26B | 2 | 6.69 | 1.64 | 82.0 | 0.82 | 15.2 |
| Whisper → Qwen3 4B, as in Marswind | 2 | 7.49 | 3.16 | 69.9 | 0.75 | 5.4 |
| GigaAM v4 → Hy-MT3 1.8B, 8 bits* | 2 | 7.59 | 2.48 | 69.4 |  |  |
| GigaAM v4 → Hy-MT3 1.8B, 4 bits | 2 | 7.67 | 2.64 |  | 0.46 | 1.8 |
| Canary 1B v2, audio → Russian* | 1 | 8.50 | 2.95 | 65.6 | 0.16 | 1.6 |
| Whisper → Apple Translation* | 1 | 10.12 | 2.87 | 63.5 |  |  |
| Apple Speech → Apple Translation, as in LiveSub | 0 | 13.78 | 4.15 | 41.4 | 0.08 |  |
| Gemma 4 E4B, audio → Russian, prompt in two steps | 1 | 14.59 | 3.14 |  | 1.97 | 5.5 |

- Whisper, the vocabulary and S1-mini do not improve the Russian text: the difference from the GigaAM + Yandex-8B pair is +0.01, interval −0.28..+0.30.
- MetricX and the blind rating disagree on Gemma 4 26B and Translate Gemma Sub E2B. Yandex-8B is at the top in both. It was made for the WMT26 competition and could have been tuned for similar metrics, so we do not trust MetricX alone.
- Canary went into a loop on the fragment go-time-109_007. Gemma 4 E4B gave no Russian text in 30 of 317 answers, with the short prompt in 188.

A second reading of the finished phrase by the same GigaAM, 42 minutes: substitutions and deletions 6.1% against 5.0%, MetricX is worse by 0.66 (interval +0.11..+1.17). The cause is the inexact boundary between phrases.

### Improved scheme

The app does this now, with three previous phrases instead of one. Checked on 23.12.2026. Harness: `replay.py`, `live.py --smart --context --lock`.

- The translator gets the previous phrase and its finished translation.
- A finished phrase cancels the unfinished draft. If its text has not changed, the translation of the draft is taken.
- The words that matched in two drafts in a row do not change in the next draft. The final is translated again.
- The length of the answer is limited. Brackets are forbidden if there are none in the English text: with context Yandex-8B added explanations in 4 phrases of 412, with the ban 0.

Quality: 42 minutes, 412 phrases, 126 segments of 20 s each. Blind rating: 40 segments, the judges are Claude Fable and Claude Opus, one sheet.

| Translator | MetricX without context | MetricX with context | Fable, without context | Fable, with context | Opus, without context | Opus, with context |
|---|---:|---:|---:|---:|---:|---:|
| Yandex-8B | 7.51 | 6.37 | 69.5 | 75.9 | 68.6 | 74.5 |
| Translate Gemma 4 Sub E4B | 8.31 | 7.39 |  | 75.0 |  | 73.1 |
| Translate Gemma 4 Sub E2B | 9.02 | 8.19 | 60.6 | 69.0 | 59.7 | 67.0 |

- E4B against Yandex-8B, both with context: blind rating −0.9 (−4.5..+3.5) and −1.3 (−4.5..+2.2), no difference is visible; MetricX is worse by 1.03 (+0.57..+1.47), the difference is reliable.

Hints in the prompt to the translator, ideas from SubWave, 24.12.2026. The same 412 phrases and 126 segments, `replay.py --context` with `--topic`, `--terms`, `--previous=3`. The MetricX difference from one previous phrase, lower is better:

| Variant | Sub E4B | Sub E2B |
|---|---|---|
| three previous phrases | −0.32 (−0.69..+0.05) | −0.03 (−0.38..+0.32) |
| podcast topic | −0.11 (−0.44..+0.24) | |
| topic and three phrases | −0.36 (−0.81..+0.09) | |
| topic and a request to leave names and terms in English | +0.96 (+0.51..+1.42), worse | |

The topic gives no reliable improvement. Three phrases were turned on later, see "Stage 7". The line `RULES: speaker gender: female.` works: on 6 short first-person phrases E4B used the feminine gender 5 times («я устала»), in the sixth the gender is not expressed. Names were not checked.

Speed, median / p95, continuous speech. A Mac with 16 GB was not checked: the translator is slowed down artificially by as many times as the chip is behind the M5 Pro on LLaMA 7B Q4_0 in the [llama.cpp table](https://github.com/ggml-org/llama.cpp/discussions/4167): M5 2.1; M4 2.8; M1 4.7. Recognition was not slowed down. With the slowdown 3 minutes of speech and a draft every 1 s, without it 8 minutes and every 0.5 s.

| Translator | Chip | Word in Russian, s | The whole phrase in Russian, s | Final translation, s | Memory, GB |
|---|---|---:|---:|---:|---:|
| Translate Gemma 4 Sub E4B | M5 Pro, measured | 0.64 / 1.07 | 0.33 / 1.10 | 0.88 / 4.52 | 5.9 |
| Translate Gemma 4 Sub E4B | M5, simulated | 1.27 / 2.19 | 0.92 / 1.92 | 1.75 / 4.86 | 5.9 |
| Translate Gemma 4 Sub E4B | M4, simulated | 1.46 / 2.66 | 1.18 / 2.33 | 2.05 / 5.17 | 5.9 |
| Translate Gemma 4 Sub E2B | M5, simulated | 0.99 / 1.63 | 0.63 / 1.29 | 1.29 / 4.62 | 3.9 |
| Translate Gemma 4 Sub E2B | M4, simulated | 1.11 / 1.96 | 0.74 / 1.65 | 1.51 / 4.82 | 3.9 |
| Translate Gemma 4 Sub E2B | M1, simulated | 1.47 / 2.89 | 1.25 / 2.37 | 2.05 / 5.54 | 3.9 |

- E4B at M4 speed is busy 57% of the time and does not fall behind the speech, at M5 speed 44%, E2B at M5 speed 27%. Lack of memory and heating are not part of the simulation.
- The p95 of the final translation is set by waiting for the end of the phrase (p95 4.2 s): 17 phrases of 76 take longer than 2 s to be confirmed. The text of these phrases is already visible as a draft by then.

Rejected:

| Technique | Result |
|---|---|
| A 1 s pause instead of 2 s, with context | MetricX 8.30 against 6.37 |
| The phrase ends at a comma, 1 s pause, with context | MetricX 9.08 against 6.37 |
| Yandex's own prompt for spoken language | MetricX 8.64 against 7.51 |
| The locked beginning in the final translation too | MetricX +0.27 (+0.01..+0.57) |
| MTP speed-up | E4B: 0.38 s instead of 0.48 s; E2B: no gain. The extra file is not justified |

## Stage 0.5: choice of models (23.12.2026)

MacBook Pro M5 Pro, 48 GB, macOS 27.3.1, on mains power, MLX 0.33.0. Only what the choice rests on is kept here; the experiments with vocabularies, voting of recognisers, text editors and longer chains did not get into the app and are left out. The verdict for each model: [MODELS.md](MODELS.md).

### Recognition

WER, %. FLEURS: reading aloud (150 recordings EN, 100 RU). Earnings22: calls (200). AMI: meetings (250). IT: 42 minutes of six Changelog podcasts, the reference is [edited for reading](https://github.com/thechangelog/transcripts), so the WER is inflated. Delay: from the end of the word in the speech to its appearance in the text.

| Model | FLEURS EN | Earnings22 | AMI | FLEURS RU | IT | Word p50 / p95, s |
|---|---:|---:|---:|---:|---:|---:|
| GigaAM v4, 320 ms (chosen) | 9.33 | 9.55 | 12.52 | 8.24 | 12.23 | 0.37 / 0.63 |
| Parakeet Unified int8, 320 ms | 7.94 | 12.65 | 11.43 | | 10.44 | 0.35 / 0.57 |
| GigaAM Multilingual v2, 320 ms | 8.03 | 13.56 | 12.64 | 8.03 | 12.39 | 0.54 / 0.85 |
| Nemotron 3.5, 560 ms | 9.43 | 14.84 | 17.21 | 13.85 | | 0.83 / 1.25 |
| Voxtral Realtime 4B, 480 ms | 15.26 | 11.99 | 17.63 | 9.23 | | |
| Apple SpeechTranscriber | 9.33 | 12.59 | 14.44 | none | 14.11 | 0.69 / 1.60 |
| GigaAM v4, whole phrase | 6.51 | 8.27 | 10.05 | 7.08 | 10.70 | |
| Whisper Large V3 Turbo, whole phrase | 6.36 | 10.68 | 15.40 | 8.34 | 8.27 | |
| Cohere Transcribe 2.0, whole phrase | 4.37 | 7.95 | 9.21 | none | 11.45 | |

- Names of 106 recognised correctly in the IT speech: GigaAM v4 on the fly 83, Whisper 93, Apple 24. Typical errors of all the models: goroutine → go routine, Vitess → vitas.
- Russian IT speech, 35 minutes: WER 28.4 for GigaAM v4 on the fly and 23.5 for Whisper.

### EN→RU translation

chrF on 60 FLEURS phrases. A: 52 checks of terms and meaning, the glossary was made from the errors on it. B: 63 checks written after that.

| Model, 4 bits | chrF | A | B | Phrase p50 / p95, s | Peak memory, GB |
|---|---:|---:|---:|---:|---:|
| Yandex-8B-WMT26 | 58.7 | 48 | 61 | 0.52 / 0.89 | 6.1 |
| Gemma 4 26B-A4B QAT | 58.2 | 52 | 62 | 0.47 / 0.73 | 14.7 |
| Hy-MT3 7B | 59.9 | 50 | 54 | 0.94 / 1.62 | 4.7 |
| Hy-MT3 1.8B | 57.0 | 46 | 48 | 0.30 / 0.52 | 1.2 |
| GigaChat 3.1 10B-A1.8B | 58.0 | 49 | 58 | 0.79 / 0.97 | 6.6 |
| Qingqiu-MT 9B | 57.1 | 48 | 60 | 0.90 / 1.43 | 12.4 |
| Qwen3 4B 2507 | 52.2 | 46 | 54 | 0.44 / 0.79 | 2.7 |

The independent evaluation by people for the same direction: [WMT26](https://aclanthology.org/2026.wmt-main.48/). Translate Gemma 4 Sub, the chosen one, was tested later, in the chain above.
