# 01 — review: capture-unreadable-transcripts

Review the directly built change against `self/features/capture-unreadable-transcripts/
OWNER_BRIEF.md` (items 1–3). Read the owner's brief first, then the diff; judge the diff
against the brief and the contracts below, not against the builder's NOTES. "No findings" is
a legitimate verdict.

## What the feature was supposed to do

1. **The claim check names an unreadable transcript.** `capture_planning.py --claim-check`
   no longer drops the capture's `transcript <path> could not be read …; skipped` warnings:
   it prints each, naming the file, and when such a file sits where the capture claims from
   it exits with a code of its own, which `feature-close.sh` refuses on, naming the file and
   the remedy (make it readable, or move it out of `~/.claude/projects/` and lose its cost
   knowingly), as exit 7 does for the closing session's own copy. Whether
   `--allow-unclaimed` passes it is decided, with the reason, in NOTES.
2. **The listings survive an unreadable transcript.** `session_rows` and `subagent_rows`
   read through `read_transcript_copy`: `--list-sessions` and `--list-subagents` exit 0 over
   such a file, name it in a warning, and list the readable sessions as before.
3. **One rule for an unreadable copy, cloud or not.** A non-cloud close over a claimed
   session whose second copy is not UTF-8 refuses, naming it, the way item 1 decides,
   rather than pricing the readable copy and going on; or NOTES says why the profiles
   should differ, with a test pinning each.

Excluded: the capture proper (`feature-capture.sh`, after the PR) is not required to
refuse; the sibling `conformance-parser-hardening`'s work; `analysis/conformance.py`.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- `CLAIM_CHECK_UNREADABLE_EXIT` in `analysis/capture_planning.py` equals
  `CLAIM_CHECK_UNREADABLE_RC` in `feature-close.sh`, distinct from 0, 1, 2, 5, 6 and 7;
  a test holds them in step (`self/tests/feature-lifecycle.sh` UUc).
- Exits 5, 6 and 7 keep their meaning and their tests (UB, UO including UOh).
- `read_transcript_copy` / `unreadable_copy_warning` keep the warning text
  `transcript <path> could not be read (<error>); skipped`; `planning.json`'s `warnings`
  still serializes as strings.
- `session_rows`/`subagent_rows` no longer call `load_transcript_lines` directly; their
  callers (`list_sessions`, `list_subagents`, `briefed_delegates`, `claim_check`) still work.
- The claim check still writes nothing (no manifest, ledger or `planning.json`).
- `feature-close.sh`: only its claim-check block changed (the sibling may edit the
  conformance carry-forward's `--tracked` list); `--allow-unclaimed` records no reason when
  the close refuses on the new code.
- Tests: the BACKLOG entry's assertion — a claim check over a fixture holding a non-UTF-8
  `*.jsonl` beside a claimed session prints the file's path, and `--list-sessions` over the
  same fixture exits 0 naming it (`self/tests/capture-guard.sh` 19s–w); a non-cloud fixture
  with a claimed session whose second copy is not UTF-8 (`feature-lifecycle.sh` UU).
- Docs: `analysis/README.md`, `LIFECYCLE.md` (step 6's claim check), `self/tests/README.md`
  describe the new behaviour; the `self/BACKLOG.md` entry "The claim check passes over an
  unreadable transcript without saying so" is removed.

## Verdict
