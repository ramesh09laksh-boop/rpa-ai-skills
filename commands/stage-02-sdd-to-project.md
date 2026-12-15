---
description: Stage 2 — create the project from the right REFramework template and instantiate it. Optional argument, the SDD file or the UC number.
argument-hint: "[SDD file or UC number]"
---

The SDD or UC number, if one was given: `$ARGUMENTS`. If it is empty, ask which solution design
to work from before doing anything else.

**Load the `uc-delivery` skill and run its stage 2.** It owns the gate (**L3**, and the project
folder renamed off the template's name), the evidence ladder and the safety rails. Load
`project-scaffolding` for the template choice, the fetch, the skeleton and the checker.

- Choose **Dispatcher-only / Performer-only / both** from the SDD and fetch the matching
  template(s).
- **Carry the config-format and credential decisions forward from the SDD. Do not re-ask them**
  if they are already recorded there. Ask only for the project name and the shared Orchestrator
  queue name, and only if they are still unsettled.
- Work the instantiation checklist in `project-scaffolding`,
  `references/instantiating-templates.md`.

**The rename is the step with no symptom, so do it deliberately and early.** The fetch lands
each template in a folder named after the *template*, because that is the only name the script
has. The project compiles, packs, publishes and runs perfectly well under that name, so nothing
downstream ever forces the rename and it survives to review. Once the project name is agreed,
put it in all three places in **one commit, before anything is built on top**: the folder,
`project.json → name`, `project.uiproj → Name`.

Report `project-folder-not-renamed`, `folder-name-mismatch` and `template-default-left` from the
checker as **blocking**. A half-instantiated project must not pass for a finished one.

**If the SDD names an application to drive and this is a Performer, fix the capture pin now and
do not ask first** — it edits only the project's own `project.json`. Commit it on its own, saying
why. Ask the single yes/no question before the restore that makes it take effect, because that
signs in to the package feed. `uc-delivery` and the `web` skill own the rule and which projects
it applies to; do not re-decide either here.

Update `Documentation/Progress.md` when the stage closes, with the level reached and the command
that proved it.
