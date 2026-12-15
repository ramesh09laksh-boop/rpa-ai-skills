---
description: Stage 6 — turn the business test-data workbook into config rows and test cases. Optional argument, the test-data workbook.
argument-hint: "[TestData.xlsx]"
---

The test-data workbook, if one was given: `$ARGUMENTS`. If it is empty, ask which workbook to
read, and read the SDD alongside it.

**If there is no workbook, do not stall — build sample data and say so in one line.** The happy
path for each transaction type, plus each named business exception, from the SDD and any worked
examples in the PDD. Mark **every** invented value `[SAMPLE — confirm]` and list them in
`Documentation/Progress.md` under Open Questions. `uc-delivery` and `standards` own what a sample
row is and is not; the two rules that do not bend are that a sample row is never observed data,
and that **no test case is marked passed without a run**.

**Load the `uc-delivery` skill and run its stage 6.** It owns the gate — `Tests.xlsx` built, and
**no case marked passed without a run**. Load `standards` (`references/test-data.md`) and
`security`.

- Map the workbook's Config sheet onto `Settings` / `Constants` / `Assets` in **both**
  `Config_TST.xlsx` **and** `Config_PRD.xlsx`. Any row whose provenance is not *Observed* stays
  `[UC-SPECIFIC — replace]` and goes to Open Questions.
- Build `Tests/Tests.xlsx` from the workbook's `TestCases` and `NegativeData` per the template
  schema. **A `NegativeData` row becomes a Business-exception test that asserts a correct
  refusal** — not a test that is allowed to fail.
- Cover: the happy path for **each** transaction type in the SDD, every named Business
  exception, every Application exception (file, Excel, Finnova, Avaloq or Orchestrator
  unavailable), and any edge case the `standards` skill, `references/silent-failure-traps.md`
  calls out.
- **Replace fixed dates with today ± N.** A date hard-coded from the workbook passes this week
  and fails silently next month.
- Carry over any *To verify* or *BLOCKED* status as it stands. Do not mark a case passed without
  running it.
- `Tests/RunAllTests.xaml` is **never** invoked from `Process.xaml`.
- If work items depend on each other, describe the ordering risk and **ask** before choosing an
  order.
- Never copy a credential out of a fixture file. Not even a test one.

Update `Documentation/Progress.md` when the stage closes.
