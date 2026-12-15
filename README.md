# rpa-ai-skills

Central agent-skills repo for the UiPath RPA estate (Finnova, Avaloq and the systems around
them). UC projects do **not** carry their own copy of these skills — they pull the ones they
need from here.

- Skills live in [`.claude/skills/`](.claude/skills/).
- Slash commands live in [`commands/`](commands/) — one source, generated into all three agents.
- Project templates live in [`templates/`](templates/).
- [`AGENTS.md`](AGENTS.md) is the entry point for an agent working *in this repo*.

## Quick start for users

1. `npx skills add ramesh09laksh-boop/rpa-ai-skills --agent claude-code` — the guidance.
2. `pwsh -File .claude/skills/project-scaffolding/scripts/fetch-commands.ps1 -Agent claude-code`
   — the commands. `npx skills add` installs skills only, so this is a separate step.
3. Type **`/start`**. It shows the numbered stage list, asks one or two plain questions, and
   begins. `/start 3` jumps to a stage; `/start next` resumes.

## Prerequisites

| | Needed for | Check |
|---|---|---|
| **Node.js 22.20+** (verified on 22.21.1) | the `skills` CLI, and the `uip` host itself | `node --version` |
| **PowerShell 7+** | `validate-project`, `preflight`, `lint-skills`, the rule fixtures | `pwsh --version` |
| **.NET SDK 8.0** | **`uip rpa`** — see below | `dotnet --list-sdks` |
| **git**, authenticated to GitHub | this repo is private, so `skills add` *and* `update` need it | `gh auth status` |
| The Finnova/Avaloq `.nupkg`s on your feed | opening or restoring a Performer project — see the next section | `uip rpa restore <project>` |

`preflight` checks all of these and prints a one-line fix per failure (the
`project-scaffolding` skill, `scripts/preflight.sh` / `.ps1`).

### If UiPath is installed somewhere unusual

Studio and UiRobot are **discovered**, not guessed — a running process, the Robot service, the
registry, then the known layouts newest-version-first — so a custom folder or another drive
normally needs nothing from you. If discovery still reports *"not found. Checked: …"*, set
`UIPATH_STUDIO_PATH` / `UIPATH_ROBOT_PATH` once for this PC, or pass `-StudioPath` / `-RobotPath`
(`--studio-path` / `--robot-path` on the `.sh`) — each takes the executable **or a folder to
search**. *Not found* never means *not installed*.

### .NET SDK 8.0 is a prerequisite of `uip rpa`, not of capture

Worth stating precisely, because the obvious guess is wrong in both directions.

- **The `uip` host does not need .NET.** It is a Node package (`@uipath/cli`), so `uip login`,
  `uip or ...` and `uip tools list` work without it.
- **`uip rpa` does, for everything — not just `build`.** The official `uipath-rpa` skill states
  that `uip rpa` runs against a **headless Studio** (codename Helm, shipped as the
  `UiPath.Studio.Helm.<Platform>` NuGet package) which is *"auto-launched the first time a
  command needs it"* by a silent **`dotnet restore`**. That sits under `validate`, `build`,
  `pack`, `analyze`, `restore`, `activities find` **and the `uia` capture group**.

