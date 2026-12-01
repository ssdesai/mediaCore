Verdict: clean

# Review round 3: orchestration-classifier-gaps (the merge of main)

## What this round had to check

Round 2 judged the feature `clean`. After that, `./feature-sync.sh` merged origin/main
(`bafaa70`, PR #198 `round-integrity`) into the branch as `910e323`. Git merged it with no
conflicts and nothing was resolved by hand. This round checks that the feature's changes and
#198's changes live side by side, with nothing lost and nothing contradicting.

## Does it do it

Yes.

- **The merge resolved nothing.** `git show --cc 910e323` shows no hunks for `LIFECYCLE.md`,
  `self/BACKLOG.md` or `self/tests/brief-conformance.sh`. Git took each side's hunks as they were.
- **Both sides are present.** `git diff origin/main HEAD` on the files both sides touched
  (`LIFECYCLE.md`, `self/BACKLOG.md`, `self/tests/brief-conformance.sh`, `self/tests/README.md`)
  shows only this feature's own edits on top of main:
  - `LIFECYCLE.md`: the step-2 rule that `--orchestration` requires `--owner-brief` (around
    line 89), the yardstick wording (around line 590), the replaced backlog sentence (around
    line 857) and the legacy-record paragraph on the union of fences and normalized names
    (around line 1426). #198's round-integrity text is unchanged from main.
  - `self/BACKLOG.md`: the five entries this feature fixed are removed and the new G9 entry is
    added. Every entry #198 removed is still removed, and none came back.
  - `self/tests/brief-conformance.sh`: this feature added two S1f checks (lines 325 and 327).
    #198's E1, E1b, F1, G1l and G1m checks are present (lines 536–1057). Several checks share
    one id here (S1f, and on main V1j, V1k and V1p), which is the file's existing convention.
    No id collides between this feature and #198.
- **Files this feature must not edit.** `plan-runner-roots.sh`, `run-review.sh` and
  `feature-close.sh` are absent from `git diff origin/main HEAD --stat`, so they match main.
- **No hidden interaction.** None of #198's changes (`a1e3331..910e323`) touch `roots.py`,
  `legacy_record_claim`, `shared_rules`, `--owner-brief` or orchestration records. The merge
  changed no file under `analysis/` or `hooks/`.
- **Earlier contracts still hold.**
  - `roots.legacy_record_claim` (`analysis/roots.py:287`) is still the only classifier, and
    `is_stranded_record` (`analysis/roots.py:330`) calls it.
  - `CLASSIFIER_AGREES` is still asserted in `self/tests/hook-editable-inputs.sh`.
  - `hooks/shared_rules.py` imports only `re` and `sys`.
- **The gate is green.** `self/gate-report.txt` (2026-11-30T16:23:59Z, level final) shows
  every check exiting 0 and none skipped.

## Fixed in this pass

None.

## Escalated to the next round

None.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — Parallel features that edit the same files | `ORCHESTRATION.md` and `AGENT_PLANS.md` diffs vs origin/main; the merge left both untouched | done |
| 2 — The owner brief is optional | `self/tests/brief-conformance.sh:325`, `:327` (S1f); `feature-start.sh` diff; `LIFECYCLE.md` around line 89 | done |
| 3 — The record classifier's repo names | `analysis/roots.py` `legacy_record_claim` (line 287); `self/tests/orchestration-records-in-repo.sh` | done |
| 4 — The record classifier's fences | `analysis/roots.py:287–334`; `self/tests/hook-editable-inputs.sh` (`CLASSIFIER_AGREES`) | done |
| Contract: files both sides touched hold both sides | `git show --cc 910e323` (no combined hunks); `git diff origin/main HEAD -- LIFECYCLE.md self/BACKLOG.md self/tests/brief-conformance.sh` | done |
| Contract: no BACKLOG entry resurrected | `git diff origin/main HEAD -- self/BACKLOG.md` (only this feature's five removals and the G9 addition) | done |
| Contract: no duplicated test id across the two sides | the duplicate ids in `brief-conformance.sh` (S1f; V1j, V1k and V1p also on main) are each within one side | done |
| Contract: `plan-runner-roots.sh`, `run-review.sh`, `feature-close.sh` unchanged from main | `git diff origin/main HEAD --stat` does not list them | done |
| Contract: one classifier, hook agrees with `roots.py`, `shared_rules.py` stdlib only | `analysis/roots.py:287`, `:330`; `self/tests/hook-editable-inputs.sh`; `hooks/shared_rules.py:30–31` | done |

## Deviations from the brief

None
