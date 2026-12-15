# AGENTS.md

Guidance for coding agents working on UiPath automations in this repository.

This is `rpa-ai-skills`, the central skills repo — not a UC project. The library and sample
process rows below are **source material for maintaining the skills**, not a template for a
new project to copy. A UC project starts from `templates/`, pulls `.claude/skills/` via
`npx skills add`, and implements fresh against the libraries' own activities. See `README.md`.

## Prerequisite: the libraries must be on the feed

**Finnova/Avaloq `.nupkg`s must already be published to `<your feed>` before opening or
restoring any project that references them.** Studio/CLI package restore fails with an
unresolved-dependency error otherwise — publish first, then scaffold or open the project.
Full note, including which packages and why the templates set
`"mustRestoreAllDependencies": true`:
[`README.md`](README.md#prerequisite-publish-the-libraries-to-your-feed).

The library *sources* being in this repo does not put the *packages* on the feed. If a restore
fails on `Swisscom.FinnovaLibrary`, `Swisscom.PHI` or `Swisscom.UiPath.UIAutomation.Avaloq`,
that is the cause — do not work around it by relaxing the dependency pin or the restore flag.

## What this repo holds

| Path | Contents |
|---|---|
| `.claude/skills/` | Agent skills generated from the material below — **the distributable unit**; pulled into UC projects via `npx skills add`. |
| `commands/` | **Source of truth for the slash commands** — `/start` and one per delivery stage. Thin front doors onto `uc-delivery`; they hold no gate or estate knowledge of their own. Edit these, never the generated copies. |
| `.claude/commands/`, `.github/prompts/`, `.opencode/commands/` | **Generated** from `commands/` by `templates/tools/build-commands.ps1` — one folder per agent the estate supports. A hand-edit here is lost on the next run, and CI fails the PR. |
| `templates/` | Three REFramework starting points, split by role: `REFramework-Dispatcher-Base`, `REFramework-Performer-Finnova`, `REFramework-Performer-Avaloq`. Copied and adapted per project. See `templates/README.md`. |
| `templates/tools/` | `build-template-workbooks.ps1` — source of truth for the templates' `Config_*.xlsx` and `Tests.xlsx`. Edit the script, not the workbooks. |

## What sits alongside it

The libraries, the sample processes and the reference projects live **one level above this
repo**, as siblings of `rpa-ai-skills/`. Every path below is written relative to this repo's
root and resolves outside it; `.claude/skills/` is what ships, the rest is the evidence it was
derived from.

| Path | Contents |
|---|---|
| `../Finnova/Swisscom FinnovaLibrary/` | UiPath library project — Finnova activities. Ground truth for `finnova-library`; re-verify the skill against it when the library is upgraded. |
| `../Finnova/UC39_BPO_manuelle_Börsenaufträge/` | Sample process — manual stock-exchange orders. Evidence the skills cite, not a starting template. |
| `../Finnova/PJFVA-966_UC81_BPO_VD03_TK _Valoren/` | Sample process — securities master data. Evidence the skills cite, not a starting template. |
| `../Avaloq/Swisscom.UiPath.UIAutomation.Avaloq/` | UiPath library project — Avaloq activities. Ground truth for `avaloq-library`. |
| `../Avaloq/TKB-UC11.Kreditverletzung/` | Sample process — credit-limit violations. Evidence the skills cite, not a starting template. |
| `../REFramework-Dispatcher-Base/` | Reference project — real Studio 23.10 Windows REFramework skeleton. Ground truth for `templates/REFramework-Dispatcher-Base/project.json`. |
| `../REFramework-Performer-Avaloq/` | Reference project — same, with the Avaloq library wired in. |
| `../REFramework-Performer-Finnova/` | Reference project — same, with the Finnova library wired in. |

The three `../REFramework-*/` projects are where the templates' `project.json`,
`project.uiproj` and `entry-points.json` come from. They are **not** the templates: they carry
`Main.xaml`, `Framework/*.xaml` and a stock single `Data/Config.xlsx`, none of which the
templates ship — see `templates/README.md`. When Studio is upgraded, re-open these three,
let Studio rewrite their `project.json`, and carry the diff into `templates/`.

### Who can actually resolve these paths

**Only someone maintaining this repo in the original local layout.** Every `../Finnova/`,
`../Avaloq/` and `../REFramework-*/` reference in this repo — 18 files carry them, including
several `references/*.md` inside the skills — assumes `rpa-ai-skills/` is checked out as a
sibling of those directories:

```
00 - AI Skills/
  Finnova/                        <- library + two sample UC processes
  Avaloq/                         <- library + one sample UC process
  REFramework-Dispatcher-Base/    <- three reference projects
  REFramework-Performer-Avaloq/
  REFramework-Performer-Finnova/
  rpa-ai-skills/                  <- this repo; all ../ paths are relative to here
```

They are **not resolvable** from:

- a **standalone clone** of this repo — `git clone` gives you `rpa-ai-skills/` alone, and `../`
  is then whatever directory you happened to clone into;
- a skill **installed via `npx skills add`** into an unrelated UC project — the skill files land
  in that project's `.claude/skills/`, so `../` points somewhere entirely unrelated.

This is deliberate and the paths stay as they are. The libraries and sample processes are
client and employer material and are intentionally not published here, so the citations name
where the evidence lives for a maintainer who has it, rather than pretending it travels with
the skills.

**What this means in practice.** Treat a `../` path as a provenance citation, not a fetch
instruction. If you are reading a skill inside a UC project and it cites
`../Finnova/Swisscom FinnovaLibrary/`, you cannot open that file and should not go looking for
it — the surrounding prose states what was found there, and that statement is the usable part.
Do not "fix" a `../` path to point at something local that happens to match; do not treat its
absence as a broken link. Only re-verify a skill against ground truth from a checkout that has
the siblings present.

## Skills

Load the skill that matches the work. App-specific detail lives in the skills, not here.

| Skill | Use for |
|---|---|
| [`.claude/skills/uc-delivery/`](.claude/skills/uc-delivery/SKILL.md) | **The front door.** Driving a UC build end to end: preflight, the ten stages with a gate on each, the open decisions, the human checkpoints, and which skill owns what. Holds no estate knowledge of its own |
| [`.claude/skills/standards/`](.claude/skills/standards/SKILL.md) | Project layout, where a new workflow belongs, naming, error handling, **and a reference per application folder** (Finnova, Avaloq, SIX iD, CardOne, Web Nav, UBS KeyTrader, Camunda, AI, Mail, File) |
| [`.claude/skills/project-scaffolding/`](.claude/skills/project-scaffolding/SKILL.md) | Starting a new UC project — picking the right template(s) and fetching just those subfolders out of `templates/`. Carries the fetch scripts, since `templates/` itself does not travel with `npx skills add` |
| [`.claude/skills/finnova-library/`](.claude/skills/finnova-library/SKILL.md) | Calling `Swisscom.FinnovaLibrary` activities |
| [`.claude/skills/avaloq-library/`](.claude/skills/avaloq-library/SKILL.md) | Calling `Swisscom.UiPath.UIAutomation.Avaloq` activities |
| [`.claude/skills/web/`](.claude/skills/web/SKILL.md) | Any browser-based step; capturing targets live with the `uip rpa uia` CLI |
| [`.claude/skills/security/`](.claude/skills/security/SKILL.md) | Credentials, Orchestrator assets, config, never-do list |
| [`.claude/skills/pdd-sdd-scaffolding/`](.claude/skills/pdd-sdd-scaffolding/SKILL.md) | Turning a PDD/SDD — including screenshots annotated only with an arrow — into a first-draft scaffold; and scaffolding when the target application is unavailable |

Start with `.claude/skills/uc-delivery/` when the task is "build this from the PDD" or
"continue UC<NN>"; start with `.claude/skills/standards/` when translating a specific SDD step
into workflows — it routes to the right application reference and to the library skills.

### Official UiPath skills

Teams install UiPath's own skills next to these (`npx skills add UiPath/skills --list`), and the
`uip rpa` CLI prints a reminder to load `uipath-rpa` on every invocation. Both sets load.
**Precedence: this repo wins for project creation, the estate's conventions, Finnova/Avaloq UI
automation, REFramework structure and testing; the official skills own generic activity
authoring, the CLI surface and Orchestrator operations.** When they disagree, follow the estate
and record the conflict rather than re-deciding it per project. See `README.md`.

## Ground rules

- **Every project here is UiPath REFramework.** Keep `Framework/` close to stock; put
  process logic in `<Application>_System/` and `Logic/`.
- **`<Application>_System/` touches the UI. `Logic/` decides.** Never mix them.
- **Use the library, not raw selectors,** for Finnova and Avaloq. UC39 contains zero raw
  Finnova selectors outside `Tests/` — that is the standard.
- **`BusinessRuleException`** for "the application refused"; **`ApplicationException`** for
  technical failures. Carry the application's own message text.
- **No secrets in `.xaml`, config sheets, logs or commits.** See `.claude/skills/security/`.
- **Config is `Data/Config_<ENV>.xlsx`**, selected by the `in_ENV` process argument. Add new
  keys to both `TST` and `PRD`.
- **The project-naming format is proposed, not settled.** `<CustomerCode>-UC<NN>.<Description>`
  (`TKB-UC11.Kreditverletzung`) is this repo's proposal, read off the newest project — three
  formats are live and nothing minutes a decision between them. Ask the team once, record the
  answer, then stop asking. The templates ship `"name": "<PROJECT-NAME-TBD-ask-team>"` rather
  than a plausible-looking default, so an unanswered question cannot ship as an answer.
  Existing folders keep their historical names — renaming breaks Orchestrator process links.
  See `.claude/skills/standards/references/naming-conventions.md`.
- **New projects target Windows, not Legacy.** `"targetFramework": "Windows"` with
  `"modernBehavior": true` — that is what `templates/` and the `../REFramework-*/` reference
  projects ship. An existing project stays on whatever it was published with; migrating one is
  a deliberate piece of work, not a drive-by edit.
- **No whitespace in `project.json → name`.** It propagates verbatim into the published
  package name and the Orchestrator process name. The same name lives in `project.uiproj`,
  and `entryPoints[0].uniqueId` is mirrored in `entry-points.json` — rename all three together.
- **A Dispatcher and its Performer share one Orchestrator queue.** `OrchestratorQueueName`
  must be byte-identical in both `Settings` sheets. A mismatch throws nothing — both jobs
  finish green and no transaction is processed. See
  `templates/README.md#the-queue-name-is-a-contract-between-the-pair`.
- **How a Dispatcher/Performer pair is named is undecided.** No two-project pair exists in the
  estate yet, so there is no observed pattern. Ask the team on first occurrence; do not infer
  a `_Dispatcher`/`_Performer` suffix rule.

## Ask before anything that authenticates to, or changes, Orchestrator

**Reading is free. Touching the tenant is not.** The line is not "read vs write" — it is
*"does this authenticate to Orchestrator, or change it?"*. A read that signs in still signs in,
with whoever's identity the local token holds, and it shows up in the tenant's audit log under
their name.

**Always fine — no permission needed, do not ask:**

- reading any file, in this repo or a project
- `--help` on anything, at any depth (`uip rpa uia <verb> --help`, `UiRobot help execute`)
- `uip --version`, `uip tools list`, `uip login status` — the last one reads the **local** token
  state and authenticates nothing
- `validate-project`, `lint-skills`, `tests/run-fixtures.ps1`, `tests/run-capture-pin.ps1`,
  `preflight` **without** `-FolderPath`
- `set-capture-pin` **without** `-Restore` — it edits two lines of the project's own
  `project.json` and reaches nothing outside the project. With `-Restore` it is on the list below
- `report-execution-log` — reads the local execution log and nothing else
- `uip rpa validate` / `build` / `pack` / `analyze` — local, Studio-IPC or compiler, no tenant
- `uip rpa run` / `debug` of a **`Tests/`** workflow — runs project **sources** locally,
  authenticates nothing, and is **L3 evidence at most**. The stage 3 0-transaction guard
  observation is one of these. Running a workflow that drives a **real application** is the
  live-session checkpoint and not covered by this line
- `UiRobot version`, `UiRobot pack`

**Ask first, naming the exact command and why:**

| Command | Why it needs asking |
|---|---|
| `uip login` | authenticates, and rewrites the stored token |
| **any** `uip or …` | authenticates to Orchestrator — including a pure read like `or folders list` |
| `uip rpa publish`, `uip or packages upload` | puts a package into the tenant's feed |
| `uip or jobs start` | runs something on a robot |
| creating or updating a process, asset, queue, trigger or folder | changes the tenant |
| `UiRobot connect` / `UiRobot disconnect` | rebinds **the machine's** robot service to an Orchestrator |
| `uip rpa restore` on a project whose feed is Orchestrator-hosted | an authenticated read. Changes nothing, but it signs in. **The one defined exception** — see below |
| `uip skills install`, `npx skills add` | installs software. Ask once, then do it |
| anything else that reaches the tenant | if you are unsure, it is on this list |

**How to ask.** Name the command verbatim, say whether it only reads or also changes something,
say what you need it for, and **wait**. Do not run it and report afterwards — "I ran it and it
was fine" is not consent, and on a bank tenant it is not recoverable either.

**Three reconciliations, so the rule is not quietly broken by this repo's own tooling:**

- **`preflight -FolderPath` runs `uip or folders/processes/assets/queues list`.** Those are
  `uip or` commands. Passing `-FolderPath` **is** the asking — the switch is opt-in and exists
  for exactly that. Without it they are skipped, which is the default.
- **`preflight`'s library-feed check runs `uip rpa restore`.** On Automation Suite the package
  feed is Orchestrator-hosted, so that is an authenticated read. It is gated on `-ProjectPath`,
  changes nothing, and `-SkipFeedCheck` turns it off.
- **`set-capture-pin -AutoRestore` may run `uip rpa restore` without asking, in three cases.**
  This is the **one defined exception** on the list, and it is narrow. Two of the three never
  authenticate at all — every dependency already in the local NuGet cache (the restore resolves
  from disk and contacts no feed), or no Orchestrator feed among the configured sources — so
  there was nothing to ask about. The third is a **standing consent for package restores in this
  project**, asked once in plain words and recorded in `Documentation/Progress.md`; it covers
  nothing else on the list, and the scope is restated each time it is used. Not signed in → it
  **stops** rather than attempting a restore that would fail as "the package is not on the feed".
  Written out, with the exact question: `.claude/skills/security/references/orchestrator-assets.md`
  → *The one standing consent*. It exists because a pin written without a restore is **not in
  effect** — capture stays broken while looking fixed, and the old question was one a
  non-developer could not answer.

## Working agreement for long runs

A multi-stage build is a long run, and long runs fail in their own ways. Every rule below comes
from a real run that lost time to it, not from a style guide.

**Keep the work recoverable.**

1. **`git init` and a `.gitignore` before the first change, then commit per item.** On the Lanes
   run the project was not a git repository at all (`git status` → *"fatal: not a git
   repository"*), so there was no baseline to diff against and no way to check what a stage had
   actually changed. A commit per item is what makes "what did this stage do?" answerable.
2. **Update `Documentation/Progress.md` after every item** — done / blocked / next, with the
   command that proved "done". A restart then resumes instead of re-deriving. This is also the
   only place a captured Object Repository reference id survives; those cannot be regenerated by
   guessing.

**Report honestly.**

3. **Never write PASS without the level and the command.** See the evidence ladder below. A bare
   "validated" is the failure mode, not the report.
4. **"Needs Studio" only with the exact command and its error.** Claimed without them it is a
   guess about the tool, and the tool is usually not the problem. If a command needs a Studio
   instance, `uip rpa studio start` is a prerequisite, not a blocker.
5. **Say "not attempted" with a reason, or not at all.** Multi-item prompts were partly ignored
   with no explanation, which is indistinguishable from an item being forgotten. A named blocker
   is useful; silence is not.
6. **Do not assert a baseline you did not re-measure.** Re-run the same command and quote it.
7. **Count findings binary-safely, and name the method.** Several projects in this estate have
   non-ASCII names and content (`UC39_BPO_manuelle_Börsenaufträge`, `Auftrag Öffnen.xaml`).
   Plain `grep` treats such a stream as binary, prints `Binary file (standard input) matches`
   and **suppresses the matching lines**, so a count comes back as zero. That produced a false
   "UC39 reports zero findings" claim that survived two commits.

   Use `--output json` with `--output-filter` where the tool offers it, or `grep -a`, or the
   exit code. And state which you used — a count without a method is not a measurement.

**Keep going.**

7. **Do not stop between items.** Log the blocker, carry on with the next item, and report
   everything at the end. The two exceptions: an action that touches data outside TST throwaway
   data, and anything needing a credential you were not given — stop and ask for those.
8. **One item per message for weaker or small-context models.** The failure mode is silent
   partial completion of a multi-item prompt, which is worse than a short queue.

## "Validated" is not a claim — name the level

`validate-project` is a **static** conformance checker. It compiles nothing and runs nothing, so
its PASS is the weakest of four claims, not the strongest. On the Lanes run, `validate-project`
PASS and `uip rpa build` Success coexisted with a Studio compile error and a project in which
no workflow would run at all.

| Level | What it establishes | Command |
|---|---|---|
| **L1** | Estate conformance (static) | `validate-project.sh` / `.ps1` |
| **L2** | Compiles and passes the analyzer | `uip rpa validate --min-severity error`, then `uip rpa build` |
| **L2b** | **Packs** — survives the UiRobot packaging step | `uip rpa pack <project> --output-path <dir>` |
| **L3** | Studio opens it with an **empty Error List** | Studio |
| **L4-local** | The **packed package** runs on the **local UiRobot**, pointed at an Orchestrator folder so the credential asset resolves | `UiRobot execute --file <.nupkg> --folder "<folder>"` |
| **L4** | A **real job on TST** in the Orchestrator folder, on a **robot**, as the robot's own account, with the SDD's expected results checked | `uip or jobs start`, then `jobs get` / `jobs logs` — **ask first** |

- Every report names the **highest level reached and the command that proved it**.
- A wiring or "project ready" stage is **not done below L3**.
- **L2b is its own rung** — a used `xmlns` whose assembly is unreferenced, and `ST-SEC-008`,
  both pass `validate` and `build` and fail at `pack`, which names no file. **And `pack` is not a
  superset either:** on 2026-11-04 `build` *and* `pack` both reported Success with 14
  unreferenced assemblies, injected by the Object Repository linker. Only L1 reported them. No
  rung is a superset of the others — run them all.
- **L1 is not a once-before-authoring gate.** It is static, cheap and re-runnable. Re-run it after
  anything that rewrites a `.xaml` you did not type — **after linking a captured screen**, and
  after a template fetch.
- **L4-local is the default end-to-end run**, quoted with the folder in it:
  `L4-local (folder: Modern/RAP-Demo)`. It needs no `uip login` and changes nothing in the
  tenant, so it comes first. It runs the same artefact the robot would — catching a packaging
  defect, a missing assembly reference or an asset that does not resolve — but as **your**
  interactive account, so it proves nothing about the unattended service-account session, the
  trigger, or permissions beyond that one folder.
- **The exit code is not the outcome.** `UiRobot execute` returns `0` and prints `{}` on a run
  whose transaction failed — observed twice on 2026-11-04, identical to five passing runs. Read
  `%LOCALAPPDATA%\UiPath\Logs\<yyyy-MM-dd>_Execution.log`; never `$LASTEXITCODE`, never stdout. A
  CI step keyed on the exit status is a silent false pass.
- **"Tested" means L4**: a real job in the Orchestrator folder, on a robot, with job state, logs
  and the SDD acceptance table. **L4-local is not L4.** A local `uip rpa run` or Studio Debug is
  neither — those run the *sources* in the developer's session and are **L3 evidence**. A
  **mocked** run reaches L3 at most.
- **A `Successful` job that processed 0 transactions is a failure**, at either level.
- **Never write PASS without the level.** A bare PASS is what this ladder exists to stop.

Detail, and the Studio-IPC trap in `uip rpa validate` / `run`: the `project-scaffolding` skill,
`references/evidence-ladder.md`. **`uip` is a host plus separately-versioned tools, so a
command name is only meaningful with a tool and a version.** On **rpa-tool 1.204.2** the earlier
`run-file`, `get-analyzer-rules`, `search-templates`, `create-project` and `find-activities`
are absent. Never write that a command "does not exist" without naming the tool and version you
checked. **`rpa-legacy` is for Legacy-framework projects; new projects don't use it** —
`references/cli-command-map.md`.

## Deployment & review rules

Only what the estate actually evidences. Do not add a rule here that no project follows.

- **A generated scaffold is not a deliverable.** Anything produced by
  `.claude/skills/pdd-sdd-scaffolding/` ships with a `<WorkflowName>.selectors-todo.md`, and
  every `APPROX_SELECTOR` / `TODO_SELECTOR` in it is resolved against the live application
  before UAT. An unresolved marker blocks review.
- **Tests live in `Tests/` and stay there.** `RunAllTests.xaml` + `Tests.xlsx` drive the
  suite; `_`-prefixed workflows are developer scratchpads. **Nothing in `Tests/` may be
  invoked from `Process.xaml`** — UC39 does this in three places and it is a defect, not a
  pattern to copy.
- **Raw selectors are a review finding** outside `Tests/` and the Avaloq `Web_Nav_System/`.
- **Config keys land in both `Config_TST.xlsx` and `Config_PRD.xlsx` in the same change**, or
  the PRD run fails on a key that only TST has.
- **An unreplaced `[UC-SPECIFIC — replace]` blocks review**, the same way an unresolved
  `TODO_SELECTOR` does. The templates ship these markers in `Config_*.xlsx` and `Tests.xlsx`
  deliberately, so a half-instantiated project cannot pass for a finished one.
- **An unreplaced `<PROJECT-NAME-TBD-ask-team>` blocks review too**, and cannot be published —
  the angle brackets fail `^[A-Za-z0-9._-]+$`. Do not relax that check or soften the
  placeholder; replace it with the name the team agreed, in `project.json → name`,
  `project.uiproj → Name` and the folder name together.
- **The templates' workbooks are generated.** Change
  `templates/tools/build-template-workbooks.ps1` and re-run it; a hand-edit to a shipped
  `.xlsx` is lost on the next run. (This applies to `templates/` only — a UC project's own
  `Config_*.xlsx` is hand-maintained as usual.)
- **The slash commands are generated too.** Change the source under `commands/` and re-run
  `templates/tools/build-commands.ps1`; a hand-edit to `.claude/commands/`,
  `.github/prompts/` or `.opencode/commands/` is lost on the next run and fails CI. **A command
  that starts restating what a skill says is the defect** — delete the restatement and link to
  the skill. `uc-delivery` owns the stages and gates and wins over any command.
- **Library upgrades are re-verified, not assumed.** Bumping a pin means re-checking the
  affected `references/activities.md` against the library project — the skills document exact
  argument names and several load-bearing misspellings. Two pin sets are in play and they do
  **not** agree:

  | | Finnova | Avaloq | PHI |
  |---|---|---|---|
  | Samples under `../Finnova/`, `../Avaloq/` | `[4.0.3]` / `[4.0.7]` | `[2.6.5]` | `[1.0.7]` |
  | `templates/`, from `../REFramework-*/` | `[2026.1.0]` | `[2025.9.1]` | `[24.10.0]` |

  **That check has now been done at the argument level**, against the library *sources* —
  Finnova `projectVersion 2026.1.0`, Avaloq `2025.9.1`, which are the versions the template
  pins correspond to. Method: extract `x:Members` from all 82 Finnova and 73 Avaloq workflow
  `.xaml` files and compare name-by-name against the skills. Re-run it on the next library bump;
  it is a diff, not a read-through.

  What it found, now fixed in the skills:

  - `ConfitmMessage` was listed as a **Finnova** load-bearing misspelling. It does not exist
    anywhere in the Finnova library — it is Avaloq's, on `Execute Drop Down Menu`.
  - `Idx` vs `idx` **casing splits by family** and was documented as `Idx` throughout:
    lowercase in all 12 `Table/*` + `Tree/ExtractTree` workflows, capital in the 36 top-level
    ones.
  - `Table/Get Cell Attribute` was documented with an `ExtractDataTable` argument it does not
    have, and without its actual `Attribute` / `Value` pair.
  - The `ScrollBar*` shorthand was never expanded; the five real names are now written out,
    including that `ScrollBarMax` alone is `Int32`.
  - `Table/Item Count By Column Index` spells it `ExtractedDataTable` where every other
    activity uses `ExtractDataTable`.
  - **The Avaloq library declares higher dependency floors than the Avaloq template pins**
    (library `System 24.10.8` / `UIA 24.10.17`; template `[24.10.7]` / `[24.10.10]`), so a
    restore resolves a conflict nobody asked for. Raise the template pins with the next bump.
- **The Workflow Analyzer is part of review, not an optional extra.** `uip rpa analyze` at Code
  Review and UAT, and the report names **which rule set actually ran** — a signed-in tenant's
  policy, a `Default` file type, or a rule id this Studio version does not recognise each
  silently shrink the rule set without failing. Fix findings; do not relax a rule to pass.
  Commands and the four observed traps: `.claude/skills/standards/references/code-quality.md`.
  **Which rule file is canonical is an open decision** — three candidates sit in
  `../RuleConfigs/`, one of them with a malformed entry, and whether a client-specific rule set
  may be committed here has not been answered.
- **No secrets in a commit, ever** — including a "temporary" one later amended away. See
  `.claude/skills/security/`.

## Tooling

Web selectors are captured and validated with the **UiPath UI Automation CLI**, `uip rpa uia`.
It explores the page through the same UI Automation engine the robot runs and writes the
result straight into the Object Repository, so no selector is ever re-typed by hand.

**Do not list the subcommands here, and do not call the selector-building ones by hand.** This
section used to carry a six-line command sketch naming `target-anchorable resolve-defaults`,
`selector-intelligence evaluate` and `object-repository create-elements`. The official
co-versioned UIA package docs forbid exactly that:

> **Never manually call internal selector-building `uip rpa uia` CLIs.** Direct calls bypass
> improvement and OR registration, leaving fragile unregistered selectors. Only SKILL.md flow is
> valid.
>
> — `UiPath.UIAutomation.Activities` 26.10.4, `references/uia-configure-target-guide.md`

and state that *"`uip rpa uia --help` deliberately exposes no standard subcommands — the UIA CLI
surface is owned and co-versioned by the `UiPath.UIAutomation.Activities` package"*. A command
list in this repo therefore both instructs the forbidden thing and drifts against the package the
robot runs. Route capture through the package's own `uia-configure-target` flow, reached from the
official `uipath-rpa` skill; the discipline rules and the role precheck are in the `web` skill.

Requires `UiPath.UIAutomation.Activities` and `UiPath.UIAutomation.CLI` **at the same
version** (26.10.4 verified in this estate on Studio 23.10 **and on 27.0.207-cloud.26361**; the
official minimum for Activities is 26.10.2) — a
too-old package makes `uip rpa uia` list zero subcommands.

**One rule, one place.** *A project that captures pins both at `26.10.4`; a project that captures
nothing leaves them as its template shipped them.* It is written out in
[`.claude/skills/web/SKILL.md`](.claude/skills/web/SKILL.md), *The capture pin*, and nowhere
else — `templates/README.md` and the `generating-the-skeleton` reference point at it rather than
restating it. Applying it is
[`set-capture-pin.ps1`](.claude/skills/project-scaffolding/scripts/set-capture-pin.ps1) / `.sh`,
which edits only those two `project.json` entries and refuses on a project that captures nothing.
**`preflight` stays read-only** — it reports the pin and fixes nothing, and that contract is
relied on elsewhere in this file. The script's `-Restore` runs `uip rpa restore`, which is on the
ask-first list above; without the switch it edits `project.json` and reports the restore as
outstanding.

**Playwright MCP is no longer used.** It inspected pages with a different engine than the
robot runs, and its output had to be hand-translated into selectors — which is the largest
single source of selector breakage in this estate. Do not install or drive it.
See `.claude/skills/web/`.
