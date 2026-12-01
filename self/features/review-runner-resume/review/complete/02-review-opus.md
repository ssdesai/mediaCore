# 02 — review: review-runner-resume

Round 2: the rework of round 1's escalation (`escalations/01-review-opus.md`). Judge the
whole diff against the owner's brief (`OWNER_BRIEF.md`, items 2, 4 and 6) and the
contracts below, as round 1 did; then the rework.

## What the feature was supposed to do

Three defects in `run-review.sh`, found while orchestrating humanNetworkMap features:

- **Item 2: review passes missing from `plans`.** Every stem the review queue holds
  (`NN-audit-opus`, `NN-conformance-<model>`, the review itself, in any of `incomplete/`,
  `inprogress/`, `complete/`, `failed/`) must end the round in the manifest's `plans[]`, so
  `report.py` prices it and reports no orphan. The runner adds a missing stem itself,
  whatever path dropped it. A stem already listed is never added twice.
- **Item 4: the conformance diff shows the feature's own files first.** In a consuming repo
  the vendored `agentTooling/` tree comes after the feature's other files, under the one
  `CONFORMANCE_DIFF_MAX_BYTES` cap. A pull feature (`pull-agenttooling-pr<N>`) and `--self`
  keep the diff as it was. The `--stat` lists every changed file; the truncation line holds.
- **Item 6: a pass that died partway resumes by itself.** A plain re-run after a runner died
  with the review in `review/inprogress/` and its audit or conformance check (same NN) in
  `review/complete/` finishes the round with no hand move: a finished check is reused while
  its `check_end` stamp still matches (HEAD, base; the audit's tree and report; the
  conformance stream), and is otherwise re-queued to run again before the review.

Excluded: `feature-start.sh`, `analysis/orchestration_capture.py`, the last four entries of
`self/BACKLOG.md`, and any change to what the close refuses.

## The rework in this round

Round 1 escalated one finding: the audit-side tests (`self/tests/security-audit.sh` M1–M3,
N8) were never run by the gate, which only syntax-checked that script. Round 2:

- `self/gate.sh` records `security-audit.sh` beside `brief-conformance.sh` (the whole
  script, run once and green before the line was added), and `self/tests/README.md` says so.
- From round 1's suggestions: a re-queued audit's earlier `audit-report.md` is deleted, as an
  earlier conformance report is, so a re-run that writes the same bytes is not read as no
  report; `check_end_field` reads every key from the one latest `check_end` stamp for the
  plan, never filling a missing key from an earlier stamp.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- The existing guarantees: a hook change's review never runs without its security audit
  before it; a review with an owner brief never runs without its conformance check before it;
  the review stays the pass's LAST plan; a hand-written or other-model audit is still refused.
- A reused finished check yields what a fresh one does: `conformance-report.md` from its
  stream, committed by the round; an `audit_end` stamp with the round's head and the audit's
  real verdict, `stale` when the audit-path tree changed since it ran.
- A stale finished check re-runs with its usage sidecar kept beside it.
- Validity is decided by the latest `check_end` stamp alone; no stamp → stale, re-run.
- Tests in the gate, both halves: `brief-conformance.sh` Y1, Y2, Z2 and `security-audit.sh`
  M1–M3, N8 are `record`ed by `self/gate.sh`.
- `LIFECYCLE.md`, `RUNNER.md` and the READMEs describe the new behaviour.

## Verdict

"No findings" is a legitimate and useful verdict: say so outright when nothing is wrong.
