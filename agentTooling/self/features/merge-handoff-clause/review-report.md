Verdict: clean

# Review — merge-handoff-clause

## What the batch was supposed to do

Cut "or to a session that holds the repo" from `ORCHESTRATION.md` ("The parent merges only in its own GitHub scope") and `LIFECYCLE.md` ("Propagate", step 4). A merge the parent cannot make then goes to the owner only, as the hand-off block of `ORCHESTRATION.md` Rules: the child's session URL and the words to type there, or GitHub with "Create a merge commit". Each file keeps one sentence, not two that overlap, and `LIFECYCLE.md` points to the rule instead of restating it.

## Whether it does it

Yes.
- `ORCHESTRATION.md:264-268`: the two overlapping sentences are now one. It keeps the scope condition, sends the merge to the owner as the Rules hand-off block (session URL and words, or GitHub "Create a merge commit"), and keeps "never as a word relayed to the child, which refuses it".
- `LIFECYCLE.md:1329`: now reads "hands the merge to the owner as the hand-off block of `ORCHESTRATION.md` → "Cloud sessions"". It names the owner only and does not restate the block. "Cloud sessions" (`ORCHESTRATION.md:108`) is the section holding the bullet, and that bullet names the Rules entry (`ORCHESTRATION.md:420`).
- Outside `self/features/*`, `grep -rn 'holds the repo'` finds the phrase nowhere. The hits inside are this feature's own records and the history of `owner-handoff-links`, which stays as it is.
- No other line of either file changed, and no script, hook or test changed. The only other paths in the diff are this feature's records under `self/features/merge-handoff-clause/`.
- No test in `self/tests/` pins the removed text.
- Gate: `self/gate-report.txt` verdict is "all checks passed".

## Fixed in this pass

None.

## Escalated to the next round

None.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — A merge the parent cannot make goes to the owner, never to another session | `ORCHESTRATION.md:264-268`, `LIFECYCLE.md:1329` | done |
| Contract: 'holds the repo' appears nowhere outside `self/features/*` | `grep -rn 'holds the repo'` (feature records only) | done |
| Contract: ORCHESTRATION bullet keeps the scope rule, the owner hand-off block and the "never relayed to the child" clause | `ORCHESTRATION.md:264-268` | done |
| Contract: LIFECYCLE Propagate step 4 names the owner only and points to "Cloud sessions" without restating the block | `LIFECYCLE.md:1329` | done |
| Contract: no other line, script, hook or test changed; only this feature's records added | `git diff origin/main...HEAD --stat` | done |
| Contract: no test pins the removed text | `grep` over `self/tests/` (no match) | done |

## Deviations from the brief

None
