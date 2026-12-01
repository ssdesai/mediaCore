# parallel-gate — notes

## 1. The gate's time

Measured in this feature's Claude Code cloud container, **4 cores** (`nproc`).

| | checks | `GATE_JOBS` | elapsed |
|---|---|---|---|
| before: the start's base gate (`feature-start.sh`, tree at `origin/main` when started) | 263 | (sequential) | **21 min 34 s** |
| after: `./self/gate.sh`, first full run (before the slot cap below) | 264 | 4 | 6 min 17 s (user 15 min 45 s, sys 4 min 49 s) |
| after: second full run (the slot cap) | 264 | 4 | 6 min 14 s |
| after: final run, all fixes in, green | 264 | 4 | **6 min 21 s** (user 15 min 47 s, sys 4 min 43 s) |

The base gate took 21 min 34 s here, not the "about 16 minutes" `gate-speed` measured in
its container, nor the "about 17" the brief expected: this container is slower. Compare
the rows above with each other, not with other containers' figures. The sum of the base
gate's per-check durations was about 1,300 s, so 4 at a time cannot go much under 5.5
minutes; checks also run slower beside each other (the harness smoke test went from 159 s
alone to 176 s at 4).

The longest checks at the base gate, now `GATE_FIRST_LABELS`, started first: the harness
smoke test 159 s, `feature-lifecycle.sh` 147 s, `security-audit.sh` 105 s,
`brief-conformance.sh` 98 s, `self-settings.sh` 74 s, the grammar differential 66 s. They
may hold at most N − 1 slots while any other check is still to start. The first run let
them take all four, and the head of the label order (`bash -n run-plans.sh`) waited about
100 s to start: no `run` line for that long.

## 2. Design

- **Queue, then drain.** `record`, `record_info`, `record_fresh`, `record_skip` and the new
  `gate_say` (the section banners, which were bare `echo`s) only append to the queue;
  `gate_drain`, called once after the checks block, runs it. The alternative, launching
  from `_record` as each is declared and printing on the way, would have needed the same
  banner change and a drain at the end anyway, and could not start the long checks first.
- **Printing in label order.** `gate_emit` walks the queue from its first unprinted entry:
  a line or skip prints; a check that has ended prints its `run` line (if not yet shown),
  appends its section, prints its result line; a check still running prints its `run` line
  and stops the walk. So stdout and the report are what the sequential gate writes, and a
  `run` line with no `ok` after it is still the check being waited for — the earliest
  unfinished one. At `GATE_JOBS=1` the launch order is the label order and each check's
  `run` line prints as it starts, exactly as before.
- **The end of a check without `wait -n`.** Each check's process group is led by a subshell
  that runs it (`TMPDIR=<its dir>/tmp`, output to `<its dir>/output`) and then writes its
  exit code to `<its dir>/rc`. `gate_reap` looks for that file every `GATE_POLL_SECONDS`
  (0.1 s) while nothing else moves; `kill -0` cannot do it, since a finished, unreaped
  child is a zombie and `kill -0` succeeds on it. The code is read from the file: a `wait`
  cut short by a trapped signal returns the signal's status, not the check's.
- **Resume.** A check's pass is recorded as soon as it ends, not when it is printed, so a
  pass that ends while an earlier check still runs survives an interrupt or a SIGKILL.
  Reuse is unchanged: same tree, same command line, `rc=0`.
