# 03 — review: orchestration-classifier-gaps (round 3: the merge of main)

Round 2 judged this feature `clean` (`review/complete/02-review-opus.md`). After the close,
`./feature-sync.sh` merged origin/main (`bafaa70`, PR #198 `round-integrity`) into the branch
as `910e323`. Git merged it with no conflicts and nothing was resolved by hand. The full gate
is green on the merged tree. Review the merge: check that this feature's changes and #198's
changes coexist, with nothing lost and nothing contradicting. "No findings" is a legitimate
verdict.

## What the feature was supposed to do

The same four owner items as before (`OWNER_BRIEF.md`; round 1's brief has the details):
1. Docs for parallel features that edit the same files, and a rule for splitting a feature.
2. `feature-start.sh --orchestration` without `--owner-brief` is refused.
3. Repo names in the record classifier are normalized through one shared helper.
4. The classifier reads the union of every fence. An unreadable fence is unclassifiable and refused. The hook's G9 decision agrees with `roots.py`.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then run
`git diff origin/main...HEAD --stat` and read the full diff. For this round:
- `git diff a1e3331 910e323` is what main brought in;
- `git show --cc 910e323` is the merge.

## Contracts to hold it to

- **Files both sides touched:** `LIFECYCLE.md`, `self/BACKLOG.md` and `self/tests/brief-conformance.sh`. Each holds both sides.
  - `LIFECYCLE.md` holds this feature's step-2 rule that `--orchestration` requires a brief and its legacy-record paragraph, beside #198's round-integrity text.
  - `self/BACKLOG.md` keeps this feature's removals of five entries and its new G9 entry, beside #198's removals. No entry was resurrected.
  - `self/tests/brief-conformance.sh`: this feature's S1f checks and #198's E1/F1/G1l/G1m checks are all present, and no test id is duplicated.
- **Files this feature must not edit:** `plan-runner-roots.sh`, `run-review.sh` and `feature-close.sh`. They differ from main only by what #198 brought in.
- **The earlier rounds' contracts still hold:**
  - the one classifier, `roots.legacy_record_claim`;
  - the hook and `roots.py` agree (R15, `CLASSIFIER_AGREES`);
  - `shared_rules.py` stays stdlib only.

## Verdict
