#!/usr/bin/env bash
set -uo pipefail
# template-version: 4

# Mechanical pre-verify gate, run by ../run-batch.sh between the build and
# verify passes. Runs this repo's deterministic checks — install, lint, tests,
# typecheck, build — and writes plans/gate-report.txt for the verify plan to read.
#
# Why this exists: running a test suite is deterministic and needs no model, but
# without this it happens *inside* the verify pass, at the highest model rate in
# the workflow. Doing it here means the verify executor reads a result instead of
# spending turns generating one. See ../../AGENT_PLANS.md -> "The mechanical gate".
#
# This is agentTooling's own gate, not a skeleton — it is run directly by
# ../run-batch.sh --self between agentTooling's own build and verify passes.
# The consuming-repo counterpart, seeded into plans/gate.sh by sync-plans.sh, is
# templates/plans/gate.sh — the template this file was derived from.
#
# Contract run-batch.sh relies on — do not change this part when customizing:
#   - Exit non-zero ONLY when the environment itself is unusable (no interpreter,
#     install failed). Then, and only then, no downstream result means anything,
#     and run-batch.sh skips the verify pass.
#   - Otherwise exit 0, even when checks failed. A red tree is often exactly what
#     the verify pass exists to fix, since build plans run without bash and can't
#     run what they wrote — recording failures, not blocking on them, is the point.
#   - Write results to plans/gate-report.txt in the format below so the verify
#     plan can read it without re-deriving the structure.
#   - A gate provisions what it needs or fails loudly. A silently skipped check is
#     worse than a failing one: a failure is triaged, an absence is inferred as a
#     pass. Prefer starting your own database or container over skipping when the
#     environment is not already warm — e.g. `docker compose up -d --no-build <svc>`
#     (so a missing image fails in seconds, not after a multi-minute build), poll for
#     readiness, and leave it running for the verify pass. Use record_skip, never a
#     bare echo, for anything that genuinely cannot run.
#   - Sources self/environment.sh when present — the template's plans/environment.sh
#     hook (self/DESIGN-2026-10-05-cloud-execution.md §7). agentTooling ships none: its
#     checks need no service, so nothing differs by profile today.
#   - RESUMABLE at check granularity (design §8), exactly as the template: each check's
#     result goes to self/gate-state/<tree-sha>/<label> as it finishes, and under
#     GATE_RESUME=1 — which the runners and feature-start.sh set — a check whose PASS is
#     recorded for the same tree with the same command line is not run again, its
#     recorded section going into the report as it was. A failure always re-runs. The
#     tree sha is `git write-tree` with untracked files included, through a temporary
#     index, this gate's outputs and the features corpus (self/features/, which the runners
#     write between gate runs) left out; no sha (no git, a failed write-tree) runs
#     everything. The root .gitignore ignores self/gate-state/. This is the ~13-minute
#     gate a container restart killed (design §8's defect), so it is the one that most
#     needs it. ONE EXCEPTION, which the template has no use for: a check run with
#     `record_fresh` — the settings check — runs on every gate, resumed or not, and is
#     never recorded. It was made fresh when .claude/settings.json was ignored and the
#     tree sha could not see it (self/features/session-start-precision); the file is
#     tracked now (self/features/self-cloud-bootstrap), so the sha does see a drifted
#     working copy, but the check stays fresh: it is cheap, and the working copy a
#     session loads is exactly what it checks, so its verdict never rests on a recorded
#     pass (self-settings.sh G).
#   - PROGRESS on stdout (self/features/start-light-path, item 7): each check run prints
#     `  run   <label>` as it starts and `  ok    <label> (<N>s)` — or FAIL, or note — with
#     its own duration as it ends, so a long check is visible as the one running, not as a
#     hang. feature-start.sh prints these lines with the time since the gate began. The
#     report is unchanged.
#   - CONCURRENT (self/features/parallel-gate), which the template is not: the checks block
#     only queues, and gate_drain runs the checks GATE_JOBS at a time (default
#     GATE_JOBS_DEFAULT; GATE_JOBS=1 is the sequential gate), each in its own process group
#     beside its own orphan guard, with a TMPDIR of its own. Stdout and the report still
#     come out in label order, byte for byte the sequential gate's apart from durations: a
#     `run` line is printed once every line above it has been, so with several running it
#     names the earliest unfinished check. A pass is recorded as its check ends. A whole run
#     takes about 6 minutes at 4 in a 4-core Claude Code cloud container, against about 21
#     run one at a time (self/features/parallel-gate/NOTES.md has the timings).
#   - A FAILING section says why, and an INTERRUPTED gate cleans up (template-version 4,
#     self/features/gate-readable-failures) — exactly as the template, whose header has
#     the detail: a failing section keeps every output line above its tail that holds one
#     of FAILURE_MARKERS (`FAIL`, what every self-test prints), at most FAILURE_LINES_MAX;
#     on SIGINT, SIGTERM or SIGHUP the gate stops every running check's process group,
#     removes its temporary files, ends the report with `INTERRUPTED by SIG<name>` as its
#     only verdict and dies of that signal (gate_interrupted says how the sections of
#     checks that ended or were stopped are written; with one check running, as the
#     template). The template's repo-owned reset block has no counterpart here: every check
#     below keeps its state in its own `mktemp -d`, so a stopped run leaves nothing a later
#     one reads.

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPORT="$REPO_DIR/self/gate-report.txt"
OUTPUT_TAIL_LINES=40
# The profile facts (design §7), sourced when this checkout has them
ENVIRONMENT_FILE="$REPO_DIR/self/environment.sh"

# Resume (design §8): the same constants as templates/plans/gate.sh, under self/.
GATE_RESUME="${GATE_RESUME:-}"
GATE_RESUME_ON="1"
GATE_STATE_ROOT="$REPO_DIR/self/gate-state"
# The features corpus is the runners' record store, not a gate input (NOTES ruling 42)
GATE_FEATURES_DIR="self/features"
GATE_TREE_EXCLUDES=("self/gate-report*.txt" "self/gate-state" "$GATE_FEATURES_DIR")
GATE_STATE_RC_KEY="rc="
GATE_STATE_CMD_KEY="cmd="
GATE_STATE_HEADER_LINES=2
GATE_STATE_PASS_RC=0
GATE_STATE_LABEL_KEEP='A-Za-z0-9_-'
GATE_STATE_LABEL_FILL='_'
GATE_TREE_SHA_SHOWN=12
GATE_STATE_DIR=""
# _record's mode for a check never reused or recorded (record_fresh; header, ONE EXCEPTION)
RECORD_FRESH="fresh"

# A failing section keeps, ahead of its tail, every output line above the tail that holds
# one of these strings (fixed strings, case-sensitive, matched anywhere in the line), so a
# long run's failures are not cut off with the output before them. FAIL is what every
# self-test prints (`  FAIL  <label>`); the template's copy is the consuming repo's to set.
# FAILURE_LINES_MAX caps how many are kept; the section says how many it left out.
FAILURE_MARKERS=("FAIL")
FAILURE_LINES_MAX=200
FAILURE_MARKERS_SHOWN_SEPARATOR="' or '"

# Interruption: the signals this gate cleans up after, how long a stopped check gets to
# exit after SIGTERM before SIGKILL (tenths of a second, and the poll between looks), and
# the names of the temporary files it removes on the way out.
GATE_INTERRUPT_SIGNALS=(INT TERM HUP)
GATE_STOP_GRACE_TENTHS=50
GATE_STOP_POLL_SECONDS=0.1
# How often a check's orphan guard looks for the gate (gate_orphan_guard)
GATE_ORPHAN_POLL_SECONDS=1
GATE_SIGNAL_RC_BASE=128
GATE_INTERRUPTED_WORD="INTERRUPTED"
GATE_INDEX_TMP_PATTERN="gate-index.XXXXXX"
GATE_STATE_TMP_SUFFIX=".tmp"
# What the stdout line says was stopped: one running check, or several (parallel)
GATE_STOPPED_ONE="the running check and its process group were stopped"
GATE_STOPPED_MANY="the running checks and their process groups were stopped"
GATE_LABELS_JOINER=", "
# What an interrupt has to undo beyond the running checks (the queue below), each empty
# when there is nothing: the temporary index and a resume record being written; and how
# far the report has got.
GATE_INDEX_TMP=""
GATE_STATE_TMP=""
GATE_REPORT_STARTED=0
GATE_VERDICT_WRITTEN=0
# A signal that lands inside one of the scheduler's short bookkeeping steps — a section
# being appended to the report, a resume record being written, a check's end being taken
# in, a check being launched — is held until the step is done (gate_critical_end): run
# there, the trap would print its own line into the report through the step's
# redirection, and write again a section the step had half written. The depth of nested
# steps, and the signal held.
GATE_CRITICAL_DEPTH=0
GATE_PENDING_SIGNAL=""

