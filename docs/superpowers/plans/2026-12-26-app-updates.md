# App Updates Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Titron finds, checks and installs its own new versions.

**Architecture:** `Updates` in the `Titron` target wraps Sparkle's standard controller and is owned by `Session`, like `MyWords`. `scripts/app.sh` embeds the framework and the keys of Info.plist, `scripts/appcast.sh` makes the files of a release.

**Tech Stack:** Swift 6, SwiftUI, Sparkle 2.11.1.

**Spec:** [2026-12-26-app-updates-design.md](../specs/2026-12-26-app-updates-design.md)

## Global Constraints

- Sparkle is a binary target from its release with a checksum, like llama.cpp; no Swift package.
- The feed: `https://github.com/stanislav-petryashov/titron/releases/latest/download/appcast.xml`.
- The private key never leaves the keychain of the author's Mac and is never in the repository.
- English in the repository, Russian only in `ru.lproj` and `README.ru.md`.
- Nothing is published, no version number is changed.

## Review Focus

- An update found during a call: no window, only the line in the menu (task 1, test).
- "Remind Me Later": the line stays; "Skip This Version": it goes (task 1, test).
- An archive changed after signing: refused, the old app stays (task 3).
- The update replaces the app although Titron leaves with `_exit` (task 3).
- The certificate requirement is the same before and after the update, the audio permission depends on it (task 3).

### Task 1: The updater in the app

**Files:** create `Sources/Titron/Updates.swift`, `Tests/TitronTests/UpdatesTests.swift`; modify `Package.swift`, `Session.swift`, `TitronApp.swift`, `Settings.swift`, `ru.lproj/Localizable.strings`.

**Produces:** `@MainActor @Observable final class Updates: NSObject` with `isAvailable: Bool`, `checksByItself: Bool`, `start()`, `check()`; `Session.updates`.

- [x] Test: a scheduled update is not shown by Sparkle; `isAvailable` is true after a found update and after `.dismiss`, false after `.skip` and after no update.
- [x] `swift test` fails: no `Updates`.
- [x] Implement; start it in `applicationDidFinishLaunching`, but not in a measurement (`-seconds`).
- [x] The menu line "Update Available…" and the section "Updates" with "Check Automatically", "Version %@", "Check Now".
- [x] `swift test` and `scripts/check_strings.sh` pass.

### Task 2: The bundle and the release files

**Files:** modify `scripts/app.sh`, `ThirdPartyLicenses.txt`; create `scripts/appcast.sh`.

- [x] `app.sh`: copy `Sparkle.framework` without `XPCServices`; Info.plist gets `SUFeedURL`, `SUPublicEDKey`, `SUAllowsAutomaticUpdates` = false.
- [x] `appcast.sh`: run `dmg.sh`, then `generate_appcast` over a folder with this DMG alone, links to `releases/download/v<version>/`; the output is `.build/appcast.xml`.
- [x] `codesign --verify --deep --strict` passes, the feed has a signature.

### Task 3: A real update on this Mac

- [x] Two copies with another bundle ID, a test key and a feed on localhost: the old one installs the new one and starts it.
- [x] A changed archive is refused.
- [x] `scripts/check_quit.sh` passes.

### Task 4: Documents

- [x] README in both languages (network requests), ARCHITECTURE, DESIGN, DECISIONS, PROGRESS.
