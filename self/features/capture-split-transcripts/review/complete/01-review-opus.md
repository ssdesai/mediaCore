# 01 — review: capture-split-transcripts

This brief is written from the spec (the owner's brief in `../../OWNER_BRIEF.md` and item 3
below), not from the builder's report. Read the diff against it. "No findings" is a
legitimate verdict: say so plainly if the diff does what is below and keeps the contracts.

## What the feature was supposed to do

Item 3 of the owner's brief: **an orchestrator transcript split across two project
directories, because the working directory moved, is only partly priced** —
`orchestration_capture.py` took only the latest file. In the case that prompted it, one
cloud orchestrator session wrote 4.5 MB under `-home-user-<repo>/` up to the move and
2.3 MB under `-home-user/` after it; only the second was priced, and the capture's `warn`
line said only that two existed.

The feature must:

1. Price **every** transcript file under `~/.claude/projects/` carrying the session id,
   de-duplicating by message id (and by line, for overlapping copies), so a split session
   is priced as one: the sum of its non-overlapping files, and two overlapping copies of
   one transcript counted once.
2. Check whether a feature's capture (`capture_planning.py`: pinned sessions and
   branch-selected sessions) picks one file the same way. If it does, fix it through the
   **same shared path** as the orchestration capture; if it already read every file, say
   so in NOTES with the line.
3. Replace the warning that said only "two exist" with one that says **what was priced**.
4. Tests, with fixture transcripts: a session with two non-overlapping transcript files is
   priced as their sum; two overlapping copies of one transcript are not double-counted; a
   single file prices as before.
5. Update `analysis/README.md` and `LIFECYCLE.md` where they describe which file is
   priced.

Excluded: anything else in the owner's lifecycle-gaps list (siblings `review-runner-resume`
and `start-light-path` own those); `run-review.sh`, `feature-start.sh` and the last four
entries of `self/BACKLOG.md` are not this feature's to edit.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- **One shared reader.** `orchestration_capture.py` keeps pricing through
  `capture_planning.price_session_in_window`; that function and the feature capture's
  walk, its pinned-session fallback and `--last-branch-instant` (the `to` evidence) must
  all read a session id's files through one shared function — not two copies of a merge
  rule that can drift.
- **No double count.** Billing stays de-duplicated by message id
  (`transcript.iter_billable_messages_at`); a response written into two copies is billed
  once. A session is still one entry in `sessions[]`.
- **No under-count.** A split session is priced as the sum of its files; a subagent filed
  beside either copy is found (`<project>/<id>/subagents/agent-*.jsonl` beside every
  copy).
- **Single file unchanged.** A session with one transcript file is priced exactly as
  before, with no copies warning.
- **The warning says what was priced** — each file, not only that several exist.
- **Output shape unchanged.** `planning.json`'s fields (`sessions`, `subagents`, `priced`,
  `cost_usd`, `duration_s`, `warnings`, and `subagents_not_priced` for a coordinator) keep
  their names and meaning; `report.py` reads both kinds with one loader.
- **Tests.** `self/tests/orchestration-records.sh` S5 asserts the three cases of item 4
  (split = sum, overlap = once, single = as before) with fixture transcripts;
  `self/tests/capture-guard.sh` phase 19 covers the feature capture's side; both listed
  in `self/tests/README.md`. Existing tests are updated for the new warning text, never
  weakened.
- **Docs.** `analysis/README.md` (the `capture_planning.py` project-directory contract and
  the `orchestration_capture.py` entry) and `LIFECYCLE.md` ("Orchestration records") say
  every file is priced, merged.
- No edit to `run-review.sh`, `feature-start.sh`, `.claude/`, another feature's folder, or
  the last four entries of `self/BACKLOG.md`; no model identifier in a committed file.

## Verdict
