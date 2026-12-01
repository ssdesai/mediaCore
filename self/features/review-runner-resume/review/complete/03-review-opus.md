# 03 — review: review-runner-resume

Round 3. Round 2 came back clean, but the close refused because the feature README
(`self/features/review-runner-resume/README.md`) was still the template. That README was
then filled in, in commit `review-runner-resume: fill the feature README`, which is the
only change since round 2's judged head. Judge the whole diff against the owner's brief
(`OWNER_BRIEF.md`, items 2, 4 and 6) and the contracts below, as rounds 1 and 2 did. Then
check that the README is true of the diff.

## What the feature was supposed to do

Three defects in `run-review.sh`, found while orchestrating humanNetworkMap features:

- **Item 2: review passes missing from `plans`.** Every stem the review queue holds must
  end the round in the manifest's `plans[]`, so that `report.py` prices it. This covers
  `NN-audit-opus`, `NN-conformance-<model>` and the review itself, in any of
  `incomplete/`, `inprogress/`, `complete/` or `failed/`. The runner adds a missing stem
  itself, whatever path dropped it, and never adds a listed stem twice.
- **Item 4: the conformance diff shows the feature's own files first.** In a consuming
  repo, the vendored `agentTooling/` tree comes after the feature's other files, under the
  one `CONFORMANCE_DIFF_MAX_BYTES` cap. A pull feature (`pull-agenttooling-pr<N>`) and
  `--self` keep the diff as it was.
- **Item 6: a pass that died partway resumes by itself.** The case: the runner died with
  the review in `review/inprogress/` and its audit or conformance check (same NN) in
  `review/complete/`. A plain re-run then finishes the round with no hand move. A finished
  check is reused while its latest `check_end` stamp still matches. Otherwise it is
  re-queued to run again before the review.

Excluded: `feature-start.sh`, `analysis/orchestration_capture.py`, the last four entries
of `self/BACKLOG.md`, and any change to what the close refuses.

## The change in this round

- `self/features/review-runner-resume/README.md`: the title, the goal paragraph, the plan
  table (rounds 1 and 2) and the "Deliberately excluded" list. Check that each claim
  matches the code and the tests in the diff. The Machine-readable fence is the start's
  and the runner's, not hand-written.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then run
`git diff origin/main...HEAD --stat`, then the full diff. Use the local `main` only when
there is no `origin`.

## Contracts to hold it to

- A hook change's review never runs without its security audit before it.
- A review with an owner brief never runs without its conformance check before it.
- The review stays the pass's last plan.
- A hand-written or other-model audit is still refused.
- A reused finished check yields what a fresh one does.
- A stale finished check re-runs, with its usage sidecar kept beside it.
- Validity is decided by the latest `check_end` stamp alone.
- The tests are recorded by `self/gate.sh`: `brief-conformance.sh` (Y1, Y2, Z2) and
  `security-audit.sh` (M1–M3, N8).
- `LIFECYCLE.md`, `RUNNER.md` and the READMEs describe the new behaviour.

## Verdict

"No findings" is a legitimate and useful verdict. Say so outright when nothing is wrong.
