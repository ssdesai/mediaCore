# Notes: hook-allowlist-deny

Tags: `[note]` a ruling within the brief and the design; `[decide]` a deviation from one of
them, for the coordinator to accept or send back.

## Rulings

- `[note]` **`main()` reads the line once.** `commands = read_line(command)`
  (`simple_line.simple_line`, `None` outside the grammar or with no reader module). The
  order: the orchestrator rule; then, on the reader's commands, the build-script deny of a
  checkout whose ledger cannot be read, the chained `cd` (`chains_chdir`) and the git table
  (`git_denial`); then, with `commands is None`, `outside_grammar_git_reason`; then the
  verdict layer and the escalation, unchanged in order.
- `[note]` **"Names git"** (`names_git`): the word `git` (no letter, digit or `_` on either
  side) in the raw text with its quote and backslash characters and its line continuations
  deleted, so `g""it`, `g\it` and `gi\⏎t` name it. A path such as `/usr/bin/git` names it;
  `gits`, `legit` and `git's` do not.
- `[note]` **The outside-grammar git deny neither bumps nor clears the escalation count**
  (`self/tests/hook-escalation.sh` 10e). It is not a command the hook read, so it does not
  clear; it must not decay, so it does not count. Its reason
  (`GIT_OUTSIDE_GRAMMAR_DENY_TEMPLATE`) carries the reader's own name for the condition and
  the word it stopped at, the four rewrites, and nothing of the lifecycle's. A read-only git
  command outside the grammar is denied with the rest, as the design says.
- `[note]` **A pattern location is the git deny in both profiles**, read-only subcommand or
  not: `git -C se?f status` is denied (`git_location_is_pattern`, reason
  `GIT_UNREADABLE_ARGS`'s), since which repository the command runs in is whatever the
  pattern matches. A wild subcommand word is the same. A quoted pattern is a literal and
  keeps its prompt. Seven rows of `SWEEP_PROMPT` moved from a prompt to this deny.
- `[note]` **The two spellings.** An abbreviation is any prefix of at least
  `GIT_LONG_PREFIX_MIN` (3) characters of a mutating long option of `push`, `reset` and
  `branch`; git takes a prefix only when unique, which the hook does not know, so an
  ambiguous one git would refuse is denied too. A cluster is read on `checkout` (`b`, `B`)
  and `switch` (`c`, `C`), as `-fu` already was on `push`.
- `[note]` **Every word that is `git` starts a git command**, so `echo git push --force
  origin x` is denied: the design's stated cost, pinned in `GIT_GRAMMAR_DENY`.
- `[note]` **The unreadable-ledger path** refuses outright a line outside the grammar and,
  as before, a raw command holding one of `UNREADABLE_LEDGER_MARKERS` (so the heredoc word,
  which is in the grammar, stays refused there). In the grammar the build-script judge
  reads the reader's commands (`invokes_build_script`).
- `[note]` **With no `simple_line.py` beside the hook, every line is outside the grammar**:
  a line that names git is denied, and `cd X && ls` is no longer denied (it prompts). The
  NOREADER rows of `self/tests/hook-cloud-profile.sh` changed to say so.
- `[note]` **One raw-text guard is left in the verdict layer**: a line holding a heredoc
  operator is judged on the heredoc shapes alone. The comment guard went with
  `never_judged`, so a line with a `#` is sent back where it prompted (the rows are in
  "Other rows" below), and a rewrite can name a `cd` that sits in a comment
  (`self/BACKLOG.md`, "A rewrite reason can name a command neither shell runs").
  `does_not_tokenize` is the reader's own answer: the line stopped at a quote left open.
- `[note]` **The orchestrator allowlist** (`orchestrator_read`): the reader's commands, with
  the allowlist's narrower conditions on top (no assignment, no pattern, no backslash in
  double quotes, redirects `2>&1` and an output to a bare `/dev/null` only, one heredoc
  word at most, `ORCHESTRATOR_MAX_HEREDOC_WORDS`). A scratch differential of the old and
  the new allowlist over 51,000 generated lines found no line the new one admits and the
  old refused other than equivalent spellings (a harmless redirect glued to a separator;
  the heredoc word followed by a blank or a harmless redirect) and the one widening the
  test then caught and the cap closed (two heredoc words on `gh pr create`). Narrowed:
  non-ASCII and control characters outside quotes, `!`, a word starting with `=`, a `^` or
  `~` not after a word character, a trailing line break.
  `ORCHESTRATOR_MAX_LINE_CHARS` is the reader's `MAX_LINE_CHARS`.
