# Notes: hook-allowlist-approval

## Rulings

- **The approval judges the reader's output and nothing else.** `command_allowed` calls
  `simple_line.simple_line(command)`, then `approvable` (the tier), then
  `subcommand_allowed` over each command's word values (unchanged), then `bash_refuses`.
  No function on that path takes the raw line but the reader and bash. Deleted from the
  hook, having no caller left: `shell_active_outside_quotes`, `raw_words`, `braces_simple`,
  `split_subcommands`, `expansion_allowed`, `quoted_separator_word`, and the constants
  `SUBCOMMAND_SEPARATORS`, `PUNCTUATION`, `HARMLESS_REDIRECT_RE`, `SHELL_ACTIVE_CHARS`.
  Kept, because the deny side or a reason still calls them: `fails_closed`, `expand_braces`,
  `expanded_argv` (also the refusal of the brace deviation below), `single_quoted_word`,
  the `shlex` import.
- **The reader gained two things** (`hooks/simple_line.py`). `Word.raw`, the word as the
  line wrote it: the approval needs it for the two questions below that the value cannot
  answer. `refusal_at(text)`, the condition and the index the reader stopped at: a reason
  names the word, and the word is found from that index. `refusal(text)` is now its first
  half. The grammar did not change, and the differential's checks 1 and 2 pass as before.
- **The import is guarded**, like the hook's other sibling imports: without
  `simple_line.py` the hook approves nothing and still denies
  (`self/tests/hook-cloud-profile.sh`, "a hooks/ without the reader approves nothing").
- **Four refusals kept from the old reader, beyond the tier's words**, so that the change
  only narrows (a fifth, the second pass over a single-quoted brace word, is the brace
  deviation below). Each is asked of the reader's output: an empty word; a value starting with
  `~` however quoted; a brace in a value unless the word is wholly single-quoted (`raw ==
  "'" + value + "'"`); a `/dev/null` redirect target not written bare (`raw`). And the old
  path checks stay on top of the new one: `subcommand_allowed` still treats a glob
  character in a value as a pattern even when it was quoted, so `ls '*'` prompts as on main.
- **Pattern confinement is new code** (`pattern_confined`), since the tier asks more than
  the old glob did: every match, hidden names included and an absolute pattern too, must
  resolve inside the root. It lists directories itself, component by component, matching a
  name as text and as bytes (a `?` is one character in a UTF-8 shell and one byte in the C
  locale), and gives up, approving nothing, past `MAX_PATTERN_MATCHES` (4096).
- **The new reasons fire by "repair and re-ask"** (`grammar_rewrite_lines`). §1's table is
  of shapes "approved today"; the hook can no longer ask the old reader whether a line was
  approved. So each shape the reader stops at is rewritten mechanically (the comment
  dropped, the group expanded, the word single-quoted, the `&` or stray `;` dropped, `**`
  made `*`, …), at most `GRAMMAR_REPAIR_MAX_STEPS` (8) times, and the reasons are given
  only when `command_allowed` approves the result. The repaired text is never approved and
  never run. A line the hook would not approve anyway keeps its verdict.
- **A comment is repaired only when its text is plain** (`GRAMMAR_COMMENT_PLAIN_CHARS`).
  Without that, deny-side rows moved (`git status # it's`, `ls src # don't`, `ls # && cd
  …`, `ls src # X=/p; cat $X`), and §6 gives the first of them to feature 3 by name.
- **A brace word is judged both ways**, expanded and as a literal, as main's approval did:
  `git stash {list,show}` prompted on main and prompts now.
- **An empty command is repaired only where one separator stands alone** (`ls src;`, `; ls`,
  `ls ; ; ls`, which main approved). `ls ;; ls` and `ls ||| cat` prompted and still do.
- **bash is also asked before the orchestrator's record-move ALLOW** in `main()`: item 2
  says every ALLOW, and that one does not go through `command_allowed`.
