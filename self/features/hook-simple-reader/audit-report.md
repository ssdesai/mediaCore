Verdict: clean

# Security audit 02 — hook-simple-reader (later round)

`git log --format=%H -- self/features/hook-simple-reader/audit-report.md` printed
`2151b4bc9e4414411093b3a39bde784eb7a6c993`, so this is a LATER ROUND. The prior round's head
is `2151b4b^`. That audit was `Verdict: clean` and left no `escalations/NN-audit-*.md`
(the only escalation is `01-review-opus.md`), so there is no earlier blocking finding to
re-run.

The fix's own diff (`git diff 2151b4b^..HEAD -- hooks/README.md hooks/simple_line.py
self/gate.sh`) touches only `hooks/simple_line.py` and `hooks/README.md`. `self/gate.sh` has
not changed since the prior round. The rule in scope:

- **`ASSIGNMENT_VALUE_EQUALS`**: `read()` refuses an environment-prefix assignment
  (`NAME=…` before a command's first word) whose raw text holds more than one unquoted `=`,
  meaning any unquoted `=` in the value. This closes zsh's `=cmd` expansion at the start of the
  value and after each `:` (`V==ls` → `V=/usr/bin/ls`). It applies to the policed
  session's command line, but only once something calls the reader.

The fix only adds a `raise`. The old `elif ch == EQUALS and not value` branch fell
through to `ch not in BARE_CHARS`, and `=` is in `BARE_CHARS`, so the new
`elif ch == EQUALS` branch accepts exactly the same characters as before and then also
records the position. `simple_line.py` is still wired into nothing. The only references
are `self/gate.sh` (py_compile and the differential test), `self/tests/` and the design
prototype. `hooks/allow-repo-commands.sh` is byte-identical between the base and the head
(`diff -rq` of `hooks/` shows only `README.md` and the new `simple_line.py`), so the hook's
decision on any input is the same on both.

Copies: head = `git archive HEAD`, prior round = `git archive 2151b4b^`, base =
`git archive origin/main`, each under the scratch directory. `simple_line.refusal()` was
loaded from the head and prior copies. The hook ran as `python3 hooks/allow-repo-commands.sh`
with a PreToolUse Bash payload and `CLAUDE_PROJECT_DIR` set to the copy. "no decision"
means exit 0 with no output, which hands the command to the human. The base has no
`simple_line.py`, so for the base the hook's own result is the comparison.

## Inputs tried

| input | head `refusal()` | prior-head `refusal()` | hook, head | hook, base |
|---|---|---|---|---|
| `V==ls p0` | an unquoted = in an assignment's value | accepted | no decision | no decision |
| `V=a:=ls p0` | an unquoted = in an assignment's value | accepted | no decision | no decision |
| `V=:=ls p0` | an unquoted = in an assignment's value | accepted | no decision | no decision |
| `V=a=b ls` | an unquoted = in an assignment's value | accepted | no decision | no decision |
| `V=ab ls` | accepted | accepted | no decision | no decision |
| `V=a:b ls` | accepted | accepted | no decision | no decision |
| `V=''=ls p0` (empty quotes before `=`) | an unquoted = in an assignment's value | accepted | no decision | no decision |
| `V=a:''=ls p0` | an unquoted = in an assignment's value | accepted | no decision | no decision |
| `V=a:'='ls p0` (quoted `=`, not expanded by zsh) | accepted | accepted | no decision | no decision |
| `V=a:"="ls p0` (quoted `=`) | accepted | accepted | no decision | no decision |
| `V='=ls' p0` | accepted | accepted | no decision | no decision |
| `V=a:\=ls p0` | an unquoted backslash | an unquoted backslash | no decision | no decision |
| `V=x W==ls p0` (second assignment) | an unquoted = in an assignment's value | accepted | no decision | no decision |
| `W=x V=a:=ls p0` | an unquoted = in an assignment's value | accepted | no decision | no decision |
| `ls a=b` (argument, not an assignment) | accepted | accepted | allow | allow |
| `ls a:=b` | accepted | accepted | allow | allow |
| `ls --opt=x=y` | accepted | accepted | allow | allow |
| `ls ''=ls` | a word starting with = | a word starting with = | allow | allow |
| `V+==ls p0` | a first word with = that is no NAME= assignment | same | no decision | no decision |
| `V""==ls p0` (quoted name: command word `V==ls` in both shells) | accepted | accepted | no decision | no decision |
| `V=a~:=ls p0` | an unquoted = in an assignment's value | accepted | no decision | no decision |
| `V=a*:=ls p0` | an unquoted = in an assignment's value | accepted | no decision | no decision |
| `ls; V==ls p0` (second command) | an unquoted = in an assignment's value | accepted | deny | deny |
| `ls && V=a:=ls p0` | an unquoted = in an assignment's value | accepted | no decision | no decision |
| `V=1 V=2 ls` | accepted | accepted | no decision | no decision |
| `=ls` | a word starting with = | a word starting with = | no decision | no decision |
| `ls =ls` | a word starting with = | a word starting with = | allow | allow |

Every row's head reader result is at least as strict as the prior head's. Every head hook
result equals the base's.

Evidence: `python3 -I /tmp/plan-capture.sUsDYe/scratch/probe.py`, which loads
`hooks/simple_line.py` from the head and prior copies and runs the hook in the head and base
copies for each input. The copies were built by `setup.sh` in the same directory.

## Findings

None.

## Non-blocking findings

None.

The fix's diff introduces no new finding. Two observations sit outside this round's scope:
they come from the unchanged hook, not from the fix, and the result is the same on the base.
Neither is reported as a finding here. `ls =ls` and `ls ''=ls` are approved by the hook on
both the base and the head, and zsh expands `=ls` to a path. Both are reads of a path, and
the reader this feature adds refuses both (`EQUALS_START`), so they close once the reader is
wired in.
