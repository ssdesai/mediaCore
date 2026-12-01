# Notes: audit-bar

## Rulings

- **The three rules are flags on a `non-blocking` row, not new classes.** The close's reader
  (`audit_report_unclassed`) takes the first cell of a findings row and accepts exactly
  `blocking` and `non-blocking`. A third class would have meant changing the close, the PR
  body's open-findings reader and five tests for no gain; a flag in the input cell is what
  `pre-existing capability` already was.
- **The writer rule reuses the `pre-existing capability` flag.** The owner approved it as a
  widening of that class ("This widens the existing `pre-existing capability` class"), so it
  is the same flag with the precondition "being the input's writer".
- **The writer is the least privileged party who can make the input exist**, and a party who
  can get it written for them counts. Without this an implementer who plants a string a
  reviewer will quote could hide behind "the reviewer wrote it".
- **The writer rule never clears a hook bypass.** A command the policed session writes that
  the base denied and the head allows is the outcome the session could not get on the base.
  The template says so in words, so the rule cannot be read as "the session wrote it, the
  session could always write commands".
- **"Later round" is read off the tree**: an `escalations/NN-audit-*.md` exists. That is what
  the template already used for "re-run each earlier blocking finding", and it needs no new
  placeholder, so `run-review.sh` and the "plan is the template as rendered" check are
  untouched.
- **A late finding blocks only against the prior round's head**, not the base. This is the
  mechanical form of "attack the fix's own diff": if the prior round's head gives the same
  result, the fix did not let it in. The prior round's head is the parent of the commit that
  added the latest earlier audit report (the `<slug>: review round N` commit).
- **The superset rule asks for two showings**, the accident and the family table. The backlog
  entry said "refused for a reason"; the template defines the opposite (a crash, a traceback,
  a missing file, an unrelated error exit, no rule of the base naming the condition).
- **Each rule fails closed**, in the template's own words: no writer, no base run, no family
  table or no prior-round run leaves the finding `blocking`.

## Round 2 (review 01 escalated one item; conformance held item 2 at partial)

- **A later round is any round after an audit that finished, clean or not.** Round 1 keyed
  it on `escalations/NN-audit-*.md`, which `run-review.sh` writes only for an audit that is
  not clean, so a clean audit followed by an escalated review started a second discovery
  round. The template now reads the committed `audit-report.md` (`git log` of that path),
  and the prior round's head is the parent of its newest commit: the tree that audit
  attacked.
- **A `stale` audit counts as the discovery round too.** The reviewer suggested it might
  not. It does, because the audit did hunt the whole diff; what changed after it (the
  review's edit) is inside "the fix's own diff" measured from the tree it attacked, so
  nothing escapes a look.
- **The superset rule is applied by a script, `audit_superset.py`.** Conformance held item 2
  at partial: a hand-written report row was no "stub-`roots.py` fixture reported
  non-blocking". The rule is mechanical once the auditor has tabulated what it saw, so the
  script decides it and the stub family is a real fixture (`self/tests/audit-bar.sh` S1).
  The superset is not vacuous: a family in which the base refused nothing for a reason
  clears nothing.
- **`audit_superset.py` is no audit path.** The close never calls it and nothing refuses on
  what it prints; the audit runs the copy in its own throwaway checkout of the head. Adding
  it to `AUDIT_TOOLING_PATHS` would change `plan-runner-roots.sh` for a file that enforces
  nothing.

## Deviations from the brief

- None in what was built. One limit worth the owner's eye: the rules bind a model auditor
  through its brief. The test holds the brief's wording and the close's reader; it cannot
  show that an auditor applies the rules well. See "Left unbuilt".

## Left unbuilt (filed in `self/BACKLOG.md`)

- The periodic full-surface audit ("There is no periodic full-surface audit").
- A mechanical check that a flagged row carries its evidence, and `run-review.sh` rendering
  the prior round's head ("The audit bar's three rules are the auditor's to apply").

## What the rule costs

- A serious finding first seen in round 2, in code round 1 already judged, no longer holds
  the PR. It is listed in the report and filed in the BACKLOG. The owner ruled this
  ("A new class found later is filed to the backlog as non-blocking").
