# `parameter-overrides-everything`

Source 1 is *"the person said so. Always wins"*, and a precedence rule is only real if something
is there to lose to.

So every other source is armed and pointing at `Elsewhere/`: the environment variable, two
registry entries, a running process for each product, and a valid known layout under
`ProgramFiles`. A third install sits at `D_Install/`, and that is the only one passed as a
parameter.

Both products must come back from `D_Install` with `source = parameter`. If the ordering is ever
rearranged — the running process is tempting to promote, because it is the most *exact* source —
this case fails, which is what should happen: exactness is not the ranking. Someone typing a path
is answering a question, and the answer wins.
