# 6. One process and several targets

Status: accepted, 24.12.2026

**Context.** The app is made by one developer, the models and the UI run on one Mac.

**Decision.** Modular monolith: TitronCore without external dependencies, the engines in separate targets. The models run in the app process.

**Alternatives.** An XPC service isolates MLX crashes and frees the memory completely, but makes passing the sound and debugging harder.

**Consequences.** Move to XPC if a long test shows crashes or memory that is not returned.
