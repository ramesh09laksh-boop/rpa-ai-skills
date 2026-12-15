# Silent-failure traps

Every entry here is something that ran, reported success, and did the wrong thing. None of them
throws. None shows up in a code review by inspection. Each one was found the same way — by
disbelieving a green run — and each cost hours.

They are grouped by what you are doing at the time. `validate-project.ps1` enforces the ones that
can be detected statically; the rule name is given where it exists.

---

## Invoking a workflow

### An omitted argument is a build WARNING, and it turns the callee into a no-op

**Rule: `invoke-argument-unbound` (warning).**

`uip rpa build` is stricter about `Invoke Workflow File` than it looks — verified over six scratch
projects on rpa-tool 1.204.2. It **fails** when the callee file is missing, when an argument name
is absent from the callee's `x:Members`, and when a passed type does not match the declared one.

It **passes** when the caller simply **omits** an argument the callee declares. The callee runs,
with that argument at its type default: `Nothing` for a reference type, `0`, `False`. The only
signal is a *"Missing argument"* **warning**, printed beside the `Success` line that everyone
reads instead.

**What that costs, observed.** `SetTransactionStatus` invoked both the close and the kill workflow
without threading the browser element through. Both callees guard on `If in_Browser IsNot
Nothing` — correct, defensive code. With `in_Browser` arriving as `Nothing`, **both guards became
no-ops**, and the browser was never closed on the failure path. Build: Success. Analyzer: clean.
Pack: Success.

This is the nastiest shape in this file, because the defect is invisible at **both** ends:

| Where you look | What you see |
|---|---|
| The callee | a correct, defensive guard. Nothing wrong with it |
| The caller | a call to the right file, with *some* arguments. Nothing obviously missing |
| The build | Success, plus a warning nobody reads |
| The run | the step is skipped. No error, no log line, no exception |

**So read the callee's `x:Members` when you write the call, not the call when you debug the run.**
Bind every `in_` and `io_` argument the callee declares, or give it a default in the callee so that
omitting it is a recorded decision rather than an oversight. An unbound `out_` is fine — that is a
caller ignoring a result.

An `io_` argument is worth singling out: it is meant to travel **in** as well as back, so an
unbound one is half a defect by construction, and the half that goes wrong is the invisible one.

---

## Writing to Excel

### The classic write activities are broken on Windows / .NET 6

`rule: classic-excel-write`

`ui:AppendRange` and `ui:WriteRange` throw on a `targetFramework: Windows` project:

```
System.InvalidOperationException: Error in implicit conversion. Cannot convert null object.
   at UiPath.Excel.Activities.WorkbookActivity`1.EndExecute(...)
```

Reproduced on an empty sheet and a seeded one, with an absolute path, no Excel process running
and no lock file — while **`ui:ReadRange` on the very same workbook works**. The estate's older
REFramework samples use the classic form and are fine, because they are .NET Framework projects;
copying from them is what leads you here.

Use the modern activities in `UiPath.Excel.Activities.Business`:

```xml
<ueab:ExcelProcessScopeX ...>
  <ueab:ExcelProcessScopeX.Body>
    <ActivityAction x:TypeArguments="ui:IExcelProcess">
      <ActivityAction.Argument>
        <DelegateInArgument x:TypeArguments="ui:IExcelProcess" Name="ExcelProcessScopeTag" />
      </ActivityAction.Argument>
      <ueab:ExcelApplicationCard WorkbookPath="[path]" ...>
        <ueab:ExcelApplicationCard.Body>
          <ActivityAction x:TypeArguments="ue:IWorkbookQuickHandle">
            <ActivityAction.Argument>
              <DelegateInArgument x:TypeArguments="ue:IWorkbookQuickHandle" Name="Excel" />
            </ActivityAction.Argument>
            <ueab:WriteRangeX Append="True" ExcludeHeaders="True"
                              Destination="[Excel.Sheet(&quot;SheetName&quot;)]"
                              Source="[myDataTable]" />
          </ActivityAction>
        </ueab:ExcelApplicationCard.Body>
      </ueab:ExcelApplicationCard>
    </ActivityAction>
  </ueab:ExcelProcessScopeX.Body>
