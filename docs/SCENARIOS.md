# Usage scenarios for testing

The list and its order were approved by the user on 25.12.2026. The order is an estimate of how many people work this way, how often, and how well "English speech → Russian text" fits them; no survey of Russian-speaking users was found. The pass criteria are proposed and may change after the first runs.

**Out of scope,** Titron does not do it now: translating the user's Russian speech for the other person, meetings in person, other languages.

## How to run

- Use the release build, `scripts/run.sh Titron`, on real calls and videos. Turn on "Save to File" and "Include Your Words" where the scenario needs the file.
- For numbers add `-seconds <s>`: every 10 minutes it prints latency, memory and lost sound, then quits the app. Measured numbers go to [BENCHMARKS.md](BENCHMARKS.md) with their conditions.
- Note the Mac, the call program, the headphones or speakers, power and the translator model.
- Do not copy the words of real calls into the repository.

**Common criteria,** for every scenario:

- p95 of an English word is under 0.5 s, p95 of a Russian draft under 1 s, p50 of a final translation under 2 s.
- No lost sound, no crash, no restart by hand.
- The user follows the conversation without asking to repeat because of Titron.

**Results:** "fits", "fits with limits" (name them), "does not fit". A scenario fits only if all its criteria are met.

| # | Scenario | Frequency, estimate | Result |
|---:|---|---|---|
| 1 | IT engineer, Titron on all day | every working day | fits with limits; 22 min instead of 8 h, sleep skipped |
| 2 | Engineer, daily group call | every working day | fits with limits; recorded voices |
| 3 | Viewer of technical videos | several times a week | fits with limits; full screen in a browser not checked |
| 4 | Manager, meetings in a row | every working day | fits with limits; recorded voices, own words not recorded |
| 5 | Freelancer, call with a client | 1–2 times a week | fits with limits; a recorded client, the real FaceTime call lasted under a minute |
| 6 | Candidate at an interview | several times a month during a job search | fits with limits; recorded interviewer |
| 7 | Specialist shares the screen | 1–2 times a week | fits with limits; no real call program |
| 8 | Student of an online course | 1–3 times a week | fits with limits; 38 min instead of 60–90 |
| 9 | Engineer on call, urgent incident | 1–2 times a month | fits with limits; recorded voices |
| 10 | Newcomer, first install | once per user | fits with limits; 103 s of the download, permission and first subtitles skipped |

## First runs, 25.12.2026

Each scenario was run once by a new agent that saw only the app, in the order 1–10, on commit `2f2cb9a`: MacBook Pro M5 Pro, macOS 27.3.1, the E4B translator, Russian interface. The other people were synthetic voices played on the Mac, except scenario 3 and the middle of 8 (real podcasts) and a short FaceTime call. From scenario 5 on the output was muted; Titron heard the same speech. By the rule above a scenario fits only if all its criteria are met, so none got "fits". Numbers are in [BENCHMARKS.md](BENCHMARKS.md). Raw notes, recordings and pictures: `benchmarks/scenarios` on the user's disk.

**Fixed the same day:** bugs 1–3, inconveniences 1, 2 and 4, a new file after the translation is turned off (part of 3), the download after a restart and with the other model (part of 9). Then bugs 4 and 5, inconveniences 5 and 7, the time left (part of 9), inconvenience 6 in part: the text is rewritten about a third less often, and a file for each call (part of 3). The scenarios were not run again. The lists below describe the first runs.

**Bugs**

1. "Transcripts" in the menu and "Show in Finder" in the settings do not appear after the first file is written, only after the translation is turned off or the app is restarted (1, 4, 5, 8). The views ask `fileExists` and nothing tells SwiftUI to look again.
2. An app opened after Titron may be missing from "Audio Source" and is still translated, 2 runs of 3 (3). Likely the same cause: the list of running apps is not observed.
3. The tooltip of the layout button is visible to the other side during screen sharing (7).
4. The Russian word for "yes" appears as a phrase with no speech, twice during macOS alert sounds (1, 2). Cause, found later: after a sound without speech the recogniser writes a word when the utterance ends.
5. The last Russian line is drawn over the English one, or the old text over the new one, for a moment (2, 8, 9).

**Translation that would mislead**

