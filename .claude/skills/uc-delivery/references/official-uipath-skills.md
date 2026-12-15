# Working alongside the official UiPath skills

**The CLI tells you to load the official `uipath-rpa` skill, and it means it.** Every `uip rpa`
invocation prints:

> *Before using this tool, make sure you have loaded the **uipath-rpa** skill and read its
> documentation. `uipath-rpa/SKILL.md` is the canonical reference. Direct CLI use without loading
> the skill bypasses authoring rules that catch errors early.*

So **load `uipath-rpa` for CLI mechanics**: verb names, flags, activity authoring, what a command
actually does. It ships with the tool and is updated with it, which is exactly what this repo
cannot promise about command names. Teams install the rest of UiPath's set too
(`npx skills add UiPath/skills --list`); both sets load.

## Precedence

**This repo wins** for project creation, the estate's conventions, Finnova/Avaloq UI automation,
REFramework structure, testing, naming and security — where a workflow goes, the `_System`
contract, credentials and assets, what must never be logged or committed. Those are not UiPath's
to decide.

**The official skills own** generic activity authoring, the CLI surface and Orchestrator
operations.

When the two disagree, **follow the estate and note the conflict in `Progress.md`**, so it is
settled once rather than re-decided per project.

## Where it lands, and the co-version trap

`preflight` reports whether it is installed **for this agent** and warns when a copy's `targetCli`
does not match the installed host. Both halves matter:

- **Where it lands depends on the agent *and* the install route**, so preflight checks every known
  location rather than one: the `uip skills install` store under `~/.uipath/.skills/`, the Claude
  Code marketplace plugin under `~/.claude/plugins/`, each agent's own global folder, and each
  agent's project-level folder when `-ProjectPath` is given.
- **A copy built for a different CLI line documents a different tool, quietly.** Observed on this
  machine: the Claude Code plugin copy at skills `1.201.0` / `targetCli ^1.201.0` against a
  `1.204.0` host, while the `uip skills install` store was at `1.204.1`. Claude Code loads the
  **plugin** copy, so the agent reading those docs was reading the older line.

## If it is missing

**Ask once, then install it.** Installing software is on the ask-first list.

```bash
npx skills add https://github.com/uipath/skills --skill uipath-rpa --agent <id> -y
```

Confirm `<id>` with `npx skills add --help` — `claude-code`, `github-copilot`, `codex`, `opencode`,
or `'*'`; **`copilot` is not valid**. `uip skills install` is the alternative and keeps itself
updated. Record which route was used and the version it landed, in `Documentation/Progress.md`.
