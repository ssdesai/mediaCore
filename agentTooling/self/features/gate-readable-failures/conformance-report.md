## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | `_failure_lines` / `_section` in templates/plans/gate.sh and self/gate.sh; FAILURE_MARKERS / FAILURE_LINES_MAX constants; self/tests/gate-readable-failures.sh F1a–F9 (F1a: FAIL + 60 ok + exit 1 keeps the FAIL line; F2a/F2b: exit 0 is today's tail; F5: cap and "left out" count; F8: marker constant; F9: GATE_RESUME reuse byte-identical), both gates | done |
| 2 | `gate_interrupted` / `gate_stop_group` / `gate_run_check` / `gate_orphan_guard` and the trap loop in both gates; `.tmp` sweep in `gate_state_init`; REPO-SPECIFIC reset block in templates/plans/gate.sh; self/tests/gate-readable-failures.sh I1–I13 (I2: check and child dead; I3: only verdict INTERRUPTED, readers not green; I4: TMPDIR empty; I6: re-run matches fresh run; I9/I13: SIGKILL cleaned; I12: reset block runs first) | done |
| 3 | templates/plans/gate.sh:3 template-version 4; templates/plans/TEMPLATE_VERSIONS gate.sh 4 line with hand-merge comment; README.md "Adopting gate.sh version 4"; templates/README.md and self/README.md `gate.sh` entries describe failing and interrupted sections; self/BACKLOG.md FAIL-lines entry removed, interrupt entry narrowed; self/tests/sync-check.sh 1c/1f | done |

## Out of scope

None
