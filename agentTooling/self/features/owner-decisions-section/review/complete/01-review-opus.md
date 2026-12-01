# 01 — review: owner-decisions-section

Review the diff below against `self/features/owner-decisions-section/OWNER_BRIEF.md` (the
owner's yardstick, items 1–5 owned) and the contracts listed here, written before the build
from the brief, not from the builder's report. "No findings" is a legitimate verdict.

## What the feature was supposed to do

Split what holds a PR from what is only a note. Today one `## Deviations from the brief`
section and one `[deviations]` title prefix carry the reviewer's free text, conformance's
out-of-scope files, a missing section with an owner brief / the fallback body, every
`rulings.md` row (`OWNER_RULINGS`) and the audit's open findings at the cap
(`AUDIT_OPEN_FINDINGS`). After this feature:

- The PR body opens (after `## Acceptance`) with a harness-composed `## Needs your decision`
  section, never copied whole from a report. Each line is tagged by kind: `audit finding`
  (open at the cap), `ruling` (each `rulings.md` row: ruling, reason, the conformance check's
  answer, the review's own answer, and the provenance of the commit that last wrote the file,
  labelled self-reported), `reviewer: decide`. It reads `None` when empty.
- Only that section being non-empty marks the title `[deviations]` and holds the PR (no merge
  request under `PR_AUTO_MERGE=1`, #180's hold). `## Deviations from the brief` stays below it
  as notes.
- The review prompt asks each deviation line to open `[decide]` or `[note]` and defines
  `[decide]` (observably different from the brief's words, or behaviour the brief did not ask
  for, with no recorded ruling covering it). An untagged line reads as `[decide]`; a missing
  deviations section on a feature with an owner brief still holds. `[decide]` lines are copied
  into the decisions section; `[note]` lines and conformance's out-of-scope files are notes only.
  **This loosening — a `[note]`-only deviations section no longer marks or holds — is the
  owner's ruling (owned item 2), not a regression.**
- Conformance's out-of-scope listing omits the repo's BACKLOG file; the review prompt says the
  section is not for `rulings.md` items, BACKLOG entries, test ids and fixtures, or cosmetic edits.
- Every ruling cell the PR body renders is escaped or code-spanned so HTML in it (`<!--` above
  all) cannot hide anything after it; the check's answer and provenance come before free text.
  Closes the `self/BACKLOG.md` entry "A ruling's free text can hide the PR listing that makes it
  visible".
- Docs: `LIFECYCLE.md`, `ORCHESTRATION.md` → "Rules" (never merge a PR whose "Needs your
  decision" is not `None` without the owner's typed word in its own session, put that section to
  the owner verbatim; notes-only PRs merge under the standing rule with the notes quoted in the
  orchestration record), `README.md`, every touched folder's README, `self/BACKLOG.md`.

Excluded (not owed): a count in the title or a renamed prefix (`[deviations]` stays), a
`pr.sh` template-version bump, labels or draft PRs, proving a ruling's provenance, dropping
rulings both checks call done from the hold, the audit's per-PR / periodic split.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- **Tests first, and they discriminate.** Acceptance tests committed first as
  `owner-decisions-section: acceptance tests`, failing on `origin/main`'s code and passing on
  the head (run them, or reason concretely from the diff), for: a `[note]`-only reviewer
  section → PR unmarked and, under `PR_AUTO_MERGE=1`, the merge requested; a `[decide]` line,
  and separately an untagged line → marked and held, the line in the decisions section; a
  missing section with an owner brief → held; a ruling alone → in the section tagged as a
  ruling with the check's actual answer and provenance; the audit cap alone → findings in the
  section, marked and held; a ruling whose Reason is `docs are enough <!--` → every later line
  and section of the body still renders (nothing after it sits inside an open HTML comment).
  Every new test file has its `self/tests/README.md` row and its `self/gate.sh` line.
- **One computation.** The title mark (`conformance.py deviations`, read by `pr.sh`) and the
  close's hold (`conformance.py hold`) are still one function over the same composed body; find
  any path where they could disagree.
- **No seeded-template edit.** A seeded v8 `templates/plans/pr.sh` in a consuming repo needs no
  edit and no version bump; the change is in what `conformance.py` reads. Any edited
  `templates/plans/*` file follows the `TEMPLATE_VERSIONS` rule.
- **Fail closed.** The classing parser treats an untagged line, an unknown tag, or a malformed
  section as `[decide]`; a missing section with an owner brief holds; `hold` failing or printing
  nothing still holds (as on base). The decisions section is composed by the harness from the
  inputs, so a report cannot write `## Needs your decision: None` and suppress it.
- **Only the owner's loosenings.** Nothing is less strict than `origin/main` except (a) a
  `[note]`-only reviewer section / conformance out-of-scope files no longer marking or holding
  (owned item 2) and (b) the BACKLOG file dropped from the out-of-scope listing (owned item 3).
  Any other loosening — a ruling, an audit finding at the cap, a `[decide]` or untagged line, a
  missing section that no longer holds — is a finding.
- **No prompt tells a model a ruling means "do not judge".** The review and conformance prompts
  still judge ruled items.
- **Docs.** `LIFECYCLE.md`, `ORCHESTRATION.md` → "Rules", `README.md`, touched READMEs and
  `self/BACKLOG.md` (the `<!--` entry closed) state the new section and rule.
- **Conventions.** Named constants for magic values; READMEs current; rulings recorded in the
  feature's `NOTES.md`.

## Verdict
