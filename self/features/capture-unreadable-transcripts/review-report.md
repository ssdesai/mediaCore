Verdict: clean

# Review — capture-unreadable-transcripts, round 3

## What this round was supposed to do

Round 2 escalated two items (`escalations/02-review-opus.md`):

1. **Owner case (c), by its header.** A delegate transcript that is not UTF-8, but whose first-line brief header is still legible and names this feature, must block the claim check with exit 8. A file that cannot be opened at all stays a WARN.
2. **The pinned delegate.** A test for a pinned delegate whose unreadable `agent-<id>.jsonl` sits under another repo's session that nothing claims. It must exit 8.

The owner's round-2 rule still holds. Exit 8 is only for an unreadable file this feature could claim. Every other unreadable file gets a named `WARN:` line.

## Does it do it?

Yes. Commit `cf1a853e` makes these changes:

- **`lossy_brief_feature(path)`** (`analysis/capture_planning.py:2484`):
  - decodes the file with `errors="replace"`;
  - skips any line that does not parse, or is not an object;
  - applies `brief_feature_of`, which reads the header from the first user line only;
  - returns None on `OSError`.
- **`split_unreadable(..., own=...)`** (:2509): consults the header only for an `agent-*` file that `claimable_unreadable` leaves out, and compares it by `same_feature_ref`. Both `claim_check` call sites pass `own=(result["repo_name"], slug)` (:2638, :2708).
- **Pinned-delegate fallback** in `capture_feature` (:4437): now reads through `read_transcript_copy(agent_path, warnings)` and skips the delegate when the file cannot be read. The warning lands in the capture's own `warnings`, so the claim check sees it and, because the pin claims the file, exits 8. 19z proves it: before this change the same fixture crashed with exit 1.
  - Skipping the pin in the capture proper matches round 1's rule. The capture warns and skips; the claim check is the stop. `feature-close.sh` runs the claim check first and refuses on 8 whether or not `--allow-unclaimed` is given, so a close cannot reach the capture with this pin unread.
- **`fallback_parent_collision`** (:910): reads through `read_transcript_copy`. An unreadable runner parent is treated like a missing one and warned about on stderr. It no longer crashes.

Unchanged, as required:

- the exit codes and their order: 7, then 8, then 6, then 5/0;
- `CLAIM_CHECK_UNREADABLE_EXIT` still equals `CLAIM_CHECK_UNREADABLE_RC`;
- the check still writes nothing.

The docs describe the header rule:

- `analysis/README.md`, `LIFECYCLE.md`, `self/tests/README.md`;
- the comment in `feature-close.sh`;
- the feature's `README.md` and `NOTES.md`.

`NOTES.md` drops round 2's "the header cannot be read" claim.

The gate is green: `self/gate-report.txt` ends "all checks passed" and lists no SKIPPED check.

## Fixed in this pass

- **`LIFECYCLE.md`, the exit-8 paragraph.** The text was inverted: it said a file elsewhere is a WARN when its header "names no other feature". A header naming this feature is exactly the case that blocks. It now says a file elsewhere is a WARN when its header "names another feature or none, or cannot be read at all".
- **A missing counter-case test: `self/tests/capture-guard.sh` 19y2.** No test asserted that a legible header naming a *different* feature stays a WARN:
  - 19x has no readable header;
  - 19y's header names this feature;
  - so code that blocked on *any* legible header would have passed both.

  19y2 uses the same file as 19y, with the header set to `agentTooling/<slug>-two` (a partial match, which is no match). It expects a `WARN:` line and exit 0. I ran `capture-guard.sh` after adding it, and every check passed, 19x–19z included. The phase comment and the `self/tests/README.md` phase-19 entry now name it.

## Escalated to the next round

Nothing.

## Suggestions (not made: audit path)

- `analysis/README.md:663` lists the phase-19 cases as "19y-z". It could add "19y2 a header naming another feature only warned about". This file is under `analysis/`, an audit path, so I left it unedited.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — The claim check passes over an unreadable transcript without saying so | `capture_planning.py` `split_unreadable`/`claim_check` :2509, :2638, :2708; `capture-guard.sh` 19s–t, 19x, 19y, 19y2, 19z; `feature-lifecycle.sh` UU | done |
| 2 — The session listings crash on an unreadable transcript | `capture-guard.sh` 19u–v (round 1, unchanged) | done |
| 3 — A non-cloud close treats an unreadable copy differently from a cloud close | `feature-lifecycle.sh` UUa–c (local profile refuses on 8), unchanged | done |
| Plan: owner case (c): a non-UTF-8 delegate whose legible header names the feature exits 8 | `lossy_brief_feature` :2484, `split_unreadable` :2519-2520; `capture-guard.sh` 19y | done |
| Plan: a file that cannot be opened, or has no legible header, stays a WARN | `lossy_brief_feature` `OSError` → None; `capture-guard.sh` 19x, 19y2 | done |
| Plan: NOTES.md, LIFECYCLE.md and analysis/README.md corrected where they said the header cannot be read | `NOTES.md` "Round 3" paragraph; `LIFECYCLE.md` exit-8 paragraph (its inversion fixed in this pass); `analysis/README.md:1109` | done |
| Plan: pinned delegate under another repo's unclaimed session exits 8 | `capture-guard.sh` 19z; `capture_feature` :4437 via `read_transcript_copy` | done |
| Contract: `lossy_brief_feature` returns None on OSError, decodes with replace, skips lines that do not parse | `capture_planning.py:2491-2506` | done |
| Contract: `own` is applied only to `agent-*` files that `claimable_unreadable` leaves out, by `same_feature_ref`; both calls pass it | `capture_planning.py:2519-2520`, :2638-2640, :2706-2709 | done |
| Contract: the pinned fallback and `fallback_parent_collision` read through `read_transcript_copy` | `capture_planning.py:910`, :4437-4441 | done |
| Contract: exits 5/6/7/8 keep their numbers and order; EXIT equals RC; the claim check writes nothing | `claim_check` order unchanged; `feature-lifecycle.sh` UUc | done |
| Contract: tests 19x warns, 19y and 19z refuse with 8, 19s–w and UU unchanged | `capture-guard.sh` run in this pass: all checks passed; gate report green | done |
| Contract: docs describe the header rule | `analysis/README.md:1109`, `LIFECYCLE.md`, `self/tests/README.md`, `feature-close.sh:913-914`, the feature's `README.md`/`NOTES.md` | done |

## Deviations from the brief

- [note] The header rule claims by the brief's first line alone. Unlike the auto-claim (`briefed_delegates`), it does not consult `exclude_subagents`, another feature's pin, an ambiguous brief, a runner parent or the window date. An unreadable delegate that the auto-claim would have declined, but whose header names this feature, therefore blocks with exit 8. This follows the owner's words ("a delegate transcript whose brief header names this feature") and errs toward stopping, as case (a) already does for this repo's own directories.
- [note] When a delegate's first record is the damaged line, the lossy read takes the first user text among the lines that do parse. A later user message that begins with a `feature:` header could then be read as the brief. This also errs toward blocking.
