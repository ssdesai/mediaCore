# Owner brief — held-pr-no-merge-request

The owner's request (2026-11-21): fix the design causes of the `self/BACKLOG.md` items one at a
time, cleanly. This is the first half of the `[deviations]` redesign. Research
(the coordinator's session, 2026-11-21) found that the `[deviations]` mark gates nothing:
`feature-close.sh` step 4 calls `pr.sh --merge-request` whatever the PR's title or body say, so
under `PR_AUTO_MERGE=1` a PR that waits for the owner's word — open blocking audit findings at
the round cap, an owned item cleared by a ruling, or a reviewer's deviations — is merged by the
forge with no human in the path. `LIFECYCLE.md` rule 6, the audit cap's own `audit` line and
`ORCHESTRATION.md` all say such a PR waits for the owner at the merge; today only prose makes
that true. This feature only tightens. The second half (which lines hold a PR, the owner's
`[decide]` ruling, a "needs your decision" section) is the next feature and is not owed here.

## 1. The close never requests a merge for a PR that waits for the owner

`feature-close.sh` does not call `pr.sh --merge-request` when the PR it opened or updated is
one that waits for the owner's word — today, exactly the PRs titled `[deviations]` — and prints
one `skip` line saying the PR waits for the owner's decision and why (which of: ruled items,
open audit findings, the review's deviations). The decision "this PR waits" and the decision
"title this PR `[deviations]`" come from one computation, so the two can never disagree; it is
made from what the close already holds (the composed body and the judged head), never by
reading the title back from the forge. A close that goes on past the audit cap or past a
ruling must never be able to request the merge, including through a `pr.sh` older than
template-version 8 that does not mark. Assertion: with `PR_AUTO_MERGE=1`, a close whose PR is
marked (each producer: a ruling, the audit cap, a non-empty reviewer deviations section) sends
no merge request and prints the skip line; an unmarked clean close still sends it.

## 2. The docs say the harness never merges past the owner

`LIFECYCLE.md` (step 4 of the close, rule 6, the audit cap), `ORCHESTRATION.md` → "Rules",
`README.md` and every README of a folder touched state that the close never asks the forge to
merge a PR that waits for the owner, so `PR_AUTO_MERGE=1` merges only unmarked PRs. State the
residual plainly: a session or a person can still merge a marked PR by hand; the harness only
guarantees it never does so itself.

## Scope

- **Owned:** 1, 2.
- **Not owed:** which lines hold a PR, the `[decide]` / `[note]` classing of reviewer
  deviations, a "needs your decision" section, dropping BACKLOG and already-ruled lines from
  the deviations, a title count or a renamed prefix, a `pr.sh` template-version bump, draft
  PRs or labels — the next feature (`owner-decisions-section`).
- **Process:** starting the feature, the gate, the review, the close.
