Verdict: escalated

# Review: hook-simple-reader

## What the batch was supposed to do

This is the first of the design's three build features (`self/DESIGN-2026-11-19-hook-allowlist.md` §8). It adds `hooks/simple_line.py`, the reader for the §1 grammar, and `self/tests/hook-grammar-differential.sh`, which runs §4 checks 1 and 2 against bash and zsh. It also adds a grammar table with one row per §1 condition. No verdict changes: the hook and its existing tests stay untouched.

## Does it do it

Almost. The structure is right. The reader is stdlib only, keeps its constants named, runs nothing at import, and follows §1 condition by condition. The harness is recorded by the gate and is green under bash 5.2.21 and zsh 5.9. `hooks/allow-repo-commands.sh` and the existing files under `self/tests/` are unchanged against `origin/main`.

But one line shape inside the grammar is read differently by zsh, and the harness cannot catch it:

```
$ V==ls p0        reader: env V = '=ls'      bash: V==ls      zsh -f: V=/usr/bin/ls
$ V=a:=ls p0      reader: env V = 'a:=ls'    bash: V=a:=ls    zsh -f: V=a:/usr/bin/ls
```

zsh runs `=` expansion on an assignment's value at its start and after each `:`. It does the same for `~`, but §1 already refuses `~` there. The reader returns these values as literals, and `hooks/README.md` documents `Assignment.value` as "a literal". The plan says this is blocking: "A line the reader places in the grammar that a shell reads differently is a blocking finding."

The harness stayed green because its check 1 passes any line on which the shell ran nothing. The driver's `PATH` is `/nonexistent`, so zsh's `=name` expansion fails with "not found" and aborts the command. No invocation gets logged, and `all_read(reading, [])` returns `True`. Corpus B can build `V=a:=b …`, and those lines pass this way. The `MIN_RAN_LINES` floor only counts in aggregate, so it does not close the gap.

## Fixed in this pass

Nothing. The reader is under the audited `hooks/` path, and both findings need a design-level change. They are escalated below rather than patched here.

## Escalated to the next round

1. **The reader admits an assignment value that zsh expands** (`hooks/simple_line.py:260-265`, `end_item`'s assignment branch).
   - **Problem:** an unquoted `=` at the start of an assignment's value, or directly after an unquoted `:` in it, is expanded by zsh (`V==ls p0` gives `V=/usr/bin/ls`). The reader returns it as a literal.
   - **Fix:** refuse it, preferably under the existing `EQUALS_START` condition or a new named one.
   - **Simplest safe rule:** refuse any unquoted `=` in an assignment's value. An environment prefix is never approvable (§1, "Two tiers"), so nothing is lost.
   - **Follow-up:** add rows for `V==ls p0` and `V=a:=ls p0` to `OUTSIDE_GRAMMAR`. Stop corpus B's `Builder.word()` from emitting `=` after `:` or at the start when it builds an assignment value. Record the refusal in `NOTES.md` under "Refusals beyond the words of §1", with the zsh output above as evidence.
2. **Check 1 passes vacuously on a line where the shell ran nothing** (`self/tests/hook-grammar-differential.sh:661-664`, `all_read`; driver at 139-145).
   - **Problem:** a shell-side expansion error such as zsh's `=x not found` aborts the command, and the line still passes. That is how item 1 stayed green.
   - **Missing assertion:** when every command of the reading names a stub and its words hold no pattern, every command the separators say must run was in fact invoked. The stubs always succeed, so `&&`, `;` and `|` run the next command and `||` skips it.
   - **Pattern words:** a line with one may be excused. zsh's NOMATCH legitimately aborts it.
   - **Known-disagreement row:** add one to `KNOWN_DISAGREEMENTS` where the shell runs nothing but the reading owes an invocation, for example a line with `V==p0 p0` whose wrong reading says `V` is `=p0`. That proves the new assertion fires.

## Suggestions (not changes; under the audited `hooks/` path)

- `hooks/README.md:227` says the reader "refuses five shapes" but lists four. The fifth in `NOTES.md` is a different reason given for a line already outside, not a refusal. Say "four", or name the fifth. Item 1 adds another shape, so this line changes anyway.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — The reader | `hooks/simple_line.py` `read`/`simple_line`/`refusal`; zsh reads `V==ls p0` as `V=/usr/bin/ls` while the reader returns the literal `=ls` (escalation 1) | partial |
| 2 — The differential harness | `self/tests/hook-grammar-differential.sh`; `self/gate.sh` record + `bash -n` list; `self/tests/README.md` entry; green under bash 5.2.21 and zsh 5.9 (`self/gate-report.txt:2663-2684`); but check 1 passes a line the shell ran nothing on (escalation 2) | partial |
| 3 — The grammar table | `IN_GRAMMAR` / `OUTSIDE_GRAMMAR` in `self/tests/hook-grammar-differential.sh:183-325`, plus "every condition the reader defines has a row"; missing a row for an assignment value's `=` (escalation 1) | done |
| 4 — No verdict changes | `git diff origin/main...HEAD -- hooks/allow-repo-commands.sh self/tests/` touches only `README.md` and the new test; hook tests green in `self/gate-report.txt` | done |
| Contract: reader stdlib only, nothing at import, no file/env reads, named constants | `hooks/simple_line.py:38-140` | done |
| Contract: a line in the grammar no shell reads differently | `V==ls p0`, `V=a:=ls p0` under zsh 5.9 | not done |
| Contract: harness sandbox holds and cannot pass vacuously | No `/` in any alphabet, `HOME`=box, `PATH=/nonexistent` (`:139-145`); `KNOWN_DISAGREEMENTS` and floors exist, but a line with zero invocations passes (escalation 2) | partial |
| Contract: gate wiring (`record`, `bash -n`, `py_compile hooks`, `hook-quote-oracle.sh` still recorded) | `self/gate.sh:323,496,680`; oracle record at `:495` | done |
| Contract: READMEs and feature records | `hooks/README.md:210-242`, `self/tests/README.md`, `self/README.md`, feature `README.md`/`NOTES.md`/`CHECKPOINT.md` | done |
| Contract: `./self/gate.sh` green on head | `self/gate-report.txt` | done |

## Deviations from the brief

[note] The reader refuses four shapes beyond §1's words (a first word `-` or `noglob`, a first word with a bare `=` that is no `NAME=`, an `=` after empty quotes, a redirect before the first word), each recorded in `NOTES.md` with the bash/zsh behaviour that motivates it, as the plan allows.
[note] The reader admits a pattern character in an assignment's value as a literal, where the design's prototype refused it; both shells agree it is a literal (`NOTES.md`), and an environment prefix is never approvable.
[note] `refusal(text)` is exported beside `simple_line(text)`, both answers of the one function `read(text)`, so the table and the later denials can name the condition.
