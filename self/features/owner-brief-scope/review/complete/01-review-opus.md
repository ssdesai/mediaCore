# 01 — review: owner-brief-scope

Review the diff below against `self/features/owner-brief-scope/OWNER_BRIEF.md` (the owner's
yardstick, items 1–4 owned) and the contracts listed here, written before the build from the
brief, not from the builder's report. "No findings" is a legitimate verdict.

## What the feature was supposed to do

Make the close/conformance pipeline scope-aware and give it a recorded owner override:

- An owner brief carries a `## Scope` section with three lists — owned, not owed, process —
  naming item ids. `conformance.py` parses it; every item id the brief defines sits in
  exactly one list, and an id in no list, in two, or undefined is refused, naming it.
- `feature-start.sh --owner-brief` refuses a brief without a valid Scope before writing
  anything. A scope-less brief reaching `run-review.sh` or `feature-close.sh` another way is
  treated as all items owned (today's behaviour) with one `note` line.
- The conformance check judges owned items only; not-owed and process items are neither
  judged nor required in the acceptance table, and the close never refuses on them.
- `rulings.md` in the feature directory records owner rulings per item (id, ruling, reason,
  who). Conformance receives it as evidence. At the close an owned item conformance does not
  mark `done` is refused unless `rulings.md` names it with a reason; a ruled item lets the
  close go on through the ordinary capture and records commit (`report.json` in the same PR,
  no records-only PR), and the PR is `[deviations]` with each ruled item and reason listed.
- `conformance.py items` numbers lazily numbered top-level list items by position (first
  number, then +1) and refuses a brief whose ids still collide.
- The closed `self/BACKLOG.md` entries (and parts (a)/(b) of "The other three proposals of
  the 2026-11-21 close rework") are removed; `LIFECYCLE.md`, `templates/plans/
  ORCHESTRATOR_BRIEF.md` and the touched folders' READMEs describe the new behaviour.

Excluded (not owed): carrying conformance verdicts between rounds, a docs-only round budget,
making conformance advisory, the audit's "no worse than base" bar.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- **No silent waiver.** Every item a `rulings.md` waives appears in the PR's deviations
  section and the title carries `[deviations]`; no path lets a build waive its own item
  unseen. Check what the implementer decided (NOTES.md) about a `rulings.md` changed inside
  a review round's own diff, and whether that decision holds.
- **One parser.** The scope and item parsing live in `conformance.py`; no shell script
  re-derives item ids.
- **Backward compatibility.** A feature with no owner brief behaves exactly as before; a
  brief with no Scope behaves as before plus one note. Existing assertions in
  `self/tests/brief-conformance.sh` still pass unchanged in meaning.
- **Tests.** Acceptance tests committed first as `owner-brief-scope: acceptance tests`,
  covering: not-owed and process items unjudged and not refused; a ruled item closing with
  `report.json` in the same PR, marked `[deviations]` naming it; an unruled non-done owned
  item still refused; start refusing a Scope-less or inconsistent brief; lazy numbering.
  Every new test file has its `self/tests/README.md` row and its `self/gate.sh` line.
- **Templates.** Any edited `templates/plans/*` file has its `TEMPLATE_VERSIONS` bump.
- **Conventions.** Named constants for magic values; READMEs current for every touched
  folder (Rule 1 field list for the `rulings.md` and Scope formats, which are on-disk shapes
  read across modules).

## Verdict
