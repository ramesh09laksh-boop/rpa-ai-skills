# Reading the preflight result — `SKIP` is not `OK`

Preflight prints four states, and the one that gets misread is `SKIP`:

| | Means |
|---|---|
| `OK` | checked, and it passed |
| `FAIL` | checked, and it failed — blocking, with the fix on the next line |
| `WARN` | checked, and it is a problem you may proceed past knowingly |
| **`SKIP`** | **not checked at all.** Nothing is known about it either way |

**A `SKIP` is an open item that a person has to verify.** It is not a pass, and "0 blocking" in the
summary does **not** mean the environment is good — it means nothing blocking was *found among the
checks that ran*.

This matters most for the robot-side prerequisites, which **cannot** be checked from a developer
machine and therefore always `SKIP`: whether the robot version supports the package pins, whether
the robot's own package sources reach both the UiPath packages and the Swisscom libraries, whether
it is an unattended robot with an interactive Windows session, whether the browser extension is
installed for the **service account's** profile, and whether the application is reachable from the
**robot machine**. Every one of those has failed a real run somewhere, and each fails confusingly —
usually as a selector timeout rather than a clear message.

So: **list every `SKIP` back to the user as something they must confirm**, name who can confirm it
(usually whoever owns the robot or the Orchestrator folder), and say that you are proceeding with
it unverified. Do not report a preflight with SKIPs as "environment ready". Detail: the `standards`
skill, `references/end-to-end-run.md` Part 1.

**And do not report the count.** *"Five preflight SKIPs"* was in a real stage report and told the
person nothing they could act on. On the ⏸ line of the report it is one line per thing somebody has
to confirm, naming who; the count belongs in the detail underneath. `references/reporting.md`.

## A `WARN` about a path is not a `FAIL` about the product

Two preflight lines look like absences and are not:

| Line | What it actually means |
|---|---|
| `WARN UiPath Studio  UiPath Studio not found. Checked: …` | Every discovery source was tried and none answered. **Ask for the path** — do not tell anyone Studio is not installed. The `project-scaffolding` skill, `references/finding-uipath-tools.md` |
| `WARN UiRobot  UiRobot not found. Checked: …` | The same, and it blocks **nothing before stage 7b** — `UiRobot pack` at L2b and the L4-local run are the only things that want it. `uip rpa run` needs no robot at all |

Both print the real parameter to pass (`-StudioPath` / `-RobotPath`) and the environment variable
that answers once for the PC (`UIPATH_STUDIO_PATH` / `UIPATH_ROBOT_PATH`). The hint used to name
`--studio-dir`, which this script never had — so the one actionable thing in the message was
unusable.

## `Studio instance` is about a window, not an install

`OK UiPath Studio` and `WARN Studio instance` together mean *"it is installed; it is not open with
this project."* That has a one-line fix (`uip rpa studio start`, then open the project) and is
neither an L3 failure nor an absence.

Note that `uip rpa instances list` reporting an instance does **not** prove Studio is on screen: it
also lists the CLI's own headless `UiPath.Studio.Helm.exe`, which `uip rpa run` provisions for
itself. Preflight now says which it found, because *"1 running, none with a project open"* sent
someone looking for a window that did not exist.
