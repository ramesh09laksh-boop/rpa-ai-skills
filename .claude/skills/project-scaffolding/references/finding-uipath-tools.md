# Finding Studio and UiRobot — `scripts/find-uipath-tools.ps1`

**A missed install path is not an absent product, and must never be reported as one.**

`preflight` used to test three fixed paths under `...\UiPath\Studio\`. On a PC with Studio
installed at `C:\Program Files\UiPathPlatform\Studio\27.0.207-cloud.26361\` — the layout this repo
had *already recorded* for a robot — that produced *"Studio is not installed"*, and a build
stopped two stages short of **L3** because of it. Machines in this estate also install to other
drives and custom folders (`D:\Install\...`), which no list of defaults can cover.

So one shared discovery function answers "where is it?" for `preflight`,
`report-execution-log.ps1` and anything else that needs a path.

## The search order

It asks the machine in order of how much the answer can be trusted, and **reports which source
answered**. First hit wins.

| # | Source | Why |
|---|---|---|
| 1 | `-StudioPath` / `-RobotPath` — a file **or a folder to search** | The person said so. Always wins |
| 2 | `UIPATH_STUDIO_PATH` / `UIPATH_ROBOT_PATH` | Set once per PC; every script and session picks it up |
| 3 | The project's `AGENTS.md` **Environment** block (`Studio path`, `UiRobot path`) | Recorded by an earlier session on this PC |
| 4 | A running process — `uip rpa instances list` → `ProcessId` → image path, then `Get-Process` by name | Exact, any drive, any folder |
| 5 | The Robot **Windows service**, via the folder its binary lives in (Robot only) | Exact for service-mode installs, any drive |
| 6 | **Registry** uninstall entries — HKLM + HKCU, both bitnesses → `InstallLocation` | Finds `D:\Install\...` without scanning |
| 7 | `PATH` (`Get-Command`) | Cheap |
| 7b | **Beside the Studio install** (Robot only) | UiRobot ships next to Studio in the old layout and under `Robot\<version>\` in the new one |
| 8 | The known layouts, **newest version first** | The common defaults |
| 9 | `-SearchRoot <folder>`, bounded | The answer to *"give me the path, or the parent folder"* |

Known layouts, with `<root>` = `Program Files`, `Program Files (x86)`:
`<root>\UiPathPlatform\Studio\*\`, `<root>\UiPathPlatform\Robot\*\`, `<root>\UiPath\Studio\`
(which holds UiRobot too), `%LOCALAPPDATA%\Programs\UiPath\Studio\`.

**Why 7b sits where it does.** It is a *derived* guess, so it ranks below the service and the
registry, which are exact. It ranks above the layout search because it is a better-aimed guess:
the matching version folder is one `Test-Path` away from a Studio path already in hand.

## How to call it

```bash
pwsh -NoProfile -File scripts/find-uipath-tools.ps1                       # human-readable
pwsh -NoProfile -File scripts/find-uipath-tools.ps1 -Json                 # for a script
pwsh -NoProfile -File scripts/find-uipath-tools.ps1 -ProjectPath <dir>    # enables source 3
```

```powershell
# dot-sourced, which is how preflight and report-execution-log use it
. scripts/find-uipath-tools.ps1
$studio  = Find-UiPathStudio
$UiRobot = (Find-UiPathRobot -StudioResult $studio).Path
```

Each result carries `Found`, `Path`, `Version`, `Source`, `SourceLabel`, `Checked`,
`Alternatives`, `Notes` and `Message`.

## The five rules it exists to hold

1. **It does not scan drives.** Slow on network-mapped and large drives — people here run from
   `U:\` — and sources 4–6 find custom folders without it. When everything fails, **ask** for the
   path or the parent folder and search only there.

2. **"Not found" is never "not installed."** The message names every source checked and ends in a
   question:

   > UiPath Studio not found. Checked: `<every source>`. If it is installed, give me the path, or
   > set `UIPATH_STUDIO_PATH`.

   *Not found* is a statement about the search; *not installed* is a statement about the machine,
   and the search cannot support it. This is asserted on the exact wording in
   `tests/tool-discovery/nothing-found/`.

3. **Newest version wins, and the others are stated.** Versions compare as **numbers**, not as
   strings — `27.0.207-cloud.26361` over `26.0.204-cloud.25540` — and a second install is a fact a
   person needs told, not one to quietly pick from. Pass `-StudioPath` to choose the other.

4. **A recorded path is a cache, not a promise.** Source 3 that no longer resolves is noted and
   stepped over, never trusted and never fatal. The `standards` skill,
   `references/end-to-end-run.md` records `C:\Program Files\UiPath\Studio\` being correct on
   2026-11-04 and an **empty directory** on 2026-11-05 — the install moves.

5. **An explicit parameter that resolves to nothing is an error, not a fall-through.** The person
   typed it a moment ago; searching on would quietly report a different path than the one asked
   for.

## Two traps found by running it, not by reasoning about it

**`uip rpa instances list` is not proof Studio is running.** It also lists the CLI's own headless
Studio — `UiPath.Studio.Helm.exe` under `%LOCALAPPDATA%\UiPath\Helm\`, which `uip rpa run`
provisions for itself — indistinguishably from a real instance. On 2026-12-15, on a PC where
Studio was **not** running, the first version of this script reported Studio *found, at the Helm
path, version 26.10.0-cloud.25647*. That swaps one false claim for another. The image name is now
checked, and a Helm-only instance is reported as exactly that — including by `preflight`, whose
Studio-instance line used to say *"N running, none with a project open"* and send people to a
window that was not on screen.

**The 27.0 robot service is not called "UiRobot".** It is `UiPath RobotJS Service`, running
`UiPath.RobotJS.ServiceHost.exe`; the string `UiRobot` appears nowhere in the service record, so
matching on it found nothing on the very machine source 5 exists for. The match is on *a UiPath
robot service*, and the answer comes from **the folder its binary lives in**. The
`UiPath.Connected.Updater.Service` must not match, and does not.

**And one honest limit.** That same installer writes `UiPath Platform` with `InstallLocation`,
`UninstallString` and `DisplayIcon` all empty or pathless (`MsiExec.exe /I{A05F4C21-…}`), so
source 6 returns **nothing** on that machine. It still earns its place — it is cheap, and it is
the only source that finds a custom folder when nothing is running — but it is not what saved the
demo PC.

## Reading `uip` output

**Stdout only.** `uip` writes timing lines such as `[perf] process enumeration…` to **stderr**,
and Windows PowerShell 5.1 renders any native stderr as a red `NativeCommandError` that reads like
a crash. It is noise. Key the outcome on the parsed JSON or the exit code — **never** on stderr
being non-empty. The `standards` skill, `references/troubleshooting.md`.

## Record what was found

Path, version **and the source that found it**, in the project's `AGENTS.md` **Environment** block
and in `Documentation/Progress.md` — which is what lets source 3 skip the search next session. The
`uc-delivery` template ships both rows as *"found by preflight"* rather than a default path, on
purpose: a plausible default gets copied, looks answered, and fails as *"UiRobot is not
installed"*.

## Tests

`tests/run-tool-discovery.ps1` — 84 assertions over 10 cases, each asserting the **source** as
well as the path. `tests/README.md` has the case list and how the machine is faked.
