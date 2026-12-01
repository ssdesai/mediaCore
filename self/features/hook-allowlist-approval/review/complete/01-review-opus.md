# 01 — review: hook-allowlist-approval

Review of `hook-allowlist-approval`, written before the build from `../../OWNER_BRIEF.md` and
`self/DESIGN-2026-11-19-hook-allowlist.md` ("The defect", §1, §2, §4 check 3, §6, §8 feature
2). "No findings" is a legitimate verdict.

## What the feature was supposed to do

The second of the design's three build features: `command_allowed` reads through the reader
the first feature added (`hooks/simple_line.py`, merged as PR #184). Seven owned items
(`OWNER_BRIEF.md`):

1. **The approval reads through the reader.** `command_allowed` in
   `hooks/allow-repo-commands.sh` asks `simple_line` for the line's commands and applies the
   design's §1 "Approvable" tier (one physical line and no `..`; no heredoc word and no
   environment prefix; no redirect but `2>&1` and an output redirect to exactly `/dev/null`;
   a pattern confined when every path it matches, hidden names included, resolves inside the
   root) before today's per-command rules, which do not change. `shlex`,
   `shell_active_outside_quotes`, `braces_simple`, the brace expansion,
   `quoted_separator_word`, `HARMLESS_REDIRECT_RE` and `fails_closed` are no longer on the
   approval path.
2. **bash is asked before an ALLOW.** `bash_refuses` is asked about every line about to be
   approved; a refusal, no bash, a timeout or any output withdraws the approval (the line
   prompts).
3. **The new reasons.** Each shape of §1's table "What is approved today and falls outside"
   (a comment or `#` in a word, a simple brace group, a bracket pattern, an unquoted
   backslash, `&`, a trailing or empty command, `**`, a word starting with `=`) is sent back
   with a reason naming its rewrite. The eleven rows of §6 that were ALLOW (`ls src # list
   it`, `cat [R]EADME.md`, nine of `BRACE_ALLOW`'s ten) sit in a REWRITE table with the
   reason asserted; none is deleted.
4. **The planted-link approvals are gone.** `cat 'a >/dev/null b'`, `cat dir/[^i]*` and the
   double-quoted backslash-backtick path, each with its link planted in the fixture, are not
   approved; nor are `ls src &`, `ls src;` and `cat =python3`.
5. **Nothing else moves towards an approval.** Every other row of the seven approval tables
   keeps its verdict. The only lines newly approvable are the three kinds §1 names: a `<` or
   `>` inside double quotes, a quoted word of operator characters, and a read-only git line
   holding the word `case` or a single-quoted `$(`; each still subject to every per-command
   rule.
6. **Differential check 3.** `self/tests/hook-grammar-differential.sh` fails when the hook's
   `main()` approves a line that is not approvable under §1, and passes under every shell
   found.
7. **The conventions.** `CONVENTIONS.md` § Shell commands has the rows for item 3's shapes;
   `hooks/README.md` and the READMEs of every folder touched describe the approval as it is.

Excluded: the third build feature (`hook-allowlist-deny`: §3's four rules, deleting
`never_judged` through `judged_tokens`, the README's "The contract" section,
`hook-readme-contract.sh`, retiring `hook-quote-oracle.sh`, differential check 4, removing
backlog entries) and a run of the harness under the owner's Mac shells (bash 3.2).

The reader refuses five shapes beyond §1's words (`self/features/hook-simple-reader/NOTES.md`);
those refusals are settled and are not findings here.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- **An approval rests on the reader alone.** Read `command_allowed` end to end: every word,
  redirect and separator it judges must come from what `simple_line` returned, never from a
  second reading of the raw text. A raw-text test that can only refuse is fine; one that can
  make a line approvable is a blocking finding.
- **Narrowing.** For any line of your own, the head may approve it only if
  `git show origin/main:hooks/allow-repo-commands.sh` approves it too, or it is one of §1's
  three newly approvable kinds. Try lines around each tier condition (a quoted line break, a
  `..` inside quotes, `> /dev/null` spellings, `2>/dev/null`, `&>/dev/null`, a redirect to
  any other target, an input redirect, an environment prefix, the heredoc word, a pattern
  whose match is a link out of the root, a hidden name, `Word.wild` against a quoted `*`).
  A line the head approves and main did not, outside those three kinds, is blocking.
- **The pattern check agrees with the shells.** A pattern is confined only when every path
  `*` and `?` can match, hidden names included, resolves inside the root; a quoted `*` or
  `[` is a literal and must be judged as the literal path.
- **The deny side did not move.** No function from `never_judged` through `judged_tokens` is
  deleted or changed in behaviour, `policy.py` and `.claude/settings.json` are byte for byte,
  and no deny or rewrite row changes verdict other than the rows §6 lists for this feature
  (ALLOW to sent back: 11). A row that changed verdict and is not in the feature's `NOTES.md`
  is a finding.
- **bash is asked last and only withdraws.** `bash_refuses` can turn an ALLOW into a prompt
  and nothing else; its environment and arguments are as before.
- **Tests were not weakened.** No row is deleted; a moved row asserts its new verdict and
  its reason. The planted-link rows really plant the link (the test fails on main's hook).
  Check 3 cannot pass vacuously: look for evidence that `main()` approved some generated
  lines and that a wrongly approving hook fails it.
- Named constants for every new literal; `hooks/README.md`, `self/tests/README.md` and the
  feature's own `README.md`, `NOTES.md`, `CHECKPOINT.md` are current; `./self/gate.sh` is
  green on the head.
- Deviations from the owner brief or the design are recorded in `NOTES.md`, tagged `[decide]`
  or `[note]`.

## Verdict
