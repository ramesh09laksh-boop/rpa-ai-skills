# Changelog

`npx skills update` pulls whatever is on `main`, so every merge to `main` reaches every UC
project on its next update. This file is how someone decides whether to run that command today.

Tag each release (`git tag -a v<x.y> -m ...`) so a project can pin or roll back.

Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Dates are ISO.

## [v0.2.7] — 2026-12-15

**Merged to `main` on 2026-12-15 via PR #9, and tagged `v0.2.7`.** Rebased onto `main` after
v0.2.6 so the history is linear; CI green on all ten jobs before merge.

**Find the tools wherever they are, and stop reporting things that are present as absent.**

Everything here comes from one real end-to-end run of the demo UC
(`DEMO-UC00.GoogleSearchHelloWorld`, stages 1–3). That run produced three false blockers, and all
three share a shape: **a check that did not find something reported that it was not there.**
*"Studio is not installed"* on a PC where it was running. *"Stage 4–5 needs a live Chrome
session"* on a PC where Chrome and the UiPath extension were ready and the target needed no login.
A pin written but never installed, behind a question the person could not answer. Between them
they cost two stages and a whole capture step.

> **Builds on v0.2.6** (PR #8), below, which is merged to `main` and tagged. This section assumes
> it — and corrects one of its claims: v0.2.6 recorded that this machine had no Studio, no UiPath
> Assistant and no `UiRobot.exe`, which came from the very path detection fixed here.

### What was verified how

The distinction matters more than usual this round, because three of the findings below
**falsified the specification they were written from** — they came from running the code on a real
machine, not from reasoning about it.

| Verified by a real run on this PC (2026-12-15, Platform 27.0.207-cloud.26361, Chrome 159) | Verified by fixtures only |
|---|---|
| Studio **and** UiRobot found, with path, version and source — `...\UiPathPlatform\Studio\27.0.207-cloud.26361\` and `...\Robot\27.0.207-cloud.26361\`, by the known layout and the Robot service respectively | the old `UiPath\Studio\` layout |
| `uip rpa instances list` reporting the CLI's own `UiPath.Studio.Helm.exe` as an instance | two versions installed side by side, newest winning |
| the 27.0 robot service being `UiPath RobotJS Service`, with `UiRobot` nowhere in the record | a `D:\Install\...` custom root, via the registry **and** via the environment variable |
| the registry `UiPath Platform` entry having **no** `InstallLocation`, `UninstallString` or `DisplayIcon` | the exact *"not found. Checked: …"* wording, and that *"not installed"* is never said |
| Chrome found via registry App Paths; the UiPath native host registered in **WOW6432Node** (Chrome) and **HKCU** (Edge); **16** allowed extension ids; `ndmegdjihnhfmljjoaiimbipfhodnbgf` installed and enabled | the whole browser **decision table** — eight cases |
| Chrome 159 carrying `disable_reasons` and **no** `state` on every extension | all six restore-decision branches |
| stage 4–5's decision on this PC: `ready-open-and-continue`, google.ch opened in a new window, **no pause**, no existing window touched | the two `validate-project` rules, both directions |
| **Capture works on Studio 27.0.207-cloud.26361 with the `[26.10.4]` pin** — real Studio holding the demo project open, `uip rpa uia` listing all eight subcommands. This was the round's main open risk and it is **closed** | |
| **`leaf-body-stub` reports exactly the six throwing stubs** on the real demo project, where it previously reported 0 | |
| **`invoke-argument-unbound` calibrated both ways on the real project** — silent as it stands, fires when the defect is reintroduced on `SetTransactionStatus.xaml`, naming the workflow and the argument | |
| **Studio, UiPath Assistant and `UiRobot.exe` are all installed** on the maintainer's machine, which corrects a v0.2.6 claim made from the broken detection | |

### The capture pin on Studio 27 — the round's main open risk, now closed

**Capture works.** Verified 2026-12-15: real Studio `27.0.207-cloud.26361` holding
`DEMO-UC00.GoogleSearchHelloWorld` open, both UI Automation packages at `[26.10.4]`, and
`uip rpa uia --project-dir <dir> --help` listing all eight subcommands (`interact`,
`object-repository`, `reset`, `selector-intelligence`, `snapshot`, `target-anchorable`,
`target-app`, `help`). `preflight` reports `OK capture smoke test`.

Preflight's note moved with the evidence: it said *"this pairing is UNPROVEN; if capture fails
below, suspect it first"* and now names the version the pin **is** verified on. **28.x and later is
unproven again, and says so** — leaving "unproven" in place after it has been proven would be the
same class of false claim this release exists to stop.

**The pin itself is unchanged**, and still does not move without a run that proves a new one. Note
that the three versions are independent and all differing is normal rather than something to tidy:
Studio `27.0.207`, `studioVersion 26.10.0.0` in `project.json`, UIA at `26.10.4`.

### One correction to the brief this release was written from

The brief describes the demo's `SetTransactionStatus` as invoking Close and Kill **without the
browser element threaded through**, so that both guards became no-ops. `invoke-argument-unbound`
reports nothing on that project, and the reason is not a false negative — it is that **no committed
state of the project has that shape**:

| Demo commit | Callees **declare** `in_BrowserElement` | Caller **binds** it | The rule |
|---|---|---|---|
| `c0634a3` *"non-queue GetTransactionData + 0-transaction guard"* | **no** | no | correctly silent — nothing is declared, so nothing is unbound |
| `15e60d2` *"browser instance threaded end to end"* | yes | **yes** | correctly silent — it is bound |
| `dc23878` (current) | yes | yes | correctly silent |

So the caller-omits-a-declared-argument state existed, if at all, only inside the working session
and was never committed; `c0634a3`'s actual state is *"the browser is not threaded anywhere yet"*,
which is incomplete wiring rather than an unbound argument, and is visible rather than silent.

**The rule is still the right rule** — the shape it catches is real, it is what `uip rpa build`
passes, and it is calibrated both ways on this project. But the claim *"it would have caught the
demo defect"* is not supported by the demo's history, so it is not made.

### Added

- **`project-scaffolding/scripts/find-uipath-tools.ps1`** — one shared discovery function for
  Studio and UiRobot, used by `preflight`, `report-execution-log.ps1` and anything else needing a
  path. It asks the machine in trust order — the parameter, `UIPATH_STUDIO_PATH` /
  `UIPATH_ROBOT_PATH`, the project's `AGENTS.md` Environment block, a running process, the Robot
  service, the registry uninstall entries, `PATH`, then the known layouts newest-version-first —
  and **reports which source answered**. Dot-sourceable, or standalone with `-Json`.

  It **does not scan drives** (slow on network-mapped and large drives; people here run from
  `U:\`), picks the **newest** version by numeric comparison while reporting the others, and
  **never reports "not found" as "not installed"** — the message names every source checked and
  asks for the path. `references/finding-uipath-tools.md`.

- **A UiRobot check in `preflight`**, which never existed although stage 7b's L4-local run is
  `UiRobot execute`; and `-StudioPath` / `-RobotPath` on `preflight` and `preflight.sh`. The old
  fix hint named `--studio-dir`, a parameter this script never had, so the one actionable thing
  in the message was unusable.

- **`project-scaffolding/scripts/check-browser-ready.ps1`** — browser, UiPath extension, native
  messaging host, enabled state and capture toolchain, each in plain words, ending in a
  **decision**: open the URL and carry on, pause once for a login, pause for a missing extension,
  ask for the browser path, or say the toolchain failed. Opens a **new window**, never reuses or
  closes an existing one.

- **`validate-project` rule `invoke-argument-unbound`** (warning) — an `Invoke Workflow File` that
  does not bind an `in_`/`io_` argument its callee declares. `uip rpa build` reports **Success**
  for that; the callee then runs on `Nothing`, so a guard like `If in_Browser IsNot Nothing`
  silently turns the whole workflow into a no-op. In the demo that left the browser open on the
  failure path, with every rung green. `standards`, `references/silent-failure-traps.md` →
  *Invoking a workflow*.

- **The three plain lines every stage report now opens with** — ✅ Done / ⏸ Waiting on you /
  ➡ Next — before any table, code or commit, with the technical detail unabridged underneath.
  `uc-delivery`, `references/reporting.md`, including a worked before/after of a real demo report.
  Rewriting that report is what exposed *"L3 pending — Studio not installed"* as false.

- **A standing consent for package restores, as a defined and narrow exception** to the ask-first
  rule — asked once per project in words a person can answer, recorded in `Progress.md`, scoped to
  **this project's package restores only**. `security`, `references/orchestrator-assets.md`, and
  reconciled in `AGENTS.md`'s own list.

- **`web`, `references/browser-extension-ids.md`** — the extension ids, the native host names, the
  registry hives they actually live in, and where every value was read from. **There is no single
  UiPath extension id**: the installed manifest allows sixteen for Chrome.

- **`project-scaffolding`, `references/web-only-performer.md`** — the rule for a web-only
  Performer, which has no template. Plus `references/official-uipath-skills.md`,
  `uc-delivery/references/reading-preflight.md`, and two new test suites.

### Changed

- **`leaf-body-stub` now reports a stub that throws.** v0.2.4 recorded that blind spot as a
  deliberate decision: the `Throw` stays, so the checker would stay silent and the ledger's
  *body real* column plus the stage 3 report would be the record instead. **That compensating
  control failed** — the demo shipped **six** throwing stubs with the checker reporting 0
  warnings. Two hand-maintained records are not a substitute for a check. The `Throw` is
  unchanged; the carve-in is on the **shape** (a body of nothing but logging and/or throwing), so
  a leaf with real work that also throws — this estate's `BusinessRuleException` pattern — stays
  silent. Both directions fixtured.

- **`set-capture-pin -AutoRestore`** installs the packages instead of only pinning them, and asks
  only when the restore genuinely authenticates. A cache hit is checked against **every**
  dependency and against the **post-edit** set, because a restore resolves the whole dependency
  graph — two of seven packages being cached is not "offline".

- **Stage 4–5 checks the browser before it pauses**, and for a start page the SDD says needs no
  login, **does not pause at all**. *Does the start page need a login* is now a required row in
  the SDD outline; that one answer is the difference between a stage that runs and one that waits.

- **`uc-delivery`'s before-we-start checklist leads with Studio, as item 0** — settled by running
  discovery, not by asking. Only if discovery fails is a question asked, and it asks for the
  **path** rather than yes/no, because a non-developer can usually find a folder and cannot answer
  "is it installed".

- **Every literal UiPath install path in the skills is now either discovered or marked as a dated
  observation.** `end-to-end-run.md`'s commands read `& $UiRobot`, with one line on where that
  comes from; its three recorded paths (2026-11-04, 2026-11-05, 2026-12-15) are three *different*
  paths and the first is now an empty directory — which is the evidence that the literal is the
  wrong thing to copy. `uc-delivery`'s Environment block ships both path rows as *"found by
  preflight"*.

- **Four rules the demo re-decided per UC, each now stated once:** a web-only Performer has no
  template and uses the Dispatcher base with two changes; the project is aligned to what
  `uip rpa init` produced and the templates' pins are a starting point; the
  *"UiPath.UIAutomation.CLI is not used"* warning is **expected** and removing the package breaks
  capture; **one transaction type means no `Switch`** — with one type there is nothing to switch
  on, so the arm gets keyed on an invented column.

### Fixed

- **`preflight` reporting the CLI's own headless Studio as a running Studio.** `uip rpa instances
  list` lists `UiPath.Studio.Helm.exe` indistinguishably from a real instance, so *"1 running,
  none with a project open"* sent people looking for a window that did not exist.

- **`$PSBoundParameters` inside a function** describes that function's parameters, so a test seam
  was silently ignored and a decision ran against the real machine while appearing to use the
  fixture's. A seam that quietly stops being a seam is worse than no seam.

- **`pwsh -File` binds only the first value of an array parameter** and hands the rest to the next
  free positional slot — which was `-Version`, producing a pin of
  `[C:\ProgramData\UiPath\Packages]` and an unparseable `project.json`. Caught by a fixture.

- **`-like` treats a backtick as an escape and `[ ]` as a character class**, so test needles
  quoting a command or a version pin matched something other than themselves. All suites use
  `.Contains`.

- **`set-capture-pin` could not add `UiPath.UIAutomation.CLI` to a CRLF `project.json`** — which
  is what Studio writes on Windows. The insertion anchors ended `[ \t]*$`, and under `(?m)` .NET's
  `$` matches *before* the `\n` of a CRLF pair, so the `\r` matched neither `[ \t]*` nor `$`: the
  anchor failed and the script exited *"could not find a place to add UiPath.UIAutomation.CLI"* on
  an ordinary project. No template ships the CLI package, so **insertion is the normal path**, and
  it worked only on files that happened to have LF endings.

  Fixed with a lookahead, `[ \t]*(?=\r?$)` — which must match the `\r` *and* must not consume it,
  since the insert begins with the file's own newline and would otherwise emit a stray carriage
  return mid-file.

  **Found by accident**, which is the uncomfortable part: the suite had passed for days against
  those exact fixtures because the working copy held LF, and a rebase re-materialised them as CRLF.
  Git had been warning *"LF will be replaced by CRLF the next time Git touches it"* on every single
  commit. So the line ending is now an **explicit fixture input** (`"lineEndings": "crlf"`) rather
  than whatever git last did, with a dedicated `performer-crlf` case. The runner also no longer
  **crashes** when the script fails to add the package — a missing dependency under `StrictMode`
  threw and the suite printed no results at all, detecting the defect and then reporting it as an
  exception.

- **Dot-sourcing discovery into `preflight` blanked `-ProjectPath`, `-StudioPath` and
  `-RobotPath`.** `find-uipath-tools.ps1` has its own `param()` block naming those three;
  dot-sourcing runs it **in the caller's scope**, re-declaring and emptying them. Preflight
  reported `SKIP project.json checks — no -ProjectPath given` on an invocation that passed
  `-ProjectPath`: **every project check silently disabled**, and the two new path parameters
  silently ignored, on the script whose whole job is to not report things falsely. Found by
  running preflight against the real demo project; `$PSBoundParameters` survives the dot-source
  and is now the source of truth.

  **Every unit case passed throughout**, because the defect was in the seam rather than on either
  side of it — so `tests/run-tool-discovery.ps1` gained a **wiring check** that runs the real
  preflight against a minimal project and asserts the project block ran. Verified non-vacuous by
  removing the fix (2 assertions fail) and restoring it.

### Known open

- ~~**UI Automation 27.x against the `[26.10.4]` capture pin is unproven.**~~ **Closed** —
  verified on Studio `27.0.207-cloud.26361`; see *The capture pin on Studio 27* above. **28.x and
  later is unproven**, preflight says so, and the pin still does not move without a run.
- **Stage 4–5 has not been run on the demo project beyond the readiness checks.** The capture
  *toolchain* is proven live and the browser decision is `ready-open-and-continue`, but **no screen
  has been captured**: `.objects/` is empty and all six leaf bodies are signature-only stubs.
  Capturing goes through the official `uia-configure-target` flow rather than hand-called CLIs,
  which is a person-driven authoring loop, not a check.
- **`templates/REFramework-Performer-Web`** is an open item, not a gap. `AGENTS.md` requires a
  template's `project.json` to come from a real reference project Studio rewrote, and no web
  reference project exists; the rule in `references/web-only-performer.md` is the answer today.
- **The templates' version pins are stale.** Refreshing them needs the reference projects
  re-opened and the library signatures re-verified at the argument level — a maintainer task with
  prerequisites, and a half-done refresh is worse than none.
- **Whether the *"CLI is not used"* analyzer warning can be suppressed with a reason** is
  unverified, and belongs with the open question of which analyzer rule file is canonical.
- **The `invoke-argument-unbound` argument-default carve-out is not fixtured**, because no XAML
  this repo ships carries an argument default, so there was nothing to copy from.
- **The browser search itself is not fixtured** (registry App Paths and default folders cannot be
  stubbed); it was exercised by the real run instead.
- **Nothing here proves anything about the robot's own session.** Every browser and extension
  check is about **this PC and the current user**. The service account's profile on the unattended
  machine stays an open item for stage 7b/8.

## [v0.2.6] — 2026-12-15

**Merged to `main` on 2026-12-15 via PR #8, and tagged `v0.2.6`** — the first tagged release since
`v0.2.0`, so a project can pin to it or roll back to it. CI green on all eight jobs before merge.

**`/start` for someone with no development background.** Three questions came back from
colleagues on their first run — *"why was there no live capture?"*, *"how does this connect to
Orchestrator?"*, *"how do we test with no test data?"* — and all three have one cause: **the
prompts assumed the person knew what to have ready.** The fix is to ask for it once, up front, in
plain language, and then run from stage 1 through capture and wiring without stopping anywhere a
person is not genuinely needed.

| Probed | Verdict |
|---|---|
| Does the capture-pin fix leave a Dispatcher alone? | **Yes** — `tests/run-capture-pin.ps1`, 16 assertions over 4 cases, all passing. A Dispatcher comes out byte-identical; a Performer with Activities `[26.10.6]` and no CLI package comes out with both at `[26.10.4]` |
| Can the fix break `project.json`? | **Not silently.** The edited text is parsed as JSON before anything is written; on a parse failure it writes nothing and exits 1. Verified by the suite's golden-file comparison, which is byte-exact |
| Does `-Role Performer` on a Dispatcher pin it anyway? | **No** — it refuses, names which field said Dispatcher, and exits 1. `-Force` overrides and says that it did. Both paths run by hand |
| What does `uip login` actually accept? | Read off `uip login --help` on host **1.204.0**, 2026-12-15. `--authority`, `--tenant`, `--organization`, `--profile`, `--no-browser` are real. Its own examples show `uip login --interactive`, which is **not in its options list** — recorded as a discrepancy rather than copied as fact |
| Should the agent run `uip login` for the user? | **No, and this is the CLI's own instruction**: *"when a person will do the sign-in, they should run the command themselves in their own terminal, not through an agent's shell tool"* |
| Does `/connect` work end to end on this machine? | **Not end to end.** `uip login status` reports `Expired` and the sign-in is the person's to run, so nothing past it has been walked. Studio, UiPath Assistant and `UiRobot.exe` **are all installed** (`27.0.207-cloud.26361`) — an earlier version of this row said they were not, which came from the broken path detection v0.2.7 fixes. See *Known open* |

### Added

- **A before-we-start checklist**, owned by `uc-delivery`, `references/before-we-start.md`: the
  four things a new project's owner has to supply — the process document, whether the application
  can be **open and logged in on this PC** at the capture step (with the robot's account, not an
  admin one), whether a test-data workbook exists, and whether this PC will be connected to
  Orchestrator TST at 7b. One question per message, skipping anything the SDD or `Progress.md`
  already answers, recorded in `Progress.md` so a resumed session does not re-ask. Then a
  one-screen plan marking which stages need a person — and **no** "shall I begin?", because the
  checklist was the asking.

- **`project-scaffolding/scripts/set-capture-pin.ps1`** and a `.sh` twin. Capture needs
  `UiPath.UIAutomation.Activities` **and** `UiPath.UIAutomation.CLI` at `26.10.4` or `uip rpa uia`
  lists zero subcommands, which reads as a broken CLI. Preflight has only ever *reported* that.
  Now it is fixable in one command:

  | | |
  |---|---|
  | Touches | the two `UiPath.UIAutomation.*` entries in `dependencies`. Nothing else — **not** the Swisscom pins, **not** `mustRestoreAllDependencies`, both asserted by name in the suite |
  | Refuses | a project that captures nothing. A Dispatcher gaining a dependency it never loads is the **silent** half of getting this wrong |
  | Does not classify on `UIAutomation.Activities` | all three templates here carry it, the Dispatcher at `[23.10.13]`. Keying on it would classify every project as capturing, which is the failure being avoided. `UiPath.UIAutomation.CLI` is what capture needs, and **no template ships it** |
  | Needs no permission | the `project.json` edit touches only the project's own files. `-Restore` is opt-in and **is** the asking, because that restore signs in to an Orchestrator-hosted feed |
  | Leaves preflight alone | preflight changes nothing, by design, and other documents rely on that contract |

  Called from stage 2 (scaffolding a Performer that will capture) and from 4–5 before the first
  capture, automatically, with the change committed on its own.

- **`/connect`** — one approval question, *"Connect this PC to Orchestrator TST now? (yes/no)"*,
  then the sign-in, the machine's robot and the folder, a step at a time, each confirmed before
  the next. TST only. `/start` offers it when 7b is reached and no connection is recorded, and
  says once why nothing earlier needed it: **everything before 7b runs on this PC alone.** The
  walkthrough is the `standards` skill, `references/connecting-to-orchestrator.md`; the command
  is a thin front door, as every other one is.

- **`tests/run-capture-pin.ps1` and `tests/capture-pin/`**, plus a `capture-pin` CI job. Golden
  `project.json` files taken from the shipped templates rather than hand-written, and spliced by
  hand rather than generated by the script under test.

- **Six eval cases (C10–C15)** for the checklist, the capture stop, `/connect` and stage 6 with
  no workbook — each written against the wrong answer that *looks* right.

### Changed

- **Capture is an explicit pause, never a silent downgrade.** Reaching stage 4–5 with no
  application on screen now **stops**: `uip rpa studio start` with the project open, then the
  application logged in with the robot's account, then *"type `/start next` when ready"* — and
  meanwhile it carries on with the next item that does not need capture. OFFLINE is used **only**
  when the person explicitly chooses it, and then the stage summary and `Progress.md` both repeat
  that capture is outstanding and **the gate does not pass**. Wording: the `standards` skill,
  `references/studio-checkpoints.md`, Checkpoint 5.

- **The capture pin is now one documented rule, stated once.** *A project that captures pins both
  packages at `26.10.4`; a project that captures nothing leaves them as its template shipped
  them.* It lives in `web/SKILL.md`, *The capture pin*. `templates/README.md` and
  `project-scaffolding/references/generating-the-skeleton.md` previously each carried half of it
  and disagreed with each other about `[26.10.6]`; both now point at it and restate nothing.

- **Stage 6 no longer stalls without a workbook.** Sample rows from the SDD and the PDD — the
  happy path for each transaction type plus each named business exception — with **every**
  invented value marked `[SAMPLE — confirm]` and listed under Open Questions. The two existing
  rules are what make that safe and are unchanged: a sample row is never *Observed* data, and no
  case is marked passed without a run.

- **Levels are said in words wherever a person reads one** —
  `✅ checked (L1) → ✅ builds (L2) → ✅ packaged (L2b) → ✅ opens clean in Studio (L3) → ✅ ran on
  this PC (L4-local) → ⏳ waiting: run on a robot (L4)` — and the first run report says plainly
  that **`UiRobot execute` exits 0 even when a transaction failed**, so the result comes from the
  execution log and the acceptance table. A bare `L2 PASS` to a non-developer is
  indistinguishable from "it works".

### Known open

- **`/connect` is unverified end to end**, and the walkthrough says so in the file itself rather
  than only here. `uip login status` reports `Expired`, and the sign-in is the person's to run —
  so the steps past it have not been walked.

  > **Corrected 2026-12-15.** This entry previously read *"No Studio, no UiPath Assistant and no
  > `UiRobot.exe` are installed."* **All three are installed**, and were at the time: Studio and
  > UiRobot at `27.0.207-cloud.26361`, UiPath Assistant at the same version under
  > `C:\Program Files\UiPathPlatform\Assistant\`. The claim came from the **broken path detection
  > v0.2.7 fixes** — three hard-coded paths under `...\UiPath\Studio\` that missed the
  > `UiPathPlatform` layout entirely. It is the same false "it is not installed" this release's
  > successor exists to stop, and it reached the CHANGELOG. Left visible rather than quietly
  > rewritten, because a corrected claim is worth more than a clean-looking one.

  What is genuinely still open is narrower: the **Assistant's screens and wording** have not been
  observed (the app is installed, but reading its Orchestrator settings needs a person at the
  GUI), and nothing past the sign-in has been walked. The Assistant steps therefore stay written
  as *"ask the person to read back what they see"* rather than as button names — a confident wrong
  instruction costs more than a question.
- **The new fixtures are not under `tests/fixtures/`, deliberately.** That suite asserts one
  directory per `validate-project` **rule** and fails on any directory that is not one, so a
  fixture for a different script would be reported there as an orphan rule. Two suites, two
  runners, both documented in `tests/README.md`.
- **`uip login --interactive` appears in the tool's own examples and not in its options list.**
  Which is right is unverified; the documented form avoids the flag.
- **Whether the estate's `26.10.4` pin is still the right number** is unchanged from v0.2.5 and
  still open — the official minimum for Activities is `26.10.2`, and `26.10.6` exists on the feed.
  The fix script takes `-Version` so a bump is a flag rather than an edit in four places.

## [Unreleased] — v0.2.5

`/start`. Nobody using this estate should have to paste a prompt or know which stage they are on.
One command shows the numbered stage list, asks one or two plain questions, and begins.

The brief for this change said "build on what already exists, do not duplicate it", and the
honest finding is that **the duplication was already there**: README carried ten stage prompts
that restated `uc-delivery/SKILL.md`, which is the copy an agent actually reads. So the commands
are thin, and README's blocks are gone rather than joined by a third copy.

| Probed | Verdict |
|---|---|
| Does `npx skills add` install commands as well as skills? | **No.** A scratch install of two skills from this branch landed `.claude/skills/` + `skills-lock.json` and **nothing else** — no `.claude/commands/`. `--skill` is the CLI's only content selector, and its own `docs/commands.md` is a CLI-verb reference unrelated to slash commands |
| Does Claude Code discover `.claude/commands/`? | **Yes** — all twelve appeared in the `/` menu of the session that generated them, and `/start`, `/start 3`, `/start next` and `/start 4` each ran against a scratch project |
| Does `/start` refuse to mark a stage done on an evidence-free claim? | **Yes** — given a `Progress.md` asserting stages 1–2 DONE with no artefacts on disk, it marked stage 1 `▶`, not `✅`, and named the missing evidence |
| Does jumping to a stage warn rather than block on an unmet earlier gate? | **Yes** — *"Stages 2 and 3 are not evidenced … Running stage 4–5 anyway is the rule"* |
| Is OpenCode's folder `commands/` or `command/`? | **Docs say plural**, singular still discovered. **Not verified on this machine** — see *Known open* |

### Added

- **`commands/` — the source of truth for twelve slash commands**, and
  `templates/tools/build-commands.ps1`, which generates all three agents' formats from it.

  | Agent | Generated into | Frontmatter |
  |---|---|---|
  | Claude Code | `.claude/commands/<name>.md` | `description`, `argument-hint` |
  | GitHub Copilot | `.github/prompts/<name>.prompt.md` | `description`, `argument-hint` |
  | OpenCode | `.opencode/commands/<name>.md` | `description` only — OpenCode has no `argument-hint` field |

  All three substitute `$ARGUMENTS`, so one body serves all three and the generator only rewrites
  the frontmatter. Folder names and fields were read off each product's current documentation on
  2026-11-23, not guessed. A generator rather than 36 hand-maintained files, by the same rule as
  the template workbooks: **edit the source, not the output.** `-Check` writes nothing and fails
  on a drifted output, on a frontmatter typo in a source (an unknown key is an error, not a
  silent drop), and on a stale output whose source was renamed.

- **`/start`, and one command per stage.** `/start` reads `Documentation/Progress.md`, prints the
  stage list with `✅` / `▶` / blank, and asks *"continue from stage N, or pick a number?"*. With
  no progress file it asks what the user has — a process document, a solution design, a project
  somebody started, or a failing robot — and the UC number, one question per message, then starts
  at the matching stage. `/start <n>` jumps, warning rather than blocking if an earlier gate
  looks unmet. `/start next` resumes. `/start N` and `/stage-0N-…` are the same thing, and
  `/review-project` is a pure alias for `/stage-07-review` so somebody who just wants their
  project looked at does not have to know it is called stage 7.

  Stage numbering is `uc-delivery`'s own and is not renumbered: **1, 2, 3, 4–5, 6, 7, 7b, 8, 9,
  10.**

- **`standards/references/sdd-outline.md`** — the sections an SDD has to carry. This is the estate
  knowledge that was trapped in README's stage 1 prompt, and one of its sections existed
  **nowhere in the skills at all**: the **test strategy**. `grep -rl "test strategy"` over
  `.claude/skills/` before this change returns nothing — which means stages 6, 7b and 8 each read
  an acceptance definition back out of a document no skill told stage 1 to write. The stage 1
  *gate* is unchanged.

- **`project-scaffolding/scripts/fetch-commands.sh`** and a `.ps1` twin, plus a preflight
  section. Mirrors `fetch-template`: blobless depth-1 sparse checkout, same
  `-r` / `$RPA_SKILLS_REPO` precedence, same `-b` / `-Ref` for a pinned ref. It copies the
  generated folders rather than reimplementing the generator twice. Overwrite rule, so that
  re-running it as an update is both useful and safe: **a file carrying the generator's marker is
  always overwritten — that is the update — and a file of the same name that the generator did
  not write is left alone** unless `-f` / `-Force`. Both directions verified in a scratch project.

- **A `commands` CI job** running `build-commands.ps1 -Check`. Unlike the workbooks job it needs
  no `git diff` and is not line-ending-sensitive: `-Check` compares in memory and normalises CRLF
  first.

- **Nine command cases in `evals/trigger-prompts.md`**, plus the `fetch-commands` step in its
  install instructions — without which every command case fails as *"command not found"*, which
  is not a trigger result. Two of the nine check the failure modes this design actually has: a
  renumbered stage list, and a question that leaks skill jargon at the user.

### Changed

- **README's ten inline stage prompt blocks are gone** — 348 lines out, 53 in — replaced by a
  stage → command table. They were a third copy of `uc-delivery/SKILL.md` and could only drift
  from it. Two paragraphs survived because they are about the stages rather than about a prompt:
  why the folder rename is written into stage 2, and that the 4–5 gate is the ledger and not the
  file count. The *"Working rules — paste this at the top of any stage prompt"* block is in
  `uc-delivery` verbatim, so nothing needs pasting anywhere now.
- **README gains a three-step "Quick start for users"** — install the skills, fetch the commands,
  type `/start`. Three steps and not two, because the second is neither optional nor obvious.
- **`uc-delivery/SKILL.md`** names `/start` as the user entry point and routes stage 1 to
  `references/sdd-outline.md`. It names the command and **not** where the command file lives: the
  install folder is agent-dependent, which is what the lint's `agent-specific-path` rule exists
  to stop.
- **`AGENTS.md`** gains `commands/` and the three generated folders in its contents table, and a
  review rule: a command that starts restating what a skill says **is the defect**.

### Known open

- **OpenCode discovery is unverified.** `.opencode/commands/` (plural) is what the current
  OpenCode docs give, and they say the singular `command/` is still discovered. Neither was
  confirmed here: `opencode api command.list` on **v2.1.3** returned `data: []` with twelve files
  present, with both folder spellings present, **and** with a config-defined control command in
  `opencode.json` — so that probe measures nothing rather than reporting a failure. Mitigation
  rather than fix: `-l` / `-OpenCodeLegacyDir` installs into the singular folder, so a mismatch
  costs one re-run. A flag and not "install into both", because a version reading both would list
  every command twice.
- **GitHub Copilot discovery is unverified too.** `.github/prompts/<name>.prompt.md` and its
  frontmatter fields come from the current VS Code documentation. The files generate and parse as
  valid YAML carrying only fields that documentation lists, but no VS Code chat session was
  driven to confirm they appear in the `/` menu.
- **Every behavioural result above is Claude Code only, on one machine.** `/start`'s four modes
  were exercised headless (`claude -p …`, plan mode, read-only tools) against a scratch project.
  Nothing was run interactively, and no UC project was actually built.
- **The warn-and-continue path was observed via `/start 4`, not `/start 3`.** On the scratch
  fixture `/start 3` stopped — correctly, because the blocker was an absent project rather than an
  unmet gate, and it said so. The rule itself was confirmed separately with `/start 4`, once a
  minimal project existed for it to act on.
- **No utility commands beyond `/review-project`.** All thirteen of README's prompts map to a
  stage or were already merged into a skill, so nothing was left over to make a utility from.
  `/review-project` is an alias, not a new prompt.

## [Unreleased] — v0.2.4

**Merged to `main` on 2026-11-06 via PR #6, not tagged.** Branched from `main` at `354fa92`;
five commits, merged with a merge commit rather than squashed, because the commit messages carry
the probe output for each finding. CI green on all six jobs on the PR before merge. `npx skills
update` now pulls this.

> **Merged with three items open**, all under *Known open* below: the `leaf-body-stub` blind spot
> on a throwing stub (recorded, fix left as a deliberate decision), the guard isolation route
> verified on a **folder** source and not a queue, and every verification resting on **one
> machine** that has no Studio and no robot.

Stage 3 sequencing. Four claims the repo made about stage 3 were either untested or wrong; each
was probed on this machine first and the documents follow the result rather than the other way
round.

| Probed | Verdict |
|---|---|
| Does `uip rpa build` validate callee argument names against `x:Members`? | **Yes** — names *and* types, and the callee file must exist. Six scratch projects, rpa-tool 1.204.2 |
| Can the 0-transaction guard be observed without an Orchestrator asset? | **Yes** — `GetTransactionData` alone, `in_Config` built inline, no `InitAllSettings`. Observed firing, with a negative control |
| Does `leaf-body-stub` catch a signature-only stub that throws? | **No.** `Throw` counts as substantive work and silences the rule |
| Does `uip rpa run` need a Studio instance with the project open? | **No** — ran on a machine with no Studio and no `UiRobot.exe`. Settles a `Known open` from v0.2.1 |

### Added

- **"Wiring before the leaf workflows exist"** in
  `standards/references/wiring-the-framework.md`. Stage 3 wires `Process.xaml` to leaves that
  stage 4–5 has not written, and the question of whether that is even possible was never
  answered. It is, but only one way: **`uip rpa build` enforces the signature.** Verified against
  rpa-tool 1.204.2, 2026-11-06, with scratch projects differing only in the
  `Invoke Workflow File` and its callee —

  | The caller… | `uip rpa build` |
  |---|---|
  | passes the declared names at the declared types | Success |
  | passes a name the callee does not declare | **Failure**, code 7 — *"argument 'in_Typo' that does not exists in workflow 'Sub'"* |
  | passes a declared name at the wrong type | **Failure**, code 7 — *"type 'Int32' … incompatible with the argument type 'String'"* |
  | passes nothing, where the callee declares arguments | Success — an unpassed declared argument is not an error |
  | invokes a `.xaml` that does not exist | **Failure**, code 7 — *"The following invoked workflows are missing"* |
  | invokes a callee whose body is a `Log Message` + `Throw` | Success |

  So: a **signature-only stub** per leaf — the full `_System` contract in `x:Members`, a body of
  a `Log Message` (Error) **and a `Throw`** — and stage 5 replaces the body, keeping the
  signature and every call site wired against it. The `Throw` is load-bearing: a
  `Log Message`-only stub is the Lanes failure in miniature, dispatched and marked Successful
  having done nothing.

- **"Observing it in isolation"**, the new stage 3 gate, in the same file. The old gate said the
  guard observation *"needs a run, and a run needs the Orchestrator asset"* and parked stage 3
  behind a human checkpoint. That was wrong: `in_Config` is a `Dictionary(Of String, Object)` and
  nothing requires it to come from `InitAllSettings`. A `Tests/` workflow builds it inline, points
  it at an empty source, and invokes `Framework/GetTransactionData.xaml` alone —
  **no `GetAppCredential`, no `Assets` row, no asset, no `uip login`.**

  Observed 2026-11-06 on rpa-tool 1.204.2: empty source → `[Error] Source '…' yielded 0
  transactions.` then the thrown `ApplicationException`, `out_GuardFired: True`. **Negative
  control** (one item present) → no throw, and the test's own `Throw` fired. Both directions are
  required, because a test that only ever sees the empty case cannot tell a firing guard from one
  that passes unconditionally.

  **The first attempt was a false pass**, and it is written up rather than quietly fixed: the
  source path did not exist, `Directory.GetFiles` threw `DirectoryNotFoundException`, and a bare
  `Catch System.Exception` logged `PASS` without ever reaching the guard. Point the source at a
  folder that **exists and is empty**, and assert the guard's **own message**.

- **A `Tests/` case that no workbook row asks for**, in `standards/references/test-data.md`:
  `Tests\Test-GetTransactionData_Zero_Items.xaml`, `ExpectedResult = Success` (the row is about
  the test workflow's outcome, not the guard's). No analyst writes down *"what happens when there
  is no work"*, which is why the estate has shipped a Performer that ran green on zero
  transactions.

- **"Report format (required)"** — four blocks, in `wiring-the-framework.md`, the README stage 3
  prompt and `uc-delivery`, and **part of the gate** rather than advice: the seven-row
  Framework-file table (including the files left stock), per-application
  opened/closed/killed counts side by side plus `Process.xaml` arms vs SDD transaction types, the
  level reached with its command and the stub count by name, and the guard status. *"The guard is
  in the XAML"* is explicitly not a status — it is the claim the gate exists to stop accepting.

### Changed

- **`uip rpa run` of a `Tests/` workflow is on the always-fine list** — `AGENTS.md`,
  `uc-delivery` and the README working-rules block. It runs project sources locally and
  authenticates nothing. The stage 3 guard observation is one of these, so it had to be stated;
  running a workflow that drives a **real application** remains the live-session checkpoint.
- **The Main-level guard observation moved from stage 3 to stage 5/6** (and again at 7b). It
  proves strictly more — it goes through `InitAllSettings` and the real workbook, so it also
  proves the config key is spelled the same in both places — and it is the one that needs a real
  run. It no longer holds stage 3 open.
- **"needs the Orchestrator asset" → "needs the Orchestrator asset if the project signs in."**
  `InitAllSettings` resolves every `Assets` row at startup, so a declared credential must exist
  first — but a project with no `Assets` row needs no asset, and the old wording made the
  checkpoint sound unconditional.
- **`Documentation/Leaf_Ledger.md` opens at stage 3, not stage 4–5** — one row per stub, *contract
  met* `yes` (the full signature is what a stub is), **`body real` `no`**. For a throwing stub
  that column is the only record that the body is unwritten.

### Fixed

- **`run` likely needs a Studio instance with the project open — UNVERIFIED** is settled, in
  `project-scaffolding/references/cli-command-map.md` (*Unsolved*, lead 2),
  `standards/references/troubleshooting.md` and `uc-delivery`. **It does not.** 2026-11-06,
  rpa-tool 1.204.2, on a machine with **no Studio and no `UiRobot.exe`** — only the Helm backend
  the CLI ships with: `uip rpa run --project-dir <dir> --file-path "Tests\<file>.xaml"` against a
  project nothing had open validated, built and executed it, returning the workflow's output
  arguments as JSON. `instances list` afterwards showed an instance bound to that directory:
  `run` **provisions its own**, which is why the help text's *"matching running Studio
  instances"* reads like a prerequisite and is not one. This does **not** explain the original
  *"The workflow cannot be found"* — it removes one candidate and leaves lead 1 (an unsurfaced
  compile error) as the leading one. The troubleshooting table no longer sends a failed `run` to
  `studio start`.

### Known open

- **`leaf-body-stub` does not report a signature-only stub that throws.** Verified both
  directions, 2026-11-06: the same leaf fired the rule with a `Log Message`-only body and fired
  **nothing** once a `Throw` was added beside it. The rule is deliberately narrow — one
  substantive activity silences it — and `Throw` is substantive.

  The `Throw` stays regardless, because the trade is not close: a `Log Message`-only stub is
  *reported* and runs **green**; a throwing stub is *unreported* and **fails loudly**, and only
  the first of those reaches production. But it means **the checker cannot count the stubs**, so
  the ledger's *body real* column and the stage 3 report's named stub count are the only records
  — both now required, in `wiring-the-framework.md` and `leaf-ledger.md`.

  Not fixed here because the fix is a judgement call this repo should make deliberately: adding
  `Throw` to the inert list would make the rule fire on every real leaf that validates its input
  and throws, which is a large false-positive surface. A narrower rule — `Throw` of a
  `NotImplementedException`, or a `STUB:` marker convention the checker greps for — is the
  likelier answer and is not written.

- **Every verification here is from one machine**, which has the Helm backend and **no Studio and
  no robot**. The `build` findings are compiler behaviour and should travel; the `run` finding is
  the one most likely to differ where a full Studio *is* installed, and it was only ever tested
  in the direction that matters (no Studio → it still works).

- **The guard isolation was probed on a folder source**, not a queue. A queue-backed
  `GetTransactionData` yields through `Get Transaction Item` against
  `in_Config("OrchestratorQueueName")`, and reaching an empty queue is an authenticated
  Orchestrator read — so for a queue project the isolation test needs either a mocked yield or
  the tenant, and **which, is not established**. Non-queue projects are covered as written.

## [Unreleased] — v0.2.3

**Merged to `main` on 2026-11-05 via PR #5, not tagged.** Branched from `main` at `339b2b9`;
eight commits, merged with a merge commit rather than squashed, because the commit messages carry
the evidence for each finding. CI green on all six jobs on the PR before merge. `npx skills
update` now pulls this.

> **Merged with four items still open**, all recorded below or in the files themselves rather
> than carried as unstated risk: the Finnova/Avaloq instance-identity exposure and its proposed
> guard (*Known open*), `--file` + `--folder` still unverified, the nested-card gap in
> `card-instance-unbound`'s scoping, and every run finding resting on **one project**.

Reported defects from a real run, all of the same shape: **a step with no symptom**. Nothing
downstream fails, so the step survives the gate and is found by a person — reading the tree, or in
the worst case watching their own screen.

| | Reported | Why it survived |
|---|---|---|
| after stage 2 | the `REFramework-Dispatcher-Base` copy stayed under the template's own folder name | the project compiles, packs, publishes and runs under it — and the prompt sent the agent to `templates/README.md` for the checklist, which the fetch never delivers |
| after stage 4–5 | leaf workflows in `Web_Nav_System/` not named for the application | the convention derives the prefix from the folder, so it was never written down as a step, never checked, and a mis-named leaf passes every other gate |
| after stage 6 | the Performer **drove and closed the operator's browser window** | an Application Card attached by selector identifies the *application*, never the *instance*. Every gate was green — L1, L2, L2b, L3, and a `Successful` L4-local run of 1 transaction of 1. Nothing in the toolchain looks at *which* window |
| after stage 7 | `UiRobot execute` **exited `0` with stdout `{}` on a failed transaction** | the exit status carries no outcome at all — it is identical on a passing run. Nothing failed, so nothing was reported |
| after stage 5 | `build` and `pack` **passed with 14 missing assembly references** | the Object Repository linker injects them without declaring them, and `validate`/`build`/`pack` all accept it. Only `validate-project` caught it — L1 catching an L2b failure, for real |

### Added

- **Instance identity: *Carrying the application instance between workflows*** in
  `standards/references/wiring-the-framework.md`. `<App>-Open` publishes the application's
  `UiElement` as `OutUiElement`, `Main.xaml` holds it, every downstream Application Card binds
  `InUiElement`, and both shutdown workflows close **that** instance under an `IsNot Nothing`
  guard. Carries the per-role `OpenMode`/`CloseMode` table, why `CloseMode="IfOpenedByAppBrowser"`
  does *not* work across a workflow split, why a PID is not available and not the right turn, and
  the one check that catches this directly — a window the automation has no business touching,
  open during the first run and still open afterwards.

  The collision is structural: REFramework splits work across workflows, and the modern
  Application Card is a scope that cannot span them. The skills covered the parts and never joined
  them — `web` said "never `KillProcess chrome`", the official guide said "one card per attached
  instance", and neither said how a card in workflow B attaches to the instance workflow A opened.
- **`card-instance-unbound`** validate-project rule (warning). An Application Card in an
  `<App>_System/` workflow with neither `InUiElement` nor `OutUiElement`. The carve-out is the
  precision: exactly one card per application legitimately has no `InUiElement` — the one that
  opens it, identifiable because it declares `OutUiElement` to hand the instance on. Deliberately
  **not** gated on the workflow declaring arguments, unlike its two neighbours: a `_System`
  workflow with a card and no arguments has nothing to bind, which is the worst case rather than
  an exempt one.
- **Fixtures `bad` / `bad-explicit-null` / `good` / `good-opener`.** `good-opener` covers the
  carve-out as its own case — folded into `good`, the assertion would pass on the `InUiElement`
  branch alone while a broken carve-out reported every opening card in the estate.
  `bad-explicit-null` covers **Studio's own serialisation**: an unset argument is written
  explicitly, so a round-tripped card carries `InUiElement="{x:Null}"` and keying on the
  attribute's *presence* carves out exactly the cards that most need reporting. The rule matches
  the **value**. 35 rules, 74 assertions.

  That defect was in the first draft and the fixtures did not catch it — all of them were
  hand-written in a form Studio does not emit. It was caught by **running the rule against the
  real project it came from**: 5 of 7 unbound cards reported, `Google-Browser_Kill.xaml` and
  `Google-Results_Verify.xaml` missed, the latter being the file that threw in both failed runs.
  Now 7 of 7 on the pre-fix package and 0 on the fixed one. `tests/README.md` records it as the
  third entry under *Fixtures are not a substitute for a real project*, and that a packed
  `.nupkg` is a usable stand-in when the project folder is gone.

  **`presence` was then found wrong a second time, in the property-element branch**, plus a
  second hole beside it: that search was **file-scoped**, so one correctly bound card carved out
  every card in the same file. Each card now gets a disjoint region, and the element's *content*
  is tested rather than its presence. Both are fixtured (`bad-property-element-null`,
  `bad-second-card-unbound`, `good-property-element`) and both were confirmed to **fail against
  the previous rule** before the fix landed. 35 rules, 77 assertions. Still not covered, and
  recorded rather than implied: a card nested inside another card's `Body`.
- **The instance-element contract in `project-layout.md`'s `_System` contract and the
  `REFramework-Dispatcher-Base` README**, both stated **conditionally** — *"where the application
  is driven through an Application Card"*. Four arguments, one table, and the `IsNot Nothing`
  guard on the shutdown pair. **Not added to the Finnova/Avaloq Performer READMEs**: see
  *Known open*.
- **`end-to-end-run.md` records what actually ran, with the one-project bound stated first.**
  `DEMO-UC01.GoogleSearchHelloWorld 1.0.0`, run by **UiRobot 24.10.25** (7 runs, 2026-11-04) and
  **UiRobot 26.0.204.0** (2 runs, 2026-11-05). Its UI Automation pin — **`[26.10.4]`** for both
  `UiPath.UIAutomation.Activities.Runtime` and `.CLI` — is **confirmed from the `.nupkg`'s own
  `project.json`**, not from the machine, which matters because it is also the assembly the
  `NApplicationCard` property names were read out of: the thing that ran and the thing that was
  inspected are the same version.

  Two caveats recorded with it rather than under it: **one project only** — one transaction type,
  one browser, no asset, no queue, no `--folder` — so nothing below is estate-wide until a second
  project reproduces it; and **a robot older than its package ran it anyway**, UiRobot 24.10.25
  executing a UIA 26.10.4 package across 7 runs, which is one counter-observation against Part 2
  prerequisite 1 and not a licence to skip that check.
- **`report-execution-log.ps1`** (`project-scaffolding/scripts/`) and **Step 2b** documenting it.
  A **reporter**, not a gate: `-Mark` records the daily log's byte length, `-Offset <mark>` reads
  only what the run appended, and it prints the process and job id(s), the per-transaction status
  table and every Warn/Error **in full** — the *"closest matches found"* list is the part that
  says which window the robot actually hit.

  It states what it cannot do: **an offset bounds the slice in time, not by author**, so if
  another robot or a Studio debug ran in the same window its lines are in the slice too. The
  script prints every job id it found and says so explicitly above one. Exit code is non-zero
  **only on a faulted transaction**, as a CI convenience — and the limitation is written down
  rather than left to be discovered: a run that died *before* reaching a transaction exits 0,
  which is why the (then empty) transaction table is printed first.

  **Verified on real runs, 2026-11-05**, all seven cases in Step 2b — including the decisive one,
  a second run read from the first run's end offset returning **only the second run's job id**,
  and the faulted path against the 2026-11-04 log returning **exit 1** with both
  `ApplicationException`s and the multi-job caveat.
- **`end-to-end-run.md` Step 2a — *The exit code is not the outcome, read the log***, and the same
  finding in `evidence-ladder.md`. `UiRobot execute` returned exit `0` with stdout `{}` on both
  failed runs, identically to the five passing ones; **L4-local reads
  `%LOCALAPPDATA%\UiPath\Logs\<yyyy-MM-dd>_Execution.log`, never `$LASTEXITCODE` and never
  stdout.** Carries the seven-run table, the three `Error` lines a failed transaction leaves, the
  three log fields worth scripting against (`"level":"Error"`, `logF_TransactionStatus`,
  `logF_TransactionNumber`), and the two closing lines that make a failed run read like a clean
  finish. `AGENTS.md`'s ladder gains the one-line form.
- **The Object Repository linker is recorded as a confirmed cause of
  `xmlns-assembly-unreferenced`** in `silent-failure-traps.md`, with the mechanism: linking
  materialises the Application Card's `OCREngine` delegate, whose signature is in `System.Drawing`,
  so `sd:` (`System.Drawing.Common`) and `sd1:` (`System.Drawing.Primitives`) appear in every
  card-bearing workflow and **neither is added to `ReferencesForImplementation`**. 14 findings over
  7 linked workflows on the Google project. Also in `troubleshooting.md` as its own row — keyed on
  *"no symptom at all"*, which is how it presents — and in the rule's fixture `notes.md`.
- **`validate-project` re-run after linking, as the end of the capture flow.** The `web` skill's
  loop now reads *place and name → capture → link → re-run `validate-project` → fix → author*, and
  `uc-delivery`'s stage 4–5 loop gains the same step. Linking is a **code-generation** step: it
  rewrites a file that was already validated, so a clean L1 from before the link says nothing
  about the file after it.

- **`project-folder-not-renamed`** validate-project rule (**error**). The project folder is still
  `REFramework-Dispatcher-Base` / `-Performer-Finnova` / `-Performer-Avaloq`. Same family as
  `template-default-left`: an un-instantiated artefact must not pass for a finished one. Also
  blocks the next fetch into the same parent directory, which refuses to overwrite by design.
- **`folder-name-mismatch`** validate-project rule (warning), **split out of
  `name-no-whitespace`**, which used to report it. A stale *folder* name reported under a rule
  about *whitespace* reads as cosmetic — which is how it survives a stage gate.
- **`leaf-name-prefix`** validate-project rule (warning). A workflow under `<App>_System/` not
  named `<App>-…` / `<App>_…`. The prefix is derivable from the path, so this is mechanical
  rather than a judgement call. Case-insensitive, either separator, declared mocks carved out
  (the `leaf-body-stub` calibration lesson), leading `_` stripped rather than excused.
- **Fixtures for all three**, bad and good. 34 rules, 70 assertions; `-TemplateMode` treats the
  two folder rules as expected, so `templates/` stays green.
- **`naming-conventions.md`** — *The prefix is derived from the folder — strip `_System`* (a
  folder → prefix → example table, `Web_Nav_System/` included; it had no row before), and
  *Rename the fetched template folder — the name lands in three places*.

### Changed

- **Stage 2's prompt** now names the rename explicitly (`git mv`, then `project.json → name` and
  `project.uiproj → Name`) and points the checklist at `instantiating-templates.md` **in the
  `project-scaffolding` skill** instead of `templates/README.md`, which `npx skills add` and the
  fetch script both leave out of a project. The stale path had already been fixed inside the
  skill; the README prompt still carried it.
- **Stage 4–5's loop gains a first step: place and name.** `place and name → capture → author →
  run once → pack → ledger row → commit`. Naming after the fact is not a tidy-up — once a
  workflow is wired, every rename also costs an edit to each `Invoke Workflow File` pointing at
  it, which is why a wrong name is never fixed later (and why the estate still carries five
  production workflows under a `_` that means *scratchpad*).
- **`Web_Nav_System/` is documented as one specific surface** — the browser embedded inside the
  Avaloq Smart Client — **not "the browser folder"**. Four browser surfaces, four folders; a new
  portal gets its own. Stated in `standards/SKILL.md`, `where-does-it-go.md` and the `web` skill,
  which previously carried no folder or naming guidance at all.
- The `web` skill gains *Where the captured work lands, and what it is called*; the leaf ledger
  states that the `Workflow` column is the conformant name and that the row is the last
  comfortable moment to rename; `fetch-template.ps1` / `.sh` print the rename as step 0.
- `File_System/Tracelog_Append.xaml` is now labelled a **deviation** in the examples table rather
  than sitting among the conformant names unmarked.
- **`end-to-end-run.md`'s *"documented, not run"* is replaced by what the runs established.** Part
  1 of that file was a plan read off `--help`; seven real runs on 2026-11-04 walked it. The
  PowerShell `--input` quoting the file carried — `'{\"in_ENV\" : \"TST\"}'`, transcribed from the
  tool's own example — **could not have worked**: it fails with exit `-1` and *"Invalid property
  identifier character: \\."*. The working form is `'{"in_ENV":"TST"}'`. The `bash` form is marked
  still-unverified rather than quietly corrected alongside it.
- **`--file` + `--folder` stays UNVERIFIED, and the file now says why the seven runs did not
  settle it**: none of them passed `--folder`, because the project under test declares no asset
  and there was nothing for a folder to resolve. A run without `--folder` is therefore **not** an
  L4-local claim under the file's own definition — stated, so the rung is not borrowed.
- **"`pack` is the last compile-time gate" is corrected to "no rung is a superset of the
  others".** `AGENTS.md`, `evidence-ladder.md` and `project-scaffolding/SKILL.md` all said a
  missing assembly reference *fails at `pack`*. It did, once; on 2026-11-04 `build` and `pack`
  both reported Success with 14 of them and **L1 was the only rung that fired**. Both
  observations are kept — treat `pack` as able to catch it and not guaranteed to, which is the
  argument for the static rule rather than against it.
- **Wording that implied L1 runs only before authoring is fixed** in `AGENTS.md`,
  `evidence-ladder.md`, `project-scaffolding/SKILL.md`, the `web` skill and `uc-delivery`. L1 is
  static, cheap and re-runnable; it belongs **after** anything that rewrites a `.xaml` nobody
  typed — after a link, and after a template fetch.

### Known open

- **Finnova and Avaloq have the same instance-identity exposure and no mechanism to fix it.**
  Their activities address a window by **title**, composing a `wnd` selector, and expose no
  instance handle — `ui:UiElement` appears in their signatures only as table child-collections,
  never as a window or session. **An operator's window of the same title is therefore
  addressable**, and the instance-element contract cannot be stated for them. The two Performer
  template READMEs deliberately say nothing about it.

  What the libraries do on shutdown is now **documented from the library sources** rather than
  assumed, in `systems/finnova-system.md` and `systems/avaloq-system.md`, *Shutdown*. Both
  branch on the `isRemoteApp` environment variable:

  | | Local install | Citrix |
  |---|---|---|
  | **Finnova `Activities/Stop`** | PowerShell `TASKKILL /F /T /FI 'USERNAME eq <user>' /FI 'WindowTitle ne Administrator:  BOAL' /IM javaw.exe` — force-kill **by image name**, every `javaw.exe` of that user | `CloseWindow` on a hardcoded `title='*JURE*'` wildcard selector |
  | **Avaloq `Stop`** | `KillProcess ProcessName="SmartClient" AppliesTo=OnlyCurrentUser` — **by process name**, current user | `CloseWindow` guarded by `Exists` |

  `Finnova Activities/Stop BOAL` is PID-based, but resolves the PID from a CIM query **by
  pattern**. `Finnova Activities/Close All Window` takes **no arguments at all**.

  So the estate's own *never close by process name* rule **cannot be honoured through either
  library**, and the `USERNAME` / `OnlyCurrentUser` filter is not protection on an attended
  runner where the robot *is* the operator's account. Recorded as a known, unmitigated exposure
  rather than worked around with a hand-written selector, which is itself a review finding.

  Verified 2026-11-05 against library sources at Finnova `projectVersion 2026.1.0` and Avaloq
  `2025.9.1` — the versions `templates/` pins. Re-check on the next bump; it is a diff.

### Proposed, not implemented — awaiting a decision

- **A handle-free guard for Finnova/Avaloq: `InitAllApplications` refuses to start if a window of
  that application is already open.** It inverts the problem — instead of trying to identify
  which window is the robot's at shutdown, it guarantees there is only ever one. Sketch:

  ```vb
  ' Framework/InitAllApplications.xaml, before launching the client
  ' Finnova: Close Window exposes Exists without closing anything when the selector misses,
  ' but a dedicated Element Exists on the composed wnd selector is the honest probe.
  If <a window matching the application's selector already exists> Then
      Throw New ApplicationException(
          "A <App> window is already open on this machine. This run will not start: the " &
          "library closes by process name and cannot tell its own session from yours. " &
          "Close it, or run on a robot with no interactive user.")
  ```

  **Not built, and three things need deciding first:**

  1. **It is a refusal, and refusals have an owner.** On an attended runner with a person's own
     client open, every run fails until they close it. That may be exactly right, or unusable,
     depending on whether these processes are meant to run attended at all — which the SDDs do
     not say.
  2. **It does not fit the unattended case it is least needed for.** On a dedicated unattended
     robot there is no operator window, so the guard only ever costs a startup probe.
     Config-gated (`<App>_System_Refuse_If_Open`) is the obvious shape, and a config switch that
     defaults to *off* protects nobody.
  3. **The probe itself must not be a raw selector**, or the fix trades one review finding for
     another. Whether `Close Window`'s `Exists` out-argument can be used as a pure probe —
     without its `CloseWindow` firing — has **not been verified** against the library.

  Recommendation: decide (1) first. If these are unattended-only, the guard is cheap insurance;
  if attended runs are real, the guard is the wrong tool and the exposure needs naming in the
  SDD instead.
- **A script that exits non-zero when the log shows a faulted transaction** — the natural
  follow-on from Step 2a, since the whole point is that no existing exit code does this.
  `scripts/check-execution-log.ps1`, reading `"level":"Error"` and `logF_TransactionStatus` out of
  the day's `_Execution.log` for one `jobId`. **Shape proposed, not written.** Two things have to
  be decided first, and both can make it worse than nothing: how it identifies *this* run's job in
  a shared daily log (the `jobId` is in the log but not in `UiRobot`'s stdout, which is `{}`), and
  whether a wrapper that exits non-zero re-creates the habit Step 2a exists to break — trusting an
  exit code instead of reading the log.

## [Unreleased] — v0.2.2

**Merged to `main` on 2026-11-04 via PR #4, not tagged.** Branched from `main` (which was
content-identical to `chore/post-release-0.2.1` — the diff was empty). CI green on all six jobs
on the PR before merge.

> **Merged with three follow-up items still open**, at Ramesh's explicit decision after the
> release consequence was stated: the `designOptions.modernBehavior` comparison and proposal,
> `leaf-body-stub` calibration against the Lanes and Google projects, and two further *Known
> open* entries. Tracking continues against `main`.
>
> **No tag was cut.** A UC project that needs to stay still cannot pin this release by tag —
> `owner/repo#v0.2.2` does not exist. Cut one, or pin a branch, before telling anyone to pin it.

A correctness release. Most of it comes from two real runs — a Lanes capture and a Google
search demo — that each produced a project passing every check while doing nothing.

**Evidence level per item.** `verified` = a command was run and its output is in the commit.
`documented` = confirmed against the official co-versioned docs, not run. `unverified` = stated
as such, in the file itself.

| # | Change | Evidence |
|---|---|---|
| 1 | Capture under the role the robot runs as | verified (lint) · the Owner-session finding is from the Lanes run |
| 2 | The 2–3 screen boundary is a commit, not a stop | verified (lint; `grep` before/after) |
| 3 | Stages 4 and 5 merged into one per-workflow loop; leaf ledger | verified (lint) |
| 4 | `leaf-body-stub` rule; three StrictMode crashes fixed | verified (probe, both severities, plus a no-false-positive case) |
| 5 | `web` CLI claims re-verified; command table replaced | documented (official UIA package docs 26.10.4, quoted with file and line) |
| 6 | Stage 3 prompt names `KillAllProcesses` | verified (all seven matched against the prompt text) |
| 7 | `rpa-legacy` section trimmed to one line | verified (lint) |
| 8 | Skills made self-contained; install-simulation lint | verified (73 findings → 0, plus a negative control) |
| 9 | Data hygiene | verified (residual scan = 0 across 7 categories, plus a negative control) |
| 10 | A bad/good fixture per `validate-project` rule | verified (62/62, plus two negative controls) |
| — | .NET SDK 8.0 prerequisite; official installer documented | documented (official install page + `uipath-rpa` skill) · the installer itself was **not run** |
| — | Official `uipath-rpa` skill checked by preflight; ask-first before touching the tenant | verified (6 copies found, a real co-version drift surfaced; `npx skills add --help` and a read-only `--list`) |
| — | **L4-local** — pack, then run the package on the local UiRobot in a folder | documented (every `UiRobot` flag read from `--help`; `UiRobot version` run) · the **run itself was not executed** — no robot here is bound to a folder |

### Added

- **`leaf-body-stub`** validate-project rule — a leaf workflow whose body contains no activity
  that does the step. The four leaf-contract rules all check the *signature*, so a file can
  satisfy every one of them and still be a `Log Message` in a `Sequence`. A Framework correctly
  wired to workflows like that reads its transactions, dispatches them, marks them Successful
  and performs **no work** — while passing `validate`, `build`, `analyze`, `pack`, Studio's
  Error List, and a real Orchestrator job with a non-zero transaction count. Warning
  mid-build; **error** under the new `-UatReadiness` / `--uat-readiness` switch.
- **`tests/`** — a bad/good fixture per validate-project rule, with CI asserting **both**
  directions (`bad` must fire, `good` must be silent) and a coverage check that fails when a
  rule has no fixture. 31 rules, 62 assertions. CI previously checked only that `templates/`
  produces zero findings, which proves a rule does not false-positive and nothing about whether
  it still works.
- **`infra-identity-value`** skill-lint rule — real IPs, e-mail addresses and customer
  identifiers inside skills, as errors. Not secrets, which is why they were written down and why
  nothing flagged them.
- **`install-simulation`** skill-lint rule — each skill is copied **alone** to a temp directory,
  which is what `npx skills add --skill <name>` delivers, and every relative link and
  repo-level path mention is resolved there.
- **`standards/references/leaf-ledger.md`** — the `Documentation/Leaf_Ledger.md` template. Seven
  columns, each documented with the silent failure it catches. The capture-and-develop stage is
  gated on the whole ledger, not on the count of files that exist.
- **`project-scaffolding/references/instantiating-templates.md`** — the instantiation checklist,
  moved out of a file the fetch script never delivered.
- **The probe trap** in `web/SKILL.md` — a logged-in probe inside a card whose `TargetApp` is
  the sign-in screen, with `OpenMode = IfNotOpen`, can never fire.
- **.NET SDK 8.0** in the README prerequisites and as a `preflight` check, framed as a
  prerequisite of **`uip rpa`** rather than of capture, with the official installer, its skip
  switches, and a restricted-network section.
- **`L4-local` — a sixth rung on the evidence ladder.** `pack`, then run **the packed package**
  with the UiRobot on this machine, pointed at an Orchestrator folder so the credential asset
  resolves. **No `uip login`, nothing changed in the tenant**, so it is the default end-to-end
  run and the Orchestrator job becomes a second, ask-first step. Quoted with its folder —
  `L4-local (folder: Modern/RAP-Demo)`. `UiRobot execute` **does** have a `--folder` option;
  every flag was read from `UiRobot help execute` rather than guessed. `end-to-end-run.md` is
  restructured around it: Part 0 (ask four facts once) → Part 1 (L4-local) → Part 2 (robot
  prerequisites — the part L4-local cannot reach) → Part 3 (the Orchestrator job, ask-first) →
  Part 4 (the acceptance table, which now applies at both levels).
- **Preflight checks the official `uipath-rpa` skill**, agent-aware, in every known install
  location — and compares each copy's `targetCli` against the installed host. It does **not**
  install it: that is an ask-first action.
- **An ask-first rule for the tenant**, in `AGENTS.md`, `uc-delivery` and the README
  Working-rules block. The line is *not* read-versus-write: a read still signs in, under
  whoever's identity the local token holds, and lands in the audit log under their name — so
  `uip or folders list` is on the ask list. New `preflight -SkipFeedCheck` /
  `--skip-feed-check`, because the library-feed check runs `uip rpa restore`, which against an
  Orchestrator-hosted feed is an authenticated read.

### Changed

- **Stages 4 and 5 are one loop**, per workflow: capture → author → run once → pack → ledger
  row → commit → next. Separating them is what let a project *with a live session* ship
  `TODO_SELECTOR` placeholders and no capture at all.
- **`web/SKILL.md` no longer carries a `uip rpa uia` command table.** All four claims from the
  Lanes run were checked against the official docs; one of them is why the table is gone:
  *"Never manually call internal selector-building `uip rpa uia` CLIs. Direct calls bypass
  improvement and OR registration, leaving fragile unregistered selectors."* The old table
  listed exactly that set. The discipline rules stayed; the command names are now the package's
  to own.
- **Skills are self-contained.** The moved checklist above was a real bug — `fetch-template.*`
  sparse-checks-out `templates/<name>/` only, so the one artefact telling you how to finish
  instantiating a template was the one artefact it could not deliver. Provenance mentions are
  now labelled for the reader, and the templates' own delivered `README.md`/`.gitignore` files
  no longer hard-code `.claude/skills/…` paths that resolve to nothing in a project.
- **Data hygiene.** Infrastructure and identity values in the skills are replaced by their
  config **key** and Orchestrator **asset name**. Asset names and config keys stay — they are
  identifiers you must name to wire anything up.
- **`preflight` no longer warns at a signed-in machine.** `uip login status` reports
  `"Logged in"`; the check accepted only `Success`/`Authenticated`, so the L4 readiness checks
  were unreachable on exactly the machines that could run them.
- **Stage 3 is "wired, gate open"** until the 0-transaction guard has been *observed firing*.
  That needs a run, and a run needs the Orchestrator asset.

### Fixed

- **`leaf-body-stub` reported declared mocks; `unresolved-mock` reported none at all.** Both
  found by running the checker on a real Windows project (UC252) rather than on fixtures, and
  both are the same underlying mistake — treating the `[MOCK]` *string* as the only way a mock
  is declared.

  | | Before | After |
  |---|---|---|
  | `leaf-body-stub` | **7** findings — 6 under `Mock_System/`, 1 real | **1** |
  | `unresolved-mock` | **0** | **26** |

  A workflow under `Mock*/` or named `Mock-*` / `Mock_*` is a **declared** mock: doing nothing
  is its job. Reporting six of them as accidental stubs is how a rule gets blanket-suppressed —
  and that suppression would have hidden the one true positive beside them
  (`Bottomline_System/Bottomline_Logout.xaml`, a logout whose body is a `Comment` and a
  `Log Message`). So `leaf-body-stub` now carves declared mocks out, and `unresolved-mock` now
  recognises them — that project has 22 of them and **not one** carries the `[MOCK]` string, so
  the marker-only rule was blind to the whole layer and `mocking.md`'s *"a mocked run reaches L3
  at most"* cap applied to nothing. `mocking.md` now says a folder name is not a substitute for
  the marker.

  The fixture suite could not have caught either: every fixture was written by the same person
  as the rule. `tests/README.md` now says so, under *Fixtures are not a substitute for a real
  project*.
- **Three StrictMode crashes in `validate-project.ps1`**, each of which aborted the entire run
  and reported **no findings at all** rather than failing loudly: a `project.json` without
  `runtimeOptions`, without `dependencies`, and with an empty `"dependencies": {}`. Dot-access
  to an absent property throws under StrictMode *even inside* `if ($proj.dependencies)`, so the
  existing guard did not guard. Nothing in the estate omits those keys, which is why it went
  unnoticed until a minimal fixture existed.

### Counts and claims that changed

Every one of these was asserted somewhere in the repo or the brief and is wrong:

| Claimed | Actual | How |
|---|---|---|
| `validate-project` has **42 rules** | **31** distinct rule ids (30 before `leaf-body-stub`) | 42 is the number of `Add-Finding` **call sites**, in a 42,321-byte script |
| (my own interim count) **29** rules | 31 | 29 missed `run-output-clean`, emitted as `Add-Finding $sev` rather than a literal severity |
| **56** repo-level path mentions inside skills | **69** | `grep -raoE` over `.claude/skills`, before any change |
| *"README stage 4 and `capture-troubleshooting.md` §3 say 2–3 screens per run, then stop"* | **one** place, not two | README said "2–3 screens per run" with no stop instruction |
| `solution-tool` / `tasks-tool` / `platform-tool` at **1.201.0, needs update** | all **1.204.0, ok**; `resource-tool` gone from `tools list` | `uip tools list`, 2026-11-03 — eight days after the recorded snapshot |
| `web/SKILL.md`: both UIA packages **"must"** be 26.10.4, no source | the official **minimum** is `UiPath.UIAutomation.Activities` **≥ 26.10.2**, and `UiPath.UIAutomation.CLI` is not named in the official docs at all | the estate's 26.10.4 pin is now presented as a stricter *local* standard, beside the official minimum |
| *"absolute native Windows paths"* for the UIA CLI | absolute and native-host, but **forward-slash** — `C:/…`, never `/c/…`, `/mnt/c/…` or relative | official `uia-configure-target/SKILL.md` line 16 |
| `studio-checkpoints.md`: *"run `Main.xaml` on TST **(L4)**"* | **L3 evidence.** A Studio Debug run executes the project *sources* in your own session, which the ladder has always called L3 | the heading contradicted the ladder in the same repo; retitled |
| The official skill is co-versioned with the CLI, so one copy is as good as another | **three copies, two versions.** `~/.uipath/.skills` at skills `1.204.1` / `targetCli ^1.204.0`; the Claude Code plugin marketplace **and** cache at `1.201.0` / `^1.201.0`; host `1.204.0` | Claude Code loads the **plugin** copy, so the agent reading those docs was a minor version behind the tool it documented. `preflight` now warns on it |

### Known open

- **The data-hygiene redaction is forward-only.** The removed values remain in git history and
  in any clone or `npx skills add` taken before this branch; `git log -S` on one of them returns
  a commit. Whether to rewrite history or rotate anything is a decision for Ramesh, not
  something to do silently.
- **The stage-5 prompt deviates from the brief by one phrase.** The supplied text said *"a
  target that fails the `evaluate` gate"*; it now reads *"the registration gate"*, because the
  official docs forbid calling that CLI by hand. The discipline is unchanged. Flagged for
  Ramesh to confirm.
- **Nothing above L1 was reached.** No `uip rpa validate`/`build`/`pack`, no Studio Error List,
  no robot, no Orchestrator job, **and no L4-local run**. See the per-item evidence table.
- **The two `UiRobot` facts the L4-local default rests on are unverified**, and
  `end-to-end-run.md` says so in its own table: that `--file` works **together with**
  `--folder` (every official example pairs `--folder` with `--package-id`), and that `--folder`
  is what resolves the credential asset for a `--file` run. No robot here is bound to a folder.
  **Run Part 1 once against a real folder and correct those two rows first** — a documented
  fallback via `installprocess` + `--package-id` is recorded in case they are wrong.
- **The Claude Code plugin copy of the official skill is a minor version behind the CLI**
  (`1.201.0` against host `1.204.0`). Updating it is the plugin route's business and is
  ask-first; `preflight` warns until someone does.
- **Two branches of existing rules have no fixture**, and `tests/README.md` says so:
  `object-repository-not-shared`'s git-ignored branch (fixtures live outside a repository, so
  `git check-ignore` cannot be asked) and both `secret-argument-string` carve-outs.
