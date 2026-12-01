# Checkpoint: audit-stopping-rule

status: committed
updated: 2026-11-21T04:20:00Z
gate: not run (the gate is the coordinator's); individual test files run, see Resume

## Slices
- [x] acceptance tests — self/tests/security-audit.sh (S1-S8), self/tests/brief-conformance.sh (P1) (red, expected)
- [x] 1. plan-runner-roots.sh: AUDIT_ESCALATED_ROUND_CAP, audit_escalated_rounds, audit_findings_section
- [x] 2. conformance.py: AUDIT_OPEN_FINDINGS in pr-body (compose_body)
- [x] 3. feature-close.sh: the open-findings exit
- [x] 4. run-review.sh: the last lines with the count, the review prompt's audit-paths paragraph
- [x] 5. templates/SECURITY_AUDIT.md: pre-existing capability class, re-run earlier findings first
- [x] 6. documents: LIFECYCLE.md, ORCHESTRATION.md, hooks/README.md, README.md rows, templates/README.md, self/BACKLOG.md
- [x] 7. NOTES.md, self/tests/README.md rows
- [x] every test file below green; committed

## Learned
- feature-close.sh's trap strings expand at exit; the open-findings temp file rides `AUDIT_OPEN_FINDINGS_FILE` in both
- self/pr.sh is template-version 8 and already calls conformance.py pr-body and deviations
- security-audit.sh fixtures had no self/pr.sh or conformance.py; the new block adds them by `open_fixture`
- feature dirs are exempt from the README index (NOTES.md, CHECKPOINT.md are not named)

## Resume
- bash self/tests/security-audit.sh ; bash self/tests/brief-conformance.sh (green)
- bash self/tests/readme-index.sh ; verdict-readers.sh ; template-versions.sh (green)
- bash self/tests/close-backlog.sh (green)
