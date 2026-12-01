Verdict: clean

# cloud-claim-moved-cwd — review round 2 (the sync with #194)

## What this round was supposed to do

Round 1 came back clean on the feature. The owner's request: a cloud implementer whose working directory moved must be priced by its feature, and the close must say so when its own session is unclaimed. Since round 1, `origin/main` moved with #194 (gate-speed), which makes the capture skip a transcript copy it cannot read and warn about it. This round merges #194 (6587c02) and adapts the feature to it (09ce352):

1. Keep both sides of the merge.
2. If a copy of the closing session's own transcript cannot be read, the close must not treat the session as claimed. `--claim-check --own-session` exits 7 and the close refuses on it.
3. `routing.load_lines` skips bytes that are not UTF-8.
4. #194's test rule: a quiet grep at the end of a pipe is written `| grep >/dev/null`, never `| grep -q`.

## Does it do it

Yes.

- **The merge is clean.** `git show --cc 6587c02` shows no hunks resolved by hand, so #194's `read_transcript_copy`, `load_session`, `merge_session_copies` and `session_subagents` arrive unchanged. `claim_check` still gets its result through `capture_feature` and so through #194's loader. Nothing of #194 is reverted.
- **An unreadable own copy stops the close.**
  - `claim_check` (`analysis/capture_planning.py:2454-2475`) checks every copy of the asking session's transcript with `read_transcript_copy` before the pin test. If any copy cannot be read, it prints each warning, which names the file, and returns `CLAIM_CHECK_OWN_UNREADABLE_EXIT` (7), whether or not the session is claimed.
  - `feature-close.sh:888` tests for that exit code before the exit-6 and exit-5 branches and refuses with the remedy. Like every refusal there, it is not passed by `--allow-unclaimed` and runs before any forge call.
  - Exit 7 is used by no other path in `capture_planning.py`.
  - UOh pins the session, then adds a second copy of its transcript that is not UTF-8. It asserts that the close refuses, names that file, makes no forge call and is not passed by `--allow-unclaimed`, and that the two constants are equal (gate-report line 1900, `ok`).
- **`routing.load_lines`** now catches `(OSError, UnicodeDecodeError)` and returns `[]`, which matches #194's loader (`analysis/routing.py:343`).
- **The grep rule holds.** No added line under `self/tests/` pipes into `grep -q`: `git diff origin/main...HEAD -- self/tests/ | grep '^+.*| *grep -q'` finds nothing. UOf's pipe was rewritten to `| grep >/dev/null -F`. The remaining `grep -qF … <<<` calls read a herestring, not a pipe.
- **Out-of-scope paths are untouched.** The diff stat against `origin/main` lists nothing under `hooks/` or `.claude/`. `OWNER_BRIEF.md` appears only as the file this feature added; there is no later edit to it.
- **The docs agree with the code.** `LIFECYCLE.md`, `analysis/README.md`, `self/tests/README.md`, the header comment in `feature-close.sh` and the `--own-session` help text all describe exit 7 and the remedy the code prints.
- **The gate is green** on the merged tree: every check exits 0 and none is SKIPPED.

## Fixed in this pass

Nothing.

## Escalated to the next round

Nothing.

## Suggestions (non-blocking)

- **Item 3 has no test of its own.** UOh returns at the unreadable-copy check before `pinnable` runs, so `routing.load_session_lines` never reads the non-UTF-8 copy there. If the catch in `routing.load_lines` were reverted, the gate would stay green. A two-line assertion would cover it, for example in `self/tests/cloud-start.sh` beside the other `--pinnable` cases: a session with one readable copy plus one copy that is not UTF-8 gets the same `--pinnable` verdict as with the readable copy alone, and does not crash. This is a test addition, not a defect, so it does not hold the close.
- **The new check ignores `sessions_dir`.** It calls `session_transcript_copies(own_id)` with the default `~/.claude/projects` root, as round 1's `pinnable` does. If `claim_check` is ever given a `sessions_dir` other than the default, the two would look in different trees. Today's callers all use the default, so this is a note, not a defect.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — A cloud implementer whose working directory moved is claimed by no feature | Round 1's UO/CC tests still `ok` on the merged tree (gate-report UOa–UOg); `capture_planning.py:2441-2490`; `feature-close.sh:885-895` | done |
| Plan: the sync keeps both sides | `git show --cc 6587c02` has no hand-resolved hunks; `read_transcript_copy` / `load_session` / `merge_session_copies` intact (`capture_planning.py:486-559`) | done |
| Plan: an unreadable copy of the closing session's own transcript never passes as claimed | `capture_planning.py:2454-2475`; `feature-close.sh:888-890`; `feature-lifecycle.sh` UOh | done |
| Plan: `routing.load_lines` skips non-UTF-8 bytes | `analysis/routing.py:343` | done |
| Plan: #194's test rule holds | no `^+.*\| *grep -q` in `git diff origin/main...HEAD -- self/tests/`; UOf rewritten | done |
| Contract: UOh refuses naming the file, before any forge call, `--allow-unclaimed` or not, constants equal | `self/tests/feature-lifecycle.sh` UOh; gate-report line 1900 | done |
| Contract: no change under `hooks/` or `.claude/`; no edit to `OWNER_BRIEF.md`; nothing of #194 reverted | `git diff origin/main...HEAD --stat` | done |
| Contract: `./self/gate.sh` green on the merged tree | `self/gate-report.txt` (2026-11-30T05:05:35Z, every exit 0) | done |

## Deviations from the brief

None
