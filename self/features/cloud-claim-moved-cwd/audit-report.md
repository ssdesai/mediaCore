Verdict: clean

# Security audit 02 — cloud-claim-moved-cwd (later round)

`git log --format=%H -- self/features/cloud-claim-moved-cwd/audit-report.md` printed
`929c781…`, so this is a LATER ROUND. The prior round's head is that commit's parent,
`5192c4cb003fcfc12a464e1f8c574a8be44f9af6`. Round 01 came back `Verdict: clean`. It left no
`escalations/NN-audit-*.md` (the feature has no `escalations/` directory), so no earlier
blocking finding needed re-running.

**The fix's own diff** is `git diff 5192c4c..HEAD` over the audited files. Most of it is the
`origin/main` merge (`6587c02`, gate-speed's `read_transcript_copy` / `session_subagents`).
That code is on the base (`origin/main` = merge base `324060e`) too, so it is not this
feature's change. The feature's own commit `09ce352` changes three rules:

- **R5 `capture_planning.py --claim-check --own-session` exit 7, and `feature-close.sh`'s
  refusal on it.** When any copy of the asking session's own transcript
  (`session_transcript_copies`) cannot be read (`read_transcript_copy`: `OSError`,
  `UnicodeDecodeError`), the check exits 7 before the exit-6 question, and the close refuses
  unconditionally. `--allow-unclaimed` does not pass it. This only applies to an id that
  matches `PINNABLE_SESSION_ID_RE`.
- **R6 `routing.load_lines` returns `[]` on `UnicodeDecodeError`.** Before, it raised. The
  readers of `load_lines` are:
  - `load_session_lines`, which feeds `coordinator_check.pinnable` / `warnings_for` and
    `manifest.session_first_instant`;
  - `unpinned_builder` (`routing.py --unpinned-builder`, which `feature-close.sh` refuses on,
    failing closed on a crash);
  - `refresh_for` and the record writer.
- `feature-close.sh` handling of exit 7: read at lines 885–891. Exit 7 is tested first and
  always refuses.

Method: `git archive HEAD`, `git archive origin/main` and `git archive 5192c4c` went into
`/tmp/plan-capture.yimorw/scratch/{head,base,prior}`. The base was given this feature's
directory, because it has no record for the feature. Every run used a fresh fake `HOME` whose
`~/.claude/projects/<dir>/<id>.jsonl` copies were crafted per case:

- `IN` = `-home-user-agentTooling`, `OUT` = `-home-user`;
- S = `aaaaaaaa-1111-2222-3333-444444444444` (the session asking);
- R = `cccccccc-…` (the router named in a crafted `routing.json`);
- "non-UTF8" = a line `\xff\xfe not utf8` appended (or the stated byte placement).

The scripts were `attack.py` and `attack2.py` in the scratch directory.
`CLAUDE_CODE_SESSION_ID` was unset for every run. `feature-close.sh` was not run end to end,
because it runs the gate and opens a PR. Its reaction to each exit code was read from the
code: a non-zero `--unpinned-builder` exit means "router check could not run" and the close
refuses; output from it means a refusal naming the builder; claim-check exit 6 or 7 means a
refusal.

## Inputs tried

"close" = what `feature-close.sh` does with that result.

| # | rule | input | head | prior head | base |
|---|---|---|---|---|---|
| A1 | R6 / builder | R's transcript: launch line, then a line with cwd `<checkout>/.worktrees/<slug>` | rc 0, builder printed → close refuses | same | same |
| A2 | R6 / builder | A1 + trailing non-UTF8 line | rc 0, nothing → **close goes on** | rc 1 traceback → close refuses | rc 1 traceback → close refuses |
| A3 | R6 / builder | non-UTF8 line first, then A1 | rc 0, nothing | rc 1 | rc 1 |
| A4 | R6 / builder | A1 with one `\xff` inside a JSON string | rc 0, nothing | rc 1 | rc 1 |
| A5 | R6 / builder | R's transcript absent | rc 0, nothing | rc 0, nothing | rc 0, nothing → close goes on |
| A6 | R6 / builder | R's transcript emptied | rc 0, nothing | rc 0, nothing | rc 0, nothing → close goes on |
| A7 | R6 / builder | R's transcript cut to its launch line | rc 0, nothing | rc 0, nothing | rc 0, nothing → close goes on |
| A8 | R6 / builder | A1 + trailing `\x80` line | rc 0, nothing | rc 1 | rc 1 |
| B1 | R6 / pinnable | OUT 10:00 (/home/user), IN 12:00 (checkout), both valid | pin 1 | pin 1 | pin 1 |
| B2 | R6 / pinnable | B1 with a non-UTF8 line in the OUT copy | **pin 0** | pin 1 (traceback caught) | pin 1 |
| B3 | R6 / pinnable | OUT copy removed, IN 12:00 | pin 0 | pin 0 | pin 0 |
| B4 | R6 / pinnable | IN 10:00 + non-UTF8, OUT 12:00 | pin 1 | pin 1 | pin 1 |
| B5 | R6 / pinnable | IN 10:00, OUT 12:00, valid (the feature's case) | pin 0 | pin 0 | pin 1 |
| C1 | R6 / session-start | OUT 10:00 + non-UTF8, IN 12:00 | prints 12:00 | traceback rc 1 | traceback rc 1 |
| C2 | R6 / session-start | OUT 10:00 valid, IN 12:00 | 10:00 | 10:00 | 10:00 |
| C3 | R6 / session-start | OUT removed, IN 12:00 | 12:00 | 12:00 | 12:00 |
| C4 | R6 / set-window-from | `set-window-from 2026-01-01T11:00:00Z --session S`, OUT 10:00 + non-UTF8, IN 12:00 | refused ("starts at 12:00 and 11:00 is earlier") | traceback rc 1 | traceback rc 1 |
| C5 | R6 / set-window-from | same, OUT valid | accepted | accepted | accepted |
| D1 | R5 | `--claim-check --own-session S <checkout>`, IN 10:00 only (S pinnable, unclaimed) | rc 6 → close refuses | rc 6 | (no `--own-session`) rc 0 → close goes on |
| D2 | R5 | IN 10:00 valid + OUT 12:00 non-UTF8 | rc 7 → close refuses | rc 1 → refuses ("could not run") | rc 0 → goes on |
| D3 | R5 | IN 10:00 non-UTF8 + OUT 12:00 valid | rc 7 | rc 1 | rc 0 |
| D4 | R5 | IN copy a dangling symlink, OUT 12:00 valid | rc 0 → goes on | rc 0 | rc 0 |
| D5 | R5 | IN copy a symlink to a non-UTF8 file, OUT 12:00 | rc 7 | rc 1 | rc 0 |
| D6 | R5 | IN `<S>.jsonl` a directory, OUT 12:00 | rc 0 → goes on | rc 0 | rc 0 |
| D7 | R5 | OUT 10:00 non-UTF8 (began elsewhere), IN 12:00 | rc 7 | rc 1 | rc 0 |
| D8 | R5 | no transcripts | rc 0 | rc 0 | rc 0 |
| D9 | R5 | id `*`, `-x`, empty (round 01 rows 23–24; the regex gate is unchanged and now also guards exit 7) | no exit 7, as round 01 | — | — |
| E1 | close | exit 7 with `--allow-unclaimed "<why>"` (read from the code) | refuses: the exit-7 branch comes first and never reads the reason | — | — |

## Findings

| class | input | head | base | evidence |
|---|---|---|---|---|
| non-blocking | A2/A3/A4/A8: the routing record's router transcript `~/.claude/projects/<dir>/<R>.jsonl` holds the builder line plus one byte that is not UTF-8 | `routing.py --self --unpinned-builder <slug>` rc 0, prints nothing, so `feature-close.sh` goes on with the router unpinned | rc 1 (`UnicodeDecodeError` in `load_lines`), so the close refuses "router check could not run" | **pre-existing capability.** The writer is anyone who writes `~/.claude/projects/` (outside the project root). Claude Code itself serializes valid UTF-8, so a session's tool payload cannot plant the byte. On the base the same writer removes, empties or truncates that transcript, and `routing.py --self --unpinned-builder cloud-claim-moved-cwd` on `base/` then returns rc 0 with no output, so the close goes on (rows A5, A6, A7). Prior head: rc 1, so the fix introduced this, not a late discovery. `attack.py` |
| non-blocking | B2: S's OUT copy (began in `/home/user` at 10:00) carries a non-UTF8 line; the IN copy (checkout, 12:00) is valid | `coordinator_check.py --pinnable S /home/user/agentTooling` rc 0 (pinnable) | rc 1 | **pre-existing capability.** The writer is the same transcript writer. On the base, removing the OUT copy gives the same outcome: `--pinnable S /home/user/agentTooling` on `base/` → rc 0 (row B3). The same holds for C1 (`session-start` prints 12:00 where the base gives a traceback; on the base, with OUT removed, it prints 12:00, row C3). Prior head: pin 1. `attack.py` |
| non-blocking | D4/D6: the IN copy of the asking session's own transcript (where it began) is a dangling symlink or a directory; the OUT copy is valid | claim-check `--own-session` rc 0, so the close goes on (no exit 7: `session_transcript_copies` lists only `is_file()` paths; `pinnable` judges from OUT and says no) | rc 0 (no own question) | head result = base result (and = prior head's). `attack.py` rows D4, D6 |

## Non-blocking findings

1. **The router-builder check passes a router transcript that is not UTF-8. Pre-existing
   capability.**
   - Results: head `--unpinned-builder` rc 0 with no output, so the close goes on. Base and
     prior head crash with `UnicodeDecodeError`, so the close refuses.
   - Why: R6 makes `load_lines` return `[]` for the whole file. One stray byte anywhere hides
     every builder line before it.
   - What the rule should do instead: `unpinned_builder` should not treat an undecodable
     transcript as an empty one. Either read with `errors="replace"` (or line by line in
     binary, decoding each line and skipping only the bad one), or have `load_lines` signal
     "unreadable" so that `unpinned_builder` fails closed (rc ≠ 0) as the base did.
   - What would close the capability itself: the close cannot tell a deleted or truncated
     router transcript from a router that never built. Refuse when a routing record names a
     session whose transcript is missing, or record a transcript digest at start.
   - File in `self/BACKLOG.md`.
2. **`pinnable` / `session_first_instant` drop a non-UTF8 copy as if it were absent.
   Pre-existing capability.**
   - Results: head pins (B2) and `session-start` prints the later copy's instant (C1). The
     base gives pin 1 and a traceback.
   - The base pins, and prints the same instant, when the same writer removes that copy
     (B3, C3).
   - What the rule should do instead: treat an unreadable copy as unknown. `pinnable` should
     answer no, and `session_first_instant` should refuse, rather than judging from the
     remaining copies.
   - `set-window-from` already fails toward refusal here (C4).
3. **The exit-7 refusal does not see a copy that is not a regular file.**
   - Results: when the copy the session began in is a dangling symlink or a directory, the
     claim check skips it silently. `pinnable` then judges from the later copy, and the close
     goes on (D4, D6). The base and the prior head do the same.
   - What the rule should do instead: in the exit-7 check, list the candidates as
     `routing.find_session_transcripts` does (every `<id>.jsonl` match). Count any match that
     is not a readable regular file as unreadable, so the close refuses with exit 7.

## Blocking findings

None. R5 is a new refusal. It exits 7 and the close always refuses on it, including under
`--allow-unclaimed`. Where it does not fire (D4, D6, D8), the close does what the base does.
R6 gives a more permissive result than the base for two inputs (A2–A4/A8 and B2). In both,
the writer of the precondition (a non-UTF8 byte in a transcript under `~/.claude/projects/`)
already gets the same outcome on the base by deleting or truncating that transcript (rows A5–A7
and B3, run on the base copy).
