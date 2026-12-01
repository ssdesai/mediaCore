# Checkpoint: held-pr-no-merge-request

status: committed
updated: 2026-11-21T17:41:30Z
gate: not run by the implementer — the whole gate is the coordinator's. Run green one by one: self/tests/held-pr-no-merge-request.sh, feature-lifecycle.sh, brief-conformance.sh, owner-brief-scope.sh, security-audit.sh, audit-fixes.sh, pr-body-refresh.sh, close-backlog.sh, template-versions.sh, template-version-bump.sh, sync-check.sh, generated-hand-edit.sh, readme-index.sh, orchestrator-brief.sh, env-profile.sh, self/profile-confinement.sh, check-readme-index.py; bash -n feature-close.sh self/gate.sh and both edited tests; py_compile conformance.py

## Slices
- [x] acceptance tests — `self/tests/held-pr-no-merge-request.sh` (33 red, expected), committed alone (ae606a9)
- [x] 1. `conformance.py hold`: the mark decision (`mark_state`) and the hold as one function
- [x] 2. `feature-close.sh`: asks `hold` before `pr.sh`; step 4 sends no `--merge-request` for a held PR, one `skip` line; fails closed; a held PR is opened without `PR_AUTO_MERGE`
- [x] 3. `feature-lifecycle.sh`'s fixture copies `conformance.py` (else the close fails closed)
- [x] 4. docs: `LIFECYCLE.md`, `ORCHESTRATION.md`, `README.md`, `templates/README.md`, `templates/plans/README.md`, `self/PROJECT_FACTS.md`
- [x] READMEs and tests-README rows (`self/tests/README.md`), the `self/gate.sh` line

## Learned
- `self/pr.sh` never requests a merge (`AUTO_MERGE=0`); a test that wants a merge call installs
  `templates/plans/pr.sh` as the fixture's `self/pr.sh`.
- `feature-close.sh` UNSETS `CONFORMANCE_SCRIPT` when the helper is absent; under `set -u`
  read the path as `$SCRIPT_DIR/$CONFORMANCE_SCRIPT_NAME` after that point.
- `run-review.sh` reads an audit report its pass left byte-identical as `unreadable`: a
  fixture's second audit round must write different text.
- `pr-body` writes a missing deviations section in beside an acceptance table, so such a
  PR is marked with or without an owner brief.
- `feature-close.sh`, `conformance.py` and `self/gate.sh` are audit paths: the review round
  queues a security audit.

## Resume
- Nothing to resume: committed. Next is the coordinator's `./self/gate.sh`, then
  `./run-review.sh --self held-pr-no-merge-request`.
