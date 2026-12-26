# 9. Speech recognition in audio.cpp

Status: accepted by the user, 24.12.2026. Supersedes [ADR 2](0002-mlx.md).

**Context.** After [ADR 8](0008-llama-cpp-translator.md) MLX stayed only for GigaAM. In audio.cpp the same model writes text on the fly with the same mistakes and latency, and the app needs half the memory ([measurement](../BENCHMARKS.md)).

**Decision.** GigaAM v4 runs in audio.cpp 0.9.9 on Metal, Q8 weights. The licence is Apache 2.0. `scripts/audiocpp.sh` downloads the ready library from the release with a SHA-256 check and wraps it in an XCFramework: SwiftPM does not accept the release archive directly. Wrapper: `SpeechAudioCpp`.

**Alternatives.** llama.cpp itself does not support GigaAM. transcribe.cpp and CrispASR cannot write text on the fly with this model. Staying on MLX: an extra 0.75 GB of memory and a second ecosystem. Translation cannot be moved to audio.cpp as well: there is no Gemma translator there.

**Consequences.**
- No external Swift packages are left, there are two ready libraries. Both are built on ggml, each has its own copy, the symbols do not interfere with each other.
- Before the first build `scripts/audiocpp.sh` is needed, `scripts/run.sh` calls it itself.
- The project is young (June 2026) and before version 1.0. A new version: change the number and the checksum in the script, repeat the run of 42 minutes (`titron-models text`).
- Before exit the sessions must be closed, otherwise audio.cpp crashes the app.
- The second track, the microphone, holds its own copy of the weights, 0.27 GB.
- The library has all models of the project, not only GigaAM: 36 MB. A build with GigaAM alone would be smaller, but we would have to make it ourselves.
- The library calls no network functions, its log is turned off.
- The weights were published by amx-community, the library is in the GitHub releases. Before the release our own copies are needed, publishing them requires the user's consent.
