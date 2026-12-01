# Owner brief — hook-allowlist-deny

The owner's request (backlog queue item 3, "hook allowlist build
(DESIGN-2026-11-19-hook-allowlist.md §8)"). The owner chose "Three features, as designed" on
2026-11-23. After the second feature merged as PR #185, the owner answered "Feature 3, the deny
side, is next. Should I start it?" with "Continue" (2026-11-25).

`self/DESIGN-2026-11-19-hook-allowlist.md` §8 builds the allowlist as three features in a
fixed order. This is the third, `hook-allowlist-deny`: the deny side, the deletions and the
README contract. The items below are §8's own bullets and assertions for it, with the rules
of §3, the contract of §5 and the migration of §6 they point at.

## 1. An orchestrator session reads through the reader

§3 rule 1: `orchestrator_words` is replaced by `simple_line`, with the allowlist's narrower
conditions applied to what the reader returns. Every `hook-orchestrator-role.sh` row keeps
its verdict but the `"$(git branch --show-current)"` spelling. The orchestrator's
record-move approval reads the move through the reader too (the `self/BACKLOG.md` entry "The
orchestrator's record-move approval still reads the raw line", whose assertion is a
record-move line with `>/dev/null` inside quotes not approved).

## 2. In the grammar, the shape denies are exact

§3 rule 2: the chained `cd`, the git table and the build-script deny on the
unreadable-ledger path judge the reader's commands. An environment prefix is read past;
every word that is `git` starts a git command for the table whatever program leads; a `-C`,
`--git-dir` or `--work-tree` value holding `*` or `?` is unreadable. `X=1 git push --force
origin x`, `env git push -f origin x` and `git -C se?f switch main` are denied.

## 3. Outside the grammar, a line that names git is denied whole

§3 rule 3: denied without decay, its reason naming what put the line outside the grammar and
the rewrite. It replaces `fails_closed`, the torn-reading and past-a-cap denies and the
`bash -n` deny. `GIT_OUTSIDE_GRAMMAR_DENY` holds every git row of §6 as a deny that does not
decay.

## 4. Outside the grammar, anything else gets the verdict layer

§3 rule 4: the authoring, opaque and rewritable shapes of `command_verdict` less their
`never_judged` guard, §1's reasons, otherwise nothing printed; on the unreadable-ledger path
such a line is refused outright. The own-assignment deny goes.

## 5. The deletions

`never_judged` through `judged_tokens`, `command_words`, `brace_words`,
`uses_own_assignment` and `orchestrator_words` are deleted (`bash_refuses` and
`heredoc_argument_at`'s strict form survive, the latter inside the reader).
`hook-quote-oracle.sh` is retired with the function it tests. The hook is shorter than at
this feature's base by more than the reader module is long.

## 6. The two flag spellings

An abbreviated long option and a short cluster on `checkout` and `switch` are denied:
`git push --force-w origin x` and `git checkout -qb x`.

## 7. The rows that move

The 34 and the 38 rows of §6 are pinned at their new verdicts, each listed in the feature's
`NOTES.md`. No row moves towards an approval.

## 8. Differential check 4

`self/tests/hook-grammar-differential.sh` gains check 4 of §4, and it passes under every
shell found.

## 9. The contract

`hooks/README.md` → "The contract" (§5) with its table of guarantees and the best-effort
list; `self/tests/hook-readme-contract.sh`, which fails on a planted "Held by" cell naming no
test; the audit template's line; `CONVENTIONS.md` § Shell commands as §6 describes.

## 10. The backlog entries

The entries of §3's table that the build closes, or closes by design, are removed from
`self/BACKLOG.md`, each by name; the entries left open stay.

## Scope

- **Owned:** 1, 2, 3, 4, 5, 6, 7, 8, 9, 10.
- **Not owed:** none. Outside this feature and not numbered above: a run of the harness under
  the owner's Mac shells, the git config entry, the quoted pattern character entry, and the
  rest of the queue.
- **Process:** none. Starting the feature, the gate, the review and the close are process and
  carry no item number.
