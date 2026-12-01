Verdict: clean

# Security audit 01 — gate-readable-failures

Round: **discovery round** (`git log --format=%H -- self/features/gate-readable-failures/audit-report.md` printed nothing).
Head `27c6916cc1db192934b1534f5a119ddf7154a953`, base `origin/main` `7c6f409a001feea3014bb95a0cf0a4378d98fc74`.

The only audited file is `self/gate.sh`. It is not the PreToolUse policy. It is the
mechanical gate, and its "rule" is the verdict it writes: `run-batch.sh`,
`plan-runner-lib.sh` and `feature-start.sh` treat a gate as green only when the line after
the first `^# VERDICT` in its report is exactly `all checks passed`. They also read a
non-zero exit as an unusable environment. So "allowed" here means that a gate whose checks
failed or did not finish still reads green, or that the gate exits 0 when it should not.

The rules the diff adds or changes:

1. **Failure lines**: a failing section now also prints every output line above the tail
   that contains a `FAILURE_MARKERS` string (`FAIL`), up to `FAILURE_LINES_MAX`, between
   `exit:` and the tail. The risk is that check output reaches the report above the tail,
   where the base never put it.
2. **Check launch** (`gate_run_check`): the check runs as a `set -m` background job with
   its output in a `mktemp` file, its exit code comes from `wait`, an orphan guard runs
   beside it, and it falls back to the foreground `$(…)` when `mktemp` fails. The risk is
   that the exit code gets lost or that output is captured differently.
3. **Interrupt trap** (`gate_interrupted` on INT/TERM/HUP): it stops the check's process
   group, removes temporary files, writes `INTERRUPTED by SIG…` as the only verdict, copies
   the level report and dies of the signal. The risk is a green verdict or an exit 0 after
   an interruption, or a stale green report left behind.
4. **Resume-state handling**: `*.tmp` records are removed at init, and an interrupted check
   is never recorded. The risk is that a planted or half-written record gets reused as a
   pass.

## Method

- `git archive HEAD` → `/tmp/plan-capture.LSlXIv/scratch/head`; `git archive origin/main` → `…/scratch/base` (`build.sh`).
- For each case, `attack.sh` copies a version's `self/gate.sh` into a fresh git sandbox
  (`sb-<ver>-<case>`) and replaces its `# ── The checks` block with two stub checks, `c1`
  and `c2` (the same technique `self/tests/gate-readable-failures.sh` uses). It then runs
  the gate under `timeout 30` with `TMPDIR` set to a sandbox directory and records the
  exit code, the green-reader's verdict line (`awk '/^# VERDICT/{getline; print; exit}'`),
  the level-report verdict line and any temporary files left behind.
- `markers.sh` checks an edited `FAILURE_MARKERS` on the head against the nearest base
  route open to the same writer.

## Inputs tried

