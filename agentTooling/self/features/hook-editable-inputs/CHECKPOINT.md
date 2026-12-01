# Checkpoint: hook-editable-inputs

status: committed
updated: 2026-11-25T17:44:27Z
gate: not run (the coordinator's). Run one by one, green: see Resume

## Slices
- [x] acceptance tests — self/tests/hook-editable-inputs.sh (517 red of 777 on the base hook) + hook-cloud-profile.sh Q11 (12 red), committed alone as 2efd62a; gate + tests README wired there
- [x] 1. protected paths (G8): names_protected_path, called in main() once the approval has declined; ask, deny when headless
- [x] 2. record move decided in-process (G9): orchestrator_record_is_stranded; no roots.py subprocess
- [x] 3. config allowlist (G10): config_allows for every git read, the own-branch push and the orchestrator's record move; --show-signature / %G narrowed
- [x] existing hook tests green again; X1/X1b/X2 reworded for the config probe; git-config isolation added to the hook tests
- [x] READMEs (hooks contract G8-G10, best-effort, "Editable inputs"; LIFECYCLE rule 6; CONVENTIONS; analysis; tests; PROJECT_FACTS), BACKLOG, NOTES, feature README

## Round 2 slices (escalations/01-review-opus.md items 1 and 2, 01-audit-opus.md B1)
- [x] acceptance tests — LOCATED_WRITES, REWRITE_SHAPES and the `signature` atom rows in self/tests/hook-editable-inputs.sh, 122 red of 1048 on the round-1 hook, committed alone as 3548bca
- [x] review item 1: `verifies_a_signature` refuses the `signature` atom in a `--format=`/`--sort=` value (GIT_SIGNATURE_ATOM, GIT_REF_FILTER_OPTIONS)
- [x] review item 2: a git command's words are read from where its `-C` options leave it (`protected_git_location`); the real fix, not the best-effort line
- [x] audit B1: the protected answer only tightens; the rewrite deny and its count stand, the rule answers where the hook was silent or had escalated
- [x] docs: hooks/README.md (G8 row, best-effort bullet, "Editable inputs" G8 and G10), the comments above GIT_SIGNATURE_OPTION and PROTECTED_RULINGS_NAME, self/tests/README.md, feature README, NOTES "Round 2"

## Learned
- the git table denies every git line whose `-C` value is a pattern, so G8 never sees one
- the hook is Python despite its .sh name; a test that loads it in-process reads the test's own environment
- allow-repo-commands.sh, hook-cloud-profile.sh and hook-orchestrator-role.sh take 10 to 20 minutes each; run them in the background, in parallel, and do not edit hooks/ while they run (some run the real file)
- hook-orchestrator-role.sh H20 compares 133 commands byte for byte with origin/main's hook: any new ask on a line it holds shows there first
- shared-rules.sh S3 refuses a module-level literal that restates a shared_rules value
- this container's config (lfs filters with --skip, gpg.ssh.program, push.negotiate, GIT_CONFIG_COUNT url rewrites) is a fixture in the tests, CLOUD_KEYS

## Resume
- round 2 is committed; run one by one and green on it: hook-editable-inputs (1046 rows), allow-repo-commands, hook-cloud-profile, hook-orchestrator-role, hook-escalation, hook-grammar-differential, hook-readme-contract, shared-rules, feature-readme-check, check-readme-index.py
- nothing is half-done. To re-check: bash self/tests/<file>.sh for hook-editable-inputs, allow-repo-commands, hook-cloud-profile, hook-orchestrator-role, hook-grammar-differential, hook-escalation, hook-wiring, hook-brief-header, hook-readme-contract, shared-rules, self-settings, policy-table, orchestrator-role, security-audit, stream-capture, feature-lifecycle, propagation-pull, feature-readme-check
- python3 -B check-readme-index.py --root . --ignore self/readme-index-ignore
- then the coordinator's ./self/gate.sh, the review (run-review.sh --self), the close
