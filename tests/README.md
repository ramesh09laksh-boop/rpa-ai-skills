# `tests/` — proof that the checks still work

Four suites, four runners. All are pure PowerShell, change nothing outside a temp directory,
authenticate to nothing, and open no browser — so all four run in CI and all four are always safe
to run by hand.

```powershell
pwsh -NoProfile -File tests/run-fixtures.ps1        # every validate-project rule still fires
pwsh -NoProfile -File tests/run-capture-pin.ps1     # the right projects get pinned, and the
                                                    # restore asks only when it must
pwsh -NoProfile -File tests/run-tool-discovery.ps1  # find-uipath-tools finds it, wherever it is
pwsh -NoProfile -File tests/run-browser-ready.ps1   # the browser check pauses only when a
                                                    # person is really needed
```

**Which suite does a new fixture belong to?** `run-fixtures.ps1` asserts **one directory per
`validate-project` rule**, both ways, and fails on any directory that is not a rule — so a fixture
for a different script lands there as an orphan rule. That is why there is a runner per script
rather than one for everything, and why the next script needing fixtures gets a fifth runner rather
than a folder under `fixtures/`.

**Three of the four assert WORDING, and that is deliberate.** `tool-discovery`, `capture-pin`'s
`decision-*` cases and `browser-ready` all check literal sentences from their script's output, not
only which branch ran. Every defect in this round was a *correct check reporting the wrong
sentence* — *"Studio is not installed"* when it was running, *"may I perform an authenticated
read"* to someone who cannot judge it, *"stage 4–5 needs a live Chrome session"* when Chrome was
ready. A suite that only checked branches would have stayed green through all three.

One shared mechanical lesson, since it cost a green assertion that was testing nothing: **match
with `.Contains`, never `-like`.** In a PowerShell wildcard pattern the backtick is the escape
character and `[`/`]` are a character class, so a needle quoting a command (``` `uip rpa uia` ```)
or a version pin (`[26.10.4]`) silently matches something other than itself.

## `run-browser-ready.ps1` — open the page, or pause, but decide

After stage 3 of a real run the agent stopped with *"stage 4–5 needs a live Chrome session on your
machine"* and waited. Chrome **and** the UiPath extension were already installed on that PC, and
the target needed no login. Nothing required a person.

```
tests/browser-ready/
  ready-no-login/        the demo PC — open the URL and carry on. The only case that exits 0
  ready-login-needed/    open the page, then pause ONCE, and never ask for a password
  extension-missing/     no allowed id in any profile — pause, name the route, change nothing
  extension-disabled/    installed but disable_reasons non-empty — a folder-only check passes
  native-host-missing/   extension present and enabled, and still cannot reach UiPath
  browser-not-found/     ask for the path. Never "not installed"
  login-unknown/         the SDD does not say — ask that one question, assume neither way
  toolchain-not-ready/   `uip rpa uia` is silent — say it is NOT the browser, and do not loop
```

Four seams are stubbed (`-BrowserPath`, `-UserDataRoot`, `-NativeHostManifest`,
`-CaptureSmokeTest`); the browser-profile tree and the native-host manifest are **materialised for
real**, so the profile walking and the manifest parsing are exercised rather than faked.
`extension-disabled` carries `disable_reasons`, which is the shape **current Chrome actually
uses** — the `state` property that every description of that file format keys on was absent from
all ten extensions on Chrome 159.

Two things recorded rather than implied:

- **The browser SEARCH itself is not fixtured.** `browser-not-found` drives the not-found state
  through `-BrowserPath`, because the registry App Paths and default-folder lookup cannot be
  stubbed. It asserts the decision and the sentence, which are identical either way. The search was
  exercised by a real run on this estate's PC, where Chrome came back from registry App Paths.
- **Every case asserts `opened nothing`.** A test suite that opens a browser window on a developer's
  screen — or a CI runner's — is a test suite people switch off.

## `run-tool-discovery.ps1` — the install is not where the list said

`find-uipath-tools.ps1` replaced three hard-coded paths that, on a PC with Studio installed and
running, produced *"Studio is not installed"* and stopped a build two stages short of L3.

So **every case asserts the source, not just the path.** "It found something" is not the
assertion: discovery that fell through to a lucky known layout when the environment variable
should have answered is wrong in a way that only surfaces on the next machine, where the known
layout is absent.

