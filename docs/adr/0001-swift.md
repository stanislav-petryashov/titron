# 1. Swift without Rust

Status: accepted, 24.12.2026

**Context.** The audio, UI and ML libraries (Core Audio, SwiftUI, MLX Swift, gigaam-swift) have a direct Swift API. The heavy computation is done by Metal, so the language of the wrapper code hardly affects it.

**Decision.** The whole app is written in Swift 6 with strict concurrency checking. Rust is not used.

**Alternatives.** A hybrid with a Rust core gives portability, which is not required, and adds FFI and a second build. No measurable gain was found; a separate measurement of Rust was not made.

**Consequences.** Come back to the question if Windows or Linux is needed.