- **Interrupt.** The trap stops every running check's group (one SIGTERM grace for all,
  then SIGKILL), removes their directories, and writes, in label order, each section from
  the first unprinted entry: an ended check's own section, an `INTERRUPTED` one for each it
  stopped. With one check running — always so at `GATE_JOBS=1` — that is the sequential
  gate's report. Stdout names every stopped check (`during i1, i3 — the running checks and
  their process groups were stopped`). SIGKILL: each check's own orphan guard stops it.
- **Signals held through bookkeeping steps** (`gate_critical_begin`/`_end`; found by the
  second full run, §4).
- **`GATE_JOBS`** is validated (`^[1-9][0-9]*$`); anything else is said on stderr and the
  default used. Stdout gains no line at any N.
- **bash 3.2.** Indexed arrays, `printf -v`, `[[ =~ ]]` against a variable, `${a[@]+…}` for
  a possibly empty list; no `wait -n`, `declare -A`, `mapfile`, `${x^^}` or `$BASHPID`
  (`gate-parallel.sh` P10 greps for them). Not yet run under a real bash 3.2: the owner's
  Mac gate run is still owed.

## 3. Isolation

Every check now runs with a `TMPDIR` of its own, inside a directory the gate removes when
the check ends, so a fixed name under `$TMPDIR` cannot collide (`gate-parallel.sh` P4).
That covers the one shared temporary path found: the hook keeps its escalation counters in
`$TMPDIR/agenttooling-hook-state/`, keyed by session id, and the hook tests use fixed ids.

The rest was checked by reading and by the runs:

- **The checkout.** `git status --porcelain --ignored` after a full run shows only
  `__pycache__/` directories (CPython writes a `.pyc` under a temporary name and renames it,
  so two writers are safe), `self/gate-report.txt` and `self/gate-state/`. The start's tree
  guard already fails a gate whose checks change tracked or untracked files. Every write to
  `$HERE/…` in `self/tests/` and `harness/tests/` is a `cp` out of the checkout; the stub
  gates that write `$HERE/self/gate-report.txt` do so inside their sandboxes.
- **`HOME`.** Every test that runs `analysis/` or a lifecycle script exports `HOME` to its
  own `mktemp -d` (`self/tests/README.md`, top). The smoke test's priced run does the same.
- **Ports, locks.** No test listens on a port (the only `http.server` in the tests is a
  command string the hook test classifies). The harness's per-experiment lock lives under
  the consumer repo's git common dir (`harness/run.sh` `experiment_lock_dir`), and every
  harness test's consumer is a repo inside its own `mktemp -d`.
- **Processes.** No `pkill`/`killall`; every kill in a test names a pid it started.

So `GATE_SOLO_LABELS` is empty. It is there, tested (P5), for the first check that cannot
be made independent.

## 4. What failed on the first runs, and what changed

1. **The harness smoke test** (first full run): `git log … | grep -q '…'` under
   `pipefail`. `grep -q` exits at its first match; when `git log` is still writing it dies
   of SIGPIPE and the pipeline fails. Load makes that likelier. It is the flake
   `gate-speed` fixed in `self/tests/` (its NOTES §2) and left in `harness/tests/`: 77
   `| grep -q…` in 9 files there were rewritten `| grep >/dev/null -…` the same way, comment
   lines left alone. No assertion changed.
2. **`gate-readable-failures.sh` I3e/I5c at `GATE_JOBS=3`** (second full run): a SIGINT
   landed while `gate_emit` was appending `c1`'s section, inside `_section … >> "$REPORT"`.
   Bash ran the trap there, inside that redirection, so its stdout line went into the
   report, and `c1` was not yet marked printed, so the trap wrote its section again. The
   sequential gate had the same window, but only for the instant between two checks. Now a
   signal landing in a bookkeeping step — appending a section, writing a resume record,
   taking in a check's end, launching one, the final verdict — is held, and the step's end
   runs the interrupt outside any redirection. Reproduced with four copies of the scenario
   at once (`GATE_JOBS=3`, SIGINT to the gate's pid once `c1` and `c3` are recorded and `c2`
   hangs): 11 bad runs of 160 before; after, none of 160 wrote a section twice or its line
   into the report, and one lost the signal (item 3). `gate-parallel.sh` P11 drives the
   window directly (a 100,000-line failing section being written when the signal comes); it
   fails all three rounds against the gate before the fix.
3. **A lost SIGINT** (the same reproduction, after fix 2): one run of 160 ignored the
   SIGINT entirely and ran its hanging check to the end. Bash drops a SIGINT that lands
   while it waits for a command substitution — about 1 in 10 in a probe that did nothing
   else — and the drain ran `$(gate_next_launch)` on every 0.1 s look. `gate_next_launch`
   now sets variables, so the idle loop runs no command substitution; the remaining ones run
   only when a check starts or ends, as in the sequential gate. Reproduction after: 0 bad
   runs of 160. SIGTERM and SIGHUP are not affected, and a terminal's Ctrl-C reaches the whole
   process group, the drain's `sleep` included, which delivers it.

## 5. The tests

- `gate-resume.sh` and `gate-readable-failures.sh` run their self-gate scenarios twice: at
  `GATE_JOBS=1` with every assertion as before, and at 4 and 3 respectively, every stub at
  once. There a run log's order is the scheduler's, so `gate-resume.sh` compares sets; and
  each kill or signal waits until every check but the hanging one is recorded, so the
  assertions stay exact (all four started, three recorded, the resumed run runs `c3`
  alone).
- `gate-parallel.sh` (new): P1 byte-for-byte stdout and report at 1 and 4, resumed too; P2
  four checks waiting for each other; P3 the cap; P4 the same-named temp file; P5 a solo
  check; P6 a bad `GATE_JOBS`; P7 SIGTERM with two running and one ended; P8 SIGKILL with
  two running; P9 the lists and the launch order; P10 bash 3.2; P11 a signal mid-section.

## 6. Not done

- `templates/plans/gate.sh` stays sequential: a consuming repo's checks are its own (a test
  database, a dev server on a port), and nothing here can say they may run side by side. A
  consuming repo that wants it can lift this gate's queue and drain; `self/gate.sh` no
  longer carries the template's interrupt functions byte for byte (its header says so).
- The bash 3.2 run on macOS, owed by the owner.

## 7. Filed, not built

- `self/BACKLOG.md` → "A clean round is spent on a branch that is not ready to close",
  added verbatim after the gate-pass-reuse entry at the owner's request (relayed by the
  orchestrator, option A), in its own commit (`parallel-gate: backlog entry for
  review-order rounds`). Nothing of it is built here.
