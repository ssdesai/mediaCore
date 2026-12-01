#!/usr/bin/env bash
set -uo pipefail
# template-version: 4

# This is what `sync-plans.sh --check` compares a seeded copy against to report drift.
# Bump it whenever the body below the marker changes in a way seeded copies must
# merge by hand.
#
# Mechanical pre-verify gate, run by ../../run-batch.sh between the build and
# verify passes. Runs this repo's deterministic checks — install, lint, tests,
# typecheck, build — and writes plans/gate-report.txt for the verify plan to read.
#
# Why this exists: running a test suite is deterministic and needs no model, but
# without this it happens *inside* the verify pass, at the highest model rate in
# the workflow. Doing it here means the verify executor reads a result instead of
# spending turns generating one. See ../../AGENT_PLANS.md -> "The mechanical gate".
#
# Seeded ONCE into plans/gate.sh by ../../sync-plans.sh, exactly like
# PROJECT_FACTS.md — then repo-owned, never overwritten again. Fill in the three
# REPO-SPECIFIC sections below with this project's real commands and delete
# whichever don't apply. A repo with no gate.sh (or a non-executable one) is
# fine too: run-batch.sh just skips the step.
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
#   - Sources plans/environment.sh when present, before anything else: the facts that
#     differ between a laptop and a Claude Code cloud container (the DB connection, the
#     browser path) live there, never as exceptions in this file
#     (agentTooling/self/DESIGN-2026-10-05-cloud-execution.md §7).
#   - RESUMABLE at check granularity (design §8): each check's result is written to
#     plans/gate-state/<tree-sha>/<label> as it finishes, and under GATE_RESUME=1 — which
#     the runners and feature-start.sh set — a check whose PASS is already recorded for the
#     same tree, with the same command line, is not run again: its recorded section goes
#     into the report as it was, so a gate killed with its container re-runs only what
#     had not finished, and its report is still complete. A recorded failure is always
#     re-run (the fix may be outside the tree — a service started — which the sha cannot
#     see). The tree sha is `git write-tree` over the checkout, untracked files included,
#     through a temporary index (the real one is never touched), with this gate's own
#     outputs and the features corpus (plans/features/, which the runners write between
#     gate runs) left out; no git, or a failed write-tree, means no sha, and then every check
#     runs. plans/.gitignore ignores gate-state/. Keep checks going through record /
#     record_info so they resume.
#   - A FAILING section says why (template-version 4): between its `exit:` line and its
#     tail it keeps every output line above the tail that holds one of FAILURE_MARKERS, in
#     output order — at most FAILURE_LINES_MAX, the rest counted — so the report names each
#     failing test however much output followed it. A passing section, and a failing one
#     with no such line above its tail, is written exactly as before. Set FAILURE_MARKERS
#     to what this repo's own runners print.
#   - INTERRUPTED cleanly (template-version 4): on SIGINT, SIGTERM or SIGHUP the gate stops
#     the check it is running and that check's whole process group (SIGTERM, then SIGKILL
#     after GATE_STOP_GRACE_TENTHS), removes its temporary index, the check's captured
#     output and any half-written resume record, ends the report with
#     `# VERDICT` / `INTERRUPTED by SIG<name> — …` as its only verdict (and copies it to the
#     level report), and dies of that same signal, so no caller reads it as a finished run:
#     the runners and feature-start.sh see a non-zero exit, and the verdict is not
#     "all checks passed". The interrupted check is never recorded; the passes recorded
#     before it are reused on the same tree as after any other kill. Each check runs as a
#     background job in its own process group for this, with the gate's stdin and default
#     signals. A gate killed with SIGKILL gets no trap: an orphan guard beside each check
#     (gate_orphan_guard) then stops that check's group within GATE_ORPHAN_POLL_SECONDS of
#     the gate being reaped, and the next run sweeps the half-written record; the report is
#     left without a verdict, which no reader takes for green. LIMITS: a process a check
#     moved to a session or group of its own (setsid, a daemon) is in no group the gate
#     knows and survives every one of these, as does whatever a check left OUTSIDE its
#     processes — the reset block below is for both. A temporary index left in $TMPDIR by a
#     SIGKILL changes nothing and is not swept (another worktree's gate may own it).

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPORT="$REPO_DIR/plans/gate-report.txt"
OUTPUT_TAIL_LINES=40
# The profile facts (design §7), sourced when the repo has them
ENVIRONMENT_FILE="$REPO_DIR/plans/environment.sh"

