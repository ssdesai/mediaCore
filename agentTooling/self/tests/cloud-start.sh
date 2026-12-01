#!/usr/bin/env bash
set -uo pipefail

# Self-test for feature-start.sh under the cloud profile — the container is the worktree
# (self/DESIGN-2026-10-05-cloud-execution.md §2), the router is derived from the launch
# branch (§3), and a coordinator's window opens at its own first instant
# (self/features/execution-profiles/README.md, "Rulings taken before the build"). Run by
# self/gate.sh, or by hand: bash self/tests/cloud-start.sh
#
# Each scenario is a fresh "container": a throwaway agentTooling checkout that is a real
# git repo with a bare origin beside it, carrying the real feature-start.sh,
# plan-runner-roots.sh, env-profile.sh, self/open-session.sh and analysis/*.py, a stub
# hook and a stub gate. The profile is forced with AGENTTOOLING_PROFILE and
# CLAUDE_CODE_REMOTE is cleared, so the result is the same on a laptop and in a container.
#
# Asserts, in order:
#   B1. on the base with no --branch the start refuses, naming --branch, and creates
#       nothing: no branch, no feature directory, no commit; the refusal names the
#       conventional branch, `--branch claude/<slug>`;
#   B2. the same on a detached HEAD, which the refusal calls that and not "the base";
#   A1. on an assigned branch (`claude/…`, at origin/main) the start uses the primary
#       itself — no .worktrees/ — stays on that branch, prints the `profile` line naming
#       AGENTTOOLING_PROFILE, runs the hook in the primary, commits `S: start` there, and
#       writes branches [that branch], profile "cloud", the session pinned in `sessions`
#       (self/features/start-light-path, item 1: its transcript begins in this checkout) and
#       NO routing record: the session that ran it is the coordinator;
#       It prints no coordinator advisory (A1j): the session works in this checkout;
#   A2. the window opens at that session's first transcript instant EXACTLY, its
#       millisecond fraction kept — before the start ran (the #82 ruling,
#       self/features/session-start-precision: truncated to the millisecond, where it was
#       floored to the second and so earlier than the session);
#   A3. a capture then selects that coordinator by branch, with no set-window-from;
#   A4. report.py shows the profile;
#   A5. a coordinator whose transcript cannot be read gets the clock, with one warning
#       naming set-window-from;
#   A6. the remedy that warning names works (#82): once that coordinator's transcript is
#       there — its first line two hours before the clock-stamped `from`, with a `.500`
#       fraction — `set-window-from "$(manifest.py session-start <id>)" --session <id>`
#       exits 0 and moves `from` to exactly that instant, and a capture then selects the
#       session by branch;
#   G1-G5. the fence's `gate` key (design §7): "green" when the start's gate ran green, and
#       report.py shows it; "skipped" under --no-gate and when the repo has no gate script;
#       and the start hands its gate GATE_RESUME=1 (design §8);
#   G6. (self/features/start-light-path, item 7) the start prints the gate's own lines as
#       they come — each check's `run` and `ok` line behind `  gate      +MM:SS` — and the
#       gate's total time on its `all checks passed` line;
#   S1. a second start in the same container is refused, naming the feature already
#       there, with nothing new written;
#   S2. a manifest naming the branch makes a start refuse even when it is already on
#       origin/main (one session, one branch, one feature): the refusal names the
#       feature, nothing is written, and started_features_on names it too;
#   R1. a branch carrying a commit not on origin/main is refused, the commit still there;
#   R2. a dirty tree is refused, the file still there;
#   R3. a refused start (the hook fails) leaves the branch and a lock; a hand fix in the
#       tree survives the re-run, which resumes at the hook, commits `S: start`, and does
#       not sweep the fix into that commit;
#   R4. a resumed --method hand start keeps a review brief the earlier start left and the
#       coordinator extended, byte for byte, its review line saying "kept from the
#       earlier start";
#   N1. --branch from the base: the start checks out that new branch off origin/main, and
#       the session — launched on main — is still the feature's coordinator
#       (self/features/cloud-branch-window-from): no routing record, pinned by the start
#       itself and no advice to pin, `from` at its first instant though that line is on
#       main, and a capture selects it by that pin and bills it whole, nothing unclaimed;
#   N2. ... and a refused --branch start re-run from the branch it made is still the
#       coordinator, from its first instant;
#   N3. an existing branch that is not checked out is refused as --branch;
#   N4. --branch from a detached HEAD (gitBranch "HEAD"): the coordinator, as N1;
#   H1. (self/features/start-light-path, item 1) --branch from a detached HEAD whose
#       transcript carries "HEAD" on EVERY line: the start pins the session, the capture
#       selects it by that pin, and report.json prices the implementer with no hand pin;
#       unpinned, the same capture claims nothing (the control);
#   U1. a branch strictly behind origin/main with no commits of its own is fast-forwarded,
#       the run exits 3 with the rerun command and starts nothing; the rerun starts;
#   O1. --open under the cloud runs open-session.sh, which says the session is already in
#       the checkout and runs no osascript;
#   P1. the local profile is unchanged by all this: a .worktrees/<slug> worktree on branch
#       <slug>, profile "local" in the fence and on the `profile` line, gate "skipped"
#       under --no-gate; and --branch under local is refused; and nothing is pushed (P1e);
#   A1i. (self/features/cloud-checkpoint-push) the cloud start pushes its branch to origin:
#       origin's copy is the local HEAD, the start commit, and a `  push` line says so.
#   W1. (self/features/coordinator-cost-records) a start whose session's transcript was
#       launched in a directory that is no checkout — a delegate starting a feature for a
#       wave coordinator — exits 0 with two `warn` lines: one naming `--coordinator
#       --session <id>`, one saying that directory is in no git checkout; and (W1d) it is
#       NOT pinned — one owner per session.
#   BL. (self/features/start-light-path, item 5) `--backlog` from a detached HEAD cuts the
#       branch off origin/main and writes nothing else — no feature directory, commit, lock or
#       gate run — and names its close; it refuses a record-writing flag, naming it, and on
#       the base with no --branch refuses as a start does. `feature-close.sh --backlog`
#       refuses a diff touching any file but self/BACKLOG.md, naming it and the ordinary
#       start, and a dirty tree, pushing nothing; on a backlog-only diff it pushes the branch
#       and opens the PR into main through the real self/pr.sh, with no review, capture or
#       merge request. From that accepted state, each refused with no forge call (round 2):
#       BL2e a file named `self/BACKLOG.md` + newline, BL2f a name joining two backlog
#       paths with a newline, BL2g an executable BACKLOG, BL2h a deleted one, BL2i a slug with
#       a feature record, BL2j the close on main, and BL2k a hand-moved origin/main with the
#       fetch refspec removed, masking an unreviewed commit;
#   H1e. `coordinator_check.py --pinnable` takes the real session id and refuses a glob or a
#       path that would find the same transcript (security audit 01, q15/q16).
#
# No model, no network. $HOME is a scratch directory for every start and capture, so no
# test reads the machine's own ~/.claude.

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/cloud-start.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
TMP="$(cd "$TMP" && pwd -P)"
source "$HERE/self/tests/fixtures/transcripts/build-transcript.sh"
export RATES_LIVE_LOOKUP=off  # pricing.py never fetches LiteLLM here (self/tests/README.md)

BASE="main"
WORKTREES_DIR=".worktrees"
MODEL="claude-sonnet-5"
LOCK_NAME="feature-start.lock"
UPDATED_RC=3
# The conventional cloud branch prefix the B refusals name (feature-start.sh's
# CLOUD_BRANCH_PREFIX).
CLOUD_BRANCH_PREFIX="claude/"
# How far before the start the coordinator's transcript begins, and the sub-second part
# its first instant carries, which the window's `from` must keep (the #82 ruling).
COORDINATOR_HEAD_SECONDS=7200
FIRST_INSTANT_FRACTION=".500"

# Where container <name> keeps its bare origin: $ORIGIN_OF/<name>/origin.git
ORIGIN_OF="$TMP"

