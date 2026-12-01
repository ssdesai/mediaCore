## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | hooks/allow-repo-commands.sh: `orchestrator_read` replaces `orchestrator_words`, `orchestrator_moves_own_record` reads through it; `"$(git branch --show-current)"` branch spelling dropped; hooks/simple_line.py gains `Word.end` and `Redirect.end`; BACKLOG record-move entry removed. The `hook-orchestrator-role.sh` rows are cut from the diff | partial |
| 2 | hooks/allow-repo-commands.sh: `chains_chdir(commands)`, `git_commands(commands)` (every word `git`, env prefix read past), `git_location_is_pattern`, `build_script_denial(command, payload, commands)`; allow-repo-commands.sh `GIT_GRAMMAR_DENY` (`X=1 git push --force origin x`, `env git push -f origin x`, `git -C se?f switch main`) | done |
| 3 | hooks/allow-repo-commands.sh: `outside_grammar_git_reason`, `GIT_OUTSIDE_GRAMMAR_DENY_TEMPLATE`, `main()` denies when `commands is None` without touching the attempt count; `fails_closed`, torn-reading and `bash -n` denies deleted; allow-repo-commands.sh `GIT_OUTSIDE_GRAMMAR_DENY` table. `hook-escalation.sh` 10c–10e are not visible in the cut diff | partial |
| 4 | hooks/allow-repo-commands.sh: `rewrite_reason_lines` and `authoring_reason_lines` lose their `never_judged` guard and keep the heredoc guard; `unreadable_ledger_refuses(command, commands)` refuses outright on the unreadable-ledger path; `ASSIGN_DENY_REASON` removed; allow-repo-commands.sh `OUTSIDE_GRAMMAR_MOVED` | done |
| 5 | hooks/allow-repo-commands.sh deletes `never_judged`, `judged_texts`, `judged_tokens`, `command_words`, `brace_words`, `uses_own_assignment`, `orchestrator_words`; `bash_refuses` kept; hooks/allow-repo-commands.sh diff is 1881 lines against the 26-line `simple_line.py` change; `hook-quote-oracle.sh` deleted (−200). `heredoc_argument_at`'s strict form is not visible in the cut diff | partial |
| 6 | hooks/allow-repo-commands.sh: `abbreviates`, `bundles_short_flag`, `git_mutates` extended; allow-repo-commands.sh `GIT_GRAMMAR_DENY` (`git push --force-w origin x`, `git checkout -qb x`) | done |
| 7 | allow-repo-commands.sh `CHAINED_CD_OUTSIDE_COUNT = 23` and `ASSIGN_OUTSIDE_COUNT = 15` with the 34 `GIT_OUTSIDE_FROM_*` lists; fixture hook-replay-2026-09-18.json moved to REWRITE. `NOTES.md` is not in the diff, so the listing cannot be seen | partial |
| 8 | self/tests/hook-grammar-differential.sh is changed (+143 lines in the stat), and self/gate.sh comments name check 4. The body is cut from the diff | partial |
| 9 | hooks/README.md "The contract" with G1–G7 table and the best-effort list; CONVENTIONS.md § Shell commands rewritten; templates/SECURITY_AUDIT.md +4 and self/tests/hook-readme-contract.sh (+172) appear in the stat only | partial |
| 10 | self/BACKLOG.md removes the record-move entry, "The git deny does not read a pattern location", "reads git only at command position", "matches flags as written", the line-tokenize leftovers, the substitution-scope entry, the unreadable-ledger run-time-name entry, "promises more than never silently approved", "re-implementing bash's reader" and the committed-differential-harness entry; new entries filed | done |

## Out of scope

- None