- **No internal-FQDN lint pattern.** An allowlist of public documentation hosts would need
  maintaining and would go stale; the one instance found was redacted by hand, and a future one
  is not caught.
- **A public infrastructure IP on a line with no host-ish word is not caught** by
  `infra-identity-value`. A dotted quad is textually indistinguishable from a four-part version
  string, and this repo has 16 of those.
- **The official UiPath CLI installer was not run**, so "needs administrator rights" is flagged
  as the likely case to confirm rather than as fact — the official install page does not state
  an elevation requirement.
- ~~**`leaf-body-stub` has no modern-project calibration.**~~ **Closed** — calibrated against
  UC252 (a real Windows project, 85 workflows, 63 leaf) on 2026-11-04, which found two defects
  and fixed both. See *Fixed* above. Still worth a second real project before promoting the rule
  to error outside stage 8.
- Everything under *Waiting on Ramesh* is untouched: the analyzer rule file, Dispatcher/Performer
  naming, Avaloq template pins, capture pin vs template pin, the worked example, whether Test
  Manager exists on the Suite, and the first real L4 run.

## [Unreleased] — v0.2.1 draft

Not tagged. Branch `chore/post-release-0.2.1`, PR #3.

### Added

- **Platform stated: Automation Suite, not Automation Cloud.** The skills never said which
  platform this estate runs on, so an agent had no way to know and would default to Cloud
  assumptions. `decisions.md` §0, plus an **Environment** block template in `uc-delivery` for
  each project's own `AGENTS.md` (platform, Orchestrator host, tenant, folder path, robot machine
  and Windows account, package feed, TST vs production) — **non-secret facts only**.
