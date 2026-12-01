# 01 — review: review-runner-resume

Written before the build, from the owner's brief (`OWNER_BRIEF.md`, items 2, 4 and 6) and
the orchestrator's implementer brief. Judge the diff against those, not against NOTES.md.

## What the feature was supposed to do

Three defects in `run-review.sh`, found while orchestrating humanNetworkMap features:

- **Item 2: review passes missing from `plans`.** Every stem the review queue holds
  (`NN-audit-opus`, `NN-conformance-<model>`, the review itself, in any of `incomplete/`,
  `inprogress/`, `complete/`, `failed/`) must end the round in the manifest's `plans[]`,
  so `report.py` prices it and reports no orphan. The runner adds a missing stem itself,
  whatever path dropped it: the early return when a stub is already queued, a `set-plans`
  that failed with only a warning, a resumed pass, or a coordinator's own `set-plans` that
  replaced the list. A stem already listed is never added twice.
- **Item 4: the conformance diff shows the feature's own files first.** In a consuming
  repo, `build_conformance_prompt` puts the vendored `agentTooling/` tree after the
  feature's other files, under the one `CONFORMANCE_DIFF_MAX_BYTES` cap, so a big subtree
  pull cannot push the feature's own files out of the cut. A pull feature
  (`pull-agenttooling-pr<N>`), whose subject is the vendored tree, keeps the diff as it
  was; so does `--self` mode, where there is no vendored tree. The `--stat` still lists
  every changed file and the truncation line still states the cap and the whole size.
- **Item 6: a pass that died partway resumes by itself.** After a runner dies with the
  review in `review/inprogress/` and the audit or conformance check of the same NN
  already in `review/complete/`, a plain re-run finishes the round with no hand move. A
  finished check counts as present only while its result is still valid: the same HEAD
  and the same diff base it judged (and, for the audit, the same audit-path tree and the
  report it wrote; for the conformance check, a stream holding its answer). Otherwise the
  runner re-queues the missing or stale pass itself, so it runs before the review.

What it excludes: `feature-start.sh`, `analysis/orchestration_capture.py`, the last four
entries of `self/BACKLOG.md` (sibling features own those), and any change to what the
close refuses.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- The existing guarantees: a hook change's review never runs without its security audit
  before it; a review with an owner brief never runs without its conformance check before
  it; the review stays the pass's LAST plan, so it keeps the held `plan_end` the round's
  verdict is stamped on; a hand-written or other-model audit is still refused.
- A reused finished check yields what a fresh one does: `conformance-report.md` written
  from its stream and committed by the round; an `audit_end` stamp with the round's head and
  the audit's real verdict, `stale` when the audit-path tree changed since it ran.
- A stale finished check is re-run with its usage sidecar kept beside it, so the earlier
  attempt's cost is merged, not overwritten.
- The `timing.jsonl` record a finished check leaves (its head, base and, for the audit,
  tree and report fingerprints) is what validity is decided by; a check with no such record
  (one finished before this change) is treated as stale and re-run, never trusted.
- Tests in the gate: a runner killed after conformance and before the review, re-run
  plain, completes the round; the same for the audit; a HEAD that moved since the finished
  check re-runs it; after those rounds every stem under `review/complete/` is in `plans[]`
  and `report.py` lists no orphan; a consumer feature whose vendored change is larger than
  the cap keeps its own files inside the cut; a pull feature's diff is unchanged.
- `LIFECYCLE.md`, `RUNNER.md` and the READMEs (`self/tests/README.md`, the root
  `README.md` entry for `run-review.sh`) describe the new behaviour, and no longer tell a
  coordinator to move a review back by hand.

## Verdict

"No findings" is a legitimate and useful verdict: say so outright when nothing is wrong.
