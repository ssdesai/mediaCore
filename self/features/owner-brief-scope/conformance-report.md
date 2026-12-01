## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | self/tests/owner-brief-scope.sh S1a–S1c (start refuses a brief with no Scope), U2b/U4a/U4b (not-owed and process items not judged and not refused on), R1b/R1c (both prompts list only owned items), K1b (close silent on items 3 and 4), R2a/R2b (rulings handed to both prompts); feature-start.sh:355-363; conformance.py `parse_scope`/`cmd_items`/`cmd_check_close` | done |
| 2 | self/tests/owner-brief-scope.sh K2a–K2h (same round closes on a `<slug>: rulings` commit, PR titled `[deviations] scoped` naming the ruled item, `report.json` committed under `cost records` and pushed with the PR's branch, one PR), R2e, A1d–A1f; feature-close.sh:540-600, 746-752; conformance.py `ruling_lines`/`closing_block` | done |
| 3 | self/tests/owner-brief-scope.sh U1a (`1.`/`1.` prints ids 1 and 2), U1b, U1c/U1d (colliding ids refused, exit 4); conformance.py `numbered_items`, `duplicate_id_problems` | done |
| 4 | self/BACKLOG.md (lazy-list, no-override and no-scope entries removed; 2026-11-21 proposals entry reduced to (c)); LIFECYCLE.md rules 5–6 and Rollout; templates/plans/ORCHESTRATOR_BRIEF.md `## Scope` section and rulings line; self/tests/orchestrator-brief.sh B3f–B3h; README.md, templates/README.md, self/features/README.md, templates/plans/features/README.md, self/tests/README.md, hooks/README.md updated | done |

## Out of scope

- .claude/settings.json — adds an `Edit` ask rule on `self/features/*/rulings.md`. This hardening of item 2's rulings file was not requested in the owner brief.
- hooks/wire-settings.py — generates that ask rule for consumer and `--self` layouts. It is the same unrequested hardening, beyond what item 2 asks.
- self/tests/hook-wiring.sh — a test that covers only the unrequested rulings ask rule above.
