#!/usr/bin/env bash
set -uo pipefail

# Self-test for readable gate failures (self/features/gate-readable-failures/): a gate that
# fails says why without a second run, and a gate stopped partway leaves nothing that
# changes the next run's result. Run by self/gate.sh, or by hand:
# bash self/tests/gate-readable-failures.sh
#
# Both gates carry both halves — templates/plans/gate.sh (what a consuming repo seeds) and
# self/gate.sh — so every scenario runs against each, the way gate-resume.sh does: each
# sandbox is a throwaway git repo holding a COPY of the real gate whose checks block is
# replaced by three stub checks (`c1`, `c2`, `c3`). The stub lives outside the repo,
# appends its name to a run log, and then does whatever the file
# $GATE_TEST_BEHAVIOR_DIR/<name> says (a bash fragment the test writes per scenario; no
# file means "print one line, exit 0"). Every gate run gets a private TMPDIR, so "no
# temporary file survives" is "that directory is empty". No model, no network.
#
# Asserts, for each gate:
#   Item 1 — a failing check's failure lines survive into the report
#   F1. a check printing one FAIL line then 60 `ok` lines and exiting 1 leaves that FAIL
#       line in the report (the backlog entry's assertion); the gate still exits 0 with
#       the FAILED verdict;
#   F2. the same output exiting 0 is written exactly as before: the section is
#       `## label`, `$ command`, `exit: 0`, the last OUTPUT_TAIL_LINES lines, a blank line,
#       and the whole report is byte-for-byte the pre-feature shape;
#   F3. failure lines first, in the middle, repeated, holding the marker mid-word, and
#       last: each one above the tail is kept ahead of the tail in output order, a
#       repeated line as often as it was printed, and one inside the tail is printed once;
#   F4. a failing check whose whole output is shorter than the tail prints no line twice —
#       its section is the pre-feature shape;
#   F5. more failure lines than FAILURE_LINES_MAX: the first FAILURE_LINES_MAX are kept
#       and the section says how many were left out;
#   F6. CRLF output keeps its failure line;
#   F7. output with no trailing newline keeps its failure line and its last line, and a
#       one-line failing output is printed once;
#   F8. the marker is a constant the gate's owner can set: with FAILURE_MARKERS changed,
#       the new marker's lines are kept and the old one's are not;
#   F9. a section reused under GATE_RESUME is byte-identical to the one first written,
#       and the failed check re-runs.
#   Item 2 — an interrupted gate leaves nothing that changes the next run's result
#   (I1–I6 once for SIGINT and once for SIGTERM, sent to the gate's pid alone)
#   I1. the gate exits, promptly, as killed by that signal;
#   I2. neither the running check nor the child it started is still alive;
#   I3. the report's only verdict is the interruption — one `# VERDICT`, its line opening
#       INTERRUPTED — and the three verdict readers (plan-runner-lib.sh's
#       level_gate_green, run-batch.sh's gate_green, feature-start.sh's awk) do not read it
#       as green; the level copy `gate-report.<label>.txt` says the same;
#   I4. nothing survives in the gate's TMPDIR (the temporary index, the check's captured
#       output) and no `*.tmp` resume record is left in the state directory;
#   I5. the check that finished is recorded as passed, the interrupted one not at all;
#   I6. run again — resumed, and not — it reports exactly what a fresh run does;
#   I7. a check that ignores SIGTERM, with a child that does too, is killed all the same;
#   I8. a signal landing while the temporary index exists (the whole process group
#       signalled during `git write-tree`) leaves no `gate-index.*` directory;
#   I9. a `*.tmp` resume record left by a kill no trap sees is removed by the next run;
#  I10. a check that fails, an ENVIRONMENT UNUSABLE exit and a green run are not
#       interruptions: their exit codes and verdict lines are the pre-feature ones;
#  I11. a check still gets SIGINT with its default action, and the gate's stdin;
#  I13. a gate killed with SIGKILL, which no trap sees, still does not leave its check or
#       the check's child running, and the next run reports what a fresh one does;
#  I12. (template only) the repo-owned reset block runs at the start of every gate,
#       before the first check, on a resumed run that runs nothing else too.
#
# self/gate.sh runs its checks GATE_JOBS at a time (self/features/parallel-gate), so its
# scenarios run twice: at GATE_JOBS=1, the sequential gate, every assertion as written; and
# at GATE_JOBS=PARALLEL_JOBS, every stub at once. There the I1–I6 signal waits until c1 and
# c3 are recorded as well as c2 hanging, so it lands with exactly one check running: I5 then
# also finds c3 recorded (it ended, and an ended pass is recorded whatever comes after),
# and I6a's resumed run runs c2 alone. Every other assertion, the byte-for-byte reports
# included, is the same in both. The template gate is sequential and runs once.

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/gate-readable.XXXXXX")"
TMP="$(cd "$TMP" && pwd -P)"
unset GATE_RESUME GATE_EXPECTED_RED GATE_DEFERRED GATE_JOBS

