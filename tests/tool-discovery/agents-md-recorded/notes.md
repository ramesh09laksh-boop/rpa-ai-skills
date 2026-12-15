# `agents-md-recorded`

Source 3 closes the loop: discovery **records** what it found in the project's `AGENTS.md`
Environment block, and a later session on the same PC **reads it back** instead of paying for the
search again.

The fixture writes the block in the shape `uc-delivery` ships it — a two-column table with the row
names bolded (`| **Studio path** | … |`), because that is what the template produces and the row
matcher has to tolerate the asterisks.

No layout roots are stubbed and no other source is armed, so `AGENTS.md` is the only thing that can
answer. The install is under `D_Install/` to make that unambiguous.

The matching negative is `agents-md-stale`: a recorded path is a cache, not a promise.
