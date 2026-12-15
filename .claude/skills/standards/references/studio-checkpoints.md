# Human checkpoints — what only a person can do

Some steps need a human at a screen. On a real run, "needs Studio" repeatedly ended an agent's
work with nothing the person could act on — no command, no error, no instruction.

This file is the other half of that. For each checkpoint: the exact steps, what *good* looks
like, and **what to paste back**. An agent that reaches one of these should name the checkpoint
and stop asking for anything else.

**Rule for the agent:** "needs Studio" is only acceptable with **the exact command you ran and
the error it returned**. Many steps that feel like they need a human do not — `uip rpa validate`,
`run` and `uia` need a Studio *session*, which `uip rpa studio start` provides. That is a
prerequisite, not a checkpoint.

---

## Checkpoint 1 — open the project and read the Error List (L3)

**When:** after scaffolding, and after wiring the Framework. A wiring stage is **not done**
below this.

**Why a person:** this is the only check that catches a project which passes
`validate-project` **and** `uip rpa build` and still does not compile. That exact combination
happened: both reported success while Studio showed
`BC31424: System.Data.DataRow … forwarded to System.Data.Common`.

**Steps**

1. Open UiPath Studio.
2. **Open** → the project folder (the one containing `project.json`).
3. Wait for the dependency restore to finish — the status bar stops moving.
4. Open the **Error List** panel (`View` → `Error List`, or Ctrl+\, E).
5. Set the filter to show **Errors and Warnings**.

**Good looks like:** zero errors. Warnings are allowed, but read them.

**Paste back**

- the **full text of every error row**, including the file name and line
- if restore failed: the unresolved package name and version
- if nothing is wrong, just: *"Error List empty, N warnings"* and the warning text

### Say which of the two things is actually blocking L3

L3 is **a person looking at a panel**. There are only two reasons it is not met, and they get
confused for each other:

| | Say |
|---|---|
| **Waiting for you to look** — Studio is on this PC and the project is there | *"I have reached L2 … The last check is one only you can do: open the project in Studio and tell me whether the Error List is empty. Here is exactly where to click."* L3 is **outstanding, not blocked** |
| **Studio could not be found** | *"Studio not found. Checked: …"* — and then **ask for the path**. See the `uc-delivery` skill, `references/before-we-start.md`, item 0 |

**Never report the first as the second.** On the demo run, a fixed-path check missed a real
install, the stage reported *"Studio is not installed"*, and two stages stopped — when Studio was
open on screen and the only outstanding thing was a person reading a panel. Before saying anything
about Studio's absence, run discovery: the `project-scaffolding` skill,
`references/finding-uipath-tools.md`.

And when Studio **is** found but has no instance with the project open, that is a third state with
its own one-line fix (`uip rpa studio start`, then open the project) — not an L3 failure and not an
absence. Note that `uip rpa instances list` reporting an instance does not prove Studio is on
screen: it lists the CLI's own headless `UiPath.Studio.Helm.exe` too.

**Record the person's answer.** *"Error List empty, 3 warnings — confirmed by \<name\> on
\<date\>"* in `Documentation/Progress.md`. An L3 that nobody is recorded as having looked at is a
bare PASS, which is what the evidence ladder exists to stop.

---

## Checkpoint 2 — run `Main.xaml` on TST (L3 evidence)

**When:** the first time you want to see the process move at all, in Studio.

> **This is L3 evidence, not L4.** The heading here used to say L4, which contradicted the
> ladder: a Studio Debug run executes the project **sources** in *your* Windows session, at a
> version no package ever held. The end-to-end rungs are **L4-local** (the packed package on the
> local UiRobot, in an Orchestrator folder) and **L4** (a job on a robot) — the
> `project-scaffolding` skill, `references/evidence-ladder.md`, and `end-to-end-run.md`.

**Before you start:** confirm you are on **TST**. Never PRD without named approval.

**Steps**

1. In Studio, with the project open, check the run configuration passes `in_ENV = TST`.
2. **Debug** → **Start** (or Run, if you do not want to step).
3. Let it run to the end. Do not stop it early — the Framework's End state is part of the test.
4. Open the **Output** panel.

**Good looks like:** the process initialises, processes **at least one** transaction, and ends
without an unhandled exception.

> **A green run that processed zero transactions is not a pass.** It is the estate's signature
> silent failure. If the log says 0 transactions, that is a finding, not a success — see
> `silent-failure-traps.md`.

**Paste back**

- the Output panel from `Initialization` to the final state — or, if it is long, the first 20
  lines, the last 20, and **every** `Warn` and `Error` line
- the **transaction count** the log reports
- the full exception text and stack trace of anything that failed

---

## Checkpoint 3 — the Orchestrator job, queue and logs

**When:** after publishing to TST, and at UAT.

**Steps**

1. In Orchestrator, go to the **folder** the process is deployed to.
2. **Automations** → **Processes** — confirm the process exists and its package version.
3. **Queues** — find the queue by name. Check **New**, **In Progress**, **Successful**,
   **Application Exception** and **Business Exception** counts.
4. **Automations** → **Jobs** — find the run. Note its state and duration.
5. Open the job and read its **Logs**.

**Good looks like:** the job is `Successful`, the queue shows items moving to `Successful`, and
Business exceptions (if any) are ones the SDD predicts.

