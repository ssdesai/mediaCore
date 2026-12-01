## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | ORCHESTRATION.md:346 ("Before running features side by side, compare the files each brief names"), AGENT_PLANS.md:23 ("Splitting a feature"), templates/plans/ORCHESTRATOR_SESSION_BRIEF.md:46 | done |
| 2 | feature-start.sh:401 (refuses `--orchestration` without `--owner-brief` before anything is written); test S1f in self/tests/brief-conformance.sh | done |
| 3 | hooks/shared_rules.py:105 `record_repo_key` (last segment, `.git` dropped, whitespace stripped, casefold), analysis/roots.py:321; tests R15 (r15-space, r15-dotgit, r15-url, r15-mixed-dotgit/space/url) in self/tests/orchestration-records-in-repo.sh and CLASSIFIER_AGREES in self/tests/hook-editable-inputs.sh | done |
| 4 | hooks/orchestrator_role.py:181 `record_repo_keys` (union over every fence, None when any fence is unreadable), analysis/roots.py:214 `UNCLASSIFIABLE_RECORD_REFUSAL` and :349; tests R15 (r15-first-tooling, r15-first-consumer, r15-last-unparseable, r15-earlier-unparseable, r15-features-dict, r15-repo-number, r15-repo-missing, r15-no-fence) | done |

## Out of scope

None
