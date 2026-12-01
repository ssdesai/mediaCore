Verdict: clean

# Review — gate-readable-failures

## What the batch was supposed to do

Owner's backlog queue item 5, held in both `self/gate.sh` and `templates/plans/gate.sh`:
(1) a failing section keeps its failure-marker lines that scrolled above the 40-line tail;
(2) a gate stopped by SIGINT/SIGTERM stops its running check and that check's children,
removes its temporary files, and leaves a report whose only verdict is the interruption,
with a repo-owned reset step in the template; (3) template-version bump, READMEs, backlog.

## Does it do it

Yes. Read from the diff against `origin/main`:

- **Item 1.** `_failure_lines` (one `awk`, fixed-string `index`, `LC_ALL=C`) prints the
  marker lines strictly above the tail, in order, capped at `FAILURE_LINES_MAX` with the
  overflow counted, and nothing when none is above the tail. That keeps a passing section,
  and a short failing one, byte-for-byte as before, and never prints a line twice. It runs
  only when `rc != GATE_STATE_PASS_RC`. Line counting matches `tail` because both read the
  same `echo "$out"`, so output with no trailing newline and CRLF output work.
  `FAILURE_MARKERS` is a named, repo-settable array; `=()` restores the old behaviour.
- **Item 2.** Each check runs as a `set -m` background job in its own process group. The
  gate `wait`s on it, so a trap fires during the check rather than after it.
  `gate_interrupted` does the following, in order:
  - ignores further signals
  - stops the group with SIGTERM, then SIGKILL after 5 s
  - removes the temporary index, the captured output and any `.tmp` record
  - appends an `INTERRUPTED` section and the `# VERDICT` line (or writes a fresh header first if the report hadn't started)
  - rewrites the level copy
  - dies of the same signal

  The interrupted check is never recorded. `GATE_VERDICT_WRITTEN` keeps a complete report
  from being overwritten. An orphan guard covers SIGKILL of the gate, and the next start
  sweeps half-written records. The template gains a well-documented REPO-SPECIFIC reset
  block before the report starts. Normal failure, `ENVIRONMENT UNUSABLE` and green exits
  are untouched (I10a–e).
- **Item 3.** Version 4 on both gates. `TEMPLATE_VERSIONS` has a new hash and a comment
  pointing to the root README's "Adopting gate.sh version 4" hand-merge steps. The
  root README, `templates/README.md`, `AGENT_PLANS.md`, `PROJECT_FACTS.md`, `self/README.md`
  and `self/tests/README.md` are updated. The FAIL-lines backlog entry is removed. The
  interrupt entry is narrowed to the four limits that remain open.
- I diffed the mirrored text (every new function, `gate_tree_sha`, `gate_state_init`, and
  the constants block): it is identical in both gates.
- `self/tests/gate-readable-failures.sh` runs the real gate scripts for both gates (the
  template in a seeded sandbox). It covers F1–F9 and I1–I13, including SIGINT, SIGTERM and
  SIGHUP, a check that ignores SIGTERM, SIGKILL, the temporary index, stale `.tmp` records,
  stdin and the SIGINT disposition, and the reset block.
- `sync-check.sh` moved its pinned version from 3 to 4. No assertion was weakened.
- The gate is green on the head (`self/gate-report.txt`, "all checks passed", new self-test
  included). No verdict reader parses anything but the `# VERDICT` line, which a completed
  run writes exactly as before.

**Unverified here:** bash 3.2 / macOS at runtime. By reading, the new paths use no
bash-4-only syntax and no GNU-only tool: `set -m` instead of `setsid`, `sleep 0.1`, POSIX
`awk` with `ENVIRON` and a `\047` escape. The owner's Mac run is still owed, as it was for
#185.

## Fixed in this pass

- `self/features/gate-readable-failures/CHECKPOINT.md`: the `gate:` line said "not run". It
  now records the green gate run on the head.

## Escalated to the next round

None.

## Suggestions (not blocking, not changed)

These are under audit paths or are new work, so they are listed here rather than made.

- **No test checks that the copied gate text stays in sync.** The interruption and
  failure-line functions in `self/gate.sh` are labelled "templates/plans/gate.sh's
  functions, unchanged", but nothing asserts they match the template. A cheap check would
  extract each named function from both files with `sed -n '/^name() {/,/^}/p'` and
  compare them. It could live in `gate-readable-failures.sh` or `gate-resume.sh`.
- **The `FAIL` marker matches lines that passed.** In `self/gate.sh`, `FAILURE_MARKERS=("FAIL")`
  also matches passing lines whose labels contain FAIL (for example
  `ok    8a. … FAIL plan filenames well-formed`), so a red self-test's section lists those as
  "failure lines" too. This is harmless at today's counts, far below the 200-line cap. A
  marker of `"  FAIL  "` would match only the real failures.
- **Signal exits are still reported as an unusable environment.** The runners and
  `feature-start.sh` still call a gate that died of a signal "an unusable environment
  (exit 130)". The narrowed backlog entry already records this.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — A failing check's failure lines survive into the report | `templates/plans/gate.sh` `_failure_lines`/`_section`; `self/tests/gate-readable-failures.sh` F1a–F9 (both gates) | done |
| 2 — An interrupted gate leaves nothing that changes the next run's result | `gate_run_check`/`gate_interrupted`/`gate_orphan_guard`, template reset block; tests I1–I13 (both gates) | done |
| 3 — The template version, the READMEs and the backlog | `templates/plans/TEMPLATE_VERSIONS` gate.sh 4 + comment; `README.md` "Adopting gate.sh version 4"; `templates/README.md`; `self/BACKLOG.md` | done |
| Contract: assertions are black-box tests that fail on origin/main | `self/tests/gate-readable-failures.sh` runs both real gates; CHECKPOINT records red on the unchanged gates except guard rows | done |
| Contract: item 1 cannot hide a failure line (first/last/repeat/cap/CRLF/no newline/short output) | F3a–c, F4, F5a–c, F6, F7a–b | done |
| Contract: real signal handling, no false interruption, no leftovers, resume intact | I1–I9, I10a–e, I13 | done |
| Contract: exit code and verdict unchanged for completed runs | F2b byte-identical green report; I10a/c/e; readers parse only `# VERDICT` | done |
| Contract: bash 3.2 and macOS | read only: no bash-4 syntax or GNU-only flags on new paths; runtime run on the owner's Mac not done | done |
| Contract: tests not weakened | `self/tests/sync-check.sh` only re-pins 3→4; gate green | done |
| Contract: named constants, version line, READMEs, feature docs, gate green, backlog by name | constants blocks in both gates; `self/gate-report.txt`; `self/BACKLOG.md` diff | done |
| Contract: deviations recorded in NOTES.md | `self/features/gate-readable-failures/NOTES.md` | done |

## Deviations from the brief

- [note] A check that reads the terminal now hangs. Each check runs in a background process group, so a check that reads the terminal is stopped by SIGTTIN and the gate waits silently, where on main it waited for typing; this is disclosed in NOTES.md, the root README and the narrowed backlog entry.
- [note] The gate goes beyond the brief: it also traps SIGHUP, and an orphan guard beside each check stops the check when the gate is SIGKILLed (NOTES.md).
- [note] `self/gate.sh` gets no reset block: every self check keeps its state in its own `mktemp -d`, and its header says so.
- [note] The interrupt backlog entry is narrowed, not removed: the four open limits are listed under the new entry name.
