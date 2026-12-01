# 01 — review: held-pr-no-merge-request

Review the diff below against `self/features/held-pr-no-merge-request/OWNER_BRIEF.md` (the
owner's yardstick, items 1–2 owned) and the contracts listed here, written before the build
from the brief, not from the builder's report. "No findings" is a legitimate verdict.

## What the feature was supposed to do

Make the `[deviations]` mark gate the merge request, not just the title:

- `feature-close.sh` step 4 no longer calls `pr.sh --merge-request` for a PR that waits for
  the owner's word — today exactly the PRs titled `[deviations]`: a `rulings.md` ruling
  (`OWNER_RULINGS`), the audit round cap with open findings (`AUDIT_OPEN_FINDINGS`), or a
  non-empty review `## Deviations from the brief` section (plus conformance's out-of-scope
  files, a missing section with an owner brief, the fallback body with an owner brief).
  Instead it prints one `skip` line saying the PR waits for the owner's decision and which
  reason(s) hold it.
- The "held" decision and the "title it `[deviations]`" decision come from one computation
  over what the close already holds (the composed body / judged head), never from reading the
  title back from the forge.
- A close that went on past the audit cap or past a ruling can never request the merge,
  including through a seeded `pr.sh` older than template-version 8 that does not mark.
- An unmarked clean close still requests the merge as before.
- Docs: `LIFECYCLE.md` (close step 4, rule 6, the audit cap), `ORCHESTRATION.md` → "Rules",
  `README.md` and every touched folder's README say the close never asks the forge to merge a
  PR that waits for the owner, so `PR_AUTO_MERGE=1` merges only unmarked PRs — and state the
  residual: a session or person can still merge a marked PR by hand.

Excluded (not owed): which lines hold a PR, `[decide]`/`[note]` classing, a "needs your
decision" section, dropping BACKLOG/already-ruled lines from the deviations, a title count or
renamed prefix, a `pr.sh` template-version bump, draft PRs or labels.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- **Tests.** Acceptance tests committed first as `held-pr-no-merge-request: acceptance tests`.
  With `PR_AUTO_MERGE=1`, each marking producer — a ruling, the audit cap, a non-empty
  reviewer deviations section — yields no merge request and the skip line; an unmarked clean
  close still requests the merge. Check the tests fail on `origin/main`'s code and pass on the
  head (run them, or reason concretely from the diff). Every new test file has its
  `self/tests/README.md` row and its `self/gate.sh` line.
- **One computation.** The title mark and the hold are decided by the same function; find
  any path where they could disagree (e.g. the close recomputing from different inputs than
  `pr.sh` used, or reading forge state).
- **No bypass.** No path — an older `pr.sh`, a re-run close, a capture refusal, an absent
  `conformance.py`/body, an error in the decision itself — lets a marked close request the
  merge. A failure to decide must fail closed (no merge request), never open.
- **Only tightens.** Nothing is less strict than `origin/main`; no consuming-repo template
  (`templates/plans/pr.sh` or other seeded file) requires an edit by the consuming repo, and
  any edited `templates/plans/*` file follows the `TEMPLATE_VERSIONS` rule.
- **Docs.** `LIFECYCLE.md`, `ORCHESTRATION.md`, `README.md` and touched READMEs state the rule
  and the residual (a person or session can still merge by hand).
- **Conventions.** Named constants for magic values; READMEs current for every touched folder;
  rulings recorded in the feature's `NOTES.md`.

## Verdict
