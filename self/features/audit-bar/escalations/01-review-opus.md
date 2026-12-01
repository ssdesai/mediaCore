Verdict: escalated

# Review — audit-bar

## What the batch was supposed to do

Change what makes a security-audit finding `blocking` so that audit rounds converge. The owner approved four items on 2026-11-23:
1. The writer rule.
2. The superset rule, with the stub-`roots.py` case non-blocking.
3. One discovery round.
4. File the periodic full-surface audit in `self/BACKLOG.md`.

## Does it do it

Mostly. All three rules are written into `templates/SECURITY_AUDIT.md` as flags on a `non-blocking` row: `pre-existing capability` widened by the writer rule, `stricter overall` and `late discovery`. Each rule says what evidence it needs and fails closed without it. The writer rule never clears a command from the policed session that the base denied and the head allows.

`LIFECYCLE.md`, `ORCHESTRATION.md`, `templates/README.md` and `hooks/README.md` describe the same bar. The new test `self/tests/audit-bar.sh` holds the wording and shows that the close's reader (`audit_report_unclassed`) accepts a clean report that carries the stub-`roots.py` row. The test is wired into `self/gate.sh` and has its row in `self/tests/README.md`. The backlog entry that this feature closes was removed, and the periodic audit was filed as an entry with an assertion. The gate is green and the security audit came back clean.

One gap remains in item 3, described below.

## Fixed in this pass

None.

## Escalated to the next round

1. **A round that follows a clean audit is treated as a new discovery round** (`templates/SECURITY_AUDIT.md:14-18`, mirrored in `LIFECYCLE.md:443-447`).
   - **What is wrong.** The template decides "later round" only from an `escalations/NN-audit-*.md` file. `run-review.sh:1039-1046` writes that file only when the audit is **not** clean.
   - **How it fails.** Round 1's audit is clean but the review escalates, which is the common case. Round 2 re-queues the audit, finds no escalations file, and declares itself the DISCOVERY ROUND. It then hunts the whole diff freely, and a new class that round 1 missed comes back `blocking` and costs a round. That is the non-convergence item 3 exists to stop: "Round 1 hunts freely. Later rounds only re-run the earlier blocking findings and attack the fix's own diff. A new class found later is filed to the backlog as non-blocking."
   - **Same root cause.** The rule that finds the prior round's head ("parent of the commit that added the latest earlier report") has no anchor when the earlier audit was clean.
   - **What it should be.** A round is a later round when any earlier audit of this feature finished, clean or not, and the prior round's head is the head that audit judged. Evidence for both already exists:
     - the round's `audit_end` stamp in the feature's `timing.jsonl` (`run-review.sh:1086`, with `head=`);
     - the committed `audit-report.md`.

     Which of the two the template points at is a design choice for the build, and the file is an audit path, so it was not edited here. A `stale` audit should probably not count as a discovery round already spent, because its tree changed after it ran.
   - **Missing assertion.** Add a D2 to `self/tests/audit-bar.sh`: the template's test for "later round" names the evidence that a clean earlier audit leaves, not the escalations file alone.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — Writer rule | `templates/SECURITY_AUDIT.md` step 4 (name the WRITER) and step 5 "by the writer rule"; `self/tests/audit-bar.sh` W1–W2, F1 | done |
| 2 — Superset rule | `templates/SECURITY_AUDIT.md` step 5 `stricter overall` (stub `roots.py` named); `self/tests/audit-bar.sh` P1, F1–F2 | done |
| 3 — One discovery round | `templates/SECURITY_AUDIT.md:14-31`, step 5 `late discovery`; `self/tests/audit-bar.sh` D1. A round after a clean audit is a new discovery round (escalated item 1) | partial |
| 4 — File the periodic full-surface audit | `self/BACKLOG.md` "There is no periodic full-surface audit"; `self/tests/audit-bar.sh` B1 | done |
| Contract: template placeholders and report shape kept | `self/tests/audit-bar.sh` R1; gate `security-audit.sh` B4/S8 green | done |
| Contract: each new rule fails closed | template "Without a named writer…", "Without both it stays `blocking`", "Without the prior round's run it stays `blocking`" | done |
| Contract: LIFECYCLE, ORCHESTRATION, templates/README, hooks/README agree with the template | `self/tests/audit-bar.sh` L1; diff read | done |
| Contract: test in `self/tests/`, in `self/gate.sh`, with a README row | `self/gate.sh:315,467`; `self/tests/README.md` `audit-bar.sh` entry | done |
| Contract: old backlog entry removed, periodic audit filed as an assertion | `self/BACKLOG.md` diff; B1 | done |
| Contract: CONVENTIONS (READMEs current, named constants) | `self/README.md`, `self/tests/README.md`, `templates/README.md`; constants at the top of `audit-bar.sh` | done |

## Deviations from the brief

- [note] Whether a round is a later round is keyed on a blocking escalation only, so a round that follows a clean audit hunts freely again; see escalated item 1, which holds item 3 at partial.
- [note] The writer is defined as the least privileged party who can make the input exist, and a party who can get it written for them counts. This elaborates item 1 so an implementer cannot hide behind a reviewer who quotes a planted string.
- [note] A later round's new finding blocks only when the head is more permissive for it than the prior round's head. This is the template's mechanical reading of "attack the fix's own diff".
