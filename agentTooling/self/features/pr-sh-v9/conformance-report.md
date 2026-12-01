## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | `self/tests/pr-sh-v9.sh` I1a–I1c and V1b (both copies define `CONFORMANCE_PYTHON=(python3 -I -B)` and call the helper through it for `pr-body` and `deviations`, at templates/plans/pr.sh:268,270 and self/pr.sh:262,264), with control C1a | done |
| 2 | `self/tests/pr-sh-v9.sh` R1a–R1d and V1c (both copies push `"$PUSH_HEADS_PREFIX$current_branch:$PUSH_HEADS_PREFIX$current_branch"`, at templates/plans/pr.sh:225 and self/pr.sh:219), H1a–H1c for `harness_push` (harness/lib.sh:953), with control C1d | done |
| 3 | `self/tests/pr-sh-v9.sh` I2 and W1a–W1c (the mark line at templates/plans/pr.sh:272 and self/pr.sh:266, the `CONFORMANCE_SCRIPT` paragraph, and the composing-block comment all name `## Needs your decision`) | done |

## Out of scope

None