# How long the test waits for a check to start, a gate to exit or a process to die, in
# tenths of a second; a gate that outlives it is killed and the assertion fails
START_WAIT_TENTHS=300
# The self gate's second pass: every stub check at once
SEQUENTIAL_JOBS=1
PARALLEL_JOBS=3
SCENARIO_JOBS="$SEQUENTIAL_JOBS"
# What a parallel I1–I6 signal waits to see recorded first: "<state dir>" then names
SIGNAL_AFTER_RECORDS=()
EXIT_WAIT_TENTHS=300
GONE_WAIT_TENTHS=50
# The pre-feature report tail, and the output sizes the scenarios are built from
TAIL_LINES=40
FILLER_LINES=60
SHORT_LINES=4
CAP_OVERSHOOT=7
# 128 + the signal's number is what a shell reports for a child killed by it
SIGNAL_RC_BASE=128
INT_NUMBER=2
TERM_NUMBER=15
KILL_NUMBER=9
LEVEL_LABEL_USED=05
GREEN_VERDICT="all checks passed"
FAILED_VERDICT="one or more checks FAILED — see sections above; triage is the verify executor's job"
UNUSABLE_VERDICT="ENVIRONMENT UNUSABLE — stub."
INTERRUPTED_WORD="INTERRUPTED"

STUB="$TMP/stub.sh"
RUN_LOG="$TMP/run.log"
BEHAVIOR_DIR="$TMP/behavior"
CHECK_PID="$TMP/check.pid"
CHILD_PID="$TMP/child.pid"
GIT_PID="$TMP/git.pid"
GATE_TMP="$TMP/gate-tmp"
REAL_GIT="$(command -v git)"
mkdir -p "$BEHAVIOR_DIR" "$GATE_TMP"

# Whatever a failed assertion left running dies with the test
cleanup() {
  local f
  for f in "$CHECK_PID" "$CHILD_PID" "$GIT_PID"; do
    [[ -s "$f" ]] && kill -9 "$(cat "$f")" 2>/dev/null
  done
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
export GATE_TEST_CHECK_PID="$CHECK_PID" GATE_TEST_CHILD_PID="$CHILD_PID"

# A git whose write-tree hangs (pid recorded), for I8: every other call is the real one.
mkdir -p "$TMP/slowgit"
cat > "$TMP/slowgit/git" <<SLOWGIT
#!/usr/bin/env bash
for a in "\$@"; do
  if [[ "\$a" == write-tree ]]; then echo "\$\$" > "$GIT_PID"; exec sleep 120; fi
done
exec "$REAL_GIT" "\$@"
SLOWGIT
chmod +x "$TMP/slowgit/git"

# stub_gate <source-gate> <checks-header-regex> — the gate's text with its checks block
# (from the header to the closing `# ────` rule) replaced by the three stub checks, an
# ENVIRONMENT UNUSABLE exit between the first two when GATE_TEST_UNUSABLE is set.
stub_gate() {
  awk -v header="$2" '
    skipping && /^# ───/ && !/[A-Za-z]/ {
      print "record \"c1\" bash \"$GATE_TEST_STUB\" c1"
      print "if [[ -n \"${GATE_TEST_UNUSABLE:-}\" ]]; then { echo \"# VERDICT\"; echo \"ENVIRONMENT UNUSABLE — stub.\"; } >> \"$REPORT\"; exit 1; fi"
      print "record \"c2\" bash \"$GATE_TEST_STUB\" c2"
      print "record \"c3\" bash \"$GATE_TEST_STUB\" c3"
      print; skipping = 0; next
    }
    skipping { next }
    $0 ~ header { print; skipping = 1; next }
    { print }
  ' "$1"
}

# with_reset_line <header-regex> — stdin's gate with one line, logging `reset`, added
# after the closing rule of the block that header opens.
with_reset_line() {
  awk -v header="$1" '
    { print }
    $0 ~ header { inside = 1; next }
    inside && /^# ───/ && !/[A-Za-z]/ { print "echo reset >> \"$GATE_TEST_RUN_LOG\""; inside = 0 }
  '
}