- **Check 3's predicate shares no code with the hook.** It is restated in the test from the
  reader's output. Two rows first written into `NEVER_APPROVED` (`p0 a | cd`, `git push -f
  origin main`) pass the tier and are refused by the rules; they are `REFUSED_BY_THE_RULES`.
- **`hook-orchestrator-role.sh` H20 compares with `origin/main` byte for byte**, and one of
  its 133 lines is `ls {a,b}`. It is exempted by name (`BASELINE_MOVED`) and held to "not
  approved"; once this feature is the baseline the row matches again and the entry is inert.
- **Fixture lists.** Four tests copy `hooks/` file by file and now copy `simple_line.py`
  too: `hook-orchestrator-role.sh`, `shared-rules.sh`, `hook-brief-header.sh`,
  `self-settings.sh`, and `hook-cloud-profile.sh`'s `HOOK_FILES`.

## Narrowing: how it was checked

A scratch comparison (not committed) loaded `origin/main`'s hook and this one in one
process and put 150,000 structured lines per seed to both `command_allowed`s (programs,
quoted pieces with hostile contents, separators, redirect tails, planted links; bash's
answer held constant). Seed 7: 19,707 approved by both, 9,636 by main only, 1,884 by the
branch only. Every one of the 1,884 is a line main refused through `fails_closed` (833), a
`<` or `>` inside double quotes (715) or a quoted operator word (664), confirmed by asking
main's hook again with only that refusal switched off. None unexplained, on three seeds.
That alphabet rarely put a path inside a quoted brace group, and the single-quoted group
of the brace deviation below was found by hand, not by it. With such contents added
(`{a,/etc/hosts}`, `{-o,x}`, `{x,~}`, …) and the fix in, 200,000 more lines: 1,473 by the
branch only, the same three explanations, none unexplained.

## Deviations

- `[decide]` **`echo a \> b` moves from a prompt to sent back.** Its repair, `echo a '>'
  b`, is one of the newly approvable kinds, so the backslash reason fires on a line main
  did not approve. It narrows nothing and approves nothing, but it is a prompt that became
  a deny outside §6's list. Keeping it a prompt would need the hook to know what main's
  reader refused. The row sits in `GRAMMAR_REWRITE` with a comment.
- `[note]` **The third newly approvable kind is read as "a line `fails_closed` refused"**,
  not only `git log --grep case -1`: `grep -n '<<' src/a.py`, `echo '$(git push origin
  main)'`, `git log --grep '$(x)' -1`, ``git log -1 --format='`x`'``, `git log --grep '<<'
  -1` are approved, each a quoted literal. §8 takes `fails_closed` off the approval path
  whole, and the reader places each of these in the grammar.
- `[decide]` **The brace expansion is still reachable from the approval, as a refusal
  only** (`literal_braces_allowed`). Item 1 says the expansion leaves the approval path.
  It no longer reads the line or approves anything: no unquoted brace reaches it. But main
  judged a wholly single-quoted brace word twice, as the literal and as its expansion, and
  refused `cat '{a,/etc/passwd}'` on the second. Dropping that pass approves such a line,
  which is none of the three kinds, so "narrowing only" won and the pass is kept: after
  the per-command rules pass the literal, a command whose values hold a brace must also
  pass with the values expanded (`expanded_argv`). The line it refuses is harmless to
  approve (the shell passes the literal, and the literal was judged); removing the pass is
  a one-function deletion if the owner prefers item 1's letter. Rows in `WRITTEN_PROMPT`.
- `[note]` **A pattern argument to an approved entry point must match inside the root**
  like any other pattern; main's glob skipped hidden names and absolute patterns.

## Rows that changed verdict

`self/tests/allow-repo-commands.sh`:

| From | To | Rows |
|---|---|---|
| `ALLOW` (approved) | `GRAMMAR_REWRITE` | 2: `ls src # list it`, `cat [R]EADME.md` |
| `BRACE_ALLOW` (approved) | `GRAMMAR_REWRITE` | 9: all but `grep '{a,b}' src/a.py` |
| `NOT_DENIED` (ALLOW) | `GRAMMAR_REWRITE` | 1: `cd <root>/src;` |
| `GIT_NOT_DENIED` (ALLOW) | `GRAMMAR_REWRITE` | 1: `ls src # git rebase main` (its reason asserted to carry no git words) |
| `OPAQUE_NOT_DENIED` (prompt) | `NEWLY_APPROVABLE` | 1: `grep -n '<<' src/a.py` |
| `PROMPT` | `NEWLY_APPROVABLE` | 1: `ls '>' out` |
| `AUTHORING_NOT_DENIED` (prompt) | `NEWLY_APPROVABLE` | 2: `echo "a > b"`, `grep '>' README.md` |
| `AUTHORING_NOT_DENIED` (prompt) | `GRAMMAR_REWRITE` | 1: `echo a \> b` (the `[decide]` above) |

The first two lines are §6's eleven. The next two are approvals outside the seven tables
that hold a §1 shape (a stray `;`, a comment). No row was deleted.

`self/tests/hook-cloud-profile.sh`, table `T`, both profiles:

| From | To | Rows |
|---|---|---|
| prompt | approved | 5: `echo '$(git push origin main)'`, `git log --grep '$(x)' -1`, `git log --grep case -1`, ``git log -1 --format='`x`'``, `git log --grep '<<' -1` |
| approved | sent back | 2: `git log --oneline -3 a#b`, `git status {a,b}` |

`self/tests/hook-orchestrator-role.sh`, `REGRESSION_SET`: 1, `ls {a,b}`, approved to sent
back.

`self/tests/hook-escalation.sh`, `hook-quote-oracle.sh`, `hook-wiring.sh`,
`policy-table.sh`: no row changed.

## Not built

- Nothing owned is left unbuilt. `BACKLOG.md` is untouched: the entries this design
  removes are removed by `hook-allowlist-deny`, by name.
- `ORCHESTRATOR_MAX_LINE_CHARS` and the reader's `MAX_LINE_CHARS` are still two constants
  (see the README's "Deliberately excluded").
