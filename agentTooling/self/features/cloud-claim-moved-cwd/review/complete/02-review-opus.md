# 02 — review: cloud-claim-moved-cwd, round 2 (the sync with #194)

Round 1 came back clean on the feature as built (`../complete/01-review-opus.md`). Since
then `origin/main` moved: #194 (gate-speed, merge commit 324060e) was merged into this
branch by `feature-sync.sh` (commit "cloud-claim-moved-cwd: merge origin/main"), and the
feature was adapted to it. Review that merge and what followed it, against the owner's
request (`../../OWNER_BRIEF.md`) and round 1's contracts, which still hold. "No findings" is
a legitimate verdict.

## What the feature was supposed to do

Everything round 1's brief states (`../complete/01-review-opus.md`, "What the feature was
supposed to do" and "Contracts to hold it to"): a cloud implementer whose working directory
moved is claimed by its feature, every copy merged and priced as one; one owner per session;
the cloud close refuses, naming `manifest.py pin-session`, while its own implementer session
is unclaimed.

Round 2 adds, because #194 made the capture skip a transcript copy it cannot read (with a
warning, `read_transcript_copy`), including inside `--claim-check`:

1. **The sync keeps both sides.** #194's transcript loading in `analysis/capture_planning.py`
   (`read_transcript_copy`, `load_session`/`merge_session_copies` taking pre-read lines,
   `session_subagents`) is intact, and this feature's `--claim-check --own-session` still runs
   through it.
2. **An unreadable copy of the closing session's own transcript never passes as claimed.**
   `--claim-check --own-session` exits 7 (`CLAIM_CHECK_OWN_UNREADABLE_EXIT`) naming each
   unreadable file, claimed or not, and `feature-close.sh` refuses on it
   (`CLAIM_CHECK_OWN_UNREADABLE_RC`), `--allow-unclaimed` or not, naming the remedy.
3. **`routing.load_lines` skips bytes that are not UTF-8** as it skips an `OSError`, so
   `routing.load_session_lines` (and through it `--pinnable` and `session-start`) treats an
   unreadable copy as #194's loader does rather than raising.
4. **#194's test rule holds**: a pipe into a quiet `grep` is `| grep >/dev/null -<flags>`,
   never `| grep -q` (`self/tests/README.md`), in every test line this feature added.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff. For what changed in this round alone, also read
`git diff <round 1's judged head>..HEAD`, the judged head being the `head` of round 1's
`plan_end` in `../../timing.jsonl`, minus the merge's own side (`git show --first-parent`
of the merge commit).

## Contracts to hold it to

- Round 1's contracts, unchanged.
- `feature-lifecycle.sh` UOh: pinned (claimed) but with a second copy that is not UTF-8,
  the close refuses naming that file, before any forge call, `--allow-unclaimed` or not, and
  the two exit-code constants are the same number.
- No `| grep -q` in a line this feature added under `self/tests/`.
- No change under `hooks/` or `.claude/`; no edit to `OWNER_BRIEF.md`; nothing of #194's
  reverted.
- `./self/gate.sh` green on the merged tree.

## Verdict
