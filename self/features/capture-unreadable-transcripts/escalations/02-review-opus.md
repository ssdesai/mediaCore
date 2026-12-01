Verdict: escalated

# Review — capture-unreadable-transcripts, round 2

## What this round was supposed to do

Round 1 (clean) made `--claim-check` name every unreadable transcript it met and stop on its
own exit code, 8. `feature-close.sh` refuses on that code in both profiles, and the listings
no longer crash. Before #200 merged, the owner asked for one fix round:

1. **Narrow exit 8** to an unreadable file this feature could claim: (a) one in this repo's
   own project directories, (b) a copy of a session this feature claims or pins, or (c) a
   delegate transcript whose brief header names this feature. Any other unreadable file
   gets a named `WARN` line, and the close goes on.
2. **File one backlog entry** after the gate-speed entry.

## Does it do it?

Mostly. Commit `fbb009e1` adds `claimable_unreadable`, `split_unreadable` and
`warn_unreadable_elsewhere` (`analysis/capture_planning.py:2457-2498`). The dry run now
returns `pinned_sessions`/`pinned_subagents`, and `claim_check` is the only reader of those
keys. The check splits both its own unreadable list and the listings' list. It also
de-duplicates the listings' files against the ones it has already reported
(`already_said`), so no file is warned about twice.

- The exit order (7, then 8, then 6, then 5/0) is unchanged.
- `CLAIM_CHECK_UNREADABLE_RC` still equals `CLAIM_CHECK_UNREADABLE_EXIT`.
- The check still writes nothing.
- Cases (a) and (b) are covered and tested: 19s–t, UUa–c and UUe refuse; 19x and UUd/UUf
  warn and go on.
- The docs agree with the code: `analysis/README.md`, `LIFECYCLE.md`,
  `self/tests/README.md`, the comments in `feature-close.sh`, and the feature's
  `README.md`/`NOTES.md`. `NOTES.md` now says that round 1 understated the scan.
- The backlog entry sits directly after "The gate runs its 263 checks…"
  (`self/BACKLOG.md:21`).
- The `feature-sync.sh` merge (`8e9c6059`) kept both sides of `feature-close.sh`: the
  round-2 comment and `CLAIM_CHECK_UNREADABLE_RC` survive (lines 55, 238–241, 911, 928),
  next to the conformance-parser-hardening bookkeeping changes.
- The gate is green: `self/gate-report.txt` ends "all checks passed" and lists no SKIPPED
  check.

**Case (c) is not met as the owner asked.** The code reads a file's owner from its path
alone. The only delegates it blocks on are `agent-<id>.jsonl` files for an id the dry run
already claims or the manifest pins. The dry run can never claim a delegate whose file it
could not read, so in practice (c) catches only pinned delegates. `NOTES.md` justifies this
by saying the header "is the part that cannot be read". That holds for a directory where the
file was, or for a permission error. It is usually false for the case the owner brief and
the backlog entry name, bytes that are not UTF-8:

- `read_transcript_copy` (`capture_planning.py:511-527`) rejects the whole file on the first
  bad byte (`UnicodeDecodeError`).
- The brief header is on the brief's **first** line (`brief_header_of`, and the docstring of
  `briefed_delegates` at :2340).
- So a delegate whose file was cut short mid-write, or holds one bad byte anywhere past its
  first record, still carries a header that a lossy decode can read.

Such a file, filed under another checkout's project directory (the cross-checkout delegate
that the brief-header claim exists for), is today a WARN, and the close prices the feature
without it. This is the silent under-pricing the owner's third case was meant to stop.

## Fixed in this pass

Nothing.

## Escalated to the next round

