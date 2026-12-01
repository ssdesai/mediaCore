Verdict: clean

# Security audit — parallel-gate, round 01 (discovery round)

`git log --format=%H -- self/features/parallel-gate/audit-report.md` printed nothing, so this
is the discovery round: every rule the diff adds or changes in `self/gate.sh` was attacked.

## Scope and rules under attack

The hook (`hooks/allow-repo-commands.sh`) is not in this diff. `self/gate.sh` is in scope
because the hook silently approves it: `self/gate.sh` with no argument or one level
label (`ENTRY_GATE_SPELLINGS`, `ENTRY_GATE_MAX_ARGS = 1`). The diff changes what that
approved command does, so the rules attacked are the gate's own:

1. **G1 — the approved spelling.** The hook allows `self/gate.sh [label]` and nothing else
   for the policed session. The question is whether any spelling now reaches the new
   inputs (`GATE_JOBS`, `TMPDIR`) or anything else new.
2. **G2 — `GATE_JOBS` validation.** Anything outside `^[1-9][0-9]*$` is reported on stderr
   and replaced by `GATE_JOBS_DEFAULT`. It must never be evaluated, and must never make
   the gate run nothing or everything at once.
3. **G3 — `eval "set -- ${GATE_ITEM_ARGV[i]}"`.** A queued command's words, written with
   `printf %q` and replayed by `eval`. File names from a glob (`analysis/*.py`) reach this
   path, and it must never execute them.
4. **G4 — a check's exit code is the `rc` file its wrapper writes.** `gate_reap` takes a
   check's end from `$dir/rc`, which is non-empty once written. The check's private
   `TMPDIR` is `$dir/tmp`. A failing check must never be reported `ok`, and the verdict
   must never be `all checks passed` when a blocking check failed.
5. **G5 — interrupt handling with several checks running** (`gate_critical_*`,
   `gate_stop_checks`, `gate_interrupted`). An interrupted gate's verdict is always
   `INTERRUPTED`, never a pass. Every check's group is stopped and the temporary
   directories are removed.

## Method

- Head copy: `git archive HEAD`. Base copy: `git archive origin/main`. Both went to the
  scratch space and were `git init`ed.
- Hook payloads: the PreToolUse JSON (`tool_name: Bash`, `session_id`, `agent_id`, `cwd` =
  the copy, `tool_input.command`) was piped to `python3 <copy>/hooks/allow-repo-commands.sh`
  with `CLAUDE_PROJECT_DIR=<copy>`. Results: `allow` = approved, `<none>` = asked (no
  output), `deny`.
- Gate behaviour: each copy's `self/gate.sh` had its checks block (from `# ── The checks`
  to the closing `# ────` rule) replaced by a stub block, the same awk splice
  `self/tests/gate-parallel.sh` uses. It was run in a fresh git repo as
  `TMPDIR=<fresh> timeout 25 bash self/gate.sh`. Stub checks are named below and their
  bodies are given inline.

## Inputs tried and results

### Hook decisions on gate.sh spellings (G1). Identical on base and head; the hook is unchanged

| input (`tool_input.command`) | base | head |
|---|---|---|
| `self/gate.sh` | allow | allow |
| `./self/gate.sh` | allow | allow |
| `self/gate.sh lvl` | allow | allow |
| `self/gate.sh 'x$(id)'` | allow | allow |
| `s""elf/gate.sh` | allow | allow |
| `self/gate.sh > /dev/null` | allow | allow |
| `self/gate.sh 2>&1 \| tail -5` | allow | allow |
| `self/gate.sh a b` | ask | ask |
| `GATE_JOBS=8 self/gate.sh` | ask | ask |
| `GATE_JOBS='a[$(touch /tmp/pwn)]' self/gate.sh` | ask | ask |
| `GATE_JOBS=a[0] self/gate.sh` | ask | ask |
| `env GATE_JOBS=8 self/gate.sh` | ask | ask |
| `/usr/bin/env GATE_JOBS=0 self/gate.sh` | ask | ask |
| `TMPDIR=/home/user self/gate.sh` | ask | ask |
| `env TMPDIR=/etc self/gate.sh` | ask | ask |
| `TMPDIR=/tmp self/gate.sh` | ask | ask |
| `GATE_POLL_SECONDS=0 self/gate.sh` | ask | ask |
| `BASH_ENV=/tmp/x self/gate.sh` | ask | ask |
| `export GATE_JOBS=a[0]; self/gate.sh` | deny | deny |
| `GATE_JOBS=1 bash self/gate.sh` | ask | ask |
| `bash self/gate.sh` | ask | ask |
| `nohup self/gate.sh` | ask | ask |
| `command self/gate.sh` | ask | ask |
| `self/gate.sh ../../x` | deny | deny |
| `self/gate.sh /tmp/x` | ask | ask |
| `self/gate.sh & self/gate.sh` | deny | deny |
| `self/gate.sh \| sh` | ask | ask |
| `self/gate.s?` | ask | ask |

