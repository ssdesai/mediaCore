Verdict: clean

# Review 03 — review-runner-resume

## What the batch was supposed to do

Fix three gaps in `run-review.sh` that the owner found while orchestrating humanNetworkMap features:

- **Item 2.** Every review-queue stem must end the round in the manifest's `plans[]`, so `report.py` prices it. That covers the audit, the conformance check and the review, in any queue state.
- **Item 4.** In a consuming repo, the conformance diff must put the vendored `agentTooling/` tree after the feature's own files.
- **Item 6.** After a runner dies between a check and the review, a plain re-run must finish the round with no hand move.

Round 2 came back clean. The close then refused because the feature README was still the template. The only change since round 2's judged head is commit `9ecffea` (`review-runner-resume: fill the feature README`). It replaces the template with:

- a title and a goal paragraph;
- the plan table for rounds 1 and 2;
- the "Deliberately excluded" list.

## Does it?

Yes. The code is unchanged since round 2, which judged the whole diff clean against items 2, 4 and 6 and the contracts. I re-checked the code the README names, and every claim in the new README matches it:

- **Item 2.** `reconcile_review_plans` (`run-review.sh:639`) checks all four queue states and dedupes against `plans` plus `missing`. It runs before the pass (`:969`) and before the round commit (`:1261`).
- **The next-round hint.** It no longer tells the coordinator to run `set-plans`. The only `set-plans` text left is the warning printed when the write fails (`:662`).
- **Item 6.** `stamp_check_end` (`:582`) records head and base, plus tree and report for the audit only, as the README says. `finished_check_valid` (`:605`) reuses a check only while its latest stamp matches. `requeue_finished_check` (`:624`) moves the check and its sidecars to `CHECK_REQUEUE_STATE`, which is `inprogress/`.
- **Plan table.**
  - Round 1's audit judged only `run-review.sh`. That was the one audit path in commit `822cd35`; `self/gate.sh` changed in round 2.
  - Round 1's review escalated because the gate never ran `security-audit.sh`. That matches `escalations/01-review-opus.md`.
  - Round 2 was clean.
- **"Deliberately excluded".** The list matches the plan's exclusions.
- **Machine-readable fence.** It already lists the round-3 stems (`03-audit-opus`, `03-conformance-opus`, `03-review-opus`), which shows item 2 working on this feature itself.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 2 — Review passes not in the manifest's `plans` | `run-review.sh:639` `reconcile_review_plans`, called at `:969` and `:1261`; `brief-conformance.sh` Y1d, Y2b; `security-audit.sh` M1d, gated; the README fence lists every 01–03 review stem | done |
| 4 — Conformance reads the vendored tree first | `run-review.sh` `conformance_diff` / `conformance_vendored_last`; `brief-conformance.sh` Z2a–Z2d | done |
| 6 — `run-review.sh` can't resume cleanly after its runner dies partway | `run-review.sh:582` `stamp_check_end`, `:605` `finished_check_valid`, `:624` `requeue_finished_check`; `brief-conformance.sh` Y1a–e, Y2a–b; `security-audit.sh` M1a–e, M2a–b, M3, N8a–b | done |
| Plan: the feature README's title, goal, plan table and exclusions are true of the diff | `self/features/review-runner-resume/README.md:1-35` checked against `run-review.sh:580-664`, commit `822cd35`'s files and `escalations/01-review-opus.md` | done |
| Contract: a hook change's review never runs without its security audit before it | audit queued or re-queued in `inprogress/`, where `NN-audit` sorts before `NN-review`; N8a | done |
| Contract: a review with an owner brief never runs without its conformance check before it | conformance queued or re-queued before the review; Y1a–b | done |
| Contract: the review stays the pass's last plan | sort order `NN-audit` < `NN-conformance` < `NN-review`; M3 | done |
| Contract: a hand-written or other-model audit is still refused | reuse requires the complete copy to equal the rendered template; N9 | done |
| Contract: a reused finished check yields what a fresh one does | conformance report written from the reused stream (Y1c); `audit_end` uses `REUSED_AUDIT_TREE` (M1c) | done |
| Contract: a stale finished check re-runs, with its usage sidecar kept beside it | `run-review.sh:627` moves `.usage.json`; M2b | done |
| Contract: validity is decided by the latest `check_end` stamp alone | `run-review.sh:596` `… \| last \| .[$k]? // empty` | done |
| Contract: the tests are recorded by `self/gate.sh` | `self/gate.sh` records `brief-conformance.sh` and `security-audit.sh` | done |
| Contract: `LIFECYCLE.md`, `RUNNER.md` and the READMEs describe the new behaviour | `LIFECYCLE.md`, `RUNNER.md`, root `README.md`, `self/tests/README.md`, and now the feature README | done |

## Fixed in this pass

None.

## Escalated to the next round

None.

## Suggestions (not escalated)

Round 2's four suggestions still stand. Each one is either a test this pass doesn't write or a design change under an audit path:

- an M2c test for a byte-identical re-run report;
- a test that a later partial `check_end` stamp forces a re-queue;
- an exit-status check in M3;
- comparing the merge-base instead of the base tip in `finished_check_valid`.

## Deviations from the brief

[note] Item 6 names the conformance check only; the work applies the same resume and re-queue to the security audit, and N8 changes from "refused" to "the audit is queued beside the resumed review in inprogress/ and runs first".
[note] The next-round instructions the runner prints no longer tell the coordinator to run `manifest.py set-plans`; the pass adds the stem itself (item 2), and `feature-lifecycle.sh` V2f now asserts that.
[note] A re-queued audit deletes the feature's earlier `audit-report.md` before its re-run, as an earlier conformance report already was.
