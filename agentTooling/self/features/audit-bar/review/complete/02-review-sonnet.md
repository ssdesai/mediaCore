# 02 — review: audit-bar, round 2

Re-review of the rework of round 1, scoped to what round 1 left open. Written from
`../../escalations/01-review-opus.md` (escalated item 1) and `../../conformance-report.md`
as round 1 left it (item 2 `partial`), before the rework. "No findings" is a legitimate
verdict. The owner's brief is `../../OWNER_BRIEF.md`; round 1's review judged everything
else done, and this round does not reopen it unless the rework broke it.

## What the feature was supposed to do

The four owned items of the brief. Two were open after round 1:

- **Item 3, one discovery round.** Round 1 told a later round apart only by an
  `escalations/NN-audit-*.md` file, which exists only after an audit that was not clean, so
  a round following a CLEAN audit hunted freely again. The rework must make a round a later
  round whenever an earlier audit of the feature finished, clean or not, name evidence a
  clean audit leaves, and find the prior round's head from it. A test (D2) must hold that.
- **Item 2, the superset rule.** The brief's assertion is "the audit template states it, and
  the stub-`roots.py` fixture is reported non-blocking". Round 1 had only a hand-written
  report row. The rework must show a stub-`roots.py` fixture actually reported non-blocking
  by something that applies the rule, and still fail closed.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`. The rework alone is the diff since the `audit-bar: review stamps`
commit of round 1.

## Contracts to hold it to

- Everything in round 1's brief (`../complete/01-review-opus.md` → "Contracts to hold it
  to") still holds: the template's placeholders and report shape, the earlier template
  assertions, fail-closed wording, the docs agreeing with the template, the backlog entries.
- Any new script has its row in the README of its folder, is syntax-checked by
  `self/gate.sh`, uses named constants, and fails closed on input it cannot read.
- The rework changes no lifecycle script's behaviour (`run-review.sh`, `feature-close.sh`,
  `plan-runner-roots.sh`).
- The acceptance table has a row for each of the four owned items.

## Verdict