> **Check the queue name matches the one in both `Settings` sheets, character for character.**
> A mismatch is the failure that throws nothing: the Dispatcher fills one queue, the Performer
> polls another, and **both jobs go green**. If the Dispatcher succeeded and the Performer
> processed nothing, check this first.

**Paste back**

- job state, duration, and the package version it ran
- the five queue counts above, and the **exact queue name** as Orchestrator shows it
- for any failed item: its `Reason` and `Details`

---

## Checkpoint 4 — a credential or an asset

**When:** `InitAllSettings` fails on an `Assets` row, or a login fails.

**Why a person:** an agent must never be given a credential, and must never create one. This
checkpoint exists so it can ask correctly instead of working around the problem.

**Steps**

1. In Orchestrator, **Assets** in the right folder.
2. Confirm the asset **exists**, with the **exact name** from the `Assets` sheet.
3. Confirm its **type** (Credential vs Text) and that it is scoped to the robot/machine that runs.
4. If it does not exist, create it — **you**, not the agent — and set the value yourself.

**Paste back:** the asset name, its type, and the folder. **Never the value.**

---

## Checkpoint 5 — live selector capture

**When:** resolving `TODO_SELECTOR` markers.

**Why a person:** the application has to be open, reachable and signed in, on an environment and
account you are authorised to use — and **the account has to be at the role the robot will run
as**. Only a person can create that account and hold its credential.

**Who creates the application account — and who never sees it**

| | |
|---|---|
| Creates the application account | **You**, or whoever administers that application. Never the agent. |
| Chooses its role | **You**, with the application owner. It must be the **least-privilege** role that can complete the process — the same role the production robot signs in at. |
| Holds the credential | **You**, until it is stored as an Orchestrator Credential asset (Checkpoint 4). |
| Receives the credential | **Nobody else.** The agent never receives it, is never shown it, and never types it. It is not pasted into the chat, a prompt, a snapshot, a definition file or a config sheet. |

An over-privileged account is not a harmless shortcut here. A higher role renders controls the
robot will never see, those controls land in the selector's ancestor chain, and the capture then
fails at runtime from the robot's session. **A capture made at a higher role is untrusted and is
re-captured** — the `web` skill, *Prerequisite — capture under the role the robot runs as*.

**Steps**

1. Run preflight against the project: `scripts/preflight.sh <project>` (the
   `project-scaffolding` skill). Fix anything it flags — especially the capture pin, which has
   its own fix script (the `project-scaffolding` skill, `scripts/set-capture-pin.ps1`) and the
   `web` skill's *The capture pin* for the rule itself.
2. Open Studio with the project, so the Studio-IPC commands have a session.
3. Sign in to the target application yourself, in the browser the capture will drive, **using the
   account at the robot's role** — not your own administrator account.
4. Confirm the admin-only controls for that application are **absent** from the screen. If any is
   visible, you are signed in above the robot's role; fix that before handing over.
5. Hand over: *"signed in as `<role>`, on screen X, admin controls absent, go ahead"*.

**Paste back:** which screen is showing, **which role the account holds**, and anything unusual —
a consent banner, an MFA prompt, a stale session warning.

**Never paste the credential**, and never paste a screenshot of a logged-in banking session —
those contain customer data (`prohibited-practices.md`).

### No live session is a **stop**, never a quiet downgrade

The failure this checkpoint exists to prevent is not a refusal. It is a stage that reaches
capture, finds nothing to capture, writes `TODO_SELECTOR` everywhere, reports OFFLINE in a line
nobody reads, and ends looking finished. A colleague with no development background then asks,
reasonably, *"why was there no live capture?"* — and by then the whole project has been
scaffolded against placeholders.

So when the stage is reached and no live application session exists: **stop, and say what to do
in words that assume nothing.** Not "no live session, proceeding OFFLINE":

> I need the application on screen before I can capture anything. Two things, in this order:
>
> **1. Start Studio and open this project.** In a terminal:
> `uip rpa studio start`
> The capture tool shows no commands at all until Studio has the project open — that is the most
> common reason capture looks broken.
>
> **2. Open <the application> and log in**, with the **robot's account** — not an administrator
> account. An admin sees buttons the robot never will, and a selector captured against them
> fails later, on the robot, in a way that is very hard to trace back to here.
>
> Then type `/start next` when ready.
>
> Meanwhile I am continuing with <the next item that does not depend on capture>.

**OFFLINE mode is chosen by the person, not inferred from the environment.** It applies only when
they say something equivalent to *"I can't open the application now, continue without capture"*.
When they do:

- scaffold per the `pdd-sdd-scaffolding` skill, and
- repeat in the stage summary **and** in `Documentation/Progress.md` that capture is still
  outstanding, naming the workflows it affects, and
- **do not let the stage's gate pass.** The gate is every `Documentation/Leaf_Ledger.md` row
  reading `yes` with each workflow run once against the live application. An offline scaffold
  meets none of that, and recording it as met is the defect, not the offline work itself.

---

## What an agent should say when it reaches a checkpoint

Not "this needs Studio". This:

> **Checkpoint 1 — Studio Error List.** I have reached L2: `uip rpa build` reports Success
> (command: `uip rpa build ./UC99_Thing`). L3 needs you.
> Please open `./UC99_Thing` in Studio, let the restore finish, open the Error List, and paste
> back every error row with its file name — or "empty" if there are none.
> Meanwhile I am continuing with <the next item that does not depend on this>.