- **`standards/references/end-to-end-run.md`** — the L4 procedure: robot prerequisites, pack →
  publish → confirm the folder → start the job → read state, logs and queue results, and the
  **SDD acceptance table**. Five of the six robot prerequisites are marked **unverified from a
  developer machine** rather than presented as checks.
- **`standards/references/mocking.md`** — mark a stand-in `[MOCK]` in both the DisplayName and
  the annotation; what may and may not be mocked; a mocked run reaches **L3 at most**.
- **Wiring-review table** in `wiring-the-framework.md` — where to look and what wrong looks like,
  per Framework file, plus the two cross-file counts no single file reveals.
- **`config-key-undefined`** validate-project rule (error) — a workflow reading a config key no
  sheet defines gets `Nothing` and continues with an empty value.
- **`unresolved-mock`** validate-project rule (warning).
- **`preflight -FolderPath`** — the scriptable part of L4 readiness (folder, process, assets,
  queue), with the robot-side prerequisites reported as `SKIP`.
- **README lifecycle stage 7b — end-to-end run in the Orchestrator folder.**
- **How the client secret is supplied**, in `end-to-end-run.md` and `decisions.md`: by
  environment-variable reference only (`--client-secret env.UIPATH_CLIENT_SECRET`), never inline,
  never in a file, never pasted into a chat. An agent must not ask for it or accept it if offered.

