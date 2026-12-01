Verdict: clean

# Review 02 — hook-simple-reader, round 2

Scope: the two items review 01 escalated. Both are fixed; I found nothing new in them.

## What the rework was to do

1. Refuse an unquoted `=` in an assignment's value, because zsh expands `=name` there.
2. Make check 1 fail when the shell ran a command the line owed an invocation for.

## Does it

- `refusal("V==ls p0")` and `refusal("V=a:=ls p0")` both name `an unquoted = in an assignment's value` (`ASSIGNMENT_VALUE_EQUALS`, `hooks/simple_line.py`). `simple_line("X='=ls' ls")` still reads `=ls` as a literal value. The refusal is stricter than zsh needs: `V=a=b ls` is refused too, and the table has a row for it. That is the safe direction, since an environment prefix is never approvable, and `NOTES.md` says so.
- `bash self/tests/hook-grammar-differential.sh` passes under bash 5.2 and zsh 5.9. The new assertion is a check of its own in each shell, "every command the line owes was invoked". A floor of 2000 lines must owe an invocation, and 15,988 of the lines are counted, so the excuses do not swallow the corpus.
- The excuses are stated in `must_run` and in `self/tests/README.md`: a program that is no stub, a pattern, an input redirect or an unopenable target, and for a quoted corpus A line only the first command is owed. All of these can really stop a command.
- `KNOWN_DISAGREEMENTS` has two new rows (`b0 a`, `p0 || a ; b0`) for `KIND_MISSING`, so the assertion is shown to fire (8 cases, flagged under both shells).
- `git diff origin/main...HEAD -- hooks/allow-repo-commands.sh` is empty. No existing test file changed: the only test changes are the new differential script and README lines.
- `hooks/README.md`, `self/tests/README.md` and `NOTES.md` describe the rework.
- The gate report on the head shows no failing check and nothing SKIPPED. I did not re-run the gate to completion.

## Fixed in this pass

None.

## Escalated

None.

## Suggestions (not changes; audit paths)

None.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — The reader | `hooks/simple_line.py` (`ASSIGNMENT_VALUE_EQUALS`); `refusal()` on `V==ls p0`, `V=a:=ls p0`; `X='=ls' ls` still a literal | done |
| 2 — The differential harness | `bash self/tests/hook-grammar-differential.sh` passes under bash and zsh, including the new owed-invocation check and the flagged `KNOWN_DISAGREEMENTS` | done |
| 3 — The grammar table | `OUTSIDE_GRAMMAR` rows for `V==ls p0`, `V=a:=ls p0`, `V=a=b ls`, `V=''=ls p0`; "every condition has a row" passes | done |
| 4 — No verdict changes | empty `git diff` of `hooks/allow-repo-commands.sh`; no existing test file touched | done |
| Plan: corpus B no longer builds an `=` in an assignment value | `word(equals=False)` in the builder; check 2 passes | done |
| Plan: refusal and evidence recorded | `NOTES.md` "Round 2" with the zsh evidence; `hooks/README.md` lists it among the refusals beyond §1 | done |
| Contract: `./self/gate.sh` green on the head | `self/gate-report.txt` has no failure | done |

## Deviations from the brief

None
