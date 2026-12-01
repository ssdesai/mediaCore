# 03 — review: conformance-carry-forward (rework of security audit 02's findings)

Review the diff below against `self/features/conformance-carry-forward/OWNER_BRIEF.md` (the
owner's yardstick, items 1–4 owned), the contracts of round 1
(`review/complete/01-review-opus.md` → "Contracts to hold it to", all still in force) and the
round-3 contracts here. "No findings" is a legitimate verdict.

## What the feature was supposed to do

Rounds 1 and 2 reviewed clean; the security audit escalated in both and reached its round
cap, so the feature was closed as PR #182 with audit 02's findings open
(`escalations/02-audit-opus.md`). The owner then asked for this round to close them. All 17
blocking findings are in the carry-forward, of two kinds:

- **1. Rendered spellings outside round 2's fail list** (H1, H2, H3, H10, H4, H5, H7, H15):
  an HTML element or comment inside a changed file's name, a code span closed mid-name, a
  combining mark.
- **2. An anchor a longer, untracked name continues or ends with** (N1–N5, N11, N13, N15,
  N16): `docs/other.md~`, `,v`, `+old`, `%20x`, `.~1~`, a combining mark, an HTML tag, text
  after the closing backtick, `old.README.md`.

Round 3 replaces both lists with allowlists (`NOTES.md` R13). A carry rests on plain text
only (`plain`, `carries_nothing`, read on the raw evidence): printable ASCII less the fail
characters `*?[{\&<>`, a tab or newline, and outside ASCII a cased letter, a dash, a curly
quote or a maths sign; a backtick run with a name character on both sides refuses too. An
anchor (`anchor_names`) is a tracked path or file name with only the start, whitespace or an
opening bracket or quote before it (`ANCHOR_BEFORE`: no `/`, so a prefixed or absolute path
anchors nothing) and only closing punctuation or a `:line` suffix after it (`ANCHOR_AFTER`).

Excluded, as before: fixing FENCE_RE, `pr.sh` wording or a template-version bump, the
look-alike decisions heading, the audit bar, and the audit's non-blocking findings (F1, B14,
the Scope decoys), which are filed in `self/BACKLOG.md`.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff. Round 3's own change is `git diff 8e575e02...HEAD`; read that closely
and the rest only as far as the round-3 change touches it.

## Contracts to hold it to

- **Every blocking input of audit 02 is refused on the head.** H1, H2, H3, H4, H5, H7, H15,
  N1, N2, N3, N4, N5, N11, N13, N15 and N16 each have a case in
  `self/tests/brief-conformance.sh` (V1o, V1p) that fails on `8e575e02` and passes on the
  head (H10 is H2's shape with another tag); the tests were committed alone, before the fix.
- **The fix only narrows.** Nothing refused on round 2's head carries now. The plain carry
  still works: V1a, V1k, V1n, the two positive V1p cases (anchors in brackets, quotes and a
  code span with a line range; prose with an accented letter, a dash, curly quotes and an
  arrow) and V2 through the real `feature-close.sh`.
- **Allowlists, not lists.** `plain` and `ANCHOR_BEFORE`/`ANCHOR_AFTER` say what is allowed;
  say so if you can name a character or a neighbour they allow that renders as, or
  continues, another file's name.
- **Docs follow.** `LIFECYCLE.md` rule 3, the root `README.md` row of `conformance.py`,
  `self/tests/README.md`, and the feature's `NOTES.md` (R13) say what the code now does.
  Named constants for every magic value (`CONVENTIONS.md`).
- **Earlier deviations still stand unless this round changed them.** Round 2's report
  (`git show 816a30a6:self/features/conformance-carry-forward/review-report.md`) lists the
  deviations the PR shows the owner. This report replaces it, so carry each line into your
  `## Deviations from the brief` section with its tag, reworded only where round 3 changed
  the fact (the round-2 line on `\` and `&` is now the wider plain-text rule: evidence in a
  caseless script, with an emoji or an ellipsis character, or naming its file only under an
  absolute or other prefix carries nothing — `NOTES.md` R13, the builder's choice).
- `conformance.py` is an audit path: a security audit runs beside this review and judges the
  audit paths; list any edit you would make there as a suggestion.

## Verdict
