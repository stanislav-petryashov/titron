# 4. Single-pass speech recognition

Status: accepted, 24.12.2026. Supersedes the proposal of a second pass of 23.12.2026.

**Context.** On separate recordings GigaAM v4 is more accurate when it hears the whole phrase. On continuous speech (42 minutes) reading again gave more mistakes: substitutions and omissions 6.1% versus 5.0%, the translation is worse by 0.66 MetricX.

**Decision.** The text is written by one streaming pass of GigaAM v4 RNN-T with a 320 ms window. The finished phrase is taken from it unchanged. There is no separate editor.

**Alternatives.** A second pass with the same model, Whisper with a dictionary, S1-mini: they did not improve the Russian text.

**Consequences.** Speech recognition mistakes stay in the English text. The translator fixes part of them from the previous phrases. The second pass can be brought back if the phrase boundary becomes exact.
