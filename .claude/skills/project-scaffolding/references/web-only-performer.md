# A web-only Performer — there is no template, and here is the rule

**There is no `REFramework-Performer-Web` template, and that is a decided answer rather than an
oversight.**

The estate ships Finnova and Avaloq Performers because those two carry something a web project does
not want: a Swisscom library pin, and an `<App>_System/` folder shaped around that library's
activities. A web-only Performer needs **neither**. What it needs is the plainest REFramework
skeleton there is, which is already in the repo — `REFramework-Dispatcher-Base`.

The demo UC hit this as **OQ-8**: the agent used `REFramework-Dispatcher-Base` *without* the
Dispatcher-to-Performer changes and flagged it as a deviation. That is the right instinct and about
half the work. Flagging it per UC is the cost this page removes — it was a **repeated** decision,
not a hard one.

## The rule

Fetch `REFramework-Dispatcher-Base` **twice conceptually**: once as the Dispatcher, once as the
base for the Performer. Then make these changes to the Performer copy:

| | |
|---|---|
| **Say so in `Progress.md`** | *"the Performer is built from `REFramework-Dispatcher-Base`; there is no web Performer template"*. Without that line the folder reads as a Dispatcher to the next person, and the `set-capture-pin` role signals will too |
| **`GetTransactionData`** | reads **from the queue** (`Get Transaction Item`), not from the upstream source. A Dispatcher's version *enqueues*; a Performer's *dequeues*. This is the change that matters: leave it and the Performer processes nothing while running green |
| **`SetTransactionStatus`** | reports the **transaction** outcome back to the queue — `Set Transaction Status` with `Successful` / `Failed`, plus the retry decision. A Dispatcher has nothing to report |
| **Add the application folder** | one `<Site>_System/` named after the site — `SIX_ID_System/`, `CardOne_System/`, or a new one. **Not** a general-purpose `Web_System/`: the `web` skill is explicit that the browser surfaces do not share a folder |
| **Add the capture pin** | a Dispatcher never captures, so the base does not carry `UiPath.UIAutomation.CLI`. `scripts/set-capture-pin.ps1 -Role Performer` adds it — and `-Role Performer` is needed explicitly here, because the folder and the description still say "Dispatcher" and `auto` would correctly refuse |
| **Do not add a library pin** | there is no web library. The `web` skill's raw-selector discipline, the Object Repository and the capture flow are what replace it |
| **`MaxRetryNumber` and the queue name** | as any queue-based Performer. If the SDD describes **no** queue, this is a non-queue REFramework as well and `references/non-queue-reframework.md` applies **on top** of this page — three changes made together, or the result looks wired and processes nothing |

`validate-project` will report `project-folder-not-renamed` / `folder-name-mismatch` until the
Performer copy is renamed off `REFramework-Dispatcher-Base`, which is the normal stage-2 rename and
is what stops the two copies being confused for each other.

## Open item: the template itself

> **Maintainer provenance — not in your project.** The rest of this section is about adding a
> template to the `rpa-ai-skills` repo. If you are reading this inside a UC project, **the rule
> above is the whole answer** and there is nothing here for you to do: the paths named below exist
> only in the skills repo and in a maintainer's local layout. Raise it with whoever maintains the
> skills if you think the template should exist.

Adding a fourth template is **not a drive-by**, and the reason is a rule this repo already holds.

`AGENTS.md` is explicit that the three templates' `project.json`, `project.uiproj` and
`entry-points.json` come from the **reference projects** that sit as siblings of the skills repo —
real Studio projects a maintainer opens, lets Studio rewrite, and then carries the diff from. There
is **no web reference project**. Hand-writing a fourth template's `project.json` would be exactly
the invented-plausible-default this repo refuses everywhere else, and it would be wrong in the way
that is hardest to see: a `studioVersion` and a dependency set nobody's Studio ever produced.

So, in order:

1. **Today:** the rule above. It is complete, and it is what a UC should follow now.
2. **To add the template:** create the web reference project first, as a real Studio project —
   Windows target, `modernBehavior: true`, the capture pin, one `<Site>_System/` folder — and let
   Studio write its own `project.json`.
3. **Then:** add its `Config_*.xlsx` and `Tests.xlsx` to the template workbook generator (those are
   generated; a hand-edited `.xlsx` is lost on the next run), add the template folder, and add it
   to the fetch table and to the `templates` CI job.
4. **And:** re-run `validate-project -TemplateMode` over all four.

Whether the estate wants a fourth template at all is a **team decision**, not this repo's: one more
template is one more thing to keep in step with Studio upgrades, against a rule that fits on a
page. Ask before building it.
