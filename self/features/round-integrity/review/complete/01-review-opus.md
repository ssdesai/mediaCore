# 01 — review: round-integrity

Judge the diff against the four items below, from the owner's request
(`self/features/round-integrity/OWNER_BRIEF.md`) and the `self/BACKLOG.md` entries it names.
"No findings" is a legitimate verdict: say so when the diff holds the contracts.

## What the feature was supposed to do

1. **Bind a round to the pass that made it.** A `<slug>: review round <N>` commit counts as a
   round only when a review pass recorded it: a `plan_end` line of a review plan in the
   feature's `timing.jsonl` whose `head` is that commit's sha and whose `round` is N. A round
   commit no pass recorded, or two commits carrying the same round subject, is refused at
   the close, naming the commit. All three readers apply it: `audit_escalated_rounds`
   (`plan-runner-roots.sh`), the carry-forward's `--round` list (`feature-close.sh`) and the
   round budget (`check_round_budget` in `run-review.sh`, through `round_commit`).
2. **An empty pass commits no round.** A `run-review.sh` pass that ran no review plan records
   no verdict and commits nothing under `<slug>: review round N` (nor a stamps commit).
3. **Code in the feature folder is not docs-only.** `round_docs_path` keeps a path in the
   feature's own directory docs-only only when it is lifecycle bookkeeping
   (`CONFORMANCE_BOOKKEEPING`) or a document by extension (`.md`, `.txt`); anything else there
   (a `prototype/x.py`) is refused past the round cap like any code rework.
4. **The audit stem added twice.** Find whether `run-review.sh` still adds the audit stem to
   `plans[]` twice; fix and test if so, otherwise NOTES.md names the line that prevents it and a
   test asserts each stem appears once.

Excluded: forging `timing.jsonl` itself (the close already trusts it for the judged round's
verdict and head); `feature-start.sh`, `orchestration-start.sh`, `analysis/roots.py`,
`ORCHESTRATION.md`, `AGENT_PLANS.md` (a sibling feature's files).

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- One shared reader in `plan-runner-roots.sh` decides whether a round commit is recorded; the
  three readers above call it rather than each matching the subject alone. bash 3.2: no
  associative arrays, no `${v,,}`.
- `feature-close.sh` refuses, before any write or PR, when any `<slug>: review round <N>`
  commit reachable from the judged head (merged side branches included) is unrecorded or
  shares its N with another, naming the commit's short sha.
- `audit_escalated_rounds` counts only recorded round commits (distinct N) that change the
  audit report and whose copy opens `Verdict: escalated`; a forged earlier escalated round no
  longer brings the cap forward. `self/tests/security-audit.sh` S5 asserts it; existing S1–S6
  still pass.
- The carry-forward (`--round` lists) reads only recorded round commits; the F1 case (a
  forged later round commit holding a `done` report, then a real round) refuses at the close
  (`self/tests/brief-conformance.sh`).
- `check_round_budget` takes the previous round's commit only from a recorded one, and an
  unrecorded or duplicate round commit leaves the round uncovered: the B14 case (code commit,
  then an empty hand-made `<slug>: review round K-1`) is refused (G1).
- G1: a commit past the cap changing only `<feature>/prototype/x.py` is refused; one changing
  only `NOTES.md` or `review-report.md` in the feature folder still runs.
- An empty pass: no `review round` commit, no verdict printed as recorded, no `plan_end` with
  a verdict; asserted in a test.
- Every stem in `plans[]` appears once after a two-round audited feature (test).
- `LIFECYCLE.md`, `RUNNER.md` and `self/tests/README.md` describe how a round is counted as
  the code now does; the closed `self/BACKLOG.md` entries are removed; NOTES.md says which
  binding was chosen and why, the docs-extension rule, and item 4's finding.
- Named constants for new magic values; every new check sits beside its related tests; the
  gate passes.

## Verdict