</ueab:ExcelProcessScopeX>
```

```
xmlns:ue="clr-namespace:UiPath.Excel;assembly=UiPath.Excel.Activities"
xmlns:ueab="clr-namespace:UiPath.Excel.Activities.Business;assembly=UiPath.Excel.Activities"
```

`WriteRangeX` carries `Append`, which makes it a drop-in for `AppendRange`. Property sets, read
from the 2.22.4 assembly metadata:

| Activity | Properties |
|---|---|
| `WriteRangeX` | `Source`, `Destination`, `Append`, `ExcludeHeaders`, `IgnoreEmptySource` |
| `ReadRangeX` | `Range`, `ReadFormatting`, `HasHeaders`, `VisibleOnly`, `SaveTo` |
| `ExcelApplicationCard` | `WorkbookPath`, `Password`, `CreateNewFile`, `AutoSave`, `ReadOnly`, `KeepExcelFileOpen`, `TemplatePath`, `Body` |

`AddHeaders` is **not** a property of `AppendRange`. Adding it fails the UiRobot pack.

### Never write a data-sized table into a fixed-shape workbook

A monthly report grid was days 1–31 plus a `Total` column. The builder sized the day columns to
`DateTime.DaysInMonth(...)`, so in a 30-day month `Total` landed one column left — in the
template's *day 31* column. The template's own `SUM` in the real Total column then added the
Total to the counts and reported **double**. No error; just a plausible wrong number.

Match the template's grid exactly, whatever the data says.

### Excel coerces header strings

A column named `"Sep 26"` became the date **26 September**. Write ISO (`2026-09-01`) or a real
date if the cell is meant to hold one.

---

## Reading dates out of Excel

### Never `.ToString()` a cell and parse it with a fixed culture

`rule: hardcoded-culture`

`row(5).ToString()` renders in the *machine's* culture. A hardcoded `de-CH` parse rejected every
`MM/dd/yyyy` value a robot produced, and the workflow skipped the row. Convert from the DataRow
**object** (`CDate(row(5))`), or use `InvariantCulture` — not a guessed locale.

---

## VB expressions

### An expression cannot write through a ByRef `out` parameter

`rule: byref-out-arg`

```vb
' WRONG - the Boolean is right; recordDate is never assigned and keeps DateTime.MinValue
DateTime.TryParse(raw, culture, DateTimeStyles.None, recordDate)
```

A UiPath expression is evaluated as a read-only lambda, so the `out` write lands on a temporary.
Every row then compared as `01.01.0001`, nothing was ever due, and `0 notifications due` read as
correct business behaviour for a full day.

Guard and assign as two steps:

```vb
' Assign 1 (Boolean):  IsDate(row(5))
' Assign 2 (DateTime): CDate(row(5))
```

Same applies to `Dictionary.TryGetValue` and anything else with an `out` parameter.

---

## Paths and config

### A relative path resolves into the extracted package, not the project

`rule: relative-persisted-path`

At runtime the working directory is
`%USERPROFILE%\.nuget\packages\<package-id>\<version>\content\`, **not** the project folder. A
config value of `Data\Output\DispatchLog.xlsx` therefore writes inside the extracted package,
which is thrown away on the next version.

That file was the audit log providing idempotency. Losing it silently re-armed duplicate emails
to external parties — the worst outcome the process was designed to prevent.

Anything that must outlive a run gets an absolute path, or
`Path.Combine(in_Config("File_System_Root").ToString(), in_Config("...").ToString())`.

---

## Filtering a business workbook

### Filter positively

`rule: negative-active-filter`

`Where(Active <> "FALSE")` let two explanatory footnote rows at the bottom of a mapping workbook
through as if they were banks — the robot reported `4 active bank(s)` instead of 2, and the
generated report gained two rows of prose. Blank is not FALSE.

Use `= "TRUE"`, and add a shape guard on the key column (`Length <= 6` for a bank code) so future
prose in that column cannot pass either.

### Log every skip

A loop that silently dropped unparseable rows hid that **859 of 862** were being discarded. One
`Warn` in the `Else` branch surfaced it immediately. If a filter can drop a business item, the
drop must be visible — it is the same argument as an unresolved `TODO_SELECTOR`.

---

## Imports

### Every xmlns assembly must be referenced

`rule: xmlns-assembly-unreferenced`

A workflow that declares `xmlns:sd="clr-namespace:System.Data;assembly=System.Data.Common"`
without a matching `<AssemblyReference>System.Data.Common</AssemblyReference>` passes
`uip rpa validate` clean, then fails the UiRobot pack with:

```
Some references are not imported in current workflow. Do you want to import them automatically?
The project has validation errors and cannot be published.
```

The message names no file. Diagnosing it by bisection across a 30-workflow project takes hours;
the rule finds it in a second.

Do **not** over-correct: `System.Private.CoreLib` and friends appear in every Studio-authored
file and are entirely legitimate.

#### Confirmed cause: the Object Repository linker does this to you

This is not only something a person mistypes. **Linking a captured screen injects `xmlns`
prefixes and does not add the matching assembly references.** The linker rewrites the workflow
and materialises the Application Card's `OCREngine` delegate, whose signature is in
`System.Drawing`:

```xml
<uix:NApplicationCard.OCREngine>
  <ActivityFunc x:TypeArguments="sd:Image, scg:IEnumerable(scg:KeyValuePair(sd1:Rectangle, x:String))">
