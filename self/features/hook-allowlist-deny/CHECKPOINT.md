# Checkpoint: hook-allowlist-deny

status: committed
updated: 2026-11-25T13:13:31Z
gate: the whole gate not run (it is the coordinator's). Round 3 changed prose and comment
lines only: `bash -n self/tests/hook-cloud-profile.sh`, `check-readme-index.py` and
`self/tests/hook-readme-contract.sh` green; no other test file was run. Round 2, green, each run whole:
self/tests/hook-orchestrator-role.sh, hook-grammar-differential.sh (bash and zsh),
hook-readme-contract.sh, hook-escalation.sh, hook-cloud-profile.sh,
allow-repo-commands.sh (both profiles); python3 -m py_compile on the hook and the reader.
Round 1's list, every file of it green then, is in "Round 1" below.

## Slices (round 3 — the tests README's history, asked for by the owner)
- [x] 1. `self/tests/README.md`: the entries for `allow-repo-commands.sh`,
      `hook-cloud-profile.sh`, `hook-escalation.sh`, `hook-readme-contract.sh` and
      `hook-orchestrator-role.sh` say what each test holds now (4193 lines to 4085); the
      rounds are pointed to in the two features' `NOTES.md`
- [x] 2. the header comment of `self/tests/hook-cloud-profile.sh`, comment lines only
- [x] 3. the entry out of `self/BACKLOG.md`, the `[note]` in `NOTES.md`, the feature README

## Slices (round 2 — the security audit's two blocking findings)
- [x] acceptance tests — `self/tests/hook-orchestrator-role.sh` H31
      (`GLUED_REDIRECT_DENIED`, `HEREDOC_TAIL_DENIED` asserting the allowlist denial;
      `SPACED_REDIRECT_ADMITTED`, `HEREDOC_LAST_ADMITTED` keeping their ALLOW) — 120 red,
      committed alone
- [x] 1. the reader returns where each item ended: `Word.end` and `Redirect.end`
      (`hooks/simple_line.py`), nothing else of it changed
- [x] 2. `orchestrator_read`: a redirect it takes must end at a blank or the line's end
      (`orchestrator_ends_at_blank`), and the heredoc word must end the line
- [x] 3. `hooks/README.md` (the reader's entry, the orchestrator section, rule 3's wording
      and the best-effort bullet from round 1's review), `self/tests/README.md`,
      `NOTES.md`, `self/BACKLOG.md` (the policy-table gap round 1's review named)

## Slices (round 1)
- [x] acceptance tests — `self/tests/allow-repo-commands.sh` (`GIT_OUTSIDE_GRAMMAR_DENY`,
      the five named lines, the moved rows), `hook-cloud-profile.sh` T rows,
      `hook-escalation.sh` 10d, `hook-orchestrator-role.sh` (the quoted `>/dev/null` move,
      the branch spelling), `hook-grammar-differential.sh` check 4,
      `hook-readme-contract.sh` (new) — red, committed alone
- [x] 1. `main()`'s deny side: rule 2 (`chains_chdir`, `git_denial` over the reader's
      commands, pattern location, the two flag spellings), rule 3 (the outside-grammar git
      deny and its reason), rule 4 (verdict layer less `never_judged`; own-assignment deny gone)
- [x] 2. the unreadable-ledger path: `unreadable_ledger_refuses` widened, the build-script
      judge over the reader's commands
- [x] 3. rule 1: the orchestrator allowlist and the record move through `simple_line`
- [x] 4. the deletions (`never_judged` … `judged_tokens`, `command_words`, `brace_words`,
      `uses_own_assignment`, `orchestrator_words`, what they alone used); `hook-quote-oracle.sh`
      retired (gate.sh, tests README)
- [x] 5. the rows that move, each test file green; the old-reader unit checks of
      `hook-cloud-profile.sh` H re-pointed at verdicts
- [x] 6. `hooks/README.md` "The contract", `CONVENTIONS.md`, `templates/SECURITY_AUDIT.md`,
      `self/BACKLOG.md` entries, tests README rows, the feature README, `NOTES.md`

## Learned
- The orchestrator findings are checked fastest outside the test files: `git archive
  origin/main hooks` into a scratch copy, a fixture per copy with
  `self/orchestrations/wave/README.md` naming the session, and the payload fed to each
  hook — the audit's method, seconds per line. 3,979 generated orchestrator lines answer
  identically on the head and on `main` but for the lines the findings name.
- The reader's namedtuples are unpacked by field everywhere; the differential's
  `must_run`/`disagreements` work on `plain()`'s own notation, not on the reader's tuples,
  so widening `Word`/`Redirect` touched no caller.
- The differential's check 4 cannot finish against the base hook (its denies ask bash per call); it is run only once slice 1 lands.
- Corpus A's lines outside the grammar kill the shell driver (one of them does); check 4 runs corpus C only.
- `allow-repo-commands.sh` verdicts depend on the fixture root's path shape: reproduce a row under a `mktemp -d` root, with the test's own `run`, not under another directory.
- That test takes about ten minutes; the tables can be checked in seconds by exec'ing the file's Python up to `def group(` and calling `run` on the rows in question.
- `hook-orchestrator-role.sh` takes about four minutes (3,900 checks).
- `<<"EOF"` (a double-quoted delimiter) is outside the reader's grammar: the orchestrator's SANCTIONED row with it moves to refused ([decide], NOTES).
- Orchestrator rows that left the allowlist beside the two above: `ls −la`, `ls ‐la` (non-ASCII outside quotes), `ls a!b`; two heredoc words on one line stays refused by ORCHESTRATOR_MAX_HEREDOC_WORDS. H20's `X=1; echo $X` joins BASELINE_MOVED ([decide]).
- hook-cloud-profile T: 71 local and 63 cloud rows prompt to DENY (git outside the grammar, and `AGENTTOOLING_PROFILE=local git push origin main` behind its prefix), 5 DENY to prompt (a chained cd or own assignment outside the grammar, no git).
- The moved git rows are 33 by the tables as they stand plus `ls src # git rebase main` (GRAMMAR_REWRITE) = 34.

## Resume
- Round 3 is built and committed. What is left is the coordinator's: the mechanical gate
  and the re-review (`review/incomplete/03-review-sonnet.md`).
- `NOTES.md` has the rulings (round 2's under "Round 2: a harmless redirect ends at a
  blank…"), the `[decide]` deviations and every moved row by name.
- Line counts: the hook 6295 on the base, 5138 now; `hooks/simple_line.py` 401.
