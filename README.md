<div align="center">

<img src="docs/images/icon.png" width="112" alt="">

# Titron

Free Russian subtitles for English speech on your Mac.<br>
The neural networks run on the Mac itself, the sound is not sent anywhere.

English | [Русский](README.ru.md)

**[Download for macOS](../../releases/latest)**

<img src="docs/images/call.webp" width="860" alt="A group call with a subtitle window under it: two phrases in Russian with the English text below each">

</div>

Titron listens to the sound of the Mac and shows the translation over other windows while the person is still speaking. Any app with sound will do: Zoom, Teams, Meet, a browser, a video player.

## Why Titron

- **Free.** No subscription, no account, no ads, open source.
- **All on your Mac.** No bot joins the call. Once the neural networks are downloaded, the translation works without internet.
- **Fast.** Russian text appears 0.6–0.7 s after a word, the finished translation 0.9 s after the end of a phrase.
- **Neural networks chosen by measurements.** We compared 12 speech recognition models and 13 translation models and chose by accuracy, speed, memory and licence. The translation was judged by programs, not by people. The [results](docs/BENCHMARKS.md) are open.
- **Tells voices apart.** When transcripts are on, each person has a line of their own colour.
- **Can stay on all the time.** After 5 minutes without speech Titron frees memory: it takes less than 1 GB instead of 6. With the next phrase the translation goes on by itself.
- **Terms stay in English.** Redis stays Redis, and you can change the list.

Speed and memory were measured on a MacBook Pro M5 Pro with 48 GB of memory and the accurate translator; the speeds are typical ones (medians). Other Macs were not measured.

## Three ways to use it

### A call at work

<img src="docs/images/column.webp" width="400" alt="Subtitles as a column: phrases in Russian with the English under each and a coloured line for each voice">

You see what was said and where one person stops and another begins. The conversation can be saved to a text file, together with your own words.

### A technical interview

<img src="docs/images/interview.webp" width="720" alt="Code on the left, the interviewer on the right, the questions in Russian below the interviewer">

The English question stands under the Russian one, so it is easy to check that you understood it. Titron only translates and does not suggest answers. If the rules of the interview require it, say that you use subtitles.

### Films, videos and lectures

<img src="docs/images/film.webp" width="720" alt="A film in full screen with subtitles over the picture">

The subtitles stay over a full-screen video, even if it has none of its own. Scroll them to read what you missed.

The call at the top of the page, the interview and the film are drawn, the other pictures are real.

## How it looks

<table>
<tr>
<td><img src="docs/images/bar.webp" alt="Subtitles as a bar: Russian phrases and one line of English"><br><br>The subtitles are a bar at the bottom or a column at the side. In the last phrase grey words still change, white ones are almost settled.</td>
<td width="42%"><img src="docs/images/settings-en.webp" alt="The settings: the choice of the translator, the terms and the transcripts"></td>
</tr>
</table>

## Install

You need a Mac with Apple silicon (M1 or later), macOS 26 or later, 16 GB of memory and up to 5.6 GB on the disk.

1. Download the DMG from the [latest release](../../releases/latest), open it and drag Titron to Applications.
2. Open Titron. macOS stops it, because the app is not notarized by Apple.
3. Open System Settings, Privacy & Security, scroll down and click Open Anyway.
4. In the Titron window click Download. When the models (the neural networks) are ready, the translation starts by itself.
5. Allow audio recording when macOS asks.

Titron lives in the menu bar and has no icon in the Dock. It finds new versions by itself and downloads them only after your click.

## Use

- <kbd>⌃</kbd><kbd>⌘</kbd><kbd>M</kbd> turns the translation on and off in any app.
- The subtitle window can be dragged, resized and scrolled. A right click opens the menu.
- **Sound from Apps** in the menu: untick those you do not want translated, such as a music player.
- **Save Transcripts** in the menu: the files are in the folder `Titron` in your home folder. **Include Your Words** in the settings adds your speech from the microphone. Ask the others before you record what they say.

## Good to know

- Titron translates only from English into Russian and only as text.
- The translation makes mistakes, mostly in names, numbers and where two people speak at once. Check what matters.
- Two similar voices can be taken for one.
- The subtitle window is hidden from screen sharing, the menu and the settings are visible. This was not tested in Zoom, Teams and Meet, so check it in your call app beforehand.
- Long calls in Zoom, Teams and Meet have not been tested yet. Neither have full-screen video in Safari and Chrome, AirPods, macOS 26, M1–M4 chips and a Mac with 16 GB of memory.

## Privacy

The sound stays in the memory of the computer. Text goes to the disk only if you turned the transcripts on. Titron uses the network to download the models from Hugging Face and to look for a new version on GitHub once a day. This check cannot be turned off.

## Remove

Quit Titron and delete it from Applications. The models are in `~/Library/Application Support/Titron`, the transcripts in `~/Titron`.

## For developers

[Build](docs/BUILD.md), [architecture](docs/ARCHITECTURE.md), [measurements](docs/BENCHMARKS.md), [models and their licences](docs/MODELS.md).

Report bugs in [Issues](../../issues), without words from real conversations. Titron is under the [GNU AGPL 3.0](LICENSE).
