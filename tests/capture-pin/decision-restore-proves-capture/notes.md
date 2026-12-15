# `decision-restore-proves-capture`

The last step, and the one that makes the whole of Part F mean something: **after any restore,
prove it took effect.**

"The restore succeeded" is not the claim anyone cares about. "Capture works" is, and the two have
come apart before — a correct pin plus a successful restore still lists zero subcommands when no
Studio instance has the project open. So the smoke test is re-run and the result is reported in
words a non-developer can act on:

| | |
|---|---|
| It lists subcommands | **"Capture is ready."** |
| It does not | **"The packages are pinned and downloaded, but capture still isn't working, because …"** — with the reason, not a shrug |

This case covers the first. The fake `uip` answers `restore` with success and `uia` with the boxed
subcommand list the smoke test matches — note that the box-drawing character is built with
`[char]0x2502` rather than pasted, so the fixture file stays plain ASCII and cannot be broken by an
encoding change on the way through git.

The second row is not fixtured as its own case and is covered by the live path instead: it is the
branch that fires whenever Studio is not open, which is most runs on a developer machine, and the
`-AutoRestore` wording for it also names the Studio 27.x versus `26.10.4` pairing as the first
suspect when Studio *is* open. Recorded here rather than implied.

`pinAfter` is asserted on the success path too, for the same reason as on the failure path: the
restore is not allowed to rewrite the pin in either direction.
