# Before we start — what the person has to supply, asked once

Questions came back from colleagues with no development background, on their first runs, and they
share one cause: **the prompts assumed they knew what to have ready — or asked them something only
the machine could answer.**

| What they asked | What had actually happened |
|---|---|
| *"Why was there no live capture after scaffolding?"* | Stage 4–5 found no live application session, chose OFFLINE mode and produced `TODO_SELECTOR` placeholders. Nobody had told them to open the application, and the OFFLINE notice was easy to miss |
| *"How do UiRobot / `uip login` connect to Orchestrator?"* | The agent correctly asked before touching Orchestrator — but *"may I run `uip login`?"* is not a question a non-developer can answer, and nothing said that only stage 7b onwards needs Orchestrator at all |
| *"How do we run tests without test data?"* | Stage 6 expected a test-data workbook. With none, it stalled |
| *"It says Studio is not installed — but it is open on my screen?"* | A fixed list of three install paths missed the real one. Stages 2 and 3 stopped two rungs short of **L3** over a sentence about the machine that the check could not support. Item 0 below |

So collect what the run will need **once, up front, in plain language** — and **settle by machine
anything the machine can settle**, which is the other half of the lesson. Everything from stage 1
through capture and wiring then runs without stopping, except where a person is genuinely
needed.

## When to ask

A new project, or no `Documentation/Progress.md`. On a resumed project, read the answers back
out of `Progress.md` and **do not ask again**.

**Skip any item the solution design or `Progress.md` already answers.** An SDD that names the
application has answered "which application"; it has not answered "will it be open on this PC".

## Item 0, and it is not a question: is UiPath Studio on this PC?

**This is the first item on the checklist, and it is answered by the machine, not by the person.**

Nothing from stage 2 onwards gets past **L3** without Studio: stage 2's gate *is* L3, the capture
tool lists no subcommands without a Studio session, and stage 3 ends at L3 too. So it is settled
first — before the process document, before anything.

**Run discovery before asking. Do not open with a yes/no.**

```bash
<project-scaffolding skill>/scripts/preflight.sh          # reports it, with the version and source
pwsh -NoProfile -File <project-scaffolding skill>/scripts/find-uipath-tools.ps1
```

| What discovery says | What to say, and what to do |
|---|---|
| **Found** | Nothing. Record the path, version and source in `Progress.md` and carry on. Do **not** ask a question whose answer you already have — this is the item the checklist exists to *remove* |
| **Not found** | *"I could not find UiPath Studio on this PC. If it is installed, what is the path to it, or to the folder it is in?"* — **ask for the path, not whether it exists.** The person may well not know whether it is "installed"; they can usually find a folder |

**Never say "Studio is not installed".** Discovery checked a list of sources and none answered;
that is a statement about the search, not about the machine. The demo run turned a missed path
into a false blocker and stopped two stages short of L3 — the whole reason this item is here. The
`project-scaffolding` skill, `references/finding-uipath-tools.md`.

If the person cannot produce a path either, *then* it is a genuine open item: say which stages it
holds (2, 3 and capture cannot reach L3) and that everything up to the solution design still runs.

### Found, but not running with the project open

A different thing, and it must be said in **plain words** rather than as a `WARN` line — before
stage 2's L3 check and again before the first capture:

> Studio is installed, but it is not open with this project. Two commands and a click:
> I will run `uip rpa studio start`, then please open this project in the Studio window that
> appears. Until then the screen-capture tool reports no commands at all, which looks like a
> broken tool and is not one.

Note that `uip rpa instances list` reporting an instance does **not** mean Studio is on screen: it
also lists the CLI's own headless backend (`UiPath.Studio.Helm.exe`), which `uip rpa run`
provisions for itself. Check the image name before telling anyone Studio is running.

## The four items to ask

**One question per message.** A list of four gets one answer and three shrugs — the same rule as
the open decisions. Keep stage numbers, skill names and file names out of the question itself;
the table's *used at* column is for your own sequencing, not for the person.

| # | Ask, in these words | Used at |
|---|---|---|
| 1 | *"Please attach or give the path to the process document (PDD)."* | stage 1 |
| 2 | *"When we reach the screen-capture step, the application (Finnova / Avaloq / the website) must be open and logged in **on this PC**, with the **robot's account, not an admin account**. Will that be possible?"* | stage 4–5 |
| 2b | *"Does the start page need a login?"* — only if the solution design does not already say. For a browser target this is what lets stage 4–5 decide **without stopping to ask**: no login means the page is opened and capture begins | stage 4–5 |
| 3 | *"Do you have a test-data workbook? If not, I can create sample data from the documents. Every sample row is marked for you to confirm."* | stage 6 |
| 4 | *"Some steps need to download UiPath packages from the company's package server, which signs in with your UiPath account. May I do that automatically for this project whenever a package is missing? (yes / ask me each time)"* | stage 2, and before capture |
| 5 | *"The first real run (step 7b) needs this PC connected to Orchestrator TST. Connect when we get there, or not at all for now?"* | stage 7b |

Item 2 is the one that decides whether the run produces a working automation or a scaffold.
*"Will that be possible?"* is a yes/no about the **future**, not permission to continue without
it: a *yes* means the capture stage will pause and wait, a *no* means it will pause and offer
the offline route explicitly. Neither answer lets the stage downgrade itself silently.

**Item 4 is a standing consent, and a deliberately narrow one.** Record the answer and do not ask
again for this project. It covers **package restores for this project only** — never `uip login`,
never publishing, never starting a job, never any change to Orchestrator. Say that in the recorded
line, so the scope is written down rather than remembered. *Ask me each time* keeps today's
behaviour: the question before every restore. Why it exists, and the three cases where no question
is needed at all: the `security` skill, `references/orchestrator-assets.md` → *The one standing
consent*.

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
| UiPath Studio | <version> at <path> — found by <source>, not asked |
| UiRobot | <version> at <path> — found by <source>, not asked |
| Process document | <path, or "none — started from the SDD"> |
| Live application for capture | yes / no — <application>, <account role>, on <this PC / elsewhere> |
| Start page needs a login | yes / no — <what the person or the SDD said> |
| Test data | workbook at <path> / none — sample data to be built and confirmed |
| Package downloads | yes, standing consent for package restores **in this project only** — not `uip login`, not publishing, not jobs, not any Orchestrator change / ask me each time |
| Orchestrator TST | connect at 7b / not for now |
```

The first two rows are **recorded, not asked** — and recording them is not bookkeeping: discovery
reads them back as one of its sources, so a resumed session skips the search. A row that no longer
resolves is re-discovered and corrected rather than trusted; this estate has two observations a
day apart where the first had become an empty directory.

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
