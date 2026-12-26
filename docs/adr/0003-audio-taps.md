# 3. Core Audio taps and minimum macOS 26

Status: accepted, 24.12.2026

**Context.** The sound of the whole system and of separate apps is needed with low latency.

**Decision.** System sound is taken through process taps, the microphone is a separate track. The minimum version is macOS 26.

**Alternatives.** ScreenCaptureKit requires the screen recording permission. A minimum of 14.2 is possible, but choosing apps by bundle ID appeared in macOS 26, otherwise app restarts would have to be tracked by ourselves.

**Consequences.** Denied access cannot be told from silence. There is a report on the Apple forum about zero buffers, which is cured by a full rebuild of the tap.
