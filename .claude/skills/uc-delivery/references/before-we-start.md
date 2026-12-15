# Before we start — what the person has to supply, asked once

Three questions came back from colleagues with no development background, on their first run,
and all three have the same cause: **the prompts assumed they knew what to have ready.**

| What they asked | What had actually happened |
|---|---|
| *"Why was there no live capture after scaffolding?"* | Stage 4–5 found no live application session, chose OFFLINE mode and produced `TODO_SELECTOR` placeholders. Nobody had told them to open the application, and the OFFLINE notice was easy to miss |
| *"How do UiRobot / `uip login` connect to Orchestrator?"* | The agent correctly asked before touching Orchestrator — but *"may I run `uip login`?"* is not a question a non-developer can answer, and nothing said that only stage 7b onwards needs Orchestrator at all |
| *"How do we run tests without test data?"* | Stage 6 expected a test-data workbook. With none, it stalled |

So collect what the run will need **once, up front, in plain language**. Everything from stage 1
through capture and wiring then runs without stopping, except where a person is genuinely
needed.

## When to ask

A new project, or no `Documentation/Progress.md`. On a resumed project, read the answers back
out of `Progress.md` and **do not ask again**.

**Skip any item the solution design or `Progress.md` already answers.** An SDD that names the
application has answered "which application"; it has not answered "will it be open on this PC".

## The four items

**One question per message.** A list of four gets one answer and three shrugs — the same rule as
the open decisions. Keep stage numbers, skill names and file names out of the question itself;
the table's *used at* column is for your own sequencing, not for the person.

| # | Ask, in these words | Used at |
|---|---|---|
| 1 | *"Please attach or give the path to the process document (PDD)."* | stage 1 |
| 2 | *"When we reach the screen-capture step, the application (Finnova / Avaloq / the website) must be open and logged in **on this PC**, with the **robot's account, not an admin account**. Will that be possible?"* | stage 4–5 |
| 3 | *"Do you have a test-data workbook? If not, I can create sample data from the documents. Every sample row is marked for you to confirm."* | stage 6 |
| 4 | *"The first real run (step 7b) needs this PC connected to Orchestrator TST. Connect when we get there, or not at all for now?"* | stage 7b |

Item 2 is the one that decides whether the run produces a working automation or a scaffold.
*"Will that be possible?"* is a yes/no about the **future**, not permission to continue without
it: a *yes* means the capture stage will pause and wait, a *no* means it will pause and offer
the offline route explicitly. Neither answer lets the stage downgrade itself silently.

Item 4 needs one sentence of context, because *"connect to Orchestrator"* means nothing to
someone who has not met it: **everything before step 7b runs on this PC alone.** No sign-in, no
server, nothing that can reach the bank's robot platform. The connection is needed only when the
automation is run for the first time the way a robot would run it.

## Record the answers

In `Documentation/Progress.md`, so a resumed session does not re-ask. Non-secret facts only —
`Progress.md` is a committed file, and an account **name** is fine where its password never is.

```markdown
## Before we start — answered <YYYY-MM-DD>

| | Answer |
|---|---|
| Process document | <path, or "none — started from the SDD"> |
| Live application for capture | yes / no — <application>, <account role>, on <this PC / elsewhere> |
| Test data | workbook at <path> / none — sample data to be built and confirmed |
| Orchestrator TST | connect at 7b / not for now |
```

Any item the person could not answer stays an **Open Question** in the SDD. A guessed answer is
worse than an open one here: each of these decides whether a later stage pauses or proceeds.

## Then print one screen, and start

Before the first command, say what will happen and where it will stop. One screen, no jargon:

```
Here is the plan.

  1   Read the process document and write the solution design        I do this
  2   Create the project from the right template                     I do this
  3   Wire the framework to the transactions                         I do this
  4-5 Capture each screen and write each workflow                    NEEDS YOU: the
                                                                     application open and
                                                                     logged in on this PC
  6   Turn the test data into config and test cases                  I do this
  7   Review                                                         I do this
  7b  Run it end to end for the first time                           NEEDS YOU: this PC
                                                                     connected to Orchestrator
                                                                     TST  (type /connect)
  8   Check it is ready for user testing                             NEEDS YOU: a run on a robot
  9   Check it is ready to deploy                                    NEEDS YOU: approval

I will not touch production, will not use real customer data, and will never ask you to
type a password into the chat. Starting at stage 1.
```

Then begin. Do not ask whether to begin — the checklist was the asking.

## Saying where the project is, in plain words

Wherever progress is shown — in `Progress.md` or back to the person — put the meaning next to
the level. The rungs are the evidence ladder's and are not renamed; what changes is that each
one says what it means:

```
✅ checked (L1) → ✅ builds (L2) → ✅ packaged (L2b) → ✅ opens clean in Studio (L3)
→ ✅ ran on this PC (L4-local) → ⏳ waiting: run on a robot (L4)
```

And say this plainly the first time a run is reported, because it is the most expensive thing a
non-developer can misread:

> **`UiRobot execute` exits with code 0 even when a transaction failed.** The result comes from
> the execution log and the acceptance table, never from the exit code.

That is not a caveat about this project. It was observed twice on 2026-11-04, identical to five
passing runs, and a check keyed on the exit status is a silent false pass. Detail, and the
command that reads the log instead: the `project-scaffolding` skill,
`references/evidence-ladder.md`.