The machine is faked behind the one seam the script was built with — a context object holding a
scriptblock per outside call (the environment, `uip rpa instances list`, `Get-Process`,
`Win32_Service`, the registry uninstall keys, `Get-Command`, and the roots for the layout search).
**The filesystem is not faked**: each case materialises a real tree of 0-byte placeholder
executables, and the layout walking, numeric version sort and beside-Studio derivation run against
it for real. The part that was wrong was the layout logic, and a stubbed `Test-Path` would assert
nothing about it. Because the *roots* are stubbed too, no case can pass by finding the host's own
UiPath install.

```
tests/tool-discovery/
  old-layout/                      UiPath\Studio\ with both exes; Robot comes from beside-Studio
  platform-layout-two-versions/    UiPathPlatform\<product>\<version>\, two versions — newest wins
  custom-root-registry/            a custom root found via an InstallLocation, no drive scan
  custom-root-envvar/              the same root via UIPATH_STUDIO_PATH, pointing at the PARENT folder
  parameter-overrides-everything/  every other source armed and pointing elsewhere; the parameter wins
  nothing-found/                   the exact "not found, checked …" wording, and never "not installed"
  running-studio-helm-ignored/     instances list reports the CLI's own Helm backend — not Studio
  robot-service-platform-27/       `UiPath RobotJS Service`, where the string "UiRobot" never appears
  agents-md-recorded/              source 3: a path an earlier session recorded, read back
  agents-md-stale/                 the same, gone stale — noted, stepped over, never fatal
```

Each case is a `case.json` (the fake machine and what to expect) plus a `notes.md` saying what it
is for; **both are required** and a case missing either fails the run. Paths inside a case are
written with a `{WORK}` token for the materialised tree, so a fixture reads as a path rather than
relying on what looks relative.

The last four cases came from **running the script on a real machine**, not from reasoning about
it — the Helm instance and the 27.0 service naming each falsified a line of the specification.
`running-studio-helm-ignored/notes.md` and `robot-service-platform-27/notes.md` have the detail.
`custom-root-registry/notes.md` records the matching honest limit: on that machine the registry
source finds the `UiPath Platform` entry and gets **no path** from it, so the suite proves the
source works, not that it would have saved that PC.

Verified non-vacuous the way this directory asks: breaking the newest-first sort (deleting
`-Descending`) fails 4 assertions in `platform-layout-two-versions` and nothing else, and restoring
it returns the run to 84 passed.

## `run-capture-pin.ps1` — and why it is not under `fixtures/`

`set-capture-pin.ps1` has two ways to be wrong, and only one of them is loud:

| | |
|---|---|
| It does not pin a project that captures | `uip rpa uia` lists zero subcommands, which reads as a broken CLI. Noticed eventually, after an afternoon |
| It pins a project that captures nothing | **Silent.** A Dispatcher gains a dependency it never loads, and nothing downstream complains |

So `tests/capture-pin/<case>/` holds a real `project.json` — taken from the shipped templates,
not hand-written — plus a `case.json` saying what to expect and an `expected.project.json` to
compare against byte for byte. The golden files were spliced by hand: one generated by the script
under test would prove only that the script is deterministic.

```
tests/capture-pin/
  performer-finnova-unpinned/   Activities [26.10.6], no CLI  -> both must come out [26.10.4]
  performer-web-only/           no Swisscom library; classified by its Web_Nav_System/ folder
  performer-crlf/               the same, with CRLF endings — what Studio writes on Windows
  dispatcher-untouched/         must come out byte-identical
  already-pinned/               idempotent — a second run must change nothing
```

**`performer-crlf` is the one whose absence hurt.** The insertion anchors ended `[ \t]*$`, and
under `(?m)` .NET's `$` matches *before* the `\n` of a CRLF pair — so the `\r` matched neither
`[ \t]*` nor `$`, the anchor failed, and `set-capture-pin` exited *"could not find a place to add
UiPath.UIAutomation.CLI"* on an ordinary `project.json`. **The CLI package could not be added to a
CRLF project at all.**

It was found **by accident**: the suite had passed for days against those exact fixtures because the
working copy held LF, and a rebase re-materialised them as CRLF — git had been warning *"LF will be
replaced by CRLF the next time Git touches it"* on every commit. Six cases failed at once.

