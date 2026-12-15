# `decision-package-not-on-feed`

Case 6: the restore **runs**, and fails for the one reason that must never be worked around.

This is the only case in the set where the thing being tested is what the script does **after** the
decision, so it needs the restore to actually execute. It does, against a **fake `uip`** written
into the case's own temp directory and put on `PATH`. PowerShell resolves a bare `uip` to a
`uip.ps1` in a `PATH` directory on every platform, so this works on the Linux CI runner with no
shell script and no `chmod`, and nothing outside the temp directory is touched.

The fake prints a real `NU1101` line and exits 1.

**What must happen, and why each half is asserted:**

| | |
|---|---|
| Name the package and version | *"UiPath.UIAutomation.Activities and UiPath.UIAutomation.CLI must both be at 26.10.4, and the package server does not have one of them"* — a person can take that to whoever administers the feed. `NU1101` alone cannot be taken anywhere |
| **Stop** | `exitCode: 1`, and `notContains` asserts no *"Capture is ready"* anywhere. The worst outcome here is a run that reports success because the pin is correct |
| **`pinAfter: "[26.10.4]"`** | the pin is still exactly what it was. **Not** lowered to a version the feed happens to have |
| **`mustRestoreAllDependencies` unchanged** | asserted by name, because `AGENTS.md` names it by name |

The last two are the point. The tempting fix for *"the feed does not have 26.10.4"* is to pin
something the feed does have, or to switch off the flag that makes the restore strict. Both make
the error go away and neither makes capture work: a different UI Automation version **is a
different capture tool**, and the version this estate actually ran a capture on is the only one
the pin is allowed to name. Changing it needs a run that proves the new one, not a restore that
stopped complaining.

There is no code path that rewrites `project.json` after the restore — the edit happens before it
and never again — so `pinAfter` is asserting a structural property rather than a behaviour. That is
deliberate: it is cheap, and it fails loudly if anyone ever adds a "helpful" fallback.
