# `decision-cache-hit`

Case 1 of the restore decision: **the packages are already here, so there is nothing to consent
to.**

The cache lists **every** dependency in `project.json`, at the version the pin leaves behind — note
`uipath.uiautomation.cli/26.10.4`, which the pin *adds*, and `uipath.uiautomation.activities/26.10.4`
rather than the `26.10.6` the input carries. That is deliberate and it is the correction this case
exists to lock in:

> **A cache hit on the two UI Automation packages is not a cache hit on the restore.** `uip rpa
> restore` resolves the *whole* dependency set, so a Performer carrying `Swisscom.PHI` still
> reaches the Orchestrator-hosted feed for that. Authorising an authenticated read on the strength
> of two of seven packages would be exactly the kind of "close enough" that the ask-first rule
> exists to prevent.

So the precondition is **all** of them, checked against the **post-edit** dependency set, and
checked **before** the restore rather than inferred from its output afterwards. "Nothing was
fetched" is a precondition this script can establish; it is not an output it can reliably parse.

**The feed is Orchestrator-hosted and the login is `Expired`, and it still runs.** Both of those
would stop the other cases, and neither is relevant here: a restore that resolves from disk does
not sign in to anything, so there is no question to ask and no sign-in to wait for. If this case
ever starts asking, the cache check has stopped being believed.
