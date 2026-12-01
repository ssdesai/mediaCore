Verdict: clean

# Review round 2: held-pr-no-merge-request

## What the batch was supposed to do

Round 1 came back clean, but the conformance check marked owned item 2 `partial` because
`self/README.md` did not state the rule. Round 1's review also noted that the held-PR `skip`
line said the PR "stays open" even when `pr.sh` had failed to open it. This round's commit,
`7f81c44`, adds a paragraph to `self/README.md` and rewords that one `skip` line in
`feature-close.sh`.

## Whether it does it

Yes.

- **`self/README.md`** (lines 15–21) now states the rule. The close never asks the forge to
  merge a PR that waits for the owner, so `PR_AUTO_MERGE=1` merges only unmarked PRs. It
  states the three producers: ruled items, the audit's open findings at the cap, and the
  review's deviations. It says the decision comes from `conformance.py hold`, the same
  function the title mark comes from, and that an undecided PR is held too. It also states
  the residual in the brief's own words. This matches `feature-close.sh:838-842`.
- **`feature-close.sh:842`**: the reworded tail ("merging it is the owner's, by hand") no
  longer claims the PR exists, so it is true whether or not `pr.sh` opened it. Nothing else in
  `feature-close.sh` changed in this round; `git show 7f81c44` shows a one-line diff. The test
  (`self/tests/held-pr-no-merge-request.sh:346`) matches only "waits for the owner's
  decision" and the reason, which the rewording keeps, so the assertion still holds. The gate
  report for this head is green.
- **Other READMEs of touched folders.** `README.md`, `templates/plans/README.md` and
  `self/tests/README.md` (the D1 entry) state the rule and the residual. `templates/README.md`
  stated the hold but not that `PR_AUTO_MERGE=1` merges only unmarked PRs, and not the
  residual. I fixed that in this pass (below). `self/PROJECT_FACTS.md` is not a README. Its
  self-test note at line 113 states the hold and points to `LIFECYCLE.md`.

## Fixed in this pass

- `templates/README.md:117`: after the sentence saying the hold is `feature-close.sh`'s own,
  I added that `PR_AUTO_MERGE=1` therefore merges only unmarked PRs, plus the residual: a
  session or a person can still merge a marked PR by hand, and the harness only guarantees it
  never does so itself. Without this, the `templates/` folder's README states the rule but
  not the residual that owner item 2 requires. This is not an audit path.

## Escalated

None.

## Suggestions (audit path, not changed)

- `feature-close.sh:839`: the fail-closed `skip` line ("read it and merge it by hand") has
  the same flaw round 1 found in the held line. When `pr.sh` failed to open the PR, there is
  nothing to read or merge, and line 815 has already told the reader to open it by hand. It
  is still true enough to be harmless: no merge is requested either way. If someone touches
  that line later, they could reword it the same way as line 842. It is not changed here
  because `feature-close.sh` is an audit path.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — The close never requests a merge for a PR that waits for the owner | `feature-close.sh:836-850` (hold and fail-closed branches before `--merge-request`); `self/tests/held-pr-no-merge-request.sh` (U1, M-cases, M6) green in `self/gate-report.txt` | done |
| 2 — The docs say the harness never merges past the owner | `LIFECYCLE.md`, `ORCHESTRATION.md`, `README.md` (D1 in `self/tests/held-pr-no-merge-request.sh`); `self/README.md:15-21`; `templates/README.md:115-119`; `templates/plans/README.md:90-96`; `self/tests/README.md:3827-3829` | done |
| Contract: Docs complete (`self/README.md` and every touched folder's README state the rule and the residual) | `self/README.md:15-21`; `templates/README.md:115-119` (fixed this pass) | done |
| Contract: the reworded `skip` line is true whether or not `pr.sh` opened the PR, and its tests still pass | `feature-close.sh:842`; `self/tests/held-pr-no-merge-request.sh:346`; `self/gate-report.txt` | done |
| Contract: no behaviour change in `feature-close.sh` beyond the wording | `git show 7f81c44 -- feature-close.sh` (one line, inside an `echo` string) | done |

## Deviations from the brief

None
