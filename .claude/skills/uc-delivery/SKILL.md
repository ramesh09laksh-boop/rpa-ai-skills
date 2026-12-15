---
name: uc-delivery
description: The front door for building a UiPath automation in this estate end to end. Use when asked to implement, build or kick off an automation from a PDD or SDD, to start UC<NN>, to continue or resume an existing UC project, or when someone asks "where do I start" with a UiPath project. Runs preflight, drives the ten delivery stages in order with a check gate per stage, asks the open decisions one at a time in plain language, pauses at the points that need a person, and routes to the skill that owns each piece — standards, project-scaffolding, pdd-sdd-scaffolding, web, security, finnova-library, avaloq-library. Trigger on "build this from the PDD", "implement the SDD", "start a new UC project", "continue UC<NN>", "what's next on this project".
---

# UC delivery — the conductor

This skill holds no estate knowledge of its own. It decides **what happens next**, which skill
owns it, and what counts as finished. Everything else is a link.

If you know exactly which stage you are on, go straight to that skill. This file is for
"build this from the PDD" and for picking up a project someone else left half-done.

**`/start` is the user entry point onto this skill** — `/start` to resume and see the stage
list, `/start <number>` to jump to a stage, `/start next` to continue. It chooses *where to
begin* and hands the work straight here; every gate, decision and safety rail below still
applies, and wins over anything the command says. **`/connect` is the one other command a
non-specialist needs**, and only from stage 7b: it walks them through connecting this PC to
Orchestrator TST.

## Before anything: preflight and state

```bash
# 1. environment -- read-only, prints a one-line fix per failure
<project-scaffolding skill>/scripts/preflight.sh [<project-dir>]
<project-scaffolding skill>/scripts/preflight.ps1 -ProjectPath <dir> -FolderPath <folder>

# 2. is this a new project or a resumed one?
cat Documentation/Progress.md        # exists -> resume from "next"; absent -> new, create it
```

### Read the preflight result properly — `SKIP` is not `OK`

`OK` checked and passed · `FAIL` checked and failed, blocking · `WARN` a problem you may proceed
past knowingly · **`SKIP` not checked at all — nothing is known either way.**

**A `SKIP` is an open item a person has to verify, and "0 blocking" does not mean the environment
is good** — it means nothing blocking was found *among the checks that ran*. The robot-side
prerequisites can never be checked from a developer machine, so they always `SKIP`. List each one
back as something to confirm, name who can confirm it, and say you are proceeding unverified;
never report a preflight with SKIPs as "environment ready", and never report the *count*.

Two further lines that look like absences and are not — a `WARN` that Studio or UiRobot was **not
found** is a statement about the search, so **ask for the path** rather than saying it is not
installed; and `OK UiPath Studio` with `WARN Studio instance` means *"installed, not open with this
project"*, which has a one-line fix. Full table: `references/reading-preflight.md`.

### Before we start — collect what the run will need, once

**Item 0 is settled by the machine, not by a question: is UiPath Studio on this PC?** Run
discovery first and record what it found. Nothing from stage 2 onwards reaches **L3** without
Studio, so it comes before the process document — and *"not found"* is never reported as *"not
installed"*: ask for the path only once discovery has failed, and ask for a **path**, not a
yes/no.

Then, on a new project or one with no `Progress.md`, **ask for everything else the run needs up
front, in plain language, before the first command**: the process document, whether the application
can be open on this PC for the capture step and whether its start page needs a login, whether a
test-data workbook exists, **whether packages may be downloaded from the company package server
when one is missing** (asked once, for this project only), and whether this PC will be connected
to Orchestrator TST at stage 7b. One question per message; skip anything the SDD or `Progress.md`
already answers; record the answers in `Progress.md` so a resumed session does not re-ask. Then
print one screen saying what will happen and where it will pause, and start — the checklist
**was** the asking.

Exact wording, the `Progress.md` block, the summary screen, and how to say the evidence ladder in
words a non-specialist can act on: `references/before-we-start.md`.

This is what stops the three failures that a non-developer actually hits: a capture stage that
silently downgrades to placeholders, an Orchestrator question nobody can answer, and a test
stage waiting on a workbook that does not exist. Each is handled at its stage below, but all
three are *decided* here.

**`Documentation/Progress.md` is the state of the build.** Update it after **every** item —
done / blocked / next, with the command that proved "done". A restart then resumes instead of
re-deriving, and it is the only place a captured Object Repository reference id survives.

