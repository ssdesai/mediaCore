Item 4 of the agentTooling backlog queue the orchestrator proposed on 2026-11-30; the owner answered "i agree with your rec" to running it now.

### 1. The claim check passes over an unreadable transcript without saying so

(The `self/BACKLOG.md` entry of that name: `--claim-check` drops the capture's "could not be read; skipped" warnings, so the close goes on while a transcript nobody read sits where the capture claims from.)

### 2. The session listings crash on an unreadable transcript

`--list-sessions` and `--list-subagents` (`session_rows`, `subagent_rows`) still call `load_transcript_lines` directly and crash on a file that is not valid UTF-8 (same entry, "Same family").

### 3. A non-cloud close treats an unreadable copy differently from a cloud close

Found by humanNetworkMap's `pull-agenttooling-pr197` security audit (non-blocking): since #194 and #195, a non-cloud close prices a claimed session from its readable transcript copy when a second copy is not valid UTF-8, where it used to refuse; a cloud close refuses (exit 7, #195).

## Scope

- **Owned:** 1, 2, 3.
- **Not owed:** none.
- **Process:** none.
