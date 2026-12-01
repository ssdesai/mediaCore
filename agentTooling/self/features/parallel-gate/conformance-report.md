## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | `self/gate.sh` `gate_drain` / `gate_run_check` / `gate_reap` / `gate_emit` (checks run `GATE_JOBS` at a time, default 4, output in label order); `self/tests/gate-parallel.sh` P1–P11 (P1: label order and identical bytes at 1 and 4); `self/tests/gate-resume.sh` and `self/tests/gate-readable-failures.sh` now also run at `GATE_JOBS=4` / `3`. The under-10-minutes timing appears only as a documented measurement (`LIFECYCLE.md:211`, "about 6 minutes"), not as a test. | done |

## Out of scope

None
