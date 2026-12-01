# 02 — review: orchestration-classifier-gaps (round 2)

Round 1 judged this feature `clean` (`review/complete/01-review-opus.md`), and its security
audit and conformance check were clean too. One commit landed after it: `bbdec53` fills the
feature's own `README.md`, because `feature-close.sh` refused the template text. It adds the
title, the goal paragraph, the plans table and the deliberately-excluded list, and removes the
unused Levels and Contracts sections. Review that commit, and check that nothing else has
changed since round 1. "No findings" is a legitimate verdict.

## What the feature was supposed to do

The same four owner items as in round 1 (`OWNER_BRIEF.md`; round 1's brief has the details):
1. Docs for parallel features that edit the same files, and a rule for splitting a feature.
2. `feature-start.sh --orchestration` without `--owner-brief` is refused.
3. Repo names in the record classifier are normalized through one shared helper.
4. The classifier reads the union of every fence. A record with an unreadable fence is unclassifiable, and the start refuses it. The hook's G9 decision agrees with `roots.py`.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then run
`git diff origin/main...HEAD --stat`, then the full diff. For this round, read
`git diff fbfe941..HEAD` closely: `fbfe941` is round 1's stamps commit.

## Contracts to hold it to

- The README's goal paragraph, plans table and excluded list describe what `NOTES.md` and the
  diff do, and claim nothing the diff does not do.
- The machine-readable fence still names `slug`, `plans` and `branches`. Apart from the
  review's own bookkeeping, no code, test or other doc has changed since round 1.

## Verdict
