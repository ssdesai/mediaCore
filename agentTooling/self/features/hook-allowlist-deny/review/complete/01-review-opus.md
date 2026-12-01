# 01 — review: hook-allowlist-deny

Review of `hook-allowlist-deny`, written before the build from `../../OWNER_BRIEF.md` and
`self/DESIGN-2026-11-19-hook-allowlist.md` (§3, §4 check 4, §5, §6, §7 decisions 1 and 2, §8
feature 3). "No findings" is a legitimate verdict.

## What the feature was supposed to do

The last of the design's three build features: the deny side stops taking readings, the old
readers are deleted, and `hooks/README.md` states its guarantees as a contract the gate
checks. Ten owned items (`OWNER_BRIEF.md`):

1. **An orchestrator session reads through the reader** (§3 rule 1). `orchestrator_words` is
   replaced by `simple_line`, with the allowlist's narrower conditions applied to what the
   reader returns (no pattern, no environment prefix, no backslash in double quotes, no
   redirect but `2>&1` and `> /dev/null`, a heredoc word only where the list names one).
   Every `hook-orchestrator-role.sh` row keeps its verdict except the
   `"$(git branch --show-current)"` spelling. The record-move approval reads through the
   reader too: a record-move line with `>/dev/null` inside quotes is not approved.
2. **In the grammar, the shape denies are exact** (rule 2). The chained `cd`, the git table
   (`hooks/policy.py`) and the build-script deny on the unreadable-ledger path judge the
   reader's commands. An environment prefix is read past; every word that is `git` starts a
   git command for the table whatever leads (`env`, `command`, `sudo`, `xargs`, even `echo`);
   a `-C`, `--git-dir` or `--work-tree` value holding `*` or `?` is unreadable and denied.
3. **Outside the grammar, a line that names git is denied whole** (rule 3), by today's
   `GIT_WORD_RE` test with quotes, backslashes and line continuations deleted. The deny does
   not decay, and its reason names what put the line outside the grammar and the rewrite
   (single quotes, the heredoc form, run a substitution first). It replaces `fails_closed`,
   the torn-reading and past-a-cap denies and the `bash -n` deny.
4. **Outside the grammar, anything else gets the verdict layer** (rule 4): `command_verdict`'s
   authoring, opaque and rewritable shapes less their `never_judged` guard, §1's reasons,
   otherwise nothing printed. On the unreadable-ledger path such a line is refused outright.
   The own-assignment deny is gone.
5. **The deletions.** `never_judged` through `judged_tokens`, `command_words`, `brace_words`,
   `uses_own_assignment` and `orchestrator_words` are deleted; `bash_refuses` and the strict
   form of `heredoc_argument_at` (inside the reader) survive. `hook-quote-oracle.sh` is
   retired, with its gate record and README row. `hooks/allow-repo-commands.sh` is shorter
   than at this feature's base by more than `hooks/simple_line.py` is long.
6. **The two flag spellings**: an abbreviated long option (`git push --force-w origin x`) and
   a short cluster on `checkout` and `switch` (`git checkout -qb x`) are denied.
7. **The rows that move.** The 34 rows of §6 (prompt or decaying deny to the git deny) and
   the 38 (a shape deny to the outside-grammar verdict) are pinned at their new verdicts and
   listed in `NOTES.md`. No row moves towards an approval.
8. **Differential check 4**: a line on which the shell invoked `git` with arguments
   `git_mutates` calls ref-moving, and `main()`'s answer was not a deny that holds, fails the
   gate; it passes under every shell found.
9. **The contract.** `hooks/README.md` → "The contract": the G1–G7 table of §5, each with the
   test that holds it, and the best-effort list; sentences elsewhere that read as guarantees
   moved into it or reworded. `self/tests/hook-readme-contract.sh` reads the table and fails
   when a "Held by" cell names a file or table that does not exist.
   `templates/SECURITY_AUDIT.md` gets the line that a prompt on a line outside the grammar is
   the contract, not a finding. `CONVENTIONS.md` § Shell commands changes as §6 says.
10. **The backlog entries** of §3's table that the build closes, or closes by design, are
    removed from `self/BACKLOG.md` by name; "A writable git config…" stays.

Excluded: a run of the harness under the owner's Mac shells, the git config entry, the quoted
pattern character entry (`cat 'dir/[^i]x'`), what is approved inside the grammar (program
lists, runners' allowlists, entry points, own-push probes), `hooks/policy.py`'s table and
`.claude/settings.json`.

Settled by the owner, so not findings: §7 decision 1 (deny, without decay, for a line outside
the grammar that names git, `echo git push --force origin x` included) and decision 2 (the 38
pinned shape denies become the outside-grammar verdict, a REWRITE that may ask after
`OPAQUE_REWRITE_ATTEMPTS`). The design's "best-effort by design" bullets of §3 are not
findings either.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- **No approval widens.** For any line of your own, the head may approve it only if
  `git show origin/main:hooks/allow-repo-commands.sh` approves it too. The orchestrator
  allowlist included: try record moves, the allowlist's heredoc words, quoted redirects,
  patterns and environment prefixes. A line the head approves and main did not is blocking.
- **Denies that held still hold.** A git line main denied without decay is denied without
  decay on the head, except the 38 rows §6 lists and decision 2 settled. Try the git table
  through an environment prefix, each wrapper, a pattern in `-C`, a heredoc, a line break, a
  comment, `!`, `time`, `{ …; }`, an abbreviated option and a short cluster. A ref-moving git
  line that main denied and the head lets through to a prompt or an approval is blocking.
- **Rule 3 reads no spelling.** The outside-grammar git deny is decided by the raw text with
  quotes, backslashes and continuations deleted, never by a reading that a new spelling can
  defeat; its reason names a rewrite, and the rewrite it names is in the grammar.
- **The deny side reads the reader's commands.** Rule 2's denies judge `simple_line`'s
  output; no second tokenizer of the raw text remains for a line in the grammar. The deleted
  functions are gone, not left unreferenced.
- **The contract is true.** Every "Held by" cell of "The contract" names a test file and table
  that exist and assert what the row says; `hook-readme-contract.sh` fails on a planted bad
  cell (look for the test that plants one). No sentence outside the table promises more.
- **Tests were not weakened.** No row deleted except with the retired `hook-quote-oracle.sh`;
  a moved row asserts its new verdict and its reason; every row that changed verdict is in
  `NOTES.md`. Check 4 cannot pass vacuously: look for evidence that the shell ran a
  ref-moving git on some generated lines and that a hook that fails to deny one fails it.
- **The orchestrator's rows**: every `hook-orchestrator-role.sh` row keeps its verdict except
  the `"$(git branch --show-current)"` spelling, and `BASELINE_MOVED` names only that.
- Named constants for every new literal; `hooks/README.md`, `self/tests/README.md`,
  `CONVENTIONS.md`, the feature's `README.md`, `NOTES.md` and `CHECKPOINT.md` are current;
  `./self/gate.sh` is green on the head; the backlog entries are removed by name and only
  those.
- Deviations from the owner brief or the design are recorded in `NOTES.md`, tagged `[decide]`
  or `[note]`.

## Verdict
