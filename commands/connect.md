---
description: Connect this PC to Orchestrator TST, one plain step at a time. Needed only from stage 7b onwards — everything before that runs on this PC alone.
argument-hint: "[nothing — or the Orchestrator folder, if you already know it]"
---

The Orchestrator folder, if one was given: `$ARGUMENTS`. If it is empty, read it from the
project's own `AGENTS.md` Environment block, or ask for it at the right step below.

**Load the `uc-delivery` skill and the `standards` skill,
`references/connecting-to-orchestrator.md`, and do the work through them.** They own the steps,
what counts as confirmed, and the ask-first list this command collapses into one question. Do not
invent a step, a flag or a screen name that is not in them — and do not substitute anything you
think you remember about UiPath Assistant.

**TST only. Never production**, whatever the user asks for — that needs named, explicit approval
and is not what this command is for.

## How to run it

1. **Say why first, in one or two sentences**, before asking for anything: everything up to now
   has run on this PC alone, and this is the first step that needs the bank's robot platform.
   Somebody who has not been told that reasonably refuses the whole thing.

2. **Ask the one approval question, and then stop asking:**

   > Connect this PC to Orchestrator TST now? (yes/no)

   A *no* is a complete answer. Record it, say that stages 1 to 7 are unaffected, and hand back.

3. **Then one step at a time, confirming each before moving on** — the sign-in, the machine's
   robot, and the folder. They look like one thing and are three. After each, say in plain words
   what worked, what it means and what is next. Never run four steps and report at the end.

4. **The person runs `uip login` themselves.** Ask them to open a terminal and run it there —
   not through you. The CLI's own help says so: a browser sign-in driven through an agent's
   shell hides the prompt, the URL and any error from the person approving it. If the agent they
   are using has a way to run a command in their own session and show the output in the
   conversation, that is fine and better; say so in their own tool's terms, and do not assume
   which agent that is. Give them the exact command with the host, tenant and profile filled in
   from `AGENTS.md`, then confirm the result with `uip login status`, which reads the local token
   and authenticates nothing.

5. **Ask whether the robot is connected. Do not probe.** `UiRobot` has no status verb, and
   `connect` / `disconnect` rebind the machine's robot service. If the Assistant's wording does
   not match what you expected, **ask the person to read back what they see** rather than
   insisting on a button name.

6. **Record the result in `Documentation/Progress.md`** — signed in, robot connected, folder, and
   anything still open. *"Connected"* with one of the three unknown is the report that sends the
   next person looking in the wrong place when stage 7b fails.

**Never ask for, receive or type a password**, and never write a token, a client secret or an
asset value into `AGENTS.md`, `Progress.md` or the chat. Names, hosts, paths and accounts only.

This command connects the PC. It does not publish a package, start a job, or create or change a
process, asset, queue, trigger or folder — each of those is a fresh question at the stage that
needs it.
