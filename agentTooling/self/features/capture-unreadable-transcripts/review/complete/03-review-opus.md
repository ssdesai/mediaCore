# 03 — review: capture-unreadable-transcripts, round 3

Round 2 escalated (`escalations/02-review-opus.md`). This round is the rework of its two items.
Review the change against that escalation, against round 2's brief
(`review/complete/02-review-opus.md`), and against the owner's round-2 request, which still
holds. Read `OWNER_BRIEF.md`, the escalation, then the diff. "No findings" is a legitimate
verdict.

## What the feature was supposed to do

The owner's round-2 request still holds. Exit 8 fires only for an unreadable file the capture
could claim for THIS feature:
- a file in this repo's own project directories;
- a copy of a session this feature claims or pins;
- a delegate transcript whose brief header names this feature.

Any other unreadable file is a named `WARN` line, and the close goes on. Exit 7 is unchanged.

Round 2's escalation asked for two items:

1. **Owner case (c), by its header.** A delegate whose file is not UTF-8 but whose brief
   header is still legible (one bad byte past the first record) and names this feature must
   block with exit 8. Read its bytes with bad bytes replaced, keep each line that still
   parses, apply `brief_feature_of`, and compare with `same_feature_ref`. A file that cannot
   be opened at all stays a WARN.

   Correct `NOTES.md`, `LIFECYCLE.md` and `analysis/README.md` where they said such a header
   "cannot be read".

   Test: under another repo's project directory, a delegate whose first line is a brief
   header naming the feature, followed by a line that is not UTF-8, exits 8 and is named. 19x
   stays as the counter-case.
2. **Pinned delegate.** A `capture-guard.sh` case: a delegate the manifest pins, whose
   unreadable `agent-<id>.jsonl` sits under another repo's session that nothing claims,
   exits 8.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff. This round's own change is the commit after round 2's
`review stamps` commit.

## Contracts to hold it to

- **The lossy read.**
  - `lossy_brief_feature(path)` returns `(repo, slug)`, or None. It is None on `OSError`, or
    when no first-line header can be read.
  - It decodes with `errors="replace"` and skips any line that does not parse.
  - `split_unreadable(..., own=(repo_name, slug))` applies it only to `agent-*` files that
    `claimable_unreadable` leaves out, and compares by `same_feature_ref`.
  - Both of `claim_check`'s calls pass `own`.
- **Two direct reads now go through `read_transcript_copy`:** the pinned-delegate fallback
  (`find_pinned_anywhere`'s hit, which is skipped when it cannot be read) and
  `fallback_parent_collision`'s read of a runner parent. Both called `load_transcript_lines`
  directly, so an unreadable pinned delegate crashed the claim check with exit 1.

  Judge whether skipping such a pin, with a warning, is right for the capture proper. Round
  1's rule: the capture warns and skips, and the claim check is the stop.
- **Unchanged from round 2:** exits 5/6/7/8 keep their numbers and their order (7, 8, 6,
  5/0). `CLAIM_CHECK_UNREADABLE_EXIT` still equals `CLAIM_CHECK_UNREADABLE_RC` (UUc). The
  claim check writes nothing.
- **Tests.** `self/tests/capture-guard.sh`: 19x warns, 19y refuses with 8 (header names
  the feature), 19z refuses with 8 (pinned delegate). 19s–w unchanged. `feature-lifecycle.sh`
  UU is unchanged and still passes.
- **Docs.** `analysis/README.md`, `LIFECYCLE.md`, `self/tests/README.md`, `feature-close.sh`'s
  comment and the feature's `README.md`/`NOTES.md` describe the header rule.

## Verdict
