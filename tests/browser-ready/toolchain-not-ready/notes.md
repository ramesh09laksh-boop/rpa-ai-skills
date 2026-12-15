# `toolchain-not-ready`

**Static checks pass, the capture tool does not.** `uip rpa uia` lists no subcommands.

The assertion is that the report **says it is not the browser**. Everything the person just
confirmed - Chrome, the extension, the profile - is fine, and sending them back to look at it again
is the loop the brief asks this not to do. The cause is the capture pin or a missing Studio
session with the project open, and the sentence says so and points at
`references/capture-troubleshooting.md`.

Note what this row implies about the whole script, stated in `check-browser-ready.ps1` as well:
this is a **toolchain** check, not a page check. Reading the live page would mean hand-calling the
internal selector-building `uia` CLIs, which `AGENTS.md` and the co-versioned package docs
forbid. So the static checks decide *ready* versus *needs a person*, and **the first real capture
is the functional proof** that the extension talks to the page.

