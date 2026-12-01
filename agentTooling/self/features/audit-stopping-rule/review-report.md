Verdict: clean

# Review — audit-stopping-rule

## What the batch was supposed to do

Three changes, and nothing else:

- **A. The round cap is a way to close.** When the latest audit stamp is exactly `escalated` and git shows at least `AUDIT_ESCALATED_ROUND_CAP` (2) escalated audit rounds, `feature-close.sh` carries on instead of refusing. Every other audit check still runs. The report's `## Findings` reaches `pr.sh` as `AUDIT_OPEN_FINDINGS`, `conformance.py pr-body` adds it to the deviations section, and the PR is titled `[deviations]`. When the cap is reached, `run-review.sh` names the close as the next step.
- **B. A new non-blocking class, "pre-existing capability", in `templates/SECURITY_AUDIT.md`.** It counts as non-blocking only if the auditor runs the same precondition on the base and gets the same outcome; without that run the finding stays blocking. A re-audit re-runs the earlier blocking findings first.
- **C. The review prompt is told about the audit.** When an audit is queued in the pass, the review prompt says that editing an audit path stamps the audit stale.

## Whether it does

It does. Checked against each contract in the brief:

- **Nothing below the cap is looser.** `AUDIT_OPEN` is set only when the verdict is `escalated` *and* the count is at or above the cap. A `stale` stamp, an unreadable verdict, any other verdict, or a count below the cap still goes to the refusal. Apart from the count, that refusal is the same as before. C3 ("escalated: refused") is unchanged, and `NOTES.md` → "Existing assertions" accounts for it. One message wording changed (the head-mismatch refusal dropped the word "clean"), and no test asserted on it.
- **The open path keeps the evidence.** The open path still checks:
  - the stamp head against the judged head;
  - the pinned model;
  - the plan against the template as rendered;
  - that the report was last written by a `<slug>: review round N` commit.

  The only change is that the report must now open with `Verdict: escalated` (`AUDIT_REPORT_WANTED`). The findings come from `git show $JUDGED_HEAD:…`, not from the working tree. `audit_escalated_rounds` reads only git: `git log … -- :(top)<rel>` plus `git show sha:path`. `AUDIT_OPEN_FINDINGS` is `unset` before anything decides it, and test S2 checks that a value set by the caller does not get through. An escalated report with an empty `## Findings` is refused.
- **The PR is always marked on the open path.** `compose_body` and `compose_body_without_acceptance` handle every shape: with or without an acceptance section, and a deviations section that is non-empty, `None`, or missing. P1 checks each shape against `conformance.py deviations`. P1 also checks byte-identical output when the variable is unset, empty, or names an empty or missing file.
- **The template still renders and still matches.** No placeholder and no part of the `## Findings` contract changed. The new class fails closed: without a base run it stays blocking.
- **The review prompt is unchanged when no audit runs.** `audit_block` is empty unless `AUDIT_PLAN_QUEUED` is set. The audit prompt is built by a different builder, and S7 checks both cases.
- **Tests exist for A, B and C.** S1–S8 are in `security-audit.sh` and P1 is in `brief-conformance.sh`, each with rows in `self/tests/README.md`. They use no model and no network.
- **The documents agree with the code.** No document still says the coordinator stops at the cap, that the owner rules which findings move to the BACKLOG, or that a capped feature needs a back-out round. The only remaining matches are the two lines that now say the opposite (`LIFECYCLE.md:449`, `ORCHESTRATION.md:319`).
- **Gate:** green. No check is listed as skipped.

## Fixed in this pass

None.

## Escalated to the next round

None.

## Suggestions (not applied — under audit paths, so an edit would stamp the audit stale)

- `feature-close.sh`, both `trap` lines (around lines 475 and 635): `${AUDIT_OPEN_FINDINGS_FILE:-}` is not quoted. If `TMPDIR` contains a space, `rm -f` gets the path in pieces: the temp file stays behind, and `rm` is handed partial paths it was never meant to see. The fix is `${AUDIT_OPEN_FINDINGS_FILE:+"$AUDIT_OPEN_FINDINGS_FILE"}`. This is minor and only happens with an unusual `TMPDIR`.
- `audit_escalated_rounds` counts only round commits that *change* `audit-report.md`. A re-audit that writes a report byte-identical to the previous one would therefore not count as a round. This matches the rule as the brief states it ("commits … that change the feature's audit-report.md"), so it is not a deviation. It is worth knowing if the count ever seems one short.

## Deviations from the brief

None
