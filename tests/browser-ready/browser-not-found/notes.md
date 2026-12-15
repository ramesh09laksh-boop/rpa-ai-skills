# `browser-not-found`

**Ask for the path. Never say it is not installed.** The same rule as Studio, for the same reason:
a check that did not find something has learned nothing about whether it is there.

The sentence is asserted in full, including *"Nothing is broken"* - because a person reading
*"I could not find Google Chrome"* reasonably concludes something is wrong with their PC, and the
next thing they need is the question, not reassurance-free bad news:

> I could not find Google Chrome on this PC. Which browser will the robot use, and where is it
> installed? (Nothing is broken - I just need the path.)

**Honest limit.** This case drives the not-found state through `-BrowserPath` pointing at a file
that does not exist, because the registry App Paths and default-folder search cannot be stubbed.
It therefore asserts the **decision and the sentence**, which are identical either way, and not the
*Checked:* list. The search itself was exercised by the real run on this estate's PC, where Chrome
came back from registry App Paths at `C:\Program Files\Google\Chrome\Application\chrome.exe`.

