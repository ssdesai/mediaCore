# Notes — capture-split-transcripts

## Did the feature capture pick one file too?

Yes. On `main` at 195c5dd, `analysis/capture_planning.py` had `best_session_copy`, which
returned "the copy of a session whose latest timestamp is latest" and was called from all
three of the feature capture's session readers:

- the walk in `capture_feature` (`best_copy, session_copies = best_session_copy(session_id)`,
  then `lines = best_lines`);
- the pinned-session fallback (`best_session_copy(session_id, skip_dirs=this_repo_dirs)`);
- `last_branch_instant`, the evidence `feature-capture.sh` stamps as `to`.

Its contract (`analysis/README.md`) said the later copy is a superset of the earlier and
admitted that a copy forking from a shared prefix "would be under-priced". The
orchestration capture's `price_session_in_window` had its own copy of the same rule
(`max(loaded, key=latest_instant)`). The humanNetworkMap orchestrator's two files were not
a superset and its subset: 4.5 MB to 15:24Z, then 2.3 MB after — a split.

## What changed

One reader, `capture_planning.load_session(session_id, skip_dirs=(), projects_root=None)`,
replaces both rules. It finds every `<project>/<id>.jsonl` (`session_transcript_copies`,
now taking `projects_root`), and with more than one merges them
(`merge_session_copies`): copies in order of their earliest instant (then path), each
copy's lines in their own order, each distinct line once — keyed on the line's `uuid`, or
on the canonically serialized line when it has none. Billing still de-duplicates by
message id over the merged lines (`transcript.iter_billable_messages_at`), so a response
present in both copies under different line uuids is billed once.

- A split (no line in both) is priced as the sum of its files.
- An overlap (the later copy holds the whole session again) is priced once.
- One file is read as before, and draws no warning.

`price_session_in_window` now also prices the subagents beside **every** copy (it read
only the chosen copy's directory before), merging an agent id filed beside two.

The warning `session <id> has transcripts in <n> project directories; priced <path>` is
now `… ; priced as one session, every copy merged: <path> (<k> lines), …; <s> line(s) held
by more than one copy counted once`.

## Tests

- `self/tests/orchestration-records.sh` S5: overlap priced once (the existing fixture,
  with the new warning asserted), a split with its subagent beside the OLD copy priced as
  the sum, and a single file priced as before with no warning.
- `self/tests/capture-guard.sh` phase 19: 19c–g updated for the new warning text (the
  totals they assert are unchanged), and 19l–m a split priced as the sum.