### Changed

- **Reverted the leaf-contract rule tuning, and documented why.** The three sample projects
  (UC39, UC81, TKB-UC11) are **`targetFramework: Legacy`**, `modernBehavior: false`, Studio
  20.10–21.10 — verified from `project.json`. They are evidence, not conformance targets, so
  tuning rules to lower their finding counts was the wrong move and is undone.

  `validate-project` on a Legacy sample is now documented as **informational only**, and
  "never tune a rule to lower their counts" is written into `README.md`. Calibration is against
  modern projects: the three templates report **zero** leaf-contract findings; the Lanes project
  (Windows/modern) reports 6 + 6 + 2, which are the defects the original review identified.

  Two of the three reverted carve-outs would have suppressed genuine findings on Lanes.

- **Evidence ladder gains L2b (pack) and L4 is redefined.** `validate` and `build` are not the
  last compile-time gate — a missing assembly reference and `ST-SEC-008` pass both and fail at
  `pack`. L4 is now a **real job in the Orchestrator folder, on a robot**, with job state, logs
  and the SDD acceptance table; a local `uip rpa run` is **L3 evidence**, and a **mocked** run is
  L3 at most. Propagated to all five places that state the ladder and both Working-rules blocks.
- **`uc-delivery` explains the preflight result states**, because `SKIP` was being read as a
  pass. A `SKIP` is *not checked at all* and is an open item a person must verify; "0 blocking"
  does not mean the environment is good.

