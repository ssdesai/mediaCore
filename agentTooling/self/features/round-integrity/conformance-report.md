## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | plan-runner-roots.sh:511 (`round_commits_recorded`, `round_commit`, `round_commit_problems`), feature-close.sh:505 and feature-close.sh:754, run-review.sh:932; tests S5, S9 (self/tests/security-audit.sh), F1 and G1m (self/tests/brief-conformance.sh) | done |
| 2 | run-review.sh:1061 (`ran_review` gate: no verdict, no round commit); test E1 (self/tests/brief-conformance.sh) | done |
| 3 | plan-runner-roots.sh:619 (`ROUND_DOCS_FEATURE_EXTENSIONS`, `round_feature_bookkeeping`, `round_docs_path`); tests G1l and G1c (self/tests/brief-conformance.sh) | done |
| 4 | test "S6 after two audited rounds every stem in plans[] is listed once (round-integrity, item 4)" (self/tests/security-audit.sh:613); no code change needed, since the brief notes #193's `reconcile_review_plans` may already have removed the bug, and this regression test confirms it | done |

## Out of scope

None
