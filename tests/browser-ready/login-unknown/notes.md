# `login-unknown`

**Do not assume either way.** Everything on the PC is ready; the solution design simply does not
say whether the start page needs a login.

Guessing *no* means driving a sign-in page as though it were the application. Guessing *yes*
re-introduces exactly the pause this script exists to remove. So it asks **that one question**, and
says why it is worth answering:

> ... does <url> need a login? If it does not, I can open it and carry on without stopping.

That last clause is deliberate: it tells the person what their answer buys, which is what makes it
worth their reading. The permanent fix is upstream - *does the start page need a login* is now a
required row in the SDD outline, so stage 4-5 normally has the answer before it asks (the
`standards` skill, `references/sdd-outline.md`).

`neverSays` asserts no *Please log in* leaks out here: an unanswered question is not a login
prompt.

