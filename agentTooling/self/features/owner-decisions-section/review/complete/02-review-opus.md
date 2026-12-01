# 02 — review: owner-decisions-section (rework of the security audit's findings)

Review the diff below against `self/features/owner-decisions-section/OWNER_BRIEF.md` (the
owner's yardstick, items 1–5 owned), the contracts of round 1
(`review/complete/01-review-opus.md` → "Contracts to hold it to", all still in force) and the
round-2 contracts here. "No findings" is a legitimate verdict.

## What the feature was supposed to do

Round 1's review came back clean; its security audit escalated two blocking findings
(`escalations/01-audit-opus.md`), both inputs where a line the owner's ruling says holds did
not hold on the head while `origin/main` held it:

- **F1** — a `[decide]` line, or a line with neither tag, placed under a `[note]` entry other
  than as a top-level bullet or a tagged nested bullet was swallowed into the note: an
  indented or tab-indented line, a line after a blank line indented four spaces, a line in a
  fenced block, a line behind `>`, a line after a `---` rule, a bare untagged continuation
  line (audit inputs C7–C12, C20, C42, C44, C48). Round 1's review fixed the tagged-line
  cases (`opens_with_class_tag`, test U2h); the fenced, blockquoted and untagged cases remain.
- **F2** — a second `## Deviations from the brief` section in the report was never classed
  (C50).

Round 2 makes the classing follow the owner's ruling literally: **each line is classed on its
own** (owned item 2, "A line with neither tag reads as `[decide]`"; the review prompt asks for
deviations "one per line"). Every non-blank line of every deviations section — whatever its
indentation, bullet, blockquote or fence — that does not itself open `[note]` is a
`reviewer: decide` line that marks and holds. Fence delimiter lines and a horizontal rule are
not exempt unless the rework argues that dropping them cannot hide a line (it fails closed
either way). Every section of that name is classed. The audit's intended loosenings stay
intended: C4, C14–C16, C19, C32, C33, C47.

Excluded, as in round 1: a title count or renamed prefix, a `pr.sh` template-version bump,
labels or draft PRs, proving provenance, dropping done-rulings from the hold, the audit's
per-PR / periodic split.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff. Round 2's own change is `git diff decbb30...HEAD`.

## Contracts to hold it to

- **Every audit input reproduces as the audit's table now expects.** C7–C12, C20, C42, C44,
  C48 and C50 hold on the head (hold prints `the review's deviations`, the composed body's
  mark is `non-empty`, the line is in `## Needs your decision`); C1–C6, C13, C17, C18,
  C21–C31, C34–C41, C43, C45, C46, C49 keep the audit's head result; the intended loosenings
  (C4, C14–C16, C19, C32, C33, C47) stay unheld. Each finding input has a test in
  `self/tests/owner-decisions-section.sh` that fails on `decbb30` and passes on the head.
- **No new loosening.** Nothing holds less than at `decbb30` or than on `origin/main`, except
  the owner's items 2 and 3.
- **Mark and hold still one computation** over the same composed body; no path where they
  disagree.
- **A `[note]`-only section still does not hold** — the rework must not restore base's
  behaviour wholesale; a section of only lines that each open `[note]` is unmarked and, under
  `PR_AUTO_MERGE=1`, requests the merge.
- **The review prompt's wording matches the parser** (one class per line; a wrapped line
  without its own `[note]` holds), and `NOTES.md` R4 is updated to the new rule.
- **Conventions.** Named constants; `self/tests/README.md` row current; rulings in `NOTES.md`.

## Verdict