```

So two prefixes appear in every card-bearing workflow the moment it is linked —

| Prefix | Namespace | Assembly |
|---|---|---|
| `sd:` | `System.Drawing` | `System.Drawing.Common` |
| `sd1:` | `System.Drawing` | `System.Drawing.Primitives` |

— and **neither is added to `TextExpression.ReferencesForImplementation`.**

**Observed 2026-11-04 on the Google project: 14 findings, from 7 linked workflows × 2 assemblies.
`uip rpa build` and `uip rpa pack` both reported Success with all 14 missing.** Only
`validate-project` caught them. That is **L1 catching an L2b failure**, which is the whole
argument for running the bottom of the ladder and not just the top.

Two things follow, and the second is the one that gets skipped:

- **The fix is additive and mechanical.** Add both assemblies to
  `ReferencesForImplementation` in every workflow that carries an Application Card.
- **Re-run `validate-project` *after* linking.** Not before authoring — *after*. Linking is a
  code-generation step that edits files you already validated, so a clean L1 from before the link
  says nothing about the file afterwards. See the `web` skill, the end of the capture loop.

That `pack` did not catch it here, while this file's own heading above says a used-but-unreferenced
`xmlns` *fails* the UiRobot pack, is not a contradiction to resolve by deleting one of them — both
were observed. Treat `pack` as able to catch it and not guaranteed to, which is exactly why the
static rule exists.

### A missing `System.Data.Common` reference compiles clean on the CLI and fails in Studio

The mirror image of the rule above: the `xmlns` is fine, the **assembly reference** is missing,
and the failure surfaces only once Studio compiles the file.

```
BC31424: Type 'System.Data.DataRow' in assembly 'System.Data' has been forwarded to
assembly 'System.Data.Common'. Either add a reference to that assembly, or remove the
reference to 'System.Data'.
```

Observed in `Framework/InitAllSettings.xaml` while **`validate-project` reported PASS and
`uip rpa build` reported Success** — and with it, every `uip rpa run` on the project failed
with the unrelated-looking *"The workflow cannot be found"*. The compile error is the cause;
the run error is the symptom you notice first.

Fix: add the forwarded-to assembly to `TextExpression.ReferencesForImplementation` in **every**
XAML that touches `DataTable` / `DataRow`:

```xml
<TextExpression.ReferencesForImplementation>
  <AssemblyReference>System.Data.Common</AssemblyReference>
  ...
</TextExpression.ReferencesForImplementation>
```

Add `System.Private.CoreLib` too **only where the compiler names it** — do not add it
pre-emptively.

Where this comes from: `Framework/` files copied between template versions. The xlsx-config
`InitAllSettings.xaml` from the 25.10.1 REFramework template, dropped into a skeleton generated
from 26.10, is the exact case observed. A Framework file is not version-portable just because
it is "close to stock" — if you move one across template versions, L3 (Studio, empty Error
List) is the only check that catches this. See the `project-scaffolding` skill,
`references/evidence-ladder.md`.

---

## Scheduling

### A once-per-period gate has no recovery

"Run daily, do nothing unless today is the first working day of the month" fires exactly once. If
the robot is down, in maintenance, or Orchestrator is wedged that morning, the month is never
reported and nothing complains. An Orchestrator `1W` cron has the same single-shot property, and
additionally knows nothing about the configured holiday calendar.

Gate on **"on or after the due point, and not already done"** instead. It self-heals on the next
run and is naturally idempotent — the same shape as a dispatch log preventing duplicate sends.

---

## Running a Performer

### A Performer that ends instantly with 0 transactions

The purest silent failure in the estate: the job goes green in Orchestrator, the log has no
error, and nothing was done. "Nothing to do today" and "I could not find the work" produce
byte-identical evidence, and only one of them is acceptable.

Three ways in, all observed or warned about here:

| Cause | What it looks like |
|---|---|
| A mismatched `OrchestratorQueueName` between a Dispatcher and its Performer | Dispatcher enqueues, Performer polls a queue that is empty or does not exist. Both jobs green. |
| `Get Transaction Item` replaced by a `Log Message` while wiring | The Framework "looks wired". `GetTransactionData` yields `Nothing` on the first call, so `Main.xaml` goes straight to End. |
| A non-queue source that reads nothing — wrong path, filter matched nothing, credential silently failed | Same shape, no error anywhere. |

The second was found on a real run: leaf workflows all authored, Framework left at stock, and
the queue call stubbed out. The process ended with **0 transactions** and reported success.

**Guard it.** If a *configured* source yields zero transactions, log an `Error` and fail
visibly:

```vb
' in GetTransactionData, after the first-pass read, before handing out transaction 1
If dt_WorkItems Is Nothing OrElse dt_WorkItems.Rows.Count = 0 Then
    ' Log Message, Error: "Source '<path/queue>' yielded 0 transactions."  then Throw
```

An idle queue on a genuinely quiet day is the one legitimate zero — and the SDD has to say so
explicitly for it to count, because otherwise you are asserting it on the process's behalf.

A green L4 run that processed zero transactions is **not** an L4 pass. See the
`project-scaffolding` skill, `references/evidence-ladder.md`, and
`wiring-the-framework.md` for the wiring order this belongs to.

---

## Credentials

### A SecureString may not leave the scope that created it

Analyzer rule `ST-SEC-008`. Fetching a credential once at the top of a workflow and consuming it
inside an `If` branch fails the build. Fetch it inside each scope that needs it.

`uip rpa pack` runs the analyzer and catches this; `uip rpa validate` does not.