# ── Concurrency (self/features/parallel-gate) ────────────────────────────────
# The checks block below only queues: `record`, `record_info`, `record_fresh`, `record_skip`
# and `gate_say` each add one entry, in label order, and gate_drain then runs the checks
# GATE_JOBS at a time — GATE_JOBS_DEFAULT unless the environment sets GATE_JOBS; 1 is the
# sequential gate, launching in label order. Whatever the number, stdout and the report
# come out in label order, byte for byte what the sequential gate writes apart from the
# durations: a check's `run` line is printed once every entry above it has been printed
# and it has started, its section and its result line once it has ended.
GATE_JOBS_DEFAULT=4
GATE_JOBS_ENV_NAME="GATE_JOBS"
GATE_JOBS="${GATE_JOBS:-$GATE_JOBS_DEFAULT}"
GATE_JOBS_PATTERN='^[1-9][0-9]*$'
# How often gate_drain looks for a finished check when nothing else has moved
GATE_POLL_SECONDS=0.1
# Each running check's own directory under TMPDIR: its captured output, the file its exit
# code is written to as it ends, and the private TMPDIR the check runs with, so two checks
# running at once never share a temporary path (gate-parallel.sh P4). Removed when the
# check ends, and by the interrupt or the orphan guard when it is stopped.
GATE_CHECK_TMP_PATTERN="gate-check.XXXXXX"
GATE_CHECK_OUTPUT_NAME="output"
GATE_CHECK_RC_NAME="rc"
GATE_CHECK_TMPDIR_NAME="tmp"
# What an exit code the wrapper wrote looks like
GATE_RC_PATTERN='^[0-9]+$'
# Launched before the rest when GATE_JOBS > 1 — the longest checks (the base gate's
# timings in self/features/parallel-gate/NOTES.md), so the gate's last minutes are not one
# of them running alone. Launch order only: the report and stdout stay in label order. They
# hold at most GATE_JOBS - 1 slots while any other check is still to start, so one slot
# always works down the label order and the `run`/`ok` lines keep coming.
GATE_FIRST_LABELS=(
  "harness smoke test"
  "feature lifecycle self-test"
  "security audit self-test"
  "brief conformance self-test"
  "self settings self-test"
  "hook grammar differential self-test"
)
# Checks that cannot share the machine with another and run alone: nothing else is running
# when one starts, and nothing starts until it ends. Each line names the reason.
GATE_SOLO_LABELS=(
)
# A queue entry's kind, and a check's status as gate_drain moves it along
GATE_KIND_CHECK="check"
GATE_KIND_LINE="line"
GATE_KIND_SKIP="skip"
GATE_PENDING="pending"
GATE_RUNNING_NOW="running"
GATE_DONE="done"
GATE_RESUMED="resumed"
GATE_STOPPED="stopped"
# The queue, one index per entry: kind, mode (blocking|info|fresh), label, the command line
# as the report shows it ("$*") and as it is run (printf %q words), and for a check its
# status, wrapper pid (its process group's id), orphan guard pid, directory, start time,
# exit code, duration, captured output, resume-state file, whether its `run` line has
# been printed, and whether it is on GATE_SOLO_LABELS.
GATE_ITEM_COUNT=0
GATE_ITEM_KIND=(); GATE_ITEM_MODE=(); GATE_ITEM_LABEL=(); GATE_ITEM_CMD=(); GATE_ITEM_ARGV=()
GATE_ITEM_STATUS=(); GATE_ITEM_PID=(); GATE_ITEM_GUARD=(); GATE_ITEM_DIR=(); GATE_ITEM_BEGAN=()
GATE_ITEM_RC=(); GATE_ITEM_TOOK=(); GATE_ITEM_OUT=(); GATE_ITEM_STATE=(); GATE_ITEM_SHOWN=()
GATE_ITEM_SOLO=(); GATE_ITEM_FIRST=()
# The first entry not yet printed, how many checks are running, how many of those are on
# GATE_FIRST_LABELS, and whether a solo one is
GATE_NEXT_EMIT=0
GATE_RUNNING=0
GATE_FIRST_RUNNING=0
GATE_SOLO_RUNNING=0

# Optional level label, passed by the runner when this gate runs at a level sentinel
# (NN-gate.md) instead of at the end of the batch. The report is always written to
# $REPORT; with a label it is also copied to gate-report.<label>.txt so the per-level
# results survive the final run overwriting $REPORT.
LEVEL_LABEL="${1:-}"

cd "$REPO_DIR" || exit 1

# ── Interruption — templates/plans/gate.sh's, made to stop several checks ─────
# gate_report_header — the report's first lines.
gate_report_header() {
  echo "# Gate report"
  echo "generated: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
  echo "level: ${LEVEL_LABEL:-final}"
  echo ""
}

# gate_stop_group <pid>... — SIGTERM to each of those process groups, SIGKILL to whatever
# of them is left after GATE_STOP_GRACE_TENTHS (one grace for all of them, not one each). A
# process with no group of its own (job control refused) is signalled by pid alone.
gate_stop_group() {
  local pid waited=0 alive=1
  for pid in "$@"; do kill -TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null; done
  while (( alive && waited < GATE_STOP_GRACE_TENTHS )); do
    alive=0
    for pid in "$@"; do
      if kill -0 -- "-$pid" 2>/dev/null || kill -0 "$pid" 2>/dev/null; then alive=1; break; fi
    done
    if (( alive )); then
      sleep "$GATE_STOP_POLL_SECONDS"
      waited=$((waited + 1))
    fi
  done
  for pid in "$@"; do kill -KILL -- "-$pid" 2>/dev/null || kill -KILL "$pid" 2>/dev/null; done
}

# gate_orphan_guard <check pid> <check directory> — run in the background beside each
# check, in a process group of its own: when the gate is gone while the check still runs —
# SIGKILL, which no trap sees, sent to the gate or to its whole process group, which the
# check has left — it stops the check's group and removes the check's directory (its
# captured output and private TMPDIR). The gate kills it as soon as the check ends.
gate_orphan_guard() {
  while kill -0 "$$" 2>/dev/null; do sleep "$GATE_ORPHAN_POLL_SECONDS"; done
  gate_stop_group "$1"
  rm -rf "$2"
}

# gate_end_guard <guard pid> — a check's orphan guard, killed with its `sleep`.
gate_end_guard() {
  if [[ -z "$1" ]]; then return 0; fi
  kill -KILL -- "-$1" 2>/dev/null || kill -KILL "$1" 2>/dev/null
  wait "$1" 2>/dev/null
}

