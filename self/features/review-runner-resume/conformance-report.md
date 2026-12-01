## Conformance

| Item | Evidence | Result |
|---|---|---|
| 2 | `reconcile_review_plans`, called at run-review.sh:970 before the pass and again before the round commit; tests M1d (`self/tests/security-audit.sh`, after a coordinator's `set-plans` drops the audit stem), Y1d and Y2b (`self/tests/brief-conformance.sh`) | done |
| 4 | `conformance_diff` at run-review.sh:189, used by `build_conformance_prompt`; tests Z2a–Z2d (`self/tests/brief-conformance.sh`, including a pull feature that keeps path order) | done |
| 6 | `finished_check_valid` and `requeue_finished_check` in run-review.sh, the resume branches in `queue_security_audit` and `queue_conformance_check`, and the `check_end` stamp in `on_plan_finished`; tests Y1a–Y1e and Y2a–Y2b (`self/tests/brief-conformance.sh`), M1a–M1e, M2a–M2b, M3 and N8a–N8b (`self/tests/security-audit.sh`) | done |

## Out of scope

None
