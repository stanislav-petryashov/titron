# Updates from inside Titron

Approved by the user 26.12.2026. The size: a small change.

**Why.** The user gets a new version without downloading a DMG and passing the warning of macOS again.

**Approaches.** Sparkle was picked, the others and the reasons are in [ADR 10](../../adr/0010-sparkle-updates.md).

**What the user sees.**
- At the second launch Sparkle asks whether to look for updates by itself. Until the user agrees, there are no requests.
- Settings, "Updates": the switch "Check Automatically", the version and the button "Check Now".
- The menu: "Update Available…" while there is an update that was not skipped. A check in the background opens no window: it could cover a call. A click opens the window of Sparkle.
- "Install and Relaunch" in that window replaces the app. Nothing is downloaded or installed without a click.

**How a release is made.** `scripts/appcast.sh` builds the DMG and a signed `appcast.xml` next to it. Both are attached to an ordinary GitHub release `v<version>` by hand.

**Not included.** Beta channels, delta updates, silent installation, updates of the models apart from the app, publishing from GitHub Actions: the private key stays on the author's Mac.

**A failure is** a window over a call, a lost audio permission, or an update that leaves the app broken.
