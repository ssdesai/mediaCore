# Notes: hook-simple-reader

## Rulings

- **The feature is the design's first build feature, and only that.** The queue item reads
  "hook allowlist build (§8; remove 3 planted-link approvals)", and §8 builds it as three
  features in a fixed order. The three approvals go in the second (`hook-allowlist-approval`),
  which cannot exist before the reader. Asked whether to combine them, the owner
  chose "Three features, as designed" (decision card, 2026-11-23).
- **The reader is written fresh, not promoted from the prototype**, as the prototype's README
  says it must be. It differs from the prototype where the grammar's text or a shell does.
- **`refusal(text)` beside `simple_line(text)`.** §8 asks for the grammar "as one function";
  `read(text)` is that function, and the two are its two answers (the commands, or the
  condition). The second feature's denials name the rewrite by condition, and the table of
  item 3 needs "the condition that refuses it" to be something a test can compare.
- **What a word carries.** `Word { value, wild, heredoc }`: `wild` holds the indexes of the
  unquoted `*` and `?`, because `ls '*'*` is the literal `*` followed by a pattern and the
  confinement check of the second feature has to tell them apart. An index list says it
  without a second escaped spelling of the word.
- **The length cap is the reader's own constant**, `MAX_LINE_CHARS = 20000`, equal to the
  hook's `ORCHESTRATOR_MAX_LINE_CHARS`. The hook is not touched in this feature, so the two
  are not yet one; the feature that points the hook at the reader makes them one.
- **zsh was installed in the build container** (`apt-get install zsh`, zsh 5.9) so the
  harness ran under both shells. The design's prototype ran under bash only. Four of the
  refusals below were found by that run or confirmed by it.

## Refusals beyond the words of §1

Each is a narrowing: a line §1's text might be read to admit that the reader places outside.
The design's own rule for this is §4's ("never a pattern in a command's first word" entered
§1 the same way). Evidence is from bash 5.2.21 and zsh 5.9 in this container, each line run
with `p0` a logging function.

- **A first word `-` or `noglob`** (`RESERVED_WORD`). zsh precommand modifiers: `- p0 a` runs
  `p0 a` in zsh and is an error in bash; `noglob p0 *` runs `p0` with the literal `*` in zsh
  and `noglob` in bash. §1 lists zsh's `nocorrect`, which is the same kind of word. `command`,
  `exec` and `builtin` stay in the grammar: the design's §3 rule 2 reads `command git …`.
- **A first word holding a bare `=` that is no `NAME=`** (`ASSIGNMENT_SHAPE`). `a+=b p0` runs
  `p0` in both shells (an appending assignment), and `1=b p0` runs `p0` in zsh (an assignment
  to `$1`) while bash looks for a program `1=b`. §1 defines an assignment as `NAME=` and is
  silent on these. The rule refuses any bare `=` before the first quote of a word in
  assignment position unless the word opens `NAME=`.
- **An `=` that opens a word after empty quotes** (`EQUALS_START`). `''=ls` ran `ls` in zsh:
  the `=name` expansion sees the word after quote removal. §1 says "`=` may not start a
  word"; the reader takes "start" as "nothing but empty quotes before it".
- **A redirect before the command's first word** (`REDIRECT_PLACE`). The grammar's
  `command` production puts redirects after the first word; the prototype admitted
  `>f ls`. The reader follows the production.
- **A `<`, `>`, `&`, `|` or `(` glued to a redirect operator** is `REDIRECT_FORM` rather than
  the character's own condition, so `ls >&2` and `cat <(ls)` are told "another redirect
  form". The line is outside either way.

## One place the reader admits what the prototype refused

- **A pattern character in an assignment's value is a literal** (`X=*.py ls`). §1 forbids a
  pattern in "a command's first word or a redirect's target" and defines an assignment as
  `NAME=` followed by pieces. Neither shell expands it (`V=* p0` leaves `V` as `*` in both;
  corpus B builds such lines and the harness compares `V`). The prototype refused it, so the
  design's count of 5,489 grammar lines is not this reader's. An environment prefix is never
  approvable (§1, "Two tiers"), so no approval follows from it.

## The harness

- **Only lines the reader places in the grammar are run.** Checks 1 and 2 ask nothing of a
  line outside it; check 4, which does, arrives with the third feature and will run them.
- **A pattern word is compared by what it can stand for**: itself (bash with no match), or
  one or more names it matches. The prototype compared words exactly, which a line such as
  `p0 >a ; p0 *` fails for a correct reader.
- **Each log record carries its line's number, and the driver ends only when every process
  it started has exited** (descriptor 9, read by a `cat`). zsh leaves a pipeline's earlier
  members running when a later one fails to expand, and their records arrived during the
  next line. A `wait` after the `eval` deadlocked instead under zsh's multios (`p0 &>a 1>>b |
  cd`), where the waiting shell holds the pipe its own helper reads.
- **A logged word's line breaks are swapped for a control character before the write.**
  bash's `printf` flushes at a line break, so a record holding one was two writes, and two
  members of a pipeline interleaved.
- **The syntax check is each shell's own `-n`, one process a line, on a thread pool.** About
  16,000 lines a shell; the whole test is about 45 seconds here with four workers.
- **`V=` is the one assignment the functions log.** `W_1=` exercises a second name and is
  compared only through the reading.

## Open, for the features that follow

- **bash 3.2 has not run the harness.** The driver avoids `mapfile` and `$'…'` for it. The
  owner's Mac gate is its first run (design §7, decision 6).
- **The session's shell options are outside the guarantee** (design §2): `setopt
  extendedglob` makes `a~b` and `^x`-shaped words patterns in zsh, `globassign` expands an
  assignment's pattern, `rcquotes` rereads `''`. The harness runs `zsh -f`.
- **zsh's multios**: `p0 >a | b` sends `p0`'s output to both the file and the pipe in zsh and
  to the file alone in bash. The commands, words and redirect targets are the same, which is
  what G2 promises; what flows through an approved pipe is not something the reader states.

## Round 2 (review 01 escalated two items)

- **An unquoted `=` in an assignment's value is refused** (`ASSIGNMENT_VALUE_EQUALS`), the
  review's simplest safe rule. zsh expands `=name` at the value's start and after each `:`:
  `V==ls p0` gives `V=/usr/bin/ls` and `V=a:=ls p0` gives `V=a:/usr/bin/ls` under `zsh -f`,
  where bash keeps both literal. A quoted `=` stays a literal in both (`X='=ls'`). An
  environment prefix is never approvable, so nothing approvable is lost. This is a fifth
  refusal beyond the words of §1.
- **Check 1 now asks that every command a line owes was invoked.** Round 1 passed any line on
  which the shell ran nothing, so zsh's "`=ls` not found" (the sandbox's `PATH` names
  nothing) aborted the command and the line passed. The stubs always succeed, so a command
  runs unless a `||` skips its pipeline. Excused: a program that is no stub, a pattern (zsh's
  NOMATCH aborts legitimately), an input redirect, a target no shell can open.
- **The separators come from outside the reader.** `Command` carries no separator (the design
  names words, redirects and the environment prefix), so the harness takes them from corpus
  B's builder, and for corpus A from the text itself when the line holds no quote. A corpus
  A line with a quote owes its first command only.
- **Shown to bite:** with the new refusal switched off and the builder emitting `=` in values
  again, the new assertion fails three corpus B lines under zsh and none under bash; two
  rows of `KNOWN_DISAGREEMENTS` hold it in every run.