# Resume (design §8): the switch, where each tree's results live, and what the tree sha
# leaves out — this gate's own outputs, relative to REPO_DIR, so writing them never moves
# it. A state file is `rc=<n>`, `cmd=<command line>`, then the report section verbatim.
GATE_RESUME="${GATE_RESUME:-}"
GATE_RESUME_ON="1"
GATE_STATE_ROOT="$REPO_DIR/plans/gate-state"
# The features corpus is the runners' record store, not a gate input: stamp_timing, the
# plan moves and the progress/usage sidecars write there between gate runs. A check that
# reads it therefore resumes across corpus edits (accepted).
GATE_FEATURES_DIR="plans/features"
GATE_TREE_EXCLUDES=("plans/gate-report*.txt" "plans/gate-state" "$GATE_FEATURES_DIR")
GATE_STATE_RC_KEY="rc="
GATE_STATE_CMD_KEY="cmd="
GATE_STATE_HEADER_LINES=2
GATE_STATE_PASS_RC=0
# What a label may keep in a state file's name; anything else becomes an underscore
GATE_STATE_LABEL_KEEP='A-Za-z0-9_-'
GATE_STATE_LABEL_FILL='_'
GATE_TREE_SHA_SHOWN=12
GATE_STATE_DIR=""

# A failing section keeps, ahead of its tail, every output line above the tail that holds
# one of these strings (fixed strings, case-sensitive, matched anywhere in the line), so a
# long run's failures are not cut off with the output before them. Set to what this repo's
# runners print on a failing test: pytest's summary lines ("FAILED tests/…", "ERROR
# tests/…"). FAILURE_LINES_MAX caps how many are kept; the section says how many it left out.
FAILURE_MARKERS=("FAILED" "ERROR")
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
GATE_OUTPUT_TMP_PATTERN="gate-output.XXXXXX"
GATE_STATE_TMP_SUFFIX=".tmp"
# What an interrupt has to undo, each empty when there is nothing: the running check (its
# pid is its process group's id) and its orphan guard, its label and command line, the temporary index, the
# check's captured output, a resume record being written; and how far the report has got.
GATE_CHECK_PID=""
GATE_GUARD_PID=""
GATE_CHECK_LABEL=""
GATE_CHECK_CMD=""
GATE_CHECK_OUTPUT=""
GATE_INDEX_TMP=""
GATE_OUTPUT_TMP=""
GATE_STATE_TMP=""
GATE_REPORT_STARTED=0
GATE_VERDICT_WRITTEN=0

# Optional level label, passed by the runner when this gate runs at a level sentinel
# (NN-gate.md) instead of at the end of the batch. The report is always written to
# $REPORT; with a label it is also copied to gate-report.<label>.txt so the per-level
# results survive the final run overwriting $REPORT.
LEVEL_LABEL="${1:-}"
# Set by the runner from the sentinel's `expected-red:` / `defer:` lines (plan-runner-roots.sh
# → level_expectations); empty at the final gate. Honoured below: the test run ignores the
# expected-red globs, and a deferred section is recorded as DEFERRED and not run. DEFERRED
# does not count against the verdict — it is not this level's business, unlike SKIPPED,
# which is a check that could not run and leaves the level unverified.
GATE_EXPECTED_RED="${GATE_EXPECTED_RED:-}"
GATE_DEFERRED="${GATE_DEFERRED:-}"; GATE_DEFERRED="${GATE_DEFERRED//, /,}"   # "a, b" and "a,b" both match

cd "$REPO_DIR" || exit 1

# ── Interruption ─────────────────────────────────────────────────────────────
# gate_report_header — the report's first lines.
gate_report_header() {
  echo "# Gate report"
  echo "generated: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
  echo "level: ${LEVEL_LABEL:-final}"
  echo ""
}

# gate_stop_group <pid> — SIGTERM to that process group, SIGKILL to whatever of it is left
# after GATE_STOP_GRACE_TENTHS. A process with no group of its own (job control refused)
# is signalled by pid alone.
gate_stop_group() {
  local pid="$1" waited=0
  kill -TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null
  while (( waited < GATE_STOP_GRACE_TENTHS )) && { kill -0 -- "-$pid" 2>/dev/null || kill -0 "$pid" 2>/dev/null; }; do
    sleep "$GATE_STOP_POLL_SECONDS"
    waited=$((waited + 1))
  done
  kill -KILL -- "-$pid" 2>/dev/null || kill -KILL "$pid" 2>/dev/null
}

