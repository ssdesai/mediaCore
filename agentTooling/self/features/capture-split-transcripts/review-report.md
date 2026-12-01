Verdict: clean

# Review: capture-split-transcripts

## What the batch was supposed to do

Owner item 3: when an orchestrator moves its working directory, its transcript ends up split across two project directories. `orchestration_capture.py` priced only the latest file. The fix had to:

- price every `<id>.jsonl` carrying the session id, once each;
- fix the feature capture through the same shared path if it had the same flaw;
- make the warning say what was priced;
- add tests for split, overlap and single file;
- update `analysis/README.md` and `LIFECYCLE.md`.

## Does it do it

Yes.

- **One reader.** `capture_planning.load_session` is now the only way a session id is read. It finds the copies with `session_transcript_copies` and merges them with `merge_session_copies`: copies in order of earliest instant, each line kept once, keyed on `uuid` (or on the whole line when it has none).
- **Every caller uses it.** All four readers call it: `price_session_in_window` (and so `orchestration_capture.py`), the `capture_feature` walk, its pinned-session fallback, and `last_branch_instant`.
- **Old rule removed.** `best_session_copy`, `last_instant` and `price_session_in_window`'s own `max(loaded, key=latest_instant)` are gone. No reference to them is left.
- **Billing is still de-duplicated by message id.** That runs over the merged lines. A session is still one entry in `sessions[]`.
- **Single file unchanged.** One copy is read as it is, with `merge` None, so no warning is added.
- **The feature capture had the same flaw, and it is fixed.** NOTES.md records that it used to pick one file (`best_session_copy` at 195c5dd), so it now goes through the same reader.
- **Subagents.** `price_session_in_window` now looks for subagents beside every copy, not only beside the chosen one.
- **The warning says what was priced.** It now names every file with its line count, and how many lines more than one copy held.
- **Output shape unchanged.** The keys of `planning.json` are the same.

Tests:
- `orchestration-records.sh` S5 asserts all three cases: overlap priced once, split priced as the sum (with the subagent filed beside the old copy), and a single file priced as before with no warning.
- `capture-guard.sh` phase 19 adds 19l–m, a split priced as the sum. 19c–g were updated to the new warning text; the totals they assert are unchanged, so nothing was weakened.
- `self/tests/README.md` lists both.
- Docs are updated in `analysis/README.md` (the project-directory contract and the `orchestration_capture.py` entry) and `LIFECYCLE.md` ("Orchestration records").

Gate: `self/gate-report.txt` is green for everything this diff touches. It has one failure, `owner-brief-scope.sh` W1e, which checks `hooks/README.md` and `LIFECYCLE.md` for the rulings.md / `bypassPermissions` text. This diff does not touch `hooks/`, and its `LIFECYCLE.md` edit is in "Orchestration records", far from that text. In the current tree, a read-only grep finds every string W1e needs. So the failure is not this batch's, and triaging it is the verify pass's job.

## Fixed in this pass

Nothing.

## Escalated to the next round

Nothing.

## Suggestions (not blocking; under the audit paths, so not edited here)

- **Double read of one-copy sessions** (`analysis/capture_planning.py`, `load_session`). For a session with one copy, `load_session` calls `load_transcript_lines(copies[0])`. The `capture_feature` walk and `last_branch_instant` have already loaded that same file as `lines`, so the file is parsed twice for nearly every session in the walk. A previous review removed exactly this double parse (`self/features/one-feature-per-branch/escalations/01-review-opus.md`, "Fixed in this pass"). Results are the same either way; it costs time. Possible fix: let `load_session` take the already-loaded lines, or return `None` lines for one copy and let the walk keep its own. The pinned fallback and `price_session_in_window` would then read the file themselves.
- **Two copies of one agent id are handled differently by the two captures.** `price_session_in_window` merges them (`merge_session_copies(agent_paths)`). The `capture_feature` walk's subagent loop (`capture_planning.py` ~4055) prices only the first one it meets (`if agent_id in agent_start: continue`). So if a subagent's own transcript were split by the move, the feature capture would under-price it. Nobody has seen this happen, and the brief's contract only asks that such a subagent is *found*, which both captures do. Still, the merge rule for agents now exists in one place only. A test for an agent id filed beside both copies, priced once, would also cover the new merge in `price_session_in_window`, which no test exercises today.
- **An unreadable copy now stops the capture** (`merge_session_copies`). It calls `load_transcript_lines` with no `OSError` guard. The old `last_instant` skipped a copy it could not read when choosing one; a copy that vanishes or cannot be read between listing and reading now raises. The old code already raised when loading the chosen copy, so this is a small widening, not a new class of failure.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 3 — A split orchestrator transcript is only partly priced | `analysis/capture_planning.py` `load_session` / `merge_session_copies`, called from `price_session_in_window`; `self/tests/orchestration-records.sh` S5 "a split session is priced as the sum of its two files, the subagent beside the old one included" | done |
| Plan: price every transcript file, de-duplicated by message id and line | `merge_session_copies` (uuid/line key) + `iter_billable_messages_at`; S5 overlap check "priced once, not twice" | done |
| Plan: feature capture checked and fixed through the same shared path | `capture_feature` walk, pinned fallback and `last_branch_instant` call `load_session`; NOTES.md "Did the feature capture pick one file too?"; `capture-guard.sh` 19l–m | done |
| Plan: warning says what was priced | `warn_multiple_copies` names each path with line count and shared lines; S5 and 19d/19f/19g/19m assert the text | done |
| Plan: tests for split = sum, overlap = once, single = as before | `orchestration-records.sh` S5 (three checks); `capture-guard.sh` 19c–g, 19l–m | done |
| Plan: analysis/README.md and LIFECYCLE.md updated | `analysis/README.md` project-directory contract and `orchestration_capture.py` entry; `LIFECYCLE.md` "Orchestration records" | done |
| Contract: one shared reader | `load_session` is the only session-id reader; `best_session_copy` removed, no references remain | done |
| Contract: output shape unchanged | `price_session_in_window` return keys untouched; S5 shape check | done |
| Contract: single file unchanged, no warning | `load_session` one-copy branch returns `merge=None`; S5 "a single file prices as before, with no copies warning" | done |
| Contract: no edit to run-review.sh, feature-start.sh, .claude/, other features, BACKLOG; no model id | `git diff origin/main...HEAD --stat` touches none of them; no model identifier in added lines | done |

## Deviations from the brief

None