**`git init` and a `.gitignore` before the first change, then commit per item.** Without this
there is no baseline and "what did that stage change?" has no answer.

## The platform, and the project's Environment block

**This estate is UiPath Automation Suite (self-hosted), not Automation Cloud.** Projects run on a
**UiRobot** through an **Orchestrator folder** — e.g. `Modern/RAP-Demo`.

**Do not assume Cloud.** The Orchestrator host is the estate's own Automation Suite URL, never
`cloud.uipath.com`; `uip login` reaches it with `--authority <host>` (that flag's help names
Automation Suite explicitly). Cloud-only features are not available by assumption — if one looks
like the answer, that is a question for the team, not a step.

Every project states its own environment in **its own `AGENTS.md`**, so no agent has to infer
it. Create this block at stage 2 and keep it current:

```markdown
## Environment

| | |
|---|---|
| Platform            | UiPath Automation Suite (self-hosted) — **not** Automation Cloud |
| Orchestrator host   | <https://orchestrator.example.internal> |
| Tenant              | <TenantName> |
| Folder path         | Modern/RAP-Demo |
| Robot machine       | <MACHINE-NAME> |
| Windows account     | <DOMAIN\svc-rpa-account> (unattended, interactive session) |
| Package feed        | the feed this folder uses — <name or URL> |
| Environment         | TST  ·  production is <folder path>, separate approval required |
| uip login           | `uip login --authority <host> --tenant <tenant> --profile <tst|prd>` |
| **Studio path**     | found by preflight — `<path>` (`<version>`, via `<source>`) |
| **UiRobot path**    | found by preflight — `<path>` (`<version>`, via `<source>`) |
| **Robot user**      | <DOMAIN\account the robot service runs as> |
| **Robot connected to Orchestrator?** | yes / no — asked, not probed |
```

