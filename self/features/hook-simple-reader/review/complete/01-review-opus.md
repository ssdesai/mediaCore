# 01 — review: hook-simple-reader

Review of `hook-simple-reader`, written before the build from `../../OWNER_BRIEF.md` and
`self/DESIGN-2026-11-19-hook-allowlist.md` (§1, §2, §4, §8 feature 1). "No findings" is a
legitimate verdict.

## What the feature was supposed to do

The first of the design's three build features: the reader and the harness, with no verdict
changes. Four owned items (`OWNER_BRIEF.md`):

1. **The reader.** `hooks/simple_line.py` holds the grammar of the design's §1 as one
   function, `simple_line(text)`, which returns the line's commands (each its literal words,
   its redirects and its environment prefix) or nothing. It admits characters instead of
   refusing them. Its character sets are named constants, it is stdlib only, and it has its
   row in `hooks/README.md`. Every condition of §1 is a refusal: the characters, the quotes,
   the words (`=` at a word's start, `~` and `^` placement, `**`, a pattern in a first word
   or a redirect's target), the commands (no empty command, the reserved words of bash and
   zsh and the declaration commands, an assignment before the first word only), the
   canonical heredoc word and nothing near it, and the 20,000-character cap.
2. **The differential harness.** `self/tests/hook-grammar-differential.sh` runs the design's
   §4 checks 1 and 2: generated lines over a token alphabet holding every character class
   the grammar admits or refuses, plus a corpus built from the grammar's productions with
   hostile heredoc bodies; each line the reader places in the grammar is run by every bash
   and zsh found, in a sandbox where only logging functions can run; the gate fails when a
   shell invoked something the reader did not return, created a file that is no redirect
   target of the reader's, or reported a syntax error (check 1), or when the reader refuses
   a grammar-built line (check 2). It is recorded by `self/gate.sh` and listed in
   `self/tests/README.md`.
3. **The grammar table.** A table of lines in and outside the grammar, one per condition of
   §1, each outside row with the condition that refuses it.
4. **No verdict changes.** The hook's own tests are untouched and green, and `git diff` of
   `hooks/allow-repo-commands.sh` against the base is empty.

Excluded: the second and third build features (`command_allowed` reading through the reader,
the three planted-link approvals, the deny side, the README contract), the differential's
checks 3 and 4, and any wiring of the reader into the hook.

The design allows the reader to refuse more than §1 names where a shell found disagrees (§4
is how "never a pattern in a command's first word" entered §1). A refusal the build added
beyond §1's words should be recorded in the feature's `NOTES.md` with the shell behaviour
that motivates it; judge each on that evidence. The reader admitting something §1 refuses is
a finding.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- `git diff origin/main...HEAD -- hooks/allow-repo-commands.sh` is empty, and so is the diff
  of every existing file under `self/tests/` but `README.md`: no existing test changes.
- `hooks/simple_line.py` imports only the standard library, imports nothing of the hook's,
  runs nothing at import, and reads no file and no environment variable. Every character set
  and magic value is a named constant (`CONVENTIONS.md` → "Named constants").
- The reader's grammar is §1's: read the conditions one by one against the code, and try
  lines of your own against both `simple_line` and `bash` (and `zsh` when installed). A line
  the reader places in the grammar that a shell reads differently is a blocking finding.
- The harness's sandbox holds: no generated line can name a path outside its directory, and
  nothing but the logging functions runs. It must not pass vacuously: look for an assertion
  that the comparison catches a wrong reading and that the shells really ran lines.
- The harness is a `record` line in `self/gate.sh` and in the gate's `bash -n` list,
  `hooks/simple_line.py` is on the `py_compile hooks` line, and
  `self/tests/hook-quote-oracle.sh` is still recorded (the third feature retires it).
- `hooks/README.md` has the reader's row with the fields of what it returns (README Rule 1),
  `self/tests/README.md` the harness's entry, `self/README.md` names the test; the feature's
  own `README.md`, `NOTES.md` and `CHECKPOINT.md` exist.
- `./self/gate.sh` is green on the head.

## Verdict
