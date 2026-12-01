## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | feature-close.sh:777-804 (`conformance.py hold` asked before pr.sh, held PR opened with `PR_AUTO_MERGE` unset), feature-close.sh:838-842 (two `skip` branches, none when held or undecided); conformance.py `cmd_hold`/`mark_state` (one decision shared with `deviations`); self/tests/held-pr-no-merge-request.sh U1–U2, M1 (unmarked sends one), M2 (reviewer deviations), M3 (ruling), M4 (audit cap), M5 (pr.sh that does not mark), M6 (fails closed) | done |
| 2 | LIFECYCLE.md:452-455 (audit cap), LIFECYCLE.md:601-606 (rule 6), LIFECYCLE.md:760-790 (step 6 item 4 with the residual), LIFECYCLE.md:844-846 (merge); ORCHESTRATION.md:319-320, 359-368 ("Rules"); README.md `feature-close.sh` and `conformance.py` rows and the pr.sh adoption paragraph at :411-413; self/README.md:15-21; templates/README.md:115-117; templates/plans/README.md:90-97; self/tests/README.md; test D1 in self/tests/held-pr-no-merge-request.sh | done |

## Out of scope

None