**The two path rows say "found by preflight", never a default path.** This row used to read
`C:\Program Files\UiPath\Studio\UiRobot.exe`, which was correct on one machine on one day — and an
*empty directory* the next, the robot having moved to `...\UiPathPlatform\Robot\<version>\`
overnight. A plausible default in a template is worse than a blank: it gets copied, it looks
answered, and when it is wrong the symptom is *"UiRobot is not installed"*. Fill both rows from
`preflight`'s own output — path, version **and which source found it** — and re-run discovery
rather than trusting the row if anything about the machine changed. The `project-scaffolding`
skill, `scripts/find-uipath-tools.ps1`.

Recording them is not bookkeeping: discovery **reads these rows back** as one of its sources, so a
resumed session on the same PC skips the search entirely.

The last three rows are what an **L4-local** run needs, and they are **asked for once, together**,
at the start of stage 7b — not one question per step. Without the folder path a credential asset
has nowhere to resolve from; without knowing whether the robot is connected at all, an asset
failure is unreadable. `UiRobot` has no status verb and `connect`/`disconnect` rebind the machine's
robot service, so *that* is a question, not a probe — unlike the **paths** above, which are
discovered and must not be asked for until discovery has failed. The `standards` skill,
`references/end-to-end-run.md` Part 0.

**Non-secret facts only.** Names, hosts, paths, accounts, folder paths. **Never** a password,
token, client secret, API key or connection string — those live in Orchestrator assets, and
`AGENTS.md` is a committed file. If a field cannot be filled without a secret, leave it out.

Keep **TST and production as separate login profiles** so a command cannot hit the wrong one by
default. Detail: the `standards` skill, `references/decisions.md` §0.

## The ten stages, and the gate on each

A stage is not done until its gate is met. Gates use the evidence ladder — **L1** static,
**L2** compiles + analyzer, **L2b** packs, **L3** Studio Error List empty, **L4-local** the
packed package run by the UiRobot on this machine in an Orchestrator folder, **L4** a real job on
TST in the Orchestrator folder, on a robot, with the SDD acceptance table (the
`project-scaffolding` skill, `references/evidence-ladder.md`). A **sources** run
(`uip rpa run`, Studio Debug) or a mocked run is **L3 at most**. L4-local is the default
end-to-end run and needs no `uip login`; L4 is **ask-first**.

**Say the level in words wherever a person reads it** — in `Progress.md` and in anything shown
back to the user. The rungs are not renamed; each one says what it means:

```
✅ checked (L1) → ✅ builds (L2) → ✅ packaged (L2b) → ✅ opens clean in Studio (L3)
→ ✅ ran on this PC (L4-local) → ⏳ waiting: run on a robot (L4)
```

And state plainly, the first time a run is reported: **`UiRobot execute` exits with code 0 even
when a transaction failed.** The result comes from the execution log and the acceptance table,
never from the exit code.

### Every stage report opens with three plain lines

Before any table, code, rule id or commit — and then the technical detail underneath, unabridged:

```
✅ Done: <what, in plain words>
⏸ Waiting on you: <the exact action, or "nothing">
➡ Next: <the next stage, and whether it needs anything from you>
```

The demo's reports were accurate and unreadable: they opened with `BC31424`, `SY-USG-016`, `L2b`
and *"five preflight SKIPs"*. **⏸ carries the action, never the condition** — *"open the Error List
and tell me if it is empty"*, not *"L3 outstanding"* — and *"nothing"* is written out rather than
left blank. Rewriting one demo report this way is what exposed *"L3 pending — Studio not
installed"* as false: Studio was running, and the stage was waiting for a person to read a panel.
Rules, the four traps and a worked before/after: `references/reporting.md`.

| # | Stage | Load | Gate |
|---|---|---|---|
| 1 | PDD → SDD | `standards` (`references/sdd-outline.md`), `security` | Every transaction type and its work-item columns defined; Open Questions listed |
| 2 | SDD → Project | `project-scaffolding` | **L3**, and the project folder renamed off the template's name |
| 3 | Wire the Framework | `standards` (`references/wiring-the-framework.md`), `security` | **L3**; the 0-transaction guard observed firing **on `GetTransactionData` alone, both directions**; and a report carrying all four required blocks |
| 4–5 | Capture **and** develop, one workflow at a time | `web` + `standards` + the app skill(s); `pdd-sdd-scaffolding` only in OFFLINE mode | Every row of `Documentation/Leaf_Ledger.md` reads `yes`, **and** each workflow was run once against the live application with the command recorded. `.objects/` committed |
| 6 | Test data → tests | `standards` (`references/test-data.md`), `security` | `Tests.xlsx` built; no case marked passed without a run. **No workbook is not a blocker** — build sample data and mark every invented value |
| 7 | Review | `standards`, `security`, app skill(s) | Analyzer clean, **and the report names which rule set ran** |
| 7b | End-to-end run | `standards` (`references/end-to-end-run.md`), `security` | **L4-local (folder: …)** by default — the packed package run by the local UiRobot in a folder, with the acceptance table. Then **L4** (**ask first**) — a real job on a robot. A Successful run that processed 0 transactions is a failure at either level |
| 8 | UAT readiness | all of the above | **L4** — a real job, with state, logs and the SDD acceptance table. L4-local does not substitute |
| 9 | Deployment readiness | `standards` (`references/deployment.md`), `security` | TST first, at **L2b** and **L4**. PRD only with named approval |
| 10 | Change / enhancement | whatever the project already uses | Re-run 6–8 for what the change touches |

**Stage 2 is not done while the project folder still carries the template's name.** The fetch
lands each template in a folder named after the *template* — `REFramework-Dispatcher-Base` —
because that is the only name it has. The rename is the one instantiation step with **no
symptom**: the project compiles, packs and runs perfectly well under the template's name, so
nothing downstream forces it and it survives to review. Apply the agreed project name to all
three places in one commit — the **folder**, `project.json → name`, `project.uiproj → Name` —
and treat `project-folder-not-renamed` (error) or `folder-name-mismatch` (warning) from
`validate-project` as blocking the stage. Checklist: the `project-scaffolding` skill,
`references/instantiating-templates.md`.

**A project that will capture gets the capture pin fixed automatically, at stage 2 and again
before the first capture in 4–5.** Both UI Automation packages have to be at the estate's capture
version or `uip rpa uia` lists zero subcommands, which reads as a broken CLI and costs an
afternoon. The `project-scaffolding` skill, `scripts/set-capture-pin.ps1` / `.sh` does it: run it
**without asking** — it edits only the project's own `project.json` — then commit that change on
its own, saying why. It refuses on a project that captures nothing, such as a Dispatcher, and that
must stay true. The rule itself — which projects, which version, why both packages — is the `web`
skill, *The capture pin*; `preflight` still only reports it and still changes nothing.

**Run it with `-AutoRestore`, because a pin without a restore is not in effect** — the packages
are only *installed* by `uip rpa restore`, so the edit alone leaves `uip rpa uia` listing zero
subcommands: applied-looking and doing nothing. `-AutoRestore` narrows the ask-first question to
the case that actually authenticates. It runs **without asking** when every dependency is already
in the local NuGet cache or when no Orchestrator feed is configured; it **stops** when the token is
expired, since a restore you are not signed in for fails as *"the package is not on the feed"* and
sends people to change a pin; otherwise it asks **once per project**, as a standing consent
recorded in `Progress.md` and scoped to **package restores for this project only** — never
`uip login`, publishing, jobs or any Orchestrator change, and say so each time it is used. After
any restore it re-runs the smoke test and reports *"Capture is ready"* or why not. The defined
exception and the exact question: the `security` skill, `references/orchestrator-assets.md`.

**Stages 4 and 5 are one loop, not two stages.** Per workflow: place and name → capture → link →
**re-run `validate-project`** → author → run once → pack → ledger row → commit → next workflow.
Capturing every screen first and authoring afterwards is what let a project with a live session
ship `TODO_SELECTOR` placeholders and no capture at all. In LIVE mode a whole workflow is never
deferred to `TODO_SELECTOR`; only an individual target that fails the registration gate is, with
the reason recorded. Ledger template and column meanings: the `standards` skill,
`references/leaf-ledger.md`.

**No live session is a pause, never a quiet downgrade to OFFLINE.** Reaching the capture step
with nothing on screen means **stop and say what to do**, in words that assume no background:
start Studio and open this project (`uip rpa studio start` — the capture tool lists no
subcommands without it), open the application and log in with the **robot's** account, then
*"type `/start next` when ready"*. Report the preflight capture smoke test in plain words too,
not as a raw `FAIL` / `SKIP` line. OFFLINE is used **only** when the person explicitly chooses
it; then the stage summary and `Progress.md` both repeat that capture is outstanding, and **the
gate does not pass**. The wording to use, and why this is the failure a non-developer actually
hits: the `standards` skill, `references/studio-checkpoints.md`, Checkpoint 5.

**`validate-project` is in that loop because linking is a code-generation step, and L1 is not a
once-before-authoring gate.** Linking rewrites the workflow and injects `sd:` / `sd1:`
(`System.Drawing.Common` / `System.Drawing.Primitives`) without declaring the assemblies — 14
findings on the Google project, **with `uip rpa build` and `uip rpa pack` both reporting
Success**. Only `validate-project` reported them. L1 is cheap, static and re-runnable; re-run it
after anything that rewrites a `.xaml` you did not type, which means after a link and after a
template fetch. The `web` skill, the end of the capture loop.

**Name each leaf before authoring it, not after.** The folder is `<Application>_System/` — one
per application the SDD names — and the file is `<Application>-<Subject>_<Verb>.xaml` with the
prefix **derived from the folder**: `Web_Nav_System/Web_Nav-Table_Extract.xaml`,
`Finnova_System/Finnova-Valoren_Search.xaml`. Nothing downstream cares about the name either, so
this is the same class of step as the folder rename above — and it is worse to postpone: once a
workflow is wired, every rename costs an edit to each `Invoke Workflow File` pointing at it,
which is why a wrong name stays wrong. `validate-project` reports an unprefixed leaf as
`leaf-name-prefix`. Rules: the `standards` skill, `references/naming-conventions.md`; folder
choice: the `standards` skill, `references/where-does-it-go.md`.

**Stage 3 wires against leaf workflows that do not exist yet, and `uip rpa build` enforces the
contract.** Verified on rpa-tool 1.204.2: build fails when an invoked `.xaml` is missing, when an
argument name is absent from the callee's `x:Members`, and when a passed type does not match the
declared one — and **passes** when the caller omits a declared argument, or when the callee's body
is only a `Log Message` and a `Throw`. So the stage creates a **signature-only stub** per leaf:
the full `_System` contract in `x:Members`, body of a `Log Message` (Error) **and a `Throw`**.
Stage 5 replaces the body and keeps the signature. The `Throw` is load-bearing — a
`Log Message`-only stub runs green and does nothing — and it costs you the checker:
`leaf-body-stub` **now reports a throwing stub** — it did not until v0.2.7, and a demo shipped six
of them with the checker silent — so the stage 3 report's stub count, the ledger's *body real*
column and the checker must **agree**. Detail and the verification table: the
`standards` skill, `references/wiring-the-framework.md` → *Wiring before the leaf workflows
exist*.

**The stage 3 guard observation is of `GetTransactionData` alone, and needs no asset.** A
`Tests/Test-GetTransactionData_Zero_Items.xaml` builds `in_Config` inline — no `InitAllSettings`,
therefore no `Assets` row, no Orchestrator asset, no `uip login` — invokes
`Framework/GetTransactionData.xaml` in a `Try`, and asserts the guard's **own message**:

```bash
uip rpa run --project-dir <project> \
            --file-path "Tests\Test-GetTransactionData_Zero_Items.xaml"
