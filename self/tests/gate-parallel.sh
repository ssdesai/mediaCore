#!/usr/bin/env bash
set -uo pipefail

# Self-test for the parallel gate (self/features/parallel-gate/): self/gate.sh runs its
# checks GATE_JOBS at a time and still prints, reports, resumes and stops as the sequential
# gate does. Run by self/gate.sh, or by hand: bash self/tests/gate-parallel.sh
#
# Each scenario is a throwaway git repo holding a COPY of self/gate.sh whose checks block
# is replaced by stub checks (a block file per scenario; the stub lives outside the repo,
# appends its name to a run log, then runs $GATE_TEST_BEHAVIOR_DIR/<name> if there is one,
# else prints one line). Every gate run gets a private TMPDIR. No model, no network.
# gate-resume.sh and gate-readable-failures.sh run their own scenarios at GATE_JOBS=1 and
# above; this file holds what only concurrency can break.
#
# Asserts:
#   P1. a block of every entry kind — banners, a slow check that ends last, a failing one
#       with failure lines above its tail, an informational failure, a skip, a fresh check
#       — prints the same stdout (durations aside) and writes the same report (its
#       `generated:` line aside) at GATE_JOBS=1 and at 4, in label order; resumed, too;
#   P2. at GATE_JOBS=4, four checks that each wait for all four to have started all pass:
#       they ran at once;
#   P3. at GATE_JOBS=2, no more than two checks ever run at once, and two do;
#   P4. two checks running at once, each writing and then reading back the same-named file
#       in $TMPDIR, each read their own; each ran with a TMPDIR of its own, not the gate's,
#       and the gate's TMPDIR is empty afterwards;
#   P5. a check on GATE_SOLO_LABELS runs alone: nothing else runs while it does;
#   P6. GATE_JOBS that is not a whole number above 0 is said on stderr and the default is
#       used (the P2 barrier passes, so it is not 1); the report is complete;
#   P7. SIGTERM with two checks running and one ended between them stops both and their
#       children, exits 143, writes the three sections in label order (two INTERRUPTED,
#       the ended one with its result), one INTERRUPTED verdict, names both on stdout,
#       leaves the gate's TMPDIR empty and no *.tmp record, records the ended one only; a
#       resumed run then runs the two stopped ones alone, green;
#   P8. SIGKILL, which no trap sees, with two checks running: neither check nor child
#       survives (each one's orphan guard stops it);
#   P9. every label on GATE_FIRST_LABELS and GATE_SOLO_LABELS names a check self/gate.sh
#       records; at GATE_JOBS=2 a check on GATE_FIRST_LABELS starts at once, in one slot,
#       and the first check in label order in the other (first labels never hold every
#       slot while another check is still to start); at GATE_JOBS=1 the launch order is
#       the label order;
#  P10. self/gate.sh still uses nothing bash 3.2 lacks: no `wait -n`, associative array,
#       `mapfile`/`readarray`, case-modifying expansion or `$BASHPID`;
#  P11. a SIGTERM that lands while a section is being appended to the report (a long
#       failing output, the next check started) is held until the section is written:
#       the interrupt's line is on stdout and never in the report, and the section is
#       there once — three rounds.

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/gate-parallel.XXXXXX")"
TMP="$(cd "$TMP" && pwd -P)"
unset GATE_RESUME GATE_EXPECTED_RED GATE_DEFERRED GATE_JOBS

