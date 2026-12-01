Verdict: clean

# Review — owner-brief-scope, round 2 (audit rework)

## What this round was supposed to do

Round 1's review was clean and conformance agreed on all four owner items. Security audit 01 then escalated two blocking findings:

- **A:** a build could forge the owner's ruling under a typed `<slug>: rulings` subject, and the ruled item then went unjudged.
- **C:** a review acceptance row for a plan line, numbered like a not-owed or process item, was cleared by its number.

The owner ruled "Visible + ask rule" (2026-11-21):

- A ruling takes no owned item out of the judging. It only stops the close refusing on that item.
- The PR lists each ruled item with its ruling and reason, what conformance actually found, and the provenance of the commit that wrote the file.
- An Edit or Write of `rulings.md` is a permission **ask** in both layouts.
- A shell-side write is the documented residual risk.

## Does it do it

Yes. I read the round 2 diff (`66ebb86..HEAD`) and the feature diff against `origin/main`.

- **Rulings no longer change what is judged.**
  - `conformance.py items`/`scope` no longer take `--rulings`, and the `ruled` class and result are gone.
  - Only `check-close` reads the rulings, through `ruled_ids`, and only to stop refusing on those items.
  - Both prompts say a ruling "takes no item out of the judging" (`run-review.sh:240`). The review is also told that a ruled item's not-done row alone is no reason to escalate (`run-review.sh:226`). That matches the ruling: the close decides, and the PR shows the result.
- **The PR shows each ruling alongside what conformance actually found.**
  - `ruling_lines` (`conformance.py`) prints the conformance check's own result for each ruled item, or `no row`, or that no report was given.
  - It also prints `OWNER_RULINGS_PROVENANCE`, which `feature-close.sh` builds from `git log -1 HEAD -- rulings.md`: short sha, subject, author, and the `Claude-Session` trailer or that there is none.
  - The old subject check is removed, and the comments explain why: a subject proves nothing.
- **Finding C is fixed.**
  - `is_own_row` clears a cleared item's row only when the first cell is the id alone, or the id plus the item's title.
  - Any other row that opens with that number is refused, with a hint on how to spell it.
- **The ask rule is generated, not hand-edited.** `wire-settings.py` builds `RULINGS_ASK_RULES` and `SELF_RULINGS_ASK_RULES` (`edit_ask_rules`). The tracked `.claude/settings.json` is in sync, per the gate's `--check`. `hooks/README.md` ("The deny rules") and `LIFECYCLE.md` rule 6 state the rule, that it does not fire under `bypassPermissions`, and the subprocess-write residual risk.
- **Round 1 audit's non-blocking findings are each fixed or filed:**
  - B1 is fixed: `run-review.sh` reads rulings from git at HEAD and notes a working copy that differs.
  - X1 is fixed: `SCOPE_BULLET_RE` accepts bullets indented 0–3 spaces.
  - D2 is filed in `self/BACKLOG.md`, as is the accepted shell-write residual of A.
- **Round 1's contracts still hold.**
  - There is one parser (`conformance.py`), and briefs with no Scope still work.
  - Every ruled item is listed in the PR, and the title is marked.
  - Tests and READMEs are current: `self/tests/README.md` and `hooks/README.md` were updated, and the README-index check is green in the gate.

Security audit 02, which ran beside this pass, reports **no blocking findings**.

## Fixed in this pass

None.

## Escalated to the next round

None.

## Note for the coordinator (not an escalation)

Audit 02 raises two new non-blocking, pre-existing findings and asks that they be filed in `self/BACKLOG.md` as an `owner-brief-scope: backlog` commit before the close. They are not filed yet:

- **A3:** a `re.py` planted at the tree root shadows the stdlib for `python3 -B conformance.py`. The fix is to run the harness's Python with `-I`.
- **X6/X7:** a numbered or plain-paragraph `Owned:` decoy in the Scope section renders but is not parsed. The fix is to refuse any label line the parser did not read.

I did not write them into the reviewed tree, because the audit names that dedicated commit as the place for them.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — An owner brief carries a scope, and conformance judges only owned items | `conformance.py` `scope_lists`/`cmd_items`; `self/tests/owner-brief-scope.sh` U2f, U3, S1a–c, R1b | done |
| 2 — A recorded owner ruling lets the close go on, with the cost records in the same PR | `feature-close.sh` rulings block and `OWNER_RULINGS_PROVENANCE` export; `conformance.py` `ruling_lines`; `owner-brief-scope.sh` A1d–g | done |
| 3 — A lazily numbered owner list does not collapse items onto one id | `conformance.py items` positional numbering; `owner-brief-scope.sh` (round 1 tests, unchanged and green in `self/gate-report.txt`) | done |
| 4 — The backlog and the docs say what is closed and what is left | `self/BACKLOG.md` diff; `LIFECYCLE.md` rule 6; `templates/plans/ORCHESTRATOR_BRIEF.md:59-60`; `hooks/README.md` ("The deny rules") | done |
| Contract: a forged ruling still yields conformance's real verdict in the PR body, with a test red on round 1's code | `owner-brief-scope.sh` A1e–f; commit 7a07f06 (tests) precedes the fix in 2b4e4fe | done |
| Contract: a numbered plan line `3. … not done` refuses when 3 is not owed, with a test red on round 1's code | `owner-brief-scope.sh` U4o–r; `conformance.py` `is_own_row` | done |
| Contract: the ask rule is generated by `wire-settings.py`, the tracked settings match, and the docs state the rule, the bypass caveat and the shell-write residual risk | `hooks/wire-settings.py` `edit_ask_rules`; gate's `wire-settings.py --check` in-sync; `hooks/tests` / `self/tests/hook-wiring.sh`; `owner-brief-scope.sh` W1a–e | done |
| Contract: no prompt tells a model that a ruling means "do not judge" | `run-review.sh:226,240`; `owner-brief-scope.sh` R2f | done |
| Contract: round 1 audit's non-blocking findings are fixed or filed | B1 `run-review.sh` `owner_rulings_committed`; X1 `SCOPE_BULLET_RE`; D2 and A's residual risk in `self/BACKLOG.md` | done |
| Contract: round 1's contracts still hold (one parser, backward compatibility, no silent waiver, tests and READMEs current) | `self/gate-report.txt` all checks passed; `self/tests/README.md` and `hooks/README.md` updated | done |

## Deviations from the brief

- Round 1 required that `rulings.md` be last written by a `<slug>: rulings` commit touching nothing else. Round 2 drops that refusal, so the close now reads the file whoever wrote it. This follows the owner's "Visible + ask rule" ruling: a forged ruling is made visible in the PR, with its provenance and conformance's real verdict, rather than prevented. A shell-side write remains possible and is filed in `self/BACKLOG.md`.