behave() { cat > "$BEHAVIOR_DIR/$1"; }            # behave <check> — its fragment on stdin
behave_reset() { rm -f "$BEHAVIOR_DIR"/*; }
log_line() { tr '\n' ' ' < "$RUN_LOG" 2>/dev/null | sed 's/ *$//'; }
verdict() { awk '/^# VERDICT/{getline; print; exit}' "$1" 2>/dev/null; }
alive() { [[ -s "$1" ]] && kill -0 "$(cat "$1")" 2>/dev/null; }
# section <report> <label> — that check's section, header to the line before the next one
section() {
  awk -v want="## $2" '
    $0 == want { on = 1; print; next }
    on && (/^## / || /^# VERDICT/) { exit }
    on { print }
  ' "$1"
}
# count_lines <text> <fixed string> — how many of the text's lines hold the string
count_lines() { printf '%s\n' "$1" | grep -cF -- "$2"; }
# comparable <report> — the report without the one line that differs between two runs
comparable() { grep -v '^generated: ' "$1"; }
filler() { local i; for (( i = 1; i <= $1; i++ )); do echo "ok $i"; done; }

# wait_for_file <file> — until it has content, or START_WAIT_TENTHS
wait_for_file() {
  local i
  for (( i = 0; i < START_WAIT_TENTHS; i++ )); do
    [[ -s "$1" ]] && return 0
    sleep 0.1
  done
  return 1
}
# wait_for_records <state dir> <name>... — until each name has a resume record, or
# START_WAIT_TENTHS
wait_for_records() {
  local state="$1" i name missing; shift
  for (( i = 0; i < START_WAIT_TENTHS; i++ )); do
    missing=0
    for name in "$@"; do ls "$state"/*/"$name" >/dev/null 2>&1 || missing=1; done
    (( missing )) || return 0
    sleep 0.1
  done
  return 1
}
# parallel — status 0 while the scenarios run the self gate at PARALLEL_JOBS
parallel() { (( SCENARIO_JOBS > SEQUENTIAL_JOBS )); }
# wait_exit <pid> — until the process is gone, or EXIT_WAIT_TENTHS (then status 1)
wait_exit() {
  local i
  for (( i = 0; i < EXIT_WAIT_TENTHS; i++ )); do
    kill -0 "$1" 2>/dev/null || return 0
    sleep 0.1
  done
  return 1
}
# gone <pid-file> — the recorded process is dead within GONE_WAIT_TENTHS
gone() {
  local i
  for (( i = 0; i < GONE_WAIT_TENTHS; i++ )); do
    alive "$1" || return 0
    sleep 0.1
  done
  return 1
}

# fresh_run — the run log, the recorded pids and the gate's TMPDIR as a new run finds them
fresh_run() {
  : > "$RUN_LOG"
  rm -f "$CHECK_PID" "$CHILD_PID" "$GIT_PID"
  rm -rf "$GATE_TMP"; mkdir -p "$GATE_TMP"
}

