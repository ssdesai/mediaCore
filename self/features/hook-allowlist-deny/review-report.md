Verdict: clean

# Review, round 3: hook-allowlist-deny

Scope: the cleanup from `hook-allowlist-deny: review stamps` (813377c) to `HEAD`, asked for by the owner ("History section should probably be cleaned up?"). I did not hunt for new problems outside it.

## What the rework was supposed to do

1. Make the entries of `self/tests/README.md` for `allow-repo-commands.sh`, `hook-cloud-profile.sh` and `hook-escalation.sh` describe what the tests hold now, and drop the round-by-round history of the deleted readers, tables and checks.
2. Change only comments in the header of `hook-cloud-profile.sh`.
3. Remove the backlog entry by name.

## Does it do it

Yes.

- **Diff scope.** Outside `self/features/hook-allowlist-deny/` the diff touches `self/BACKLOG.md`, `self/tests/README.md` and `self/tests/hook-cloud-profile.sh`. In the script, every added or removed line is a `#` comment line.
- **Backlog.** The "`self/tests/README.md` still narrates the readers…" entry is removed, and nothing else in the file changed.
- **Names resolve.** I grepped every hook function and table the new header and README text name. Each is in the tree: `read_line`, `unreadable_ledger_refuses`, `invokes_build_script`, `bash_refuses`, `command_allowed`, `build_script_denial`, `LEDGER_REFUSED_OUTRIGHT`, `RETIRED_READER_LINES`, `GIT_GRAMMAR_DENY`, `GIT_OUTSIDE_GRAMMAR_DENY`, `UNLEXED_GIT_DENY`, `BASH_REFUSED_GIT_DENY` and `TORN_READING_NOT_DENIED`. None of the deleted names (`judged_texts`, `never_judged`, `ASSIGN_DENY`, `TORN_READING_DENY`, `BASH_PARSED_PROMPT`, `hook-quote-oracle.sh`, `brace_words` and the rest) appears in the README any more. The remaining `TORN_READING_*` hit is `TORN_READING_NOT_DENIED`, which `allow-repo-commands.sh` still defines.
- **Gate.** `self/gate-report.txt` reads "all checks passed", and that includes the README index check.

## Fixed in this pass

None.

## Escalated to the next round

None.

## Suggestions

None.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — An orchestrator session reads through the reader | Unchanged this round; rounds 1 and 2 judged it done; the owner's ruling accepts it; gate green | done |
| 2 — In the grammar, the shape denies are exact | Unchanged this round; gate green | done |
| 3 — Outside the grammar, a line that names git is denied whole | Unchanged this round; `GIT_OUTSIDE_GRAMMAR_DENY` still in `allow-repo-commands.sh`; gate green | done |
| 4 — Outside the grammar, anything else gets the verdict layer | Unchanged this round; gate green | done |
| 5 — The deletions | Unchanged this round; no deleted name appears in `self/tests/README.md` any more | done |
| 6 — The two flag spellings | Unchanged this round; gate green | done |
| 7 — The rows that move | Unchanged this round; `NOTES.md` rows tables; gate green | done |
| 8 — Differential check 4 | Unchanged this round; gate green | done |
| 9 — The contract | Unchanged this round; `hooks/` is not in the rework's diff; gate green | done |
| 10 — The backlog entries | `self/BACKLOG.md`: the "still narrates" entry is removed by name and nothing else changed | done |
| Plan: README entries describe what the tests hold now | `self/tests/README.md` entries for the three tests; each name they use resolves in the tree | done |
| Plan: header of `hook-cloud-profile.sh` is comments only | The diff's changed lines all start with `#` | done |
| Plan: backlog entry removed by name | `self/BACKLOG.md` diff | done |
| Contract: README names every file in `self/tests/` | The gate's README index check passes | done |
| Contract: gate green on head | `self/gate-report.txt` | done |
| Contract: earlier rounds' deviations carried forward with tags | The section below | done |

## Deviations from the brief

[decide] More orchestrator rows left the allowlist than the one the design names: a heredoc under a double-quoted delimiter, `ls −la`, `ls ‐la` and `ls a!b` are now refused (NOTES.md, carried forward).
[decide] H20's `BASELINE_MOVED` holds three lines, not the one the brief names: `ls {a,b}` and `X=1; echo $X` join the branch-substitution push (NOTES.md, carried forward).
[decide] Some rows moved from a deny to a prompt: fourteen rows of `allow-repo-commands.sh` and ten cells of `hook-cloud-profile.sh`'s T print nothing now, none naming git, as the design's 38 (NOTES.md, carried forward).
[decide] The counts: the design's 34 is 10 + 12 + 6 + 5 plus `ls src # git rebase main`; `TORN_READING_DENY`'s rows name no git and are pinned separately (NOTES.md, carried forward).
[decide] The replay fixture changed: `R=repo; ls $R/src` is `REWRITE` with "Inline the literal", where it was `DENY` (NOTES.md, carried forward).
[decide] `self/tests/README.md` was not rewritten whole in the build: the changed tests' entries opened with what holds now and the history stayed; round 3 then removed that history (NOTES.md, carried forward).