# gate_orphan_guard <check pid> <output file> — run in the background beside a check, in
# a process group of its own: when the gate is gone while the check still runs — SIGKILL,
# which no trap sees, sent to the gate or to its whole process group, which the check has
# left — it stops the check's group and removes the captured output. The gate kills it as
# soon as the check ends.
gate_orphan_guard() {
  while kill -0 "$$" 2>/dev/null; do sleep "$GATE_ORPHAN_POLL_SECONDS"; done
  gate_stop_group "$1"
  rm -f "$2"
}

# gate_end_guard — the running check's orphan guard, killed with its `sleep`.
gate_end_guard() {
  if [[ -z "$GATE_GUARD_PID" ]]; then return 0; fi
  kill -KILL -- "-$GATE_GUARD_PID" 2>/dev/null || kill -KILL "$GATE_GUARD_PID" 2>/dev/null
  wait "$GATE_GUARD_PID" 2>/dev/null
  GATE_GUARD_PID=""
}

# gate_stop_check — the running check's whole process group stopped (gate_stop_group) and
# reaped, its orphan guard first.
gate_stop_check() {
  local pids="$GATE_CHECK_PID" pid
  gate_end_guard
  if [[ -z "$pids" ]]; then pids="$(jobs -p 2>/dev/null)"; fi
  for pid in $pids; do
    gate_stop_group "$pid"
    wait "$pid" 2>/dev/null
  done
}