1. The end of one phrase and the start of the next, often of two people, become one statement: an answer turns into a question, a condition or a name moves to another person's sentence, a seek in a video joins two sentences (2, 3, 4, 8, 9).
2. "Can not use … unless the data is older than an hour" became "can not use … if it is older", 2 of 2 with one voice, right with two others; the English line was right (6).
3. A cut sentence was completed with a statement nobody made, once (8).
4. Versions and numbers read digit by digit are wrong (2, 9). Other amounts, dates and negations were almost always right.
5. Commands and service names are misheard (9). The synthetic voices may be a part of the cause.

**Inconveniences**

1. After about 60 s without words the window closes and its text is lost; with saving off there is no way back (5, 6, 7).
2. Saving is off by default and nothing says that a call is not being kept (5).
3. All calls, songs and videos of a day share one file without borders, also after the translation is turned off and on; other people are not told apart (1, 4, 8).
4. Started in silence, Titron says after 15 s that there is no sound and offers to allow access that is already given (1, 5, 6).
5. A long question does not fit in the window, its first part or the request itself is out of view (6).
6. The last line is rewritten many times while it is read (2, 6, 8, 9).
7. The ticks in "Audio Source" and the list of terms are not explained; the list looks like a way to teach the app a word, and it is not (1, 3, 9).
8. Nothing says that the others do not see the subtitles, while the menu and the settings are visible to them (7).
9. The download shows no time left, does not go on by itself after a restart, and stops silently when the other model is chosen (10).

**Not checked:** real calls in Zoom, Teams and Meet; a whole day; a lecture over 38 minutes; the user's own words in a long call; dragging, scrolling and the right-click menu of the subtitles; the full download; the first permission question; the conditions below.

## 1. IT engineer, Titron on all day

Opens Titron in the morning and does not close it: calls, music in an app and in a browser, videos, breaks, the lid closed at lunch.

**Steps**
1. Start Titron, the music app unticked in "Sound from Apps", saving on.
2. Work for 8 hours: at least three calls, a video, 30 minutes of silence, one sleep and wake.
3. In the evening read the metrics and the files.

**Pass**
- Subtitles appear by themselves with the first words of each call, also after sleep.
- Latency and memory at the end are the same as in the first hour.
- The Mac falls asleep from idleness as it does without Titron.
- After 5 minutes without words the translator leaves the memory, the first translation after that is late by no more than 3 s.
- Songs of the unticked music app are neither on the screen nor in the files.
- Each call has its own file, without the words of videos.

**Expected problems:** a call in a browser that goes on playing something else shares its file with it. The longest run of the whole app so far is 60 minutes.

## 2. Engineer, daily group call

A call of 15–30 minutes, 5–10 people with different accents. Turns Titron on with ⌃⌘M just before it.

**Steps**
1. Open the call in Zoom, Teams, Meet or Slack, press ⌃⌘M.
2. Listen to the whole call, answer in English when asked.
3. Press ⌃⌘M after the call.

**Pass**
- The keys work with the call program in front.
- Each speaker's update is understood, including the accents.
- Quick changes of speaker do not join two people's words into a misleading phrase.
- Names of services and tools are recognizable.

**Expected problems:** the change of speaker is marked only while transcripts are saved; accents were not measured separately; ⌃⌘M may clash with another app.

## 3. Viewer of technical videos

Watches a talk or a tutorial of 20–60 minutes in a browser, often in full screen.

**Steps**
1. Untick a music app in "Sound from Apps", start a video in the browser.
2. Go to full screen, pause for 2 minutes, seek, play at 1.5× speed.
3. Play a song in the unticked app.

**Pass**
- The subtitles stay over the full-screen video and hide and return with the pause.
- After seeking the old phrase does not mix with the new one.
- At 1.5× the text can still be read.
- The song does not get into the subtitles.

**Expected problems:** full screen in Safari and Chrome was not checked; Safari shares its sound process with other WebKit apps; part of the phrases is already faster than a comfortable reading speed at 1×.

## 4. Manager, meetings in a row

5–6 meetings in a day, with 0–5 minutes between them: one-to-one and group. Needs the files afterwards.

**Steps**
1. Hold at least three meetings in a row with saving on.
2. Next day find one decision from each meeting using only the files.

**Pass**
- The start and the end of each meeting are found at once.
- The decision and the person who made it are clear.
- The user's own words are in the file and in the right order.

**Expected problems:** the others are "Voice 1", "Voice 2" until somebody is called by name and answers; similar voices may get one name.