So the ending is now an **explicit input** rather than whatever git last did: `case.json` takes
`"lineEndings": "crlf"` and the runner rewrites the materialised copy before invoking the script.
A fixture cannot rely on arriving with the endings it was written with, and a test whose coverage
depends on which day git touched it is not a test. The golden comparison is unaffected — `Read-Text`
normalises CRLF to LF before comparing — so this case shares `expected.project.json` with
`performer-web-only`: same content, different bytes, and only one of them used to work.

Each case also asserts **by name** that no other dependency pin moved and that
`mustRestoreAllDependencies` is unchanged. The byte comparison covers both, but a failure reading
*"mustRestoreAllDependencies CHANGED"* is worth more than one reading *"the files differ"* —
those are the two things `AGENTS.md` says a capture fix must never touch.

### `decision-*` — does the restore need asking about, and is the right thing said?

A pin written without a restore is **not in effect**: `uip rpa uia` still lists zero subcommands
and capture still does not work, while the diff looks fixed. So `-AutoRestore` narrows the
ask-first question to the one case that actually authenticates, and these six cases pin every
branch of that decision.

```
tests/capture-pin/
  decision-cache-hit/              every dependency cached -> run, no question, even unsigned-in
  decision-public-feed/            no Orchestrator feed    -> run, no question
  decision-consent-recorded/       Orchestrator feed + a recorded yes -> run, restate the scope
  decision-consent-missing/        Orchestrator feed, no yes -> do NOT run; print the question
  decision-not-signed-in/          token expired -> STOP, do not attempt it, point at /connect
  decision-package-not-on-feed/    restore fails NU1101 -> name it, stop, pin unchanged
  decision-restore-proves-capture/ restore + smoke test pass -> "Capture is ready"
```

**The assertion is the wording, not just the branch.** For a non-developer the question *is* the
deliverable: *"may I perform an authenticated read against the Orchestrator-hosted feed?"* is
unanswerable, and *"may I download UiPath packages, which signs in with your UiPath account?"* is
not. A case that only checked which branch ran would stay green while the sentence rotted, so each
case lists `contains` / `notContains` of literal strings from the script's own output.

Four readings feed the decision — the NuGet cache, the configured sources, the login state and the
project's recorded consent — and each is a parameter on the script precisely so this is fixturable
with **no NuGet, no feed and no tenant**. Three things worth knowing about how:

- **`.Contains`, not `-like`.** In a PowerShell wildcard pattern the backtick is the escape
  character and `[`/`]` are a character class, so a needle quoting a command (``​`uip rpa uia`​``) or
  a version pin (`[26.10.4]`) silently matches something other than itself. This cost one green
  assertion that was not testing anything.
- **`-PackageSource` is a semicolon-separated string, not an array.** `pwsh -File` binds only the
  *first* value of an array parameter and hands the rest to the next free positional slot — which
  here was `-Version`, producing a pin of `[C:\ProgramData\UiPath\Packages]` and an unparseable
  `project.json`. The fixture caught that.
- **Two cases need the restore to actually run**, so they put a **fake `uip`** in the case's own
  temp directory and on `PATH`. PowerShell resolves a bare `uip` to a `uip.ps1` in a `PATH`
  directory on every platform, so this works on the Linux CI runner with no shell script and no
  `chmod`, and nothing outside the temp directory is touched. **No real restore runs anywhere in
  this suite** — CI authenticates to nothing.

`decision-package-not-on-feed` additionally asserts `pinAfter` and `mustRestoreAllDependencies`,
because the tempting fix for *"the feed does not have 26.10.4"* is to pin what the feed does have.
A different UI Automation version is a different capture tool.

**It must not move under `tests/fixtures/`.** That suite asserts one directory per
`validate-project` **rule** and fails on any directory that is not one, so a fixture for a
different script would be reported there as an orphan rule.

## Why the rule fixtures exist

CI used to check one thing about the checker: that `templates/` produces zero findings. That
proves a rule does not **false-positive**. It proves nothing about whether the rule still
**works**.

A rule whose regex stopped matching — a renamed activity, a reworded placeholder, a refactor
that moved the text it keys on — would go on reporting nothing, and CI would stay green.
`validate-project.ps1` would quietly become a 42 KB no-op, and the first symptom would be a
silent failure reaching production. Which is the exact class of defect every rule in it exists
to catch.

So each rule gets a pair, and **both directions are asserted**:

| | |
|---|---|
| `bad/` | the rule **must** appear among the findings |
| `good/` | the rule **must not** appear |

## What `good` means, precisely

