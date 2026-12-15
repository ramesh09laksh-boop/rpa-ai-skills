# `nothing-found`

**This is the case the whole script exists for, asserted on the wording.**

The demo run did not fail because a path was missing. It failed because a missing path was
reported as *"Studio is not installed"* — a statement about the machine, made from the absence of
three hard-coded strings — and a person reasonably believed it. Stages 2 and 3 stopped two rungs
short of L3 over a sentence.

So the assertion here is not "returns Found = false". It is:

| Must say | Why |
|---|---|
| `UiPath Studio not found.` | *not found* is a statement about the search. *not installed* is a statement about the machine, and the search cannot support it |
| `Checked:` and **every source by name** | the person can see which stone was left unturned, and tell you so |
| `If it is installed, give me the path, or set UIPATH_STUDIO_PATH.` | it ends in a question, not a verdict. This is the line that keeps the run moving |

and, explicitly, **`messageNotContains: ["not installed"]`**. A negative assertion on a string is
usually a smell; here it is the regression test. Reword the message however you like — it just
must not come back round to the claim that cost the demo two stages.

Note that *"If it **is installed**…"* is deliberately not a match for *"not installed"*, which is
why the assertion is on the exact phrase rather than on the word "installed".
