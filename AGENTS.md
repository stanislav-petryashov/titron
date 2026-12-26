# Development rules

Start with `docs/PROGRESS.md`: it has the current stage and the next task. How the app works: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). How to build it: [docs/BUILD.md](docs/BUILD.md).

- Talk to the user in Russian. Everything in the repository is in English: code, identifiers, comments, documents, commit messages.
- No Cyrillic in the repository. The exceptions are the Russian localization in `Packages/Titron/Localization/ru.lproj`, Russian text that is test data in `Packages/Titron/Tests`, `README.ru.md` with the links to it in the other README files, and model output quoted in «» in `docs/BENCHMARKS.md`. Check with `scripts/check_cyrillic.sh`.
- Do not start the next stage without the user's explicit consent. Do not build features of later stages in advance.
- Do not publish the app, the models or the repository without permission.
- Swift 6, strict concurrency. No allocations, locks or logging in the audio callback.
- `TitronCore` and the UI do not import model libraries. A new dependency needs a reason in an ADR.
- Do not add telemetry. Do not write raw sound to disk or the text of speech to logs.
- Verify with a build and tests. Do not pass a calculation off as a measurement; state the conditions of a measurement in [docs/BENCHMARKS.md](docs/BENCHMARKS.md).
- The `benchmarks` folder (scripts, data, raw results) stays on the user's disk and is not in git. Run GPU measurements one at a time: `lockf benchmarks/stage05/data/gpu.lock <command>`.
- `docs/PROGRESS.md`, `docs/DECISIONS.md`, `docs/SCENARIOS.md` and `docs/superpowers` (designs and plans) also stay on the user's disk and are not in git. The documents in git do not link to them.
- Mark a temporary solution with `shortcut: <the limit>, <when to replace it>`.
- Change `README.md`, `README.ru.md`, `README.es.md` and `README.pt-BR.md` together. A text of the interface gets a translation in every `Localization/*.lproj`.
- Update the documents after a stage. Each fact is kept in one file.
