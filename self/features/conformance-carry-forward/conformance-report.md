## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | `conformance.py` `carry_forward`, `carries_nothing`, `anchor_names`, `touched`; `feature-close.sh` builds `--tracked`/`--round`/`--carried-out` from `S: review round K` commits; `self/tests/brief-conformance.sh` V1a–V1p, V2a–V2f; `LIFECYCLE.md` rule 3 | done |
| 2 | `conformance.py` `round_budget`, `cmd_round_budget`; `plan-runner-roots.sh` `round_rework_uncovered`, `round_docs_path`, `round_commit`; `run-review.sh` `check_round_budget`; `self/tests/brief-conformance.sh` G1a–G1k; `self/tests/owner-brief-scope.sh` U3r–U3v; `LIFECYCLE.md` "The round budget" | done |
| 3 | `python3 -I -B` via `CONFORMANCE_PYTHON` in `run-review.sh` and `feature-close.sh` (V2b); `conformance.py` `scope_decoy_problems` with `owner-brief-scope.sh` U3 decoy cases; `feature-close.sh` trap lines using `${AUDIT_OPEN_FINDINGS_FILE:+"..."}` with `security-audit.sh` S2 spaced TMPDIR; `run-review.sh` `already_listed` with `security-audit.sh` R2 | done |
| 4 | `self/BACKLOG.md` new first entry on `conformance.py` code fences, with gap, fix and assertion, raised by owner-decisions-section round 2 | done |

## Out of scope

- templates/plans/ORCHESTRATOR_BRIEF.md — ties to item 2: documents the optional `Round budget` Scope bullet for the template that writes briefs.
- README.md — ties to items 1, 2 and 3: the index entries for `run-review.sh`, `feature-close.sh`, `conformance.py` and `plan-runner-roots.sh`.
- ORCHESTRATION.md — ties to items 1 and 2: coordinator guidance on the round budget and on carried flips.
- self/tests/shared-rules.sh — ties to item 2: registers the new `ROUND_DOCS_FILE_NAME` constant in the shared-rules pairs.
- self/tests/README.md — ties to items 1, 2 and 3: documents the tests added or extended.