```

Run it **both** ways: empty source → the guard throws; one item present → the test must fail.
A sources run is **L3 at most**, which is all this gate asks for. This is **verified on a folder
source only** — reaching an empty *queue* is an authenticated Orchestrator read, so on a queue
project say what the test needed rather than reporting the gate met by analogy. The Main-level observation —
through `InitAllSettings` and the real workbook — belongs to **stage 5/6** and again 7b; it
**needs the Orchestrator asset if the project signs in**, and it does not hold stage 3 open.
Procedure and the verified output: the `standards` skill, `references/wiring-the-framework.md` →
*Observing it in isolation*; the `Tests.xlsx` row: the `standards` skill,
`references/test-data.md`.

**Stage 3's report is four blocks, and the gate includes them** — a prose summary is not a
substitute, because *wired*, *all seven* and *the guard* read identically whether they are true
or not:

1. **The Framework-file table** — all seven rows, `file | wired (stock/edited) | what it now does | commit`, including the files left stock.
2. **Per-application counts** — for every application the SDD names: opened in `InitAllApplications` / closed in `CloseAllApplications` / killed in `KillAllProcesses`, as three numbers side by side; plus arms in `Process.xaml` vs transaction types in the SDD.
3. **The level reached, with the command verbatim**, and how many signature-only stubs exist, by name.
4. **The guard status** — `observed` with the command, its `Error` line and the negative-control result, or `not observed` and what is outstanding. *"The guard is in the XAML"* is not a status.

**Stage 6 does not wait for a workbook that does not exist.** Build sample rows from the SDD and
any worked examples in the PDD — the happy path for **each** transaction type, plus **each**
named business exception — mark every invented value `[SAMPLE — confirm]`, and list them in
`Progress.md` under Open Questions. The existing rules are unchanged and are what make this
safe: a sample row is never *Observed* data, so anything derived from it stays
`[UC-SPECIFIC — replace]`, and **no test case is marked passed without a run**. The `standards`
skill, `references/test-data.md` → *When there is no workbook at all*.

**Stage 7b is where Orchestrator first matters, and `/connect` is how a non-developer gets
there.** When 7b is reached and `Progress.md` records no connection, offer it by name — *"this
step needs this PC connected to Orchestrator TST; type `/connect` and I will walk you through
it"* — and say once why it was not needed earlier: **everything before 7b runs on this PC
alone.** `/connect` asks one approval question, then takes the sign-in, the machine's robot and
the folder a step at a time. **TST only, never PRD.** The walkthrough: the `standards` skill,
`references/connecting-to-orchestrator.md`.

Stages 3 and 4–5 are the ones most often skipped, and both fail silently: an unwired Framework
runs green on **zero** transactions, and an unresolved selector fails only when the robot runs.
A Framework wired to leaf workflows whose bodies are stubs does both at once.

## Ask the decisions one at a time, in plain language

Six decisions are genuinely the team's: config format, credential mechanism, queue or no queue,
project name, Dispatcher/Performer naming, and where work items really come from. Each one's
options, consequences, recommended default and owner:
the `standards` skill, `references/decisions.md`.

- **One question per message.** A list of six gets one answer and five shrugs.
- **A recommended default is not an answer.** Until a person confirms it, the decision stays an
  **Open Question** in the SDD and any placeholder it touches stays a placeholder. The templates
  ship `"name": "<PROJECT-NAME-TBD-ask-team>"`, which fails the publishability check *on purpose*
  — an unanswered question must not be able to ship as an answer.
- **Record every answer in the SDD's Decisions table**, with who confirmed it.

## Pause properly at a human checkpoint

Five things need a person: the Studio Error List, a TST run, the Orchestrator job/queue/logs, an
asset, and a live capture session. Steps, what "good" looks like, and **what to paste back**:
the `standards` skill, `references/studio-checkpoints.md`.

When you reach one, say the level you reached, the command that proved it, exactly what you need,
and **what you are doing meanwhile** — then carry on with the next item that does not depend on
it. Do not stop the run.

"Needs Studio" on its own is not acceptable. Give the command and its error. Most apparent
Studio blockers are a missing Studio *session*, which `uip rpa studio start` provides.

## Working rules

```
Working rules: never invent a selector, activity, argument, API, config value, credential or
business rule — if the source is silent it is an Open Question / TODO. Report the highest
check level reached, with the command used: L1 validate-project, L2 uip rpa validate+build,
L2b uip rpa pack, L3 Studio Error List clean, L4-local the packed package run by the UiRobot on
this machine in an Orchestrator folder (quote it as "L4-local (folder: <folder>)"), L4 a real job
on TST in the Orchestrator folder on a robot with the SDD acceptance table. A sources run or a
mocked run is L3 at most; L4-local is never reported as L4. "Needs Studio" only with the exact
command and its error. Commit locally after each item; keep Documentation/Progress.md updated.
Do not stop between items — log a blocker and continue with the next.

