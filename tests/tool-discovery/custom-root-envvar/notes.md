# `custom-root-envvar`

The same `D:\Install\...` install as `custom-root-registry`, reached the other way: an environment
variable set once per PC, which every script and every session then picks up without anyone
passing a flag.

**Both variables point at the parent folder, not at the executable.** That is the case worth
fixturing, because it is what a person actually types when asked *"where is UiPath installed?"* —
they name the folder they chose in the installer, not a path four levels down ending in
`.exe`. So `UIPATH_STUDIO_PATH=D:\Install` has to work, and it has to find the right one of the
two product folders underneath.

`ProgramFiles` is stubbed to an empty tree so a pass cannot come from the layout search, and
`registry` is absent so it cannot come from there either. The environment variable is the only
thing that can answer.
