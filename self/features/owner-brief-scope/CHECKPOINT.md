# Checkpoint: owner-brief-scope

status: committed
updated: 2026-11-21T15:12:48Z
gate: not run — the whole gate is the coordinator's. Round 2, run green one by one on the committed tree: owner-brief-scope, hook-wiring, brief-conformance, self-settings, shared-rules, orchestrator-brief, sync-check, security-audit, propagation-pull, feature-sync, orchestration-records-in-repo, readme-index, template-versions, template-version-bump, close-backlog, feature-lifecycle, recover-at-close, report-rounds, review-base, review-report-untrack, routing-record, audit-fixes, feature-readme-check, cloud-checkpoint-push, pr-body-refresh, policy-table, verdict-readers, generated-hand-edit; `check-readme-index.py --ignore self/readme-index-ignore`; `wire-settings.py --self --check`; `bash -n` and `py_compile` on every changed script (no shellcheck installed)

Round 2: the rework of security audit 01's two blocking findings under the owner's ruling
"Visible + ask rule" (`review/incomplete/02-review-opus.md`). Round 1's slices are all landed
(`9479ed9`); rulings R20–R27 in `NOTES.md`.

## Slices
- [x] acceptance tests — `self/tests/owner-brief-scope.sh` (A1, U4n–s, U5i–k, W1, U3, R2c–g,
      K2g–h; 33 red at `owner-brief-scope: round 2 acceptance tests`), `hook-wiring.sh`
- [x] 1. `conformance.py`: a ruling takes no item out of `items`; `check-close` passes over a
      review row only as the owner item's own row; the `ruled` result and class are gone;
      `pr-body` lists each ruled item with conformance's result and the provenance
      (`OWNER_RULINGS_PROVENANCE`); Scope bullets indented up to 3 spaces (X1)
- [x] 2. `run-review.sh`: every owned item put to both prompts, the rulings handed as a
      record read from git at HEAD (B1), no "do not judge" text, no last-writer refusal
- [x] 3. `feature-close.sh`: the last-writer refusal replaced by provenance exported to the PR
- [x] 4. `hooks/wire-settings.py`: the `rulings.md` Edit ask rule in both layouts;
      `.claude/settings.json` regenerated; `--check` green
- [x] 5. docs: `hooks/README.md`, `LIFECYCLE.md`, `RUNNER.md`, `README.md`, `ORCHESTRATION.md`,
      `AGENT_PLANS.md`, the template and `templates/README.md`, tests-README rows, BACKLOG
      (three entries closed, the shell-write residual and D2 filed), NOTES (R20–R27)

## Learned
- `hooks/` is an Edit **ask** path under `--self` and an audit path: this round's edit to
  `wire-settings.py` and `hooks/README.md` is judged by the security audit beside review 02.
- `.claude/settings.json` is written only by `python3 -B hooks/wire-settings.py --self --repo
  /home/user/agentTooling --write` (the Edit tool is denied there); `self-settings.sh` D2
  compares the generator with what git holds, so it is red until that file is committed.
- `shared-rules.sh` S2 holds `POLICY_ASK_RULES` to its exact tuple: a new ask rule is a new
  constant, not a third element.
- `check-readme-index.py` with no `--ignore` lists every record directory: run it as the gate
  does.

## Resume
- Nothing to resume. Next is the coordinator's: the gate (`./self/gate.sh`), then
  `./run-review.sh --self owner-brief-scope` (review 02, with the audit and the conformance
  check beside it).