So it is not a capture-only requirement, and treating it as one gets the diagnosis wrong. The
symptom when it is missing is not a message about .NET: it is a first `uip rpa` invocation that
*"may sit near-silent for 30–90 seconds"* (the official docs' words, for a cold cache) and then
fails somewhere inside a restore — which reads as a feed or network problem.

> **Not verified by experiment.** The claim above is from the official co-versioned
> documentation, not from running capture on a machine with no .NET SDK. Removing the SDK to
> prove it was out of scope here. If you ever do run `uip rpa uia` without it, record what
> happened.

**A runtime is not an SDK.** `dotnet --version` prints a version for a runtime-only install
while `dotnet --list-sdks` is empty, so check both — `preflight` reports that case separately
because it is easy to misread as "installed".

```bash
dotnet --list-sdks        # want an 8.0.x line (newer is fine)
dotnet --list-runtimes
```

### The official UiPath CLI installer

The quickest way to get `uip` plus everything under it. It installs **curl**, **Node.js 22+**,
`@uipath/cli` (via `npm install -g`), **.NET SDK 8.0**, **Python 3.11–3.14**, and runs
`uip skills install` to wire UiPath's own skills into whichever coding agents it detects. Every
step is idempotent, so it is safe to re-run.

```bash
# macOS / Linux
curl -fsSL https://download.uipath.com/uipath-cli/install.sh | bash
```

```powershell
# Windows PowerShell
irm https://download.uipath.com/uipath-cli/install.ps1 | iex
```

> **Talk to IT before you run it.** Two reasons, and neither is paranoia:
>
> 1. **It is a remote script piped straight into a shell.** `irm … | iex` and `curl … | bash`
>    execute whatever the URL returns, unreviewed. On a managed bank machine that is normally a
>    conversation, not a decision you make alone. If you want to read it first, download it and
>    run it as a file — the `.ps1` form also accepts the switches below, which the piped form
>    cannot take.
> 2. **It installs machine-wide runtimes.** Node.js, the .NET SDK and Python, plus a global
>    `npm install -g`. *The official install page does not state an elevation requirement* —
>    checked — but a machine-wide runtime install on managed Windows normally needs
>    administrator rights, and your platform team may already be deploying these centrally. **I
>    did not run the installer, so take "needs admin" as the likely case to confirm, not as a
>    verified fact.**

Skip switches, if the runtimes are provisioned for you (verified against the official install
page):

| macOS/Linux | Windows | Environment variable | Skips |
|---|---|---|---|
| `--dry-run` | `-DryRun` | `UIP_DRY_RUN` | nothing — prints what it would do |
| `--skip-runtimes` | `-SkipRuntimes` | `UIP_SKIP_RUNTIMES` | the .NET SDK **and** Python |
| `--skip-dotnet` | `-SkipDotnet` | `UIP_SKIP_DOTNET` | the .NET SDK only |
| `--skip-python` | `-SkipPython` | `UIP_SKIP_PYTHON` | Python only |
| `--skip-node` | `-SkipNode` | `UIP_SKIP_NODE` | Node.js |
| `--skip-skills` | `-SkipSkills` | `UIP_SKIP_SKILLS` | `uip skills install` |

**Use the environment variable with the piped form.** `irm … | iex` cannot be passed a
`-SkipRuntimes` switch — set `$env:UIP_SKIP_RUNTIMES = '1'` first, or download the script and
run it as a file.

If you skip the .NET SDK, **something else has to provide it** — see the section above. Skipping
it and then wondering why `uip rpa` hangs on its first call is the predictable outcome.

#### On a restricted network

The default path pulls `@uipath/cli` and the tools from the **public** npm registry, no token
required. Behind an internal registry or an allowlist:

- **Allowlist the `@uipath/*` scope, not a package list.** The supporting tool set grows as
  capabilities are added (`rpa-tool`, `orchestrator-tool`, `solution-tool`, … auto-install on
  first use), so an enumerated list goes stale and fails at the least convenient moment.
- **Check availability before installing**, so a failure is a one-line answer rather than a
  half-installed machine:

  ```bash
  npm view @uipath/cli version
  npm view @uipath/skills version
  ```

- **Point npm at the internal registry** in `~/.npmrc`; `uip tools install` and
  `uip tools update` then resolve the same way:

  ```ini
  @uipath:registry=https://<your-internal-registry>
  //<your-internal-registry>/:_authToken=${YOUR_REGISTRY_TOKEN}
  ```

- **The CLI honours the usual proxy variables** — `HTTP_PROXY`, `HTTPS_PROXY`, `NO_PROXY` and
  `REQUESTS_CA_BUNDLE`. If corporate TLS inspection is in play, `REQUESTS_CA_BUNDLE` is usually
  the missing piece.
- **The .NET SDK and Python come from their own vendors**, not from npm, so skipping them with
  the switches above and installing them through your normal channel is often the cleaner route
  on a locked-down machine.

#### UiPath's own skills: use `uip skills install`

```bash
uip skills install                 # every coding agent it detects
uip skills install --agent claude  # just one
uip skills list                    # the catalog, 30 skills
uip skills show uipath-rpa         # one entry, and where its SKILL.md landed
```

**Prefer this over `npx skills add UiPath/skills`** for the official skills. `uip skills install`
keeps them updated as they change; `npx skills add` takes a point-in-time copy you then have to
update yourself. They land in `~/.uipath/.skills/`, co-versioned with the CLI — `uipath-rpa` at
`@uipath/skills 1.204.1` against host `1.204.0` on this machine.

This repo's skills are the other way round: `npx skills add` is the only route, and
[a pinned tag](#recommendation-for-uc-projects) is the recommendation. The two sets coexist —
[precedence is decided below](#official-uipath-skills--how-they-coexist).

## Prerequisite: publish the libraries to your feed

> The Finnova/Avaloq `.nupkg`s must already be published to `<your feed>` **before** opening
> or restoring any project that references them. Studio/CLI package restore will fail with an
> unresolved-dependency error otherwise — publish first, then scaffold or open the project.

This bites hardest on a brand-new project: the templates in [`templates/`](templates/) set
`"mustRestoreAllDependencies": true`, so a missing package fails loudly at restore rather than
leaving a project that half-loads and misbehaves later. That is the intended behaviour — fix
the feed, don't relax the flag.

The packages in question:

| Package | Template pin | Also pinned in |
|---|---|---|
| `Swisscom.FinnovaLibrary` | `[2026.1.0]` in `templates/REFramework-Performer-Finnova/` | both Finnova sample processes, at `[4.0.3]` / `[4.0.7]` |
| `Swisscom.PHI` | `[24.10.0]` in both Performer templates | both Finnova sample processes, at `[1.0.7]` |
| `Swisscom.UiPath.UIAutomation.Avaloq` | `[2025.9.1]` in `templates/REFramework-Performer-Avaloq/` | `../Avaloq/TKB-UC11.Kreditverletzung`, at `[2.6.5]` |

The library **sources** live one level above this repo (`../Finnova/Swisscom FinnovaLibrary/`,
`../Avaloq/Swisscom.UiPath.UIAutomation.Avaloq/`); having the source available is not the same as
having the package on the feed, and only the latter makes a restore succeed.

The skills' activity references have been **re-diffed at the argument level against the library
sources** (Finnova `projectVersion 2026.1.0`, Avaloq `2025.9.1` — the versions the template pins
correspond to), by extracting `x:Members` from all 155 workflow `.xaml` files and comparing
name-by-name. The corrections it produced, including one misspelling attributed to the wrong
library and an `Idx`/`idx` casing rule, are listed in
[`AGENTS.md`](AGENTS.md#deployment--review-rules).

One finding is not yet actioned: **the Avaloq library declares higher dependency floors than the
Avaloq Performer template pins**, so a restore resolves a version conflict it was not asked
about. Raise the template pins with the next library bump.

## Start a new project

Three REFramework templates, split by role — see [`templates/`](templates/):

| Template | Role |
|---|---|
| `REFramework-Dispatcher-Base` | Reads the upstream source, filters, enqueues. No banking-library dependency; one skeleton fits every project. |
| `REFramework-Performer-Finnova` | Consumes the shared queue, drives Finnova. |
| `REFramework-Performer-Avaloq` | Consumes the shared queue, drives Avaloq. |

A Dispatcher and its Performer **share one Orchestrator queue**, and a mismatched queue name
throws nothing — both jobs go green and no work is done. Settle the queue name when you
instantiate the pair: [the pairing contract](templates/README.md#the-queue-name-is-a-contract-between-the-pair).
**The project name is an open question, not a default.** Three formats are live in the estate
and none is minuted; the templates ship `"name": "<PROJECT-NAME-TBD-ask-team>"`, which fails
the publishability check on purpose. Ask the team, then apply the answer —
[`naming-conventions.md`](.claude/skills/standards/references/naming-conventions.md).

## Install and update

Run from the root of the UC project. Needs **Node.js 22.20 or newer** (verified on v22.21.1).

The `--agent` value is the CLI's own agent id, not the product name you'd say out loud. The
ones this estate uses:

| Agent | `--agent` id |
|---|---|
| Claude Code | `claude-code` |
| GitHub Copilot | `github-copilot` |
| Codex | `codex` |
| OpenCode | `opencode` |
| every agent the CLI detects | `'*'` |

`--agent copilot` is **not** valid and fails with `Invalid agents: copilot`. The CLI prints its
full id list in that error, so `npx skills add <repo> --agent x -y` is the quickest way to
check an id you're unsure of.

```bash
# See what's in the repo without installing
npx skills add ramesh09laksh-boop/rpa-ai-skills --list

# Install everything, for the agents you actually use
npx skills add ramesh09laksh-boop/rpa-ai-skills \
  --agent claude-code --agent github-copilot --agent opencode

# Install only what the UC needs
npx skills add ramesh09laksh-boop/rpa-ai-skills \
  --skill uc-delivery --skill standards --skill project-scaffolding \
  --skill finnova-library --skill security --agent github-copilot
```

Keeping an installed set current:

```bash
npx skills list            # what is installed, and for which agents
npx skills check           # which installed skills have updates
npx skills update          # update all; name skills to limit it
                           #   -p project scope, -g global, -y skip the scope prompt
npx skills remove <skill> --agent <id>
```

> **The `owner/repo` prefix is required.** `npx skills add rpa-ai-skills` fails with
> `fatal: repository 'rpa-ai-skills' does not exist` — the CLI resolves a source as
> `owner/repo` or a full URL, never as a bare package name. The full URL form
> (`https://github.com/ramesh09laksh-boop/rpa-ai-skills`) works too.
>
> **The repo is private, so git must be authenticated for `add` *and* `update`.** A GitHub
> sign-in through VS Code, or `gh auth login`, is enough. A silent "nothing to update" on a
> machine that was never signed in is an auth failure, not an up-to-date install.
>
> **`update` pulls the current `main`.** Whatever is on `main` is what every UC project gets on
> its next update, so merge to `main` only once the change meets the Definition of Done below.
>
> **Let the CLI place the files.** Do not hand-copy a skill folder into `.claude/skills/` or
> `.github/skills/` in a UC project — a hand-placed copy is invisible to
> `skills list` / `check` / `update` and drifts silently.

### Where the files land

The CLI installs into the *agent's own* folder, and that folder differs per agent. Verified
with the current CLI (`skills@latest`, probe install into an empty repo):

| Install | Where the content actually lives |
|---|---|
| `--agent claude-code` alone | `.claude/skills/<skill>/` |
| `--agent github-copilot` / `codex` / `opencode` | `.agents/skills/<skill>/` (shared by all three) |
| **two or more agents together** | `.agents/skills/<skill>/`, with `.claude/skills/<skill>` as a **symlink** into it |

That last row is the common case and the one that surprises people: ask for Claude Code *and*
Copilot and the files are in `.agents/skills/`, with `.claude/skills/` pointing at them. Commit
both — a checkout that has the symlinks without their target has no skills at all.

Older CLI versions wrote Copilot skills to `.github/skills/` instead. **Check which one your
version actually wrote** — the install output prints the full target path, and
`npx skills list` prints it again per skill. A `skills-lock.json` is written at the project
root; commit it.

Because the install folder is agent-dependent, skill content must never hard-code
`.claude/skills/…`. Cross-skill references inside a skill name the skill
(*"the `standards` skill, `references/systems/finnova-system.md`"*) or use a path relative to
the skill's own folder (`scripts/…`, `assets/…`).

### Available skills

| `--skill` | Use for |
|---|---|
| `uc-delivery` | **Start here.** The front door: runs preflight, drives the ten stages with a gate on each, asks the decisions one at a time, and routes to the skill that owns each piece |
| `standards` | Project layout, where a workflow belongs, naming, error handling, and a reference per application folder (Finnova, Avaloq, SIX iD, CardOne, Web Nav, UBS KeyTrader, Camunda, AI, Mail, File) |
| `project-scaffolding` | Starting a new UC project — picks the right template(s) and fetches just those subfolders out of `templates/` |
| `finnova-library` | Calling `Swisscom.FinnovaLibrary` activities |
| `avaloq-library` | Calling `Swisscom.UiPath.UIAutomation.Avaloq` activities |
| `web` | Any browser-based step; live target capture with the `uip rpa uia` CLI |
| `security` | Credentials, Orchestrator assets, config, never-do list |
| `pdd-sdd-scaffolding` | PDD/SDD (incl. screenshots) → first-draft workflow scaffold; also covers scaffolding while the target application is unavailable |

`uc-delivery` is the one to install if you install only one — it routes to everything else.
`standards` routes to the application skills, so take it in every project too.

Typical picks:

| Project talks to | Skills |
|---|---|
| Finnova | `uc-delivery` `standards` `project-scaffolding` `finnova-library` `security` `pdd-sdd-scaffolding` |
| Avaloq | `uc-delivery` `standards` `project-scaffolding` `avaloq-library` `security` `pdd-sdd-scaffolding` |
| …plus any web portal (SIX iD, CardOne) | add `web` |

### `templates/` does not travel with `npx skills add`

That command carries `.claude/skills/` folders only, and `templates/` has no `SKILL.md` of its
own — so a UC project that installs the skills still has no template. That is what
`project-scaffolding` is for: it ships `scripts/fetch-template.sh` and a `.ps1` twin that
sparse-checkout just the matched `templates/<name>/` subfolder(s), so the fetch step travels
like any other skill.

The scripts need no setup — they default to `https://github.com/ramesh09laksh-boop/rpa-ai-skills`:

```bash
scripts/fetch-template.sh REFramework-Dispatcher-Base REFramework-Performer-Finnova
```

Working from a fork or an internal mirror? Override per invocation with `-r` / `-RepoUrl`, or
once per developer with `$RPA_SKILLS_REPO`. Precedence is flag > env var > default, and each
run prints which one it used.

### The slash commands do not travel with `npx skills add` either

**Verified, not assumed.** The `skills` CLI is a skills installer: `--skill` is its only content
selector, every target folder it documents is a `skills/` folder, and its own `docs/commands.md`
is a reference for the CLI's *verbs*, not for slash commands. So a project with every skill in
this estate installed still has no `/start`.

Same answer as the templates, and from the same skill:

```bash
scripts/fetch-commands.sh -a claude-code -a github-copilot -a opencode
```

```powershell
pwsh -NoProfile -File scripts/fetch-commands.ps1 -Agent claude-code
```

It sparse-checks-out the one command folder each agent reads and copies it in —
`.claude/commands/` for Claude Code, `.github/prompts/` for Copilot, `.opencode/commands/` for
OpenCode. Same `-r` / `-RepoUrl` and `$RPA_SKILLS_REPO` overrides as the template fetch, and the
same `-b` / `-Ref` for a pinned tag: **pin the commands to the ref you pinned the skills to**, or
the two halves drift.

**`npx skills update` does not update the commands.** It updates skills and knows nothing about
commands, so re-run the fetch after it. The fetched files are generated and the script overwrites
them, so a hand-edit in the project is lost — a change belongs here, where every project gets it.

**If `/start` does not appear in OpenCode's `/` menu, re-run with `-l` / `-OpenCodeLegacyDir`.**
The current OpenCode docs give `commands/` (plural) and say the singular `command/` is still
discovered but is not what new files should use, so plural is the default. That is a
documentation claim, not a verified one: **OpenCode discovery was not confirmed on this machine**
— `opencode api command.list` on v2.1.3 returned zero even for a config-defined control command,
so the probe measures nothing. The flag exists so a mismatch costs one re-run instead of an
investigation. It is a flag rather than "install into both" because a version reading both would
list every command twice.

### Put this in your project kickoff checklist

Pulling the right skills should not be something each developer remembers unprompted. Add
the `npx skills add` line **and the `fetch-commands` line** to whatever scaffolding/kickoff
checklist new UC projects already follow, next to "create the repo" and "wire up Orchestrator".
`project-scaffolding` also carries it as a preflight step, so an agent doing the scaffolding
does not need the checklist to remember for it.

## Not a UiPath specialist? Start here

**Type `/start`.** Nothing to paste, nothing to remember, no need to know which skill or stage
does what.

| | |
|---|---|
| `/start` | Shows the numbered stage list with what is done and what is next, then asks whether to continue or pick a number. On a brand-new project it asks **everything it will need, once, up front** — see below — then prints a one-screen plan and begins |
| `/start 3` | Jumps to stage 3, for when the earlier stages are done or one needs redoing. It warns if an earlier gate looks unmet; it does not block you |
| `/start next` | Carries on from wherever the project stopped |
| `/connect` | Connects this PC to Orchestrator TST, one step at a time. **Needed only from stage 7b onwards** — `/start` offers it when it gets there |

### What `/start` asks a new project for, and why only once

Four things, one question per message, in plain language — the process document; whether the
application can be **open and logged in on this PC** when the screen-capture step is reached, with
the robot's account rather than an admin one; whether a test-data workbook exists; and whether
this PC will be connected to Orchestrator TST for the first real run. The answers go into
`Documentation/Progress.md`, so a resumed session does not ask again.

Collecting them up front is what lets the run go from stage 1 through capture and wiring without
stopping. The three questions this replaced all came from real first runs:

| Asked | Now |
|---|---|
| *"Why was there no live capture?"* | Reaching the capture step with no application on screen is a **stop**, with plain instructions and *"type `/start next` when ready"* — never a quiet downgrade to placeholder selectors |
| *"How does this connect to Orchestrator?"* | One question, at stage 7b, and `/connect` walks it through. Everything earlier runs on this PC alone |
| *"How do we test with no test data?"* | Stage 6 builds sample rows from the documents, every invented value marked `[SAMPLE — confirm]`. Nothing is ever marked passed without a real run |

Behind it, `uc-delivery` runs preflight, works the stages in order with a gate on each, asks the
decisions one at a time in plain language, and tells you exactly what it needs at each point
that needs a person. The command only decides where to begin.

It will not touch PRD, will not use real customer data, and will never ask you to paste a
credential into the chat.

If `/start` is not in your agent's `/` menu, the commands have not been fetched into this
project yet — see [Quick start for users](#quick-start-for-users), step 2.

## Official UiPath skills — how they coexist

Teams install UiPath's own skills alongside these (`npx skills add UiPath/skills --list` to see
what is available; `uipath-rpa` is the one the `uip rpa` CLI itself asks for on every
invocation). Both sets load, and they overlap.

**Precedence, decided here:**

| Owned by **this repo** | Owned by the **official** skills |
|---|---|
| Project creation and the estate's conventions | Generic activity authoring |
| Finnova / Avaloq UI automation | The `uip` CLI surface |
| REFramework structure and wiring | Orchestrator operations |
| This estate's testing and review rules | Platform features generally |

When the two disagree, **follow the estate and note the conflict in
`Documentation/Progress.md`** — so it gets settled once rather than re-decided per project.

## The three sample projects are Legacy — `validate-project` on them is informational

`../Finnova/UC39_…`, `../Finnova/PJFVA-966_UC81_…` and `../Avaloq/TKB-UC11.…` are
**`targetFramework: Legacy`**, `modernBehavior: false`, Studio 20.10–21.10. Verified from their
`project.json`. New projects are **Windows / `modernBehavior: true`** — that is what `templates/`
and the three `../REFramework-*/` reference skeletons ship.

They are **evidence**, not conformance targets. So:

- **Running `validate-project` on them is informational only.** The rules encode the modern
  estate's contract; a Legacy project predates it and was never built to it. A finding there
  tells you about the rule's reach, not about the project's quality.
- **Never tune a rule to lower their counts.** A rule exists to catch a silent failure on a
  *new* project. Relaxing it so an old Legacy project scores better removes that protection from
  every future project in exchange for a number nobody should be reading. This happened once and
  was reverted.
- **Calibrate against modern projects**: the three templates and any Windows/modern UC project.
  The templates currently report **zero** leaf-workflow-contract findings, which is the
  calibration that matters.
- **Do not migrate a Legacy project** as a side effect of anything. That is deliberate work, and
  `AGENTS.md` says so.

## Releasing

`main` is what every UC project pulls on its next `npx skills update`, so a merge to `main` *is*
a release. Treat it like one.

1. **Work on a branch**, one commit per change, each with the command and output that prove it.
2. **Open a PR and let CI pass** — [`.github/workflows/checks.yml`](.github/workflows/checks.yml)
   runs the skill lint, `validate-project -TemplateMode` on all three templates, **the rule
   fixtures** ([`tests/`](tests/) — one bad/good pair per rule, both directions asserted),
   `bash -n` on every shipped script, and a check that the template workbooks **and the slash
   commands** still regenerate from their sources.
3. **Work [`evals/trigger-prompts.md`](evals/trigger-prompts.md)** on the agents the estate uses.
   A skill that does not load is a skill that does not exist, and CI cannot test that.
4. **Update [`CHANGELOG.md`](CHANGELOG.md)**, including a *Known open* entry for anything carried
   deliberately rather than fixed.
5. **Tag**, then **merge**. Annotated tag, `v<major>.<minor>.<patch>`.

### Tags are pinnable — commits are not

Tested against the current `skills` CLI, by installing the same skill from three different refs
and diffing the result:

| Form | Works? |
|---|---|
| `owner/repo` | yes — tracks the default branch |
| `owner/repo#v0.2.0` (**tag**) | **yes** — verified: installing `#v0.2.0` omits a file that exists on the branch |
| `owner/repo#some-branch` | **yes** — verified: installing `#chore/post-release-0.2.1` includes that file |
| `owner/repo#<commit-sha>` | **no** — `fatal: Remote branch <sha> not found in upstream origin` |

So `#ref` is handed to git as a **branch-or-tag**, not an arbitrary ref. That makes tagging worth
doing: a UC project that needs to stay still can install `…#v0.2.0`, and a project testing an
unmerged change can install `…#<branch>`. Pinning to a commit is not available.

### `npx skills update` stays on a pinned ref — so pinning works

Tested, because "tags are installable" would be worthless if `update` silently dragged a project
back to `main`.

**What `add` records.** Installing from `…#v0.2.0` writes the ref into `skills-lock.json`:

```json
"standards": { "source": "ramesh09laksh-boop/rpa-ai-skills", "ref": "v0.2.0", … }
```

**What `update` then does.** It respects that `ref` and does **not** move the install to the
default branch. Verified with a content discriminator — installing from a branch that carries a
file `main` does not have, then updating:

| | |
|---|---|
| After `add …#<branch>` | the branch-only file is **present**; lock `ref` = the branch |
| After `npx skills update -y` | *"All project skills are up to date"* — the file is **still present**, lock `ref` **unchanged** |

So `update` compares against the **pinned ref**, not against `main`.

- Pinned to a **tag** → the tag is immutable, so the project stays on that content until someone
  changes the ref. *(Directly observed for a branch ref; for a tag this follows from the same
  mechanism plus the tag being immutable — not separately observed, because `main` and `v0.2.0`
  are currently identical and nothing could distinguish them.)*
- Pinned to a **branch** → `update` follows that branch as it moves.
- **No ref** → tracks the default branch, which is the current default and why a merge to `main`
  is a release.

#### Recommendation for UC projects

**Pin a tag.** A UC project in UAT or production should not have its guidance change because
someone merged a PR here:

```bash
npx skills add ramesh09laksh-boop/rpa-ai-skills#v0.2.0 --skill uc-delivery --skill standards …
```

Then move the pin deliberately — read the CHANGELOG, bump the ref, re-run `validate-project`.
Leave the pin off only while a project is in active development and wants the latest guidance.

### Rollback is a revert, not a retag

A tag that has been pulled cannot be meaningfully moved — someone already has the old content
under that name. To undo a release: **revert the offending commit on `main`** and cut a new
patch release. Keep the bad tag in place as a record of what happened.

### Branch protection

**Recommended, not configured, and I have not checked whether this repository's plan supports
it.** Private-repository branch protection depends on the GitHub plan, and nothing here should
claim otherwise. If it is available, the settings worth having on `main` are: require the
`checks` workflow to pass, require a PR, and disallow force-pushes. Until then the protection is
procedural — step 2 above, honoured.

## Upgrading from v0.1.x

Three steps, and the third is the one that matters most. Do them in order.

**1. Run the conformance checker.** New rules have been added since v0.1.x, so expect findings
on a project that was clean before:

```bash
pwsh -NoProfile -File .claude/skills/project-scaffolding/scripts/validate-project.ps1 <project>
```

Likely new findings: `config-key-undefined`, `unresolved-mock`, `object-repository-not-shared`,
`leaf-name-prefix`, `folder-name-mismatch`, `project-folder-not-renamed`, and the four
leaf-workflow-contract warnings. On an **existing** project the contract warnings and
`leaf-name-prefix` are a backlog — a blanket suppression with a written reason in
`validate-project.ignore` is legitimate, and renaming a wired workflow costs an edit to every
`Invoke Workflow File` that points at it. `config-key-undefined`,
`object-repository-not-shared` and `project-folder-not-renamed` are **errors** and are not.

**2. If `object-repository-not-shared` fires, remove `.objects/` from the project's
`.gitignore`.** A project instantiated before v0.2.0 inherited an ignore rule that hides its
captured selectors — `npx skills update` cannot fix that, because the line lives in the
project's own file. Delete it; keep `.local/` and `.settings/`.

**3. Before you commit `.objects/`, read what is in it.** This is the step with real risk, and
it only exists because of step 2. Object Repository descriptors are captured from a live
application, and the capture records what was on screen:

```bash
# look before you add - the .content files hold the selectors verbatim
grep -rliE "password|secret|token|apikey|bearer|@[a-z0-9.-]+\.[a-z]{2,}" .objects/
```

Check for, and strip or re-capture:

- **credentials or tokens** in a `url`, `aaname` or `innertext` attribute — a session token in a
  query string is the common one;
- **email addresses and customer names** picked up from the page;
- **account, contract or customer numbers** used as the business key during capture;
- **`.images/` screenshots.** Each descriptor can carry a captured image of the element and its
  surroundings, and those are screenshots of a logged-in session — the same data-protection
  concern as `Exceptions_Screenshots/`.

If a descriptor contains any of it, **re-capture against throwaway test data** rather than
editing the file by hand. Then commit.

## Development lifecycle

**Ten stages** (4 and 5 are one loop; 7b sits between 7 and 8), each one a slash command. There
is nothing to paste and nothing to remember: `/start` picks the stage, or name it yourself with
`/start 3` or `/stage-03-wire-framework`. Every command routes to the skills that already exist
in this repo rather than restating them.

```
PDD → SDD → Project → Wire → Capture+Develop → Test → Review → E2E run → UAT → Deploy
                                                                      ↑________|
                                                                Change / Enhancement
```

Three stages carry the work that used to fall between "the project exists" and "the workflows are
written":

- **Wire** (3) — connecting the SDD's transactions to the Framework. Skipping it produces a
  project with good leaf workflows that runs green and processes **zero** transactions. A
  Framework wired to stubs is a skeleton, not a process.
- **Capture + Develop** (4–5) — **one loop, per workflow**: capture the targets, author the real
  activity against them, run the workflow once, pack, write the ledger row. These were two
  stages; separating them is what let a project with a live session ship `TODO_SELECTOR`
  placeholders and no capture at all.
- **End-to-end run** (7b) — the first time the **packed package** runs, rather than the project
  sources in a developer's session. Two steps: **L4-local** by default (the local UiRobot, in an
  Orchestrator folder, no `uip login`), then **L4** — a job on a robot — which is **ask-first**
  because it changes the tenant. Nothing before 7b proves the automation works.

### The stages, as commands

`/start N` and the matching `/stage-…` command do the same thing. The descriptions below are the
plain-language ones a non-specialist sees in the `/` menu.

| Stage | Command | What it does |
|---|---|---|
| — | `/start` | Picks the entry point — resume, or a stage number — and hands the work to `uc-delivery` |
| 1 | `/stage-01-pdd-to-sdd` | Turn the process document into a solution design |
| 2 | `/stage-02-sdd-to-project` | Create the project from the right template |
| 3 | `/stage-03-wire-framework` | Wire the framework to the solution design's transactions |
| 4–5 | `/stage-04-05-capture-develop` | Capture each screen and write each workflow, one at a time |
| 6 | `/stage-06-test-data-to-tests` | Turn the test data into config and test cases |
| 7 | `/stage-07-review` | Review — also reachable as `/review-project` |
| 7b | `/stage-07b-end-to-end-run` | Run it end to end for the first time |
| 8 | `/stage-08-uat-readiness` | Check it is ready for user testing |
| 9 | `/stage-09-deployment-readiness` | Check it is ready to deploy |
| 10 | `/stage-10-change-enhancement` | Change a project that already works |
| — | `/connect` | Connect this PC to Orchestrator TST, a step at a time. One approval question, then the sign-in, the machine's robot and the folder. **TST only** |

Each one takes an optional argument — a file, a UC number, a project folder — and asks for it if
you leave it off.

`/connect` is the only command that is not a stage. It exists because *"may I run `uip login`?"*
is not a question a non-developer can answer, and because nothing before stage 7b needs
Orchestrator at all — which nobody had been told.

**These replace the ten prompt blocks that used to be printed here.** They were a third copy of
content that already lives in [`uc-delivery/SKILL.md`](.claude/skills/uc-delivery/SKILL.md),
which is the copy the agent actually reads. A command is a **thin front door**: it routes to
`uc-delivery`, names the skill that owns the work, and carries only the operating orders that are
not a skill's job — *"carry the decision forward, do not re-ask it"*, *"continue to the next
workflow without asking"*, *"ask these four things in one message"*. Every gate, every safety
rail and the ask-first list stay in `uc-delivery`, and **`uc-delivery` wins** wherever the two
could be read as disagreeing.

The old *"Working rules — paste this at the top of any stage prompt"* block is in `uc-delivery`
verbatim, under *Working rules*. Nothing needs pasting at the top of anything any more.

Sources are in [`commands/`](commands/) and the three agents' copies are generated from them —
**edit the source, not the output**, the same rule as the template workbooks. See
[`commands/README.md`](commands/README.md).

Two notes that are about the stages themselves rather than about any prompt, and so outlived the
blocks they used to sit in:

**Why the folder rename is written into stage 2 rather than left to the instantiation
checklist:** nothing downstream fails without it. The project compiles, packs and runs with the
template's name on the folder, so the step has no symptom — it is only visible to the next person
reading the tree, who cannot tell an instantiated project from an untouched template.
`validate-project` now reports it as
[`project-folder-not-renamed`](.claude/skills/project-scaffolding/scripts/validate-project.ps1)
(error), so the gate catches it even when the instruction is paraphrased.

**The gate on stages 4–5 is the ledger, not the file count:** every row in
`Documentation/Leaf_Ledger.md` reads `yes` in every column, **and** each workflow has been run
once against the live application with the command recorded. Template and column meanings:
[`leaf-ledger.md`](.claude/skills/standards/references/leaf-ledger.md).

## How much "validated" is worth — the evidence ladder

`validate-project` is a static checker. It reads text and workbook cells; it compiles nothing
and runs nothing. On the Lanes run it reported PASS, and `uip rpa build` reported Success, while
Studio showed a compile error in `Framework/InitAllSettings.xaml` and every workflow run failed
with *"The workflow cannot be found"*.

So "validated" on its own is not a claim. Name the level and the command:

| Level | What it establishes | Command |
|---|---|---|
| **L1** | Estate conformance (static) | `validate-project.sh` / `.ps1` |
| **L2** | Compiles and passes the analyzer | `uip rpa validate --min-severity error`, then `uip rpa build` |
| **L2b** | **Packs** — survives the UiRobot packaging step | `uip rpa pack <project> --output-path <dir>` |
| **L3** | Studio opens it with an **empty Error List** | Studio |
| **L4-local** | The **packed package** runs on the **local UiRobot**, pointed at an Orchestrator folder so the credential asset resolves | `UiRobot execute --file <.nupkg> --folder "<folder>"` |
| **L4** | A **real job on TST** in the Orchestrator folder, on a **robot**, as the robot's own account, with the SDD's expected results checked | `uip or jobs start`, then `jobs get` / `jobs logs` — **ask first** |

A wiring or "project ready" stage is **not done below L3**. **L4-local is the default end-to-end
run** — no `uip login`, nothing changed in the tenant — and it is quoted with its folder:
`L4-local (folder: Modern/RAP-Demo)`. It runs the same artefact the robot would, so it catches a
packaging defect, a missing assembly reference or an asset that does not resolve; it runs as
**your** interactive account, so it proves nothing about the unattended service-account session,
the trigger, or permissions beyond that folder.

"Tested" still means **L4** — a real job started in the Orchestrator folder on a robot, with job
state, logs and the SDD acceptance table. **L4-local is not L4**; a local run of `Main.xaml` from
*sources* is neither (that is L3 evidence); and a **mocked** run reaches L3 at most. L2b is a rung
of its own because a missing assembly reference and `ST-SEC-008` both pass `validate` and `build`
and fail only at `pack`. Detail:
[`evidence-ladder.md`](.claude/skills/project-scaffolding/references/evidence-ladder.md);
procedure: [`end-to-end-run.md`](.claude/skills/standards/references/end-to-end-run.md).

## Definition of Done (UiPath project)

- [ ] Every SDD requirement traces to a workflow and a test case — no silent gaps
- [ ] **L3 reached at minimum** — Studio opens the project with an empty Error List — and the
      report names the level and the command that proved it
- [ ] No raw Finnova/Avaloq selector outside `Tests/` (and Avaloq's `Web_Nav_System/`)
- [ ] No classic/Legacy activity on a Windows (`modernBehavior: true`) project — see
      `standards/references/silent-failure-traps.md`
- [ ] No secret in a `.xaml`, config sheet, log, exception message, mail, screenshot, or commit
- [ ] `Config_TST.xlsx` and `Config_PRD.xlsx` carry the same key set, with no
      `[UC-SPECIFIC — replace]` remaining
- [ ] `project.json → name` has no placeholder, no whitespace, and matches `project.uiproj`
- [ ] **The project folder carries the project name, not the template's** — no
      `REFramework-Dispatcher-Base` / `-Performer-*` folder, and the folder,
      `project.json → name` and `project.uiproj → Name` are one value
- [ ] Every leaf workflow is **named for its folder** —
      `<Application>_System/<Application>-<Subject>_<Verb>.xaml` — and one application does not
      share another's `_System` folder
- [ ] A Dispatcher/Performer pair share one byte-identical `OrchestratorQueueName`
- [ ] Every `APPROX_SELECTOR` / `TODO_SELECTOR` resolved against the live application
- [ ] `validate-project` runs with zero errors, or every suppressed rule has a written reason
- [ ] `uip rpa analyze` runs clean, the report names **which rule set ran**, and no finding was
      cleared by disabling a rule — see
      [`code-quality.md`](.claude/skills/standards/references/code-quality.md)
- [ ] `Tests/RunAllTests.xaml` passes, and nothing under `Tests/` is invoked from `Process.xaml`
- [ ] Every Open Question/Assumption from the SDD is resolved or explicitly still open —
      never silently dropped
- [ ] The Framework is **wired** — `GetTransactionData` yields real transactions, `Process.xaml`
      dispatches on the SDD's transaction types, and a configured source yielding 0 transactions
      fails loudly rather than finishing green
- [ ] Every `_System` workflow meets the contract — `in_Config` in, an `out_` outcome back,
      secrets as `SecureString` — and no `logic-workflow-no-arguments` warning remains
- [ ] `.objects/` is **committed** if the project captured any selectors; a clone resolves every
      target

## Why the library and sample projects are still kept

They sit **one level above this repo**, as siblings of `rpa-ai-skills/`:

| Sibling | What it is |
|---|---|
| `../Finnova/`, `../Avaloq/` | Two UiPath library projects and three real UC processes |
| `../REFramework-Dispatcher-Base/`, `../REFramework-Performer-Avaloq/`, `../REFramework-Performer-Finnova/` | Three reference projects — real Studio 23.10 Windows REFramework skeletons |

`../Finnova/` and `../Avaloq/` are the **source-of-truth evidence the skills were derived
from** — the skills cite real activity signatures, real workflow sequences and real bugs from
these specific projects. When a library is upgraded, having the source to hand is what makes it
possible to regenerate or verify the affected skill content against ground truth.

The three `../REFramework-*/` projects are the **ground truth for the templates' project
metadata**. `templates/*/project.json`, `project.uiproj` and `entry-points.json` were taken from
them rather than hand-written, which is why the templates target Windows on Studio 23.10.8.0.

None of them is a template — [`templates/`](templates/) is. A new UC project starts from a
template, pulls `.claude/skills/`, and implements fresh against the library's own activities;
it does not clone the sample workflow files.

## Maintaining a skill

**Before merging to `main`, run the checks** — `main` is what every UC project pulls on its next
`npx skills update`:

```bash
pwsh -NoProfile -File .claude/skills/project-scaffolding/scripts/lint-skills.ps1
pwsh -NoProfile -File .claude/skills/project-scaffolding/scripts/validate-project.ps1   templates/REFramework-Dispatcher-Base templates/REFramework-Performer-Finnova   templates/REFramework-Performer-Avaloq -TemplateMode
pwsh -NoProfile -File tests/run-fixtures.ps1
pwsh -NoProfile -File templates/tools/build-commands.ps1 -Check
```

All four run in CI ([`.github/workflows/checks.yml`](.github/workflows/checks.yml)) alongside
`bash -n` on every shipped script and a check that the template workbooks still regenerate.

`build-commands.ps1 -Check` writes nothing; it fails if a generated command no longer matches
its source in [`commands/`](commands/). Drop the `-Check` to regenerate after editing a source.

**The first three check different things, and the third is the one that was missing.** The lint checks
the skills; `-TemplateMode` checks that the rules do not *false-positive* on conformant
scaffolding; [`tests/run-fixtures.ps1`](tests/README.md) checks that each rule still *fires* at
all. Without it, a rule whose pattern stopped matching would report nothing and CI would stay
green — which is how a conformance checker becomes a no-op without anyone noticing.

Then work [`evals/trigger-prompts.md`](evals/trigger-prompts.md) — a skill that does not load is
a skill that does not exist, and trigger reliability is what a user actually experiences. Record
the result, update [`CHANGELOG.md`](CHANGELOG.md), and tag the release.

1. Edit under `.claude/skills/<name>/`. `SKILL.md` is the always-loaded summary; put detail
   in `references/*.md` so it loads only when needed.
2. Keep the frontmatter `description` trigger-shaped — it is the only thing an agent sees
   when deciding whether to load the skill.
3. Cite the estate. Every claim should be traceable to a file under `../Finnova/` or `../Avaloq/`.
   No invented activities, no invented selectors.
4. Opening `rpa-ai-skills` itself in Claude Code or Copilot picks the skills up
   automatically — `.claude/skills/` is auto-discovered, so you can test a change in place.

### On a Finnova or Avaloq library version bump

The library skills document exact argument names, and several are load-bearing — a misspelling
that must be copied verbatim, an `Idx` vs `idx` casing split by activity family. Those are
name/type/direction facts, and re-reading 155 workflows does not reliably catch a changed one.

```bash
# needs the library source projects checked out as siblings of this repo
pwsh -NoProfile -File .claude/skills/project-scaffolding/scripts/check-library-signatures.ps1
#   OK    -> signatures match the library source
#   DRIFT -> re-run with -Generate and READ THE DIFF
pwsh -NoProfile -File .claude/skills/project-scaffolding/scripts/check-library-signatures.ps1 -Generate
```

- `references/activities-signatures.md` in each library skill is **generated**. Do not hand-edit
  it; change the library or re-run the script.
- `references/activities.md` is **hand-written and stays that way.** Only 3 of 155 library
  workflows carry any annotation, so what an argument is *for*, which activity to prefer, and
  what a gotcha costs cannot be generated. The script never touches it.
- **A changed argument name is a breaking change** for every workflow that calls it. Read the
  diff; do not just commit it.
- The script also lists real argument names that appear nowhere in `activities.md` —
  informational, since some are deliberately undocumented internals (the Avaloq `CyberArk/*`
  helpers are marked *"not intended for direct use"*).

It runs in CI too, where the library sources are absent, so it prints an explicit
`SKIPPED:` line and exits 0 — wired up and visible rather than passing vacuously.

### If Copilot doesn't pick a skill up when you open *this* repo

This applies to working **inside `rpa-ai-skills` itself**, where the skills are discovered from
the committed `.claude/skills/` tree rather than installed. In a UC project, use
`npx skills add --agent github-copilot` and let the CLI place the files — a hand-made mirror
there is the wrong fix.

Claude Code auto-discovers `.claude/skills/`. If Copilot doesn't surface a skill for a test
prompt (try: *"implement a new Finnova commission workflow"* — it should reach for `standards`
and `finnova-library` before writing code), mirror the tree into whichever folder your Copilot
version reads, **in addition to** `.claude/skills/`, not instead of it. Which folder that is
depends on the version — `.github/skills/` on older ones, `.agents/skills/` on newer; run a
throwaway `npx skills add … --agent github-copilot` in a scratch directory and copy whatever
path it prints. Keep `.claude/skills/` as the source; a mirror that drifts is worse than no
mirror.