# gate_stop_checks — every running check's whole process group stopped (gate_stop_group,
# all at once) and reaped, its orphan guard first, its directory removed, its status
# GATE_STOPPED. A check whose pid is not known yet (the signal landed inside its launch)
# brings in every job the gate has, as the sequential gate's stop did.
gate_stop_checks() {
  local i pids=() unknown=0
  for (( i = GATE_NEXT_EMIT; i < GATE_ITEM_COUNT; i++ )); do
    if [[ "${GATE_ITEM_STATUS[i]}" != "$GATE_RUNNING_NOW" ]]; then continue; fi
    gate_end_guard "${GATE_ITEM_GUARD[i]}"
    GATE_ITEM_GUARD[i]=""
    if [[ -n "${GATE_ITEM_PID[i]}" ]]; then pids+=("${GATE_ITEM_PID[i]}"); else unknown=1; fi
  done
  if (( unknown )); then
    # shellcheck disable=SC2207  # pids are words
    pids+=($(jobs -p 2>/dev/null))
  fi
  if (( ${#pids[@]} > 0 )); then
    gate_stop_group "${pids[@]}"
    for i in "${pids[@]}"; do wait "$i" 2>/dev/null; done
  fi
  for (( i = GATE_NEXT_EMIT; i < GATE_ITEM_COUNT; i++ )); do
    if [[ "${GATE_ITEM_STATUS[i]}" != "$GATE_RUNNING_NOW" ]]; then continue; fi
    if [[ -n "${GATE_ITEM_DIR[i]}" ]]; then rm -rf "${GATE_ITEM_DIR[i]}"; fi
    GATE_ITEM_DIR[i]=""
    GATE_ITEM_STATUS[i]="$GATE_STOPPED"
  done
  GATE_RUNNING=0
  GATE_FIRST_RUNNING=0
  GATE_SOLO_RUNNING=0
}

# gate_critical_begin / gate_critical_end — around a bookkeeping step (GATE_CRITICAL_DEPTH).
# The end of the outermost step runs the interrupt a signal held meanwhile; it is never
# called inside a redirection, so the interrupt writes where it would have anyway.
gate_critical_begin() { GATE_CRITICAL_DEPTH=$((GATE_CRITICAL_DEPTH + 1)); }
gate_critical_end() {
  GATE_CRITICAL_DEPTH=$((GATE_CRITICAL_DEPTH - 1))
  if (( GATE_CRITICAL_DEPTH == 0 )) && [[ -n "$GATE_PENDING_SIGNAL" ]]; then
    gate_interrupted "$GATE_PENDING_SIGNAL"
  fi
}

# gate_interrupted <signal name> — the trap for GATE_INTERRUPT_SIGNALS. Inside a
# bookkeeping step it only holds the signal (gate_critical_end runs it). Stops every running
# check and everything in its process group, removes this gate's temporary files, ends the
# report with the interruption as its only verdict and dies of the same signal, so the
# caller sees a gate that was killed, never one that finished. The report keeps, in label
# order, the sections already written, then for each check below them that had started
# either its section (it had ended, and is recorded like any other) or an INTERRUPTED one
# (it was stopped: never counted, never recorded); a report already complete is left alone.
# With one check running — always, at GATE_JOBS=1 — that is exactly the sequential gate's.
# It never returns.
gate_interrupted() {
  local sig="$1" number i stopped=() had="$check_count" what="$GATE_STOPPED_ONE" during=""
  if (( GATE_CRITICAL_DEPTH > 0 )); then
    if [[ -z "$GATE_PENDING_SIGNAL" ]]; then GATE_PENDING_SIGNAL="$sig"; fi
    return 0
  fi
  trap '' "${GATE_INTERRUPT_SIGNALS[@]}"
  gate_stop_checks
  if [[ -n "$GATE_INDEX_TMP" ]]; then rm -rf "$GATE_INDEX_TMP"; fi
  if [[ -n "$GATE_STATE_TMP" ]]; then rm -f "$GATE_STATE_TMP"; fi
  for (( i = GATE_NEXT_EMIT; i < GATE_ITEM_COUNT; i++ )); do
    if [[ "${GATE_ITEM_STATUS[i]}" == "$GATE_STOPPED" ]]; then stopped+=("${GATE_ITEM_LABEL[i]}"); fi
  done
  if (( ! GATE_VERDICT_WRITTEN )); then
    if (( ! GATE_REPORT_STARTED )); then gate_report_header > "$REPORT"; fi
    {
      for (( i = GATE_NEXT_EMIT; i < GATE_ITEM_COUNT; i++ )); do
        case "${GATE_ITEM_STATUS[i]}" in
          "$GATE_DONE")
            had=$((had + 1))
            _section "${GATE_ITEM_LABEL[i]}" "${GATE_ITEM_CMD[i]}" "${GATE_ITEM_RC[i]}" "${GATE_ITEM_OUT[i]}"
            ;;
          "$GATE_RESUMED")
            had=$((had + 1))
            tail -n +"$((GATE_STATE_HEADER_LINES + 1))" "${GATE_ITEM_STATE[i]}"
            ;;
          "$GATE_STOPPED")
            echo "## ${GATE_ITEM_LABEL[i]}"
            echo "\$ ${GATE_ITEM_CMD[i]}"
            echo "$GATE_INTERRUPTED_WORD: stopped by SIG$sig while it was running — this check has no result"
            echo ""
            ;;
        esac
      done
      echo "# VERDICT"
      echo "$GATE_INTERRUPTED_WORD by SIG$sig — the gate did not finish ($had check(s) had); this report is not a result, run the gate again"
    } >> "$REPORT"
  fi
  if [[ -n "$LEVEL_LABEL" ]]; then
    cp "$REPORT" "${REPORT%.txt}.$LEVEL_LABEL.txt"
  fi
  if (( ${#stopped[@]} > 1 )); then what="$GATE_STOPPED_MANY"; fi
  if (( ${#stopped[@]} > 0 )); then
    during="$(printf "%s$GATE_LABELS_JOINER" "${stopped[@]}")"
    during=" during ${during%"$GATE_LABELS_JOINER"}"
  fi
  echo "=== gate: $GATE_INTERRUPTED_WORD by SIG$sig$during — $what; run it again ==="
  number="$(kill -l "$sig" 2>/dev/null)"
  trap - "$sig"
  kill "-$sig" "$$"
  exit $((GATE_SIGNAL_RC_BASE + ${number:-1}))
}

any_failed=0
check_count=0
skip_count=0
for gate_signal in "${GATE_INTERRUPT_SIGNALS[@]}"; do
  # shellcheck disable=SC2064  # the signal's name is expanded now, on purpose
  trap "gate_interrupted $gate_signal" "$gate_signal"
done

if [[ -f "$ENVIRONMENT_FILE" ]]; then
  . "$ENVIRONMENT_FILE"
fi

# ── Toolchain: python3 is the only hard requirement ──────────────────────────
# bash is running this script by definition. Without python3 every analysis/ check
# below is meaningless, which is this gate's bar for "environment unusable" — see the
# contract at the top. jq and claude are NOT checked here: the runners' require_tools
# already exits 127 on them, and their absence doesn't invalidate these checks. They
# are recorded informationally at the end instead.
if ! command -v python3 >/dev/null 2>&1; then
  { echo "GATE: ENVIRONMENT UNUSABLE"; echo "No python3 on PATH."; } | tee "$REPORT"
  exit 1
fi
# ──────────────────────────────────────────────────────────────────────────────

gate_report_header > "$REPORT"
GATE_REPORT_STARTED=1

# ── Resume (design §8) and the sections — templates/plans/gate.sh's, unchanged;
# then the queue and the scheduler, this gate's own (self/features/parallel-gate) ───
gate_tree_sha() {
  local real_index tmp_dir="$1" sha=""
  real_index="$(git rev-parse --git-path index 2>/dev/null)"
  if [[ -n "$real_index" && -f "$real_index" ]]; then
    cp "$real_index" "$tmp_dir/index" 2>/dev/null
  fi
  # Add everything, then take this gate's outputs back out: an exclude pathspec on the add
  # itself fails it whenever those outputs are ignored, which they normally are.
  if GIT_INDEX_FILE="$tmp_dir/index" git add -A -- ':/' >/dev/null 2>&1 \
    && GIT_INDEX_FILE="$tmp_dir/index" git rm -r -q --cached --ignore-unmatch -- "${GATE_TREE_EXCLUDES[@]}" >/dev/null 2>&1; then
    sha="$(GIT_INDEX_FILE="$tmp_dir/index" git write-tree 2>/dev/null)"
  fi
  if [[ -z "$sha" ]]; then return 1; fi
  echo "$sha"
}

gate_state_init() {
  local sha d
  if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then return 0; fi
  GATE_INDEX_TMP="$(mktemp -d "${TMPDIR:-/tmp}/$GATE_INDEX_TMP_PATTERN" 2>/dev/null)" || { GATE_INDEX_TMP=""; return 0; }
  sha="$(gate_tree_sha "$GATE_INDEX_TMP")"
  rm -rf "${GATE_INDEX_TMP:?}"
  GATE_INDEX_TMP=""
  if [[ -z "$sha" ]]; then return 0; fi
  if ! mkdir -p "$GATE_STATE_ROOT/$sha" 2>/dev/null; then return 0; fi
  GATE_STATE_DIR="$GATE_STATE_ROOT/$sha"
  # A record half-written when an earlier run was killed too hard for its trap to fire
  for d in "$GATE_STATE_DIR"/*"$GATE_STATE_TMP_SUFFIX"; do
    if [[ -f "$d" ]]; then rm -f "$d"; fi
  done
  for d in "$GATE_STATE_ROOT"/*; do
    if [[ -d "$d" && "$d" != "$GATE_STATE_DIR" ]]; then rm -rf "$d"; fi
  done
  if [[ "$GATE_RESUME" == "$GATE_RESUME_ON" ]]; then
    echo "=== gate: GATE_RESUME — passes recorded for tree ${sha:0:$GATE_TREE_SHA_SHOWN} are reused ==="
  fi
}

gate_state_file() {
  local safe
  if [[ -z "$GATE_STATE_DIR" ]]; then return 0; fi
  safe="$(printf '%s' "$1" | tr -c "$GATE_STATE_LABEL_KEEP" "$GATE_STATE_LABEL_FILL")"
  if [[ -n "$safe" ]]; then echo "$GATE_STATE_DIR/$safe"; fi
}

gate_state_reusable() {
  if [[ "$GATE_RESUME" != "$GATE_RESUME_ON" || -z "$1" || ! -f "$1" ]]; then return 1; fi
  if [[ "$(sed -n 1p "$1")" != "$GATE_STATE_RC_KEY$GATE_STATE_PASS_RC" ]]; then return 1; fi
  [[ "$(sed -n 2p "$1")" == "$GATE_STATE_CMD_KEY$2" ]]
}

# _failure_lines <output> — for a failing check: the output lines ABOVE the tail that hold
# one of FAILURE_MARKERS, in output order, under a line saying what they are and closed by
# one saying the tail follows; at most FAILURE_LINES_MAX of them, the rest counted. Prints
# nothing when no such line is above the tail (a marker line inside the tail is in the
# tail, and is never printed twice), so that section is written as it always was. Bytes
# are compared as bytes (LC_ALL=C): output that is not valid text still matches.
_failure_lines() {
  local markers="" shown=""
  if (( ${#FAILURE_MARKERS[@]} == 0 )); then return 0; fi
  markers="$(printf '%s\n' "${FAILURE_MARKERS[@]}")"
  shown="$(printf "%s$FAILURE_MARKERS_SHOWN_SEPARATOR" "${FAILURE_MARKERS[@]}")"
  shown="${shown%"$FAILURE_MARKERS_SHOWN_SEPARATOR"}"
  echo "$1" | LC_ALL=C GATE_AWK_MARKERS="$markers" GATE_AWK_SHOWN="$shown" \
    awk -v tail_lines="$OUTPUT_TAIL_LINES" -v cap="$FAILURE_LINES_MAX" '
    BEGIN { markers = split(ENVIRON["GATE_AWK_MARKERS"], marker, "\n") }
    {
      for (m = 1; m <= markers; m++) {
        if (marker[m] != "" && index($0, marker[m]) > 0) {
          found++
          at[found] = NR
          if (found <= cap) kept[found] = $0
          break
        }
      }
    }
    END {
      above = 0
      for (f = 1; f <= found; f++) if (at[f] <= NR - tail_lines) above++
      if (above == 0) exit
      shown = (above > cap) ? cap : above
      printf "failure lines: %d output line(s) above the last %d hold \047%s\047, in output order\n", above, tail_lines, ENVIRON["GATE_AWK_SHOWN"]
      for (f = 1; f <= shown; f++) print kept[f]
      if (above > shown) printf "... %d more failure line(s) left out (FAILURE_LINES_MAX=%d)\n", above - shown, cap
      printf "last %d lines of output:\n", tail_lines
    }'
}

# _section <label> <command line> <rc> <output> — one check's report section: the label,
# the command line, the exit code and the last OUTPUT_TAIL_LINES lines of output; for a
# check that exited non-zero, its failure lines (above) between the exit code and the tail.
_section() {
  echo "## $1"
  echo "\$ $2"
  echo "exit: $3"
  if [[ "$3" != "$GATE_STATE_PASS_RC" ]]; then _failure_lines "$4"; fi
  echo "$4" | tail -n "$OUTPUT_TAIL_LINES"
  echo ""
}

# gate_queue <kind> <mode> <label> <text> [cmd...] — one queue entry, in label order. For
# a check <text> is the command line as the report shows it; for a line, the line; for a
# skip, the reason.
gate_queue() {
  local i="$GATE_ITEM_COUNT" kind="$1" argv="" label
  GATE_ITEM_KIND[i]="$1"; GATE_ITEM_MODE[i]="$2"; GATE_ITEM_LABEL[i]="$3"; GATE_ITEM_CMD[i]="$4"
  shift 4
  if (( $# > 0 )); then printf -v argv '%q ' "$@"; fi
  GATE_ITEM_ARGV[i]="$argv"
  GATE_ITEM_STATUS[i]="$GATE_PENDING"
  GATE_ITEM_PID[i]=""; GATE_ITEM_GUARD[i]=""; GATE_ITEM_DIR[i]=""; GATE_ITEM_BEGAN[i]=""
  GATE_ITEM_RC[i]=""; GATE_ITEM_TOOK[i]=""; GATE_ITEM_OUT[i]=""; GATE_ITEM_STATE[i]=""
  GATE_ITEM_SHOWN[i]=0; GATE_ITEM_SOLO[i]=0; GATE_ITEM_FIRST[i]=0
  for label in ${GATE_SOLO_LABELS[@]+"${GATE_SOLO_LABELS[@]}"}; do
    if [[ "$kind" == "$GATE_KIND_CHECK" && "$label" == "${GATE_ITEM_LABEL[i]}" ]]; then GATE_ITEM_SOLO[i]=1; fi
  done
  for label in ${GATE_FIRST_LABELS[@]+"${GATE_FIRST_LABELS[@]}"}; do
    if [[ "$kind" == "$GATE_KIND_CHECK" && "$label" == "${GATE_ITEM_LABEL[i]}" ]]; then GATE_ITEM_FIRST[i]=1; fi
  done
  GATE_ITEM_COUNT=$((i + 1))
}

# gate_complete <index> <rc> <output> — a check that has ended: its result kept for its
# section, and recorded for a resumed run straight away (a fresh one is never recorded), so
# a pass that ends while the gate is later interrupted is still reused.
gate_complete() {
  local i="$1" rc="$2" out="$3" state="${GATE_ITEM_STATE[$1]}"
  gate_critical_begin
  GATE_ITEM_RC[i]="$rc"
  GATE_ITEM_OUT[i]="$out"
  GATE_ITEM_TOOK[i]="$(( SECONDS - GATE_ITEM_BEGAN[i] ))s"
  if [[ -n "$state" ]]; then
    GATE_STATE_TMP="$state$GATE_STATE_TMP_SUFFIX"
    if { echo "$GATE_STATE_RC_KEY$rc"; echo "$GATE_STATE_CMD_KEY${GATE_ITEM_CMD[i]}"; _section "${GATE_ITEM_LABEL[i]}" "${GATE_ITEM_CMD[i]}" "$rc" "$out"; } > "$GATE_STATE_TMP" 2>/dev/null; then
      mv "$GATE_STATE_TMP" "$state" 2>/dev/null
    else
      rm -f "$GATE_STATE_TMP"
    fi
    GATE_STATE_TMP=""
  fi
  GATE_ITEM_STATUS[i]="$GATE_DONE"
  gate_critical_end
}

# gate_run_check <index> — starts one check. A check whose PASS is recorded for this tree
# (GATE_RESUME) is not run: it is GATE_RESUMED at once. Otherwise it runs as a background
# job in a process group of its own, because bash runs a trap only once the foreground
# command has finished — a check run in the foreground would hold an interrupt for as long
# as it took — and because a group is what lets the trap stop the check's children with
# it. `set -m` around the launch is what makes the group (macOS has no setsid) and leaves
# the check's SIGINT at its default, which a plain `&` would not; the check keeps the gate's
# stdin. The group's leader is a subshell that runs the check with its own TMPDIR, its
# output to its directory, and writes the check's exit code there as it ends, which is how
# gate_reap sees the end without `wait -n` (bash 3.2). Beside it runs gate_orphan_guard,
# which stops the check if the gate is killed too hard to do it itself. With no directory
# to capture into, the check runs in the foreground as the sequential gate's did, and an
# interrupt then waits for it.
gate_run_check() {
  local i="$1" state="" dir out rc
  if [[ "${GATE_ITEM_MODE[i]}" != "$RECORD_FRESH" ]]; then state="$(gate_state_file "${GATE_ITEM_LABEL[i]}")"; fi
  GATE_ITEM_STATE[i]="$state"
  if gate_state_reusable "$state" "${GATE_ITEM_CMD[i]}"; then
    GATE_ITEM_STATUS[i]="$GATE_RESUMED"
    return 0
  fi
  eval "set -- ${GATE_ITEM_ARGV[i]}"
  gate_critical_begin
  GATE_ITEM_BEGAN[i]=$SECONDS
  GATE_ITEM_STATUS[i]="$GATE_RUNNING_NOW"
  dir="$(mktemp -d "${TMPDIR:-/tmp}/$GATE_CHECK_TMP_PATTERN" 2>/dev/null)" || dir=""
  if [[ -n "$dir" ]] && ! mkdir "$dir/$GATE_CHECK_TMPDIR_NAME" 2>/dev/null; then
    rm -rf "$dir"
    dir=""
  fi
  # Recorded before the check exists, so an interrupt from here on removes it
  GATE_ITEM_DIR[i]="$dir"
  if [[ -z "$dir" ]]; then
    gate_critical_end
    GATE_ITEM_SHOWN[i]=1
    echo "  run   ${GATE_ITEM_LABEL[i]}"
    out="$("$@" 2>&1)"
    rc=$?
    gate_complete "$i" "$rc" "$out"
    return 0
  fi
  GATE_RUNNING=$((GATE_RUNNING + 1))
  if (( GATE_ITEM_FIRST[i] )); then GATE_FIRST_RUNNING=$((GATE_FIRST_RUNNING + 1)); fi
  if (( GATE_ITEM_SOLO[i] )); then GATE_SOLO_RUNNING=1; fi
  set -m
  (
    TMPDIR="$dir/$GATE_CHECK_TMPDIR_NAME" "$@" > "$dir/$GATE_CHECK_OUTPUT_NAME" 2>&1
    rc=$?
    echo "$rc" > "$dir/$GATE_CHECK_RC_NAME"
    exit "$rc"
  ) &
  GATE_ITEM_PID[i]=$!
  gate_orphan_guard "${GATE_ITEM_PID[i]}" "$dir" < /dev/null > /dev/null 2>&1 &
  GATE_ITEM_GUARD[i]=$!
  set +m
  gate_critical_end
}

# gate_reap — every running check whose exit code has been written: reaped, its guard
# killed, its output read, its directory removed, completed. The exit code is the one the
# wrapper wrote — `wait`'s is the same unless a signal cut the wait short, when it is the
# signal's — and the taking-in is one bookkeeping step. Status 0 when at least one was.
gate_reap() {
  local i rc waited out dir reaped=1
  for (( i = GATE_NEXT_EMIT; i < GATE_ITEM_COUNT; i++ )); do
    dir="${GATE_ITEM_DIR[i]}"
    if [[ "${GATE_ITEM_STATUS[i]}" != "$GATE_RUNNING_NOW" || -z "$dir" || ! -s "$dir/$GATE_CHECK_RC_NAME" ]]; then continue; fi
    wait "${GATE_ITEM_PID[i]}" 2>/dev/null
    waited=$?
    gate_critical_begin
    rc=""
    read -r rc < "$dir/$GATE_CHECK_RC_NAME"
    if [[ ! "$rc" =~ $GATE_RC_PATTERN ]]; then rc="$waited"; fi
    gate_end_guard "${GATE_ITEM_GUARD[i]}"
    GATE_ITEM_GUARD[i]=""
    out="$(cat "$dir/$GATE_CHECK_OUTPUT_NAME")"
    rm -rf "$dir"
    GATE_ITEM_DIR[i]=""
    GATE_RUNNING=$((GATE_RUNNING - 1))
    if (( GATE_ITEM_FIRST[i] )); then GATE_FIRST_RUNNING=$((GATE_FIRST_RUNNING - 1)); fi
    if (( GATE_ITEM_SOLO[i] )); then GATE_SOLO_RUNNING=0; fi
    gate_complete "$i" "$rc" "$out"
    reaped=0
    gate_critical_end
  done
  return "$reaped"
}

# gate_emit — prints, in label order, every entry from GATE_NEXT_EMIT on that can be: a
# line; a skip; a resumed check; a check that has ended (its `run` line if not yet shown,
# its section appended to the report, its result line). It stops at a check still running,
# printing that one's `run` line — named as it starts, timed as it ends
# (self/features/start-light-path, item 7): a check that runs for ten minutes is the last
# `run` line with no `ok` after it, never silence — or at one not started yet.
gate_emit() {
  while (( GATE_NEXT_EMIT < GATE_ITEM_COUNT )); do
    gate_critical_begin
    if ! gate_emit_one; then
      gate_critical_end
      return 0
    fi
    gate_critical_end
  done
}

# gate_emit_one — gate_emit's one entry, GATE_NEXT_EMIT, as one bookkeeping step: printed
# and passed (status 0), or left where it is (status 1: a check still running or not yet
# started). The step ends in gate_emit, outside every redirection here.
gate_emit_one() {
  local i label rc
  i=$GATE_NEXT_EMIT
  label="${GATE_ITEM_LABEL[i]}"
  case "${GATE_ITEM_KIND[i]}" in
    "$GATE_KIND_LINE")
      echo "${GATE_ITEM_CMD[i]}"
      ;;
    "$GATE_KIND_SKIP")
      check_count=$((check_count + 1))
      skip_count=$((skip_count + 1))
      { echo "## $label"; echo "SKIPPED: ${GATE_ITEM_CMD[i]}"; echo ""; } >> "$REPORT"
      echo "  SKIP  $label — ${GATE_ITEM_CMD[i]}"
      ;;
    *)
      case "${GATE_ITEM_STATUS[i]}" in
        "$GATE_RESUMED")
          check_count=$((check_count + 1))
          tail -n +"$((GATE_STATE_HEADER_LINES + 1))" "${GATE_ITEM_STATE[i]}" >> "$REPORT"
          echo "  ok    $label (resumed: passed on this tree already)"
          ;;
        "$GATE_DONE")
          if (( ! GATE_ITEM_SHOWN[i] )); then echo "  run   $label"; fi
          rc="${GATE_ITEM_RC[i]}"
          check_count=$((check_count + 1))
          _section "$label" "${GATE_ITEM_CMD[i]}" "$rc" "${GATE_ITEM_OUT[i]}" >> "$REPORT"
          GATE_ITEM_OUT[i]=""
          if (( rc != 0 )); then
            if [[ "${GATE_ITEM_MODE[i]}" == "info" ]]; then
              echo "  note  $label (exit $rc, informational, ${GATE_ITEM_TOOK[i]})"
            else
              any_failed=1
              echo "  FAIL  $label (exit $rc, ${GATE_ITEM_TOOK[i]})"
            fi
          else
            echo "  ok    $label (${GATE_ITEM_TOOK[i]})"
          fi
          ;;
        "$GATE_RUNNING_NOW")
          if (( ! GATE_ITEM_SHOWN[i] )); then
            GATE_ITEM_SHOWN[i]=1
            echo "  run   $label"
          fi
          return 1
          ;;
        *)
          return 1
          ;;
      esac
      ;;
  esac
  GATE_NEXT_EMIT=$((i + 1))
  return 0
}

# gate_launchable <index> — status 0 when that check may start now: a solo check only
# when nothing runs; any other while fewer than GATE_JOBS run and no solo check does.
gate_launchable() {
  if (( GATE_ITEM_SOLO[$1] )); then
    (( GATE_RUNNING == 0 ))
  else
    (( ! GATE_SOLO_RUNNING && GATE_RUNNING < GATE_JOBS ))
  fi
}

# gate_next_launch — sets pick to the index of the check to start next and pick_queue to
# the queue it is from (f or r), or pick to nothing. At GATE_JOBS > 1 the checks on
# GATE_FIRST_LABELS (in that list's order) come first while fewer than GATE_JOBS - 1 of
# them run, or once no other check is left to start; otherwise the next other check in
# label order. At 1, label order alone. Reads and sets gate_drain's locals. It sets
# variables rather than printing because gate_drain runs it on every look, and bash
# drops a SIGINT that lands during a command substitution about one time in ten
# (self/features/parallel-gate/NOTES.md): the idle loop runs none.
gate_next_launch() {
  pick=""
  if (( next_first < ${#firsts[@]} )) && (( GATE_FIRST_RUNNING < GATE_JOBS - 1 || next_rest >= ${#rest[@]} )); then
    pick="${firsts[next_first]}"; pick_queue=f
  elif (( next_rest < ${#rest[@]} )); then
    pick="${rest[next_rest]}"; pick_queue=r
  fi
}

# gate_drain — runs the queue: starts checks while slots are free (gate_next_launch,
# gate_launchable), reaps the ones that ended, prints what can be printed, and looks again
# every GATE_POLL_SECONDS while nothing moves — until every entry has been printed.
gate_drain() {
  local firsts=() rest=() i next_first=0 next_rest=0 label moved pick="" pick_queue=""
  if (( GATE_JOBS > 1 )); then
    for label in ${GATE_FIRST_LABELS[@]+"${GATE_FIRST_LABELS[@]}"}; do
      for (( i = 0; i < GATE_ITEM_COUNT; i++ )); do
        # (2: queued already, so a label listed twice still starts its check once)
        if (( GATE_ITEM_FIRST[i] == 1 )) && [[ "${GATE_ITEM_LABEL[i]}" == "$label" ]]; then firsts+=("$i"); GATE_ITEM_FIRST[i]=2; fi
      done
    done
  fi
  for (( i = 0; i < GATE_ITEM_COUNT; i++ )); do
    if [[ "${GATE_ITEM_KIND[i]}" != "$GATE_KIND_CHECK" ]]; then continue; fi
    if (( GATE_JOBS > 1 && GATE_ITEM_FIRST[i] )); then continue; fi
    rest+=("$i")
  done
  while (( GATE_NEXT_EMIT < GATE_ITEM_COUNT )); do
    moved=0
    if gate_reap; then moved=1; fi
    while :; do
      gate_next_launch
      if [[ -z "$pick" ]] || ! gate_launchable "$pick"; then break; fi
      if [[ "$pick_queue" == f ]]; then next_first=$((next_first + 1)); else next_rest=$((next_rest + 1)); fi
      gate_run_check "$pick"
      moved=1
    done
    i=$GATE_NEXT_EMIT
    gate_emit
    if (( GATE_NEXT_EMIT != i )); then moved=1; fi
    if (( ! moved )); then sleep "$GATE_POLL_SECONDS"; fi
  done
}

# Queue one check (gate_drain runs it); a fresh one is neither reused nor recorded, and
# fails like blocking. _record <blocking|info|fresh> <label> <cmd...>
_record() {
  local mode="$1"; shift
  local label="$1"; shift
  gate_queue "$GATE_KIND_CHECK" "$mode" "$label" "$*" "$@"
}

# gate_say <line> — a line printed to stdout in its place among the checks' lines (the
# section banners): a bare echo in the checks block would print before any check ran.
gate_say() { gate_queue "$GATE_KIND_LINE" "" "" "$1"; }

record() { _record blocking "$@"; }

# Blocking, but run on every gate, resumed or not, and never recorded: for a cheap check
# whose verdict must always describe the working copy as it is now (this checkout's
# generated .claude/settings.json — tracked, but the file every session loads), never a
# pass recorded before that file was deleted or drifted.
record_fresh() { _record "$RECORD_FRESH" "$@"; }

# Recorded for the verify executor to compare against a baseline, but never
# counted toward the verdict — a check with a known standing backlog (e.g. a lint
# rule set this repo hasn't fully cleaned up) must not cry wolf every run, or the
# verdict line stops carrying information.
record_info() { _record info "$@"; }

# A check that could not run at all. Counted separately so the verdict can say so: a
# skipped suite is absent information, not a pass, and a verify executor reading this
# report must not infer green from a missing section.
record_skip() { gate_queue "$GATE_KIND_SKIP" "" "$1" "$2"; }   # record_skip <label> <reason>

# GATE_JOBS must be a whole number above 0; anything else is said once, on stderr, and the
# default used — never a gate that runs nothing, or everything at once
if [[ ! "$GATE_JOBS" =~ $GATE_JOBS_PATTERN ]]; then
  echo "=== gate: $GATE_JOBS_ENV_NAME='$GATE_JOBS' is not a whole number above 0 — running $GATE_JOBS_DEFAULT at a time ===" >&2
  GATE_JOBS="$GATE_JOBS_DEFAULT"
fi

# The tree every check below is recorded against: taken once, before the first check
gate_state_init

# ── The checks ───────────────────────────────────────────────────────────────
gate_say "=== gate: shell syntax ==="
# Every tracked script, including this one and the consuming-repo template. `bash -n`
# parses without executing, which is the whole of what can be checked without a
# harness — these scripts drive `claude -p` and cannot be run for effect here.
shell_scripts=(
  run-plans.sh
  run-verify.sh
  run-review.sh
  run-batch.sh
  plan-runner-lib.sh
  plan-runner-roots.sh
  sync-plans.sh
  stamp-timing.sh
  feature-start.sh
  feature-capture.sh
  orchestration-start.sh
  orchestration-capture.sh
  feature-close.sh
  forge.sh
  env-profile.sh
  session-start.sh
  attach-branch.sh
  feature-sync.sh
  check-plans.sh
  update.sh
  self/gate.sh
  self/profile-confinement.sh
  self/pr.sh
  self/worktree-setup.sh
  self/open-session.sh
  self/tests/level-sentinel.sh
  self/tests/tiered-gates.sh
  self/tests/cost-recovery.sh
  self/tests/capture-guard.sh
  self/tests/capture-merge.sh
  self/tests/timestamps-are-utc.sh
  self/tests/subagent-capture.sh
  self/tests/claims-ledger.sh
  self/tests/session-share.sh
  self/tests/session-claims.sh
  self/tests/harness-claim-root.sh
  self/tests/harness-driver-measures.sh
  self/tests/manifest-window.sh
  self/tests/manifest-pin-subagent.sh
  self/tests/manifest-unpin.sh
  self/tests/direct-timing.sh
  self/tests/direct-bare-pair.sh
  self/tests/vanilla-pair.sh
  self/tests/split-tests-pair.sh
  self/tests/stale-failed-sidecars.sh
  self/tests/stream-capture.sh
  self/tests/usage-limit-kill.sh
  self/tests/batch-sigpipe.sh
  self/tests/report-footnotes.sh
  self/tests/report-rounds.sh
  self/tests/orchestration-records.sh
  self/tests/coordinator-records.sh
  self/tests/orchestration-records-in-repo.sh
  self/tests/consumer-record-guard.sh
  self/tests/report-carried-streams.sh
  self/tests/feature-lifecycle.sh
  self/tests/verdict-readers.sh
  self/tests/routing-record.sh
  self/tests/capture-from-worktree.sh
  self/tests/worktree-claims.sh
  self/tests/recover-at-close.sh
  self/tests/security-audit.sh
  self/tests/close-backlog.sh
  self/tests/recover-duration.sh
  self/tests/check-plans.sh
  self/tests/model-suffix.sh
  self/tests/sync-check.sh
  self/tests/generated-hand-edit.sh
  self/tests/propagation-pull.sh
  self/tests/update-cloud-branch.sh
  self/tests/subtree-chain.sh
  self/tests/audit-fixes.sh
  self/tests/audit-bar.sh
  self/tests/template-versions.sh
  self/tests/template-version-bump.sh
  self/tests/orchestrator-brief.sh
  self/tests/claimant-case.sh
  self/tests/open-session.sh
  self/tests/allow-repo-commands.sh
  self/tests/hook-grammar-differential.sh
  self/tests/hook-readme-contract.sh
  self/tests/hook-escalation.sh
  self/tests/hook-editable-inputs.sh
  self/tests/hook-cloud-profile.sh
  self/tests/hook-wiring.sh
  self/tests/hook-orchestrator-role.sh
  self/tests/hook-brief-header.sh
  self/tests/delegate-cost-claims.sh
  self/tests/orchestrator-role.sh
  self/tests/shared-rules.sh
  self/tests/self-settings.sh
  self/tests/policy-table.sh
  self/tests/plan-numbering.sh
  self/tests/start-takeover.sh
  self/tests/rates-history.sh
  self/tests/env-profile.sh
  self/tests/cloud-start.sh
  self/tests/start-tree-guard.sh
  self/tests/cloud-setup-wait.sh
  self/tests/session-start.sh
  self/tests/attach-branch.sh
  self/tests/feature-sync.sh
  self/tests/gate-resume.sh
  self/tests/gate-readable-failures.sh
  self/tests/gate-parallel.sh
  self/tests/review-base.sh
  self/tests/cloud-checkpoint-push.sh
  self/tests/pr-body-refresh.sh
  self/tests/pr-sh-v9.sh
  self/tests/brief-conformance.sh
  self/tests/owner-brief-scope.sh
  self/tests/held-pr-no-merge-request.sh
  self/tests/owner-decisions-section.sh
  self/tests/review-report-untrack.sh
  self/tests/readme-index.sh
  self/tests/feature-readme-check.sh
  self/tests/resolve-commit.sh
  harness/*.sh
  harness/methods/*/*.sh
  harness/tests/*.sh
  run-escalation-plan.sh
  templates/plans/gate.sh
  templates/plans/pr.sh
  templates/plans/worktree-setup.sh
  templates/plans/open-session.sh
  templates/plans/environment.sh
  templates/plans/cloud-setup.sh
)
for script in "${shell_scripts[@]}"; do
  record "bash -n $script" bash -n "$script"
done

gate_say "=== gate: shell lint ==="
# Informational, and skipped entirely when absent: shellcheck is not a dependency of
# this repo and must not turn a machine without it into a red gate.
if command -v shellcheck >/dev/null 2>&1; then
  record_info "shellcheck" shellcheck "${shell_scripts[@]}"
else
  gate_say "  skip  shellcheck (not installed)"
fi

# pricing.py prices a model the rate history lacks from LiteLLM, live; nothing the gate
# runs may reach the network. Each self-test that prices also exports this itself, so a
# test run by hand is offline too; rates-history.sh L turns it back on per call, pointed
# at a local fixture (self/features/live-model-rates/README.md). The block only queues, so
# this reaches every check, the ones queued above it too.
export RATES_LIVE_LOOKUP=off

gate_say "=== gate: level sentinels ==="
# The one behavioural check this repo has: drives the real runners in a throwaway
# checkout with a stub claude and a stub gate (self/tests/README.md). Blocking, because
# every assertion in it is a contract run-batch.sh branches on.
record "level sentinel self-test" bash self/tests/level-sentinel.sh
record "tiered gates self-test" bash self/tests/tiered-gates.sh
record "cost recovery self-test" bash self/tests/cost-recovery.sh
record "capture guard self-test" bash self/tests/capture-guard.sh
# The merge into the committed planning.json (self/features/capture-merges-committed-
# record/): rows a capture cannot reach are carried with their original stamp, never
# refused — the rule every multi-round cloud close depends on.
record "capture merge self-test" bash self/tests/capture-merge.sh
record "timestamps are utc self-test" bash self/tests/timestamps-are-utc.sh
record "subagent capture self-test" bash self/tests/subagent-capture.sh
record "claims ledger self-test" bash self/tests/claims-ledger.sh
record "session share self-test" bash self/tests/session-share.sh
record "session claims self-test" bash self/tests/session-claims.sh
record "harness claim root self-test" bash self/tests/harness-claim-root.sh
record "harness driver measures self-test" bash self/tests/harness-driver-measures.sh
record "manifest window self-test" bash self/tests/manifest-window.sh
record "manifest pin-subagent self-test" bash self/tests/manifest-pin-subagent.sh
record "manifest unpin self-test" bash self/tests/manifest-unpin.sh
record "direct timing self-test" bash self/tests/direct-timing.sh
# direct-bare is the control arm of direct's procedure steps: its brief must stay direct's
# minus exactly those steps (harness/methods/direct-bare/README.md).
record "direct-bare pair self-test" bash self/tests/direct-bare-pair.sh
# vanilla and vanilla-conv are the ablation ladder's bottom rungs: one brief, byte for byte,
# differing only in vanilla's neutralization of the conventions and the hook
# (harness/methods/vanilla/README.md).
record "vanilla pair self-test" bash self/tests/vanilla-pair.sh
# split-tests is vanilla-conv plus an independent test author: its implementer brief must
# stay vanilla-conv's plus exactly one paragraph (harness/methods/split-tests/README.md).
record "split-tests pair self-test" bash self/tests/split-tests-pair.sh
record "stale failed sidecars self-test" bash self/tests/stale-failed-sidecars.sh
record "stream capture self-test" bash self/tests/stream-capture.sh
record "usage limit kill self-test" bash self/tests/usage-limit-kill.sh
record "batch sigpipe self-test" bash self/tests/batch-sigpipe.sh
record "report footnotes self-test" bash self/tests/report-footnotes.sh
record "report rounds self-test" bash self/tests/report-rounds.sh
record "orchestration records self-test" bash self/tests/orchestration-records.sh
# A coordinator record (self/features/coordinator-cost-records/): no role, its own transcript
# and `feature: none` delegates priced beside the features, and the start's advisory.
record "coordinator records self-test" bash self/tests/coordinator-records.sh
# A record lives in the repo that ran it (self/features/orchestration-records-in-repo/):
# plans/orchestrations/ in a consuming repo, self/orchestrations/ under --self.
record "orchestration records in repo self-test" bash self/tests/orchestration-records-in-repo.sh
# No record tool writes under a vendored copy's own self/orchestrations/, --self included
# (self/features/consumer-record-guard/).
record "consumer record guard self-test" bash self/tests/consumer-record-guard.sh
record "report carried streams self-test" bash self/tests/report-carried-streams.sh
record "feature lifecycle self-test" bash self/tests/feature-lifecycle.sh
# The round readers the close and the batch branch on, called directly: the first line
# rule and the numeric stem order are invisible from a whole-lifecycle run.
record "verdict readers self-test" bash self/tests/verdict-readers.sh
record "routing record self-test" bash self/tests/routing-record.sh
record "capture from worktree self-test" bash self/tests/capture-from-worktree.sh
record "worktree claims self-test" bash self/tests/worktree-claims.sh
record "recover at close self-test" bash self/tests/recover-at-close.sh
record "close backlog self-test" bash self/tests/close-backlog.sh
record "recover duration self-test" bash self/tests/recover-duration.sh
record "check plans self-test" bash self/tests/check-plans.sh
record "model suffix self-test" bash self/tests/model-suffix.sh
record "sync check self-test" bash self/tests/sync-check.sh
# A generated stub that differs from its template is a hand edit or an upstream change,
# told apart by the repo's own history of the vendored templates; a hand edit's dropped
# lines are printed, never overwritten silently (self/features/generated-readme-repo-owned/).
record "generated hand edit self-test" bash self/tests/generated-hand-edit.sh
# A propagation pull is its own hand feature in the consuming repo: update.sh pulls only
# on a started feature's branch, in its worktree, and nothing in the permission policy
# denies the merge it performs (LIFECYCLE.md -> "Propagate").
record "propagation pull self-test" bash self/tests/propagation-pull.sh
# The same pull from a cloud container, where the branch is the session's and not the slug:
# exactly one tracked manifest naming it pulls, none or several refuse
# (self/features/cloud-pull-fixes/, defect A).
record "update cloud branch self-test" bash self/tests/update-cloud-branch.sh
# A forge squash-merge of a propagation PR can drop the subtree trailers the next pull's
# base is found by: update.sh --check reports the broken chain, and update.sh re-anchors
# it so the pull is clean (self/features/subtree-pull-keeps-base/).
record "subtree chain self-test" bash self/tests/subtree-chain.sh
record "audit fixes self-test" bash self/tests/audit-fixes.sh
# The bar a security-audit finding has to clear to block: the writer rule, the superset rule
# and one discovery round, as the template and LIFECYCLE.md state them (self/features/audit-bar/).
record "audit bar self-test" bash self/tests/audit-bar.sh
# Reads the checked-in templates rather than driving a runner, but blocking for the same
# reason as the rest: a template edited without a version bump — a comment counts — reports
# `in-sync` in every consuming repo while their seeded copies are stale
# (self/tests/README.md; self/features/cloud-pull-fixes/, defect B). The second drives the
# first over edited copies, so the check is seen to fail, and a stale consumer to DRIFT.
record "template versions self-test" bash self/tests/template-versions.sh
record "template version bump self-test" bash self/tests/template-version-bump.sh
# The orchestrator brief template names the branch outright and never calls it assigned
# (self/features/orchestrator-brief/).
record "orchestrator brief self-test" bash self/tests/orchestrator-brief.sh
# One feature named in two repo-name spellings is one claimant: the frozen-record refresh,
# the report's union, the brief-header check and --for compare the repo half
# case-insensitively, and an unchanged corpus is still written nothing
# (self/features/cloud-pull-fixes/, defect C).
record "claimant case self-test" bash self/tests/claimant-case.sh
# The session opener's BODY, with osascript and claude stubbed on PATH: the worktree path
# reaches the session intact through both escaping layers. feature-lifecycle.sh S5 reads
# the same two files as text; this one runs them, which is the only way a quoting bug in
# a path nobody has yet is caught before it bills a session to the wrong branch.
record "open session self-test" bash self/tests/open-session.sh
# The auto-approve hook and its wiring (hooks/README.md). Blocking: every case in the
# first is a bypass that once approved a read outside the tree, a write, or an
# execution, and the second asserts the wiring never removes a repo's own settings.
record "allow repo commands self-test" bash self/tests/allow-repo-commands.sh
# The reader of the simple-line grammar (hooks/simple_line.py, which the hook's approval
# reads through) is a model of the shell too, held against bash and zsh themselves: every
# generated line it places in the grammar is run, and none may run, write or parse
# differently from its reading; no line the hook approves is outside the approvable tier;
# and a ref-moving git command a shell runs is denied, with a deny that does not decay.
record "hook grammar differential self-test" bash self/tests/hook-grammar-differential.sh
# What hooks/README.md guarantees is a table, and each row names the gate test that holds
# it: a "Held by" cell naming a test file or a table that does not exist fails here.
record "hook readme contract self-test" bash self/tests/hook-readme-contract.sh
# The other half of the same policy: the per-session escalation counter, the headless
# fall-through and the scratch entry point, none of which a single decision can show.
record "hook escalation self-test" bash self/tests/hook-escalation.sh
# The inputs the hook decides on that an agent can change (self/features/hook-editable-inputs/):
# a Bash write naming a feature's rulings.md, the hook's own files or a git config is asked
# or denied, never left to the permission mode; the record move is decided in-process; and
# every approved git command runs against a config whose keys are all on the hook's allowlist.
record "hook editable inputs self-test" bash self/tests/hook-editable-inputs.sh
# The hook's profile half (self/features/review-base-and-cloud-hook/): the git deny's
# reason chosen by profile, and the two cloud-only denies — every case with its local and
# its cloud answer, each run under both profiles, plus the fallbacks to today's answers.
record "hook cloud profile self-test" bash self/tests/hook-cloud-profile.sh
record "hook wiring self-test" bash self/tests/hook-wiring.sh
# The orchestrator role guard (self/features/orchestrator-role-guard/): an orchestration
# record's session may not build a feature. The hook half denies the build scripts and an
# implementer delegate; the script half refuses before any write, and the reverse guard
# refuses an orchestration started mid-feature.
record "hook orchestrator role self-test" bash self/tests/hook-orchestrator-role.sh
record "orchestrator role self-test" bash self/tests/orchestrator-role.sh
# The shared rules (self/features/shared-hook-rules/): each rule the hook shares with
# analysis/ or a top-level script is defined once, in hooks/shared_rules.py.
record "shared rules self-test" bash self/tests/shared-rules.sh
# Delegate cost claims (self/features/delegate-cost-claims/): the brief header is one
# definition the hook enforces on Agent calls, the capture auto-claims a delegate whose
# brief names the feature, and the close's claim check names what it met before a $0 build.
record "hook brief header self-test" bash self/tests/hook-brief-header.sh
record "delegate cost claims self-test" bash self/tests/delegate-cost-claims.sh
# This checkout's own policy file is tracked and generated: the check below fails on a
# missing or drifted copy, its guarded hook command is a no-op where the hook script is
# absent, and a vendored copy is held to the same bytes with the fix named upstream.
record "self settings self-test" bash self/tests/self-settings.sh
# The table both of them read (hooks/policy.py): the prefix rules it renders must cover
# every mutating entry, and the hook's own reader must deny each one. This is what keeps
# the two halves of the git policy from drifting apart again.
record "policy table self-test" bash self/tests/policy-table.sh
# A new feature's review stub is always 01, whatever another feature's corpus holds
# (self/PROJECT_FACTS.md) — one rule, both modes, and the start script is the only thing
# that writes that number.
record "plan numbering self-test" bash self/tests/plan-numbering.sh
# A start stopped between `worktree add -b` and its `S: start` commit is taken over by the
# next start of its slug, and pruned by any start, only when its lock proves it dead
# (self/features/start-takeover/).
record "start takeover self-test" bash self/tests/start-takeover.sh
# Every dollar figure is tokens times analysis/rates_history.json: the seed must price
# exactly as the hand table it replaced did, and a LiteLLM refresh may only ever append
# (self/features/litellm-pricing/README.md).
record "rates history self-test" bash self/tests/rates-history.sh
# The lifecycle never asks where it is running (self/DESIGN-2026-10-05-cloud-execution.md
# §1): the detector's three cases, the layout adapter, the confinement check on planted
# files, and forge.sh's two profile-dependent verbs; then the cloud start itself — the
# container as the worktree, its refusals and resume, the coordinator with no routing
# record whose window opens at its own first instant (self/features/execution-profiles/).
record "env profile self-test" bash self/tests/env-profile.sh
record "cloud start self-test" bash self/tests/cloud-start.sh
# The start commit carries the feature directory only, and a tree that changes while the
# start's hook and gate run is refused (self/features/start-tree-guard/).
record "start tree guard self-test" bash self/tests/start-tree-guard.sh
# A consuming repo's cloud start waits for the setup session-start.sh backgrounded
# (templates/plans/cloud-setup.sh --wait) before its hook and its base gate
# (self/features/hand-start-friction/).
record "cloud setup wait self-test" bash self/tests/cloud-setup-wait.sh
# The SessionStart hook every repo runs: the orientation names the start to run where the
# session stands — in the cloud, on its assigned branch — or the feature already started
# there; then the repo's cloud-setup.sh, in the cloud only; and nothing is written.
record "session start self-test" bash self/tests/session-start.sh
# A cloud clone detached exactly at its feature's origin/<branch>, the local branch stale
# behind it, is re-attached moving nothing — and every other shape is refused untouched
# (self/features/detached-at-branch-tip-attach/).
record "attach branch self-test" bash self/tests/attach-branch.sh
# A feature's branch takes a moved origin/main in by an ordinary merge commit — refused
# untouched on a dirty tree or off the started branch, a conflict left in progress with
# its files named (self/features/branch-sync-and-fanout-docs/).
record "feature sync self-test" bash self/tests/feature-sync.sh
# A gate killed with its container re-runs only what had not finished on the same tree,
# and everything on a changed one (design §8) — the template gate and this one, each
# copied into a sandbox with stub checks, killed mid-run and resumed.
record "gate resume self-test" bash self/tests/gate-resume.sh
# A failing section keeps the failure lines its tail cut off, and a gate stopped by a
# signal stops its check, removes its temporary files and says INTERRUPTED — both gates,
# sandboxed with stub checks (self/features/gate-readable-failures/).
record "gate readable failures self-test" bash self/tests/gate-readable-failures.sh
# Checks run GATE_JOBS at a time and still print, report, resume and stop as the
# sequential gate does: byte for byte at 1 and 4, the cap, a private TMPDIR each, a solo
# check alone, an interrupt with several running (self/features/parallel-gate/).
record "gate parallel self-test" bash self/tests/gate-parallel.sh
# The review diffs origin/<base>...HEAD after a best-effort fetch, never a stale local
# <base> — a feature that merged a newer origin/main mid-way shows only its own commits,
# under both profiles alike (self/features/review-base-and-cloud-hook/, Part B).
record "review base self-test" bash self/tests/review-base.sh
# A cloud container is reclaimed with whatever it never pushed: under the cloud profile the
# review round pushes the feature's branch once its commits are made (and the start pushes
# its start commit, asserted in cloud-start.sh), advisory, and the local profile pushes
# nothing (self/features/cloud-checkpoint-push/).
record "cloud checkpoint push self-test" bash self/tests/cloud-checkpoint-push.sh
# Every round's close re-runs pr.sh, and a PR an earlier round opened has its body
# replaced with the current review's (forge.sh pr-edit, pr.sh template-version 7) — both
# copies against a stub forge, and the PATCH itself (self/features/pr-body-refresh/).
record "pr body refresh self-test" bash self/tests/pr-body-refresh.sh
# pr.sh template-version 9: both copies run conformance.py isolated (`-I`), so a re.py
# planted beside it neither empties the body nor unmarks the title, and push the refspec
# written out, so a branch named `+x` never force-pushes `x` — harness_push too
# (self/features/pr-sh-v9/).
record "pr.sh v9 self-test" bash self/tests/pr-sh-v9.sh
# A review can no longer be clean while the PR does something other than what the owner
# asked: the owner's brief committed by the start and handed to every review, the review's
# acceptance table, the independent conformance check and the deviations mark — through the
# real start, review runner, close and pr.sh against a stubbed claude and forge
# (self/features/brief-conformance-checks/).
record "brief conformance self-test" bash self/tests/brief-conformance.sh
# The security audit a hook change gets, run before its review in the one pass and held by the
# close — and, when a runner died after it and before the review, reused or re-queued by a
# plain re-run, never refused (self/features/hook-role-hardening/,
# self/features/review-runner-resume/). Syntax-checked above since it landed; run here since
# review-runner-resume, whose audit-side resume tests live in it.
record "security audit self-test" bash self/tests/security-audit.sh
# A feature is judged on the items its owner brief's Scope section says it owns, and an
# owner ruling recorded in rulings.md lets the close go on — cost records in the same PR,
# every ruled item listed and the PR marked; a lazily numbered list no longer collapses onto
# one id (self/features/owner-brief-scope/).
record "owner brief scope self-test" bash self/tests/owner-brief-scope.sh
# The close never asks the forge to merge a PR that waits for the owner — a ruling, the
# audit's open findings at the round cap, the review's deviations — under PR_AUTO_MERGE=1,
# whatever pr.sh the repo carries, and fails closed; the hold and the `[deviations]` mark
# are one decision of conformance.py (self/features/held-pr-no-merge-request/).
record "held PR no merge request self-test" bash self/tests/held-pr-no-merge-request.sh
# Only the `## Needs your decision` section conformance.py composes marks and holds a PR: an
# open audit finding, a ruling, a deviation the reviewer classed `[decide]` or left untagged.
# `[note]` lines and out-of-scope files are notes — unmarked, merge requested — and nothing
# the section renders can hide it (self/features/owner-decisions-section/).
record "owner decisions section self-test" bash self/tests/owner-decisions-section.sh
# A plans/review-report.md committed before its ignore line arrived is untracked by the
# next review's commit or the next sync-plans.sh, whichever comes first, so two features
# reviewed at once no longer conflict on it; each round's verdict is committed at
# features/<slug>/review-report.md (self/features/review-report-never-tracked/).
record "review report untrack self-test" bash self/tests/review-report-untrack.sh
# The README-index checker's contract (../check-readme-index.py): tracked files only,
# direct children only, the recognition rule's boundaries and case, the ignore list, a
# generated README checked against the repo-owned file its header names, report-only
# exiting 0, errors exiting 2, and nothing written (self/features/readme-index-check/).
record "readme index self-test" bash self/tests/readme-index.sh
# A feature README still matching its template is refused by the close (manifest.py
# check-prose; self/features/lifecycle-loose-ends/), and harness_resolve_commit's
# fallbacks — deepen, then the pull heads — against a local bare repo.
record "feature readme check self-test" bash self/tests/feature-readme-check.sh
record "resolve commit self-test" bash self/tests/resolve-commit.sh

gate_say "=== gate: experiment harness ==="
# harness/ is most of what a harness feature changes, and was covered by nothing here until
# self/features/harness-cloud-pins (round 2 ruling): its scripts are syntax-checked above
# and py_compiled below, and its eight tests run here. All are offline and need only jq, git
# and python3. The scorecard tests are seconds; the smoke test drives every stage of a run
# against a throwaway repo with a fake claude and a fake forge, and takes about 50 seconds.
record "harness scorecard arms self-test" bash harness/tests/scorecard-arms.sh
# The program section: kind "program" ledger rows get their own tables and comparison line,
# and a ledger with none renders byte for byte as before (harness/README.md → "File shapes").
record "harness scorecard programs self-test" bash harness/tests/scorecard-programs.sh
# Time columns: the Runs table's wall to PR / wall to green / total and the Per cell means.
record "harness scorecard time self-test" bash harness/tests/scorecard-time.sh
# Failed runs out of the cell means (Failed, Spend), mean wall to green, and the Acceptance
# section: pass counts at PR-open and at green, and the probe's checks per run.
record "harness scorecard accept self-test" bash harness/tests/scorecard-accept.sh
# Base arms (experiment.json base_arms): the arm-kind helpers and the scorecard's labels.
record "harness arm base self-test" bash harness/tests/arm-base.sh
record "harness arm spec self-test" bash harness/tests/arm-spec.sh
# Reading metrics: harness/reading_metrics.py on fabricated transcripts, and the scorecard's table.
record "harness reading metrics self-test" bash harness/tests/reading-metrics.sh
# The plans method's batch half: the log stays out of the tree, and only positive
# usage-limit evidence is resumable (self/features/harness-plans-close).
record "harness plans method self-test" bash harness/tests/plans-method.sh
# Long runs: the time budget and resume line, repeated --only, the --from refusal, the
# per-experiment lock and --reset, all through run.sh (self/features/harness-long-runs).
record "harness long-runs self-test" bash harness/tests/long-runs.sh
# HARNESS_REVIEW_MODEL: its resolution and the dry run's per-stage models; the review call
# and the row are asserted in the smoke test (self/features/harness-review-model).
record "harness review model self-test" bash harness/tests/review-model.sh
# HARNESS_REVIEW_EFFORT, offline: resolution, validation and the dry run's per-stage efforts.
# The review call's argv and the row are asserted in the smoke test (self/features/harness-review-effort).
record "harness review effort self-test" bash harness/tests/review-effort.sh
record "harness smoke test" bash harness/tests/smoke.sh

gate_say "=== gate: profile confinement ==="
# Only the detector (hooks/env_profile.py and env-profile.sh), the adapters and their tests
# may spell the two profile variables (the script names them); every lifecycle script asks
# env-profile.sh's functions instead, and the hook imports the module.
# Blocking: a script that reads the variable itself is the per-environment branch the
# design exists to keep out of the lifecycle. Prose (*.md) is exempt.
record "profile variables confined to the detector and its adapters" bash self/profile-confinement.sh

gate_say "=== gate: readme index ==="
# Every tracked folder's README.md names each tracked file and direct subfolder in it
# (CONVENTIONS.md -> "Keeping READMEs up to date"; the rules are check-readme-index.py's
# docstring). Blocking: a file no README names is a file whose contracts a reader cannot
# find. The records that legitimately have no entry are in self/readme-index-ignore,
# each with its reason. -B: the checker writes nothing, not even a __pycache__.
record "readme index" python3 -B check-readme-index.py --root "$REPO_DIR" --ignore self/readme-index-ignore

gate_say "=== gate: python syntax ==="
# Compiles each file independently — it does NOT exercise the bare cross-imports
# (`from pricing import …`), which only resolve when a script is run directly and
# python puts its own directory on sys.path.
record "py_compile analysis" python3 -m py_compile analysis/*.py
record "py_compile harness" python3 -m py_compile harness/scorecard.py harness/reading_metrics.py
# The hook keeps a .sh name so its settings.json entry reads as a hook script; it is
# Python, and this is the one place its syntax is checked without running it.
record "py_compile hooks" python3 -m py_compile hooks/policy.py hooks/env_profile.py hooks/wire-settings.py hooks/allow-repo-commands.sh hooks/brief_header.py hooks/shared_rules.py hooks/simple_line.py
record "py_compile readme index" python3 -m py_compile check-readme-index.py
record "py_compile conformance" python3 -m py_compile conformance.py
record "py_compile audit superset" python3 -m py_compile audit_superset.py
# The hook tests' driver (self/features/gate-speed/): imported by four of them, so a syntax
# error there would fail each as a crash; this names it once
record "py_compile hook driver" python3 -m py_compile self/tests/hook_driver.py

gate_say "=== gate: permission policy ==="
# This checkout's .claude/settings.json is tracked but not hand-authored:
# hooks/wire-settings.py --self generates it, exactly as sync-plans.sh writes a consuming
# repo's (hooks/README.md, self/features/self-cloud-bootstrap). Blocking, because a file
# that has drifted from the helper is a policy nobody is enforcing — the deny rules a
# session actually loads are whatever the file says — and a missing one fails too: it
# means a fresh clone is born with no hook at all. Compared byte for byte; the failure
# names the exact regenerate command. In a vendored agentTooling the same comparison runs
# over the subtree's copy, and a failure there says the fix is upstream. record_fresh:
# never reused under GATE_RESUME=1 and never recorded (header, ONE EXCEPTION).
# -B: leave no hooks/__pycache__ behind in the tree the gate is checking.
record_fresh "permission policy wired into .claude/settings.json" \
  python3 -B hooks/wire-settings.py --self --repo "$REPO_DIR" --check

gate_say "=== gate: rate history ==="
# Whether analysis/rates_history.json's `checked` date is within the staleness threshold.
# Informational by design: a stale history skews cost figures but breaks nothing, and
# capture_planning.py and report.py both surface it in their own warnings[] as well. The
# gate never fetches — `analysis/refresh_rates.py --check` is the network half.
record_info "pricing rate history is current" \
  python3 -c "import sys; sys.path.insert(0, 'analysis'); import pricing; sys.exit(1 if pricing.is_rates_stale() else 0)"

gate_say "=== gate: runner prerequisites ==="
# Informational: require_tools inside the runners is the real enforcement (exit 127).
# Recorded because a missing jq is this harness's worst failure mode — both jq call
# sites suppress stderr, so it yields an empty progress log, no terminal output, and
# every plan still filed complete.
record_info "claude and jq on PATH" \
  bash -c 'command -v claude >/dev/null && command -v jq >/dev/null'
# ──────────────────────────────────────────────────────────────────────────────

# The block above only queued; this runs it, GATE_JOBS at a time, printing in label order
gate_drain

if (( check_count == 0 )); then
  # Distinct from "all checks passed": zero checks ran, so a verify plan reading
  # this report must not treat silence as a green build.
  overall_note="GATE NOT CONFIGURED — no checks were run, see plans/gate.sh"
elif (( any_failed )); then
  overall_note="one or more checks FAILED — see sections above; triage is the verify executor's job"
elif (( skip_count > 0 )); then
  overall_note="checks that ran passed, but $skip_count SKIPPED — NOT a green build; a skipped suite is absent information, not a pass"
else
  overall_note="all checks passed"
fi

# From here the report is complete: an interrupt no longer rewrites its verdict (and one
# landing during the append waits for it, so its line is never written into the report)
gate_critical_begin
GATE_VERDICT_WRITTEN=1
{
  echo "# VERDICT"
  echo "$overall_note"
} >> "$REPORT"
gate_critical_end

if [[ -n "$LEVEL_LABEL" ]]; then
  cp "$REPORT" "${REPORT%.txt}.$LEVEL_LABEL.txt"
fi

echo "=== gate: done — $overall_note ==="
echo "=== gate: report at self/gate-report.txt ==="
exit 0
