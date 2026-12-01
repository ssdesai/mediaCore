# Notes: held-pr-no-merge-request

Rulings the implementer made where `OWNER_BRIEF.md` left the choice open, each with its
reason. Built direct (`AGENT_DIRECT.md`); tests first, in `self/tests/held-pr-no-merge-request.sh`.

## Rulings

- **R1. One decision, in `conformance.py`: `mark_state`.** The function `deviations` printed
  from is now named (`mark_state(body, owner_brief_present)`), and a new subcommand, `hold
  <report> [--conformance <f>]`, composes the body `pr-body` composes (same arguments, same
  `OWNER_RULINGS` / `AUDIT_OPEN_FINDINGS`) and asks that function. `pr.sh` reaches it through
  `deviations` for the title, the close through `hold` for the merge request. Why: the brief
  wants one computation and no read-back from the forge; a second implementation in bash
  would be a second decision. `pr.sh` is not edited and its version is not bumped.
- **R2. The close asks before it runs `pr.sh`,** with exactly what it is about to hand it
  (`PR_BODY`, the conformance report when there is an owner brief, the exported variables).
  Why: the answer then owes nothing to what the hook does or to the forge's title.
- **R3. The hold does not depend on the hook marking.** A `pr.sh` older than 8, or a
  customised one, opens the PR unmarked; where the review wrote deviations the close holds
  it all the same. This is the one place "held" is wider than "titled `[deviations]`", and
  only in the strict direction (rulings and the audit cap already refuse below version 8).
- **R4. A held or undecided PR is opened with `PR_AUTO_MERGE` out of the hook's
  environment.** A copy older than template-version 4 (or a customised one) asks for the
  merge on its open path, where step 4's hold comes too late. The close does not read the
  variable's value. An unheld PR is opened exactly as before, so a version-3 repo's
  auto-merge of clean PRs is unchanged. Not asked for by name; it is what "must never be
  able to request the merge, including through a `pr.sh` older than 8" needs.
- **R5. Fail closed, including with no `conformance.py` beside the script.** No helper, a
  failed `hold`, or empty output is read as held, with its own `skip` line ("could not
  decide"). Consequence: a fixture that copies `feature-close.sh` without `conformance.py`
  no longer gets a merge request — `self/tests/feature-lifecycle.sh` now copies it (X2, X6).
  A real checkout always has it (same subtree).
- **R6. Three reason strings, as the brief lists them:** `ruled items`, `open audit
  findings`, `the review's deviations`. The third covers everything in the section the close
  did not add — the reviewer's text, the conformance check's out-of-scope files, a section
  missing beside an acceptance table or under an owner brief. A finer split ("which lines
  hold a PR") is the next feature's (`owner-decisions-section`), so it was not made here.
- **R7. The `skip` line prints for every held PR, `PR_AUTO_MERGE` set or not.** The close
  does not read the flag, and the line is true either way.
- **R8. The hold is checked before the "pr.sh older than 4" skip,** so a held close prints
  one `skip` line, not two.
- **R9. `templates/plans/README.md` and `templates/README.md` got a sentence each** although
  no script under `templates/` changed: a consumer's generated `plans/README.md` is where
  `--merge-request` is described, and it would otherwise say the close always calls it.

## Deviations from the spec

- None in behaviour. One acceptance assertion was corrected after it was first committed
  (U1d): it expected an acceptance table with no deviations section and no owner brief to
  read `none`, but `pr-body` writes the section in as missing and `pr.sh` already marks such
  a PR; the test now asserts what the mark does, and U2 pins hold = mark over ten cases.

## Not done here

- `pr.sh`'s own `mark` line still says only that an orchestrator never merges the PR; the
  template is not edited by this feature (no version bump). The next feature owns the PR's
  wording.
- The whole gate was not run by the implementer (`AGENT_DIRECT.md` → "Long runs belong to
  the coordinator").
- This feature changes `feature-close.sh`, `conformance.py` and `self/gate.sh`, all audit
  paths, so its review round owes a security audit.
