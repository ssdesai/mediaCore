Verdict: clean

# Review round 2 — audit-bar

## What the batch was for

The owner's four items for the audit bar: the writer rule, the superset rule, one discovery round, and filing the periodic full-surface audit. Round 1 left two open: item 3 (a later round was told apart only by an `escalations/NN-audit-*.md` file, so a round after a clean audit hunted freely again) and item 2 (the stub-`roots.py` fixture was a hand-written report row, not something that applied the rule).

## Does the rework do it

- **Item 3.** `templates/SECURITY_AUDIT.md` now tells a later round by `git log --format=%H -- <feature dir>/audit-report.md` printing a commit. That report is left by a clean audit too. The prior round's head is the parent of the newest such commit, and the fix's own diff runs from there. Test D2 in `self/tests/audit-bar.sh` asserts both and asserts the old escalations-only wording is gone. LIFECYCLE.md agrees.
- **Item 2.** `audit_superset.py` is new. It reads a TSV family (input, head, base, base refusal) and prints a class per row. A row is `non-blocking` only when it is an accidental base refusal and the family holds at least one reasoned refusal with none of those more permissive on the head. Every other regression is `blocking`. It exits 2 with empty stdout on an unreadable table, a bad cell, an empty family, or a refusal that contradicts the base result, so it fails closed. I read the logic and found no hole. A `deny` that becomes `ask` counts as a regression. A vacuous family stays blocking. Tests S1–S4 cover the stub fixture (reported `non-blocking`), the dropped-refusal case, the no-reasoned-refusal case and the unreadable inputs. The template tells the audit to run the script and take only its `non-blocking` rows.
- **Contracts.**
  - `audit_superset.py` has its row in the root `README.md`, is py_compiled in `self/gate.sh`, uses named constants, and runs as `python3 -I -B`.
  - No lifecycle script changed: `run-review.sh`, `feature-close.sh` and `plan-runner-roots.sh` have no diff.
  - The template keeps its placeholders and report shape.

I did not re-run the gate, which is the verify pass's job.

## Fixed in this pass

None.

## Escalated

None.

Suggestions only, since the audit paths are stamped: none.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — Writer rule | `templates/SECURITY_AUDIT.md` writer rule and `pre-existing capability` flag; `self/tests/audit-bar.sh` W checks (round 1, not reopened by the rework) | done |
| 2 — Superset rule | `audit_superset.py`; `self/tests/audit-bar.sh` S1 (stub `roots.py` reported `non-blocking`), S2, S3 (fail closed), S4 (template runs the script) | done |
| 3 — One discovery round | `templates/SECURITY_AUDIT.md` round determination by `audit-report.md`; `self/tests/audit-bar.sh` D1, D2 | done |
| 4 — File the periodic full-surface audit | `self/BACKLOG.md` entry; `self/tests/audit-bar.sh` backlog check (round 1, not reopened) | done |
| Contract: new script indexed, gated, fail closed | root `README.md` row; `self/gate.sh` py_compile line; `audit_superset.py` exit 2 path | done |
| Contract: no lifecycle script behaviour changed | no diff in `run-review.sh`, `feature-close.sh`, `plan-runner-roots.sh` since round 1's stamps | done |

## Deviations from the brief

None