### Fixed

- **Re-ran every "0 findings" claim binary-safely.** Method: `grep -a` (or structured
  `--output json`) plus the exit code, on all seven real projects and the three templates.
  Plain `grep` suppresses matches when it decides a stream is binary, which non-ASCII project
  names trigger.

  | Claim | Re-measured | Verdict |
  |---|---|---|
  | UC39 reports **zero** leaf-contract findings | 47 before tuning, 23 after | **Was false** — already corrected |
  | **0** `secret-argument-string` anywhere | **1 on Lanes** — `Lanes-SignIn.xaml` declares `in_Password` as `String` | **Was overstated.** The sweep covered only the three Legacy samples and was generalised to "anywhere". The finding is a **true positive** — the exact defect the original review raised |
  | `config-key-undefined` 0 on all real projects | 0 on all seven | Holds |
  | `unresolved-mock` 0 on all real projects | 0 on all seven | Holds |
  | `object-repository-not-shared` silent on templates and reference projects | 0 on all six | Holds |
  | Templates 0 leaf-contract findings | 0/0/0 on all three | Holds |
  | Analyzer: 0 findings with `Default`, 1 with TAU | unchanged | Holds — was measured with `--output-filter`, not `grep` |

  The binary-safe counting rule is now in `AGENTS.md` → *Working agreement for long runs*.

