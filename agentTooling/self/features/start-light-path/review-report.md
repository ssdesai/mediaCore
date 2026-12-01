Verdict: clean

# Review round 3 — start-light-path

## What the batch was supposed to do

The owner's brief owns three items: (1) a cloud implementer on a detached HEAD must be claimed by a feature; (5) a light `--backlog` path for a BACKLOG-only change from a cloud session, plus a decision on the leftover `self/features/backlog-cost-capture-gaps/` folder; (7) find out whether the base gate's 28-minute "hang" during `feature-start.sh --self` was a real hang or a slow gate with no progress output. Round 2 judged all three done at the earlier head. This round judges what came after that: the `start-light-path: merge origin/main` sync of #193 (`review-runner-resume`) at 39232f3, and the BACKLOG/NOTES commit 0acae8f.

## Whether it does it

Yes.

- **The merge is clean.** `git show --remerge-diff 39232f3` is empty, so no hunk was resolved by hand. Both sides survive in all four shared files:
  - `self/gate.sh:845`: #193's `record "security audit self-test" bash self/tests/security-audit.sh` goes through `_record`, so it prints this feature's `  run   <label>` line and its `ok … (<N>s)` ending. The gate report shows it ran (`## security audit self-test`) and ends `all checks passed`.
  - `self/tests/README.md`: #193's `security-audit.sh` entry and this feature's `cloud-start.sh`/`session-start.sh` entries sit side by side.
  - `LIFECYCLE.md`: "A backlog-only change" (line 210) and #193's "A pass that died partway resumes by itself" (line 820) and its runner-adds-every-stem text (line 387) are both present and do not contradict each other.
  - Root `README.md`: the `feature-start.sh` and `feature-close.sh` rows describe `--backlog`. #193's runner text is untouched.
- **BACKLOG.** The diff against `origin/main` removes exactly four entries, all of them #190's:
  - "A cloud implementer's own session is claimed by no feature" (item 1, fixed here);
  - "An orchestrator's transcript split across project directories…" (fixed by #191, which is on `origin/main`);
  - "Review passes the runner launches are not added to the manifest's `plans`" (fixed by #193: `reconcile_review_plans` is in `origin/main:run-review.sh`);
  - "The conformance check reads a vendored subtree first…" (fixed by #193).

  No other entry was removed, and no #190 entry remains. `NOTES.md:96-101` says which entry went at which sync, and that matches the history.
- **Repository rules.**
  - This feature makes no change to `run-review.sh`, `analysis/orchestration_capture.py` or `.claude/` (`git diff origin/main...HEAD --stat` on those paths is empty).
  - No model identifier was added in 0acae8f.
  - The gate is green, with the README-index check (`self/tests/readme-index.sh`) included in it.
- The `feature-start.sh` and `--backlog` close contracts were judged in rounds 1 and 2. The sync touched neither file.

## Fixed in this pass

None.

## Escalated to the next round

None.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — A detached-HEAD cloud implementer is claimed by no feature | `session-start.sh` diff; `self/tests/cloud-start.sh`, `self/tests/session-start.sh` (gate green); judged in round 2, untouched by the sync | done |
| 5 — No lightweight path for a docs-only change from a cloud session | `feature-start.sh`/`feature-close.sh` `--backlog`; `LIFECYCLE.md:210` "A backlog-only change"; `self/features/backlog-cost-capture-gaps/` removed (`NOTES.md:85-94`); four #190 BACKLOG entries removed (`NOTES.md:96-101`) | done |
| 7 — The base gate hung during `feature-start.sh --self` | `self/gate.sh:410-441` (`run`/`ok (<N>s)` progress lines); `NOTES.md:103+` timings (39 min 53 s, slow and not hung) | done |
| Plan: the merge keeps #193's security-audit gate record, going through `_record` | `self/gate.sh:845`; gate-report `## security audit self-test`; empty remerge-diff | done |
| Plan: #193's and this feature's `self/tests/README.md` entries sit side by side | `self/tests/README.md:3291` (`security-audit.sh`) beside the cloud-start entries | done |
| Plan: the `LIFECYCLE.md` and root `README.md` passages describe both features | `LIFECYCLE.md:210`, `:387`, `:820`; `README.md:48`, `:52` | done |
| Plan: no #190 BACKLOG entry left whose fix is on main, and no other entry removed | `git diff origin/main...HEAD -- self/BACKLOG.md`: four headings removed, all #190's | done |
| Contract: `self/gate.sh` keeps its `run-batch.sh` contract; only stdout gains lines | `self/gate.sh` diff touches only echo lines and timing locals | done |
| Contract: no change of this feature's to `run-review.sh`, `analysis/orchestration_capture.py` or `.claude/` | empty `git diff origin/main...HEAD --stat` on those paths | done |
| Contract: READMEs current and the README-index check passes | gate-report `self/tests/readme-index.sh`, verdict `all checks passed` | done |

## Deviations from the brief

None