1. **Make exit 8 apply to an unreadable delegate whose brief still names this feature (owner
   case c).** File: `analysis/capture_planning.py`, around `split_unreadable`/`claim_check`
   (:2481, :2596-2606).
   - For each file `split_unreadable` would send to the WARN list whose name starts with
     `agent-`, add a check of its brief header.
   - Read the bytes with `errors="replace"`, `json.loads` each line that parses, and apply
     `brief_header_of`.
   - If the header names this feature (`same_feature_ref` against `(repo_name, slug)`, as
     `subagent_rows` does), move the file to the blocking list.
   - A file that cannot be opened at all (a directory, a permission error) stays a WARN.
   - Correct the paragraph in `NOTES.md`, and the matching sentence in `LIFECYCLE.md`
     ("has no readable header to name it") and in `analysis/README.md`.
   - New test in `capture-guard.sh` phase 19: under another repo's project directory, a
     delegate whose first line is a valid brief header naming `$SLUG`, followed by a line of
     bytes that are not UTF-8. `--claim-check` must exit `CLAIM_CHECK_UNREADABLE_EXIT` and
     name the file.
   - Keep 19x as the counter-case: no header can be read, so it warns and the check passes.

   This needs a new helper, so it belongs to the next round. If the owner prefers the
   path-only rule, the item can instead be closed by a ruling, and `NOTES.md` should then
   say the rule is "undecidable for a file that cannot be opened, and not attempted for a
   file that is not UTF-8", rather than claim the header cannot be read.
2. **Missing assertion (cheap):** no test covers the `agent-<id>.jsonl` path rule for a
   **pinned** delegate whose unreadable file sits under another repo's project directory,
   outside any claimed session's `subagents/` folder. The rule is
   `claimable_unreadable`'s last clause, and nothing would notice if it broke. Add a
   `capture-guard.sh` case:
   - pin `agent-X` in the manifest (`manifest.py pin-subagent`);
   - place an unreadable `agent-X.jsonl` under `-another-repo/<unclaimed session>/subagents/`;
   - expect exit 8.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — The claim check passes over an unreadable transcript without saying so | `capture_planning.py:2596-2606`, `:2667-2674`; `capture-guard.sh` 19s–t, 19x; `feature-lifecycle.sh` UUa–c, UUe, UUf | done |
| 2 — The session listings crash on an unreadable transcript | `capture-guard.sh` 19u–v (round 1, unchanged) | done |
| 3 — A non-cloud close treats an unreadable copy differently from a cloud close | `feature-lifecycle.sh` UUa–c (local profile, claimed session's second copy refuses on 8) | done |
| Plan: exit 8 for an unreadable file in this repo's own project directories | `claimable_unreadable` :2469; `feature-lifecycle.sh` UUe; `capture-guard.sh` 19s | done |
| Plan: exit 8 for a copy of a session this feature claims or pins | `claimable_unreadable` :2471-2474; `capture-guard.sh` 19t; `feature-lifecycle.sh` UUa–c | done |
| Plan: exit 8 for a delegate transcript whose brief header names this feature | `claimable_unreadable` :2475-2477 catches only a delegate already claimed or pinned; a non-UTF-8 delegate whose first-line header is intact warns instead | partial |
| Plan: any other unreadable file is a named WARN line and the close goes on | `warn_unreadable_elsewhere` :2491; `capture-guard.sh` 19x; `feature-lifecycle.sh` UUd, UUf | done |
| Plan: NOTES.md corrected where round 1 understated the scan | `NOTES.md` "Round 1 refused on all of them" | done |
| Plan: backlog entry filed directly after the gate-speed entry | `self/BACKLOG.md:21` | done |
| Contract: exits 5/6/7/8 keep their numbers and order; RC equals EXIT | `capture_planning.py` claim_check order unchanged; `feature-lifecycle.sh` UUc | done |
| Contract: the claim check still writes nothing; new dry-run keys read only by claim_check | only readers are `capture_planning.py:2599-2600` | done |
| Contract: the merge keeps both sides in feature-close.sh | `feature-close.sh:55,238-241,911,928` beside the conformance bookkeeping hunk | done |

## Deviations from the brief

- [decide] The owner's third blocking case, "a delegate transcript whose brief header names this feature", is implemented as "a delegate the dry run claims or the manifest pins" (`claimable_unreadable`). An unreadable delegate under another repo's directory whose header is still readable is a WARN, not exit 8. `NOTES.md` says that header cannot be read, which is true only for a file that cannot be opened at all, not for one that is merely not UTF-8.