FAKE_HOME="$TMP/home"
mkdir -p "$FAKE_HOME/.claude/projects" "$TMP/bin"
# Stub osascript: records that it ran. Under the cloud profile nothing may call it.
OSASCRIPT_OUT="$TMP/osascript-called"
cat > "$TMP/bin/osascript" <<STUB
#!/usr/bin/env bash
touch "$OSASCRIPT_OUT"
STUB
chmod +x "$TMP/bin/osascript"
export PATH="$TMP/bin:$PATH"
export HOOK_CWD_OUT="$TMP/hook-cwd"
export GATE_RESUME_OUT="$TMP/gate-resume"
unset CLAUDE_CODE_SESSION_ID GATE_RESUME

fails=0
ok()   { echo "  ok    $1"; }
fail() { echo "  FAIL  $1"; fails=$((fails + 1)); }
check() { if eval "$2"; then ok "$1"; else fail "$1"; fi; }

fence() {
  python3 -c "import json,re,sys; t=open(sys.argv[1]).read(); m=re.findall(r'\`\`\`json\n(.*?)\n\`\`\`', t, re.S); d=json.loads(m[-1]); print(eval(sys.argv[2]))" "$1" "$2" 2>/dev/null
}
pj() { python3 -c "import json,sys; d=json.load(open(sys.argv[1])); print(eval(sys.argv[2]))" "$1" "$2" 2>/dev/null; }
project_dir() { echo "$FAKE_HOME/.claude/projects/$(echo "$1" | tr '/.' '--')"; }
iso_ago() { python3 -c "import sys,datetime as t; print((t.datetime.now(t.timezone.utc)-t.timedelta(seconds=int(sys.argv[1]))).strftime('%Y-%m-%dT%H:%M:%S'))" "$1"; }

