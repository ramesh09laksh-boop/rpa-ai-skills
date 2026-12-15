---
name: standards
description: Use when creating, extending or navigating a UiPath REFramework automation project in this estate — deciding which folder a new workflow belongs in, naming a project, workflow or its in_/out_/io_ arguments, editing project.json / project.uiproj / entry-points.json, choosing targetFramework, wiring Framework/InitAllSettings, InitAllApplications, Process and SetTransactionStatus, or working inside an application folder such as Finnova_System, Avaloq_System, Mail_System, File_System, SIX_ID_System, CardOne_System, Web_Nav_System, Camunda_System, UBS KeyTrader or AI. Trigger when translating an SDD into workflows, scaffolding a new process from a REFramework template, splitting work into a Dispatcher and a Performer, naming an Orchestrator queue, or asking "where does this step go?".
---

# UiPath project standards

Every project in this estate is UiPath **REFramework** with the same skeleton. An SDD step
maps onto exactly one folder; getting that mapping right is most of what makes these
projects maintainable.

**Maintainer provenance — not in your project.** The paths below are where this skill's content
was derived from. They are siblings of the `rpa-ai-skills` repo on a maintainer's machine; they
are **not** delivered by `npx skills add` and nothing in your project will resolve them. They are
listed so a claim here can be traced back, and for regenerating content on a library bump —
nothing more. Skip this block unless you are editing the skill itself.

| Project (maintainer provenance) | Systems it talks to |
|---|---|
| `../Finnova/UC39_BPO_manuelle_Börsenaufträge` | Finnova, Mail, File, AI |
| `../Finnova/PJFVA-966_UC81_BPO_VD03_TK _Valoren` | Finnova, SIX iD, UBS KeyTrader, Camunda, Mail, File |
| `../Avaloq/TKB-UC11.Kreditverletzung` | Avaloq, CardOne, Web Nav, Mail, File |

Also maintainer provenance: `../REFramework-Dispatcher-Base/`,
`../REFramework-Performer-Avaloq/` and `../REFramework-Performer-Finnova/`, clean Studio 23.10
Windows REFramework skeletons. They are where this skill's picture of stock REFramework plumbing
and project metadata comes from; the three processes above are where its picture of how this
estate structures work comes from.

**All three processes are `targetFramework: Legacy`** (`modernBehavior: false`, Studio
20.10–21.10). They are evidence of what the estate does, not conformance targets — the folder
layout and the `_System`/`Logic` split carry over, `project.json` values and activity choices do
not.

## The skeleton

```
<Project>/
  Main.xaml                  REFramework state machine. Takes in_ENV (+ in_TOWER / in_System).
  Process.xaml               One transaction. (Or Framework/Process.xaml — both occur.)
  project.json               Dependencies, entry points, excludedLoggedData. targetFramework: Windows.
  project.uiproj             Project name / type / main file. Same name as project.json.
  entry-points.json          Declared process arguments, as JSON Schema.
  Framework/                 REFramework plumbing — Init, GetTransactionData, SetTransactionStatus…
  <Application>_System/      One folder per external system. UI interaction ONLY.
  Logic/                     Business rules and decisions. No UI interaction.
  Data/                      Config_TST.xlsx, Config_PRD.xlsx, Input/, Output/, Temp/
  Tests/                     Test workflows, Tests.xlsx, RunAllTests.xaml
  Documentation/
  Exceptions_Screenshots/
```

New projects are **Windows** (`"targetFramework": "Windows"`, `"modernBehavior": true`), not
Legacy. The older sample processes above are Legacy and stay that way — a migration is
deliberate work, not something to fold into an unrelated change.

## Starting a new project

Start from a **REFramework template**, not from a sample project. Three of them, split by role:
`REFramework-Dispatcher-Base` (reads the source, filters, enqueues — no banking-library
dependency), `REFramework-Performer-Finnova`, `REFramework-Performer-Avaloq`.

**The templates do not ship with the skills, and this skill cannot hand you one — they are not
in your project until something fetches them.** That is what the `project-scaffolding` skill is
for: it picks the right template(s), fetches just those folders (the `project-scaffolding` skill,
`scripts/fetch-template.sh` and its `.ps1` twin), and carries the instantiation checklist — the
`project-scaffolding` skill, `references/instantiating-templates.md`: project name, fresh GUIDs,
`in_ENV` wired to `Config_<ENV>.xlsx`, every `[UC-SPECIFIC — replace]`, and the shared queue
name.

