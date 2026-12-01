## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | `self/tests/capture-guard.sh` 19s, 19t, 19w, 19x, 19y, 19z; `analysis/capture_planning.py:2630-2644` (`split_unreadable` / `refuse_unreadable` in `claim_check`, exit `CLAIM_CHECK_UNREADABLE_EXIT` = 8) | done |
| 2 | `self/tests/capture-guard.sh` 19u, 19v; `analysis/capture_planning.py:2039` (`session_rows` reads through `read_transcript_copy`), `analysis/capture_planning.py:2153` (`subagent_rows` likewise) | done |
| 3 | `self/tests/feature-lifecycle.sh` UUa, UUb, UUc, UUd, UUe, UUf; `feature-close.sh:929-932` (refuses on `CLAIM_CHECK_UNREADABLE_RC` in either profile, `--allow-unclaimed` or not) | done |

## Out of scope

None
