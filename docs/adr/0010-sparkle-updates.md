# 10. Updates of the app through Sparkle

Status: accepted by the user, 26.12.2026.

**Context.** A new version had to be downloaded by hand, and because the app is not notarized, macOS stopped the first launch of each download. The app has no Developer ID ([ADR 7](0007-direct-distribution.md)).

**Decision.** Sparkle 2.11.1, a ready framework from its release with a SHA-256 check, licence MIT. The updates are signed with an EdDSA key. The feed, `appcast.xml`, and the DMG are files of a GitHub release. The models have no updates of their own: their revisions are pinned in the code, so new ones come with a new version of the app.

**Alternatives.** A question to the GitHub API and a link to the release page: about 20 lines and no dependency, but the user replaces the app and passes the warning of macOS each time. An updater of our own: the check of the signature, the replacement of a running app and the relaunch are exactly what Sparkle has done for years.

**Consequences.**
- By the source of Sparkle, a self-signed app is accepted, and the quarantine mark is removed from a checked update, so the warning stays only for the first installation.
- An update is accepted when it is signed with the EdDSA key or with the certificate of the installed version. If both the key and the `.signing` folder are lost, the installed copies cannot be updated any more. A new certificate alone resets the audio permission.
- `releases/latest` skips pre-releases, so only an ordinary release reaches the users.
- 0.1.0 has no Sparkle: the version after it is installed by hand.
- `XPCServices` are deleted from the framework: they are only for apps in the sandbox.
- A second kind of network request: the check for updates, once a day.

**Changed on 26.12.2026 by the user.** At first Sparkle asked at the second launch whether to look for updates. Now Titron always looks for them, without a question and without a switch. It still downloads and installs only after a click.

**Changed on 26.12.2026 by the user.** The update is shown in the window About Titron instead of the standard windows of Sparkle ([DESIGN.md](../DESIGN.md#about-titron)). Sparkle still downloads, checks and installs it. A version can no longer be skipped.