Two things must be settled **before** the first publish, because both are painful afterwards:
the project name (`project.json → name` must contain **no whitespace anywhere** — it becomes
the package name and the Orchestrator process name) and the queue name.

### Ask before naming a Dispatcher/Performer pair

**Stop and ask the team the first time a UC needs both halves.** There is no working
Dispatcher + Performer pair in this estate yet, so there is no naming pattern to observe — a
`_Dispatcher` / `_Performer` suffix rule would be an assumption. Do not invent one, and do not
let a scaffold quietly establish one.

Ask all three parts together:

1. How should the two **project names** relate?
2. How are they **packaged and published** — two packages, or one with two entry points?
3. What **queue name** do they share?

Then record the answer in `references/naming-conventions.md` (*Dispatcher/Performer pairs*)
and apply it from then on. Answer (3) matters regardless of (1) and (2):
`OrchestratorQueueName` must be byte-identical in both projects' `Settings` sheets, and a
mismatch throws nothing — both jobs finish green with no transaction processed.

## The rule that matters most

**`<Application>_System/` touches the UI. `Logic/` decides. Never mix them.**

A `*_System` workflow takes the coordinates it needs (window title, config, business
inputs) and returns plain values — `out_Status`, `out_ISIN`, `out_ValidKonto`. It does not
decide what those values mean. A `Logic/` workflow takes values and returns a decision. It
never opens a window.

This is what makes a process retargetable across towers and testable without the
application open.

## One folder per application

Create a new `<Application>_System/` folder for each external system the process touches —
even if that system is reached by standard UiPath activities rather than a custom library
(`Mail_System`, `File_System`, `Camunda_System` all wrap stock activities).

Per-application detail, including the exact workflows each reference project provides and
their arguments:

| Folder | Application | Reference |
|---|---|---|
| `Finnova_System/` | Finnova Java thin client | `references/systems/finnova-system.md` |
| `Avaloq_System/` | Avaloq Smart Client | `references/systems/avaloq-system.md` |
| `SIX_ID_System/` | SIX iD portal (Chrome) | `references/systems/six-id-system.md` |
| `CardOne_System/` | CardOne (Chrome) | `references/systems/cardone-system.md` |
| `Web_Nav_System/` | Avaloq embedded report browser — **not** a general browser folder | `references/systems/web-nav-system.md` |
| `UBS KeyTrader/` | UBS KeyTrader Java client | `references/systems/ubs-keytrader.md` |
| `Camunda_System/` | Camunda DMN decision REST API | `references/systems/camunda-system.md` |
| `AI/` | LLM chat completion endpoint | `references/systems/ai-system.md` |
| `Mail_System/` | Exchange / SMTP | `references/systems/mail-system.md` |
| `File_System/` | Files, Excel, PDF, trace logs | `references/systems/file-system.md` |

For the activity APIs of the two custom libraries, use the `finnova-library` skill and
the `avaloq-library` skill.

**`Web_Nav_System/` is not "the browser folder".** In this estate it means one specific surface:
the browser embedded *inside* the Avaloq Smart Client (`app='smartclient.exe'`, `WindowScope`,
no browser process to attach to). A different web application — a portal, an internal tool, a
single-page app — gets **its own** `<Application>_System/` named after that application, even
though the `web` skill drives all of them. Two applications sharing one folder makes every
workflow in it ambiguous about what it talks to. If a project does use `Web_Nav_System/` for a
generic browser surface, the naming rules are unchanged: the prefix still comes from the folder,
so the files are `Web_Nav-<Subject>_<Verb>.xaml`.

### Name each leaf workflow for its folder

`<Application>_System/<Application>-<Subject>_<Verb>.xaml`, verb last, and the **application
prefix is derived from the folder**: `Finnova_System/Finnova-Valoren_Search.xaml`,
`Web_Nav_System/Web_Nav-Table_Extract.xaml`. Nothing in the toolchain needs the name to be right
— a mis-named leaf compiles, validates, analyzes, packs and runs — so **name the file when you
create it**. After it is wired, renaming it also means editing every `Invoke Workflow File` that
points at it, which is why a wrong name is never fixed later. Full rules, separators, verbs and
the names to avoid: `references/naming-conventions.md`. The checker reports an unprefixed leaf as
`leaf-name-prefix` — the `project-scaffolding` skill, `scripts/validate-project.ps1`.

