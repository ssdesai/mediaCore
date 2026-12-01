# 01 — review: conformance-feature-deliverables

Review this feature against the spec below, from the diff itself, not from the builder's
account. "No findings" is a legitimate verdict: say so when the diff holds every contract.

## What the feature was supposed to do

Owner item 1: the conformance check could not see a deliverable kept in the feature's own
folder. `run-review.sh` left the whole `<features>/<slug>/` directory out of the diff it
hands the conformance pass, so a measurement-only feature that delivers only a
`FINDINGS.md` there got an empty diff, every owner item came back not done, and
`feature-close.sh` refused even after a clean review.

The feature changes the conformance diff so the feature's own folder contributes every file
that is NOT the lifecycle's own bookkeeping:

- the bookkeeping set is named as ONE constant, decided from what the lifecycle actually
  writes in a feature folder (manifest `README.md`, the plan queues `auto/` `verify/`
  `review/` `interactive/` with their sidecars and streams, `escalations/`, the reports
  `report.*`, `review-report.md`, `conformance-report.md`, `audit-report.md`,
  `timing.jsonl`, `planning.json`, `routing.json`, `OWNER_BRIEF.md`, `rulings.md`, the
  builder's `NOTES.md` and `CHECKPOINT.md`, a gate report), and the feature's NOTES.md
  says why each member is in it;
- it is an exclude list of bookkeeping, not an include list of deliverables, so a new
  deliverable name needs no change.

Excluded from scope: the round budget's docs-only rule (anything under the feature folder
still counts as docs-only); the review prompt's own diff instructions.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- **One constant.** The bookkeeping set is one named constant (expected
  `CONFORMANCE_BOOKKEEPING` in `plan-runner-roots.sh`), built from the existing name
  constants where they exist (`COST_FILES`, `COST_USAGE_QUEUES`, `ESCALATIONS_DIR_NAME`,
  `AUDIT_REPORT_NAME`, `CONFORMANCE_REPORT_NAME`, `OWNER_BRIEF_NAME`, `OWNER_RULINGS_NAME`,
  `ARCHIVED_REPORT_NAME`), no magic literal outside a named constant.
- **Order and cap (#193, `self/features/review-runner-resume/`).** In a consuming repo the
  feature folder's deliverables are among the feature's own files, BEFORE the vendored
  `agentTooling/` tree, under the same `CONFORMANCE_DIFF_MAX_BYTES` cut;
  `conformance_vendored_last` and the pull-feature/`--self` path-order case unchanged.
- **The `--stat` and the truncation note.** The prompt's `--stat` uses the same pathspecs as
  the diff, so it lists the deliverables; the truncation line stays true.
- **No self-grading.** The conformance pass never sees its own earlier
  `conformance-report.md`, the review reports, review plans or streams, NOTES.md or the
  review brief (S-group checks of `self/tests/brief-conformance.sh` that NOTES.md and the
  review brief never reach it must still pass).
- **Unchanged for code features.** A feature with code changes and only bookkeeping in its
  folder gets the same diff and `--stat` as before, byte for byte.
- **The close's carry-forward** (`feature-close.sh`, `conformance-carry-forward`) leaves out
  of its change lists exactly what the check's diff leaves out, so a change to a
  `FINDINGS.md` stops the carry of an item that cites it.
- **Tests** in `self/tests/brief-conformance.sh`, beside Z2: a FINDINGS.md-only feature gets
  a non-empty diff naming it and its items can be closed as done; bookkeeping never appears
  in the diff (including round 2, after round 1's reports are committed); an ordinary code
  feature's diff is unchanged; a consumer FINDINGS.md comes before the vendored tree. Quiet
  greps in new checks are `grep >/dev/null`, never `grep -q` at the end of a pipe.
- **Docs.** `LIFECYCLE.md` ("The owner's brief and the conformance check"), `RUNNER.md` and
  `self/tests/README.md` describe what the conformance diff carries; the prompt's own
  sentence about what is left out is true.

## Verdict
