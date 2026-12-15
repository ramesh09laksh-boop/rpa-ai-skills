# `invoke-argument-unbound`

An `Invoke Workflow File` that does not pass an argument the callee **declares**.

`uip rpa build` validates argument names and types against the callee's `x:Members` and fails
when a name is absent or a type mismatches — verified over six scratch projects on rpa-tool
1.204.2 (v0.2.4). It **passes** when the caller simply *omits* a declared argument. The callee
then runs with that argument at its type default: `Nothing` for a reference type, `0`, `False`.
The only signal is a *"Missing argument"* build **warning**, printed next to a `Success` line,
which is not read.

## What it cost, which is why the fixture is shaped like this

The two cases are a reconstruction of the real defect, not an invented minimum.

`SetTransactionStatus` invoked both the close and the kill workflow without threading the browser
element through. Both callees guard on `If in_Browser IsNot Nothing` — correct, defensive code —
so with `in_Browser` arriving as `Nothing`, **both became no-ops**. The browser was never closed
on the failure path. `uip rpa build` reported **Success**, and every other rung was green.

That is the estate's signature failure mode: not a crash, but a correct-looking guard that can
never be true because the caller never filled the thing it guards on.

| | |
|---|---|
| `bad` | `Framework/SetTransactionStatus.xaml` binds only `in_Config` on the close call, and passes **nothing at all** on the kill call (a self-closing `<ui:InvokeWorkflowFile … />`). Both callees declare `in_Browser`. **Must fire** |
| `good` | the identical three workflows with `in_Browser` bound from `io_Browser` on both calls. **Must be silent** |

The two calls in `bad` are different *serialisations* on purpose — one with an `Arguments`
dictionary that is merely incomplete, one self-closing with no dictionary at all. Both are shapes
Studio writes, and the second is the one a naive implementation misses, because there is no
`Arguments` block to find.

## `in_` and `io_` only

An unbound `out_` is the caller legitimately ignoring a result and is not reported. An unbound
`io_` **is** reported: the value is meant to travel in as well as back, so an unbound one is half
a defect by construction.

## Three implementation notes a future reader will need

**Element extents are sliced, not regex-matched.** `InvokeWorkflowFile` cannot nest, so each
element runs from its start tag to the next start tag, truncated at its own close tag. The
obvious `(?s)<ui:InvokeWorkflowFile\b.*?(?:</ui:InvokeWorkflowFile>|/>)` is wrong: the lazy match
stops at the first self-closing **child** (`<InArgument … />`), hiding every binding after it — so
the rule would quietly stop seeing the arguments it exists to read, which is the same class of
silent no-op it reports. The designer's `WorkflowViewStateService.ViewState` dictionaries are
stripped from the slice for the same reason: they carry `x:Key` too (`IsExpanded`).

**`\b` is not enough to find a start tag, and the `good` case is what caught it.** The first
implementation keyed on `<ui:InvokeWorkflowFile\b`, which also matches the **property element**
`<ui:InvokeWorkflowFile.Arguments>` — `\b` matches happily between `e` and `.`. Every slice
therefore ended exactly where the arguments *begin*, and the rule reported both fixtures as having
nothing bound: it fired on `good`, naming arguments that were bound three lines below. A rule that
fires on correct code is a rule that gets switched off, taking its true positives with it. The
pattern is now `<(?:[A-Za-z_][\w]*:)?InvokeWorkflowFile(?=[\s/>])` — a start tag is followed by
whitespace, `/` or `>`, and a property element never is. The prefix is matched generically rather
than as a literal `ui:` while we are here.

This is the clearest argument in this directory for why every rule needs **both** directions
fixtured. `bad` passed throughout — for the wrong reason, naming `in_Config` as unbound when it
was bound. Only `good` could tell the difference between "the rule works" and "the rule reports
everything".

**Arguments with a default are carved out, and that carve-out is NOT fixtured.** Omitting a
defaulted argument at the call site is deliberate, so the rule skips any `in_`/`io_` argument for
which the callee records a default — as a `this:<Class>.<arg>="…"` attribute on the root element,
or an `<x:Property.Attributes>` block. **Neither form is exercised here**, because no XAML this
repo ships carries an argument default, so there is nothing to copy from and a hand-written guess
would assert the guess rather than Studio's output. Recorded here rather than implied: if a false
positive ever appears on a defaulted argument, that carve-out is the line to fix, and this is
where its fixture should go. The rule is a **warning**, so the cost of being wrong is a readable
nuisance rather than a failed build.
