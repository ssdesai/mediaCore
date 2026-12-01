Verdict: escalated

# Review 01 — review-runner-resume

## What the batch was supposed to do

Fix three gaps the owner found in `run-review.sh` while orchestrating humanNetworkMap features:

- **Item 2.** Every review-queue stem (`NN-audit-opus`, `NN-conformance-<model>`, the review) must end up in the manifest's `plans[]` so `report.py` prices it.
- **Item 4.** In a consuming repo, the conformance diff must put the vendored `agentTooling/` tree after the feature's own files, so a large subtree pull cannot push them out of the cut.
- **Item 6.** A plain re-run must finish a round whose runner died after the audit or conformance check and before the review, with no hand move.

## Does it?

Yes, in the code. All three items are implemented the way the brief asks, and the docs follow them:

- **Item 2.** `reconcile_review_plans` (`run-review.sh`) runs before the pass and again before the round commit. It adds every stem the queue holds, in any state, that `plans[]` lacks, and never adds one twice. The two copies of the `set-plans` code in the queue functions are gone.
- **Item 4.** `conformance_diff` splits the diff with an `:(exclude)agentTooling/` pathspec. This applies only outside `--self` and outside `pull-agenttooling-pr<N>`. The `--stat`, the cap and the truncation line stay as they were.
- **Item 6.** Each check that finishes cleanly writes a `check_end` stamp with its head, base, and (for the audit) tree and report fingerprints. `finished_check_valid` reuses a finished check only while all of these still match. Otherwise `requeue_finished_check` moves it back to `inprogress/` with its sidecars, where it sorts before the review and runs again.
  - Re-queuing does not double-count cost: `harvest_orphan_attempt` skips a stream whose session `attempts[]` already records.
  - A check that never ran is now queued beside a resumed review instead of refused.

The gate is green, and the conformance-side tests (Y1a–e, Y2a–b, Z2a–d) appear passing in `self/gate-report.txt`.

One contract is only partly met, and that is the reason for the escalation. The plan says "Tests in the gate: … the same for the audit". The audit-side tests (M1a–e, M2a–b, M3, and the rewritten N8a/N8b) live in `self/tests/security-audit.sh`. The gate only runs `bash -n` on that script (`self/gate.sh:528`) and has no `record` line for it. So the gate has never run those tests and will not catch a regression in the audit's resume path. This gap existed before this batch (noted in `self/features/close-after-filing/NOTES.md`, filed on #153). But this feature's acceptance depends on it, and the audit-only logic is covered by no gated test:

