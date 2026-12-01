Verdict: clean

# Review — conformance-feature-deliverables

## What the batch was supposed to do

Owner item 1: `run-review.sh` left the whole `<features>/<slug>/` folder out of the conformance
diff, so a feature whose only deliverable is a `FINDINGS.md` in that folder got an empty diff
and could not close. The fix: leave out only the lifecycle's own bookkeeping and let every other
file in the folder reach the check.

## Does it do it

Yes. I read the change from `git diff origin/main...HEAD`:

- `plan-runner-roots.sh` adds a single list, `CONFORMANCE_BOOKKEEPING`. It is built from
  `COST_FILES`, `COST_USAGE_QUEUES`, `ESCALATIONS_DIR_NAME`, `AUDIT_REPORT_NAME`,
  `CONFORMANCE_REPORT_NAME`, `OWNER_BRIEF_NAME`, `OWNER_RULINGS_NAME` and
  `ARCHIVED_REPORT_NAME` (moved here from its two copies), plus new named constants for
  `interactive/`, `NOTES.md`, `CHECKPOINT.md` and `gate-report*.txt`. It also adds
  `conformance_bookkeeping_excludes`, which turns the list into `:(exclude)` pathspecs.
- The list names what to leave out, not what to keep, so a deliverable with a new name needs no
  change. `NOTES.md` has a table that says why each member is in the list. I checked the list
  against `git ls-files self/features`. Every file a script writes is covered: plan streams and
  `.usage.json` sidecars live inside the queue folders. The only files not covered are
  hand-written by individual features (`prototype/`, `brief.md`, `rework-brief.md`, `SPEC.md`).
- `run-review.sh`: the diff size check, the `--stat` and the cut diff all use the same
  `CONFORMANCE_EXCLUDES`. The truncation line is computed from the same diff it cuts, so it
  stays true. `conformance_vendored_last` is unchanged. In a consuming repo, deliverables
  appear in the first half (the feature's own files), before `agentTooling/`, under the one
  `head -c` cap (Z2e). The prompt's sentence about what is left out is accurate.
- `feature-close.sh`'s carry-forward change lists use the same list (with `top` magic). A change
  to a cited `FINDINGS.md` now stops the carry (Z3d). Under the old code that item would have
  been carried, so the test does tell the two versions apart.
- Self-grading is still blocked. Review and conformance reports, plans, streams, `NOTES.md` and
  the review brief stay out, including in round 2 after round 1's reports are committed
  (Z3b, Z3c; the existing C1/S checks still pass).
- Code features are unchanged: the `--stat` and the diff are byte-identical to the old
  whole-folder exclude (Z3f).
- `LIFECYCLE.md`, `RUNNER.md`, `self/tests/README.md` and the header of `brief-conformance.sh`
  all describe the new behaviour. The new checks use `grep >/dev/null` and never `grep -q` at
  the end of a pipe.

All gate checks passed (Z2e and Z3a–Z3f included), with none skipped.

## Fixed in this pass

- `self/BACKLOG.md`: the carry-forward entry ("does not see a change to a file in the feature's
  own directory") still described the old `":(top,exclude)$FEATURE_REL/"` exclude. This feature
  closes the deliverable half of that entry. I reworded it to the part still open: a
  *bookkeeping* file such as `NOTES.md` can anchor a carry through `--tracked`, but a change to
  it is not counted as a change.

## Escalated

None.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — Conformance cannot see a deliverable inside the feature's own folder | `run-review.sh:226-243`; `plan-runner-roots.sh:739-758`; `self/tests/brief-conformance.sh` Z3a, Z3b, Z3e | done |
| Contract: one constant built from the existing name constants | `plan-runner-roots.sh:719-747` (`CONFORMANCE_BOOKKEEPING`) | done |
| Contract: order and cap, deliverables before the vendored tree, pull/`--self` path order unchanged | `run-review.sh` `conformance_diff`; Z2e; Z2d unchanged | done |
| Contract: `--stat` uses the same pathspecs, truncation line true | `run-review.sh:227,238-243`; Z3a, Z2e | done |
| Contract: no self-grading | Z3b, Z3c; C1/S checks still pass in the gate report | done |
| Contract: code features unchanged byte for byte | Z3f | done |
| Contract: close carry-forward uses the same exclusions | `feature-close.sh:741,749`; Z3d | done |
| Contract: tests beside Z2 with `grep >/dev/null` quiet greps | `self/tests/brief-conformance.sh` Z2e, Z3a–Z3f | done |
| Contract: docs describe what the conformance diff carries | `LIFECYCLE.md:604-616,648-650`; `RUNNER.md:118-123`; `self/tests/README.md:4020-4031` | done |

## Deviations from the brief

- [note] `NOTES.md`, `CHECKPOINT.md`, `escalations/`, `interactive/` and `rulings.md` are in the bookkeeping list although the owner's example list ("manifest, review plans, reports, timing and cost files") does not name them. The plan required them, and leaving `NOTES.md` out keeps the existing rule that the implementer's notes never reach the check.
- [note] Hand-written files in a feature folder (`brief.md`, `rework-brief.md`, `SPEC.md`, `prototype/`) now reach the conformance diff as deliverables. None of the features that carry one is still open.
- [note] `ARCHIVED_REPORT_NAME` moved from `run-review.sh` and `feature-close.sh` into `plan-runner-roots.sh`. The value is the same; only the duplicate definitions are gone.
