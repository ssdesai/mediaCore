# capture-unreadable-transcripts — notes

Owner items 1–3 of `OWNER_BRIEF.md`. Built directly by the implementer session, which ran the
start itself.

## Which unreadable files stop the check (item 1; narrowed in round 2)

**What the capture reads.** The dry run reads, and so meets unreadable:
- the walk over this repo's project directories (`find_transcript_dirs`);
- every other copy of a walked session, and of a pinned session, wherever it is filed
  (`load_session`);
- each selected session's delegates beside every copy (`session_subagents`);
- the auto-claim's scan of **every project directory on the machine**, every repo's
  included, for delegates whose brief names the feature (`briefed_delegates`, which now
  writes into the capture's `warnings` instead of stderr).

The listings the check prints from read the same directories.

**Round 1 refused on all of them.** That meant one bad delegate transcript from any repo, of
any age, blocked every close on the machine. Round 1's note said only that another repo's
*sessions* were left out, which understated it: the auto-claim scan reads every repo's
delegates.

**Round 2, at the owner's request (through the orchestrator):** exit 8 fires only for an
unreadable file this feature could claim (`claimable_unreadable`):
- anything under this repo's own project directories, whosever it is;
- a copy of a session the dry run claims or the manifest pins (`<id>.jsonl` anywhere), or
  one of that session's delegates (`<id>/subagents/…`);
- the transcript of a delegate it claims or pins (`agent-<id>.jsonl`).

Every other unreadable file is a named `WARN:` line and the check goes on.

**Round 3, from round 2's review:** the owner's third case, "a delegate transcript whose
brief header names this feature", is met by reading the header lossily
(`lossy_brief_feature`). Round 2 had claimed the header "cannot be read". That is true only
for a file that cannot be opened at all, such as a directory or a permission error.

It is usually false for the case the entry names, bytes that are not UTF-8:
- `read_transcript_copy` rejects the whole file on its first bad byte;
- but the header sits on the brief's first line, and a file cut short mid-write, or holding
  one bad byte past its first record, still carries it.

So `split_unreadable` decodes such a delegate's bytes with every bad byte replaced, keeps
each line that still parses, and applies `brief_feature_of`. If the header names this
feature (`same_feature_ref`, as `subagent_rows` compares), the file blocks with exit 8.

A file that cannot be opened, or whose first record is the damaged part, names nothing. Its
owner is then undecidable, so it stays a `WARN:` line. If it was in fact this build, it is
lost the same way an aged-out transcript is, and the warning names it.

Round 3 also routes the pinned-delegate fallback (`find_pinned_anywhere`'s hit) and the
runner-parent read (`fallback_parent_collision`) through `read_transcript_copy`. Both still
called `load_transcript_lines` directly. An unreadable transcript of a pinned delegate under
another repo crashed the claim check with exit 1, where the pin should make it exit 8
(`capture-guard.sh` 19z).

The warning strings were already the capture's record of these files. To pick them out
without parsing prose, `unreadable_copy_warning` now returns an `UnreadableCopyWarning` — a
`str` that also carries `.path` — so every existing reader (printing, `planning.json`'s
`warnings`, the tests' greps) sees the same string, and `unreadable_paths` picks them out,
one per file.

A file the capture never opens (another repo's session, not a copy of one walked or pinned
here) is neither named nor refused.

## Order of the stops

7 (a copy of the closing session's own transcript), then 8 (any other unreadable file), then
6 (the implementer unclaimed), then 0/5. 7 stays first because it is the more specific
message for the same file. 8 comes before 6 and before "claimed": whether the build is
claimed is judged over the files read, and a skipped file may be the claim.

## `--allow-unclaimed` does not pass exit 8

Decided: no. `--allow-unclaimed "<reason>"` answers "the build is unclaimed, and here is why
that is right" and the reason is recorded in the manifest for the report. An unreadable file
is a different question — what is in it is unknown, so nobody can say it is not this build,
and a reason written for one thing would wave through another. The remedy is already
explicit and cheap, and the knowing choice it asks for is the same one exit 7 asks for:
make the file readable, or move it out of `~/.claude/projects/` and lose its cost knowingly.
Moving it is the record that someone chose; a flag would let the close through with the file
still where the next capture skips it in silence.

That holds although the file is not necessarily the implementer's own. It might be another
feature's session, but it sits where this feature could claim it, so this close is the one
moment someone is asked about it.

## One rule for both profiles (item 3)

Since #194/#195, a local close priced a claimed session from its readable copy when a second
copy could not be read, while a cloud close refused when that session was its own (exit 7).
No reason was found for the two to differ: the unreadable second copy prices the session
short in both, and only the cloud close had a way to know which session it was. Now the
local close refuses on 8 for the same file (`feature-lifecycle.sh` UU), and the cloud close
still refuses on 7 for its own session's copy (UOh) and on 8 for any other — the same
remedy, worded the same way.

## Not changed

- The capture after the PR still skips and warns; see the README's "Deliberately excluded".
- `--list-sessions`/`--list-subagents` warn on stderr and exit 0, as the entry asked: they
  are discovery, not a gate.
