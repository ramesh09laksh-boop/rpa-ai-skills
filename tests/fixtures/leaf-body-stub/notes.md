# `leaf-body-stub`

A leaf workflow whose body does nothing. Both fixtures declare the IDENTICAL contract —
`in_Config`, a business key, an `out_` outcome — so no contract rule can tell them apart. Only
this rule can, and that is the point: the four contract rules check the signature, this one
checks the body.

| | |
|---|---|
| `bad` | body is one `ui:LogMessage` |
| `good` | the same plus a real `uix:NClick` |

Deliberately narrow: one real activity is enough to silence it. Partial work is not its
business.

## `bad-throwing-stub` — the blind spot that was open from v0.2.4 to v0.2.6

**This is a second trigger SHAPE, not a variant of the first, which is why it is its own case.**

Stage 3 wires the Framework to leaf workflows stage 4–5 has not written yet, so it creates a
*signature-only stub* per leaf: the full `_System` contract in `x:Members`, body of a
`Log Message` (Error) **and a `Throw`**. The `Throw` is load-bearing and is not up for debate — a
`Log Message`-only stub runs **green** and does nothing, which is the worse failure of the two.
`wiring-the-framework.md`, *Wiring before the leaf workflows exist*.

But `Throw` is a substantive activity, so it **silenced this rule**, and v0.2.4 recorded the blind
spot as a deliberate decision:

> The `Throw` stays regardless, because the trade is not close […] But it means **the checker
> cannot count the stubs**, so the ledger's *body real* column and the stage 3 report's named stub
> count are the only records — both now required.

**Does that reasoning still hold?** The first half does and is unchanged here: the `Throw` stays.
The second half does **not**. A demo project shipped **six** throwing stubs and this checker
reported **0 warnings** on them, with the ledger column and the report count supposedly covering
it. Two hand-maintained records are not a substitute for a check — which is the premise of every
rule in this file. So the conclusion is reversed and the premise kept.

**The carve-in is on the shape, not on `Throw`.** A body made of nothing but logging and/or
throwing is a stub; `Throw` remains substantive everywhere else. `good-real-work-that-throws` is
what holds that line:

| | |
|---|---|
| `bad-throwing-stub` | `Log Message` + `Throw`, nothing else — **must fire** |
| `good-real-work-that-throws` | a real `uix:NClick` **and** a `Throw` inside an `If`, which is this estate's `BusinessRuleException` pattern — **must stay silent** |

Without the second case the fix would be indistinguishable from "`Throw` is no longer
substantive", which would fire on correct error handling in every leaf in the estate — the exact
cry-wolf failure that got the rule left narrow in the first place.

**The finding text differs for this shape, deliberately.** A throwing stub *fails loudly*; saying
it "reports green and performs no work" would be false, and a rule that describes the wrong
consequence stops being believed. It says instead that this is the correct stage 3 shape, expected
mid-build, and must not survive stage 5.

## `good-declared-mock` — the carve-out, which came from calibration

| | |
|---|---|
| `good-declared-mock` | `Mock_System/Mock-Acme_Login.xaml`, body a `Comment` and a `LogMessage`. The rule must be **silent** |

A workflow under `Mock*/` or named `Mock-*` / `Mock_*` is a **declared** mock: doing nothing is
its entire job, and the declaration is in the path rather than in the text.

This is not a hypothetical. Run against UC252 — a real Windows project — the rule fired **7**
times: 6 under `Mock_System/`, and **1** on `Bottomline_System/Bottomline_Logout.xaml`, a real
leaf whose body is a `Comment` and a `LogMessage`. Only the last is this rule's business. The
other six are six findings telling a reader that a mock is a mock, which is how a rule gets
blanket-suppressed — and that suppression would have hidden the one true positive sitting next
to them. After the carve-out: **1 finding, the true one.**

The mock layer is `unresolved-mock`'s to report, and that rule now recognises the same declared
shape — see `../unresolved-mock/notes.md`.