# container <name> — a fresh checkout at $TMP/<name>/agentTooling on main, its bare origin
# beside it. Prints the checkout's path.
container() {
  local root="$TMP/$1" at origin f
  at="$root/agentTooling"; origin="$root/origin.git"
  mkdir -p "$at/analysis" "$at/self/features" "$at/templates/plans/features"
  mkdir -p "$at/hooks" && cp "$HERE/hooks/shared_rules.py" "$at/hooks/"  # roots.py imports it
  # the role reader refuses a copy without its two modules (hook-silent-allow-sweep, item 7)
  for f in feature-start.sh plan-runner-roots.sh env-profile.sh hooks/orchestrator_role.py hooks/shared_rules.py; do
    cp "$HERE/$f" "$at/$f" 2>/dev/null || true
  done
  # The detector env-profile.sh asks, where it looks for it
  mkdir -p "$at/hooks"
  cp "$HERE/hooks/env_profile.py" "$at/hooks/env_profile.py" 2>/dev/null || true
  for f in pricing.py litellm_prices.py rates_history.json roots.py transcript.py capture_planning.py report.py manifest.py routing.py recover_attempts.py coordinator_check.py; do
    cp "$HERE/analysis/$f" "$at/analysis/$f" 2>/dev/null || true
  done
  # capture_planning.py reads the brief header from ../hooks/brief_header.py (README.md).
  mkdir -p "$at/hooks" && cp "$HERE/hooks/brief_header.py" "$at/hooks/brief_header.py"
  cp "$HERE/templates/plans/features/TEMPLATE.md" "$at/templates/plans/features/TEMPLATE.md" 2>/dev/null || true
  cp "$HERE/self/open-session.sh" "$at/self/open-session.sh" 2>/dev/null || true
  printf '#!/usr/bin/env bash\npwd > "${HOOK_CWD_OUT:?}"\nexit "${HOOK_STUB_RC:-0}"\n' > "$at/self/worktree-setup.sh"
  # The stub gate also records the GATE_RESUME it was handed (design §8: the start sets it),
  # and prints one check's lines the way self/gate.sh does, which the start must show (G6).
  printf '#!/usr/bin/env bash\nH="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"\necho "  run   stub check"\n{ echo "# VERDICT"; echo "all checks passed"; } > "$H/self/gate-report.txt"\necho "${GATE_RESUME:-unset}" > "${GATE_RESUME_OUT:?}"\necho "  ok    stub check (0s)"\n' > "$at/self/gate.sh"
  # No .claude/ at all: the checkout's policy is tracked (self-cloud-bootstrap), so a
  # --self start generates nothing and needs no generator in this fixture.
  printf 'self/gate-report*.txt\n' > "$at/.gitignore"
  chmod +x "$at"/*.sh "$at/self/"*.sh 2>/dev/null || true
  git init -q "$at"
  git -C "$at" symbolic-ref HEAD "refs/heads/$BASE"
  git -C "$at" config user.email test@example.invalid
  git -C "$at" config user.name "cloud start test"
  git -C "$at" add -A
  git -C "$at" commit -q -m init
  git init -q --bare "$origin"
  git -C "$origin" symbolic-ref HEAD "refs/heads/$BASE"
  git -C "$at" remote add origin "$origin"
  git -C "$at" push -q -u origin "$BASE" 2>/dev/null
  echo "$at"
}
# assigned <checkout> <branch> — the container's session branch, cut at origin/main, as a
# cloud session finds itself on before any start.
assigned() { git -C "$1" checkout -q -b "$2" "origin/$BASE"; }
# transcript <checkout> <session> <branch> — a coordinator's transcript, launched in the
# checkout on that branch, its first line COORDINATOR_HEAD_SECONDS before now.
transcript() {
  local dir first
  dir="$(project_dir "$1")"; mkdir -p "$dir"
  first="$(iso_ago "$COORDINATOR_HEAD_SECONDS")"
  FIRST_INSTANT="$first$FIRST_INSTANT_FRACTION""Z"
  session_line "$2" "$1" "$3" "msg-$2-1" "$MODEL" "$FIRST_INSTANT" 100 3000 0 0 0 > "$dir/$2.jsonl"
  session_line "$2" "$1" "$3" "msg-$2-2" "$MODEL" "$(iso_ago 60).000Z" 100 3000 0 0 0 >> "$dir/$2.jsonl"
}
# moved_transcript <checkout> <session> <launch-branch> <feature-branch> — a session
# launched on <launch-branch> (the base, or "HEAD" when detached) that ran the start with
# --branch: its first line, COORDINATOR_HEAD_SECONDS before now, carries the launch
# branch, and its later line the feature's.
moved_transcript() {
  local dir first
  dir="$(project_dir "$1")"; mkdir -p "$dir"
  first="$(iso_ago "$COORDINATOR_HEAD_SECONDS")"
  FIRST_INSTANT="$first$FIRST_INSTANT_FRACTION""Z"
  session_line "$2" "$1" "$3" "msg-$2-1" "$MODEL" "$FIRST_INSTANT" 100 3000 0 0 0 > "$dir/$2.jsonl"
  session_line "$2" "$1" "$4" "msg-$2-2" "$MODEL" "$(iso_ago 60).000Z" 100 3000 0 0 0 >> "$dir/$2.jsonl"
}
# cstart <checkout> [session-id] -- <args> — that checkout's start under the cloud profile.
cstart() {
  local at="$1" sid="$2"; shift 2
  if [[ -n "$sid" ]]; then
    ( cd "$TMP" && env -u CLAUDE_CODE_REMOTE HOME="$FAKE_HOME" AGENTTOOLING_PROFILE=cloud CLAUDE_CODE_SESSION_ID="$sid" "$at/feature-start.sh" --self "$@" 2>&1 )
  else
    ( cd "$TMP" && env -u CLAUDE_CODE_REMOTE -u CLAUDE_CODE_SESSION_ID HOME="$FAKE_HOME" AGENTTOOLING_PROFILE=cloud "$at/feature-start.sh" --self "$@" 2>&1 )
  fi
}
heads() { git -C "$1" for-each-ref --format='%(refname)' refs/heads | sort | tr '\n' ' '; }

echo "cloud-start"

# ── B1. on the base, no --branch ──────────────────────────────────────────────
AT="$(container b1)"
heads_before="$(heads "$AT")"; head_before="$(git -C "$AT" rev-parse HEAD)"
out="$(cstart "$AT" "" cs-base --no-gate)"; rc=$?
check "B1a. on $BASE with no --branch the start refuses (got $rc)" '[[ $rc -eq 1 ]] && grep -q "refused" <<<"$out"'
check "B1b. ... naming the --branch flag" 'grep -qF -- "--branch" <<<"$out"'
check "B1c. ... and creates nothing: no branch, no feature directory, no commit" \
  '[[ "$(heads "$AT")" == "$heads_before" && "$(git -C "$AT" rev-parse HEAD)" == "$head_before" && ! -e "$AT/self/features/cs-base" ]]'
check "B1d. ... naming the conventional branch, --branch ${CLOUD_BRANCH_PREFIX}cs-base" 'grep -qF -- "--branch ${CLOUD_BRANCH_PREFIX}cs-base" <<<"$out"'

# ── B2. on a detached HEAD, no --branch ───────────────────────────────────────
AT="$(container b2)"
git -C "$AT" checkout -q --detach "origin/$BASE"
heads_before="$(heads "$AT")"; head_before="$(git -C "$AT" rev-parse HEAD)"
out="$(cstart "$AT" "" cs-det --no-gate)"; rc=$?
check "B2a. on a detached HEAD with no --branch the start refuses, saying so (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -qF "a detached HEAD" <<<"$out" && ! grep -qF "the base" <<<"$out"'
check "B2b. ... naming the conventional branch, --branch ${CLOUD_BRANCH_PREFIX}cs-det" 'grep -qF -- "--branch ${CLOUD_BRANCH_PREFIX}cs-det" <<<"$out"'
check "B2c. ... and creates nothing: no branch, no feature directory, no commit" \
  '[[ "$(heads "$AT")" == "$heads_before" && "$(git -C "$AT" rev-parse HEAD)" == "$head_before" && ! -e "$AT/self/features/cs-det" ]]'

# ── A. a start on the assigned branch: the session is the coordinator ─────────
AT="$(container a1)"
BR="claude/cs-one-x1"
SID="c0c0c0c0-0000-0000-0000-000000000001"
assigned "$AT" "$BR"
transcript "$AT" "$SID" "$BR"
FD="$AT/self/features/cs-one"
out="$(cstart "$AT" "$SID" cs-one --method direct)"; rc=$?
check "A1a. the start on $BR exits 0 (got $rc)" '[[ $rc -eq 0 ]]'
check "A1b. it prints the profile line naming the variable that decided it" \
  'grep -qE "^  profile +cloud \(AGENTTOOLING_PROFILE=cloud\)" <<<"$out"'
check "A1c. the primary itself is the checkout: no $WORKTREES_DIR/, still on $BR" \
  '[[ ! -e "$AT/$WORKTREES_DIR" && "$(git -C "$AT" branch --show-current)" == "$BR" ]]'
check "A1d. the hook ran in the primary" '[[ "$(cat "$HOOK_CWD_OUT" 2>/dev/null)" == "$AT" ]]'
check "A1e. 'cs-one: start' is committed on $BR, directly on origin/$BASE" \
  '[[ "$(git -C "$AT" log -1 --format=%s)" == "cs-one: start" && "$(git -C "$AT" rev-parse HEAD~1)" == "$(git -C "$AT" rev-parse "origin/$BASE")" ]]'
check "A1f. the fence names branches [$BR], base $BASE and profile cloud" \
  '[[ "$(fence "$FD/README.md" "\",\".join(d[\"branches\"])")" == "$BR" && "$(fence "$FD/README.md" "d[\"base\"]")" == "$BASE" && "$(fence "$FD/README.md" "d[\"profile\"]")" == cloud ]]'
check "A1g. pinned in sessions, and no routing record: launched on the feature's branch in this checkout, it is the coordinator" \
  '[[ "$(fence "$FD/README.md" "\",\".join(d[\"sessions\"])")" == "$SID" && ! -e "$FD/routing.json" ]] && grep -qi "coordinator" <<<"$out"'
check "A1h. no start lock is left behind" '[[ ! -e "$AT/.git/$LOCK_NAME" ]]'
# self/features/cloud-checkpoint-push: the start commit is a checkpoint, pushed in the cloud
check "A1i. the start pushed $BR: origin's copy is the local HEAD, the 'cs-one: start' commit, and the output says so" \
  '[[ "$(git -C "$ORIGIN_OF/a1/origin.git" rev-parse "refs/heads/$BR" 2>/dev/null)" == "$(git -C "$AT" rev-parse HEAD)" ]] && grep -qE "^  push +$BR -> origin" <<<"$out"'
# A2 expected the floor to the whole second until #82: the floor is earlier than the session,
# so set-window-from refused it. The ruling (self/features/session-start-precision) is the
# instant itself, truncated to the millisecond — which for this transcript is exact.
check "A2. session_window.from is the coordinator's first instant, exactly ($FIRST_INSTANT; got $(fence "$FD/README.md" "d[\"session_window\"][\"from\"]"))" \
  '[[ "$(fence "$FD/README.md" "d[\"session_window\"][\"from\"]")" == "$FIRST_INSTANT" ]]'
check "A1j. no coordinator advisory: the session works in this checkout" \
  '! grep -qF -- "--coordinator --session" <<<"$out"'
outc="$(cd "$TMP" && HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self cs-one 2>&1)"; rcc=$?
check "A3a. a capture of cs-one exits 0 (got $rcc)" '[[ $rcc -eq 0 && -f "$FD/planning.json" ]]'
check "A3b. ... and selects the coordinator by the start's pin, with no set-window-from" \
  '[[ "$(pj "$FD/planning.json" "\",\".join(s.get(\"selected_by\", \"\") for s in d[\"sessions\"] if s[\"session_id\"] == \"$SID\")")" == pinned ]]'
outr="$(cd "$TMP" && HOME="$FAKE_HOME" python3 "$AT/analysis/report.py" --self cs-one 2>&1)"
check "A4. report.py shows the profile" 'grep -q "^Profile: cloud" "$FD/report.md" && [[ "$(pj "$FD/report.json" "d[\"profile\"]")" == cloud ]]'
# ── G. the `gate` key (design §7) and GATE_RESUME (design §8) ────────────────────
check "G1. a start whose gate ran green records gate \"green\" in the fence" \
  '[[ "$(fence "$FD/README.md" "d[\"gate\"]")" == green ]]'
check "G2. ... and ran that gate with GATE_RESUME=1 (got $(cat "$GATE_RESUME_OUT" 2>/dev/null))" \
  '[[ "$(cat "$GATE_RESUME_OUT" 2>/dev/null)" == 1 ]]'
check "G3. report.py shows the gate beside the profile" \
  'grep -q "^Gate: green" "$FD/report.md" && [[ "$(pj "$FD/report.json" "d[\"gate\"]")" == green ]]'
# self/features/start-light-path, item 7: the gate's lines are no longer thrown away — each is
# printed as it comes, behind the gate label and the time since the gate began.
check "G6. the start's output names the gate's checks while it runs, with the elapsed time" \
  'grep -qE "^  gate +\+00:0[0-9]  run   stub check$" <<<"$out" && grep -qE "^  gate +\+00:0[0-9]  ok    stub check \(0s\)$" <<<"$out" && grep -qE "^  gate +all checks passed in 0m[0-9]+s$" <<<"$out"'

AT="$(container a5)"
BR="claude/cs-clock-x5"
CLOCK_SID="c0c0c0c0-0000-0000-0000-00000000000f"
assigned "$AT" "$BR"
before="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
out="$(cstart "$AT" "$CLOCK_SID" cs-clock --no-gate)"; rc=$?
from="$(fence "$AT/self/features/cs-clock/README.md" "d[\"session_window\"][\"from\"]")"
check "A5a. a coordinator with no readable transcript still starts (got $rc)" '[[ $rc -eq 0 ]]'
check "A5b. ... its from is the clock ($from >= $before)" '[[ -n "$from" && ! "$from" < "$before" ]]'
check "A5c. ... with exactly one warning naming set-window-from" \
  '[[ "$(grep -c "^  warn" <<<"$out")" == 1 ]] && grep "^  warn" <<<"$out" | grep >/dev/null -F "set-window-from"'
check "G4. a start under --no-gate records gate \"skipped\"" \
  '[[ "$(fence "$AT/self/features/cs-clock/README.md" "d[\"gate\"]")" == skipped ]]'

# A6 (#82): the remedy A5c's warning names. The transcript the start could not read is now
# there, its first line hours before the clock-stamped `from`, with a sub-second fraction:
# the refusal path set-window-from took on main, where session-start printed the floor —
# earlier than the session's first line — and the refusal turned it away.
transcript "$AT" "$CLOCK_SID" "$BR"
start_out="$(cd "$TMP" && HOME="$FAKE_HOME" python3 "$AT/analysis/manifest.py" --self cs-clock session-start "$CLOCK_SID" 2>&1)"
out6="$(cd "$TMP" && HOME="$FAKE_HOME" python3 "$AT/analysis/manifest.py" --self cs-clock set-window-from "$start_out" --session "$CLOCK_SID" 2>&1)"; rc6=$?
from6="$(fence "$AT/self/features/cs-clock/README.md" "d[\"session_window\"][\"from\"]")"
check "A6a. set-window-from given session-start's output ($start_out) exits 0 (got $rc6: $out6)" '[[ $rc6 -eq 0 ]]'
check "A6b. ... and moves from back to the session's first instant exactly ($FIRST_INSTANT; got $from6)" \
  '[[ "$from6" == "$FIRST_INSTANT" ]]'
outc6="$(cd "$TMP" && HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self cs-clock 2>&1)"; rcc6=$?
check "A6c. a capture of cs-clock then selects that session by branch (got $rcc6)" \
  '[[ $rcc6 -eq 0 && "$(pj "$AT/self/features/cs-clock/planning.json" "\",\".join(s.get(\"selected_by\", \"\") for s in d[\"sessions\"] if s[\"session_id\"] == \"$CLOCK_SID\")")" == branch ]]'

# A repo with no gate script ran no gate either: the start says so and records skipped,
# never green — a feature started on an unverified base says so in its record.
AT="$(container g5)"
git -C "$AT" rm -q self/gate.sh
git -C "$AT" commit -q -m "no gate"
git -C "$AT" push -q origin "$BASE" 2>/dev/null
assigned "$AT" "claude/cs-nogate-g5"
out="$(cstart "$AT" "" cs-nogate)"; rc=$?
check "G5. a start with no gate script records gate \"skipped\" (got $rc)" \
  '[[ $rc -eq 0 && "$(fence "$AT/self/features/cs-nogate/README.md" "d[\"gate\"]")" == skipped ]]'

# ── S1. a second feature in the same container ───────────────────────────────
AT="$TMP/a1/agentTooling"
heads_before="$(heads "$AT")"; head_before="$(git -C "$AT" rev-parse HEAD)"
out="$(cstart "$AT" "" cs-two --no-gate)"; rc=$?
check "S1a. a second start on a branch that carries cs-one is refused (got $rc)" '[[ $rc -eq 1 ]]'
check "S1b. ... naming cs-one" 'grep -qF "cs-one" <<<"$out"'
check "S1c. ... writing nothing" \
  '[[ "$(heads "$AT")" == "$heads_before" && "$(git -C "$AT" rev-parse HEAD)" == "$head_before" && ! -e "$AT/self/features/cs-two" ]]'

# ── S2. a manifest naming the branch makes a start refuse, merged or not ─────
# One session holds one branch holds one feature: a manifest already on origin/main that
# names the assigned branch is that branch's feature, and a second is a new session.
AT="$(container s2)"
BR="claude/cs-reuse"
mkdir -p "$AT/self/features/cs-merged"
printf '# cs-merged\n\nMerged.\n\n```json\n{"slug": "cs-merged", "branches": ["%s"], "session_window": {"from": "2026-01-01T00:00:00Z", "to": "2026-01-01T01:00:00Z"}}\n```\n' "$BR" \
  > "$AT/self/features/cs-merged/README.md"
git -C "$AT" add -A
git -C "$AT" commit -q -m "cs-merged (#1)"
git -C "$AT" push -q origin "$BASE" 2>/dev/null
assigned "$AT" "$BR"
head_before="$(git -C "$AT" rev-parse HEAD)"
out="$(cstart "$AT" "" cs-again --no-gate)"; rc=$?
check "S2a. a start on a branch a merged manifest names is refused (got $rc)" '[[ $rc -eq 1 ]]'
check "S2b. ... naming cs-merged and writing nothing" \
  'grep -qF "cs-merged" <<<"$out" && [[ ! -e "$AT/self/features/cs-again" && "$(git -C "$AT" rev-parse HEAD)" == "$head_before" ]]'
check "S2c. ... and started_features_on names the merged feature" \
  '[[ "$(cd "$AT" && SELF_MODE=1 bash -c "source ./plan-runner-roots.sh >/dev/null 2>&1; started_features_on \"$AT\" self/features \"$BR\"")" == "cs-merged" ]]'

# ── R. somebody's work is refused ─────────────────────────────────────────────
AT="$(container r1)"
assigned "$AT" "claude/cs-foreign"
echo "somebody's work" > "$AT/work.txt"
git -C "$AT" add work.txt
git -C "$AT" commit -q -m "somebody's commit"
work_sha="$(git -C "$AT" rev-parse HEAD)"
out="$(cstart "$AT" "" cs-foreign --no-gate)"; rc=$?
check "R1a. a branch with a commit not on origin/$BASE is refused (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -qF "origin/$BASE" <<<"$out"'
check "R1b. ... the commit still there and nothing started" \
  '[[ "$(git -C "$AT" rev-parse HEAD)" == "$work_sha" && ! -e "$AT/self/features/cs-foreign" ]]'

AT="$(container r2)"
assigned "$AT" "claude/cs-dirty"
echo "uncommitted" > "$AT/dirty.txt"
out="$(cstart "$AT" "" cs-dirty --no-gate)"; rc=$?
check "R2a. a dirty tree is refused (got $rc)" '[[ $rc -eq 1 ]] && grep -qF "dirty.txt" <<<"$out"'
check "R2b. ... the file still there and nothing started" \
  '[[ -f "$AT/dirty.txt" && ! -e "$AT/self/features/cs-dirty" && "$(git -C "$AT" rev-parse HEAD)" == "$(git -C "$AT" rev-parse "origin/$BASE")" ]]'

AT="$(container r3)"
assigned "$AT" "claude/cs-resume"
out="$(HOOK_STUB_RC=1 cstart "$AT" "" cs-resume --no-gate)"; rc=$?
check "R3a. a start whose hook fails is refused (got $rc)" '[[ $rc -eq 1 ]]'
check "R3b. ... leaving the branch checked out and a lock recording the refusal" \
  '[[ "$(git -C "$AT" branch --show-current)" == claude/cs-resume ]] && grep -q "^refused=" "$AT/.git/$LOCK_NAME" 2>/dev/null'
echo "the hand fix" > "$AT/hand-fix.txt"
out="$(cstart "$AT" "" cs-resume --no-gate)"; rc=$?
check "R3c. the re-run, with a hand fix in the tree, resumes and starts (got $rc)" \
  '[[ $rc -eq 0 && "$(git -C "$AT" log -1 --format=%s)" == "cs-resume: start" ]] && grep -qi "resum" <<<"$out"'
check "R3d. ... the hand fix survives, uncommitted, outside the start commit" \
  '[[ "$(cat "$AT/hand-fix.txt" 2>/dev/null)" == "the hand fix" ]] && ! git -C "$AT" show --name-only --format= HEAD | grep >/dev/null -F "hand-fix.txt"'
check "R3e. ... and the lock is gone" '[[ ! -e "$AT/.git/$LOCK_NAME" ]]'

# A resumed hand start keeps a review brief the earlier one left, which the coordinator
# has since extended, byte for byte (self/features/hand-start-friction). The brief is
# planted after the refusal, standing for an earlier start that got that far.
AT="$(container r4)"
assigned "$AT" "claude/cs-hand"
HOOK_STUB_RC=1 cstart "$AT" "" cs-hand --method hand --no-gate >/dev/null
R4_BRIEF="$AT/self/features/cs-hand/review/incomplete/01-review-opus.md"
mkdir -p "$(dirname "$R4_BRIEF")"
printf '# 01 — review: cs-hand\n\nA hand brief, extended.\n\n- the feature'"'"'s own contract\n' > "$R4_BRIEF"
cp "$R4_BRIEF" "$TMP/r4-brief"
out="$(cstart "$AT" "" cs-hand --method hand --no-gate)"; rc=$?
check "R4a. a resumed hand start keeps the earlier brief byte for byte (got $rc)" \
  '[[ $rc -eq 0 ]] && cmp -s "$R4_BRIEF" "$TMP/r4-brief"'
check "R4b. ... and its review line says it was kept" \
  'grep -qF "01-review-opus.md  (kept from the earlier start)" <<<"$out"'

# ── N. --branch from the base: still the coordinator ──────────────────────────
# self/features/cloud-branch-window-from: a container holds one feature, so the session
# that runs the start there is that feature's coordinator whatever it was launched on.
# Its transcript opens on the base (or a detached HEAD, "HEAD") and moves to the branch the
# start cut; the capture must bill it whole, the stretch before the branch included, with
# no pin and no set-window-from.
AT="$(container n1)"
RSID="d0d0d0d0-0000-0000-0000-000000000001"
NBR="claude/cs-named-n1"
moved_transcript "$AT" "$RSID" "$BASE" "$NBR"
out="$(cstart "$AT" "$RSID" cs-named --branch "$NBR" --no-gate)"; rc=$?
NFD="$AT/self/features/cs-named"
check "N1a. --branch from $BASE starts, on the new branch off origin/$BASE (got $rc)" \
  '[[ $rc -eq 0 && "$(git -C "$AT" branch --show-current)" == "$NBR" && "$(git -C "$AT" rev-parse HEAD~1)" == "$(git -C "$AT" rev-parse "origin/$BASE")" ]]'
check "N1b. ... branches [$NBR] in the fence" \
  '[[ "$(fence "$NFD/README.md" "d[\"branches\"][0]")" == "$NBR" ]]'
check "N1c. ... and the session, launched on $BASE, is the coordinator: no routing record, pinned by the start itself, no advice to pin" \
  '[[ ! -e "$NFD/routing.json" && "$(fence "$NFD/README.md" "\",\".join(d[\"sessions\"])")" == "$RSID" ]] && grep -qi "coordinator" <<<"$out" && ! grep -qF "pin-session" <<<"$out"'
check "N1d. ... its window opens at its first instant, on $BASE before the branch existed ($FIRST_INSTANT; got $(fence "$NFD/README.md" "d[\"session_window\"][\"from\"]"))" \
  '[[ "$(fence "$NFD/README.md" "d[\"session_window\"][\"from\"]")" == "$FIRST_INSTANT" ]]'
outc="$(cd "$TMP" && HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self cs-named 2>&1)"; rcc=$?
check "N1e. a capture selects it, by its pin, and bills it whole: nothing unclaimed, the head included (got $rcc)" \
  '[[ $rcc -eq 0 && "$(pj "$NFD/planning.json" "\",\".join(s.get(\"selected_by\", \"\") for s in d[\"sessions\"] if s[\"session_id\"] == \"$RSID\")")" == pinned && "$(pj "$NFD/planning.json" "d.get(\"unclaimed_usd\") or 0")" == 0 ]]'

AT="$(container n2)"
RSID2="d0d0d0d0-0000-0000-0000-000000000002"
moved_transcript "$AT" "$RSID2" "$BASE" "claude/cs-later-n2"
out="$(HOOK_STUB_RC=1 cstart "$AT" "$RSID2" cs-later --branch claude/cs-later-n2 --no-gate)"; rc=$?
out="$(cstart "$AT" "$RSID2" cs-later --branch claude/cs-later-n2 --no-gate)"; rc2=$?
check "N2. a refused --branch start re-run from its branch is still the coordinator, from its first instant (got $rc then $rc2)" \
  '[[ $rc -eq 1 && $rc2 -eq 0 && ! -e "$AT/self/features/cs-later/routing.json" && "$(fence "$AT/self/features/cs-later/README.md" "d[\"session_window\"][\"from\"]")" == "$FIRST_INSTANT" && "$(fence "$AT/self/features/cs-later/README.md" "\",\".join(d[\"sessions\"])")" == "$RSID2" ]] && ! grep -qF "pin-session" <<<"$out"'

AT="$(container n4)"
git -C "$AT" checkout -q --detach
RSID4="d0d0d0d0-0000-0000-0000-000000000004"
moved_transcript "$AT" "$RSID4" "HEAD" "claude/cs-detached-n4"
out="$(cstart "$AT" "$RSID4" cs-detached --branch claude/cs-detached-n4 --no-gate)"; rc=$?
check "N4. --branch from a detached HEAD: the coordinator, from its first instant, pinned, no routing record (got $rc)" \
  '[[ $rc -eq 0 && ! -e "$AT/self/features/cs-detached/routing.json" && "$(fence "$AT/self/features/cs-detached/README.md" "d[\"session_window\"][\"from\"]")" == "$FIRST_INSTANT" && "$(fence "$AT/self/features/cs-detached/README.md" "\",\".join(d[\"sessions\"])")" == "$RSID4" ]] && ! grep -qF "pin-session" <<<"$out"'

# ── H1. a detached-HEAD start whose transcript never names the branch ─────────
# self/features/start-light-path, item 1: a cloud implementer whose every transcript line
# carries gitBranch "HEAD" matches no `branches` entry, so before the start pinned itself its
# cost was priced by no feature. Now the start pins it, and report.json prices it with no hand
# step. H1d is the control: without that pin the same capture claims nothing.
AT="$(container h1)"
git -C "$AT" checkout -q --detach
HSID="d0d0d0d0-0000-0000-0000-0000000000a1"
transcript "$AT" "$HSID" "HEAD"
out="$(cstart "$AT" "$HSID" cs-headonly --branch claude/cs-headonly-h1 --no-gate)"; rc=$?
HFD="$AT/self/features/cs-headonly"
check "H1a. a detached-HEAD start whose transcript is all HEAD pins its own session (got $rc)" \
  '[[ $rc -eq 0 && "$(fence "$HFD/README.md" "\",\".join(d[\"sessions\"])")" == "$HSID" ]] && grep -qF "pinned in the manifest" <<<"$out"'
HOME="$FAKE_HOME" python3 "$AT/analysis/coordinator_check.py" --pinnable "$HSID" "$AT" >/dev/null 2>&1; pin_real=$?
HOME="$FAKE_HOME" python3 "$AT/analysis/coordinator_check.py" --pinnable "d0d0d0d0*" "$AT" >/dev/null 2>&1; pin_glob=$?
HOME="$FAKE_HOME" python3 "$AT/analysis/coordinator_check.py" --pinnable "../$(basename "$(project_dir "$AT")")/$HSID" "$AT" >/dev/null 2>&1; pin_path=$?
check "H1e. --pinnable takes the real id (got $pin_real) and refuses a glob or a path that would find the same transcript (got $pin_glob, $pin_path)" \
  '[[ $pin_real -eq 0 && $pin_glob -eq 1 && $pin_path -eq 1 ]]'
outc="$(cd "$TMP" && HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self cs-headonly 2>&1)"; rcc=$?
outr="$(cd "$TMP" && HOME="$FAKE_HOME" python3 "$AT/analysis/report.py" --self cs-headonly 2>&1)"
check "H1b. the capture selects it by that pin (got $rcc)" \
  '[[ $rcc -eq 0 && "$(pj "$HFD/planning.json" "\",\".join(s.get(\"selected_by\", \"\") for s in d[\"sessions\"] if s[\"session_id\"] == \"$HSID\")")" == pinned ]]'
check "H1c. report.json prices the implementer session with no hand pin (implementer \$$(pj "$HFD/report.json" "d[\"cost\"][\"implementer\"]"))" \
  '[[ "$(pj "$HFD/report.json" "d[\"cost\"][\"implementer\"] > 0")" == True ]]'
HOME="$FAKE_HOME" python3 "$AT/analysis/manifest.py" --self cs-headonly unpin-session "$HSID" >/dev/null 2>&1
outc="$(cd "$TMP" && HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self --force cs-headonly 2>&1)"
check "H1d. the control: without the pin the same transcript is claimed by nothing" \
  '[[ "$(pj "$HFD/planning.json" "len([s for s in d[\"sessions\"] if s[\"session_id\"] == \"$HSID\"])")" == 0 ]]'

# ── H2. the implementer whose working directory moved ─────────────────────────
# self/features/cloud-claim-moved-cwd: a cloud container restarts mid-session, and the session
# comes back in the checkout's parent (a real container's /home/user). Its later lines go to a
# second copy of the same id under the parent's project directory, with no branch — and that
# directory's name is a prefix of the checkout's, so a glob lists it FIRST.
# moved_copy <checkout> <session> <seconds-ago>... — that second copy, one line per instant.
moved_copy() {
  local at="$1" sid="$2" parent dir n=0; shift 2
  parent="$(dirname "$at")"; dir="$(project_dir "$parent")"; mkdir -p "$dir"
  for ago in "$@"; do
    n=$((n + 1))
    session_line "$sid" "$parent" "" "msg-$sid-moved-$n" "$MODEL" "$(iso_ago "$ago").000Z" 100 30000 0 0 0 >> "$dir/$sid.jsonl"
  done
}
# H2a–e: the start ran before the restart (pinned then, from copy 1 alone); copy 1 goes on
# on the branch, then the restart writes copy 2. The capture prices both copies as one.
AT="$(container h2)"
git -C "$AT" checkout -q --detach
MSID="d0d0d0d0-0000-0000-0000-0000000000b1"
transcript "$AT" "$MSID" "HEAD"
out="$(cstart "$AT" "$MSID" cs-moved --branch claude/cs-moved-h2 --no-gate)"; rc=$?
MFD="$AT/self/features/cs-moved"
session_line "$MSID" "$AT" "claude/cs-moved-h2" "msg-$MSID-branch" "$MODEL" "$(iso_ago 50).000Z" 100 3000 0 0 0 >> "$(project_dir "$AT")/$MSID.jsonl"
moved_copy "$AT" "$MSID" 40 30
check "H2a. the start pins the implementer (got $rc)" \
  '[[ $rc -eq 0 && "$(fence "$MFD/README.md" "\",\".join(d[\"sessions\"])")" == "$MSID" ]]'
HOME="$FAKE_HOME" python3 "$AT/analysis/coordinator_check.py" --pinnable "$MSID" "$AT" >/dev/null 2>&1; pin_moved=$?
check "H2b. with the moved copy listed first, --pinnable still judges where the session began: this checkout (got $pin_moved)" \
  '[[ $pin_moved -eq 0 ]]'
check "H2c. manifest.py session-start reads every copy: the session's first instant, not the move's" \
  '[[ "$(HOME="$FAKE_HOME" python3 "$AT/analysis/manifest.py" --self cs-moved session-start "$MSID" 2>/dev/null)" == "$FIRST_INSTANT" ]]'
(cd "$TMP" && HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self cs-moved >/dev/null 2>&1)
(cd "$TMP" && HOME="$FAKE_HOME" python3 "$AT/analysis/report.py" --self cs-moved >/dev/null 2>&1)
split_cost="$(pj "$MFD/report.json" "d[\"cost\"][\"implementer\"]")"
# The same lines in ONE file under the checkout's directory: what the session costs whole.
cat "$(project_dir "$(dirname "$AT")")/$MSID.jsonl" >> "$(project_dir "$AT")/$MSID.jsonl"
rm "$(project_dir "$(dirname "$AT")")/$MSID.jsonl"
(cd "$TMP" && HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self --recapture cs-moved >/dev/null 2>&1)
(cd "$TMP" && HOME="$FAKE_HOME" python3 "$AT/analysis/report.py" --self cs-moved >/dev/null 2>&1)
whole_cost="$(pj "$MFD/report.json" "d[\"cost\"][\"implementer\"]")"
check "H2d. report.json prices the split session as the sum of both copies, with no hand pin: the same as the one file holding every line (split \$$split_cost, whole \$$whole_cost)" \
  '[[ -n "$split_cost" && "$split_cost" == "$whole_cost" && "$(pj "$MFD/report.json" "d[\"cost\"][\"implementer\"] > 0")" == True ]]'
# H2f: the restart came first — during the start's 40-minute gate — and the start is re-run
# from the moved session: both copies exist when it asks, and it still pins.
AT="$(container h2f)"
git -C "$AT" checkout -q --detach
MSID2="d0d0d0d0-0000-0000-0000-0000000000b2"
transcript "$AT" "$MSID2" "HEAD"
moved_copy "$AT" "$MSID2" 40
out="$(cstart "$AT" "$MSID2" cs-moved-late --branch claude/cs-moved-late-h2 --no-gate)"; rc=$?
check "H2f. a start run after the move pins the session that began here, from its first instant (got $rc)" \
  '[[ $rc -eq 0 && "$(fence "$AT/self/features/cs-moved-late/README.md" "\",\".join(d[\"sessions\"])")" == "$MSID2" && "$(fence "$AT/self/features/cs-moved-late/README.md" "d[\"session_window\"][\"from\"]")" == "$FIRST_INSTANT" ]]'
# H2g: one owner per session, judged on the earliest copy too. A coordinator that began
# OUTSIDE the checkout, whose delegate later worked in it under the same id: its in-checkout
# copy sorts first (`h2g-agentTooling` before `zz-coordinator`) but is the later one. Not pinned.
AT="$(container h2g)"
git -C "$AT" checkout -q --detach
OSID="d0d0d0d0-0000-0000-0000-0000000000b3"
ODIR="$(project_dir "$TMP/zz-coordinator")"; mkdir -p "$ODIR" "$(project_dir "$AT")"
session_line "$OSID" "$TMP/zz-coordinator" "" "msg-$OSID-1" "$MODEL" "$(iso_ago "$COORDINATOR_HEAD_SECONDS").000Z" 100 3000 0 0 0 > "$ODIR/$OSID.jsonl"
session_line "$OSID" "$AT" "HEAD" "msg-$OSID-2" "$MODEL" "$(iso_ago 60).000Z" 100 3000 0 0 0 > "$(project_dir "$AT")/$OSID.jsonl"
out="$(cstart "$AT" "$OSID" cs-coord --branch claude/cs-coord-h2 --no-gate)"; rc=$?
check "H2g. a session that began outside the checkout is not pinned, though its in-checkout copy sorts first (got $rc)" \
  '[[ $rc -eq 0 && "$(fence "$AT/self/features/cs-coord/README.md" "\",\".join(d[\"sessions\"])")" == "" ]] && grep -qF -- "--coordinator --session $OSID" <<<"$out"'

AT="$(container n3)"
git -C "$AT" branch claude/already-there
out="$(cstart "$AT" "" cs-exists --branch claude/already-there --no-gate)"; rc=$?
check "N3. an existing branch that is not checked out is refused as --branch (got $rc)" \
  '[[ $rc -eq 1 && "$(git -C "$AT" branch --show-current)" == "$BASE" && ! -e "$AT/self/features/cs-exists" ]]'

# ── U1. a checkout behind origin/<base> is fast-forwarded, then rerun ─────────
AT="$(container u1)"
assigned "$AT" "claude/cs-behind"
old_head="$(git -C "$AT" rev-parse HEAD)"
UPSTREAM="$TMP/u1/upstream"
git clone -q "$TMP/u1/origin.git" "$UPSTREAM" 2>/dev/null
git -C "$UPSTREAM" config user.email test@example.invalid
git -C "$UPSTREAM" config user.name "cloud start test"
echo "newer" > "$UPSTREAM/newer.txt"
git -C "$UPSTREAM" add newer.txt
git -C "$UPSTREAM" commit -q -m "newer base"
git -C "$UPSTREAM" push -q origin "$BASE" 2>/dev/null
out="$(cstart "$AT" "" cs-behind --no-gate)"; rc=$?
check "U1a. a checkout behind origin/$BASE exits $UPDATED_RC (got $rc)" '[[ $rc -eq $UPDATED_RC ]]'
check "U1b. ... fast-forwarded to origin/$BASE, nothing started, the rerun command printed" \
  '[[ "$(git -C "$AT" rev-parse HEAD)" == "$(git -C "$AT" rev-parse "origin/$BASE")" && "$(git -C "$AT" rev-parse HEAD)" != "$old_head" && ! -e "$AT/self/features/cs-behind" ]] && grep -qF "feature-start.sh" <<<"$out"'
out="$(cstart "$AT" "" cs-behind --no-gate)"; rc=$?
check "U1c. the rerun starts (got $rc)" '[[ $rc -eq 0 && "$(git -C "$AT" log -1 --format=%s)" == "cs-behind: start" ]]'
check "U1d. ... and local $BASE, which the clone left behind, is fast-forwarded to origin/$BASE" \
  '[[ "$(git -C "$AT" rev-parse "refs/heads/$BASE")" == "$(git -C "$AT" rev-parse "origin/$BASE")" ]] && grep -qF "updated   local $BASE" <<<"$out"'

# ── U2. a local <base> with a commit of its own is left alone ────────────────
AT="$(container u2)"
git -C "$AT" commit -q --allow-empty -m "local only"
local_base="$(git -C "$AT" rev-parse HEAD)"
assigned "$AT" "claude/cs-localbase"
out="$(cstart "$AT" "" cs-localbase --no-gate)"; rc=$?
check "U2a. a local $BASE diverged from origin/$BASE does not stop the start (got $rc)" \
  '[[ $rc -eq 0 && "$(git -C "$AT" log -1 --format=%s)" == "cs-localbase: start" ]]'
check "U2b. ... it is left where it was, with one warning" \
  '[[ "$(git -C "$AT" rev-parse "refs/heads/$BASE")" == "$local_base" ]] && grep -qF "could not fast-forward local $BASE" <<<"$out"'

# ── O1. --open in the cloud ───────────────────────────────────────────────────
AT="$(container o1)"
assigned "$AT" "claude/cs-open"
rm -f "$OSASCRIPT_OUT"
out="$(cstart "$AT" "" cs-open --no-gate --open)"; rc=$?
check "O1. --open says the session is already in the checkout, and runs no osascript (got $rc)" \
  '[[ $rc -eq 0 && ! -e "$OSASCRIPT_OUT" ]] && grep -qi "already in" <<<"$out"'

# ── P1. the local profile is what it was ──────────────────────────────────────
AT="$(container p1)"
out="$( cd "$TMP" && env -u CLAUDE_CODE_REMOTE -u CLAUDE_CODE_SESSION_ID HOME="$FAKE_HOME" AGENTTOOLING_PROFILE=local "$AT/feature-start.sh" --self cs-local --no-gate 2>&1 )"; rc=$?
check "P1a. a local start makes $WORKTREES_DIR/cs-local on branch cs-local (got $rc)" \
  '[[ $rc -eq 0 && "$(git -C "$AT/$WORKTREES_DIR/cs-local" branch --show-current 2>/dev/null)" == cs-local && "$(git -C "$AT" branch --show-current)" == "$BASE" ]]'
check "P1b. ... with profile local in the fence and on the profile line" \
  '[[ "$(fence "$AT/$WORKTREES_DIR/cs-local/self/features/cs-local/README.md" "d[\"profile\"]")" == local ]] && grep -qE "^  profile +local \(AGENTTOOLING_PROFILE=local\)" <<<"$out"'
check "P1d. ... and gate \"skipped\" under --no-gate, as in the cloud" \
  '[[ "$(fence "$AT/$WORKTREES_DIR/cs-local/self/features/cs-local/README.md" "d[\"gate\"]")" == skipped ]]'
check "P1e. ... and pushed nothing: origin holds no cs-local, and the output has no push line" \
  '! git -C "$ORIGIN_OF/p1/origin.git" rev-parse --verify --quiet refs/heads/cs-local >/dev/null && ! grep -qE "^  push " <<<"$out"'
out="$( cd "$TMP" && env -u CLAUDE_CODE_REMOTE -u CLAUDE_CODE_SESSION_ID HOME="$FAKE_HOME" AGENTTOOLING_PROFILE=local "$AT/feature-start.sh" --self cs-local-two --branch claude/x --no-gate 2>&1 )"; rc=$?
check "P1c. --branch under local is refused, creating nothing (got $rc)" \
  '[[ $rc -eq 1 && ! -e "$AT/$WORKTREES_DIR/cs-local-two" ]] && ! git -C "$AT" show-ref --verify --quiet refs/heads/claude/x'

# ── W1. a delegate's start for a coordinator outside every checkout ───────────
# self/features/coordinator-cost-records: the session id is the parent's, whose transcript
# was launched in a directory that is no checkout, so no branch claims it — the start says
# so, naming the coordinator record, and still exits 0.
AT="$(container w1)"
WSID="c0c0c0c0-0000-0000-0000-0000000000f1"
OUTSIDE="$TMP/w1-outside"
mkdir -p "$OUTSIDE" "$(project_dir "$OUTSIDE")"
session_line "$WSID" "$OUTSIDE" HEAD "msg-$WSID-1" "$MODEL" "$(iso_ago "$COORDINATOR_HEAD_SECONDS").000Z" 100 3000 0 0 0 > "$(project_dir "$OUTSIDE")/$WSID.jsonl"
git -C "$AT" checkout -q --detach "origin/$BASE"
out="$(cstart "$AT" "$WSID" cs-wave --branch claude/cs-wave --no-gate)"; rc=$?
check "W1a. the start exits 0 (got $rc)" '[[ $rc -eq 0 ]]'
check "W1b. ... and warns that no record claims the coordinator, naming --coordinator --session" \
  'grep -qE "^  warn .*--coordinator --session $WSID" <<<"$out"'
check "W1c. ... and that its directory is in no checkout, so no hooks ran there" \
  'grep -qE "^  warn .*$OUTSIDE is in no git checkout" <<<"$out"'
# self/features/start-light-path, item 1: one owner per session — a session coordinating from
# outside this checkout is never pinned by the start, whatever it starts here.
check "W1d. ... and it is not pinned: sessions stays empty" \
  '[[ "$(fence "$AT/self/features/cs-wave/README.md" "d[\"sessions\"]")" == "[]" ]]'

# ── BL. the backlog path: --backlog start and close ───────────────────────────
# self/features/start-light-path, item 5. The start cuts the branch and writes nothing else;
# the close opens the PR for a diff touching self/BACKLOG.md alone and refuses any other. The
# close's pr.sh is the real self/pr.sh, with a stub `gh` (pr.sh only asks that it exist) and a
# stub forge.sh that records the PR it was asked to open.
AT="$(container bl)"
cp "$HERE/feature-close.sh" "$AT/feature-close.sh"
cp "$HERE/self/pr.sh" "$AT/self/pr.sh"
FORGE_LOG="$TMP/bl-forge"
printf '#!/usr/bin/env bash\necho "$*" >> "%s"\ncase "$1" in pr-open) echo "https://forge.invalid/pr/1" ;; esac\n' "$FORGE_LOG" > "$AT/forge.sh"
printf '#!/usr/bin/env bash\nexit 0\n' > "$TMP/bin/gh"
chmod +x "$AT/feature-close.sh" "$AT/self/pr.sh" "$AT/forge.sh" "$TMP/bin/gh"
printf '# Backlog\n' > "$AT/self/BACKLOG.md"
git -C "$AT" add -A && git -C "$AT" commit -q -m "close and backlog" && git -C "$AT" push -q origin "$BASE" 2>/dev/null
git -C "$AT" checkout -q --detach "origin/$BASE"
BLBR="claude/cs-blog"
out="$(cstart "$AT" "" cs-blog --backlog --branch "$BLBR")"; rc=$?
check "BL1a. --backlog cuts $BLBR off origin/$BASE and exits 0 (got $rc)" \
  '[[ $rc -eq 0 && "$(git -C "$AT" branch --show-current)" == "$BLBR" && "$(git -C "$AT" rev-parse HEAD)" == "$(git -C "$AT" rev-parse "origin/$BASE")" ]]'
check "BL1b. ... and writes no record: no feature directory, no commit, no lock, a clean tree, no gate run" \
  '[[ ! -e "$AT/self/features/cs-blog" && ! -e "$AT/.git/$LOCK_NAME" && -z "$(git -C "$AT" status --porcelain)" && ! -e "$AT/self/gate-report.txt" ]]'
check "BL1c. ... and names the close that matches it" 'grep -qF "feature-close.sh --self cs-blog --backlog" <<<"$out"'
AT2="$(container bl2)"
out="$(cstart "$AT2" "" cs-blog2 --backlog --branch claude/cs-blog2 --method direct --owner-brief /dev/null)"; rc=$?
check "BL1d. --backlog refuses a flag that would write a record, naming it, and cuts nothing (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -qF -- "--method" <<<"$out" && grep -qF -- "--owner-brief" <<<"$out" && [[ "$(git -C "$AT2" branch --show-current)" == "$BASE" ]]'
out="$(cstart "$AT2" "" cs-blog2 --backlog)"; rc=$?
check "BL1e. on the base with no --branch it refuses exactly as a start does (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -qF -- "--branch ${CLOUD_BRANCH_PREFIX}cs-blog2" <<<"$out"'
bclose() { ( cd "$TMP" && env -u CLAUDE_CODE_REMOTE -u CLAUDE_CODE_SESSION_ID HOME="$FAKE_HOME" AGENTTOOLING_PROFILE=cloud "$AT/feature-close.sh" --self cs-blog --backlog 2>&1 ); }
printf 'not the backlog\n' > "$AT/other.txt"
printf -- '- an entry\n' >> "$AT/self/BACKLOG.md"
git -C "$AT" add -A && git -C "$AT" commit -q -m "cs-blog: backlog and more"
out="$(bclose)"; rc=$?
check "BL2a. the close refuses a diff that touches another file, naming it and the ordinary start (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -qF "other.txt" <<<"$out" && grep -qF "feature-start.sh --self <slug>" <<<"$out" && [[ ! -e "$FORGE_LOG" ]] && [[ -z "$(git -C "$ORIGIN_OF/bl/origin.git" branch --list "$BLBR")" ]]'
git -C "$AT" rm -q other.txt && git -C "$AT" commit -q -m "cs-blog: drop the other file"
printf 'stray\n' > "$AT/stray.txt"
out="$(bclose)"; rc=$?
check "BL2b. ... and a dirty tree, before pr.sh could sweep it in (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -qF "stray.txt" <<<"$out" && [[ ! -e "$FORGE_LOG" ]]'
rm -f "$AT/stray.txt"
out="$(bclose)"; rc=$?
check "BL2c. a backlog-only diff is accepted: the branch is pushed and the PR opened into $BASE (got $rc)" \
  '[[ $rc -eq 0 ]] && grep -qE "^pr-open $BLBR $BASE " "$FORGE_LOG" && [[ "$(git -C "$ORIGIN_OF/bl/origin.git" rev-parse "refs/heads/$BLBR" 2>/dev/null)" == "$(git -C "$AT" rev-parse HEAD)" ]] && grep -qF "https://forge.invalid/pr/1" <<<"$out"'
check "BL2d. ... with no review, no capture and no merge request" \
  '! grep -qE "^(auto-merge|pr-edit)" "$FORGE_LOG" && [[ ! -e "$AT/self/features/cs-blog" ]] && ! grep -qF "capture" <<<"$out"'
# Every refusal below starts from the accepted state and returns to it; none may push or
# call the forge (review and security audit 01 of self/features/start-light-path).
BL_GOOD="$(git -C "$AT" rev-parse HEAD)"
bl_refused() {   # bl_refused <label> <what> — the close refuses, calling no forge
  rm -f "$FORGE_LOG"
  out="$(bclose)"; rc=$?
  check "$1 the close refuses $2 (got $rc)" '[[ $rc -eq 1 && ! -e "$FORGE_LOG" ]]'
  git -C "$AT" reset -q --hard "$BL_GOOD"
  git -C "$AT" clean -q -fdx
}
NL=$'\n'
printf 'payload\n' > "$AT/self/BACKLOG.md$NL"
git -C "$AT" add -A && git -C "$AT" commit -q -m "cs-blog: a name holding a newline"
bl_refused "BL2e." "a file named self/BACKLOG.md plus a newline, which once split into passing pieces"
mkdir -p "$AT/self/BACKLOG.md${NL}self"
printf '#!/bin/sh\n' > "$AT/self/BACKLOG.md${NL}self/BACKLOG.md"
chmod +x "$AT/self/BACKLOG.md${NL}self/BACKLOG.md"
git -C "$AT" add -A && git -C "$AT" commit -q -m "cs-blog: two backlog paths joined by a newline"
bl_refused "BL2f." "a name holding two backlog paths joined by a newline"
chmod +x "$AT/self/BACKLOG.md"
git -C "$AT" commit -q -am "cs-blog: executable backlog"
bl_refused "BL2g." "a BACKLOG made executable"
git -C "$AT" rm -q self/BACKLOG.md && git -C "$AT" commit -q -m "cs-blog: no backlog"
bl_refused "BL2h." "a deleted BACKLOG"
mkdir -p "$AT/self/features/cs-blog" && printf 'x\n' > "$AT/self/features/cs-blog/README.md"
bl_refused "BL2i." "a slug that has a feature record"
git -C "$AT" checkout -q "$BASE"
rm -f "$FORGE_LOG"
out="$(bclose)"; rc=$?
check "BL2j. the close refuses on $BASE (got $rc)" '[[ $rc -eq 1 && ! -e "$FORGE_LOG" ]]'
git -C "$AT" checkout -q "$BLBR"
# Security audit 01, c22: origin/main moved by hand onto an unreviewed commit, the fetch
# refspec removed so a plain fetch would leave it there — the close's explicit refspec puts
# origin/main back where the remote has it, and the hidden change is seen and refused.
printf 'unreviewed\n' > "$AT/hidden.txt"
git -C "$AT" add hidden.txt && git -C "$AT" commit -q -m "cs-blog: hidden"
hidden_sha="$(git -C "$AT" rev-parse HEAD)"
printf -- '- another entry\n' >> "$AT/self/BACKLOG.md"
git -C "$AT" commit -q -am "cs-blog: backlog on top"
git -C "$AT" update-ref "refs/remotes/origin/$BASE" "$hidden_sha"
git -C "$AT" config --unset-all remote.origin.fetch
bl_refused "BL2k." "a branch whose hidden change a hand-moved origin/$BASE would have masked"
git -C "$AT" config remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*'

echo
if (( fails > 0 )); then echo "cloud-start: $fails assertion(s) FAILED"; exit 1; fi
echo "cloud-start: all assertions passed"
