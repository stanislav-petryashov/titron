# 7. Distribution outside the App Store

Status: accepted, 24.12.2026

**Context.** The app is open and is not sold. Typing text into other apps is planned for stage 8.

**Decision.** Direct distribution, hardened runtime, no App Sandbox. The code licence: AGPL-3.0, approved by the user 23.12.2026, the text is in `LICENSE`.

**Alternatives.** The App Store requires a sandbox, which gets in the way of typing into other apps. MIT and Apache-2.0 allow closed copies and go badly with models under AGPL-3.0 (Text Edit 4B, Ribbon 1).

**Consequences.** Without a paid Developer ID users will see a Gatekeeper warning. A decision is needed by stage 10. Closed derived versions are forbidden. The models keep their licences; check the Yandex-8B terms before the release.

**State on 26.12.2026.** The versions up to 0.4.0 are released without a Developer ID and without the hardened runtime, both are open questions. Titron does not type text into other apps.

**Changed on 27.12.2026 by the user.** The versions after 0.4.0 have the hardened runtime, so other programs cannot put their code into Titron, which hears the Mac and the microphone. Two entitlements: `audio-input` for the microphone, and `disable-library-validation`, because a certificate without a Developer ID has no team and macOS would refuse the app's own frameworks. With a Developer ID the second one goes away.
