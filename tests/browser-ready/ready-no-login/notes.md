# `ready-no-login`

**The demo PC, and the case the whole script exists for.**

Chrome is installed, the UiPath native host is registered, an allowed extension id is in the
profile and enabled, the capture toolchain answers, and the solution design says the start page
needs **no login**. Nothing here requires a person.

So the decision is `ready-open-and-continue` and the sentence is one line:

> Chrome and the UiPath extension are ready; I've opened google.ch and I'm capturing.

The `neverSays` list is the assertion that matters. `/start next` and *Please log in* must **not**
appear: a report that gets every check right and still hands back to the person is the exact
defect this replaces. The real run stopped with *"stage 4-5 needs a live Chrome session on your
machine"* on precisely this configuration and cost a whole stage.

Exit **0** - the only decision in the set that exits 0, because it is the only one where capture
proceeds unattended.

