# `decision-public-feed`

Case 2: **nothing to sign in to.** `api.nuget.org` and a local folder feed. The cache is empty, so
the restore genuinely will go out to a feed — and that feed authenticates no one, which is the
whole question.

The ask-first rule in `AGENTS.md` is *"does this authenticate to, or change, Orchestrator?"*, not
*"does this reach the network?"*. A restore against nuget.org reaches the network and does neither,
so asking about it trains people to click past the question that matters.

Both a URL and a UNC/local path are in the list so the source filter is exercised on both shapes;
the local `UiPath\Packages` folder is a real source on this estate's machines and turned up in the
first live run of this decision.

**How "Orchestrator-hosted" is decided**, since neither of these matches it: the URL contains
`orchestrator` (case-insensitive), **or** its host equals the `Orchestrator host` row in the
project's own `AGENTS.md` Environment block. The second is what catches a tenant feed whose URL
does not say "orchestrator" anywhere — and it works because the project already records that host
for other reasons.

**Unreadable configuration is not this case.** If no sources can be read at all, the script treats
it as the Orchestrator case and asks, because guessing wrong in the other direction means
authenticating without consent. That branch is `decision-consent-missing`'s territory.
