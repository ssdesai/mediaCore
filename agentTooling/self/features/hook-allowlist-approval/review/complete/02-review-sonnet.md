# 02 — review: hook-allowlist-approval, round 2

The re-review of round 2's rework, scoped to the items review 01 escalated
(`../../escalations/01-review-opus.md`) and the conformance check's item 7. It does not hunt
for new problems outside them. "No findings" is a legitimate verdict.

## What the feature was supposed to do

Round 1's review found the code right and escalated three wording items, all under item 7 of
`../../OWNER_BRIEF.md` (the READMEs describe the approval as it now is); the conformance
check added a fourth. The rework owes exactly these, and no change of behaviour:

1. **`hooks/README.md`, the quoted operator word.** The sentence that said `command_allowed`
   refuses a line holding one (`quoted_separator_word`, deleted) now says the approval reads
   the line through `simple_line`, which returns the word as a literal argument, so
   `grep ';' README.md` is approved and every per-command rule still judges it.
2. **`hooks/README.md`, "The fail-closed rule".** It no longer says such a line is never
   approved by `fails_closed` in `command_allowed`: `fails_closed` is the deny side's, an
   unquoted substitution or heredoc is outside the simple line, and a quoted literal is
   approved under the per-command rules.
3. **The `bash_refuses` docstring** in `hooks/allow-repo-commands.sh` says its answer also
   withdraws an approval (`command_allowed` and the orchestrator's record-move ALLOW).
4. **The root `README.md`'s `hooks/` row** no longer calls `simple_line.py` "wired into
   nothing yet".

Round 1 also suggested two pre-existing, non-blocking problems for `self/BACKLOG.md`; the
rework files both there (the quoted pattern character in `value_confined`, and the
orchestrator's record move reading the raw line).

Excluded: everything round 1 judged done; the third build feature (`hook-allowlist-deny`).
The two `[decide]` deviations of round 1 (`echo a \> b` sent back; the brace expansion kept
as a refusal only) are the owner's to rule and are carried forward as they stand, not
re-judged here.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff. The rework alone is the diff from the commit
`hook-allowlist-approval: review stamps` of round 1 to `HEAD`.

## Contracts to hold it to

- The rework's diff touches only `hooks/README.md`, `README.md`, `self/BACKLOG.md`, one
  docstring in `hooks/allow-repo-commands.sh` (no code line), and this feature's own
  directory.
- Each of the four passages says what the code does: check each against `command_allowed`,
  `bash_refuses`' callers and `self/tests/hook-cloud-profile.sh` table `T`.
- `./self/gate.sh` is green on the head.
- The acceptance table carries every owned item of `OWNER_BRIEF.md`, and the deviations
  section carries round 1's deviations forward with their tags.

## Verdict
