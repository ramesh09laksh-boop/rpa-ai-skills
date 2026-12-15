# `platform-layout-two-versions`

The layout the demo run actually had, and the one the old fixed-path list missed entirely:

```
<root>\UiPathPlatform\Studio\<version>\UiPath.Studio.exe
<root>\UiPathPlatform\Robot\<version>\UiRobot.exe
```

Two versions are installed because that is what the estate looks like —
`standards/references/end-to-end-run.md` records `26.0.204-cloud.25540` on one machine and this
repo's own PC now runs `27.0.207-cloud.26361`, with the installer keeping both trees.

**The version assertions are the point.** `26.0.204-cloud.25540` sorts *after*
`27.0.207-cloud.26361` under a plain string comparison in the general case (`9.x` vs `10.x`), so
picking the newest install cannot be done by sorting folder names as text. The case asserts the
chosen version, not just the chosen path, and asserts that the other install is reported in
`Alternatives` — a machine with two Studios is a thing a person needs told, not a thing to
silently pick from.

`Robot` is expected from `beside-studio`: the matching version folder under `Robot\` is derived
from the Studio path rather than re-searched, which is the second half of the UiRobot rule
(`old-layout` covers the first).