## 5. Freelancer, call with a client

Opens Titron only for the call. Discusses the project, the price and the dates, then writes down what was agreed.

**Steps**
1. Launch Titron 5 minutes before the call, saving with own words on.
2. In the call name at least five amounts and dates and two refusals ("we don't need…").
3. Write the summary from the file and compare it with what the client confirms.

**Pass**
- All amounts, dates and negations are right in the translation.
- Both sides are in the file with the right labels.
- After a break of a week Titron starts with the same settings.

**Expected problems:** Zoom and calls in the browser may hide the microphone, then the user's words are not saved; through a speaker with a long delay (AirPlay) the client's words may be saved as the user's.

## 6. Candidate at an interview

Only where the interview rules allow subtitles. High stress, 45–60 minutes, long questions, a code editor on the screen.

**Steps**
1. Hold a practice interview: a talk about experience, a technical question, a task in a shared editor.
2. The interviewer asks at least three questions longer than 20 seconds and one with a condition or a negation.
3. The candidate answers for 2 minutes at a time.

**Pass**
- The candidate can start to answer without a pause for the translation.
- The whole long question can still be read when it ends, and it stays visible for the first minute of the answer.
- Conditions and negations are not lost.
- The window does not cover the editor.

**Expected problems:** the start of a long question goes past the top of the window and has to be scrolled back; the window hides after 5 minutes without words; a phrase without a full stop waits for its final translation.

## 7. Specialist shares the screen

Shows a product or code to a client and reads the client's questions in the subtitles.

**Steps**
1. Join the call from a second device to see what the client sees.
2. Share the whole screen, then one window, in Zoom, Teams and Meet.
3. Move the subtitles, switch between the bar and the column.

**Pass**
- The second device never shows the subtitles.
- The subtitles stay on the user's screen all the time.
- A place is found where they do not cover the work.

**Expected problems:** the window is closed to capture, but no call program was checked.

## 8. Student of an online course

A lecture of 60–90 minutes, one speaker, few pauses. Uses the file as notes.

**Steps**
1. Watch a whole lecture with saving on.
2. Answer five questions about it using only the file.

**Pass**
- Latency does not grow by the end.
- No part of the lecture is missing in the file.
- The five answers are right.
- Terms outside IT are translated correctly.

**Expected problems:** the term list and the measurements are about IT; long speech without pauses is cut into phrases every 10 s.

## 9. Engineer on call, urgent incident

Joins an incident call at once. People interrupt each other, the sound is poor, there are many numbers and service names.

**Steps**
1. Quit Titron. Launch it while joining a call already in progress and time the first subtitle.
2. The others read out error codes, times, versions and commands, interrupting each other.
3. Add a missing service name to the terms during the call.

**Pass**
- The first Russian text appears within 15 s of the launch.
- Numbers and negations are right ("do not restart").
- The new term works from the next phrase without a restart.

**Expected problems:** noise and speech over speech were not measured; words said before the start are lost.

## 10. Newcomer, first install

Learned about Titron half an hour before a call and has never seen it.

**Steps**
1. On a clean Mac or a new user account give the person the app and no instructions.
2. Watch without prompting until the first subtitles. Break the network once during the download.
3. Repeat with the audio permission denied.

**Pass**
- The first subtitles appear within 30 minutes at 50 Mbit/s or faster.
- The download continues after the break.
- The person grants the permission, or finds how to grant it after the refusal.
- The person knows that their own voice is not translated.

**Expected problems:** the download is 5.6 GB; the whole first launch on a clean Mac was not checked; the app is not notarized, so macOS refuses the first start.

## Conditions to repeat

Run scenarios 1, 2, 5 and 6 under each condition as well.

| Condition | What to look at | Result |
|---|---|---|
| AirPods | connecting in the middle of a call, the sound quality when the microphone is on, words not lost | not run |
| Battery | percent per hour with Titron and without it, heat, latency | not run |
| Mac with 16 GB | the recommended model, latency with a browser and a call open, swap | not run |

## Order of runs

1. Scenario 10: without it no other user gets to the subtitles.
2. Scenarios 2, 5 and 7 can share one or two practice calls.
3. Scenarios 3 and 8 need no other people.
4. Scenarios 4, 6 and 9.
5. Scenario 1, a whole working day, after the problems of the others are fixed.
