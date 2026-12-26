# 8. Translator in llama.cpp

Status: accepted by the user, 24.12.2026. Supersedes the part of ADR 2 about translation. Speech recognition has since left MLX too: [ADR 9](0009-audio-cpp-speech.md).

**Context.** The app downloads the weights itself. Translate Gemma 4 Sub is published by its author in GGUF, there are no ready weights for MLX: they would have to be published and maintained. The space on Hugging Face for this is free, the matter is the responsibility of a publisher. The quality of the two options by MetricX is the same, in numbers GGUF made mistakes less often, but 40 phrases do not prove this ([measurement](../BENCHMARKS.md)).

**Decision.** Translation runs in llama.cpp 1.2.0, the ready XCFramework of build b13368 with a checksum check. The licence is MIT. `mlx-swift-lm` and `swift-transformers` are removed, three external packages are left instead of thirteen. Speech recognition stays in MLX.

**Alternatives.** Publish MLX weights on Hugging Face and pick a gentler compression. Download the original 16 GB and compress them on the user's Mac.

**Consequences.**
- There are two runtimes in the process, MLX and llama.cpp, both use Metal.
- The XCFramework has no semantic versions: the build number is changed by hand together with the checksum and a repeated run of 412 phrases.
- Before the process exits the translator must be closed, otherwise llama.cpp crashes the app.
- The weights are mapped into memory from the file. Activity Monitor does not count them in the app's memory, so the measurements give both numbers. Metal keeps the weights wired for 3 minutes after the last request.
- A phrase is translated about 0.15 s longer than in MLX.
- At stage 5: load the model off the main thread and do not access it after it is closed.
- The build file may disappear from the llama.cpp releases. Before the release our own copy is needed, publishing it requires the user's consent.
