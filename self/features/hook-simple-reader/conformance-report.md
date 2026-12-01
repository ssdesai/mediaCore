## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | hooks/simple_line.py (`simple_line`, `refusal`, named character-set constants, stdlib-only imports `collections` and `re`); row in hooks/README.md (`simple_line.py` entry); py_compile line in self/gate.sh | done |
| 2 | self/tests/hook-grammar-differential.sh (check 1 per shell, check 2 on corpus B, bash required, zsh when installed); recorded in self/gate.sh ("hook grammar differential self-test" and shell_scripts list); listed in self/tests/README.md | done |
| 3 | `IN_GRAMMAR` and `OUTSIDE_GRAMMAR` tables in self/tests/hook-grammar-differential.sh, one line per condition, each outside row naming its refusing condition; checks "every condition the reader defines has a row" and "a line outside the grammar is refused, for the condition the table names" | done |
| 4 | No change to hooks/allow-repo-commands.sh or the hook's own tests appears in the diff | done |

## Out of scope

- README.md — a root README entry for `hooks/` describing `simple_line.py`, tied to item 1 (README line the item needs).
- self/README.md — the `tests/` row naming `hook-grammar-differential.sh`, tied to item 2 (README line the item needs).
