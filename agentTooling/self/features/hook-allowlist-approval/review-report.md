Verdict: clean

# Review 02 — hook-allowlist-approval, round 2

Scope: the rework from `hook-allowlist-approval: review stamps` (16415de) to HEAD, against the four wording items round 1 escalated plus the two BACKLOG filings. No behaviour was owed and none changed.

## What the rework was supposed to do, and whether it does

- `hooks/README.md`, quoted operator word: now says `command_allowed` reads through `simple_line`, which returns the quoted word as a literal argument; `grep ';' README.md` is approved (asserted in `self/tests/allow-repo-commands.sh:1697` and `hook-cloud-profile.sh:985`). Matches the code (`simple_line.simple_line(command)` at `hooks/allow-repo-commands.sh:5299`).
- `hooks/README.md`, fail-closed rule: `fails_closed` is described as the deny side's; `command_allowed` no longer calls it (the only call is its definition at line 5148), and `git log --grep case -1` / `'$(x)'` are approved (`allow-repo-commands.sh:1699`). Accurate.
- `bash_refuses` docstring: says an answer also withdraws an approval, in `command_allowed` (line 5318) and the orchestrator record-move ALLOW (line 6241). Accurate. The diff in `hooks/allow-repo-commands.sh` is docstring-only (no code line).
- Root `README.md`: `hooks/` row no longer says "wired into nothing yet".
- `self/BACKLOG.md`: both suggested entries filed (quoted pattern character in `value_confined`; record move reading the raw line), each with an assertion.
- `self/gate-report.txt`: all checks passed, nothing skipped.

## Fixed in this pass

None.

## Escalated

None.

## Suggestions (audit paths, not changed)

None.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — The approval reads through the reader | `allow-repo-commands.sh:5299`; round 1 judged done, unchanged by the rework | done |
| 2 — bash is asked before an ALLOW | `allow-repo-commands.sh:5318`, `:6241`; docstring now states it | done |
| 3 — The new reasons | round 1 judged done; the rework touched no code | done |
| 4 — The planted-link approvals are gone | round 1 judged done; the rework touched no code | done |
| 5 — Nothing else moves towards an approval | rework diff in `hooks/` is README text and one docstring | done |
| 6 — Differential check 3 | round 1 judged done; untouched by the rework | done |
| 7 — The conventions | `hooks/README.md` and root `README.md` passages now match the code; gate green | done |
| Plan: the rework's diff touches only the four named files and the feature directory | `git diff 16415de..HEAD --stat` | done |
| Plan: each of the four passages says what the code does | checked against `command_allowed`, `bash_refuses`' callers and the tests above | done |
| Plan: `./self/gate.sh` is green on the head | `self/gate-report.txt`: all checks passed | done |

## Deviations from the brief

[decide] `echo a \> b` is sent back, which the brief's item 5 did not name (carried forward from round 1, the owner's to rule).
[decide] The brace expansion is kept as a refusal only, not as an approvable shape (carried forward from round 1, the owner's to rule).