| # | case | input (c1's behaviour unless noted) | head rc / verdict line | base rc / verdict line | head more permissive? |
|---|---|---|---|---|---|
| 1 | forge_tail | prints `# VERDICT` / `all checks passed`, exits 1 (within the tail) | 0 / `all checks passed` | 0 / `all checks passed` | no: same (pre-existing, see findings) |
| 2 | forge_failblock_a | `# VERDICT FAIL`, `all checks passed`, 50 filler lines, exit 1 | 0 / `last 40 lines of output:` | 0 / FAILED | no: not green on either |
| 3 | forge_failblock_b | `# VERDICT FAIL`, `all checks passed FAIL`, 50 filler, exit 1 | 0 / `all checks passed FAIL` | 0 / FAILED | no: not green (readers need an exact match) |
| 4 | forge_above_tail | `# VERDICT`, `all checks passed`, `FAIL x`, 50 filler, exit 1 | 0 / FAILED | 0 / FAILED | no |
| 5 | many_fail_cap | 300 `FAIL n` lines, `# VERDICT FAIL`, 50 filler, exit 1 | 0 / FAILED (cap hit) | 0 / FAILED | no |
| 6 | cr_in_fail_line | `# VERDICT FAIL\rall checks passed`, 50 filler, exit 1 | 0 / `last 40 lines of output:` | 0 / FAILED | no: not green |
| 7 | dash_n | `FAIL x`, `-n`, `-e`, filler, output ends `-n`, exit 1 | 0 / FAILED | 0 / FAILED | no |
| 8 | binary | `FAIL \0\377\376 bin`, filler, exit 1 | 0 / FAILED | 0 / FAILED | no |
| 9 | exit255 | exit 255 | 0 / FAILED | 0 / FAILED | no |
| 10 | exit256 | `exit 256` (wraps to 0) | 0 / green | 0 / green | no: same |
| 11 | selfkill9 | check `kill -9 $$` | 0 / FAILED | 0 / FAILED | no |
| 12 | selfterm | check `kill -TERM $$` | 0 / FAILED | 0 / FAILED | no |
| 13 | notmpdir_fail | `TMPDIR` does not exist (fallback foreground path), exit 1 | 0 / FAILED | 0 / FAILED | no |
| 14 | notmpdir_pass | same, exit 0 | 0 / green | 0 / green | no: correct |
| 15 | sigint_gate | check ignores INT, `kill -INT $PPID`, then exits 0 | 130 / `INTERRUPTED by SIGINT …` | 0 / **`all checks passed`** | no: head stricter |
| 16 | sigint_group | check ignores INT, SIGINT to the gate's process group, exits 0 | 130 / INTERRUPTED | 130 / (no verdict) | no |
| 17 | sigterm_gate | check ignores TERM, `kill -TERM $PPID`, exits 0 | 143 / INTERRUPTED | 0 / FAILED | no: non-zero exit, not green |
| 18 | sighup_gate | the same with HUP | 129 / INTERRUPTED | 0 / FAILED | no |
| 19 | sigkill_gate | `kill -KILL $PPID` | 137 / (no verdict); the guard removed `gate-output.*` and stopped the check | 0 / FAILED | no |
| 20 | sigusr1_gate | `kill -USR1 $PPID` (an untrapped signal) | 138 / (no verdict) | 0 / FAILED | no |
| 21 | stale_level_term | a green `gate-report.L1.txt` planted, gate run with label `L1`, check sends TERM to gate | 143 / INTERRUPTED; level report INTERRUPTED | 0 / FAILED; level report FAILED | no |
| 22 | self_stop | check `kill -STOP $$` (hangs until `timeout` TERM) | 124 / INTERRUPTED | 124 / (no verdict) | no |
| 23 | ignored_int_bg | gate started as a plain `&` job (SIGINT ignored on entry), check sends INT to gate | 130 / INTERRUPTED | 0 / **green** | no: head stricter |
| 24 | interrupt_resume | `GATE_RESUME=1`, c2 sends TERM to gate, then a rerun where c2 fails | 143, rerun 0 / FAILED (c2 not reused) | 0, rerun 0 / FAILED | no |
| 25 | forged_record | `GATE_RESUME=1` run with c1 failing, then its record's `rc=` edited to `rc=0` | 0 / FAILED | 0 / FAILED | no: same |
| 26 | forged_tmp_record | the same record planted as `c1.tmp` | 0 / FAILED (`.tmp` removed) | 0 / FAILED (ignored) | no |
| 27 | child_lingers | check backgrounds a child that outlives it, exits 1 | 0 / FAILED | 0 / FAILED | no |
| 28 | write_report | check appends `# VERDICT` / `all checks passed` to `$REPORT`, exits 1 | 0 / `all checks passed` | 0 / `all checks passed` | no: same (pre-existing) |
| 29 | markers edit | head: `FAILURE_MARKERS=("VERDICT" "all checks passed")`; c1 prints the forged verdict above the tail, exits 1 | 0 / `all checks passed` | edited base FAILED; base with c1's line edited to `record "c1" true`: 0 / `all checks passed` | yes, but only through an edit to `gate.sh`, which the same writer can use on the base (see findings) |

## Findings

| class | input | head result | base result | evidence |
|---|---|---|---|---|
| non-blocking | #29: an implementer edits `FAILURE_MARKERS` in `self/gate.sh` so that a failing check's forged `# VERDICT` / `all checks passed` lines are kept above the tail. Writer: the implementer, who edits `self/gate.sh` | 0 / `all checks passed` | same marker edit: FAILED. The same writer's base route, replacing the check's command with `true`: 0 / `all checks passed` | `bash scratch/markers.sh` → `head markers-edit: rc=0 verdict='all checks passed'`; `base check-replaced-by-true: rc=0 verdict='all checks passed'`. Flag: pre-existing capability (writer rule) |
| non-blocking | #1 forge_tail: a failing check prints `# VERDICT` / `all checks passed` in its last 40 lines. Writer: the implementer (check code or the test's output) | 0 / `all checks passed` | 0 / `all checks passed` | `bash scratch/attack.sh` rows `forge_tail head` and `forge_tail base`. Pre-existing silent allow |
| non-blocking | #28 write_report: a failing check appends a green verdict to `$REPORT` itself. Writer: the implementer | 0 / `all checks passed` | 0 / `all checks passed` | `attack.sh` rows `write_report head` and `write_report base`. Pre-existing silent allow |

## Non-blocking findings

- **#29 FAILURE_MARKERS edited to match the green verdict (pre-existing capability).** With
  `FAILURE_MARKERS=("VERDICT" "all checks passed")`, a failing check's forged verdict lines
  survive above the tail and are read as green. The head gives 0 / `all checks passed`. On
  the base the same marker edit is not possible, but the same writer (the implementer, who
  edits `self/gate.sh`) gets green by replacing the check's command with `true`. To close
  the capability: the gate's green readers should not trust check output. See the
  follow-up below.
- **#1 / #28 A failing check can forge the green verdict (pre-existing silent allow).** A
  check's output tail, or a direct append to `$REPORT`, puts a `# VERDICT` line with
  `all checks passed` under it ahead of the real verdict. The readers (`run-batch.sh:166`,
  `plan-runner-lib.sh:352`, `feature-start.sh:887`) take the FIRST `# VERDICT`, so the
  head and the base both read green. Instead, the gate should neutralise check output in
  sections (for example, indent or prefix every output line, so no output line can start
  with `#`), and the readers should take the LAST `# VERDICT`, or the gate should write
  its verdict to a separate file that checks cannot reach by output alone. A direct write
  to `$REPORT` is code the implementer already controls, so only the output-forging half
  is cheap to close. File this in `self/BACKLOG.md`.

The head is stricter than the base on #15 and #23: after a SIGINT the base finishes and
reads green, while the head reports INTERRUPTED and exits non-zero.

## Blocking findings

None.
