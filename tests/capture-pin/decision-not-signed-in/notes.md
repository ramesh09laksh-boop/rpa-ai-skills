# `decision-not-signed-in`

Case 5: **do not attempt it.**

A restore against a feed you are not signed in to does not fail with *"you are not signed in"*. It
fails with a resolution error that reads as **"the package is not on the feed"** — which is the
wrong diagnosis, and the wrong diagnosis sends someone to change the pin. That is the single thing
`AGENTS.md` says a failed restore must never cause, so the attempt is not made at all.

The order matters and is asserted by `decision-cache-hit` from the other side: a cache hit beats a
missing sign-in, because a restore that resolves from disk never reaches the feed. Here the cache
is empty, so there is nothing to fall back on.

**What it must say, and what it must not.** The sign-in is the person's to run, not the agent's —
`uip login` is at the top of the ask-first list, it rewrites the stored token, and on Automation
Suite it needs `--authority` pointed at the right host. So the output points at `/connect`, which
walks a non-specialist through it a step at a time, and `notContains` asserts that **no `uip login`
command line is printed**: a command in the output reads as a command to run, and this one is not
the agent's to run.

Exit **1**, unlike `decision-consent-missing`. Waiting for an answer is not a failure; being unable
to proceed is. The pin is still written either way, and the output says so, because the thing a
person must not conclude here is that the pin needs re-applying.
