# 01 — review: audit-stopping-rule

Written before the build, from the owner's request and the coordinator's rulings, not from
the builder's report. "No findings" is a legitimate verdict.

## What the feature was supposed to do

The owner's request (2026-11-21): the security audit of a hook change keeps blocking PRs;
investigate and fix, keeping the audit. The diagnosis, from the records since the
2026-11-16 ruling: the round cap stops the coordinator and the close still demands a clean
audit, so a capped feature has no way to a PR; the "same input" regression rule escalates on
tricks (`git replace`, grafts, local git config) that already work on the base by a
neighbouring route; and a review that edits an audit path after the audit stamps it `stale`,
costing a round, without ever being told an audit ran.

The feature delivers three things and nothing else:

A. **The cap is an exit.** `feature-close.sh` goes on, instead of refusing, when the latest
   audit's stamp is exactly `escalated`, the feature has had at least
   `AUDIT_ESCALATED_ROUND_CAP` (2) escalated audit rounds, and every other audit check holds
   as before (stamp head is the judged head, pinned model, the plan is the template as
   rendered, the report at the judged head was committed by a `<slug>: review round N`
   commit and opens `Verdict: escalated`). The rounds are counted from git:
   `<slug>: review round <N>` commits reachable from the judged head that change the
   feature's `audit-report.md` to one opening `Verdict: escalated`. On that path the close
   exports the report's `## Findings` section to `pr.sh` as `AUDIT_OPEN_FINDINGS`, and
   `conformance.py pr-body` puts it at the end of the body's `## Deviations from the brief`
   section under a fixed lead line, so the existing `pr.sh` titles the PR `[deviations]`.
   It needs a `pr.sh` of template-version 8 or newer and `conformance.py`; without them the
   close refuses as before. `run-review.sh` names the close as the next step when the cap is
   reached. `stale`, an unreadable verdict, one escalated round, and a stamp that disagrees
   with the committed report are all refused as before.
B. **A threat model for the classes.** `templates/SECURITY_AUDIT.md` gains the non-blocking
   class "pre-existing capability": a regression that needs a precondition the changed rule
   does not police (a write inside `.git/`, a git config value, an edit to a harness file
   the diff does not touch) is non-blocking when the auditor shows the same precondition
   gets the same outcome on the base; without that base run it stays blocking. A re-audit
   re-runs earlier blocking findings first.
C. **The review is told.** With an audit queued in the pass, the review prompt says that an
   edit to an audit path stamps the audit stale and costs a round, so only a fix it would
   otherwise escalate is made there.

Excluded, and filed in `self/BACKLOG.md`: re-running the audit inside the pass after a
review edit; the conformance-check proposals of the same close rework (advisory check,
scope section in owner briefs, pre-approved rounds). `pr.sh`, `forge.sh`, the hook and the
audit path list are not changed.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- **Nothing below the cap is looser.** With fewer than two escalated audit rounds, and for
  every verdict other than `escalated`, `feature-close.sh` refuses exactly where it did;
  every pre-existing assertion of `self/tests/security-audit.sh` and
  `self/tests/close-backlog.sh` still passes, changed only where a ruling above changes it
  (each such change named in `NOTES.md`).
- **The open path keeps the evidence.** Each audit check the clean path makes is made on the
  open path too, with `escalated` in place of `clean`; all of it is read from git at the
  judged head or the stamps commit, never the working tree; `AUDIT_OPEN_FINDINGS` is unset
  before it is decided, so the caller's environment cannot set it.
- **The PR is always marked on the open path.** With `AUDIT_OPEN_FINDINGS` naming a
  non-empty file, `conformance.py pr-body`'s output has a deviations section that
  `conformance.py deviations` does not read as `None` — with or without an Acceptance
  section, with or without a deviations section in the report. With the variable unset, or
  naming a missing or empty file, `pr-body`'s output is byte-identical to the base's.
- **The template still renders and still matches.** `audit_plan_matches_template` and
  `audit_report_unclassed` accept what they accepted; the placeholders and the
  `## Findings` contract are unchanged; the new class fails closed (no base run, blocking).
- **The review prompt is unchanged without an audit**, and the audit and conformance
  prompts are unchanged.
- **Tests exist for each of A, B and C** in `self/tests/` with their rows in
  `self/tests/README.md`; they use no model and no network.
- **Documents agree with the code**: `LIFECYCLE.md` → "The security audit" and step 6,
  `ORCHESTRATION.md`, the root `README.md` rows, and no document still says the coordinator
  stops at the cap for the owner to rule which findings move to the BACKLOG, or that a
  capped feature needs a back-out round.
- **Conventions**: named constants for every new literal, every new file named by its
  folder's README, no new matching of file paths as text beyond the one commit-subject
  pattern and the report's first line.

## Verdict

The report's first line is exactly `Verdict: clean` or `Verdict: escalated`, as the prompt
describes.
