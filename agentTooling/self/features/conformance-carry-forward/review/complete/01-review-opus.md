# 01 — review: conformance-carry-forward

Review the diff below against `self/features/conformance-carry-forward/OWNER_BRIEF.md` (the
owner's yardstick, items 1–4 owned) and the contracts listed here, written before the build
from the brief, not from the builder's report. "No findings" is a legitimate verdict.

## What the feature was supposed to do

1. **Carry-forward.** The conformance check is a fresh model run each round and can flip an
   owned item from `done` to `partial` with nothing under it changed, which the close refuses
   and which costs a round. `conformance.py check-close` gains `--tracked <paths at the judged
   head>` and, per earlier round newest first, `--round <report> <changed paths>`;
   `feature-close.sh` passes them from git. An item is carried as done only when the review
   says done now, the newest earlier round that said done named a tracked file in its
   evidence, and no evidence from that round on is about a changed path (the path in any
   spelling, its file name, its module stem or a `<folder>/`, compared in NFC with `/.`
   normalised). Evidence holding any of `*?[{` carries nothing (the owner's earlier ruling).
   The design and its assertions are the `self/BACKLOG.md` entry this feature removes.
2. **Round budget.** A brief can pre-approve a small budget of docs-only or merge-only rounds
   past the cap, as a mechanical rule with a test: the harness, not the coordinator, decides
   whether a round past the cap is covered.
3. **Fold-ins**, each a `self/BACKLOG.md` entry: `python3 -I` where the harness runs
   `conformance.py` from the two scripts this feature edits; a Scope label the parser does not
   read is refused instead of rendering as a decoy; the open-findings temp file is removed
   under a `TMPDIR` with a space; `run-review.sh` adds the audit stem to `plans[]` once.
4. **The FENCE_RE gap is filed** in `self/BACKLOG.md` (not fixed), with its assertion.

Excluded: fixing FENCE_RE, `pr.sh` wording or a template-version bump, the look-alike
decisions heading in the acceptance section, the audit bar.

## The diff

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- **Tests first, and they discriminate.** Acceptance tests committed first as
  `conformance-carry-forward: acceptance tests`, failing on `origin/main`'s code and passing
  on the head, for the BACKLOG assertions: an unchanged item judged done in round N stays
  done in rounds N+1 and N+2 through the real `feature-close.sh`; a changed evidence file in
  any spelling (absolute, `~`, folder, extensionless, dotfile, space, non-ASCII, NFD, a
  renamed file's old name) refuses the carry; a dotted identifier anchors nothing; a glob
  carries nothing; and for the budget: a docs-only rework past the cap runs with no owner
  approval when the brief allows one, and a code rework past the cap, or a round past the
  budget, does not.
- **The carry fails closed.** Anything the matcher cannot place refuses the carry; a carried
  item is visible (a `carried` line at the close). A real disagreement on another item still
  refuses. `--round` without `--tracked` is a usage error. No earlier round is the old
  behaviour, byte for byte.
- **The budget is mechanical.** No step of the rule is a coordinator's judgment; what counts
  as docs-only and merge-only is decided from git by code under test. A brief without the
  declaration behaves exactly as before. A malformed declaration is refused at the start
  (`conformance.py scope`, exit 4).
- **Nothing else loosens.** The owner's rulings in force stand: only the harness-written
  `## Needs your decision` section marks or holds a PR; the close still refuses an owned item
  that is not done and not carried or ruled. `pr.sh` and `templates/plans/pr.sh` are not
  edited (no template-version bump).
- **Docs.** `LIFECYCLE.md`, `ORCHESTRATION.md`, the root `README.md` rows of the files
  changed, `self/tests/README.md`, and `self/BACKLOG.md` (entries closed here removed, the
  FENCE_RE entry and anything left unbuilt filed). Named constants for every magic value
  (`CONVENTIONS.md`).
- `conformance.py` is an audit path: a security audit runs beside this review and judges the
  audit paths; list any edit you would make there as a suggestion.

## Verdict