**"This rule is silent", not "no findings at all".** Other rules may legitimately fire on a
fixture: a project built to trip exactly one rule and nothing else would have to be a complete
conformant project per rule, and nobody would maintain 31 of those. The assertion is per-rule,
and this is stated rather than left to be discovered.

## Layout — the fixture *is* the diff

```
tests/
  run-fixtures.ps1          the runner
  lib/New-ConfigWorkbook.ps1  TSV -> Config_<ENV>.xlsx, at test time
  fixtures/
    _base/                  a minimal conformant Windows project. Reports ZERO findings.
    <rule>/
      notes.md              what the rule catches, and what the cases differ by
      bad/                  overlay — the rule must fire
      good/                 overlay — the rule must be silent
      bad-<variant>/        optional: another trigger SHAPE
      good-<variant>/       optional: another thing it must stay silent on
```

### One case per trigger shape

A rule with more than one way to fire needs **one case per shape**. A single fixture carrying
both would stay green when one of them broke — the assertion is on the rule id, so either
trigger satisfies it.

`unresolved-mock` is the live example: it fires on the `[MOCK]` text marker **and** on a
declared mock (`Mock*/` folder, or a `Mock-*` / `Mock_*` file name), so it has `bad` and
`bad-declared-mock`. `leaf-body-stub` has `good-declared-mock` for the matching carve-out —
the declared mock it must *not* report.

`bad` and `good` (or at least one `bad-*` and one `good-*`) are required; a rule with only one
side fails the run.

Each case is **the base plus an overlay**. Copying a whole project per case would bury the one
difference that matters in ten identical files; this way the fixture directory *is* the diff,
and reviewing a fixture means reading three lines rather than a project.

`_base` reporting zero findings is what makes that work — it is the fixed point every overlay
is measured against. If a new rule fires on the base, the base is wrong, not the rule.

### Config is TSV, not `.xlsx`

`Sheet<TAB>Name<TAB>Value`, built into a workbook at test time by `lib/New-ConfigWorkbook.ps1`.
Committing 60-odd binary `.xlsx` files would make the fixtures unreadable and unreviewable,
which defeats the point of having them.

- `Data/Config.tsv` — used for **both** environments.
- `Data/Config_TST.tsv` / `Data/Config_PRD.tsv` — override one environment. This is what the two
  parity rules need.

All three sheets (`Settings`, `Constants`, `Assets`) are always created with a header row, even
when no rows target them: `assets-empty` distinguishes an **empty** Assets sheet from a
**missing** one.

### `fixture.json` — only when the default will not do

```json
{
  "projects": ["Dispatcher", "Performer"],
  "remove": [".gitignore"],
  "touch": ["Exceptions_Screenshots/stray.png"],
  "args": ["-TemplateMode"]
}
```

| Key | Default | For |
|---|---|---|
| `projects` | `["Proj"]` | `queue-name-match`, the only cross-project rule. With more than one, the overlay is nested per project name. |
| `remove` | `[]` | `not-a-project` (removes `project.json`), `missing-gitignore` (removes `.gitignore`) — a fixture that needs the base to be *less* complete. |
| `touch` | `[]` | a file the fixture needs but **cannot commit**, because this repo's `.gitignore` ignores it and should keep doing so. `run-output-clean` needs a stray file under `Exceptions_Screenshots/`, which is ignored as a data-protection backstop — those are screenshots of logged-in banking sessions. The runner creates it at test time rather than the `.gitignore` being weakened for a test. |
| `args` | `[]` | extra switches for `validate-project.ps1`. |

Every other fixture file is a committed, reviewable file. Check that it stays that way:

```powershell
Get-ChildItem tests -Recurse -File -Force | ForEach-Object { git check-ignore $_.FullName }
# expect: no output. A fixture git ignores is a fixture CI never sees.
```

## Adding a rule

1. Write the rule in `validate-project.ps1`.
2. Create `tests/fixtures/<rule>/bad/` and `good/`, plus `notes.md`.
3. Run the suite (36 rules, 81 assertions as of the `invoke-argument-unbound` addition). **A new rule with no fixture
   directory fails the run** — the coverage check
   compares the rule ids it can find in the checker against the fixture directories, both ways.
   That is the half that makes the suite hard to cheat: without it, adding a rule and no fixture
   leaves the suite green and the new rule untested, which is the same hole one rule along.

If you cannot write a failing fixture for a rule, say so rather than deleting the rule or
faking the fixture.

## Coverage, and what is honestly not covered