Two defects shipped in v0.2.0, both in `preflight.ps1`, both found by testing rather than review:

- **`$deps.'UiPath.UIAutomation.CLI'` threw under `Set-StrictMode`** on any project without that
  dependency — which is most of them. Absent properties throw rather than returning `$null`; now
  read via `PSObject.Properties`.
- **The capture-pin check keyed on `Activities`**, so the Dispatcher template (Activities
  `23.10.13`, no CLI, never captures selectors) reported a **blocking** failure. `uip rpa uia`
  needs the CLI package, so the skip now keys on that.

And one in the CI added in v0.2.0:

- **The workbooks job compared with `git status --porcelain`**, which is line-ending-sensitive;
  the generator writes the platform newline, so on a Linux runner it reported three
  `config-contents.md` files as modified while `git diff` printed **nothing**. Both of the
  workflow's first two runs failed this way. Now `git diff --exit-code --ignore-cr-at-eol`.

### Still open — unchanged from v0.2.0, awaiting a decision

The analyzer rule file, the Avaloq dependency pins, capture-pin-vs-template-pin, and the worked
example are deliberately untouched. See *Known open* below.

### Upgrading from v0.1.x

1. Run `validate-project` — new rules mean new findings on a project that was clean before.
2. If `object-repository-not-shared` fires, remove `.objects/` from the **project's own**
   `.gitignore`; `npx skills update` cannot do it for you.
