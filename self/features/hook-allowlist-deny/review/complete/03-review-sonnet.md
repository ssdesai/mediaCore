# 03 — review: hook-allowlist-deny, round 3

The re-review of round 3's cleanup, asked for by the owner in the project thread on 2026-11-25
("History section should probably be cleaned up?"). It is scoped to that cleanup and does not
hunt for new problems outside it. "No findings" is a legitimate verdict.

## What the feature was supposed to do

Round 2 was clean. Round 1's implementer filed one `self/BACKLOG.md` entry, "`self/tests/README.md`
still narrates the readers `hook-allowlist-deny` deleted", and the owner asked for it to be done
here. The rework owes:

1. The entries of `self/tests/README.md` for `allow-repo-commands.sh`, `hook-cloud-profile.sh`,
   `hook-escalation.sh` (and any other entry this feature's changes made stale) describe what
   the tests hold now. The round-by-round history of the deleted readers (`judged_texts`,
   `never_judged`, the torn reading, the `bash -n` denies) and of tables and checks that no
   longer exist (`ASSIGN_DENY`, `TORN_READING_DENY`, `BASH_PARSED_PROMPT`, H1, H2, H8, H12, H13,
   H16 to H19, the retired `hook-quote-oracle.sh`) is removed; where a feature's history is worth
   keeping, the entry points to that feature's `NOTES.md` instead.
2. The header comment of `self/tests/hook-cloud-profile.sh` no longer lists those checks.
   Comments only: no assertion, row or code line changes.
3. The backlog entry is removed from `self/BACKLOG.md` by name.

Excluded: everything rounds 1 and 2 judged done; the owner's rulings in `../../rulings.md`; the
`[decide]` deviations of `NOTES.md`, which the owner accepted as they stand.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff. The rework alone is the diff from the commit
`hook-allowlist-deny: review stamps` of round 2 to `HEAD`.

## Contracts to hold it to

- The rework's diff touches only `self/tests/README.md`, comment lines of
  `self/tests/hook-cloud-profile.sh`, `self/BACKLOG.md` and this feature's own directory.
- No entry in `self/tests/README.md`, and not the header of `hook-cloud-profile.sh`, names a
  table, a check, a test file or a hook function that is not in the tree (grep each name the
  changed entries use).
- Each changed entry still says what its test holds: compare it with the test file.
- `self/tests/README.md` still names every file in `self/tests/` (`check-readme-index.py`), and
  `./self/gate.sh` is green on the head.
- The acceptance table carries every owned item of `OWNER_BRIEF.md`, and the deviations section
  carries the earlier rounds' deviations forward with their tags.

## Verdict
