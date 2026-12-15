# Connecting this PC to Orchestrator — a walkthrough for someone who has not done it

This is the procedure behind `/connect`. It exists because *"may I run `uip login`?"* is not a
question a non-developer can answer, and because the three pieces that have to line up —
**your** sign-in, **the machine's robot**, and **the folder** — look like one thing and are not.

**TST only.** Production needs named, explicit approval and is not reachable from here. Nothing
in this file connects to production, and `/connect` never offers it.

## First: why nothing before step 7b needs this

Say this once, in these words or close to them, before asking for anything:

> Everything up to now has run on this PC alone — reading documents, creating the project,
> writing workflows, capturing screens. None of it signs in to anything. Step 7b is the first
> time we run the automation the way a robot would, and *that* needs this PC connected to the
> bank's robot platform (Orchestrator), on the test environment.

A person who has not been told this reasonably assumes the connection was needed on day one,
and reasonably refuses it on day one, which blocks nine stages for no reason.

## The one approval question

Ask **once**, at the start, and then stop asking:

> Connect this PC to Orchestrator TST now? (yes/no)

A *yes* covers the whole walkthrough below — the sign-in, the robot, and reading the folder
list. A *no* is a complete answer: record it, say that stages 1 through 7 are unaffected, and
carry on with the build.

This is the one place the estate's per-command rule is collapsed into a single ask, and it is
deliberate: the alternative is four separate permission prompts, three of which are meaningless
to the person answering them. **The scope is still exactly what is listed below.** Anything
beyond it — publishing a package, starting a job, creating or changing a process, asset, queue,
trigger or folder — is a fresh question. See the `security` skill and this estate's ask-first
list.

## Step 1 — sign in: `uip login`

**The person runs this themselves, in their own terminal.** Not through the agent's shell. That
is not caution, it is the tool's own instruction: `uip login --help` on host `1.204.0` says of
the headless variant that *"when a person will do the sign-in, they should run the command
themselves in their own terminal, not through an agent's shell tool"* — a browser sign-in
through someone else's shell hides the prompt, the URL and any error from the person being
asked to approve it.

**Say "open a terminal and run this".** Some agents can run a command in the person's own session
and put the output back in the conversation, which is better when it is available — but which
agents those are, and what the feature is called, differs per agent and changes. Name it in the
terms of whatever the person is actually using, or not at all; this file does not know which
agent is reading it, and a skill that assumes one is wrong for the rest.

```bash
uip login --authority <your Automation Suite host> --tenant <tenant> --profile tst
```

| | |
|---|---|
| `--authority` | **this estate is Automation Suite, not Automation Cloud.** The default authority is the cloud one, so omitting this signs in to the wrong place. The host is in the project's own `AGENTS.md` Environment block |
| `--tenant` | the tenant name, also from that block |
| `--profile tst` | keeps TST and production as **separate stored logins**, so a later command cannot reach production by default |

Verified against the `uip` host at `1.204.0` on 2026-12-15: `--authority`, `--tenant`,
`--organization`, `--profile`, `--no-browser`, `--client-id` / `--client-secret` and the
`login status` / `profiles` / `which` subcommands are all real. The help text's examples also
show `uip login --interactive`, which is **not in its own options list** — prefer the plain form
above, and read `--help` rather than this file if a flag is refused.

**Confirm it worked** — this reads the **local** token and authenticates nothing, so it is
always safe to run:

```bash
uip login status
```

Read back `Status`, `Organization`, `Tenant` and `ExpirationDate` in plain words: *"signed in to
the test tenant, valid until <date>"*. `Expired` is the common state and means exactly one
thing: run the sign-in again. It does not mean anything is broken.

**Never ask for, receive, or type the password.** The sign-in happens in the person's browser,
and nothing about it comes back through the conversation.

## Step 2 — connect this machine's robot

Signing **you** in is not the same as connecting **the machine**. `uip login` gives the CLI a
token under your identity; the robot service on this PC is bound separately, and an L4-local run
uses the robot, not your token.

**The person does this in UiPath Assistant** — the tray application installed beside Studio. It
is a person's job for two reasons: it binds the machine, and the machine key or the sign-in it
needs belongs to whoever administers the robot.

> **The Assistant's screens are unverified.** Its exact wording changes between versions and no
> step below has been observed, because reading its Orchestrator settings needs a person at the
> GUI. **Do not read a button name to the person as though it were certain.** Ask them to open
> UiPath Assistant, look at its Orchestrator settings, and read back what they see — then work
> from that. A confident wrong instruction costs more than a question.
>
> **What is installed is a separate question, and it is now answered.** This paragraph used to say
> the machine had *"no Studio, no Assistant and no `UiRobot.exe` installed"*. That was wrong:
> verified 2026-12-15, all three are present at `27.0.207-cloud.26361`, the Assistant at
> `C:\Program Files\UiPathPlatform\Assistant\<version>\UiPath.Assistant.exe`. The claim came from
> a path check that tested three fixed locations under `...\UiPath\Studio\` and missed the
> `UiPathPlatform\<product>\<version>\` layout — so **"not installed" was inferred from a missed
> path**. Before telling anyone a UiPath component is absent, run discovery — a fixed list of
> paths cannot answer that question, and *"not found"* is never *"not installed"*. The
> `project-scaffolding` skill, `references/finding-uipath-tools.md`.

What is settled:

- **`UiRobot connect` / `UiRobot disconnect` rebind the machine's robot service.** Both are on
  the ask-first list, both are a blunter instrument than the Assistant, and neither is the route
  to suggest to a non-developer.
- **`UiRobot` has no status verb.** Its verbs are `pack`, `trace`, `pip`, `connect`,
  `disconnect`, `flushlogs`, `version`, `execute`, `installprocess`, `help`. So *"is the robot
  connected?"* is a **question to ask**, never something to probe for. `UiRobot version` is
  read-only and tells you the version and nothing about the binding.
- **Record the answer, do not re-derive it.** It goes in the project's own `AGENTS.md`
  Environment block, as *"Robot connected to Orchestrator? yes / no — asked, not probed"*.

## Step 3 — choose the folder

The Orchestrator **folder** is what makes a credential asset resolve. Without it, an asset
lookup has nowhere to look and the run fails with an error about the asset, not about the
folder.

```bash
uip or folders list --output table
```

That is an `uip or` command — it authenticates. It is inside the scope of the one approval
question above, and it only reads. Show the person the list and ask which folder this UC uses;
do not guess from the names, and do not pick the only one that looks plausible.

Record the chosen path (for example `Modern/<FolderName>`) in the project's `AGENTS.md`
Environment block. **Non-secret facts only** in that block: names, hosts, paths, accounts. Never
an asset value, a token or a password.

## Record the result

In `Documentation/Progress.md`, so step 7b does not ask again and a resumed session knows where
it stands:

```markdown
## Orchestrator connection — <YYYY-MM-DD>

| | |
|---|---|
| Signed in (`uip login`) | yes, profile `tst`, tenant <name> — confirmed with `uip login status` |
| Robot connected | yes / no — asked, not probed |
| Folder | Modern/<FolderName> |
| Environment | TST. Production not connected, and not in scope |
```

If any of the three is still open, write which one and what it needs. *"Connected"* with one of
them unknown is the report that sends the next person looking in the wrong place when 7b fails.

## What this does not give you

A connected PC is not a passing run, and it is not L4. It makes **L4-local** possible — the
packed package, run by the robot on this machine, in a folder. L4 is a real job started on a
robot through Orchestrator, which changes the tenant and is a separate, ask-first step. See
`end-to-end-run.md`.
