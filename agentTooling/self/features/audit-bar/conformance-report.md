## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | templates/SECURITY_AUDIT.md step 4 (WRITER naming) and the "non-blocking, flagged `pre-existing capability`, by the writer rule" bullet, with its fail-closed clause and the carve-out for commands the policed session writes; LIFECYCLE.md "The bar a finding has to clear"; self/tests/audit-bar.sh W1–W2, F1 | done |
| 2 | templates/SECURITY_AUDIT.md "flagged `stricter overall`" bullet; audit_superset.py (`classify`, lines ~95–110); self/tests/audit-bar.sh P1, S1–S4 (S1 reports the stub-`roots.py` row `non-blocking`), F1 | done |
| 3 | templates/SECURITY_AUDIT.md "Which round this is decides how far you hunt" and the `late discovery` bullet (later round re-runs earlier blocking findings, attacks the fix's own diff, files a new class as non-blocking in the BACKLOG); LIFECYCLE.md; self/tests/audit-bar.sh D1, D2, F1 | done |
| 4 | self/BACKLOG.md entry "There is no periodic full-surface audit" (filed, not built); self/tests/audit-bar.sh B1 | done |

## Out of scope

- None
