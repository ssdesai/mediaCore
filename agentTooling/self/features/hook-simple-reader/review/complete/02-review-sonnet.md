# 02 — review: hook-simple-reader, round 2

The re-review of round 2's rework, scoped to the two items review 01 escalated
(`../../escalations/01-review-opus.md`). It does not hunt for new problems outside them.
"No findings" is a legitimate verdict.

## What the feature was supposed to do

Round 1's review found the feature right in structure and escalated two items:

1. **The reader admitted an assignment value that zsh expands.** `V==ls p0` and
   `V=a:=ls p0` were in the grammar with literal values, and `zsh -f` reads them as
   `V=/usr/bin/ls` and `V=a:/usr/bin/ls`. The rework owes: `hooks/simple_line.py` refuses an
   unquoted `=` in an assignment's value under a named condition; rows for both lines in
   `OUTSIDE_GRAMMAR`; corpus B no longer builds such a value; the refusal recorded in
   `NOTES.md` with the zsh evidence; `hooks/README.md` naming it among the refusals beyond
   §1 with the right count.
2. **Check 1 passed a line on which the shell ran nothing.** The rework owes: an assertion
   in `self/tests/hook-grammar-differential.sh` that every command the separators say must
   run was invoked, when every command names a stub and no word holds a pattern (a pattern
   line may be excused, and so may a redirect that can stop a command); and a
   `KNOWN_DISAGREEMENTS` row where the shell runs nothing and the reading owes an invocation,
   so the assertion is shown to fire.

Excluded: everything round 1 judged done, and the second and third build features.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff. The rework is the commits after `hook-simple-reader: review stamps`.

## Contracts to hold it to

- `python3 -c` aside, try the two lines yourself: `refusal("V==ls p0")` and
  `refusal("V=a:=ls p0")` name a condition, and `simple_line("X='=ls' ls")` still reads the
  quoted value as a literal.
- `bash self/tests/hook-grammar-differential.sh` passes under every shell found, and reports
  the new assertion as a check of its own.
- The excuses of the new assertion are stated in the test and are no wider than what can
  really stop a command; an excuse that swallows every line is a finding.
- `git diff origin/main...HEAD -- hooks/allow-repo-commands.sh` is still empty and no
  existing test file changed.
- `hooks/README.md`, `self/tests/README.md` and the feature's `NOTES.md` describe the rework.
- `./self/gate.sh` is green on the head.

## Verdict
