# 01 — review: audit-bar

Review of `audit-bar`, written before the build from `../../OWNER_BRIEF.md` (the owner's
ruling of 2026-11-23 on backlog queue item 2). "No findings" is a legitimate verdict.

## What the feature was supposed to do

Change what makes a security-audit finding `blocking`, so that an audit converges. Four owned
items (`OWNER_BRIEF.md`):

1. **Writer rule.** The audit names who can write each input. A finding blocks only if that
   writer cannot already get the same outcome on the base. It widens the existing
   `pre-existing capability` class, and must fail closed: no named writer, or no base run
   showing the writer's base route, leaves the finding `blocking`. A real hook bypass (the
   policed session writes a command the base denied and the head allows) must still block.
2. **Superset rule.** A finding the head accepts and the base refused only by accident is
   non-blocking when the head refuses a superset of the tampered inputs the base refused for a
   reason. The template states it, and the stub-`roots.py` case is reported non-blocking.
3. **One discovery round.** Round 1 hunts freely. A later round only re-runs the earlier
   blocking findings and attacks the fix's own diff; a new class found later is non-blocking
   and filed to the backlog. An earlier finding that still reproduces, and anything the fix
   itself made more permissive, still block.
4. **The periodic full-surface audit is filed** in `self/BACKLOG.md`, not built.

Excluded: building the periodic audit, fixing the findings `conformance-carry-forward` left
open, any change to the escalated-round cap or to what `feature-close.sh` reads.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- `templates/SECURITY_AUDIT.md` still renders with `{{NN}}`, `{{SLUG}}`, `{{DIFF_BASE}}` and
  `{{FILES}}`, and keeps the report shape `feature-close.sh` reads: a first line
  `Verdict: clean|escalated`, a `## Findings` table whose first cell is exactly `blocking` or
  `non-blocking`, and `## Non-blocking findings`. The new classes are flags on `non-blocking`
  rows, never a third first-cell value (`plan-runner-roots.sh` → `audit_report_unclassed`).
- Every earlier assertion about the template still holds (`self/tests/security-audit.sh` B4
  and S8, `self/tests/close-backlog.sh` D1).
- Each new rule fails closed: the template says which evidence a non-blocking class needs and
  that without it the finding is `blocking`.
- `LIFECYCLE.md` → "The security audit", `ORCHESTRATION.md`, `templates/README.md` and
  `hooks/README.md` describe the same bar as the template; none contradicts it.
- A test in `self/tests/` holds the template and `LIFECYCLE.md` to the three rules and shows
  the stub-`roots.py` report is accepted as clean; it is listed in `self/gate.sh` and has its
  row in `self/tests/README.md`.
- The backlog entry "The security audit blocks on any reachable input" is removed (this
  feature closes it) and an entry for the periodic full-surface audit is added, phrased as an
  assertion.
- `CONVENTIONS.md`: READMEs current for every folder touched; named constants in any code.

## Verdict
