# Notes: audit-stopping-rule

## Diagnosis (settled)

The security audit of a hook change kept blocking PRs. Since the 2026-11-16 ruling
("blocking is only a regression against the base") the records show four causes:

1. **The cap was a wall.** After 2 escalated audit rounds the coordinator had to stop and ask
   the owner, and `feature-close.sh` still refused anything but a clean audit, so the only
   ways out were a back-out round or a PR opened by hand (`orchestrator-move-length-cap`).
2. **"Same input" has no threat model.** `close-after-filing` rounds 2-4 escalated on
   `git replace`, `.git/info/grafts` and local git config tricks. Each report shows, in its own
   non-blocking rows (S4, A09, B08), that the same trick already gets the same outcome on the
   base by a neighbouring route: the capability was pre-existing, only the spelling was new.
3. **`stale` costs a round and counts toward the cap.** 5 of the 13 non-clean audit stamps
   since the ruling are `stale`: the review edited an audit path after the audit finished, and
   was never told an audit ran beside it.
4. Any change that deliberately relaxes a check has unbounded "more permissive" inputs, so an
   adversarial model always finds one more. Only a mechanical bound stops that: cause 1's fix.

## Rulings

- **A. The cap is an exit.** `AUDIT_ESCALATED_ROUND_CAP=2` and `audit_escalated_rounds`
  (`plan-runner-roots.sh`) count commits reachable from the judged head whose subject is
  exactly `<slug>: review round <digits>`, that changed `audit-report.md`, and whose copy opens
  `Verdict: escalated`; at the cap `feature-close.sh` goes on when the stamp is exactly
  `escalated`. Rationale: a mechanical bound is the only thing an adversarial auditor cannot
  argue past, and counting from git (not the stamps) is the trust the close already places in a
  round commit for the current report.
- **A. Every other audit check holds on the open path.** Head, pinned model, template as
  rendered, last writer of the report; the report must open `Verdict: escalated` there (a clean
  stamp with an escalated report, or the reverse, is refused); `stale` and unreadable stamps
  are refused as before. Rationale: the exit relaxes one decision (the verdict), not the
  evidence the verdict rests on.
- **A. The mark rides the deviations section, `pr.sh` is unchanged.** The close writes the
  report's `## Findings` section (heading excluded; every section of that name, as
  `audit_report_unclassed` reads them) to a temp file and exports its path as
  `AUDIT_OPEN_FINDINGS` (unset first, so a caller's value stands in for nothing);
  `conformance.py pr-body` puts a fixed lead line and the findings in the deviations section,
  which makes the existing `conformance.py deviations` call title the PR `[deviations] <slug>`.
  Rationale: no template-version bump for consuming repos. The price is a precondition: the
  close refuses at the cap when `pr.sh` is older than template-version 8, missing or not
  executable, or when `conformance.py` is not beside the script, naming which, because an older
  `pr.sh` would open an unmarked PR.
- **A. An escalated report with an empty `## Findings` is refused at the cap** (design call,
  not in the brief): the PR would carry no findings and, with no deviation, no mark. Fail
  closed, as everywhere in the audit checks.
- **A. `pr-body` on the open path, with and without `## Acceptance`.** With one, the findings
  follow the out-of-scope listing and any deviation text, and replace a `None` or a missing
  section; without one the report is kept as it is and its deviations section is replaced
  (`None`), extended, or created at the end. With the variable unset, or naming an empty or
  missing file, the output is byte for byte what it was.
- **A. `run-review.sh`'s last lines.** A clean review beside an escalated audit prints the
  count (`escalated audit rounds: N`) either way: below the cap the rework line as before, at
  it the close as the next step and that the PR carries the findings open and is marked. The
  count includes this round's commit; `stale` always takes the rework line.
- **B. A non-blocking class, `pre-existing capability`** (`templates/SECURITY_AUDIT.md`): an
  input more permissive on the head only together with a precondition the changed rule does
  not police, shown to get the same outcome on the base by any input; the evidence cell names
  the base command. Without that base run it stays `blocking`. Rationale: the regression
  rule compares what an adversary can DO on the head and on the base, and a new spelling of
  something they could already do is not a regression. Also: re-run each earlier blocking
  finding first. The `{{...}}` placeholders and the `## Findings` contract are untouched.
- **C. The review is told an audit ran beside it.** When an audit plan is queued in the pass
  (`AUDIT_PLAN_QUEUED`), the review prompt gains `REVIEW_AUDIT_NOTE` and the `audit_paths`
  list; without an audit it is byte for byte what it was; the audit and conformance prompts are
  unchanged. Rationale: 5 of 13 non-clean stamps were `stale` rounds from edits the review made
  without knowing.
- **D. Documents.** `LIFECYCLE.md` ("The security audit": the close paragraph, the new class,
  the cap rewritten as an exit; step 6's refusals and step 6.1), `ORCHESTRATION.md` (two
  places), `hooks/README.md` (its audit paragraph said the close refuses until clean), the
  root `README.md` rows, `templates/README.md`, `self/tests/README.md`, `self/BACKLOG.md`.
  `templates/plans/ORCHESTRATOR_BRIEF.md` does not describe the cap: unchanged.

## Existing assertions

- `security-audit.sh` C3 ("escalated: refused") stays true unchanged: one escalated round is
  below the cap. R4's "the pass names the rework" holds too: its message keeps the
  `the security audit is escalated` words.
- No document assertion quoted the old cap wording; the S8 assertions are new and pin its
  removal.

## Not built here (filed in `self/BACKLOG.md`)

- Re-running the audit inside the pass after a review edit; the entry is rewritten to what is
  left (a stale round still costs a round; one with a clean report no longer counts toward the
  cap).
- The three remaining proposals of the 2026-11-21 close rework: the conformance check
  advisory except on owned code, a required scope section in owner briefs, and a brief
  pre-approving a small budget of docs-only or merge-only rounds.

## Open questions

- A `stale` round whose report said escalated counts toward the cap, so a cap reached by
  escalated rounds ending in a `stale` stamp still needs one more audit round that ends
  `escalated` (or clean) before the exit opens. Deliberate: a stale stamp means the audit did
  not judge the tree the close would merge.
