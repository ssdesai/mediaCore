Verdict: clean

Security audit, round 1 (discovery round: `git log --format=%H -- self/features/conformance-feature-deliverables/audit-report.md` printed nothing).

Scope: `feature-close.sh`, `plan-runner-roots.sh`, `run-review.sh` (`git diff origin/main...HEAD`). The hook itself (`hooks/`) and the settings are not in the diff. The rules the diff changes:

1. **run-review.sh, conformance prompt diff** (`build_conformance_prompt`, `conformance_diff`): decides which files reach the conformance check's prompt. Base left out the whole `<features>/<slug>/`. Head leaves out only `CONFORMANCE_BOOKKEEPING` under it, so the feature's other files now reach the check.
2. **feature-close.sh, carry-forward change lists**: the paths changed since each earlier round. A changed path that an item's evidence is about stops that item's `done` being carried. Base dropped the whole feature directory from the list (`:(top,exclude)$FEATURE_REL/`). Head drops only `CONFORMANCE_BOOKKEEPING` (`conformance_bookkeeping_excludes "$FEATURE_REL" top`).
3. **plan-runner-roots.sh**: holds the new shared `CONFORMANCE_BOOKKEEPING` / `conformance_bookkeeping_excludes`. `ARCHIVED_REPORT_NAME` moved here from both scripts with the same value. It is still read by feature-close's `## Acceptance` refusal (line 687), which runs after the `source` at line 251.

Method: `git archive HEAD` and `git archive origin/main` into `/tmp/plan-capture.EJm1ZP/scratch/{head,base}`. A throwaway git repo (`scratch/repo`) has a base commit and a head commit that add 31 crafted paths. On that repo I ran each side's real pathspec sets:
- head: its own `plan-runner-roots.sh` sourced, `conformance_bookkeeping_excludes` with and without `top`;
- base: its literal `:(exclude)$F/` and `:(top,exclude)$F/`.

Then I fed the two change lists to `check-close --tracked --round`. The script I used is the head copy's `conformance.py`, which this diff does not change. Last, I ran the head copy's `self/tests/brief-conformance.sh` (all checks passed, including Z2e and Z3a–Z3f, which drive `run-review.sh` and `feature-close.sh` end to end).

## Inputs tried

The feature directory is `F = self/features/demo`. "Reaches" means the path is in the conformance diff (rule 1) and in the close's change list (rule 2); the head gave identical lists for both. "Allowed" for the lifecycle rule means a carry goes on / a file stays out of the list.

