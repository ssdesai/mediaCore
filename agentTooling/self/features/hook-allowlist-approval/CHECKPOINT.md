# Checkpoint: hook-allowlist-approval

status: committed
updated: 2026-11-24T05:31:40Z
gate: not run (the coordinator's, about 34 minutes); ran, each green: `self/tests/`
  `allow-repo-commands.sh`, `hook-grammar-differential.sh`, `hook-cloud-profile.sh`,
  `hook-escalation.sh`, `hook-orchestrator-role.sh`, `hook-quote-oracle.sh`,
  `hook-wiring.sh`, `self-settings.sh`, `policy-table.sh`, `readme-index.sh`,
  `shared-rules.sh`, `hook-brief-header.sh`; `python3 -m py_compile` on
  `hooks/allow-repo-commands.sh` and `hooks/simple_line.py`; `check-readme-index.py`

## Slices
- [x] acceptance tests — `self/tests/allow-repo-commands.sh` (the 11 rows in
      `GRAMMAR_REWRITE`, the planted links, `DEFECT_NOT_APPROVED`, the three newly
      approvable kinds), `self/tests/hook-cloud-profile.sh` (H20 withdraws an approval),
      `self/tests/hook-grammar-differential.sh` (check 3) — commit 6b70b9e
- [x] 1. `hooks/simple_line.py`: `Word.raw` and `refusal_at`
- [x] 2. `command_allowed` reads through the reader: the approvable tier, then
      `subcommand_allowed` unchanged; `bash_refuses` before the ALLOW
- [x] 3. the new reasons: a line that would be approved with the shape rewritten is sent
      back (`grammar_rewrite_lines`)
- [x] 4. the rows that move, each test file green
- [x] 5. `CONVENTIONS.md` rows, `hooks/README.md`, `self/tests/README.md`, the feature's
      `README.md`, `NOTES.md`

## Learned
- zsh is at `/usr/bin/zsh` in this container; the differential runs under both.
- `self/tests/allow-repo-commands.sh` takes about ten minutes (two profiles); run it in the
  background.
- A random comparison with `origin/main`'s hook finds only what its alphabet holds: the
  single-quoted brace group (`NOTES.md`, deviations) was found by hand.
- `hook-orchestrator-role.sh` H20 compares with `origin/main` byte for byte; a row a
  feature moves on purpose goes in `BASELINE_MOVED`.

## Resume
- Nothing is in flight. Two `[decide]` deviations in `NOTES.md` wait for the coordinator.
- The whole gate is the coordinator's; do not run it from the implementer.
