## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | `conformance.py` `decisions()` / `compose_body()` (composes `## Needs your decision` from inputs, tags `audit finding` / `ruling` / `reviewer: decide`, `None` when empty, `mark_state` reads only that section); `self/tests/owner-decisions-section.sh` M1a–M1d (a `[note]`-only close is unmarked and sends exactly one merge request under `PR_AUTO_MERGE=1`), M2, M4, M5 (each kind alone marks and holds), U1, U9 | done |
| 2 | `run-review.sh` `report_sections_text` (each line opens `[decide]` or `[note]`, the meaning of `[decide]`, untagged reads as `[decide]`); `conformance.py` `reviewer_decisions()` / `ENTRY_TAG_RE`; `self/tests/owner-decisions-section.sh` U2a–U2h, U3a–U3b, U10, M2, M3, P1a, P1b, P1d | done |
| 3 | `run-review.sh` conformance prompt ("do not list" the BACKLOG file, via `backlog_path_from_top`); `conformance.py` `out_of_scope()` with `CONFORMANCE_BACKLOG_PATH`; review prompt lists what the section is not for; `self/tests/owner-decisions-section.sh` U8a–U8c, M1d, M1e, P1c, P1e | done |
| 4 | `LIFECYCLE.md` rule 4 and "6. Close"; `ORCHESTRATION.md` → Rules (owner's typed word, the section put verbatim, notes-only PRs merge under the standing rule with notes quoted in the record); `README.md`; `self/README.md`; `self/tests/README.md`; `templates/README.md`; `templates/plans/README.md`; `hooks/README.md`; `self/BACKLOG.md`; `self/tests/owner-decisions-section.sh` D1 | done |
| 5 | `conformance.py` `rendered()` (escapes `<`), `RULING_LINE` (the answers and provenance before the free-text cells), `COMMENT_OPEN_ESCAPED` in the acceptance table; `self/tests/owner-decisions-section.sh` U4d, U6a–U6d, M4e, M4f; BACKLOG entry removed (D1) | done |

## Out of scope

None
