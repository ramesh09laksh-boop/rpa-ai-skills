# `ready-login-needed`

**One pause, after opening the page - not instead of opening it.**

Identical to `ready-no-login` except that the solution design says the start page needs a login.
That single answer is the difference between a stage that runs and a stage that waits, which is
why it is now a required row in the SDD outline (the `standards` skill,
`references/sdd-outline.md`).

Three things asserted in the sentence:

| | |
|---|---|
| *"the page I've opened"* | the URL is opened **first**. Pausing before opening it wastes the round trip |
| *"the robot's account (not an admin account)"* | the `web` skill's capture-role prerequisite. A selector captured as an administrator carries admin-only ancestors and cannot resolve from the robot's session |
| *"never ask you to type a password here"* | said **proactively**, because the alternative is a person typing one into the chat |

And `/start next` **is** expected here - this is the one ready case that hands back.

