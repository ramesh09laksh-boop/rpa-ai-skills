# `custom-root-registry`

Some machines in this estate install to another drive and a custom folder — `D:\Install\...`. No
list of default paths can cover that, and recursively scanning drives is exactly what this script
must not do (people run from network-mapped `U:\`).

The registry uninstall entries are the answer: an MSI that installed to `D:\Install\UiPath`
records that folder in `InstallLocation`, so the location is **read**, not searched for.

The fixture folder is called `D_Install` because a test cannot create a `D:\` — and it does not
need to. What is under test is that the install is **outside every known layout** and is found
anyway. `ProgramFiles` is stubbed and deliberately contains nothing but a placeholder file, so a
pass here cannot come from the layout search.

Two entries are present so the `DisplayName` match is doing something: an unrelated product
pointing at the empty `ProgramFiles` must not be followed.

`Robot` comes back from `beside-studio`, not from the registry — the entry is named
*UiPath Studio*, which the Robot's own name list does not match. That is correct and worth
keeping: it proves the Robot's fallback chain works when only Studio is registered.

**Honest limit, from the real machine.** On the PC this was verified on, the 27.0 platform
installer writes `UiPath Platform` with `InstallLocation`, `UninstallString` and `DisplayIcon` all
empty or pathless (`MsiExec.exe /I{A05F4C21-…}`), so this source returns **nothing** there and the
layout search answers instead. The source still earns its place — it is cheap, and it is the only
one that finds a custom folder when nothing is running — but it is not the one that saved the
demo PC, and this file says so rather than implying the suite proves more than it does.
