# `extension-disabled`

The harder half of `extension-missing`: the extension **is** installed, so a folder-only check
passes, and it is **disabled**, so capture still cannot work.

The fixture carries `disable_reasons: [1]`, which is the shape **current Chrome actually uses**.
The `state` property that every description of this file format keys on was absent from all ten
extensions on Chrome 159 - see the `web` skill, `references/browser-extension-ids.md`. A check
written against `state` alone reports *"enabled state could not be read"* here and in
`ready-no-login` alike, which makes it useless in both directions.

`extensionEnabled: "no"` is asserted separately from the decision, so a regression that gets the
decision right for the wrong reason still fails.