# How long the test waits for a check to start, a barrier to fill, a gate to exit or a
# process to die, in tenths of a second
START_WAIT_TENTHS=300
EXIT_WAIT_TENTHS=300
GONE_WAIT_TENTHS=100
# The barrier a check waits at, in tenths of a second, before it gives up and fails
BARRIER_WAIT_TENTHS=150
# How long a check holds its slot in the cap, solo and launch-order scenarios, and how long
# P1's slow check takes, so that every other check ends before it
HOLD_SECONDS=0.4
SLOW_SECONDS=1
FILLER_LINES=60
# P11: an output long enough that writing its section takes a while, and how many times
BIG_OUTPUT_LINES=100000
SIGNAL_ROUNDS=3
SIGNAL_RC_BASE=128
TERM_NUMBER=15
KILL_NUMBER=9
GREEN_VERDICT="all checks passed"
INTERRUPTED_WORD="INTERRUPTED"
DEFAULT_JOBS="$(sed -n 's/^GATE_JOBS_DEFAULT=\([0-9][0-9]*\).*/\1/p' "$HERE/self/gate.sh" | head -n 1)"

STUB="$TMP/stub.sh"
RUN_LOG="$TMP/run.log"
BEHAVIOR_DIR="$TMP/behavior"
SHARED="$TMP/shared"          # what the stub checks share on purpose: barriers, counters
PIDS="$TMP/pids"
GATE_TMP="$TMP/gate-tmp"
mkdir -p "$BEHAVIOR_DIR" "$SHARED" "$PIDS" "$GATE_TMP"