## References

- `references/sdd-outline.md` — the sections an SDD has to carry, and which two decisions are
  asked at stage 1 rather than later. The stage 1 *gate* is the transaction types and the Open
  Questions; this is the rest of the document, including the **test strategy** that stages 6, 7b
  and 8 all read back out of it
- `references/project-layout.md` — every folder and Framework file, what belongs in it
- `references/wiring-the-framework.md` — how to **connect** the SDD's transactions to
  `GetTransactionData` / `InitAllApplications` / `Process` / `SetTransactionStatus`, in order.
  A project with good leaf workflows and a stock Framework runs green and processes nothing —
  read this before authoring the first leaf workflow
- `references/leaf-ledger.md` — the `Documentation/Leaf_Ledger.md` template: one row per leaf
  workflow, seven columns (*body real*, *contract met*, *captured as `<role>`*, *matched only
  the target*, *parametrized by business key*, *run once*, *CONFIRMED*). The capture-and-develop
  stage is gated on the whole ledger reading `yes`, with each workflow run once against the live
  application and the command recorded — not on the count of files that exist
- `references/where-does-it-go.md` — decision rules for placing a new workflow
- `references/naming-conventions.md` — workflow and argument naming
- `references/error-handling.md` — exception types and the retry idiom used across all projects
- `references/silent-failure-traps.md` — things that run, report success and do the wrong
  thing: the classic Excel write activities on .NET 6, `TryParse` out-parameters in an
  expression, relative config paths resolving into the extracted package, negative filters
  over business workbooks. Read it before writing anything that writes Excel or parses a date
- `references/systems/*.md` — one file per application folder (table above)
- `references/config-format.md` — `Config_<ENV>.xlsx` (stock) vs `Config_<ENV>.json`
  (requires rebuilding `InitAllSettings.xaml`) — ask which, during PDD → SDD
- `references/troubleshooting.md` — **symptom → cause → fix**, consolidated. Start here when
  something is broken; the symptom is usually not the problem
- `references/decisions.md` — the decisions the skills say to "ask the team" about, in plain
  language: options, consequences, a recommended default marked *recommended, not decided*,
  and who confirms. Ask one at a time
- `references/studio-checkpoints.md` — the steps only a person can do (Studio Error List, a TST
  run, the Orchestrator job/queue/logs, an asset, a live capture), each with what "good" looks
  like and **what to paste back**
- `references/test-data.md` — ingesting a business test-data workbook: mapping its Config sheet
  onto Settings/Constants/Assets, why the provenance column matters more than the value, work
  items that depend on each other, turning NegativeData into Business-exception tests, and
  **what to do when there is no workbook** — sample rows, every invented value marked
  `[SAMPLE — confirm]`, and still nothing marked passed without a run
- `references/connecting-to-orchestrator.md` — connecting **this PC** to Orchestrator TST, a step
  at a time, for someone who has not done it: why nothing before stage 7b needs it, the single
  approval question, `uip login` (which the person runs in **their own** terminal), connecting
  the machine's robot through UiPath Assistant, and choosing the folder. Behind `/connect`
- `references/mocking.md` — building against an application you cannot reach: mark it `[MOCK]`
  in both the DisplayName and the annotation, what may and may not be mocked, and why a mocked
  run reaches **L3 at most** and never L4
- `references/end-to-end-run.md` — **L4**: the robot prerequisites (most not scriptable from a
  developer machine, and marked as such), pack → publish → confirm the folder → start the job →
  read state, logs and queue results, and the **SDD acceptance table** that makes it a pass
- `references/deployment.md` — pack, publish, and the five things that must exist in the
  Orchestrator folder. TST first; PRD only with named approval. Does not duplicate Orchestrator
  mechanics — the official UiPath platform skill owns those
- `references/code-quality.md` — the Workflow Analyzer gate: `uip rpa analyze` /
  `analyzer-rules list`, the four ways a governance rule file is silently not applied, and how
  to read the result. Required at Code Review and UAT

Cross-cutting: the `security` skill (credentials and config), the `web` skill (browser work).
