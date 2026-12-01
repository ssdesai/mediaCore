# 02 — review: held-pr-no-merge-request

Round 2, scoped. Round 1 (`review/complete/01-review-opus.md`) came back clean and its
security audit clean, but the conformance check marked owned item 2 `partial`: `self/gate.sh`
and `self/PROJECT_FACTS.md` are touched and `self/README.md` did not state the rule
(`self/features/held-pr-no-merge-request/conformance-report.md`). Round 1's review also noted
that the held-PR `skip` line in `feature-close.sh` said the PR "stays open" even when `pr.sh`
had failed to open it. This round's commits since round 1's review stamps add a paragraph to
`self/README.md` and reword that one `skip` line. "No findings" is a legitimate verdict.

## What the feature was supposed to do

As in `review/complete/01-review-opus.md` and `self/features/held-pr-no-merge-request/
OWNER_BRIEF.md` (items 1–2 owned): the close never requests a merge for a PR that waits for
the owner — exactly the PRs titled `[deviations]` — decided by the one function that decides
the title mark, failing closed. Every README of a folder touched states the rule and the
residual (a session or a person can still merge a marked PR by hand).

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff. This round's own change is the commits after round 1's
`held-pr-no-merge-request: review stamps`; read the whole diff for context, judge those.

## Contracts to hold it to

- **Docs complete.** `self/README.md` now states the rule (the close never asks the forge to
  merge a PR waiting for the owner, so `PR_AUTO_MERGE=1` merges only unmarked PRs) and the
  residual, accurately against `feature-close.sh` and `conformance.py hold`. Check every other
  README of a folder this feature's diff touches says the same.
- **The reworded `skip` line** is true whether or not `pr.sh` opened the PR, and every test
  that asserts on that line (`self/tests/held-pr-no-merge-request.sh`) still passes.
- **Nothing else changed**: no behaviour change in `feature-close.sh` beyond the wording.

## Verdict