ASK ME FIRST before anything that authenticates to, or changes, Orchestrator — naming the exact
command and why, then wait. That includes `uip login`, ANY `uip or ...` command (even a read),
`uip rpa publish`, `uip or packages upload`, `uip or jobs start`, creating or changing a
process/asset/queue/trigger/folder, `UiRobot connect` or `disconnect`, `uip rpa restore` where
the feed is Orchestrator-hosted, and installing anything. Reading files and `--help` are always
fine, as are `uip --version`, `uip tools list`, `uip login status`, validate-project,
`uip rpa validate`/`build`/`pack`/`analyze`, and `uip rpa run` of a Tests/ workflow (local
sources, authenticates nothing). Do not run it and tell me afterwards.
```

When something breaks, start at the `standards` skill, `references/troubleshooting.md` — the
symptom is usually not the problem.

## Safety rails

Not decisions, and not negotiable:

- **TST only. Never PRD** without named, explicit approval.
- **No real customer data** in a run, a screenshot, a log or a commit.
- **Never type or paste a credential** — not into a prompt, a snapshot, a definition file or a
  chat. Credentials come from the Orchestrator asset. If one is missing, that is a checkpoint.
- **Destructive actions only on data you have been told is throwaway.**
- **Ask before anything that authenticates to, or changes, Orchestrator.** See below.

### Ask before touching the tenant

The line is not read-versus-write. It is *"does this authenticate to Orchestrator, or change
it?"* — a read still signs in, under whoever's identity the local token holds, and lands in the
tenant's audit log under their name.

**Always fine, never ask:** reading files; `--help` at any depth; `uip --version`,
`uip tools list`, `uip login status` (reads the **local** token, authenticates nothing);
`validate-project`, `lint-skills`, the three test suites, `preflight` without `-FolderPath`;
`uip rpa validate` / `build` / `pack` / `analyze`; `UiRobot version`, `UiRobot pack`;
`uip rpa run` / `debug` **of a `Tests/` workflow** — project sources, locally, authenticating
nothing (the stage 3 guard observation is one of these). Running a workflow that drives a **real
application** is the live-session checkpoint, not this list.

**Ask first, naming the exact command and why:** `uip login` · **any** `uip or …`, including a
pure read like `or folders list` · `uip rpa publish` / `uip or packages upload` ·
`uip or jobs start` · creating or updating a process, asset, queue, trigger or folder ·
`UiRobot connect` / `disconnect` (this rebinds **the machine's** robot service) ·
`uip rpa restore` where the feed is Orchestrator-hosted · `uip skills install` /
`npx skills add` · anything else that reaches the tenant.

**One defined exception, and it is narrow:** a **standing consent for package restores in this
project**, asked once in plain words and recorded in `Progress.md`. It covers nothing else on that
list, and a restore contacting no feed at all never needed asking. The `security` skill,
`references/orchestrator-assets.md`.

Name the command verbatim, say whether it only reads or also changes something, say what you
need it for, and **wait**. Do not run it and report afterwards: "I ran it and it was fine" is
not consent, and on a bank tenant it is not recoverable either. `preflight -FolderPath` runs
`uip or …` reads — **passing the switch is the asking**; its library-feed check runs
`uip rpa restore` and `-SkipFeedCheck` turns it off. Full list: `AGENTS.md` in this repo.

### The official `uipath-rpa` skill

Every `uip rpa` invocation asks for it, and this estate's skills now route CLI mechanics there
on purpose — the `web` skill deliberately carries no `uia` command table. `preflight` reports
whether it is installed for this agent, and warns when a copy's `targetCli` does not match the
installed host.

**If it is missing: ask once, then install it.** Installing software is on the ask-first list.

```bash
npx skills add https://github.com/uipath/skills --skill uipath-rpa --agent <id> -y
```

Confirm `<id>` with `npx skills add --help` — `claude-code`, `github-copilot`, `codex`,
`opencode`, or `'*'`; **`copilot` is not valid**. `uip skills install` is the alternative and
keeps itself updated. Record which route was used and the version it landed, in
`Documentation/Progress.md`.

Stop and ask before any action that touches data outside TST throwaway data, needs a credential
you were not given, or authenticates to the tenant.

## Working alongside the official UiPath skills

**The CLI tells you to load the official `uipath-rpa` skill, and it means it** — every `uip rpa`
invocation prints that its `SKILL.md` is the canonical reference and that direct CLI use bypasses
authoring rules. So **load `uipath-rpa` for CLI mechanics**: verb names, flags, activity
authoring, what a command actually does. It ships with the tool and is updated with it, which is
exactly what this repo cannot promise about command names. Teams install the rest of UiPath's set
too (`npx skills add UiPath/skills --list`); both sets load.

**Precedence:** this repo wins for project creation, the estate's conventions, Finnova/Avaloq UI
automation, REFramework structure, testing, naming and security — where a workflow goes, the
`_System` contract, credentials and assets, what must never be logged or committed. The official
skills own generic activity authoring, the CLI surface and Orchestrator operations. When the two
disagree, **follow the estate and note the conflict in `Progress.md`** so it is settled rather than
re-decided per project.

## CLI rules that are not negotiable

- **`uip` is a host plus separately-versioned tools.** `uip --version` tells you about the host,
  not about `rpa`. Run **`uip tools list`** and record the versions in
  `Documentation/Progress.md` at the start of the project. Command names have already moved
  under this repo once.
- **Never run `uip tools update` mid-project.** It changes verb names and flags underneath work
  in progress. Update between projects, deliberately, and record the new versions. Preflight
  prints `uip tools list` and warns when `rpa-tool` differs from the version recorded in
  `Progress.md`.
- **`rpa cleanup` only with `--dry-run`.** Its own description: *"Remove unused items from a
  UiPath project (**modifies the project sources in place**)"*. Without `--dry-run` it edits
  your sources. Run it bare only on a clean, committed tree, never as a side effect.
- ~~**`run` likely needs a Studio instance with the project open — UNVERIFIED.**~~ **Tested, and
  it does not.** 2026-11-06, rpa-tool 1.204.2, on a machine with **no Studio and no `UiRobot.exe`
  installed**: `uip rpa run` executed against a project nothing had open, because it **provisions
  its own** Helm backend — which is also why `rpa instances list` can report a "Studio" that is not
  on screen. It is a **sources** run as your own interactive account, so **L3 at most**, never
  L4-local. A failed `run` is therefore not explained by "needs Studio"; give the command and its
  error. Detail: the `project-scaffolding` skill, `references/cli-command-map.md`.

Full map, keyed by tool and version: the `project-scaffolding` skill,
`references/cli-command-map.md`.

## References

- `references/before-we-start.md` — item 0 (**is Studio on this PC — discovered, not asked**) and
  the things to ask a new project's owner once, in plain language, before the first command; where
  to record them; the one-screen plan to print; and how to say the evidence ladder so a
  non-specialist can act on it
- `references/reporting.md` — the three plain lines every stage report opens with, the four traps
  they exist to stop, and a worked before/after from the demo run
- `references/reading-preflight.md` — the four preflight states, why `SKIP` is not `OK`, and the
  three lines that look like a missing product and are not

## Related skills

- `standards` — layout, naming, wiring, error handling, decisions, checkpoints, troubleshooting
- `project-scaffolding` — preflight, templates, skeleton generation, `validate-project`, the ladder
- `pdd-sdd-scaffolding` — PDD/SDD → first-draft workflows, `TODO_SELECTOR` discipline
- `web` — browser capture with `uip rpa uia`
- `security` — credentials, assets, config, the never-do list
- `finnova-library`, `avaloq-library` — the banking activity APIs
