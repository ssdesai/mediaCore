## Conformance

| Item | Evidence | Result |
|---|---|---|
| 3 | analysis/capture_planning.py `price_session_in_window` now calls `load_session` → `merge_session_copies` (replacing the latest-file `max(loaded, …)` pick), with subagents gathered beside every copy; tested by `self/tests/orchestration-records.sh` "S5 a split session is priced as the sum of its two files, the subagent beside the old one included" and "S5 ... with a warning naming both files and no line counted twice" | done |

## Out of scope

None
