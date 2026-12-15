# `agents-md-stale`

The negative half of `agents-md-recorded`, and it is not hypothetical. The `standards` skill,
`references/end-to-end-run.md`, records `C:\Program Files\UiPath\Studio\` being correct on
2026-11-04 and an **empty directory** on 2026-11-05 — the robot had moved to
`C:\Program Files\UiPathPlatform\Robot\26.0.204-cloud.25540\` overnight. That file carries the
blunt instruction *"STALE BY DESIGN — ask, do not copy"* about its own recorded path.

So a path cached in `AGENTS.md` is treated as a **cache, not a promise**:

| | |
|---|---|
| it resolves | use it, `source = agents-md`. That is `agents-md-recorded` |
| it does not resolve | say so, and **carry on down the sources**. This case |

The fixture reproduces the overnight move exactly: `ProgramFiles/UiPath/Studio/` still exists as an
empty directory (the real symptom — the folder does not vanish, it empties), the real install is
under `UiPathPlatform/`, and `AGENTS.md` still points at the old one.

Three things are asserted, and the third is the one that matters:

1. the recorded path is **not** returned;
2. the note names it, so the stale Environment block gets corrected rather than silently
   worked around;
3. the result is **found**, from the next source down — a stale cache is not a blocker, and this is
   the same mistake as "not installed" in a different coat.
