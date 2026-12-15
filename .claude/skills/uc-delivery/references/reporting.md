# Reporting a stage — three plain lines first, then the detail

The demo run's stage reports were **accurate and unreadable**. They opened with `BC31424`,
`SY-USG-016`, `L2b`, `OQ-8` and *"five preflight SKIPs"* — every one of those correct, and not one
of them answerable by the person the report was addressed to. The person's three questions are
always the same, and none of them was answered on the first screen:

- *Did it work?*
- *Do you need something from me?*
- *What happens next?*

So **every stage report opens with exactly these three lines**, before any table, code, rule id or
commit hash:

```
✅ Done: <what, in plain words>
⏸ Waiting on you: <the exact action, or "nothing">
➡ Next: <the next stage, and whether it needs anything from you>
```

Then a blank line, then the technical detail — the Framework table, the levels, the rule ids, the
commits. **Nothing is removed**: developers need all of it, and the ladder still requires the level
and the command that proved it. The change is the order, and that the first screen is in words.

## Writing the three lines

| Line | Rule |
|---|---|
| **✅ Done** | What now exists or now works, in a sentence someone outside RPA would understand. Not *"stage 3 complete"* — *"the framework is wired to the two transaction types from the design, and the project still opens clean in Studio."* No rule ids, no level codes, no file names unless the person asked for a file |
| **⏸ Waiting on you** | **The action, not the condition.** *"Open the project in Studio and tell me whether the Error List is empty — View → Error List"*, never *"L3 outstanding"*. If nothing is needed, write **"nothing"** and mean it: an empty line here reads as something withheld |
| **➡ Next** | The next stage in plain words, **and whether it needs them**. *"Next I capture each screen and write the workflows. I can start on my own — Chrome and the UiPath extension are ready."* Or: *"Next is the first real run, which needs this PC connected to Orchestrator TST — type `/connect` when you are ready."* |

## The four traps, each from the demo run

1. **A code is not an answer.** `BC31424` is a compiler error about `System.Data.DataRow`; the
   plain line is *"one workflow would not compile — fixed, and it compiles now."* Put the code in
   the detail where a developer will find it.

2. **A level is not plain words, and the mapping already exists.** Use it in the top three lines
   and keep the rung in the detail:

   ```
   ✅ checked (L1) → ✅ builds (L2) → ✅ packaged (L2b) → ✅ opens clean in Studio (L3)
   → ✅ ran on this PC (L4-local) → ⏳ waiting: run on a robot (L4)
   ```

3. **"Five preflight SKIPs" is not a status.** `SKIP` means *not checked* — see the `SKIP` is not
   `OK` table in `SKILL.md`. On the first screen that is **⏸ Waiting on you**, one line per thing a
   person actually has to confirm and who can confirm it. The count belongs in the detail.

4. **Do not put a blocker in ✅ Done.** A stage that finished three things and is stuck on a fourth
   says so on the ⏸ line. *"Done, with one open item"* on the ✅ line is how an open item gets
   read as finished.

## Worked example

What the demo produced:

```
Stage 3 complete. Framework wired. L2b reached (uip rpa pack Success). BC31424 resolved in
Process.xaml by adding System.Data.Common to ReferencesForImplementation. 0-transaction guard
observed (Test-GetTransactionData_Zero_Items). SY-USG-016 x2 remain (warning). L3 pending —
Studio not installed. 5 preflight SKIPs. Commit 4a1c9f2.
```

The same facts, reordered:

```
✅ Done: the framework is wired to the single transaction type in the design, and the
   project packages successfully. One workflow would not compile; that is fixed.

⏸ Waiting on you: open this project in UiPath Studio and tell me whether the Error List
   panel is empty (View → Error List). That is the one check I cannot do for you.
   Studio is installed on this PC, at version 27.0.207 — I just need you to look.

➡ Next: capture each screen and write the workflows. I can start on my own; I will stop
   and tell you if the application needs a login.

---
Detail

| | |
|---|---|
| Level reached | L2b — `uip rpa pack <project> --output-path <dir>` → Success |
| L3 | outstanding, waiting on the Error List check above. NOT blocked |
| Fixed | BC31424 `System.Data.DataRow … forwarded to System.Data.Common` — added
  `<AssemblyReference>System.Data.Common</AssemblyReference>` to Process.xaml |
| Open | `SY-USG-016` ×2 (analyzer warning) |
| Guard | observed — `Tests\Test-GetTransactionData_Zero_Items.xaml`, both directions |
| Unverified (preflight SKIP ×5) | robot version vs package pins; the robot's package
  sources; interactive session; the browser extension for the service account; app
  reachability from the robot machine. Confirmed by whoever owns the robot, not from here |
| Commit | 4a1c9f2 |
```

Note what changed in the facts themselves, and it is the point of this file: *"L3 pending — Studio
not installed"* was **wrong**, and the plain rewrite is what exposed it. Studio was installed and
running; the stage was waiting for a person to read a panel. A report written for a person cannot
hide that kind of error behind a status code. The `standards` skill,
`references/studio-checkpoints.md`, Checkpoint 1.
