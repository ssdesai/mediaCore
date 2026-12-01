# Notes — conformance-feature-deliverables

## The bookkeeping set and why each member is in it

`CONFORMANCE_BOOKKEEPING` (`plan-runner-roots.sh`) is every file and directory the lifecycle
itself writes in `<features>/<slug>/`, read from what the scripts write and from a count over
the 156 feature folders under `self/features/` (`git ls-files`): `review/` 1,267 files,
`auto/` 175, `README.md` 156, `planning.json` 155, `report.md`/`report.json` 152,
`timing.jsonl` 148, `escalations/` 106, `NOTES.md` 103, `review-report.md` 84,
`CHECKPOINT.md` 61, `verify/` 42, `audit-report.md` 41, `routing.json` 32, `OWNER_BRIEF.md`
19, `conformance-report.md` 18, `prototype/` 10, `interactive/` 3, `rework-brief.md` 3,
`brief.md` 3, `rulings.md` 2, `window-slicing-brief.md` 1, `SPEC.md` 1.

| Member | Written by | Why it stays out of the conformance diff |
|---|---|---|
| `README.md` | `feature-start.sh` (template prose + fence); the capture rewrites the fence | The manifest. Its prose is the start's template filled in by the builder, and its fence changes on every capture. Every feature has one, so including it would change every code feature's diff; a deliverable belongs in its own file. |
| `planning.json`, `report.md`, `report.json` | `feature-capture.sh`, `analysis/report.py` | Cost records (`COST_FILES`), written at the close, never a deliverable. |
| `routing.json` | `feature-start.sh`, the capture | The routing record (`COST_FILES`). |
| `timing.jsonl` | every runner, `stamp-timing.sh` | Wall-clock stamps (`COST_FILES`). |
| `auto/`, `verify/`, `review/` | the planner, the runners | Plan queues (`COST_USAGE_QUEUES`) with their `.usage.json` sidecars and `.stream.jsonl` streams. `review/` holds the review brief and the conformance plan itself: the check must not see a plan or a review (R8 of brief-conformance-checks). |
| `interactive/` | the planner | The hand-run plan queue (`RUNNER.md` → "Interactive plans"): a plan, as above. |
| `escalations/` | `run-review.sh` | Rework briefs copied from an escalated review: the review's words, which the check must not read. |
| `review-report.md` | `run-review.sh` (`ARCHIVED_REPORT_NAME`) | The review's committed verdict. |
| `audit-report.md` | `run-review.sh` | The security audit's verdict. |
| `conformance-report.md` | `run-review.sh` | This check's own earlier answer: in the diff it would grade itself (round 2 onward, after round 1 commits it). |
| `OWNER_BRIEF.md` | `feature-start.sh --owner-brief` | Already in the prompt verbatim, as the request; a second copy as "diff" adds nothing. |
| `rulings.md` | the coordinator | Already in the prompt as the rulings record, read from git at `HEAD`. |
| `NOTES.md` | the builder | The implementer's own account. The prompt promises "no notes", and `LIFECYCLE.md` rule 3 says NOTES.md never reaches the check; `brief-conformance.sh` C1 holds that. Not in the owner's list, but required by both that promise and "a code feature's diff unchanged" (103 features have one). A measurement's results go in their own file, `FINDINGS.md`, not NOTES.md. |
| `CHECKPOINT.md` | the builder (`AGENT_PLANS.md`) | A mid-build progress record, the same kind of account as NOTES.md. |
| `gate-report*.txt` | the gate (beside the gate script today) | Named by the owner; nothing writes one into a feature folder now, but a copy there would be the gate's output, not the feature's. |

Deliberately NOT in the set, so they reach the check: `prototype/`, `brief.md`,
`rework-brief.md`, `window-slicing-brief.md` and `SPEC.md`. No script writes them; they are
hand-written by a feature (`git grep` finds no writer outside `self/features/`), so they are
the feature's own, like a `FINDINGS.md`. Of the 156 existing folders only those few carry
such a file, and none of them is a feature still open.

## Contracts held

- **Order and cap.** The deliverables are among the "feature's own files" half of
  `conformance_diff` (`-- . <excludes> :(exclude)agentTooling/`), in git's path order, so in a
  consuming repo they come before the vendored tree, under the one `head -c` cap (Z2e).
  Under `--self` and for a pull feature there is one diff in path order, as before.
- **`--stat`.** Built from the same `CONFORMANCE_EXCLUDES`, so it lists them; the truncation
  line is computed from the same `conformance_diff` it cuts, so it stays true.
- **No self-grading.** `conformance-report.md`, `review-report.md`, `audit-report.md`, the
  queues and `escalations/` are in the set (Z3b, Z3c after round 1's commits).
- **Code features unchanged.** When the folder holds only members of the set, the old
  whole-folder exclude and the new pathspecs select the same files: same diff, same
  `--stat`, byte for byte, with no ordering change at all (Z3f, against the old command).
- **The carry.** `feature-close.sh`'s carry-forward change lists used the same whole-folder
  exclude "as the check's diff leaves it out". Left alone, a `FINDINGS.md` cited as `done`
  in round N and changed after would still be carried as `done`; now it uses the same set,
  `:(top,exclude)…` (Z3d: refused naming item 1, nothing carried).

## Changes outside the brief's list

- `ARCHIVED_REPORT_NAME` was defined twice, in `run-review.sh` and `feature-close.sh`; the
  set needs it from `plan-runner-roots.sh`, so it moved there and both copies went.

## Left open

- `round_docs_path` (`plan-runner-roots.sh`) treats any path under the feature's own
  directory as docs-only for the round budget, "its records, which no check's diff reads".
  That is now untrue for a deliverable there: a rework of a `FINDINGS.md` past the cap runs
  without the owner's go-ahead. A document rework counting as docs-only is arguably right,
  a `prototype/*.py` is not. Filed in `self/BACKLOG.md`.