# gate_interrupted <signal name> — the trap for GATE_INTERRUPT_SIGNALS. Stops the running
# check and everything in its process group, removes this gate's temporary files, ends the
# report with the interruption as its only verdict (the finished checks' sections stay; a
# report already complete is left alone), and dies of the same signal, so the caller sees
# a gate that was killed, never one that finished. It never returns: the interrupted check
# is not counted and not recorded.
gate_interrupted() {
  local sig="$1" number
  trap '' "${GATE_INTERRUPT_SIGNALS[@]}"
  gate_stop_check
  if [[ -n "$GATE_INDEX_TMP" ]]; then rm -rf "$GATE_INDEX_TMP"; fi
  if [[ -n "$GATE_OUTPUT_TMP" ]]; then rm -f "$GATE_OUTPUT_TMP"; fi
  if [[ -n "$GATE_STATE_TMP" ]]; then rm -f "$GATE_STATE_TMP"; fi
  if (( ! GATE_VERDICT_WRITTEN )); then
    if (( ! GATE_REPORT_STARTED )); then gate_report_header > "$REPORT"; fi
    {
      if [[ -n "$GATE_CHECK_LABEL" ]]; then
        echo "## $GATE_CHECK_LABEL"
        echo "\$ $GATE_CHECK_CMD"
        echo "$GATE_INTERRUPTED_WORD: stopped by SIG$sig while it was running — this check has no result"
        echo ""
      fi
      echo "# VERDICT"
      echo "$GATE_INTERRUPTED_WORD by SIG$sig — the gate did not finish ($check_count check(s) had); this report is not a result, run the gate again"
    } >> "$REPORT"
  fi
  if [[ -n "$LEVEL_LABEL" ]]; then
    cp "$REPORT" "${REPORT%.txt}.$LEVEL_LABEL.txt"
  fi
  echo "=== gate: $GATE_INTERRUPTED_WORD by SIG$sig${GATE_CHECK_LABEL:+ during $GATE_CHECK_LABEL} — the running check and its process group were stopped; run it again ==="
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

# ── REPO-SPECIFIC: resolve the toolchain, exit 1 if it isn't usable ──────────
# One pure-Python package, built with hatchling, installed editable into this
# repo's own .venv. The venv is per-tree (never shared with a sibling worktree),
# so two gates running at once cannot fight over one editable install.
VENV_PYTHON="$REPO_DIR/.venv/bin/python"

if [[ ! -x "$VENV_PYTHON" ]]; then
  BOOTSTRAP_PYTHON="$(command -v python3.13 || command -v python3.12 \
    || command -v python3.11 || command -v python3 || true)"
  if [[ -z "$BOOTSTRAP_PYTHON" ]]; then
    { echo "GATE: ENVIRONMENT UNUSABLE"
      echo "No python3 on PATH; cannot create $REPO_DIR/.venv."; } | tee "$REPORT"
    exit 1
  fi
  if ! venv_out="$("$BOOTSTRAP_PYTHON" -m venv "$REPO_DIR/.venv" 2>&1)"; then
    { echo "GATE: ENVIRONMENT UNUSABLE"
      echo "python -m venv failed:"; echo "$venv_out"; } | tee "$REPORT"
    exit 1
  fi
fi

PY=("$VENV_PYTHON")
INSTALL=("$VENV_PYTHON" -m pip install -e ".[dev]" -q --disable-pip-version-check)
# ──────────────────────────────────────────────────────────────────────────────

# ── REPO-SPECIFIC: reset what a stopped run may have left behind ─────────────
# Runs at the start of EVERY gate — resumed or not, before the first check — so a run that
# was stopped partway cannot change this one's result. The gate cleans up after itself on
# SIGINT, SIGTERM and SIGHUP (it stops the running check and its children and removes its
# own temporary files — the contract above), but it cannot know what this repo's checks
# leave OUTSIDE themselves, and a run killed with SIGKILL or by a dying container gets no
# chance to clean anything. What belongs here is every piece of state a check creates and
# expects to find absent or pristine, and that only this repo knows about.
#
# This repo has none, so the block is empty on purpose: no database, no server, no port,
# no lock file. The checks below write only into `mktemp -d` directories they remove
# themselves (a SIGKILL leaves one behind in $TMPDIR, which no later check reads), into
# .venv (the install, idempotent) and into fixtures/its-saxy/ — which is tracked, so it is
# a gate input and not state: "fixture idempotent" regenerates it and fails on any
# difference, which is the check, and resetting it here would hide that.
# ──────────────────────────────────────────────────────────────────────────────

gate_report_header > "$REPORT"
GATE_REPORT_STARTED=1

# ── Resume (design §8; the contract above) ───────────────────────────────────
# gate_tree_sha — the checkout as `git write-tree` sees it with every untracked,
# non-ignored file added, through a temporary index seeded from the real one (so the
# stat cache makes it quick) and deleted after; this gate's own outputs left out. Prints
# nothing and fails with no git or when any step fails: an unknown tree resumes nothing.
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

# gate_state_init — this tree's state directory, the other trees' removed (a different
# tree's results are never reused, so they are only clutter). Leaves GATE_STATE_DIR empty
# when the tree is unknown or the directory cannot be made: then nothing is recorded.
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

# gate_state_file <label> — the label's state file, the label sanitised for a filename;
# nothing when no tree is known.
gate_state_file() {
  local safe
  if [[ -z "$GATE_STATE_DIR" ]]; then return 0; fi
  safe="$(printf '%s' "$1" | tr -c "$GATE_STATE_LABEL_KEEP" "$GATE_STATE_LABEL_FILL")"
  if [[ -n "$safe" ]]; then echo "$GATE_STATE_DIR/$safe"; fi
}

# gate_state_reusable <state-file> <command line> — status 0 when resuming and that file
# records a PASS of exactly this command line. A failure, or a command that changed (a
# level gate's expected-red flags), is run again.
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

# gate_run_check <cmd...> — runs one check to its end: its output (stdout and stderr) in
# GATE_CHECK_OUTPUT, its exit status returned. The check runs as a background job the gate
# waits on, in a process group of its own, because bash runs a trap only once the
# foreground command has finished — a check run in the foreground would hold an interrupt
# for as long as it took — and because a group is what lets the trap stop the check's
# children with it. `set -m` around the launch is what makes the group (macOS has no
# setsid) and leaves the check's SIGINT at its default, which a plain `&` would not; the
# check keeps the gate's stdin. Beside it runs gate_orphan_guard, which stops the check if
# the gate is killed too hard to do it itself. With no temporary file to capture into, the
# check runs in the foreground as it used to, and an interrupt then waits for it.
gate_run_check() {
  local rc
  GATE_CHECK_OUTPUT=""
  GATE_OUTPUT_TMP="$(mktemp "${TMPDIR:-/tmp}/$GATE_OUTPUT_TMP_PATTERN" 2>/dev/null)" || GATE_OUTPUT_TMP=""
  if [[ -z "$GATE_OUTPUT_TMP" ]]; then
    GATE_CHECK_OUTPUT="$("$@" 2>&1)"
    return $?
  fi
  set -m
  "$@" > "$GATE_OUTPUT_TMP" 2>&1 &
  GATE_CHECK_PID=$!
  gate_orphan_guard "$GATE_CHECK_PID" "$GATE_OUTPUT_TMP" < /dev/null > /dev/null 2>&1 &
  GATE_GUARD_PID=$!
  set +m
  wait "$GATE_CHECK_PID" 2>/dev/null
  rc=$?
  GATE_CHECK_PID=""
  gate_end_guard
  GATE_CHECK_OUTPUT="$(cat "$GATE_OUTPUT_TMP")"
  rm -f "$GATE_OUTPUT_TMP"
  GATE_OUTPUT_TMP=""
  return "$rc"
}

# Run one check, append its command, exit code, and output tail to the report, and record
# it for a resumed run.
# _record <informational?> <label> <cmd...>
_record() {
  local informational="$1"; shift
  local label="$1"; shift
  local out rc state
  if [[ -n "$GATE_DEFERRED" && ",$GATE_DEFERRED," == *",$label,"* ]]; then
    check_count=$((check_count + 1))
    { echo "## $label"; echo "deferred: not owned by level ${LEVEL_LABEL:-final}; runs at a later gate"; echo ""; } >> "$REPORT"
    echo "=== gate: $label — DEFERRED (level $LEVEL_LABEL) ==="
    return 0
  fi
  state="$(gate_state_file "$label")"
  if gate_state_reusable "$state" "$*"; then
    check_count=$((check_count + 1))
    tail -n +"$((GATE_STATE_HEADER_LINES + 1))" "$state" >> "$REPORT"
    echo "  ok    $label (resumed: passed on this tree already)"
    return 0
  fi
  GATE_CHECK_LABEL="$label"
  GATE_CHECK_CMD="$*"
  gate_run_check "$@"
  rc=$?
  out="$GATE_CHECK_OUTPUT"
  GATE_CHECK_OUTPUT=""
  GATE_CHECK_LABEL=""
  GATE_CHECK_CMD=""
  check_count=$((check_count + 1))
  _section "$label" "$*" "$rc" "$out" >> "$REPORT"
  if [[ -n "$state" ]]; then
    GATE_STATE_TMP="$state$GATE_STATE_TMP_SUFFIX"
    if { echo "$GATE_STATE_RC_KEY$rc"; echo "$GATE_STATE_CMD_KEY$*"; _section "$label" "$*" "$rc" "$out"; } > "$GATE_STATE_TMP" 2>/dev/null; then
      mv "$GATE_STATE_TMP" "$state" 2>/dev/null
    else
      rm -f "$GATE_STATE_TMP"
    fi
    GATE_STATE_TMP=""
  fi
  if (( rc != 0 )); then
    if [[ "$informational" == "info" ]]; then
      echo "  note  $label (exit $rc, informational)"
    else
      any_failed=1
      echo "  FAIL  $label (exit $rc)"
    fi
  else
    echo "  ok    $label"
  fi
  return $rc
}

record() { _record blocking "$@"; }

# Recorded for the verify executor to compare against a baseline, but never
# counted toward the verdict — a check with a known standing backlog (e.g. a lint
# rule set this repo hasn't fully cleaned up) must not cry wolf every run, or the
# verdict line stops carrying information.
record_info() { _record info "$@"; }

# A check that could not run at all. Counted separately so the verdict can say so: a
# skipped suite is absent information, not a pass, and a verify executor reading this
# report must not infer green from a missing section.
record_skip() {            # record_skip <label> <reason>
  local label="$1" why="$2"
  check_count=$((check_count + 1))
  skip_count=$((skip_count + 1))
  { echo "## $label"; echo "SKIPPED: $why"; echo ""; } >> "$REPORT"
  echo "  SKIP  $label — $why"
}

# The tree every check below is recorded against: taken once, before the first check
gate_state_init

# ── REPO-SPECIFIC: the checks themselves ─────────────────────────────────────
# No server, no database, no ports: this repo is one pure-Python package plus a
# fixture generator, so the whole gate is install / lint / fixture / tests.

# The fixture bundle under fixtures/its-saxy/ is generated, not hand-written, and
# every filename in it is a sha256 of the generated bytes. It is therefore only
# trustworthy while `scripts/make_fixture_its_saxy.py` is deterministic. This check
# proves that two ways:
#   1. regenerate in place, then regenerate again into a temp directory and require
#      the two trees to be byte-identical (catches randomness/timestamps even before
#      the fixture is committed, which is the state during the batch that builds it);
#   2. require `git status --porcelain fixtures/` to be empty afterwards — i.e. the
#      committed fixture is exactly what the script produces today.
# The `?? fixtures/` line is filtered out of (2): a wholly-untracked fixtures/ means
# "not committed yet", which (1) already covers, whereas a modified tracked file
# shows up as ` M fixtures/...` and is a real failure.
fixture_idempotent() {
  local tmp dirty
  "${PY[@]}" scripts/make_fixture_its_saxy.py || return 1
  tmp="$(mktemp -d)" || return 1
  if ! "${PY[@]}" scripts/make_fixture_its_saxy.py "$tmp/its-saxy"; then
    rm -rf "$tmp"; return 1
  fi
  if ! diff -r "$tmp/its-saxy" "$REPO_DIR/fixtures/its-saxy"; then
    echo "regenerating the fixture twice produced different trees"
    rm -rf "$tmp"; return 1
  fi
  rm -rf "$tmp"
  dirty="$(git status --porcelain fixtures/ | grep -v '^?? fixtures/$' || true)"
  if [[ -n "$dirty" ]]; then
    echo "fixtures/ changed when the generator was re-run:"
    echo "$dirty"
    return 1
  fi
  return 0
}

# The fixture ships to consumers only via the built wheel (WP1-WP3 all install
# mediacore non-editable, from a git tag). `[tool.hatch.build.targets.wheel.force-include]`
# maps fixtures/ to mediacore/_fixtures/ in pyproject.toml, but nothing exercises that
# path in the test suite — an editable install never goes through it. This builds a
# real wheel with `pip wheel` (no extra dependency: hatchling is already pulled into an
# isolated build env by pip, same as the "install" step above) and asserts the fixture's
# release.json landed where `its_saxy_bundle()`'s installed-wheel fallback expects it.
wheel_contains_fixture() {
  local tmp whl target
  tmp="$(mktemp -d)" || return 1
  if ! "${PY[@]}" -m pip wheel . -w "$tmp" --no-deps -q --disable-pip-version-check; then
    rm -rf "$tmp"; return 1
  fi
  whl="$(ls "$tmp"/*.whl 2>/dev/null | head -n1)"
  if [[ -z "$whl" ]]; then
    echo "pip wheel produced no .whl file"
    rm -rf "$tmp"; return 1
  fi
  target="mediacore/_fixtures/its-saxy/release.json"
  if ! "${PY[@]}" -c "
import sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as zf:
    names = set(zf.namelist())
sys.exit(0 if sys.argv[2] in names else 1)
" "$whl" "$target"; then
    echo "wheel $whl is missing $target"
    rm -rf "$tmp"; return 1
  fi
  rm -rf "$tmp"
  return 0
}

echo "=== gate: installing ==="
record "install" "${INSTALL[@]}" || {
  { echo "# VERDICT"
    echo "ENVIRONMENT UNUSABLE — install failed."; } >> "$REPORT"
  echo "=== gate: aborted — install failed ==="
  exit 1
}

record "lint" "${PY[@]}" -m ruff check src tests

# Runs before "tests" so tests/test_fixture.py reads a freshly generated bundle.
record "fixture idempotent" fixture_idempotent

# Runs after "fixture idempotent" so the wheel is built from the freshly regenerated
# fixtures/ tree.
record "wheel contains fixture" wheel_contains_fixture

# Expected-red globs from the level sentinel become --ignore-glob flags, so a level is
# judged only on what it owns. Pass them through verbatim: pytest matches a glob
# containing a separator against the path *relative to the rootdir*, so
# "tests/test_fixture.py" is the form that works and "*/tests/test_fixture.py" — the
# shape an absolute-path match would need — silently matches nothing (measured on
# pytest 9.1). Sentinels in this repo therefore write repo-relative globs.
IGNORES=()
for glob in $GATE_EXPECTED_RED; do IGNORES+=("--ignore-glob=$glob"); done
record "tests" "${PY[@]}" -m pytest -q ${IGNORES[@]+"${IGNORES[@]}"}
# ──────────────────────────────────────────────────────────────────────────────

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

# From here the report is complete: an interrupt no longer rewrites its verdict
GATE_VERDICT_WRITTEN=1
{
  echo "# VERDICT"
  echo "$overall_note"
} >> "$REPORT"

if [[ -n "$LEVEL_LABEL" ]]; then
  cp "$REPORT" "${REPORT%.txt}.$LEVEL_LABEL.txt"
fi

echo "=== gate: done — $overall_note ==="
echo "=== gate: report at plans/gate-report.txt ==="
exit 0
