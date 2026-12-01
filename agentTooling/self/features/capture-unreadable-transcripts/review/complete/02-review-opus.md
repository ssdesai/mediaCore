# 02 — review: capture-unreadable-transcripts, round 2

Round 1 came back clean (`review/complete/01-review-opus.md`, the archived report in
`review-report.md`). Before #200 merged, the owner asked, through the orchestrator, for one fix
round. Review this round's change against that request and against round 1's contracts, which
still hold. Read `OWNER_BRIEF.md` first, then the diff. "No findings" is a legitimate verdict.

## What the feature was supposed to do

Round 1's three items still hold:

1. `--claim-check` names every unreadable transcript it meets and refuses on its own exit code,
   which `feature-close.sh` refuses on. `--allow-unclaimed` does not pass it.
2. `--list-sessions` and `--list-subagents` exit 0 over an unreadable file, naming it in a
   warning.
3. A local close and a cloud close treat a claimed session's unreadable second copy alike.

The owner's round-2 request:

1. **Narrow exit 8.** Round 1 refused on an unreadable transcript anywhere the auto-claim
   scans, which is every project folder on the machine. So one bad delegate transcript from
   any repo blocked every close. Exit 8 must now fire only for an unreadable file the capture
   could claim for THIS feature:
   - a file in this repo's own project directories;
   - a copy of a session this feature claims or pins;
   - a delegate transcript whose brief header names this feature.

   Any other unreadable file is a named `WARN` line only, and the close goes on. Exit 7 is
   unchanged.

   Tests:
   - an unreadable transcript in another repo's project directory warns, and the close goes on;
   - one in this repo's directory, or a claimed session's copy, still refuses with 8.

   `NOTES.md` is corrected where round 1 understated the scan.
2. **One backlog entry** filed in `self/BACKLOG.md`, directly after "The gate runs its 263
   checks one after another…": "A start gate re-runs on a tree another session has already
   gated green." The orchestrator supplied its text verbatim.

Excluded: the sibling `conformance-parser-hardening`'s work; `analysis/conformance.py`. If
`origin/main` moved, the branch carries a `feature-sync.sh` merge commit. That merge is not
this round's change. Judge it only for both sides being kept in `feature-close.sh`.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff. This round's own change is the commits after
`capture-unreadable-transcripts: review stamps` and the close's cost records, not the merge.

## Contracts to hold it to

- **Which files block.** `claimable_unreadable(path, repo_dirs, claimed_sessions,
  claimed_subagents)` decides it, from the path alone:
  - under a `find_transcript_dirs` directory;
  - `<id>.jsonl`, or `<id>/subagents/…`, for an id the dry run claims or the manifest pins;
  - `agent-<id>.jsonl` for a delegate the dry run claims or pins.

  Everything else goes to `warn_unreadable_elsewhere`: one `WARN:` line per file, and the
  check goes on.

  `NOTES.md` says why a delegate "whose brief header names this feature" cannot be identified
  when its file is unreadable. Judge whether that reasoning, and the path-based rule, meet the
  owner's request.
- **Exit codes.** Exits 5, 6, 7 and 8 keep their numbers and their order: 7, then 8, then 6,
  then 5/0. `CLAIM_CHECK_UNREADABLE_EXIT` still equals `CLAIM_CHECK_UNREADABLE_RC` (UUc).
- **The claim check still writes nothing.** The new dry-run keys, `pinned_sessions` and
  `pinned_subagents`, are read only by `claim_check`.
- **Tests.**
  - `self/tests/capture-guard.sh`: 19s–t still refuse with 8 for the walked directory's file,
    the claimed session's copy elsewhere and the delegate beside it; new 19x expects a `WARN`
    and exit 0 for another repo's delegate.
  - `self/tests/feature-lifecycle.sh` UU: UUa–c (a claimed copy refuses); new UUe (an
    unreadable file in the repo's own directory refuses); UUd and UUf (another repo's
    delegate warns, and the close opens its PR).
- **Docs.** `analysis/README.md`, `LIFECYCLE.md`, `self/tests/README.md`, `feature-close.sh`'s
  comments and the feature's `README.md`/`NOTES.md` describe the narrowed rule. The new
  `self/BACKLOG.md` entry sits where the request said.

## Verdict