# run_gate <gate> [VAR=value...] [-- arg] — one foreground run, the run log fresh
run_gate() {
  local gate="$1"; shift
  local vars=() arg=()
  while (( $# )); do
    if [[ "$1" == "--" ]]; then shift; arg=("$@"); break; fi
    vars+=("$1"); shift
  done
  fresh_run
  env TMPDIR="$GATE_TMP" ${vars[@]+"${vars[@]}"} bash "$gate" ${arg[@]+"${arg[@]}"} > "$TMP/out" 2>&1
}

# signal_gate <signal> <target: pid|group> <wait-file> <gate> [VAR=value...] [-- arg] —
# a run started in a process group of its own (bash's job control: `set -m`, since macOS
# has no setsid; it also leaves SIGINT at its default, which a plain `&` does not), sent
# the signal once <wait-file> appears — to the gate's pid alone, or to the whole group.
# Sets GATE_RC to the gate's exit status, or to `hung` when it had to be killed.
signal_gate() {
  local sig="$1" target="$2" wait_file="$3" gate="$4" gpid; shift 4
  local vars=() arg=()
  while (( $# )); do
    if [[ "$1" == "--" ]]; then shift; arg=("$@"); break; fi
    vars+=("$1"); shift
  done
  fresh_run
  set -m
  env TMPDIR="$GATE_TMP" ${vars[@]+"${vars[@]}"} bash "$gate" ${arg[@]+"${arg[@]}"} > "$TMP/out" 2>&1 &
  gpid=$!
  set +m
  wait_for_file "$wait_file"
  if (( ${#SIGNAL_AFTER_RECORDS[@]} > 1 )); then wait_for_records "${SIGNAL_AFTER_RECORDS[@]}"; fi
  if [[ "$target" == group ]]; then kill "-$sig" -- "-$gpid" 2>/dev/null; else kill "-$sig" "$gpid" 2>/dev/null; fi
  if wait_exit "$gpid"; then
    wait "$gpid" 2>/dev/null; GATE_RC=$?
  else
    kill -9 -- "-$gpid" 2>/dev/null; kill -9 "$gpid" 2>/dev/null
    wait "$gpid" 2>/dev/null; GATE_RC=hung
  fi
}

# The three verdict readers, as the scripts that own them spell them: the two functions
# are taken from their files and run here against the sandbox's report.
READER_LABEL="reader-report.txt"
eval "$(awk '/^level_gate_green\(\) \{/,/^\}/' "$HERE/plan-runner-lib.sh")"
eval "$(awk '/^gate_green\(\) \{/,/^\}/' "$HERE/run-batch.sh")"
FEATURE_START_READER="awk '/^# VERDICT/{getline; print; exit}'"
# readers_say_green <report> — status 0 when ANY reader takes the report for a green gate
readers_say_green() {
  local REPO_DIR="$TMP/reader" GATE_REPORT_LABEL="$READER_LABEL" green=1
  mkdir -p "$REPO_DIR"; rm -f "$REPO_DIR"/*
  cp "$1" "$REPO_DIR/$READER_LABEL"
  if level_gate_green "$LEVEL_LABEL_USED"; then green=0; fi
  if gate_green "$LEVEL_LABEL_USED"; then green=0; fi
  if [[ "$(eval "$FEATURE_START_READER" '"$1"')" == "$GREEN_VERDICT" ]]; then green=0; fi
  return $green
}

# A check that starts a child and waits on it, both pids recorded: what an interrupt must
# stop. With GATE_TEST_IGNORE_TERM set, both ignore SIGTERM.
hanging_check() {
  behave "$1" <<'B'
if [[ -n "${GATE_TEST_IGNORE_TERM:-}" ]]; then trap '' TERM; fi
sleep 300 &
echo "$!" > "$GATE_TEST_CHILD_PID"
echo "$$" > "$GATE_TEST_CHECK_PID"
echo "about to hang"
wait
B
}

# scenarios <kind> <gate-rel> <report-rel> <state-rel> <source-gate> <header-regex> <ignore> <reset-header-regex|"">
scenarios() {
  local kind="$1" gate_rel="$2" report_rel="$3" state_rel="$4" src="$5" header="$6" ignore="$7" reset_header="$8"
  local R="$TMP/$kind" G report state sec expected cap tail_from i rc sig number label_report
  G="$R/$gate_rel"; report="$R/$report_rel"; state="$R/$state_rel"
  mkdir -p "$(dirname "$G")"
  if [[ -n "$reset_header" ]]; then
    stub_gate "$src" "$header" | with_reset_line "$reset_header" > "$G"
  else
    stub_gate "$src" "$header" > "$G"
  fi
  chmod +x "$G"
  printf '%s\n' "$ignore" > "$R/${ignore_file_rel}"
  echo "tracked" > "$R/tracked.txt"
  git init -q "$R"
  git -C "$R" config user.email test@example.invalid
  git -C "$R" config user.name "gate readable failures test"
  git -C "$R" add -A
  git -C "$R" commit -q -m init
  check "$kind: the stub gate replaced the checks block" '[[ "$(grep -c "GATE_TEST_STUB\" c" "$G")" == 3 ]]'
  local cmd2="bash $STUB c2"

  # ── Item 1 ──
  behave_reset
  behave c2 <<B
echo "  FAIL  the one failing assertion"
for (( i = 1; i <= $FILLER_LINES; i++ )); do echo "ok \$i"; done
exit "\${GATE_TEST_C2_RC:-1}"
B
  run_gate "$G"; rc=$?
  sec="$(section "$report" c2)"
  check "F1a. $kind: one FAIL line then $FILLER_LINES ok lines, exit 1 — the FAIL line is in the report" \
    '[[ "$(count_lines "$sec" "  FAIL  the one failing assertion")" == 1 ]]'
  check "F1b. $kind: ... the section still ends with the last $TAIL_LINES lines of output" \
    '[[ "$(printf "%s\n" "$sec" | grep -c "^ok ")" == "$TAIL_LINES" && "$(printf "%s\n" "$sec" | grep "^ok " | head -n 1)" == "ok $((FILLER_LINES - TAIL_LINES + 1))" ]]'
  check "F1c. $kind: ... and the gate exits 0 with the FAILED verdict (rc $rc)" \
    '[[ $rc -eq 0 && "$(verdict "$report")" == "$FAILED_VERDICT" ]]'

  run_gate "$G" GATE_TEST_C2_RC=0; rc=$?
  expected="$(printf '## c2\n$ %s\nexit: 0\n%s\n' "$cmd2" "$(filler "$FILLER_LINES" | tail -n "$TAIL_LINES")")"
  check "F2a. $kind: the same output exiting 0 is the pre-feature section, the FAIL line not kept" \
    '[[ "$(section "$report" c2)" == "$expected" ]]'
  expected="$(printf '# Gate report\nlevel: final\n\n## c1\n$ bash %s c1\nexit: 0\nstub c1 ok\n\n%s\n\n## c3\n$ bash %s c3\nexit: 0\nstub c3 ok\n\n# VERDICT\n%s\n' "$STUB" "$expected" "$STUB" "$GREEN_VERDICT")"
  check "F2b. $kind: ... and the whole green report is byte-for-byte the pre-feature one (rc $rc)" \
    '[[ $rc -eq 0 && "$(comparable "$report")" == "$expected" ]]'

  behave c2 <<B
echo "FAIL first"
for (( i = 1; i <= 30; i++ )); do echo "ok a\$i"; done
echo "FAIL middle"
echo "FAIL first"
for (( i = 1; i <= 30; i++ )); do echo "ok b\$i"; done
echo "the xFAILEDx marker mid-word"
for (( i = 1; i <= 50; i++ )); do echo "ok c\$i"; done
echo "FAIL last"
exit 1
B
  run_gate "$G"
  sec="$(section "$report" c2)"
  check "F3a. $kind: failure lines above the tail are kept in output order, a repeat as often as printed" \
    '[[ "$(printf "%s\n" "$sec" | grep -F "FAIL" | grep -v "^exit: " | grep -E "^(FAIL|the x)" | tr "\n" "|")" == "FAIL first|FAIL middle|FAIL first|the xFAILEDx marker mid-word|FAIL last|" ]]'
  check "F3b. $kind: ... ahead of the tail, and the one inside the tail is printed once, as the last line" \
    '[[ "$(count_lines "$sec" "FAIL last")" == 1 && "$(printf "%s\n" "$sec" | sed "/^\$/d" | tail -n 1)" == "FAIL last" && "$(printf "%s\n" "$sec" | grep -n "mid-word" | cut -d: -f1)" -lt "$(printf "%s\n" "$sec" | grep -n "^ok c12\$" | cut -d: -f1)" ]]'
  check "F3c. $kind: ... and the tail is still the last $TAIL_LINES lines, nothing dropped from it" \
    '[[ "$(printf "%s\n" "$sec" | grep -c "^ok c")" == "$((TAIL_LINES - 1))" ]]'

  behave c2 <<B
echo "FAIL only"
for (( i = 1; i <= $SHORT_LINES; i++ )); do echo "ok \$i"; done
exit 1
B
  run_gate "$G"
  expected="$(printf '## c2\n$ %s\nexit: 1\nFAIL only\n%s\n' "$cmd2" "$(filler "$SHORT_LINES")")"
  check "F4. $kind: a failing output shorter than the tail prints no line twice — the pre-feature section" \
    '[[ "$(section "$report" c2)" == "$expected" ]]'

  cap="$(sed -n 's/^FAILURE_LINES_MAX=\([0-9][0-9]*\).*/\1/p' "$G" | head -n 1)"
  check "F5a. $kind: the cap is the named constant FAILURE_LINES_MAX (got '${cap:-none}')" '[[ -n "$cap" ]]'
  cap="${cap:-1}"
  behave c2 <<B
for (( i = 1; i <= $((cap + CAP_OVERSHOOT)); i++ )); do echo "FAIL number \$i."; done
for (( i = 1; i <= $FILLER_LINES; i++ )); do echo "ok \$i"; done
exit 1
B
  run_gate "$G"
  sec="$(section "$report" c2)"
  check "F5b. $kind: past the cap, the first $cap failure lines are kept and no more" \
    '[[ "$(count_lines "$sec" "FAIL number 1.")" == 1 && "$(count_lines "$sec" "FAIL number $cap.")" == 1 && "$(count_lines "$sec" "FAIL number $((cap + 1)).")" == 0 && "$(count_lines "$sec" "FAIL number")" == "$cap" ]]'
  check "F5c. $kind: ... and the section says $CAP_OVERSHOOT were left out" \
    'printf "%s\n" "$sec" | grep -E "(^|[^0-9])$CAP_OVERSHOOT more .*left out" >/dev/null'

  behave c2 <<B
printf 'FAIL crlf line\r\n'
for (( i = 1; i <= $FILLER_LINES; i++ )); do printf 'ok %s\r\n' "\$i"; done
exit 1
B
  run_gate "$G"
  check "F6. $kind: CRLF output keeps its failure line" \
    '[[ "$(count_lines "$(section "$report" c2)" "FAIL crlf line")" == 1 ]]'

  behave c2 <<B
echo "FAIL before an unterminated end"
for (( i = 1; i <= $FILLER_LINES; i++ )); do echo "ok \$i"; done
printf 'the last line has no newline'
exit 1
B
  run_gate "$G"
  sec="$(section "$report" c2)"
  check "F7a. $kind: output with no trailing newline keeps its failure line and its last line" \
    '[[ "$(count_lines "$sec" "FAIL before an unterminated end")" == 1 && "$(count_lines "$sec" "the last line has no newline")" == 1 ]]'
  behave c2 <<'B'
printf 'FAIL the whole output'
exit 1
B
  run_gate "$G"
  check "F7b. $kind: a one-line failing output with no newline is printed once" \
    '[[ "$(count_lines "$(section "$report" c2)" "FAIL the whole output")" == 1 ]]'

  behave c2 <<B
echo "BROKEN by this repo's own runner"
echo "FAIL in the default spelling"
for (( i = 1; i <= $FILLER_LINES; i++ )); do echo "ok \$i"; done
exit 1
B
  sed 's/^FAILURE_MARKERS=.*/FAILURE_MARKERS=("BROKEN")/' "$G" > "$R/marker-gate.sh"
  cp "$G" "$R/default-gate.sh"; cp "$R/marker-gate.sh" "$G"
  run_gate "$G"
  sec="$(section "$report" c2)"
  cp "$R/default-gate.sh" "$G"; rm -f "$R/default-gate.sh" "$R/marker-gate.sh"
  check "F8. $kind: with FAILURE_MARKERS set to this repo's marker, its lines are kept and FAIL's are not" \
    '[[ "$(count_lines "$sec" "BROKEN by this repo")" == 1 && "$(count_lines "$sec" "FAIL in the default spelling")" == 0 ]]'

  behave c2 <<B
echo "FAIL to be fixed"
for (( i = 1; i <= $FILLER_LINES; i++ )); do echo "ok \$i"; done
exit "\${GATE_TEST_C2_RC:-1}"
B
  run_gate "$G" GATE_RESUME=1
  sec="$(section "$report" c1)|$(section "$report" c3)"
  run_gate "$G" GATE_RESUME=1 GATE_TEST_C2_RC=0
  check "F9. $kind: resumed, the reused sections are byte-identical and only the failed check re-runs (got '$(log_line)')" \
    '[[ "$(log_line)" == *"c2" && "$(log_line)" != *c1* && "$(log_line)" != *c3* && "$(section "$report" c1)|$(section "$report" c3)" == "$sec" && "$(verdict "$report")" == "$GREEN_VERDICT" ]]'

  # ── Item 2 ──
  for sig in INT TERM; do
    number=$INT_NUMBER; [[ "$sig" == TERM ]] && number=$TERM_NUMBER
    behave_reset; hanging_check c2
    echo "$sig" >> "$R/tracked.txt"          # a tree no earlier run has recorded
    rm -f "$report" "${report%.txt}.$LEVEL_LABEL_USED.txt"
    if parallel; then SIGNAL_AFTER_RECORDS=("$state" c1 c3); fi
    signal_gate "$sig" pid "$CHECK_PID" "$G" GATE_RESUME=1 -- "$LEVEL_LABEL_USED"
    SIGNAL_AFTER_RECORDS=()
    check "I1. $kind/$sig: the gate exits as killed by SIG$sig (got $GATE_RC)" \
      '[[ "$GATE_RC" == "$((SIGNAL_RC_BASE + number))" ]]'
    check "I2a. $kind/$sig: the running check is dead" 'gone "$CHECK_PID"'
    check "I2b. $kind/$sig: ... and so is the child it started" 'gone "$CHILD_PID"'
    check "I3a. $kind/$sig: the report's one verdict is the interruption (got '$(verdict "$report")')" \
      '[[ "$(grep -c "^# VERDICT" "$report" 2>/dev/null)" == 1 && "$(verdict "$report")" == "$INTERRUPTED_WORD"* ]]'
    check "I3b. $kind/$sig: ... naming the signal, with the finished check's section kept" \
      '[[ "$(verdict "$report")" == *"SIG$sig"* ]] && [[ -n "$(section "$report" c1)" ]]'
    check "I3c. $kind/$sig: ... no verdict reader takes it for green" '! readers_say_green "$report"'
    label_report="${report%.txt}.$LEVEL_LABEL_USED.txt"
    check "I3d. $kind/$sig: ... and the level copy says the same" \
      '[[ "$(verdict "$label_report")" == "$INTERRUPTED_WORD"* ]] && ! readers_say_green "$label_report"'
    check "I3e. $kind/$sig: ... as does the gate's own output" 'grep -q "$INTERRUPTED_WORD" "$TMP/out"'
    check "I4a. $kind/$sig: nothing survives in the gate's TMPDIR (got '$(ls -A "$GATE_TMP" | tr '\n' ' ')')" \
      '[[ -z "$(ls -A "$GATE_TMP")" ]]'
    check "I4b. $kind/$sig: no .tmp resume record is left" '[[ -z "$(find "$state" -name "*.tmp" 2>/dev/null)" ]]'
    check "I5. $kind/$sig: c1 is recorded as passed, the interrupted c2 not at all" \
      '[[ "$(sed -n 1p "$state"/*/c1 2>/dev/null)" == "rc=0" ]] && ! ls "$state"/*/c2 >/dev/null 2>&1'
    if parallel; then
      check "I5b. $kind/$sig: ... and c3, which ended while c2 ran, is recorded as passed" \
        '[[ "$(sed -n 1p "$state"/*/c3 2>/dev/null)" == "rc=0" ]]'
      check "I5c. $kind/$sig: ... and the report keeps c3's section after c2's INTERRUPTED one" \
        '[[ "$(grep "^## " "$report" | tr "\n" "|")" == "## c1|## c2|## c3|" && "$(section "$report" c3 | sed -n 3p)" == "exit: 0" ]]'
    fi

    behave_reset
    run_gate "$G" GATE_RESUME=1 -- "$LEVEL_LABEL_USED"; rc=$?
    cp "$report" "$TMP/resumed-report"
    local unfinished='*"c2 c3"'
    if parallel; then unfinished='"c2"'; fi
    check "I6a. $kind/$sig: run again resumed, only the unfinished checks run (got '$(log_line)', rc $rc)" \
      '[[ "$(log_line)" == '"$unfinished"' && "$(log_line)" != *c1* && $rc -eq 0 ]]'
    run_gate "$G" -- "$LEVEL_LABEL_USED"
    cp "$report" "$TMP/again-report"
    # A fresh run: the same tree with no report and no recorded state at all
    rm -rf "$state" "$report" "$label_report"
    run_gate "$G" -- "$LEVEL_LABEL_USED"
    check "I6b. $kind/$sig: ... and both the resumed run and a plain one report what a fresh run does" \
      '[[ "$(comparable "$TMP/resumed-report")" == "$(comparable "$report")" && "$(comparable "$TMP/again-report")" == "$(comparable "$report")" && "$(verdict "$report")" == "$GREEN_VERDICT" ]]'
    check "I6c. $kind/$sig: ... the level copy rewritten to match" \
      '[[ "$(comparable "$label_report")" == "$(comparable "$report")" ]]'
  done

  behave_reset; hanging_check c2
  signal_gate TERM pid "$CHECK_PID" "$G" GATE_TEST_IGNORE_TERM=1
  check "I7a. $kind: a check ignoring SIGTERM does not hold the gate (got $GATE_RC)" \
    '[[ "$GATE_RC" == "$((SIGNAL_RC_BASE + TERM_NUMBER))" ]]'
  check "I7b. $kind: ... and it and its child are killed all the same" 'gone "$CHECK_PID" && gone "$CHILD_PID"'
  check "I7c. $kind: ... the report still says interrupted" '[[ "$(verdict "$report")" == "$INTERRUPTED_WORD"* ]]'

  behave_reset; hanging_check c2
  echo "killed" >> "$R/tracked.txt"
  # (stderr dropped: bash reports the job it sees killed, which is this test's doing)
  signal_gate KILL pid "$CHECK_PID" "$G" GATE_RESUME=1 2>/dev/null
  check "I13a. $kind: SIGKILL to the gate alone (got $GATE_RC) leaves neither the check nor its child running" \
    '[[ "$GATE_RC" == "$((SIGNAL_RC_BASE + KILL_NUMBER))" ]] && gone "$CHECK_PID" && gone "$CHILD_PID"'
  check "I13b. $kind: ... its report has no verdict, which no reader takes for green" \
    '[[ -z "$(verdict "$report")" ]] && ! readers_say_green "$report"'
  behave_reset
  run_gate "$G" GATE_RESUME=1
  cp "$report" "$TMP/resumed-report"
  rm -rf "$state" "$report"
  run_gate "$G"
  check "I13c. $kind: ... and run again it reports what a fresh run does" \
    '[[ "$(comparable "$TMP/resumed-report")" == "$(comparable "$report")" && "$(verdict "$report")" == "$GREEN_VERDICT" ]]'

  behave_reset
  echo "index" >> "$R/tracked.txt"
  signal_gate INT group "$GIT_PID" "$G" PATH="$TMP/slowgit:$PATH"
  [[ -s "$GIT_PID" ]] && kill -9 "$(cat "$GIT_PID")" 2>/dev/null
  check "I8a. $kind: signalled while the temporary index exists, no gate-index directory survives (got '$(ls -A "$GATE_TMP" | tr '\n' ' ')')" \
    '[[ -s "$GIT_PID" && -z "$(ls -A "$GATE_TMP")" ]]'
  check "I8b. $kind: ... no check ran, and the report says interrupted (got $GATE_RC, '$(log_line)')" \
    '[[ "$(log_line)" != *c1* && "$(verdict "$report")" == "$INTERRUPTED_WORD"* && "$GATE_RC" == "$((SIGNAL_RC_BASE + INT_NUMBER))" ]]'

  run_gate "$G" GATE_RESUME=1
  for i in "$state"/*/; do echo "rc=0" > "${i}c2.tmp"; done
  run_gate "$G" GATE_RESUME=1
  check "I9. $kind: a .tmp record left by a kill no trap sees is gone after the next run" \
    '[[ -d "$state" && -z "$(find "$state" -name "*.tmp")" ]]'

  behave c2 <<'B'
echo "FAIL plainly"
exit 3
B
  run_gate "$G"; rc=$?
  check "I10a. $kind: a failing check is not an interruption — exit 0, the FAILED verdict (rc $rc)" \
    '[[ $rc -eq 0 && "$(verdict "$report")" == "$FAILED_VERDICT" ]] && ! grep -q "$INTERRUPTED_WORD" "$report" "$TMP/out"'
  check "I10b. $kind: ... its section carrying the check's own exit code" \
    '[[ "$(section "$report" c2 | sed -n 3p)" == "exit: 3" ]]'
  run_gate "$G" GATE_TEST_UNUSABLE=1; rc=$?
  check "I10c. $kind: an ENVIRONMENT UNUSABLE exit stays exit 1 with its own verdict (rc $rc)" \
    '[[ $rc -eq 1 && "$(verdict "$report")" == "$UNUSABLE_VERDICT" ]] && ! grep -q "$INTERRUPTED_WORD" "$report" "$TMP/out"'
  check "I10d. $kind: ... leaving nothing in the gate's TMPDIR" '[[ -z "$(ls -A "$GATE_TMP")" ]]'
  behave_reset
  run_gate "$G"; rc=$?
  check "I10e. $kind: a green run is exit 0, '$GREEN_VERDICT', its TMPDIR empty (rc $rc)" \
    '[[ $rc -eq 0 && "$(verdict "$report")" == "$GREEN_VERDICT" && -z "$(ls -A "$GATE_TMP")" ]] && ! grep -q "$INTERRUPTED_WORD" "$report" "$TMP/out"'

  behave c2 <<'B'
trap 'echo "caught SIGINT"; exit 0' INT
kill -INT $$
sleep 2
echo "SIGINT was ignored"
exit 1
B
  behave c3 <<'B'
read -r line
echo "stdin said: $line"
B
  fresh_run
  echo "from the caller" | env TMPDIR="$GATE_TMP" bash "$G" > "$TMP/out" 2>&1
  check "I11a. $kind: a check still gets SIGINT with its default action" \
    '[[ "$(count_lines "$(section "$report" c2)" "caught SIGINT")" == 1 && "$(section "$report" c2 | sed -n 3p)" == "exit: 0" ]]'
  check "I11b. $kind: ... and the gate's own stdin" \
    '[[ "$(count_lines "$(section "$report" c3)" "stdin said: from the caller")" == 1 ]]'

  if [[ -n "$reset_header" ]]; then
    behave_reset
    echo "reset" >> "$R/tracked.txt"
    run_gate "$G" GATE_RESUME=1
    check "I12a. $kind: the repo-owned reset block runs before the first check (got '$(log_line)')" \
      '[[ "$(log_line)" == "reset c1 c2 c3" ]]'
    run_gate "$G" GATE_RESUME=1
    check "I12b. $kind: ... and on a resumed run that runs nothing else (got '$(log_line)')" \
      '[[ "$(log_line)" == "reset" ]]'
    check "I12c. $kind: ... and the template says what belongs there" \
      'grep -A 30 -E "$reset_header" "$src" | grep >/dev/null -i "database"'
  fi
}

echo "gate-readable-failures"

ignore_file_rel="plans/.gitignore"
mkdir -p "$TMP/template/plans"
scenarios template plans/gate.sh plans/gate-report.txt plans/gate-state \
  "$HERE/templates/plans/gate.sh" "^# ── REPO-SPECIFIC: the checks themselves" \
  "$(cat "$HERE/templates/plans/.gitignore")" "^# ── REPO-SPECIFIC: reset "

ignore_file_rel=".gitignore"
for SCENARIO_JOBS in "$SEQUENTIAL_JOBS" "$PARALLEL_JOBS"; do
  export GATE_JOBS="$SCENARIO_JOBS"
  self_kind="self"
  if parallel; then self_kind="self-jobs$SCENARIO_JOBS"; fi
  mkdir -p "$TMP/$self_kind"
  scenarios "$self_kind" self/gate.sh self/gate-report.txt self/gate-state \
    "$HERE/self/gate.sh" "^# ── The checks" \
    "$(grep -E '^self/gate-(report|state)' "$HERE/.gitignore")" ""
done
SCENARIO_JOBS="$SEQUENTIAL_JOBS"
unset GATE_JOBS

echo
if (( fails > 0 )); then echo "gate-readable-failures: $fails assertion(s) FAILED"; exit 1; fi
echo "gate-readable-failures: all assertions passed"
