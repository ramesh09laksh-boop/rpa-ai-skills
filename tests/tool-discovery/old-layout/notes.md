# `old-layout`

`C:\Program Files\UiPath\Studio\` with both executables in it — the layout the three fixed paths
in the old `preflight` section 5 were written for. It still has to work; the fix is additive.

It also pins the **first half of the UiRobot rule**: in this layout UiRobot sits *beside* Studio,
so the Robot is expected to come back from `beside-studio` rather than from the known-layout
search. The two are indistinguishable by path here — both end at the same folder — so the
`source` assertion is the only thing separating "derived it from the Studio we just found" from
"walked the layouts again and got lucky". That distinction is what keeps the rule working on a
machine where the layout list is wrong.
