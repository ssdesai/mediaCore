# 02 — review: conformance-carry-forward (rework of the security audit's findings)

Review the diff below against `self/features/conformance-carry-forward/OWNER_BRIEF.md` (the
owner's yardstick, items 1–4 owned), the contracts of round 1
(`review/complete/01-review-opus.md` → "Contracts to hold it to", all still in force) and the
round-2 contracts here. "No findings" is a legitimate verdict.

## What the feature was supposed to do

Round 1's review came back clean (`escalations/` holds no review report); its security audit
escalated (`escalations/01-audit-opus.md`) with two blocking findings, both inputs where the
carry-forward carried a conformance downgrade that `origin/main` refuses:

- **1. A spelling that renders as a changed file's name was not seen as about it** (audit
  inputs C6, E1–E4, E6): a Markdown backslash escape (`hooks/x\_y.sh`), an HTML character
  reference (`fr&#111;b.sh`), a zero-width space or soft hyphen inside the name.
- **2. The anchor accepted a tracked path that was only the front of a longer, untracked
  name** (R4, R10, R11): `docs/other.md.bak`, `docs/other.md/notes.txt`, `README.md.orig`.

Round 2 closes both fail-closed, as the owner ruled for globs: evidence holding a backslash,
an `&` or a Unicode format character (category Cf) carries nothing (`carries_nothing`), and
the anchor is a tracked file named whole (`anchor_names`: nothing that continues the name may
follow it; a sentence's full stop or a `:12` suffix still may). It also bounds the round
budget's cap (the audit's non-blocking BA: `ROUND_BUDGET_MAX_CAP`), and files the audit's
other non-blocking findings (F1, B14, D6–D12, D14) in `self/BACKLOG.md`.

Excluded, as in round 1: fixing FENCE_RE, `pr.sh` wording or a template-version bump, the
look-alike decisions heading in the acceptance section, the audit bar; and binding a round
commit to its pass (the filed F1/B14 entry).

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff. Round 2's own change is `git diff 9d6535b5...HEAD`; read that closely
and the rest only as far as the round-2 change touches it.

## Contracts to hold it to

- **Every blocking audit input is refused on the head.** C6, E1, E2, E3, E4, E6, R4, R10 and
  R11 each have a case in `self/tests/brief-conformance.sh` (V1m, V1n) that fails on
  `9d6535b5` and passes on the head; the tests were committed alone, before the fix.
- **The fix only narrows.** No input the audit's table shows refused on round 1's head is
  carried now. A name before a full stop or a `:line` suffix still anchors (V1n), and the
  plain carry (V1a, V1k, V2 through the real close) still passes.
- **The cap is bounded.** A `Round budget` cap above `ROUND_BUDGET_MAX_CAP` refuses the brief
  in `scope`, `items` and `round-budget` (`self/tests/owner-brief-scope.sh`).
- **The non-blocking findings are filed** in `self/BACKLOG.md`, each with what it is, its fix
  and an assertion: F1 and B14 (a round found by a commit subject anyone can type), and the
  Scope decoys D6–D12 and D14.
- **Docs follow.** `LIFECYCLE.md` rule 3 and "The round budget", the root `README.md` row of
  `conformance.py`, `self/tests/README.md`, `conformance.py`'s own docstring and the
  feature's `NOTES.md` (R11, R12) say what the code now does. Named constants for every
  magic value (`CONVENTIONS.md`).
- **Round 1's deviations still stand unless round 2 changed them.** Round 1's report
  (`git show 2174119d:self/features/conformance-carry-forward/review-report.md`) listed three
  `[decide]` and two `[note]` deviations. This report replaces that one and is what the PR
  shows the owner, so carry each of those lines into your `## Deviations from the brief`
  section with its tag, reworded only where round 2 changed the fact, and add round 2's own:
  the cap bound of 20 is the builder's number (`NOTES.md` R12), and evidence holding `\` or
  `&` now carries nothing (R11).
- `conformance.py` is an audit path: a security audit runs beside this review and judges the
  audit paths; list any edit you would make there as a suggestion.

## Verdict
