# Checkpoint: conformance-carry-forward

status: committed
updated: 2026-11-23T17:33:01Z
gate: === gate: done — all checks passed === (the coordinator's run, on the commit before this one)

## Slices
- [x] file the FENCE_RE gap in `self/BACKLOG.md`
- [x] acceptance tests — `self/tests/brief-conformance.sh` (V1 carry unit, V2 carry through the close, G1 the budget through `run-review.sh`), `self/tests/owner-brief-scope.sh` (Scope decoys, U3r–v the round-budget parser), `self/tests/security-audit.sh` (TMPDIR with a space, audit stem once)
- [x] 1. `conformance.py`: carry-forward (`--tracked`/`--round`), ported from `orchestrator-move-length-cap` commit 2106a4b
- [x] 2. `feature-close.sh`: passes the rounds from git; `carried` items listed in the PR notes
- [x] 3. `conformance.py round-budget` + Scope `Round budget` bullet; `plan-runner-roots.sh` rework classifier; `run-review.sh` refuses an uncovered round past the cap
- [x] 4. fold-ins: `python3 -I` for `conformance.py` calls, Scope decoy labels refused, TMPDIR-with-space trap, audit stem once
- [x] docs: `LIFECYCLE.md`, `ORCHESTRATION.md`, `README.md`, `self/tests/README.md`, `self/BACKLOG.md`, the brief template
- [x] round 2 (audit 01): `carries_nothing` (a backslash, `&`, a format character), `anchor_names` (a tracked file named whole), `ROUND_BUDGET_MAX_CAP`; tests V1m, V1n and the cap case; F1, B14 and the Scope decoys filed
- [x] round 3 (audit 02): the carry rests on plain text only (`plain`, `carries_nothing` on the raw evidence), the anchor is delimited on both sides (`ANCHOR_BEFORE`, `ANCHOR_AFTER`); tests V1o, V1p

## Learned
- The earlier carry-forward build is on `origin/claude/orchestrator-move-length-cap`, commit
  2106a4b (diff against 4673a71); `conformance.py` has since gained its own `names_path`.
- `git reset --hard` in a fixture removes an emptied `review/incomplete/`; a pass with nothing
  queued still commits a round there (filed in the BACKLOG).
- `git ls-tree` takes no pathspec magic: use `--full-tree` and a plain path.
- The only cap the harness has is `AUDIT_ESCALATED_ROUND_CAP`; there is no review-round cap,
  so the budget's cap is declared by the brief itself.

## Resume
- `bash self/tests/brief-conformance.sh`, `bash self/tests/owner-brief-scope.sh`,
  `bash self/tests/security-audit.sh`; then `./self/gate.sh` (the coordinator's).
