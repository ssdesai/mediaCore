# Checkpoint: audit-bar

status: committed
updated: 2026-11-23T23:15:27Z
gate: === gate: done — all checks passed === (the coordinator's run, on round 2's rework)

## Slices
- [x] acceptance tests — `self/tests/audit-bar.sh` (red, expected), wired into `self/gate.sh`
- [x] 1. `templates/SECURITY_AUDIT.md`: writer rule, superset rule, later-round rule
- [x] 2. `LIFECYCLE.md` → "The security audit": the same bar; `ORCHESTRATION.md`,
      `templates/README.md`, `hooks/README.md` name the flags
- [x] 3. `self/BACKLOG.md`: remove the closed entry, file the periodic full-surface audit
- [x] READMEs: `self/tests/README.md` row, `self/features/audit-bar/README.md`, `NOTES.md`

- [x] round 2: a later round is any round after a finished audit (template, LIFECYCLE, D2)
- [x] round 2: `audit_superset.py` applies the superset rule; stub-`roots.py` family S1-S4

## Learned
- No script changes: `audit_report_unclassed` reads only the first cell of a findings row,
  so the three rules are flags on `non-blocking` rows and the close needs nothing new.
- `self/gate.sh` takes about 34 minutes in a cloud container.

## Resume
- `bash self/tests/audit-bar.sh`, `bash self/tests/security-audit.sh`,
  `bash self/tests/close-backlog.sh`, then `./self/gate.sh` (coordinator, background).