# Whatever a failed assertion left running dies with the test
cleanup() {
  local f
  for f in "$PIDS"/*; do [[ -s "$f" ]] && kill -9 "$(cat "$f")" 2>/dev/null; done
  rm -rf "$TMP"
}
trap cleanup EXIT

fails=0
ok()   { echo "  ok    $1"; }
fail() { echo "  FAIL  $1"; fails=$((fails + 1)); }
check() { if eval "$2"; then ok "$1"; else fail "$1"; fi; }

cat > "$STUB" <<'STUB'
#!/usr/bin/env bash
echo "$1" >> "${GATE_TEST_RUN_LOG:?}"
behavior="${GATE_TEST_BEHAVIOR_DIR:?}/$1"
if [[ -f "$behavior" ]]; then . "$behavior"; exit $?; fi
echo "stub $1 ok"
STUB
chmod +x "$STUB"
export GATE_TEST_RUN_LOG="$RUN_LOG" GATE_TEST_BEHAVIOR_DIR="$BEHAVIOR_DIR" GATE_TEST_STUB="$STUB"
export GATE_TEST_SHARED="$SHARED" GATE_TEST_PIDS="$PIDS"
export GATE_TEST_BARRIER_WAIT_TENTHS="$BARRIER_WAIT_TENTHS" GATE_TEST_HOLD_SECONDS="$HOLD_SECONDS"

# stub_gate <block file> [solo label] [first label] — self/gate.sh with its checks block (from
# its header to the closing `# ────` rule) replaced by the block file; with a solo label,
# that label added to GATE_SOLO_LABELS; with a first label, GATE_FIRST_LABELS that alone.
stub_gate() {
  awk -v blockfile="$1" -v solo="${2:-}" -v first="${3:-}" '
    infirst { if ($0 ~ /^\)$/) infirst = 0; next }
    first != "" && /^GATE_FIRST_LABELS=\($/ { print "GATE_FIRST_LABELS=(\"" first "\")"; infirst = 1; next }
    solo != "" && /^GATE_SOLO_LABELS=\($/ { print; print "  \"" solo "\""; next }
    skipping && /^# ───/ && !/[A-Za-z]/ {
      while ((getline line < blockfile) > 0) print line
      print; skipping = 0; next
    }
    skipping { next }
    /^# ── The checks/ { print; skipping = 1; next }
    { print }
  ' "$HERE/self/gate.sh"
}

# sandbox <name> <block file> [solo label] [first label] — a fresh repo holding that gate,
# committed; prints the gate's path
sandbox() {
  local R="$TMP/$1"
  rm -rf "$R"
  mkdir -p "$R/self"
  stub_gate "$2" "${3:-}" "${4:-}" > "$R/self/gate.sh"
  grep -E '^self/gate-(report|state)' "$HERE/.gitignore" > "$R/.gitignore"
  echo "tracked" > "$R/tracked.txt"
  git init -q "$R"
  git -C "$R" config user.email test@example.invalid
  git -C "$R" config user.name "gate parallel test"
  git -C "$R" add -A
  git -C "$R" commit -q -m init
  echo "$R/self/gate.sh"
}

# block <check name>... — a block file of plain `record` lines, one per name, printed path
block() {
  local f="$TMP/block.$RANDOM$RANDOM" n
  : > "$f"
  for n in "$@"; do echo "record \"$n\" bash \"\$GATE_TEST_STUB\" $n" >> "$f"; done
  echo "$f"
}

behave() { cat > "$BEHAVIOR_DIR/$1"; }            # behave <check> — its fragment on stdin
behave_reset() { rm -f "$BEHAVIOR_DIR"/*; rm -rf "${SHARED:?}"/*; rm -f "$PIDS"/*; }
log_set() { sort < "$RUN_LOG" 2>/dev/null | tr '\n' ' ' | sed 's/ *$//'; }
log_line() { tr '\n' ' ' < "$RUN_LOG" 2>/dev/null | sed 's/ *$//'; }
verdict() { awk '/^# VERDICT/{getline; print; exit}' "$1" 2>/dev/null; }
alive() { [[ -s "$1" ]] && kill -0 "$(cat "$1")" 2>/dev/null; }
report_of() { echo "$(dirname "$1")/gate-report.txt"; }
state_of() { echo "$(dirname "$1")/gate-state"; }
section() {
  awk -v want="## $2" '
    $0 == want { on = 1; print; next }
    on && (/^## / || /^# VERDICT/) { exit }
    on { print }
  ' "$1"
}
# comparable_out <file> — stdout with each duration replaced by N
comparable_out() { sed -E 's/\(([0-9]+)s\)$/(Ns)/; s/, [0-9]+s\)$/, Ns)/' "$1"; }
comparable_report() { grep -v '^generated: ' "$1"; }
gone() {
  local i
  for (( i = 0; i < GONE_WAIT_TENTHS; i++ )); do
    alive "$1" || return 0
    sleep 0.1
  done
  return 1
}
wait_for() {                                       # wait_for <test expression>
  local i
  for (( i = 0; i < START_WAIT_TENTHS; i++ )); do
    if eval "$1"; then return 0; fi
    sleep 0.1
  done
  return 1
}

# run_gate <gate> [VAR=value...] — one foreground run: the run log fresh, the gate's
# TMPDIR fresh, stdout in $TMP/out and stderr in $TMP/err
run_gate() {
  local gate="$1"; shift
  : > "$RUN_LOG"
  rm -rf "$GATE_TMP"; mkdir -p "$GATE_TMP"
  env TMPDIR="$GATE_TMP" "$@" bash "$gate" > "$TMP/out" 2> "$TMP/err"
}

# barrier_check <name> <count> — waits, once it has started, until <count> checks have
# (each leaves its name in the shared barrier directory); fails if they never do
barrier_check() {
  behave "$1" <<B
mkdir -p "\$GATE_TEST_SHARED/barrier"
: > "\$GATE_TEST_SHARED/barrier/$1"
for (( i = 0; i < GATE_TEST_BARRIER_WAIT_TENTHS; i++ )); do
  [[ "\$(ls "\$GATE_TEST_SHARED/barrier" | wc -l | tr -d ' ')" -ge $2 ]] && { echo "barrier met"; exit 0; }
  sleep 0.1
done
echo "FAIL barrier: only \$(ls "\$GATE_TEST_SHARED/barrier" | wc -l | tr -d ' ') of $2 started"
exit 1
B
}

# holding_check <name> — registers as running, notes what else was running (in
# <shared>/saw.<name>) and how many (appended to <shared>/counts), holds its slot for
# HOLD_SECONDS, and unregisters
holding_check() {
  behave "$1" <<B
mkdir -p "\$GATE_TEST_SHARED/running"
mkdir "\$GATE_TEST_SHARED/running/$1"
ls "\$GATE_TEST_SHARED/running" | tr '\n' ' ' > "\$GATE_TEST_SHARED/saw.$1"
ls "\$GATE_TEST_SHARED/running" | wc -l | tr -d ' ' >> "\$GATE_TEST_SHARED/counts"
sleep "\$GATE_TEST_HOLD_SECONDS"
ls "\$GATE_TEST_SHARED/running" | tr '\n' ' ' >> "\$GATE_TEST_SHARED/saw.$1"
rmdir "\$GATE_TEST_SHARED/running/$1"
B
}

# hanging_check <name> — starts a child and waits on it, both pids recorded under PIDS
hanging_check() {
  behave "$1" <<B
sleep 300 &
echo "\$!" > "\$GATE_TEST_PIDS/$1.child"
echo "\$\$" > "\$GATE_TEST_PIDS/$1.check"
echo "about to hang"
wait
B
}

echo "gate-parallel"

# ── P1. label order, byte for byte, at 1 and at 4 ───────────────────────────
behave_reset
P1_BLOCK="$TMP/p1.block"
cat > "$P1_BLOCK" <<'BLOCK'
gate_say "=== gate: first ==="
record "slow" bash "$GATE_TEST_STUB" slow
record "red" bash "$GATE_TEST_STUB" red
record_info "info red" bash "$GATE_TEST_STUB" infored
gate_say "=== gate: second ==="
record_skip "absent" "not installed here"
record_fresh "fresh" bash "$GATE_TEST_STUB" fresh
record "last" bash "$GATE_TEST_STUB" last
BLOCK
behave slow <<B
sleep $SLOW_SECONDS
grep -c . "\$GATE_TEST_RUN_LOG" >> "\$GATE_TEST_SHARED/slow.seen"
echo "slow done"
B
behave red <<B
echo "  FAIL  the one red assertion"
for (( i = 1; i <= $FILLER_LINES; i++ )); do echo "ok \$i"; done
exit 1
B
behave infored <<'B'
echo "informational and red"
exit 2
B
G="$(sandbox p1 "$P1_BLOCK")"
for jobs in 1 4; do
  run_gate "$G" GATE_JOBS="$jobs" GATE_RESUME=1
  comparable_out "$TMP/out" > "$TMP/p1.out.$jobs"
  comparable_report "$(report_of "$G")" > "$TMP/p1.report.$jobs"
  log_line > "$TMP/p1.log.$jobs"
  run_gate "$G" GATE_JOBS="$jobs" GATE_RESUME=1
  comparable_out "$TMP/out" > "$TMP/p1.resumed-out.$jobs"
  comparable_report "$(report_of "$G")" > "$TMP/p1.resumed-report.$jobs"
  rm -rf "$(state_of "$G")"
done
check "P1a. at 4 the slow first check ended after all five checks had started (checks started when it ended, at 1 then 4: '$(tr '\n' ' ' < "$SHARED/slow.seen" 2>/dev/null)')" \
  '[[ "$(tr "\n" " " < "$SHARED/slow.seen" 2>/dev/null)" == "1 5 " ]]'
check "P1b. stdout at 1 and at 4 is the same, durations aside" \
  'diff "$TMP/p1.out.1" "$TMP/p1.out.4" >/dev/null'
check "P1c. ... and in label order: banners, run/ok pairs, the skip, the verdict (got '$(grep -E "^(===|  )" "$TMP/p1.out.4" | grep -v "=== gate: GATE_RESUME" | sed -E "s/ \(.*//" | tr "\n" "|")')" \
  '[[ "$(grep -E "^(===|  )" "$TMP/p1.out.4" | grep -v "=== gate: GATE_RESUME" | sed -E "s/ \(.*//" | tr "\n" "|")" == "=== gate: first ===|  run   slow|  ok    slow|  run   red|  FAIL  red|  run   info red|  note  info red|=== gate: second ===|  SKIP  absent — not installed here|  run   fresh|  ok    fresh|  run   last|  ok    last|=== gate: done — one or more checks FAILED — see sections above; triage is the verify executor'"'"'s job ===|=== gate: report at self/gate-report.txt ===|" ]]'
check "P1d. the report at 1 and at 4 is the same, its generated line aside" \
  'diff "$TMP/p1.report.1" "$TMP/p1.report.4" >/dev/null && [[ "$(grep "^## " "$TMP/p1.report.4" | tr "\n" "|")" == "## slow|## red|## info red|## absent|## fresh|## last|" ]]'
check "P1e. ... its failure lines kept above the tail as the sequential gate keeps them" \
  '[[ "$(grep -c "  FAIL  the one red assertion" "$TMP/p1.report.4")" == 1 ]]'
check "P1f. resumed, stdout and report are the same at 1 and at 4" \
  'diff "$TMP/p1.resumed-out.1" "$TMP/p1.resumed-out.4" >/dev/null && diff "$TMP/p1.resumed-report.1" "$TMP/p1.resumed-report.4" >/dev/null && grep >/dev/null "ok    slow (resumed" "$TMP/p1.resumed-out.4"'

# ── P2. four at once ──────────────────────────────────────────────────────────
behave_reset
for n in b1 b2 b3 b4; do barrier_check "$n" 4; done
G="$(sandbox p2 "$(block b1 b2 b3 b4)")"
run_gate "$G" GATE_JOBS=4; rc=$?
check "P2. at GATE_JOBS=4, four checks waiting for each other all pass — they ran at once (rc $rc, '$(verdict "$(report_of "$G")")')" \
  '[[ $rc -eq 0 && "$(verdict "$(report_of "$G")")" == "$GREEN_VERDICT" && "$(grep -c "barrier met" "$(report_of "$G")")" == 4 ]]'

# ── P3. the cap ───────────────────────────────────────────────────────────────
behave_reset
for n in h1 h2 h3 h4 h5; do holding_check "$n"; done
G="$(sandbox p3 "$(block h1 h2 h3 h4 h5)")"
run_gate "$G" GATE_JOBS=2
max_running="$(sort -n "$SHARED/counts" 2>/dev/null | tail -n 1)"
check "P3. at GATE_JOBS=2 at most two checks ran at once, and two did (max ${max_running:-none}; all five ran: '$(log_set)')" \
  '[[ "$max_running" == 2 && "$(log_set)" == "h1 h2 h3 h4 h5" && "$(verdict "$(report_of "$G")")" == "$GREEN_VERDICT" ]]'

# ── P4. a private TMPDIR each ────────────────────────────────────────────────
behave_reset
for n in t1 t2; do
  behave "$n" <<B
echo "$n" > "\$TMPDIR/same-name.txt"
echo "\$TMPDIR" > "\$GATE_TEST_SHARED/tmpdir.$n"
mkdir -p "\$GATE_TEST_SHARED/barrier"
: > "\$GATE_TEST_SHARED/barrier/$n"
for (( i = 0; i < GATE_TEST_BARRIER_WAIT_TENTHS; i++ )); do
  [[ "\$(ls "\$GATE_TEST_SHARED/barrier" | wc -l | tr -d ' ')" -ge 2 ]] && break
  sleep 0.1
done
got="\$(cat "\$TMPDIR/same-name.txt")"
echo "read back: \$got"
[[ "\$got" == "$n" ]]
B
done
G="$(sandbox p4 "$(block t1 t2)")"
run_gate "$G" GATE_JOBS=2; rc=$?
check "P4a. two checks running at once each read back their own same-named file in \$TMPDIR (rc $rc)" \
  '[[ $rc -eq 0 && "$(verdict "$(report_of "$G")")" == "$GREEN_VERDICT" ]] && grep >/dev/null "read back: t1" "$(report_of "$G")" && grep >/dev/null "read back: t2" "$(report_of "$G")"'
check "P4b. ... each with a TMPDIR of its own, inside the gate's and not the gate's" \
  '[[ -s "$SHARED/tmpdir.t1" && "$(cat "$SHARED/tmpdir.t1")" != "$(cat "$SHARED/tmpdir.t2")" && "$(cat "$SHARED/tmpdir.t1")" == "$GATE_TMP"/?* && "$(cat "$SHARED/tmpdir.t2")" == "$GATE_TMP"/?* ]]'
check "P4c. ... and the gate's TMPDIR is empty after it (got '$(ls -A "$GATE_TMP" | tr '\n' ' ')')" \
  '[[ -z "$(ls -A "$GATE_TMP")" ]]'

# ── P5. a solo check runs alone ───────────────────────────────────────────────
behave_reset
for n in s1 s2 s3 s4 s5; do holding_check "$n"; done
G="$(sandbox p5 "$(block s1 s2 s3 s4 s5)" s2)"
run_gate "$G" GATE_JOBS=4
check "P5a. the check on GATE_SOLO_LABELS saw only itself running, from start to end (got '$(cat "$SHARED/saw.s2" 2>/dev/null)')" \
  '[[ "$(cat "$SHARED/saw.s2" 2>/dev/null)" == "s2 s2 " ]]'
check "P5b. ... no other check saw it, and the others did run together" \
  '! grep >/dev/null s2 "$SHARED"/saw.s1 "$SHARED"/saw.s3 "$SHARED"/saw.s4 "$SHARED"/saw.s5 && [[ "$(sort -n "$SHARED/counts" | tail -n 1)" -ge 2 && "$(verdict "$(report_of "$G")")" == "$GREEN_VERDICT" ]]'

# ── P6. a GATE_JOBS that is not a number ─────────────────────────────────────
for bad in 0 x; do
  behave_reset
  for n in b1 b2 b3 b4; do barrier_check "$n" 4; done
  G="$(sandbox p6 "$(block b1 b2 b3 b4)")"
  run_gate "$G" GATE_JOBS="$bad"; rc=$?
  check "P6. GATE_JOBS='$bad' is said on stderr, and the default ($DEFAULT_JOBS) runs the four at once (rc $rc)" \
    'grep >/dev/null "GATE_JOBS=.$bad. is not a whole number" "$TMP/err" && [[ $rc -eq 0 && "$(verdict "$(report_of "$G")")" == "$GREEN_VERDICT" && "$DEFAULT_JOBS" -ge 4 ]]'
done

# ── P7. SIGTERM with several running ─────────────────────────────────────────
behave_reset
hanging_check i1; hanging_check i3
G="$(sandbox p7 "$(block i1 i2 i3)")"
report="$(report_of "$G")"; state="$(state_of "$G")"
: > "$RUN_LOG"; rm -rf "$GATE_TMP"; mkdir -p "$GATE_TMP"
set -m
env TMPDIR="$GATE_TMP" GATE_JOBS=3 GATE_RESUME=1 bash "$G" > "$TMP/out" 2>&1 &
gpid=$!
set +m
wait_for '[[ -s "$PIDS/i1.check" && -s "$PIDS/i3.check" ]] && ls "$state"/*/i2 >/dev/null 2>&1'
kill -TERM "$gpid" 2>/dev/null
for (( i = 0; i < EXIT_WAIT_TENTHS; i++ )); do kill -0 "$gpid" 2>/dev/null || break; sleep 0.1; done
if kill -0 "$gpid" 2>/dev/null; then kill -9 -- "-$gpid" 2>/dev/null; GATE_RC=hung; else wait "$gpid" 2>/dev/null; GATE_RC=$?; fi
check "P7a. SIGTERM with i1 and i3 running: the gate exits as killed by it (got $GATE_RC)" \
  '[[ "$GATE_RC" == "$((SIGNAL_RC_BASE + TERM_NUMBER))" ]]'
check "P7b. ... both checks and both their children are dead" \
  'gone "$PIDS/i1.check" && gone "$PIDS/i1.child" && gone "$PIDS/i3.check" && gone "$PIDS/i3.child"'
check "P7c. ... the report: i1 INTERRUPTED, i2 its result, i3 INTERRUPTED, in that order, one INTERRUPTED verdict" \
  '[[ "$(grep "^## " "$report" | tr "\n" "|")" == "## i1|## i2|## i3|" && "$(section "$report" i1 | sed -n 3p)" == "$INTERRUPTED_WORD:"* && "$(section "$report" i2 | sed -n 3p)" == "exit: 0" && "$(section "$report" i3 | sed -n 3p)" == "$INTERRUPTED_WORD:"* && "$(grep -c "^# VERDICT" "$report")" == 1 && "$(verdict "$report")" == "$INTERRUPTED_WORD by SIGTERM"* ]]'
check "P7d. ... stdout names both, as running checks" \
  'grep >/dev/null "during i1, i3 — the running checks and their process groups were stopped" "$TMP/out"'
check "P7e. ... the gate's TMPDIR is empty and no *.tmp record is left (got '$(ls -A "$GATE_TMP" | tr '\n' ' ')')" \
  '[[ -z "$(ls -A "$GATE_TMP")" && -z "$(find "$state" -name "*.tmp" 2>/dev/null)" ]]'
check "P7f. ... i2 is recorded as passed, i1 and i3 not at all" \
  '[[ "$(sed -n 1p "$state"/*/i2 2>/dev/null)" == "rc=0" ]] && ! ls "$state"/*/i1 "$state"/*/i3 >/dev/null 2>&1'
behave_reset
run_gate "$G" GATE_JOBS=3 GATE_RESUME=1; rc=$?
check "P7g. resumed, it runs only the two it stopped: i1 i3 (got '$(log_set)', rc $rc), green" \
  '[[ "$(log_set)" == "i1 i3" && $rc -eq 0 && "$(verdict "$report")" == "$GREEN_VERDICT" ]]'

# ── P8. SIGKILL with several running ─────────────────────────────────────────
behave_reset
hanging_check k1; hanging_check k2
G="$(sandbox p8 "$(block k1 k2)")"
: > "$RUN_LOG"; rm -rf "$GATE_TMP"; mkdir -p "$GATE_TMP"
set -m
env TMPDIR="$GATE_TMP" GATE_JOBS=2 bash "$G" > "$TMP/out" 2>&1 &
gpid=$!
set +m
wait_for '[[ -s "$PIDS/k1.check" && -s "$PIDS/k2.check" ]]'
kill -KILL "$gpid" 2>/dev/null
wait "$gpid" 2>/dev/null; rc=$?
check "P8. SIGKILL to the gate alone (got $rc) leaves neither running check nor either child alive" \
  '[[ $rc -eq $((SIGNAL_RC_BASE + KILL_NUMBER)) ]] && gone "$PIDS/k1.check" && gone "$PIDS/k1.child" && gone "$PIDS/k2.check" && gone "$PIDS/k2.child"'

# ── P11. a signal while a section is being written ───────────────────────────
# At GATE_JOBS=1 the drain starts the next check before it writes the one that ended, so
# with p1 ending on a long failing output and p2 hanging, a SIGTERM sent the moment p2 has
# started usually lands while p1's section is being appended. A held signal finishes the
# section first; a trap run there wrote its line into the report and p1's section twice.
behave_reset
behave p1 <<B
for (( i = 1; i <= $BIG_OUTPUT_LINES; i++ )); do echo "FAIL line \$i"; done
exit 1
B
hanging_check p2
G="$(sandbox p11 "$(block p1 p2)")"
report="$(report_of "$G")"
p11_bad=""
for (( round = 1; round <= SIGNAL_ROUNDS; round++ )); do
  rm -f "$PIDS"/*
  : > "$RUN_LOG"; rm -rf "$GATE_TMP"; mkdir -p "$GATE_TMP"
  set -m
  env TMPDIR="$GATE_TMP" GATE_JOBS=1 bash "$G" > "$TMP/out" 2>&1 &
  gpid=$!
  set +m
  wait_for '[[ -s "$PIDS/p2.check" ]]'
  kill -TERM "$gpid" 2>/dev/null
  wait "$gpid" 2>/dev/null; rc=$?
  gone "$PIDS/p2.check"
  if [[ $rc -ne $((SIGNAL_RC_BASE + TERM_NUMBER)) ]] || ! grep >/dev/null "=== gate: $INTERRUPTED_WORD" "$TMP/out" \
     || grep >/dev/null "^=== gate" "$report" || [[ "$(grep -c "^## p1$" "$report")" != 1 ]]; then
    p11_bad="$p11_bad[round $round: rc $rc, sections '$(grep "^## " "$report" | tr '\n' '|')']"
  fi
done
check "P11. SIGTERM while a section is written, $SIGNAL_ROUNDS times: its line on stdout, never in the report, the section once (bad: '${p11_bad:-none}')" \
  '[[ -z "$p11_bad" ]]'

# ── P9. the lists ─────────────────────────────────────────────────────────────
# list_labels <array name> — that array's quoted entries in self/gate.sh, one per line
list_labels() {
  awk -v open="^$1=\\\\($" '
    $0 ~ open { on = 1; next }
    on && /^\)$/ { exit }
    on { line = $0; sub(/^ *"/, "", line); sub(/".*$/, "", line); if (line != "") print line }
  ' "$HERE/self/gate.sh"
}
unknown=""
while IFS= read -r label; do
  grep >/dev/null -E "^ *record(_info|_fresh)? \"$label\" " "$HERE/self/gate.sh" || unknown="$unknown[$label]"
done < <(list_labels GATE_FIRST_LABELS; list_labels GATE_SOLO_LABELS)
check "P9a. every label on GATE_FIRST_LABELS and GATE_SOLO_LABELS is a check self/gate.sh records (unknown: '${unknown:-none}')" \
  '[[ -z "$unknown" && "$(list_labels GATE_FIRST_LABELS | wc -l | tr -d " ")" -gt 0 ]]'
behave_reset
for n in o1 o2 o3 o4; do
  behave "$n" <<B
sleep "\$GATE_TEST_HOLD_SECONDS"
B
done
G="$(sandbox p9 "$(block o1 o2 o3 o4)" "" o4)"
run_gate "$G" GATE_JOBS=2
check "P9b. at GATE_JOBS=2 the check on GATE_FIRST_LABELS and the first in label order start together (got '$(log_line)')" \
  '[[ "$(head -n 2 "$RUN_LOG" | sort | tr "\n" " ")" == "o1 o4 " && "$(grep "^## " "$(report_of "$G")" | tr "\n" "|")" == "## o1|## o2|## o3|## o4|" ]]'
run_gate "$G" GATE_JOBS=1
check "P9c. at GATE_JOBS=1 the launch order is the label order (got '$(log_line)')" \
  '[[ "$(log_line)" == "o1 o2 o3 o4" ]]'

# ── P10. bash 3.2 ─────────────────────────────────────────────────────────────
bash4="$(grep -vE '^ *#' "$HERE/self/gate.sh" | grep -nE 'wait -n|declare -A|local -A|typeset -A|mapfile|readarray|\$\{[A-Za-z_][A-Za-z_0-9]*(\^|,)|BASHPID' || true)"
check "P10. self/gate.sh uses nothing bash 3.2 lacks (got '${bash4:-none}')" '[[ -z "$bash4" ]]'

echo
if (( fails > 0 )); then echo "gate-parallel: $fails assertion(s) FAILED"; exit 1; fi
echo "gate-parallel: all assertions passed"