3. **Before committing `.objects/`, scan the `.content` files for credentials, email addresses,
   customer numbers and tokens, and check `.images/` for screenshots of a logged-in session.**
   Descriptors are captured from a live application and record what was on screen. Re-capture
   against throwaway data rather than hand-editing. Full text: `README.md` → *Upgrading from
   v0.1.x*.

## [v0.2.0] - 2026-10-26

### Added

- **`uc-delivery` skill** — a front door. Runs preflight, drives the ten delivery stages with a
  check gate on each, asks the open decisions one at a time, pauses properly at human
  checkpoints, and routes to the skill that owns each piece. Install this one first.
- **Evidence ladder (L1–L4)** — `validate-project` PASS is L1 of 4, and a report must name the
  level and the command that proved it. In `project-scaffolding`, `README.md` and `AGENTS.md`.
- **Wiring stage** — `standards/references/wiring-the-framework.md`. Connecting the SDD's
  transactions to the Framework was an undocumented gap between "project scaffolded" and
  "workflows written", and skipping it produces a job that runs green on zero transactions.
- **Workflow Analyzer gate** — `standards/references/code-quality.md`, with the four ways a
  governance rule file is silently not applied. Required at Code Review and UAT.
- **Preflight** — `project-scaffolding/scripts/preflight.{ps1,sh}`. Read-only; a one-line fix
  per failure.
