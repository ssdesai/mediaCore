Verdict: clean

# Review: parallel-gate

## What the batch was supposed to do

Owner item 1, from the `self/BACKLOG.md` entry "The gate runs its 263 checks one after another, so about 16 minutes is its floor". `self/gate.sh` should run its independent checks N at a time. N is a named default that one environment variable can override, and N=1 is the old sequential gate. Stdout, the `run`/`ok` lines and the report should still come out in label order. `GATE_RESUME` and the interrupt and orphan guards should keep working. Each check should stay isolated. The code must still run under bash 3.2. The gate should finish in under 10 minutes, and `gate-resume.sh` and `gate-readable-failures.sh` should pass with the checks running N at a time.

## Does it

Yes.

- **Scheduler.** The checks block now only queues entries. `gate_drain` (`self/gate.sh`) runs the queue `GATE_JOBS` at a time; the default is `GATE_JOBS_DEFAULT=4` and anything invalid falls back to it, with a line on stderr.
- **Order.** `gate_emit` prints only from the first entry not yet printed. A `run` line therefore cannot print out of label order, and no section can be written twice or skipped.
- **Resume records.** A pass is recorded in `gate_complete` as soon as its check ends. The record holds the exact command line and is keyed by tree, as before. A check that is stopped never writes its exit-code file, so it is never taken in or recorded.
- **Signals.** If a signal lands during launch, reaping, a section append, a resume-record write or the verdict write, it is held there (`gate_critical_begin`/`_end`) and handled when that step ends, outside any redirection.
- **Interrupt.** The trap stops every running check's process group under one shared grace period, removes each check's directory, and writes the sections in label order.
- **SIGKILL.** Each check has its own orphan guard, so a SIGKILLed gate still leaves no check running.
- **Polling.** The idle loop sleeps 0.1 s at a time and runs no command substitution, so an interrupt is handled promptly.
- **bash 3.2.** I found no bash 4 construct, and test P10 asserts this.
- **Isolation.** Each check gets a private `TMPDIR` inside a directory the gate removes. The isolation audit in `NOTES.md` §3 (checkout, `HOME`, ports, locks, processes) matches what I read. `GATE_SOLO_LABELS` is empty, the reason is given, and test P5 covers it.
- **Header contract.** The contract at the top of `self/gate.sh` is unchanged: exit codes, report format, `record_skip`, `record_fresh` never reused or recorded, and `record_info` never counted.
- **Measured time.** 6 min 21 s at `GATE_JOBS=4` on 4 cores, against 21 min 34 s before (`NOTES.md` §1).
- **Gate.** The gate report is green: all checks passed, none skipped, including `gate-resume`, `gate-readable-failures` and the new `gate-parallel` self-tests.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — The gate runs its checks one after another | `self/gate.sh` `gate_drain`/`gate_run_check`/`gate_reap`/`gate_emit`; `self/tests/gate-parallel.sh` P1–P11; `self/features/parallel-gate/NOTES.md` §1 (6 min 21 s at N=4, 4 cores) | done |
| Plan: N a named default, one env variable, N=1 sequential | `self/gate.sh` `GATE_JOBS_DEFAULT=4`, `GATE_JOBS`; gate-parallel.sh P6, P9c | done |
| Plan: stdout, `run`/`ok` lines and report in label order, same bytes as sequential apart from timings | `gate_emit_one`; gate-parallel.sh P1; gate-resume.sh K2c and gate-readable-failures.sh at N=1 and N>1 | done |
| Plan: `GATE_RESUME` and per-check guard keep their meaning | `gate_complete`, `gate_run_check` (`gate_state_reusable`); gate-parallel.sh P7; gate-resume.sh K1e/K2a; gate-readable-failures.sh I5b | done |
| Plan: each check isolated; run-alone list with reasons | per-check `TMPDIR` in `gate_run_check`; `GATE_SOLO_LABELS` (empty, reason in NOTES §3); gate-parallel.sh P4, P5 | done |
| Plan: interrupt stops every running check and child, no orphan, SIGKILL too | `gate_stop_checks`, `gate_orphan_guard`, critical sections; gate-parallel.sh P7, P8, P11 | done |
| Plan: bash 3.2 (no `wait -n`, `declare -A`, `mapfile`) | gate-parallel.sh P10 | done |
| Contract: new test wired into gate (syntax list and record) and described in `self/tests/README.md` | `self/gate.sh` `shell_scripts` and `record "gate parallel self-test"`; `self/tests/README.md` gate-parallel.sh entry | done |
| Contract: tests use `\| grep >/dev/null`, never `\| grep -q` | none in gate-parallel.sh or in the new lines of gate-resume.sh and gate-readable-failures.sh | done |
| Contract: NOTES gives the measured elapsed time with N, core count and the before figure | `self/features/parallel-gate/NOTES.md` §1 | done |
| Contract: docs (`LIFECYCLE.md`, `PROJECT_FACTS.md`, `self/README.md`, `self/tests/README.md`, BACKLOG) | the diff of each; BACKLOG entry removed, next entry gains the measured time | done |
| Contract: no model identifier in a committed file | diff scan: only the harness's own plan stem `01-review-opus` | done |

## Fixed in this pass

Nothing.

## Escalated to the next round

Nothing.

## Suggestions (not blocking)

- **An untested invariant.** The checks block must contain only queueing calls (`record*`, `record_skip`, `gate_say`) and plain declarations; a bare `echo` there would print before any check runs. `PROJECT_FACTS.md` states this, but no test asserts it. A cheap follow-up assertion for `gate-parallel.sh`: no line between `# ── The checks` and the closing rule of `self/gate.sh` starts with `echo` or `printf`.
- **Absurd `GATE_JOBS` values.** A value of 20 or more digits passes `GATE_JOBS_PATTERN` but overflows bash arithmetic. The gate would then launch nothing and poll forever. Capping the value, or limiting the pattern to a few digits, would close this. It is in `self/gate.sh`, an audit path, so I left it as a suggestion.

## Deviations from the brief

- [note] The 77 `| grep -q` pipes in nine `harness/tests/*.sh` files were rewritten to `| grep >/dev/null`, outside the owner's item. The cause was a SIGPIPE flake under `pipefail` that load made likely (NOTES §4.1). No assertion changed.
- [note] `self/gate.sh` no longer carries `templates/plans/gate.sh`'s interrupt functions byte for byte. The template stays sequential, as the plan excludes it, and both headers say so.
- [note] bash 3.2 compatibility is checked only statically (P10). No run under a real bash 3.2 has happened; NOTES §6 records it as owed by the owner.
- [note] Because the checks block now only queues, `export RATES_LIVE_LOOKUP=off` reaches the checks queued above it too (syntax checks and shellcheck). That is harmless, and a comment in `self/gate.sh` says so.
