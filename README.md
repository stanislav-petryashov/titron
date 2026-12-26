<div align="center">

<img src="docs/images/icon.png" width="112" alt="">

# Titron

AI subtitles in Russian for English speech on your Mac: calls, interviews, films.<br>
The neural networks run on the Mac itself, the sound is not sent anywhere.

English | [Русский](README.ru.md)

[![Build](../../actions/workflows/build.yml/badge.svg)](../../actions/workflows/build.yml)

**[Download for macOS](../../releases/latest)**

<img src="docs/images/call.webp" width="860" alt="A group call with a subtitle window under it: two phrases in Russian with the English text below each">

</div>

Titron listens to the sound of the Mac and shows a Russian translation of English speech over other windows while the phrase is still being said. One neural network recognises the speech, a language model (LLM) translates it.

The name is from *titry*, the Russian word for subtitles, and the end of "neuron".

- **Any app.** Zoom, Teams, Meet, a browser or a video player. No bot joins the call.
- **On your Mac.** No account, no telemetry. After the models are downloaded it works without internet.
- **IT terms stay in English.** Redis stays Redis. You can change the list.
- **Voices have colours.** A line next to the phrase shows who is speaking.
- **Transcripts.** Each conversation can be saved to a text file, with your own words from the microphone.

Titron does not translate Russian into English and does not translate your voice for the other side.

## When it helps

### A group call at work

Several people speak English and you miss a part of what they say. The subtitles show the translation, the coloured lines show where one person stops and another begins. When transcripts are on, the text of the call is in the folder `Titron` afterwards.

### A technical interview

<img src="docs/images/interview.webp" width="720" alt="Code on the left, the interviewer on the right, the questions in Russian below the interviewer">

You read the question in Russian with the English text under it, so you can check that you understood it. Titron only translates: it does not suggest answers. Tell the interviewer that you use subtitles if the rules of the interview ask for it.

### Films, videos and lectures

<img src="docs/images/film.webp" width="720" alt="A film in full screen with subtitles over the picture">

The subtitles stay over a full-screen window, also when the video has none of its own. Scroll over them to read what you missed.

### And also

- **A call with a client:** the terms and dates you agreed on stay in the transcript.
- **An online course:** Russian text during the lecture, notes from the file after it.
- **An urgent incident:** names of services and commands stay in English.

The pictures of the call, the interview and the film are drawn. The ones below are real.

## How it looks

<table>
<tr>
<td width="46%"><img src="docs/images/column.webp" alt="The column: phrases in Russian with the English under each and a coloured line for each voice"></td>
<td><img src="docs/images/bar.webp" alt="The bar: Russian phrases and one line of English"><br><br>The subtitles can be a column at the side or a bar at the bottom. White words are settled, grey ones can still change.</td>
</tr>
</table>

A saved transcript:

```text
23:40:26  Voice 2
Новый бэкенд развёрнут, но 2 теста всё ещё не проходят.
the new backend is deployed, but 2 tests are still failing

23:40:31  Voice 1
Можем ли мы исправить их сегодня?
can we fix them today.
```

<details>
<summary>Settings</summary>
<br>
<img src="docs/images/settings-en.webp" width="480" alt="The settings: the choice of the translator, the terms and the transcripts">
</details>

## What you need

| | |
|---|---|
| Mac | Apple silicon, macOS 26 or later. Tested on macOS 27.3 |
| Memory | 16 GB. The accurate translator takes 5.9 GB while it works, the lighter one 3.8 GB. Tested only on a Mac with 48 GB |
| Disk | 5.6 GB for the models with the accurate translator, 3.7 GB with the lighter one |

## Install

1. Download the DMG from the [latest release](../../releases/latest), open it and drag Titron to Applications.
2. Open Titron. macOS will say that it cannot check the app: this version is not notarized by Apple.
3. Open System Settings, Privacy & Security, scroll down to Security and click Open Anyway. The button is there for about an hour after the first try.
4. In the settings of Titron click Download. The translation starts by itself when the models are ready.
5. Allow the recording of system audio when macOS asks.

Titron has no icon in the Dock, look for it in the menu bar.

Titron looks for new versions once a day and shows **Update to…** in its menu when there is one. Downloading starts only after your click, and the progress is in the window **About Titron**. Version 0.1.0 cannot do this, replace it by hand.

To check the download, compare the output of `shasum -a 256 Titron-*.dmg` with the number in the release notes.

## Use

- <kbd>⌃</kbd><kbd>⌘</kbd><kbd>M</kbd> turns the translation on and off in any app.
- Drag the subtitles by any place, pull an edge to change the size, scroll to see earlier words. A right click opens the menu.
- **Sound from Apps** in the menu: untick the apps you do not want to hear, such as a music player.
- **Save Transcripts** in the menu: the files go to the folder `Titron` in your home folder, and the voices get their colours. Turned on during a conversation, it also saves the phrases that are still in the window. **Include Your Words** in the settings adds what you say in calls. Ask the others before you record what they say.
- The subtitle window is hidden from screen sharing. The menu and the settings are not. Check it in your call app before you rely on it.

## Limits

- The translation makes mistakes, mostly in misheard names, version numbers read digit by digit, and phrases where two people speak at once. Check what matters.
- Two similar voices can be taken for one.
- Not tested yet: AirPods, long calls in Zoom, Teams and Meet, a Mac with 16 GB.

## Privacy

Titron uses the network for two things: it downloads the models from Hugging Face, a site where AI models are published, and once a day looks for its new versions on GitHub. The daily check cannot be turned off. The sound stays in memory. Text goes to the disk only when you turn the transcripts on, in files that other users of the Mac cannot read.

## Remove

Quit Titron, delete it from Applications, then delete `~/Library/Application Support/Titron` (the models) and, if you do not need the transcripts, `~/Titron`.

## Build

Xcode 27 with the command line tools is needed.

```sh
scripts/audiocpp.sh            # once: downloads the speech library
scripts/run.sh Titron            # builds and starts the app
scripts/dmg.sh                 # builds the DMG
cd Packages/Titron && xcrun swift test
```

GitHub Actions runs the tests and builds a DMG for every change. How the app works: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). Measurements: [docs/BENCHMARKS.md](docs/BENCHMARKS.md). Current state: [docs/PROGRESS.md](docs/PROGRESS.md).

Report bugs in [Issues](../../issues). Please do not put words from real calls there.

## Licence

Titron is under the [GNU AGPL 3.0](LICENSE). The licences of the libraries inside it are in [ThirdPartyLicenses.txt](Packages/Titron/Resources/ThirdPartyLicenses.txt).

The models are downloaded separately and keep their own licences:

| Model | Work | Licence |
|---|---|---|
| [GigaAM v4](https://huggingface.co/amx-community/GigaAM-v4-GGUF) | speech recognition | MIT |
| [Translate Gemma 4 Sub E4B](https://huggingface.co/17slever17/translate-gemma-4-sub-e4b-GGUF), [E2B](https://huggingface.co/17slever17/translate-gemma-4-sub-e2b-GGUF) | translation | Apache-2.0 |
| [Nemotron 3 Diarization](https://huggingface.co/audio-cpp/Nemotron-3-Diarization-GGUF) | telling voices apart | OpenMDW-1.1 |

The translation models are [Gemma 4](https://huggingface.co/google/gemma-4-E4B-it) by Google, trained further for subtitles by a private author, who does not say on what texts. Titron downloads one fixed version of each file and checks its SHA-256.