- **Skill lint** — `project-scaffolding/scripts/lint-skills.ps1`, plus GitHub Actions running
  it, `validate-project -TemplateMode`, `bash -n` on every shipped script, and a check that the
  template workbooks still regenerate.
- **Layman-facing references** in `standards`: `decisions.md` (options, consequences, a default
  marked *recommended, not decided*, and who confirms), `studio-checkpoints.md` (what only a
  person can do, and what to paste back), `troubleshooting.md` (symptom → cause → fix),
  `test-data.md` (ingesting a business test-data workbook).
- **CLI route for the REFramework skeleton** — `uip rpa init`, with the deltas the generated
  26.10.1 skeleton needs to match this estate.
- **`web/references/capture-troubleshooting.md`** — the 26.10.4 version precheck, the stale-URL
  fix after a client-side redirect, and the per-screen work-folder protocol.
- **Official UiPath skills** — stated precedence when both sets are installed.
- **`.gitattributes`** — `*.sh text eol=lf`, so a shipped script survives a Windows checkout.
- **`evals/trigger-prompts.md`** — ~10 trigger prompts per skill plus cross-cutting checks, run
  by hand before each release.

### Changed

- **`.objects/` is no longer git-ignored.** It holds the Object Repository — captured selectors
  are source. See *Fixed*.
- **Lifecycle is ten stages**, adding **Wire** and **Capture**; `README.md` prompts rewritten
  with one shared "Working rules" block instead of a claim that the rule was repeated in each.
- **Library activity references re-diffed** against the library sources (Finnova
  `projectVersion 2026.1.0`, Avaloq `2025.9.1`) at the argument level. The "outstanding work"
  caveat is replaced by the specific findings.
- **`pdd-sdd-scaffolding` scaffold shape** now requires the `_System` contract explicitly.
- `project-scaffolding/SKILL.md` slimmed, detail moved into `references/`.
- `web` description widened to any browser-based application, including single-page apps.

### Fixed

- **`.objects/` was git-ignored, losing captured selectors.** A real project had 134 files there
  and **zero tracked** — a clone got the workflows and resolved every target to nothing.
  Removed from all four `.gitignore` files; new `validate-project` rule
  `object-repository-not-shared` (error).
- **`--agent copilot` is not a valid CLI id** — it is `github-copilot`. The documented command
  failed outright.
- **67 hard-coded `.claude/skills/` paths across 31 files inside the skills.** The CLI installs
  into the agent's own folder, so these resolved to nothing for Copilot, Codex and OpenCode and
  cross-skill loading silently failed. Now zero, enforced by the lint.
- **`ConfitmMessage` was documented as a Finnova misspelling.** It does not exist in the Finnova
  library — it is Avaloq's.
- **`Idx` vs `idx` casing** was documented as `Idx` throughout; it is lowercase in all 12
  `Table/*` + `Tree/ExtractTree` workflows and capital in the 36 top-level ones.
- **`Table/Get Cell Attribute`** was documented with an `ExtractDataTable` argument it does not
  have, and without its real `Attribute` / `Value` pair.
- **Documented `uip rpa` commands that do not exist** in 1.204.0 (`run-file`,
  `get-analyzer-rules`, `search-templates`, `create-project`, `find-activities`,
  `get-default-activity-xaml`), and `analyze` flags that do not exist (`--result-path`,
  `--stop-on-rule-violation`).
- **CRLF shebangs.** Both `.sh` files committed as LF but checked out as `#!/usr/bin/env bash\r`,
  which names no interpreter on Linux, macOS, WSL or Git Bash.
- **`BC31424` recipe** added to `silent-failure-traps.md` — a compile error that
  `validate-project` and `uip rpa build` both reported as clean.

### Known open

Carried deliberately rather than guessed. Each is written up where it belongs.

- **Which analyzer rule file is canonical** (`../RuleConfigs/{TAU,RPA,Legacy}.json`), and whether
  a client-specific rule set may be committed here. `TAU.json` has a malformed entry
  (`{"RuleId": "false"}`); no `SC-` rule appears in the loaded set, so the 16 it enables are
  likely inert. Nothing is shipped until this is settled.
- **`uip rpa run` → "The workflow cannot be found"** — unsolved; three leads recorded in test
  order.
- **The Avaloq library declares higher dependency floors than the Avaloq template pins**
  (`24.10.8`/`24.10.17` vs `[24.10.7]`/`[24.10.10]`), so a restore resolves a conflict nobody
  asked for.
- **Capture pins vs template pins** — a captured project ends on `studioVersion 23.10.8.0` with
  UIA at `26.10.4`, diverging from `templates/`. Is that the intended steady state?
- **`.entities/`, `.project/`, `.templates/`** have not been re-checked the way `.objects/` was.
- **A worked end-to-end example** is not shipped; the demo material needs clearance first.
- **Applications with no library and no reference** (desktop, Java, SAP, Citrix) are out of scope
  until someone decides otherwise. Whether `uip rpa uia` captures desktop apps is unverified.
- **Who owns test execution** — this repo or `test-ai-skills`.
- **Is Test Manager available on this Automation Suite**, or are tests run only via
  `Tests/RunAllTests.xaml`? `uip rpa tm` exists in the CLI (*"Configure Test Manager for the
  project — server connection and default project"*), so the tooling assumes it may be there;
  nothing in this estate records whether the Automation Suite deployment includes it. The answer
  changes stage 6: either tests are authored and reported through Test Manager, or
  `RunAllTests.xaml` plus `Tests.xlsx` stays the only mechanism and `uip rpa tm` should not be
  suggested at all.
