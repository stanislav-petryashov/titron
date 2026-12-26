# 5. Translation scheduling

Status: accepted, 24.12.2026. Supersedes the proposal with Hy-MT3 of 23.12.2026.

**Context.** One translator is fast enough to make both the drafts and the final translation. The previous phrase in the request improves quality for all checked models.

**Decision.** The drafts and the final translation are made by one model: Translate Gemma 4 Sub E4B; E2B stays the lighter option for 16 GB. The request has up to three previous phrases with their translation (at first there was one, [measurement](../BENCHMARKS.md)). The final translation is more important than a draft and cancels it. Words that matched in two drafts in a row are pinned in the next draft. The final translation is made anew.

**Alternatives.** Yandex-8B-WMT26 is equal to E4B in the blind test and better by MetricX, but its agreement forbids material with personal data. A pinned beginning in the final translation makes the translation slightly worse.

**Consequences.** The choice for a Mac with 24–36 GB was not checked. Work on 16 GB is based on a simulation.
