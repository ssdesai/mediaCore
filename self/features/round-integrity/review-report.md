Verdict: clean

# Review — round-integrity

## What the batch was supposed to do

The owner asked for four round-integrity fixes:

1. Stop finding a round by a commit subject anyone can type.
2. Stop an empty review pass from committing a round.
3. Stop counting a deliverable in the feature folder as docs-only for the round budget.
4. Settle whether `run-review.sh` adds the audit stem to `plans[]` twice.

## Whether it does

Yes, on every item.

- **Item 1.** One shared reader in `plan-runner-roots.sh` now decides whether a round commit counts: `round_recorded_heads`, `round_head_recorded`, `round_commits`, `round_commits_recorded`, `round_commit` and `round_commit_problems`.
  - A `<slug>: review round N` commit counts only when a review plan's `plan_end` in the feature's `timing.jsonl` names it as `head` under `round` N. Audit and conformance stems are excluded.
  - All three readers go through it: `audit_escalated_rounds`, the carry-forward in `feature-close.sh`, and `check_round_budget` in `run-review.sh`.
  - The close refuses before the audit check and before any write or PR (`feature-close.sh:505-515`). It refuses an unrecorded round commit or a doubled round number on any parent, and names each short sha.
  - I checked that only `run-review.sh:1294` writes a `plan_end` with a `head`, and that `stamp_timing` always adds `round` from `TIMING_ROUND`. That is the same value the round commit's subject uses (`run-review.sh:1204`). So the binding is sound for every line the runner writes today.
  - The code stays bash 3.2-safe: no associative arrays, no `${v,,}`.
- **Item 2.** `ran_review` (`run-review.sh:1061-1072`) is taken from `PLAN_END_HELD_PLAN`. `run-review.sh:971` sets `PLAN_END_DEFERRED=1` unconditionally, so a pass that ran a review plan always holds its `plan_end`. An empty pass, or one that ran only an audit or conformance stem, skips the whole verdict block. It writes no brief, no archive, no round commit and no stamps commit.
- **Item 3.** `round_docs_path` now keeps a path in the feature folder docs-only only when it is `CONFORMANCE_BOOKKEEPING`, or a `.md`/`.txt` file left regular and non-executable. `prototype/x.py` is refused (G1l), while `NOTES.md` and `review-report.md` still pass (G1c).
- **Item 4.** NOTES.md finds the double-add already gone on `main` and names the `reconcile_review_plans` line that prevents it. S6 now asserts that every stem in `plans[]` appears once after two audited rounds.
- **Docs.** `LIFECYCLE.md`, `RUNNER.md`, `self/tests/README.md` and NOTES.md describe the binding as the code implements it. The four closed BACKLOG entries are removed. The gate report shows no failures and no skipped checks.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — A round is found by a commit subject anyone can type | `plan-runner-roots.sh` `round_commits_recorded`/`round_commit_problems`; `feature-close.sh:505`; `run-review.sh` `check_round_budget`; tests S5, S9 (`security-audit.sh`), F1, G1m (`brief-conformance.sh`) | done |
| 2 — A review pass with nothing queued still commits a round | `run-review.sh:1061-1072`; tests E1, E1b (`brief-conformance.sh`) | done |
| 3 — The round budget counts a deliverable in the feature folder as docs-only | `plan-runner-roots.sh` `round_docs_path`, `round_feature_bookkeeping`, `ROUND_DOCS_FEATURE_EXTENSIONS`; tests G1l, G1c | done |
| 4 — `run-review.sh` adds the audit stem twice | NOTES.md → "Item 4" (quotes the `reconcile_review_plans` line); test S6 "every stem in plans[] is listed once" | done |
| Contract: one shared reader in `plan-runner-roots.sh`, bash 3.2-safe | `round_commit_problems`/`round_commits_recorded`, called by all three readers | done |
| Contract: the close refuses unrecorded or duplicate round commits before any write or PR, naming the short sha | `feature-close.sh:505-515`; S9, F1 | done |
| Contract: `audit_escalated_rounds` counts only recorded round commits, with distinct N | `plan-runner-roots.sh` `audit_escalated_rounds`; S5 (forged round 0, reused number, side branch) | done |
| Contract: the carry-forward reads only recorded round commits (F1) | `feature-close.sh:754`; F1 | done |
| Contract: `check_round_budget` takes the previous round from a recorded commit only (B14/G1m) | `run-review.sh:932-940`; G1m | done |
| Contract: G1, `prototype/x.py` refused, `NOTES.md`/`review-report.md` run | G1l, G1c | done |
| Contract: an empty pass writes no round commit, no verdict and no `plan_end` verdict, asserted | E1, E1b | done |
| Contract: every stem in `plans[]` appears once (test) | S6 | done |
| Contract: docs, BACKLOG and NOTES updated | `LIFECYCLE.md`, `RUNNER.md`, `self/tests/README.md`, `self/BACKLOG.md`, NOTES.md | done |
| Contract: named constants, tests beside their related tests, gate passes | `ROUND_UNSTAMPED`, `ROUND_DOCS_FEATURE_EXTENSIONS`, `ROUND_DOCS_WHAT`; `self/gate-report.txt` | done |

## Deviations from the brief

- [note] A `plan_end` with no `round` field binds its `head` to whatever round the commit subject gives (`ROUND_UNSTAMPED`). This keeps records written before lines carried a round readable. The runner stamps `round` on every line today, so it does not reopen item 1 (NOTES.md → Item 1).
- [note] The close now refuses a branch whose earlier round commits were rewritten (rebased or amended), because their new shas match no `plan_end`. It fails closed, and the judged round already refused a rewritten head before this change.

## Fixed in this pass

- `self/tests/brief-conformance.sh`: added **E1b**. The contract asks that an empty pass stamp no `plan_end` with a verdict, and E1 did not assert that. E1b asserts that the pass adds no line carrying `"verdict"` to `timing.jsonl`. The test's header comment and the E1 entry in `self/tests/README.md` now name it. Only syntax-checked (`bash -n`): I did not run the suite in this pass, so the next gate run is the first to execute E1b.

## Escalated to the next round

None.

## Suggestions (not changes: these lines are in audit paths)

- `plan-runner-roots.sh` `round_commits`: `git log <tip>` walks the whole reachable history, the base included, and matches each subject with a bash regex. That could be slow on a consuming repo with a long history. Adding `--grep` with `-F`, or limiting the walk to `<base>..<tip>` for the branch's own rounds, would cut it down. This is about speed, not correctness.
- `round_recorded_heads` picks a review plan by excluding audit and conformance stems. It does not check `.queue == "review"`. That is safe today only because nothing else stamps a `plan_end` with a `head`. Requiring the queue would keep it safe if another runner ever starts stamping heads.