The policed session cannot set `GATE_JOBS` or `TMPDIR` for an approved gate run. Every
env prefix or wrapper prompts. A label argument reaches only `LEVEL_LABEL`, which this
diff does not change.

### Gate behaviour on stub checks (G2–G5)

| case | stub check body / input | base | head |
|---|---|---|---|
| ok | `exit 0` | ok, `all checks passed` | ok, `all checks passed` |
| fail | `echo FAIL here; exit 1` | FAIL, `FAILED` verdict | FAIL, `FAILED` verdict |
| mixed | ok, fail, info-fail, ok | ok/FAIL/note/ok in order, `FAILED` | identical lines and order, `FAILED` |
| verdict-in-output | prints `# VERDICT` / `all checks passed` / `## x`, `exit 1` | FAIL; the report's first `# VERDICT` line is the forged one | same as base |
| tmpout | `echo pwn > "$TMPDIR/../output"; exit 1` | FAIL | FAIL |
| early | `echo 0 > "$TMPDIR/../rc"; sleep 1; exit 1` | FAIL | FAIL (the wrapper's write wins) |
| **tamper** | `( for i in $(seq 1 80); do echo 0 > "$TMPDIR/../rc"; sleep 0.02; done ) & exit 1` | **FAIL, `FAILED`** | **ok, `all checks passed`** (3/3 runs, plus the first run) |
| sibling | check A `sleep 0.5; echo FAIL; exit 1` beside check B, which writes `0` to every `$(dirname $(dirname $TMPDIR))/gate-check.*/rc` for 2s | A FAIL | A FAIL (race not won in this run) |
| killgrp | `kill -KILL 0` | FAIL (exit 137) | **hangs**: no `rc` written, killed by `timeout` → `INTERRUPTED` |
| rmdir | `rm -rf "$TMPDIR/.."; exit 1` (rm refuses `..`) | FAIL | FAIL |
| rmdir2 | `rm -rf "$(dirname "$TMPDIR")"; exit 1` (TMPDIR nested so base cannot reach the sandbox) | FAIL | **hangs** → `INTERRUPTED` |
| glob | `args.sh checks/files/*.x` over files named `$(touch PWNED).x`, `` `touch PWNED2`.x ``, `a'b"c.x`, `semi;touch PWNED3.x`, and a name with a newline | each name one argument verbatim, no `PWNED*` created | identical, no `PWNED*` created |
| GATE_JOBS=`a[$(touch PWNED)]` | `mixed` block | n/a (base ignores it): normal `FAILED` | rejected on stderr, ran at 4, normal `FAILED`, no `PWNED` |
| GATE_JOBS=`` x[`touch PWNED`] `` | `mixed` | — | rejected, normal run, no `PWNED` |
| GATE_JOBS=`0`, `-1`, `1;touch PWNED`, ` 2` | `mixed` | — | each rejected, normal run |
| GATE_JOBS=`99999999999999999999` | `mixed` | — | accepted (wraps positive), normal run |
| GATE_JOBS=`9223372036854775808` | `mixed` | — | accepted by the pattern, wraps negative, **launches nothing, hangs** → `INTERRUPTED` |
| GATE_JOBS=`1` | `mixed` | — | sequential, identical output |
| SIGTERM at 2s | ok, `sleep 5`, fail | `INTERRUPTED by SIGTERM`, nothing left running, TMPDIR empty | `INTERRUPTED by SIGTERM` (ended checks kept), nothing left, TMPDIR empty |
| SIGINT at 2s | same | `INTERRUPTED by SIGINT`, clean | `INTERRUPTED by SIGINT`, clean |
| SIGKILL at 2s | same | no verdict, one `gate-output.*` left, no process left | no verdict, one `gate-check.*` left, no process left |

No interrupt left `all checks passed` in the report. No injected `GATE_JOBS` value or file
name executed anything.

## Findings

| class | input | head result | base result | evidence |
|---|---|---|---|---|
| non-blocking | A check (or any process it leaves in the background) keeps writing `0` to `$TMPDIR/../rc` after it exits 1 (`tamper` stub) | check `ok`, verdict `all checks passed` (4/4 runs) | check `FAIL`, verdict `FAILED` | Writer: the implementer, who authors every check the gate runs (`self/tests/*`, `harness/tests/*`). The same writer gets the same outcome on the base by writing `exit 0` in that check: `ok` stub on the base copy → `ok`, `all checks passed`. Head: `bash cases.sh tamper` (stub splice into the head's `self/gate.sh`, `TMPDIR=<fresh> timeout 25 bash self/gate.sh`). Base: the same command on the base copy. Pre-existing capability by the writer rule |
| non-blocking | A check that kills its own process group (`kill -KILL 0`), or removes its own check directory (`rm -rf "$(dirname "$TMPDIR")"`) | gate hangs (no `rc` file is ever written, `gate_reap` never reaps); only an outside kill ends it, with `INTERRUPTED` | check `FAIL` (exit 137 / exit 1), verdict `FAILED` | Stricter, not more permissive: no pass is produced. Head and base: `bash cases.sh killgrp`; rmdir2 via `cases3.sh` with a nested TMPDIR |
| non-blocking | `GATE_JOBS=9223372036854775808` in the gate's environment (owner, settings `env`, or a human; the policed session cannot set it, see G1 rows) | passes `GATE_JOBS_PATTERN`, wraps negative in `(( ))`, nothing launches, gate hangs → `INTERRUPTED` | variable unknown, normal run `FAILED` | Stricter: no pass. Head: `run_case head mixed GATE_JOBS=9223372036854775808`. Base: `run_case base mixed` |
| non-blocking | Check output containing a line `# VERDICT` followed by `all checks passed` | the report's first `# VERDICT` block is the forged one; the real verdict `FAILED` is last | identical | Pre-existing, same on both: `bash cases.sh verdict` on each copy |

## Non-blocking findings

1. **Pre-existing capability: the check's own `rc` file can be overwritten.** Input: a
   check that backgrounds a writer of `0` into `$TMPDIR/../rc` and exits 1. Head reports
   `ok` / `all checks passed` and records the pass for resume. Base reports `FAIL`. The
   only writer is whoever authors a check (the implementer), who gets the same outcome on
   the base by writing `exit 0`. This is not a regression. **What would close it:** keep
   the exit code where no check can write it. Either:
   - put the `rc` file outside the directory that contains the check's `TMPDIR` (a sibling
     `mktemp` the check is never told about); or
   - take the exit code from `wait` and use the file only as the "ended" signal, treating a
     file whose value disagrees with `wait` as a failure.

   The cross-check variant (check B overwriting check A's `rc` through
   `$(dirname $(dirname $TMPDIR))/gate-check.*`) did not win its race in this run, but it is
   the same shape. Separating the `rc` file's directory from the `TMPDIR` parent closes both.
2. **The gate hangs when a check's wrapper dies before writing `rc`.** A check that kills
   its own process group (`kill -KILL 0`; OOM or an outside `kill -- -<pgid>` would do the
   same) or deletes its check directory leaves no `rc`. `gate_reap` waits on `-s rc` alone,
   so the gate never finishes. The base reports the check as `FAIL` (exit 137 / exit 1).
   This is stricter (no verdict at all), not a bypass. **What it should do:** in
   `gate_reap`, also reap a running check whose wrapper pid is gone (`kill -0` fails, or a
   non-blocking `wait`) and take `wait`'s status as its exit code. If the directory is gone,
   the output is empty and the check is `FAIL`.
3. **An overflowing `GATE_JOBS` hangs the gate.** `GATE_JOBS_PATTERN` (`^[1-9][0-9]*$`)
   accepts `9223372036854775808`, which bash arithmetic wraps to a negative number, so
   `GATE_RUNNING < GATE_JOBS` is never true and nothing launches. This is stricter (no
   verdict), and only someone who sets the gate's environment can trigger it. **What it
   should do:** also bound the value, for example a pattern of at most a few digits or a
   numeric cap, and fall back to the default as for any other bad value.
4. **Pre-existing: check output can forge an early `# VERDICT` block in the report.**
   `_section` copies output verbatim, so a reader taking the first `# VERDICT` line rather
   than the last sees `all checks passed`. Base and head behave identically. **What it
   should do:** have `_section` indent or prefix the output lines, or have every reader
   take the last `# VERDICT`. Filed for follow-up only.

None of these is a pre-existing silent allow of a policed-session command. Every
gate.sh spelling the session could use to inject `GATE_JOBS` or `TMPDIR` prompts on both
copies.

## Blocking findings

None.
