# `performer-crlf`

**The same project as `performer-web-only`, with CRLF line endings — which is what Studio writes
on Windows.**

## The defect this exists for

`set-capture-pin` has to *insert* `UiPath.UIAutomation.CLI`, because no template ships it. The
insertion anchors were written as:

```
(?m)^([ \t]*)"UiPath\.UIAutomation\.Activities"\s*:\s*"[^"]*",?[ \t]*$
(?m)^([ \t]*)"dependencies"\s*:\s*\{[ \t]*$
```

Under `(?m)`, .NET's `$` matches **before the `\n` of a CRLF pair**. So the `\r` sat between
`[ \t]*` and `$` and matched neither, the anchor failed outright, and the script exited:

```
FAIL    could not find a place to add UiPath.UIAutomation.CLI
```

on a perfectly ordinary `project.json`. **The CLI package could not be added to a CRLF project at
all** — only to one that happened to have LF endings. Since CRLF is what a Windows Studio writes,
that is most of the estate.

The fix is a **lookahead**, `[ \t]*(?=\r?$)`, and both halves matter:

| | |
|---|---|
| it must match `\r` | or the anchor fails, which is the defect above |
| it must **not consume** `\r` | the insert begins with the file's own newline, so inserting after a consumed `\r` would emit `",\r` + `\r\n…` — a stray carriage return in the middle of the file |

## Why the line endings are forced by the runner, not committed

Git normalises line endings on checkout, so a fixture **cannot rely on arriving with the endings
it was written with**. `case.json` carries `"lineEndings": "crlf"` and the runner rewrites the
materialised copy before invoking the script.

That is not a stylistic preference. This defect was found **by accident**: the suite had passed
for days against these exact bytes, because the working copy happened to hold LF. A rebase
re-materialised the fixtures as CRLF — git had been warning *"LF will be replaced by CRLF the next
time Git touches it"* on every commit — and six cases failed at once. A test whose coverage depends
on which day git last touched the file is not a test, so the ending is now an explicit input.

The golden comparison still works because `Read-Text` normalises CRLF to LF before comparing, so
this case shares `expected.project.json` with `performer-web-only`: **same content, different
bytes, and only one of them used to work.**
