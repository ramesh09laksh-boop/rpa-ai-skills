# `decision-consent-missing`

Case 4: **the one case that genuinely needs a person**, and the only one of the five where the
script stops short of the restore.

The project here records *"ask me each time"*, which is the answer that keeps the old behaviour.
A project with **no** recorded answer lands in exactly the same place — both are "not a recorded
yes", and `Progress.md` is read for a recorded `yes` rather than for an absence.

**The assertion is the wording, and that is the point of the case.** The question has to be
answerable by the person being asked:

| | |
|---|---|
| Unanswerable | *"May I run `uip rpa restore`? The feed is Orchestrator-hosted so it performs an authenticated read."* |
| Answerable | *"Some steps need to download UiPath packages from the company's package server, which signs in with your UiPath account. May I do that automatically for this project whenever a package is missing? (yes / ask me each time)"* |

Both describe the same action. The first one is what the demo asked, and a question a person
cannot judge is not consent — it is a prompt they will approve or refuse for reasons unrelated to
what is happening.

**Exit 0, not 1.** Nothing failed. `project.json` is written and correct, and the run says so, so
that waiting for an answer is not mistaken for a broken pin. What it also says — because this is
the trap that made the whole of Part F necessary — is that **the pin does not take effect until
the packages are restored**, so capture will keep reporting no subcommands until then. A pin that
is written but not in effect is the worst of both worlds: it looks applied and does nothing.