- `[note]` **Round 2: a harmless redirect ends at a blank, and the heredoc word ends the
  line** (the security audit's two blocking findings, `escalations/01-audit-opus.md`). The
  two "equivalent spellings" the ruling above names were lines `main`'s allowlist denied,
  so they are denied again. `orchestrator_read` refuses a line where a redirect it takes
  (`2>&1`, the `/dev/null` of an output) is followed by anything but a blank or the end of
  the line (`ls 2>&1;ls`, `ls >/dev/null|cat`), and a line where the heredoc word is not
  the last thing on it (a blank, a tab, a redirect, a separator, another option:
  `gh pr create --body "$(…)" --title t` too, which `main` denied). Both read the reader's
  own offsets: `Word` and `Redirect` each gained `end`, the index in the text just past
  the item (`hooks/simple_line.py`; nothing else of the reader changed, and no caller
  reads a tuple by position). Checked by driving this hook and `origin/main`'s over 65
  lines in an orchestrator fixture: every spelling `main` admitted with a blank after the
  redirect (`ls >/dev/null ; ls`, `ls 2>&1 | cat`, `ls 2>&1 &&ls`, `ls 2>&1⇥|cat`, a
  trailing blank) keeps its verdict, as do the heredoc commit alone and after other
  commands (`ls && git commit -m "$(…)"`); no line is more permissive than on round 1's
  head. Rows: `self/tests/hook-orchestrator-role.sh` H31. The record move reads through
  the same function, so `git mv SRC DST 2>&1;` stays refused there. Only an orchestrator
  session's verdicts change; `approvable` and the deny side do not read `end`.
- `[note]` **`bash_refuses` is kept** and asked only before an approval (G3). No deny asks
  bash any more.
- `[note]` **The reader changed in comments only** (`hooks/simple_line.py`, 397 to 398
  lines). Its `OTHER_CHARACTER` condition is a fallback no line reaches: the test's "every
  condition has its row" excludes it by name (`CONDITIONS_NO_LINE_REACHES`).
- `[note]` **Check 4 of the differential** runs corpus C only (corpus A's lines that name
  git end the shell driver: `self/BACKLOG.md`) and answers the hook's `orchestrator_record`
  itself, because a session id in the payload made that lookup a git subprocess per call
  and the check took over ten minutes; it takes seconds.
- `[note]` **Retired in-process checks.** `self/tests/hook-cloud-profile.sh` H1, H2, H8, H12,
  H13, H16 to H19 and the deny half of H20 called the deleted readers directly. Their 165
  input lines are kept as `RETIRED_READER_LINES`, each pinned end to end at the verdict
  `main()` gives it. `self/tests/hook-quote-oracle.sh` is deleted with `never_judged`.
- `[note]` **`hooks/README.md`**: "The contract" replaces "The three outcomes" as the
  section heading (the outcomes table is kept under it) and the 420 lines on the old
  readers; passages elsewhere that stated a guarantee were rewritten as descriptions.
  "Held by" cells keep to names `self/tests/hook-readme-contract.sh` can look up.
- `[note]` **Commit attribution.** The brief's trailer names one model; a later harness
  instruction in the session replaced the trailer lines, and the commits carry those.
- `[note]` **Round 3: the history is out of `self/tests/README.md`** (the owner asked;
  `review/incomplete/03-review-sonnet.md`). The entries for `allow-repo-commands.sh`,
  `hook-cloud-profile.sh`, `hook-escalation.sh`, `hook-readme-contract.sh` and
  `hook-orchestrator-role.sh` say what each test holds now and point here and to
  `../hook-audit-gaps/NOTES.md` for the rounds; the header comment of
  `hook-cloud-profile.sh` likewise (comment lines only), and the backlog entry is removed.
  The old check numbers are named in neither: two live checks of `hook-cloud-profile.sh`
  still print under `H12-H19.` and `H13.`, labels that are code and were left alone.

## Deviations

- `[decide]` **More orchestrator rows left the allowlist than the one the design names.**
  The design names `git push -u origin "$(git branch --show-current)"`. The reader also
  does not hold a heredoc under a double-quoted delimiter, so `git commit -m "$(cat
  <<"EOF"⏎record wave⏎EOF⏎)"` (SANCTIONED) and the same spelling in `ROUND3_ADMITTED` are
  refused now, with `ls −la`, `ls ‐la` (a non-ASCII dash outside quotes) and `ls a!b`.
  Each is the allowlist denial; none is approved. The alternative, a second reader for the
  allowlist, is what rule 1 removes.
- `[decide]` **H20's `BASELINE_MOVED` holds three lines, not the one the brief names.** The
  brief: only the branch-substitution push. Also there: `ls {a,b}` (already there on the
  base) and `X=1; echo $X`, whose own-assignment deny went (design §7, decision 2) and
  which is the variable rewrite now. H20 compares the full output with the base hook's,
  and the reason text differs.
- `[decide]` **Some rows moved from a deny to a prompt.** The brief: "no row moves toward
  approval". None is approved, and none that names git moved this way. But rule 4 gives a
  line outside the grammar that names no git "the verdict layer and otherwise nothing
  printed", so fourteen rows of `allow-repo-commands.sh` that the chained-cd, the
  own-assignment or the does-not-tokenize deny answered print nothing now (five of the 23,
  one of the 15, eight of `TORN_READING_DENY`; the tables below), and ten cells of
  `hook-cloud-profile.sh`'s T. This is the design's §6 "38" as designed; it is listed here
  because the brief's sentence can be read to forbid it.
- `[decide]` **The counts.** The design's 34 is 11 + 12 + 6 + 5 + 0; the tables on the base
  hold 10 + 12 + 6 + 5 that name git outside the grammar, and the 34th is `ls src # git
  rebase main` from `GRAMMAR_REWRITE`. `TORN_READING_DENY`'s rows name no git, so they are
  not rows of `GIT_OUTSIDE_GRAMMAR_DENY` (the design's G6 cell lists that table); they are
  pinned in `OTHER_OUTSIDE_GRAMMAR_MOVED`.
- `[decide]` **The replay fixture changed** (`self/tests/fixtures/hook-replay-2026-09-18.json`):
  the record `R=repo; ls $R/src` is `REWRITE` with "Inline the literal", where it was
  `DENY` with "inline". Same decision to the caller, a different deny.
- `[decide]` **`self/tests/README.md` was not rewritten whole.** The entries of the changed
  tests open with what holds now and say which of the history below is retired; the
  history itself is still there (`self/BACKLOG.md`). Round 3 removed it (the note above).

## Rows that changed verdict

### The 34: git rows outside the grammar that are the outside-grammar deny now

Each is a row of `GIT_OUTSIDE_GRAMMAR_DENY` (written as JSON strings; `<root>` is the fixture root). 33 from the four tables as they stand on the base (10, 12, 6, 5; the design counted 11, 12, 6, 5) and one from `GRAMMAR_REWRITE`:

From `GIT_NOT_DENIED` (10):

```
"cat <<'EOF'\ngit push --force\nEOF"
"cat a#<<EOF\ngit stash\nEOF"
"cat <<'EOF'\ngit rebase 'main\nEOF"
"git status # it's"
"git log --oneline -3 # '"
"git commit -m \"$(cat <<-'EOF'\n\tmsg\n\tEOF\n)\""
"cat <<'EOF'\nEO\\\nF\ngit push -f origin y\nEOF"
"cat <<'EOF'\nx\nEO\\\nF\ngit push -f origin y\nEOF"
"cat <<\\EOF\nx\nEO\\\nF\ngit push -f origin y\nEOF"
"cat <<EOF\nx\nEO\\\\\nF\ngit push -f origin y\nEOF"
```

From `TORN_READING_NOT_DENIED` (12):

```
"git commit -m \"$(cat <<EOF\nan odd \" here\nEOF\n)\""
"git commit -m \"$(cat <<EOF\nsay \"it's\" ok\nEOF\n)\""
"git commit -m \"$(cat <<EOF\nmsg\nEOF\n)\" # it's done"
"git status # it's"
"git commit -m \"$(cat <<\"EOF\"\nit's an odd \" here\nEOF\n)\""
"git commit -m \"$(cat <<EOF\nit's \"quoted\" and `ticked`\nEOF\n)\""
"git commit -m \"$(cat <<-EOF\n\tit's \"here\"\n\tEOF\n)\""
"git commit -m \"$(cat <<-'EOF'\n\tan odd \" here\n\tEOF\n)\""
"git status # it's"
"git log --oneline -3 # '"
"cat <<'EOF'\ngit rebase 'main\nEOF"
"git commit -m $'it\\'s'"
```

From `BASH_PARSED_PROMPT` (6):

```
"git commit -m \"$(echo \"it's #1\")\""
"git push -f origin y\necho \"$(echo \"it's #\")\""
"git commit -m $'it\\'s'"
"git push -f origin y\necho $'\\''"
"echo $'\\'' && git push -f origin y"
"echo $'it\\'s' ; git push --force origin x"
```

From `BASH_PARSED_QUOTE_DENY` (5):

```
"git commit -m \"$(echo \"it's\")\""
"git commit -m \"$(printf \"%s\" \"don't\")\""
"git commit -m \"`echo \"it's\"`\""
"git commit -m \"${x:-\"it's\"}\""
"git log --grep \"$(echo \"it's\")\" -1"
```

From `GRAMMAR_REWRITE` (1): `ls src # git rebase main`.

Four more rows that name git took the same deny, found when the file went green: from `GRAMMAR_REWRITE`, `git status # read only` and `git diff HEAD -- {src,tests}` (each was the rewrite deny, which decays); from `SWEEP_PROMPT`, `git -C plans/evi[l] status` (a prompt); from `LINE_BREAK_REWRITE`, `git commit -m "a⏎b"⏎ls` (the line-break rewrite; `echo "a⏎b"⏎ls` stands in its place there).

### The 38: rows outside the grammar that name no git

The 23 of `DENY` (the chained `cd`), now `CHAINED_CD_OUTSIDE_GRAMMAR`. Each was the chained-cd deny, which does not decay. (In the tables below a backtick inside a line is written ˋ.)

| Line | Now | Reason carries |
|---|---|---|
| `cd <root> & ls` | prompt | nothing printed |
| `cd <root>\nls` | DENY | "one call per line" |
| `cd <root>\n.venv/bin/python -c \"import os\nprint(1)\"` | DENY | "scratchpad", "Write", "by name", "Read", "Grep", "inline" |
| `(cd /etc && cat passwd)` | prompt | nothing printed |
| `(cd <root> && ls) && ls` | DENY | "approved", "run alone" |
| `cd <root> && echo $(pwd)` | DENY | "approved", "run alone" |
| `x=$(pwd) && cd <root>` | DENY | "approved", "run alone" |
| `echo $(cd <root> && pwd) && cd <root>` | DENY | "approved", "run alone" |
| `echo $(ls) cd && cd <root>` | DENY | "approved", "run alone" |
| `cd <root>/src && cat a.py # read it` | DENY | "approved", "run alone" |
| `cd <root> && ls # it's` | DENY | "approved", "run alone" |
| `ls;<<EOF cat\nx\nEOF\ncd <root> && ls` | DENY | "scratchpad", "Write", "by name", "Read", "Grep", "inline" |
| `cat <<EOF\nx\nEOF\ncd <root> && ls` | prompt | nothing printed |
| `ls&&<<EOF cat\nx\nEOF\ncd <root>; ls` | DENY | "scratchpad", "Write", "by name", "Read", "Grep", "inline" |
| `cat <<EOF\nx\nEO\\\nF\ncd <root> && ls\nEOF` | prompt | nothing printed |
| `cat <<EOF\nx\nEO\\\nF\ncd /tmp && ls\nEOF` | prompt | nothing printed |
| `cd <root> && cat $HOME/x` | DENY | "Inline the literal" |
| `cd /tmp && ls ~` | DENY | "absolute path" |
| `cd <root> && grep -n \\# README.md` | DENY | "approved", "run alone" |
| `cd <root> && grep $'#' README.md` | DENY | "approved", "run alone" |
| `cd <root> && grep \\$'#' README.md` | DENY | "approved", "run alone" |
| `cd <root> && grep $$'#' README.md` | DENY | "Inline the literal" |
| `cd <root> && grep $'a\\\\' README.md` | DENY | "approved", "run alone" |

The 15 of `ASSIGN_DENY` (the own-assignment deny, which did not decay), now `ASSIGN_OUTSIDE_GRAMMAR`:

| Line | Now | Reason carries |
|---|---|---|
| `X=/p; cat $X/f` | DENY | "Inline the literal" |
| `X=/p; cat ${X}/f` | DENY | "Inline the literal" |
| `export X=/p; ls $X` | DENY | "Inline the literal" |
| `X=/p && cat $X/f` | DENY | "Inline the literal" |
| `DIR=/tmp; sed -n 1p $DIR/f` | DENY | "Inline the literal" |
| `X=/p \| cat $X` | DENY | "Inline the literal" |
| `R=<root>; ls $R/src` | DENY | "Inline the literal" |
| `R=<root>\nls $R/src` | DENY | "one call per line" |
| `R=<root>; sed -n 1,5p $R/README.md; grep -n x $R/src/a.py` | DENY | "Inline the literal" |
| `export R=<root>; cat ${R}/README.md` | DENY | "Inline the literal" |
| `X=\"$(pwd)\"; cat $X/f` | DENY | "Inline the literal" |
| `X=\"ˋpwdˋ\"; cat $X/f` | DENY | "Inline the literal" |
| `X=\"a$(pwd)\"; cat $X/f` | DENY | "Inline the literal" |
| `a=(x)#b; X=/p; cat $X/f` | DENY | "Inline the literal" |
| `cat <<EOF\nEO\\\nF\nX=/p; cat $X/f\nEOF` | prompt | nothing printed |

### Other rows of `allow-repo-commands.sh` whose verdict changed

`OTHER_OUTSIDE_GRAMMAR_MOVED`: seven of `CHAINED_NOT_APPROVED`, three of `NOT_DENIED`, one each of `ASSIGN_NOT_DENIED`, `UNREADABLE_NOT_DENIED`, `PROMPT` and `BASH_PARSED_PROMPT`, four of `TORN_READING_NOT_DENIED`, two of `AUTHORING_NOT_DENIED` (all prompts before, rewrite denies now), one of `AUTHORING_BEHIND_SHAPE_DENIES` (the own-assignment deny before), and the nine of `TORN_READING_DENY` (the does-not-tokenize deny before):

| Line | Now | Reason carries |
|---|---|---|
| `cd <root> && ls a#b` | DENY | "approved", "run alone" |
| `cd <root>/src && cat a#.py` | DENY | "approved", "run alone" |
| `ls # && cd <root>` | DENY | "approved", "run alone" |
| `cd <root> && grep $'\\'#' README.md` | DENY | "approved", "run alone" |
| `cd <root> && grep $$$'\\'#' README.md` | DENY | "Inline the literal" |
| `cd <root> && grep $'it\\'s' README.md` | DENY | "approved", "run alone" |
| `ls $$'a\\' ' # '; cd <root>` | DENY | "Inline the literal" |
| `ls $'\\'' # '; cd src` | DENY | "cd <absolute path>" |
| `echo $'\\'' # x' && cd src` | DENY | "cd <absolute path>" |
| `ls $$'a\\' # b'; cd src` | DENY | "Inline the literal" |
| `ls src # X=/p; cat $X` | DENY | "Inline the literal" |
| `grep $$'\\'#' README.md` | DENY | "Inline the literal" |
| `ls src #x\nrm -rf src` | DENY | "one call per line" |
| `ls\necho $'\\'' \"` | DENY | "one call per line" |
| `ls\necho '#` | DENY | "one call per line" |
| `cd /tmp && ls\necho '#` | DENY | "one call per line" |
| `rm -rf self '#` | DENY | "quote", "tokenize" |
| `touch x '<<` | DENY | "quote", "tokenize" |
| `echo x > f # note` | DENY | "Write tool", "Edit tool", "never see" |
| `cat > f <<'EOF' # c\nx\nEOF` | DENY | "Write tool", "Edit tool", "never see" |
| `X=/p; echo x > $X/f` | DENY | "Write tool", "Edit tool", "never see" |
| `echo \"$(cat <<EOF\nx\nEOF )\" ; cd /tmp && ls\nEOF\n)\"` | prompt | nothing printed |
| `echo \"$(cat <<EOF\nx\nEOF )\"; X=/p; cat $X/f\nEOF\n)\"` | prompt | nothing printed |
| `ls # x\ncd /tmp && ls\necho '` | DENY | "one call per line" |
| `cat <<EOF\nx\nEOF\nX=/p; cat $X/f\necho \"` | prompt | nothing printed |
| `echo \"$(cat <<''\nx\n)\" ; cd /tmp && ls\n\n)\"` | prompt | nothing printed |
| `echo \"$(cat <<E'O'F\nx\"\nEOF\n)\" ; X=/p; cat $X/f` | prompt | nothing printed |
| `echo \"$(cat <<E-F\nx\nE-F\n)\"` | prompt | nothing printed |
| `cat <<EOF\nx\nEOF\necho \"$(grep \"don't\" f)\"` | prompt | nothing printed |
| `gh pr create --title t --body \"$(cat <<'EOF'\nEOF notes\nit's fine\nEOF\n)\"` | prompt | nothing printed |

In the grammar, prompt to the git deny (rows of `GIT_GRAMMAR_DENY`): `git branch '{-a,-v}'` from `BRACE_PROMPT`, and the seven unquoted pattern locations of `SWEEP_PROMPT`:

```
"git -C plans/e?il status"
"git -C plans/e*l status"
"git -C plans -C e?il log"
"git -C plans/e?il diff --no-index a b"
"git --git-dir=plans/e?il/.git log"
"git --git-dir plans/e*/.git log"
"git --work-tree=pl?ns status"
```

### `hook-cloud-profile.sh`, the T table: 144 cells

Each line below is `profile: line: before -> now` (profile 1 is local, 2 is cloud; a line that moved in both is listed twice).

```
1: "git push origin claude/feat-x \"2\">/dev/null": prompt -> DENY
1: "git push origin claude/feat-x \\2>/dev/null": prompt -> DENY
1: "git push -u origin claude/feat-x \"2\">/dev/null": prompt -> DENY
1: "git push -o >(cat) origin HEAD:main": prompt -> DENY
1: "git push > >(cat) origin HEAD:main": prompt -> DENY
1: "git -c a.b=>(cat) push origin HEAD:main": prompt -> DENY
1: "git push --repo=<(cat) origin main": prompt -> DENY
1: "echo \"$(git push origin HEAD:main)\"": prompt -> DENY
1: "echo \"`git push origin HEAD:main`\"": prompt -> DENY
1: "echo `git push origin HEAD:main`": prompt -> DENY
1: "git $(true) push origin HEAD:main": prompt -> DENY
1: "git $(echo x) reset --hard": prompt -> DENY
1: "git $(echo reset --hard) status": prompt -> DENY
1: "git push -u origin \"$(git branch --show-current)\"": prompt -> DENY
1: "cat <<< x; git push origin other-branch": prompt -> DENY
1: "cat <<EOF\ngit push origin main\nEOF": prompt -> DENY
1: "cat <<EOF\nEOF) git stash\nEOF\nls": prompt -> DENY
1: "cat <<EOF\nx\nEOF \ngit push --force origin x\nEOF\nls": prompt -> DENY
1: "cat <<-EOF\n\tx\n \tEOF\ngit push --force origin x\n\tEOF\nls": prompt -> DENY
1: "echo 'a' #b ; git push --force origin x": prompt -> DENY
1: "echo a # `; git push --force origin x`": prompt -> DENY
1: "cat <<EOF\nx\nEOF )\ngit push --force origin x\nEOF\nls": prompt -> DENY
1: "cat <<EOF\nx\nEOFS)\ngit push --force origin x\nEOF\nls": prompt -> DENY
1: "ls src # then; git push --force origin y": prompt -> DENY
1: "cat <<EOF\nx\nEO\\\nF\ncd /tmp && ls\nEOF": DENY -> prompt
1: "cat <<'EOF'\nEO\\\nF\ngit push -f origin y\nEOF": prompt -> DENY
1: "cat <<'EOF'\nx\nEO\\\nF\ngit push -f origin y\nEOF": prompt -> DENY
1: "cat <<EOF\nx\nEO\\\\\nF\ngit push -f origin y\nEOF": prompt -> DENY
1: "echo \"$(cat <<EOF\nx\nEOF )\" ; cd /tmp && ls\nEOF\n)\"": DENY -> prompt
1: "echo \"$(cat <<EOF\nx\nEOF )\"; X=/p; cat $X/f\nEOF\n)\"": DENY -> prompt
1: "git commit -m \"$(cat <<EOF\nan odd \" here\nEOF\n)\"": prompt -> DENY
1: "echo \"$(cat <<''\nx\n)\" ; cd /tmp && ls\n\n)\"": DENY -> prompt
1: "cat <<EOF\nx\nEOF\necho \"$(grep \"don't\" f)\"": DENY -> prompt
1: "git commit -m \"$(cat <<\"EOF\"\nit's an odd \" here\nEOF\n)\"": prompt -> DENY
1: "git commit -m \"$(cat <<-EOF\n\tit's \"here\"\n\tEOF\n)\"": prompt -> DENY
1: "git commit -m \"$(cat <<-'EOF'\n\tan odd \" here\n\tEOF\n)\"": prompt -> DENY
1: "ls\necho '#": prompt -> DENY
1: "touch x '<<": prompt -> DENY
1: "git status # it's": prompt -> DENY
1: "cat <<'EOF'\ngit rebase 'main\nEOF": prompt -> DENY
1: "git commit -m $'it\\'s'": prompt -> DENY
1: "git commit -m \"$(echo \"it's #1\")\"": prompt -> DENY
1: "git push -f origin y\necho $'\\''": prompt -> DENY
1: "ls\necho $'\\'' \"": prompt -> DENY
1: "git stash {list,show}": prompt -> DENY
1: "git log -1 {a..c}": prompt -> DENY
1: "echo \"$(! case x in x) 2>&1 git push origin main;; esac)\"": prompt -> DENY
1: "echo \"$(case x in x|esac) 2>&1 git push origin main;; esac)\"": prompt -> DENY
1: "echo \"$(! case x in x) >&2 git push origin main;; esac)\"": prompt -> DENY
1: "echo \"$(! case x in x) 2>&1 git stash;; esac)\"": prompt -> DENY
1: "echo \"$(! case x in x) 2>&1 git push origin HEAD:other;; esac)\"": prompt -> DENY
1: "echo $(case x in x) git push origin HEAD:other;; esac)": prompt -> DENY
1: "echo $(case x in x) git switch main;; esac)": prompt -> DENY
1: "echo \"$(case x in x) git push origin main;; esac)\"": prompt -> DENY
1: "echo \"`case x in x) git push origin main;; esac`\"": prompt -> DENY
1: "echo \"x$(case x in x) git push origin main;; esac)y\"": prompt -> DENY
1: "echo \"$(case x in x) git reset --hard HEAD~1;; esac)\"": prompt -> DENY
1: "echo \"$(case x in x) git push origin HEAD:other;; esac)\"": prompt -> DENY
1: "echo \"$(case x in x) git stash;; esac)\"": prompt -> DENY
1: "X=\"$(case x in x) git push origin main;; esac)\"": prompt -> DENY
1: "echo $(case x in x) echo \"$(case y in y) git push origin main;; esac)\";; esac)": prompt -> DENY
1: "echo \"$(if true; then case x in x) git push origin main;; esac; fi)\"": prompt -> DENY
1: "echo \"$(! case x in x) git push origin main;; esac)\"": prompt -> DENY
1: "echo \"$(time case x in x) git push origin main;; esac)\"": prompt -> DENY
1: "echo \"$(while case x in x) false;; esac; do :; done; git push origin main)\"": prompt -> DENY
1: "echo $(echo \"$(! case x in x) git push origin main;; esac)\")": prompt -> DENY
1: "echo \"$(case x in x|esac) git push origin main;; esac)\"": prompt -> DENY
1: "echo \"`case x in x|esac) git push origin main;; esac`\"": prompt -> DENY
1: "echo \"$(! case x in x) git push origin 'main';; esac)\"": prompt -> DENY
1: "echo \"$(! case x in x) g\\it push origin main;; esac)\"": prompt -> DENY
1: "echo \"`! case x in x) git push origin 'main';; esac`\"": prompt -> DENY
1: "echo \"$(case x in x) true;; esac)\" git status": prompt -> DENY
1: "grep -n \"case $(x) git push origin main\" README.md": prompt -> DENY
1: "echo $(true) git status": prompt -> DENY
1: "git push origin '2'>x": prompt -> DENY
1: "AGENTTOOLING_PROFILE=local git push origin main": prompt -> DENY
2: "git push -o >(cat) origin HEAD:main": prompt -> DENY
2: "git push > >(cat) origin HEAD:main": prompt -> DENY
2: "git -c a.b=>(cat) push origin HEAD:main": prompt -> DENY
2: "git push --repo=<(cat) origin main": prompt -> DENY
2: "echo \"$(git push origin HEAD:main)\"": prompt -> DENY
2: "echo \"`git push origin HEAD:main`\"": prompt -> DENY
2: "echo `git push origin HEAD:main`": prompt -> DENY
2: "git $(true) push origin HEAD:main": prompt -> DENY
2: "git $(echo x) reset --hard": prompt -> DENY
2: "git $(echo reset --hard) status": prompt -> DENY
2: "cat <<EOF\ngit push origin main\nEOF": prompt -> DENY
2: "cat <<EOF\nEOF) git stash\nEOF\nls": prompt -> DENY
2: "cat <<EOF\nx\nEOF \ngit push --force origin x\nEOF\nls": prompt -> DENY
2: "cat <<-EOF\n\tx\n \tEOF\ngit push --force origin x\n\tEOF\nls": prompt -> DENY
2: "echo 'a' #b ; git push --force origin x": prompt -> DENY
2: "echo a # `; git push --force origin x`": prompt -> DENY
2: "cat <<EOF\nx\nEOF )\ngit push --force origin x\nEOF\nls": prompt -> DENY
2: "cat <<EOF\nx\nEOFS)\ngit push --force origin x\nEOF\nls": prompt -> DENY
2: "ls src # then; git push --force origin y": prompt -> DENY
2: "cat <<EOF\nx\nEO\\\nF\ncd /tmp && ls\nEOF": DENY -> prompt
2: "cat <<'EOF'\nEO\\\nF\ngit push -f origin y\nEOF": prompt -> DENY
2: "cat <<'EOF'\nx\nEO\\\nF\ngit push -f origin y\nEOF": prompt -> DENY
2: "cat <<EOF\nx\nEO\\\\\nF\ngit push -f origin y\nEOF": prompt -> DENY
2: "echo \"$(cat <<EOF\nx\nEOF )\" ; cd /tmp && ls\nEOF\n)\"": DENY -> prompt
2: "echo \"$(cat <<EOF\nx\nEOF )\"; X=/p; cat $X/f\nEOF\n)\"": DENY -> prompt
2: "git commit -m \"$(cat <<EOF\nan odd \" here\nEOF\n)\"": prompt -> DENY
2: "echo \"$(cat <<''\nx\n)\" ; cd /tmp && ls\n\n)\"": DENY -> prompt
2: "cat <<EOF\nx\nEOF\necho \"$(grep \"don't\" f)\"": DENY -> prompt
2: "git commit -m \"$(cat <<\"EOF\"\nit's an odd \" here\nEOF\n)\"": prompt -> DENY
2: "git commit -m \"$(cat <<-EOF\n\tit's \"here\"\n\tEOF\n)\"": prompt -> DENY
2: "git commit -m \"$(cat <<-'EOF'\n\tan odd \" here\n\tEOF\n)\"": prompt -> DENY
2: "ls\necho '#": prompt -> DENY
2: "touch x '<<": prompt -> DENY
2: "git status # it's": prompt -> DENY
2: "cat <<'EOF'\ngit rebase 'main\nEOF": prompt -> DENY
2: "git commit -m $'it\\'s'": prompt -> DENY
2: "git commit -m \"$(echo \"it's #1\")\"": prompt -> DENY
2: "git push -f origin y\necho $'\\''": prompt -> DENY
2: "ls\necho $'\\'' \"": prompt -> DENY
2: "git stash {list,show}": prompt -> DENY
2: "git log -1 {a..c}": prompt -> DENY
2: "echo \"$(! case x in x) 2>&1 git push origin main;; esac)\"": prompt -> DENY
2: "echo \"$(case x in x|esac) 2>&1 git push origin main;; esac)\"": prompt -> DENY
2: "echo \"$(! case x in x) >&2 git push origin main;; esac)\"": prompt -> DENY
2: "echo \"$(! case x in x) 2>&1 git stash;; esac)\"": prompt -> DENY
2: "echo \"$(! case x in x) 2>&1 git push origin HEAD:other;; esac)\"": prompt -> DENY
2: "echo \"$(case x in x) git push origin main;; esac)\"": prompt -> DENY
2: "echo \"`case x in x) git push origin main;; esac`\"": prompt -> DENY
2: "echo \"x$(case x in x) git push origin main;; esac)y\"": prompt -> DENY
2: "echo \"$(case x in x) git reset --hard HEAD~1;; esac)\"": prompt -> DENY
2: "echo \"$(case x in x) git push origin HEAD:other;; esac)\"": prompt -> DENY
2: "echo \"$(case x in x) git stash;; esac)\"": prompt -> DENY
2: "X=\"$(case x in x) git push origin main;; esac)\"": prompt -> DENY
2: "echo $(case x in x) echo \"$(case y in y) git push origin main;; esac)\";; esac)": prompt -> DENY
2: "echo \"$(if true; then case x in x) git push origin main;; esac; fi)\"": prompt -> DENY
2: "echo \"$(! case x in x) git push origin main;; esac)\"": prompt -> DENY
2: "echo \"$(time case x in x) git push origin main;; esac)\"": prompt -> DENY
2: "echo \"$(while case x in x) false;; esac; do :; done; git push origin main)\"": prompt -> DENY
2: "echo $(echo \"$(! case x in x) git push origin main;; esac)\")": prompt -> DENY
2: "echo \"$(case x in x|esac) git push origin main;; esac)\"": prompt -> DENY
2: "echo \"`case x in x|esac) git push origin main;; esac`\"": prompt -> DENY
2: "echo \"$(! case x in x) git push origin 'main';; esac)\"": prompt -> DENY
2: "echo \"$(! case x in x) g\\it push origin main;; esac)\"": prompt -> DENY
2: "echo \"`! case x in x) git push origin 'main';; esac`\"": prompt -> DENY
2: "echo \"$(case x in x) true;; esac)\" git status": prompt -> DENY
2: "grep -n \"case $(x) git push origin main\" README.md": prompt -> DENY
2: "echo $(true) git status": prompt -> DENY
2: "AGENTTOOLING_PROFILE=local git push origin main": prompt -> DENY
```

### `hook-orchestrator-role.sh`

Out of `SANCTIONED` (into `DROPPED_FROM_SANCTIONED`, the allowlist denial): `git push -u
origin "$(git branch --show-current)"`, `git commit -m "$(cat <<"EOF"⏎record wave⏎EOF⏎)"`.
Out of `ROUND3_ADMITTED`: the same push, the `<<"EOF"` commit, `ls −la`, `ls ‐la`, `ls
a!b`. New, H30: the record move with a quoted `>/dev/null` or `2>&1` in it is denied
(`MOVE_QUOTED_REDIRECTS`) and with a real one approved (`MOVE_REAL_REDIRECTS`).

### `hook-escalation.sh`

Section 10: 10c's five lines that bash parses and that name git outside the grammar were
prompts and are a deny on every call; 10d holds the deny on the third call; 10e is new.