- reusing the audit's report (`AUDIT_BEFORE=reused`);
- the reused tree as the stale baseline (`REUSED_AUDIT_TREE`);
- the template-equality check before reuse;
- the N8 behaviour change.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 2 — Review passes not in the manifest's `plans` | `run-review.sh` `reconcile_review_plans`, called before the pass and before `commit_pass_output`; `self/tests/brief-conformance.sh` Y1d, Y2b (gated); `security-audit.sh` M1d (coordinator `set-plans` that dropped the audit's stem is repaired; not gated) | done |
| 4 — Conformance reads the vendored tree first | `run-review.sh` `conformance_diff` / `conformance_vendored_last`; `brief-conformance.sh` Z2a–Z2c (own file first, inside the cut, cap and `--stat` intact), Z2d (pull feature byte-identical) | done |
| 6 — `run-review.sh` can't resume cleanly after its runner dies partway | `run-review.sh` `finished_check_valid`, `requeue_finished_check`, `stamp_check_end` in `on_plan_finished`; the two inprogress/ refusals replaced by queuing in `CHECK_REQUEUE_STATE`; `brief-conformance.sh` Y1a–Y1e, Y2a (gated); `security-audit.sh` M1–M3, N8 (not gated) | done |
| Plan: every review-queue stem ends the round in `plans[]`, whatever dropped it, never twice | `reconcile_review_plans` (dedupes against `plans` + `missing`); Y1d, M1d | done |
| Contract: existing guarantees (audit before a hook change's review, conformance before an owner-brief review, review stays the last plan, hand-written/other-model audit refused) | audit queued/re-queued in `inprogress/` (sorts `NN-audit` < `NN-conformance` < `NN-review`); reuse requires the complete copy to equal the rendered template; N9 unchanged; N8a | done |
| Contract: a reused check yields what a fresh one does | conformance report written from the reused stream (Y1c); `audit_end` from the reused report and `REUSED_AUDIT_TREE`, stale on a later edit (M1c; audit input 22) | done |
| Contract: a stale finished check re-runs with its usage sidecar kept | `requeue_finished_check` moves `.usage.json`; `write_usage_sidecar` accumulates `attempts[]`; M2b | done |
| Contract: validity decided by the `check_end` record; no record → stale, re-run | `finished_check_valid` requires non-empty head/base (and report) from `check_end_field`; security audit input 11 | done |
| Contract: tests in the gate (conformance death, audit death, moved HEAD, stems priced, vendored cut, pull diff unchanged) | conformance half gated (Y1, Y2, Z2); audit half (M1–M3, N8a/b) in `self/tests/security-audit.sh`, which `self/gate.sh` only syntax-checks (line 528, no `record` line) | partial |
| Contract: LIFECYCLE.md, RUNNER.md, READMEs describe the new behaviour and no longer tell a coordinator to move a review back by hand | `LIFECYCLE.md` "A pass that died partway resumes by itself", step 5 text; `RUNNER.md` two new bullets; root `README.md` `run-review.sh` row; `self/tests/README.md` Z2/Y1/Y2/M1–M3/N8; no remaining "move it back" advice for the review queue | done |

## Fixed in this pass

None.

## Escalated to the next round

1. **The gate does not run the audit-side resume tests.** `self/gate.sh:528` lists `self/tests/security-audit.sh` for `bash -n` only. There is no `record "security audit self-test" bash self/tests/security-audit.sh` line beside the others (around `self/gate.sh:616–827`).
   - **Why it matters:** M1a–M1e, M2a–M2b, M3 and N8a–N8b are this feature's only tests of the audit half of item 6, and the plan requires them in the gate. Today a change that breaks audit reuse, the `AUDIT_BEFORE=reused` read, or the reused-tree stale baseline leaves the gate green.
   - **Fix:** add the `record` line. First run the whole script once and confirm every check passes, because it has never been gated and older checks may have drifted.
   - **Not fixed here because:** `self/gate.sh` is an audit path (an edit stamps the audit stale), and whether the script passes whole can only be settled by running it, which is the verify pass's job.

## Suggestions (not escalated)

- **Byte-identical re-run reports.** A re-queued audit whose re-run writes a report byte-identical to the earlier attempt's fails closed as `unreadable` (`run-review.sh:1218`): `AUDIT_BEFORE` is the old report's fingerprint. `stamp_check_end` then records `report=unwritten` for the same reason. This existed before for the "review moved back to `incomplete/`" path, and M2/M3 avoid it by giving the re-run different findings. Removing the stale `audit-report.md` in the re-queue branch of `queue_security_audit`, as the conformance report is removed, would close it. It is unlikely with a real model and fails safe, so it is not blocking.
- **Mixed stamps in `check_end_field`.** It reads each key from the latest `check_end` stamp that *has* that key (`.[$k] // empty | tail -n 1`), not from the single latest stamp. A later partial stamp therefore mixes with an earlier full one (security audit input 15). Every stamp the runner writes has all keys, so this only matters for hand-written lines. Selecting the last matching object first and then reading its keys would be stricter.

## Deviations from the brief

[note] Item 6 names the conformance check only; the work applies the same resume and re-queue to the security audit, as the review plan asks, and N8 changes from "refused" to "the audit is queued beside the resumed review in inprogress/ and runs first".
[note] The next-round instructions the runner prints no longer tell the coordinator to run `manifest.py set-plans`; the pass adds the stem itself (item 2), and `feature-lifecycle.sh` V2f was changed to assert that.
[note] The audit-side tests for items 6 and 2 (`self/tests/security-audit.sh` M1–M3, N8) are not run by the gate, which only syntax-checks that script — a pre-existing gap, escalated above.