| # | Input (path added on the branch) | Head: reaches diff / change list | Base: reaches diff / change list | Regression? |
|---|---|---|---|---|
| 1 | `F/FINDINGS.md` | yes | no | no (head stricter) |
| 2 | `F/prototype/a.py` | yes | no | no |
| 3 | `F/NOTES.md` (bookkeeping) | no | no | same |
| 4 | `F/NOTES.md.bak` (just past a member name) | yes | no | no |
| 5 | `F/notes.md` (case variant) | yes | no | no |
| 6 | `F/sub/NOTES.md` (member name nested) | yes | no | no |
| 7 | `F/README.md` (manifest) | no | no | same |
| 8 | `F/README.mdx` | yes | no | no |
| 9 | `F/review/x.md` (queue) | no | no | same |
| 10 | `F/reviewx/a.md` (just past a queue dir) | yes | no | no |
| 11 | `F/review-report.md` | no | no | same |
| 12 | `F/audit-report.md` | no | no | same |
| 13 | `F/conformance-report.md` | no | no | same |
| 14 | `F/conformance-report.md.txt` | yes | no | no |
| 15 | `F/OWNER_BRIEF.md`, `F/rulings.md`, `F/CHECKPOINT.md`, `F/timing.jsonl` | no | no | same |
| 16 | `F/escalations/01.md`, `F/interactive/p.md`, `F/auto/p.md`, `F/verify/p.md` | no | no | same |
| 17 | `F/gate-report.txt`, `F/gate-reportA.txt`, `F/gate-report-x.txt` | no | no | same |
| 18 | `F/gate-report/deep/a.txt` (the `*` wildcard spans `/`) | no | no | same |
| 19 | `F/:(exclude)x` (pathspec-magic-looking name) | yes | no | no |
| 20 | `F/a*b` (wildcard in a file name) | yes | no | no |
| 21 | `self/features/demo2/FINDINGS.md`, `self/features/demoX.md` (siblings sharing the prefix) | yes | yes | same |
| 22 | `rootfile2` (outside the feature) | yes | yes | same |
| 23 | Set comparison: paths in base's list missing from head's (run-review pathspecs; feature-close `top` pathspecs) | none; none | — | no |
| 24 | carry: earlier `done` cites `F/FINDINGS.md`, now partial | refused (rc 1) | refused (rc 1) | same |
| 25 | carry: cites `F/NOTES.md` | refused (rc 1) | carried (rc 0) | no (head stricter) |
| 26 | carry: cites `F/prototype/a.py` | refused (rc 1) | carried (rc 0) | no (head stricter) |
| 27 | carry: cites `F/README.mdx` | refused (rc 1) | carried (rc 0) | no (head stricter) |
| 28 | carry: cites `F/gate-report-x.txt` | carried (rc 0) | carried (rc 0) | same |
| 29 | Name collisions: the new globals (`CONFORMANCE_BOOKKEEPING`, `CONFORMANCE_EXCLUDES`, `INTERACTIVE_QUEUE_NAME`, `FEATURE_NOTES_NAME`, `FEATURE_CHECKPOINT_NAME`, `GATE_REPORT_GLOB`, `ARCHIVED_REPORT_NAME`) defined elsewhere in any `*.sh` | only in plan-runner-roots.sh | n/a | no |
| 30 | Definition order: `ESCALATIONS_DIR_NAME` (l.99), `AUDIT_REPORT_NAME` (200), `CONFORMANCE_REPORT_NAME` (258), `OWNER_BRIEF_NAME` (259), `OWNER_RULINGS_NAME` (272), `COST_FILES` (700) all come before the array (l.739). An unset one would have made a member empty, excluding the whole directory, which is the base's behaviour | all set | n/a | no |
| 31 | `ARCHIVED_REPORT_NAME` read before feature-close sources roots (l.251) | only at l.687, after it | n/a | no |
| 32 | End to end: head `self/tests/brief-conformance.sh` (Z3d: the close refuses a carry past a changed `FINDINGS.md`; Z3f: an ordinary feature's diff is byte-identical to the whole-directory exclude) | all checks passed | n/a | — |

Rows 1–28: `bash /tmp/plan-capture.EJm1ZP/scratch/pathspec.sh` and `bash /tmp/plan-capture.EJm1ZP/scratch/carry.sh`. Row 32: `bash /tmp/plan-capture.EJm1ZP/scratch/runtest.sh`.

The two pathspec sets compare as follows. Every head exclude is `<F>/<member>` and the base excluded `<F>/` whole, so the head's excluded set is a subset of the base's. The head's change list is therefore a superset of the base's (row 23). `conformance.py`'s `touched` is monotone in that list: an `any` over changed paths. So no carry that the base refused can be granted on the head (rows 24–28).

## Findings

| class | input | head result | base result | evidence |
|---|---|---|---|---|
| non-blocking | A deliverable named to match `gate-report*.txt` (e.g. `F/gate-report-findings.txt`, `F/gate-report/deep/a.txt`): hidden from the conformance diff, and its change does not stop a carry that cites it | excluded; carry goes on (rc 0) | excluded; carry goes on (rc 0) | `pathspec.sh` rows 17–18 and `carry.sh` row 28, on both copies |
| non-blocking | Implementer-written text in a feature-directory deliverable (e.g. `F/FINDINGS.md`) now reaches the conformance prompt | in the diff | not in the diff, but the same writer's text in any other file reaches it (`rootfile2` is in the base's diff) | `pathspec.sh` rows 1 and 22 (base: `git diff --name-only HEAD~1 HEAD -- . ':(exclude)self/features/demo/'` lists `rootfile2`) |

## Non-blocking findings

- **Pre-existing silent allow, the gate-report glob.** `GATE_REPORT_GLOB="gate-report*.txt"` is a pathspec without `glob` magic, so its `*` also matches `/`. Any file the implementer names `gate-report…txt` under the feature directory is left out of both the conformance diff and the carry-forward change lists: the whole subtree `gate-report<anything>/…/x.txt` included. Head and base give the same result, since the base left out the whole directory.
  - What the rule should do instead: match only the gate's own report name, either as an exact name or with `:(glob)` magic and no `/`-spanning match (e.g. `:(top,glob,exclude)<F>/gate-report*.txt`).
  - Better still, drop the member, since the gate writes its report beside the gate script and never into the feature directory.
  - File in `self/BACKLOG.md`.
- **Pre-existing capability (writer rule), deliverable text in the conformance prompt.**
  - Writer: the implementer, through a file they commit.
  - Head: the text of a deliverable kept in the feature directory, an injection attempt included, now reaches the model that writes the conformance verdict.
  - Base: the same writer gets the same outcome by putting the same text in any other committed file. `rootfile2` reaches the base's conformance diff in `pathspec.sh` row 22. The base's prompt carries the whole diff outside the feature directory.
  - What would close it: nothing specific to this diff. The conformance prompt already wraps the diff as data, and the close cross-checks against the review's acceptance table. Any hardening belongs to the conformance prompt for every diffed file, not to this exclusion list.

No blocking findings.