36 rules, 36 fixture directories, 81 assertions. Four things inside existing rules are **not**
exercised, and are recorded here rather than implied:

- **`object-repository-not-shared`, the git-ignored branch.** The rule has two halves: `.objects/`
  holding no descriptors, and `.objects/` holding descriptors that `git check-ignore` reports as
  ignored. Fixtures are materialised in a temp directory outside any repository, so git cannot be
  asked. The first half is covered; the second is not.
- **`secret-argument-string`, both carve-outs.** The rule must stay silent on an argument named
  `*Credential*` (this estate names those after the Orchestrator *asset*, which is legitimately a
  String) and on anything passed to `AssetName=`. Neither carve-out is fixtured; both are
  load-bearing on real estate code, and breaking one would make the rule cry wolf rather than go
  quiet — a failure the `good` case would not catch.
- **`card-instance-unbound`, a card nested inside another card's `Body`.** Each card is scoped to
  a disjoint region — its own tag up to the next card's tag — so an outer card's binding written
  *after* a nested inner card would not be seen. One card per leaf workflow is the estate's shape
  and nesting cards is its own anti-pattern, so this is recorded rather than engineered around.
  The property-element branch and the two-cards-in-one-file case **are** now covered
  (`bad-property-element-null`, `bad-second-card-unbound`, `good-property-element`).
- **`invoke-argument-unbound`, the argument-default carve-out.** The rule skips an `in_`/`io_`
  argument for which the callee records a default, because omitting a defaulted argument at the
  call site is deliberate. Neither form of default — a `this:<Class>.<arg>="…"` attribute on the
  root element, or an `<x:Property.Attributes>` block — is fixtured, because **no XAML this repo
  ships carries an argument default**, so there is nothing to copy from and a hand-written guess
  would assert the guess rather than Studio's output. The rule is a warning, so being wrong here
  is a readable nuisance rather than a failed build. `invoke-argument-unbound/notes.md`.

Several rules also cover more trigger shapes than their fixture exercises —
`template-default-left` alone covers the `[UC-SPECIFIC — replace]` marker, the
`<PROJECT-NAME-TBD-ask-team>` name, the stock `ProcessABCQueue`, the stock
`logF_BusinessProcessName`, and two template GUIDs. Where the shapes share one code path, one
case is enough; where they are **separate branches**, add a `bad-<variant>` (see above). That
distinction is why `unresolved-mock` has two cases and `template-default-left` has one.

## Fixtures are not a substitute for a real project

The fixtures prove each rule still *fires*. They cannot tell you whether it fires on the right
things, because every fixture was written by the same person as the rule. Running the checker on
a real Windows project is a different test, and it has now found three defects the suite could
not:

- `leaf-body-stub` reported 6 declared mocks (`Mock_System/Mock-*.xaml`) alongside 1 true
  positive — noise that would have got the rule suppressed, hiding the true positive with it.
- `unresolved-mock` reported **nothing** on a project with a 22-workflow mock layer, because
  none of those files carried the `[MOCK]` string.
- `card-instance-unbound` reported **5 of 7** unbound Application Cards, silently missing the two
  that Studio had serialised as `InUiElement="{x:Null}"` — including the file that threw in both
  failed runs. All three fixtures were hand-written, so none of them carried Studio's explicit-null
  form, and the rule's presence-only match carved out exactly the cards most worth reporting.

All three are fixed, and all three now have fixtures (`bad-explicit-null` for the last).
**Re-run against a real project after changing a rule** — not instead of the suite, after it.

A packed `.nupkg` is a usable stand-in when the project folder is gone: `Expand-Archive` it and
point the checker at `content/`. That is how the calibration above was done, against the pre-fix
and post-fix packages of the same project — 7 findings and 0 respectively. Expect
`object-repository-not-shared` from an extracted package regardless; `.objects/` is not in it.

## Verifying the suite is not vacuous

A test suite that cannot fail is worth as much as a rule that cannot fire, so check it the same
way — break something and watch it go red:

```powershell
# 1. break a rule's pattern, e.g. <ui:(AppendRange|WriteRange)\b -> ...ZZZ
#    expect: FAIL classic-excel-write bad - DID NOT FIRE, exit 1
# 2. add an Add-Finding for a rule id with no fixture directory
#    expect: MISSING fixtures for: <id>, exit 1
```

Both were run against this suite and both failed as required; restore the file afterwards and
confirm the clean run is back to 77 passed.
