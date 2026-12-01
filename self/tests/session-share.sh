#!/usr/bin/env bash
set -uo pipefail

# Self-test for the session-share arithmetic — a session claimed by more than one
# feature is priced and timed by *concurrent share* instead of counted in full by every
# claimant. Run by self/gate.sh, or by hand: bash self/tests/session-share.sh
#
# Same scaffolding as capture-guard.sh — copies of `analysis/{pricing,roots,transcript,
# capture_planning}.py` into a throwaway agentTooling checkout under mktemp -d, and,
# under a redirected $HOME, the `~/.claude/projects/*/<session_id>.jsonl` transcripts
# capture reads. No model, no network.
#
# The rule under test: for each response in a claimed session, every claimant whose
# manifest window covers that response's timestamp owns an equal share of it; a response
# before every claimant's `from` goes to the earliest claimant alone; a response after
# every claimant's `to` is unclaimed. Cost and duration are both partitioned this way —
# duration over the timeline `[first line, last line]`, cost over each response's tokens.
# `started_at`/`ended_at` stay the session's own bounds throughout; only `duration_s` (and
# the analogous `cost_usd.total`) is apportioned. A session with exactly one claimant is
# untouched — no share fields appear at all, and it is priced and timed exactly as it
# always was.
#
# Asserts, in order:
#   1. the four shares plus the unclaimed remainder equal the session's own cost — the
#      assertion the whole feature exists for;
#   2. each of the four features' cost_usd.total matches its predicted token-ratio share;
#   3. the earliest claimant alone owns the response before every window opens (the
#      "head"): its total strictly exceeds what its share would be without that response,
#      and the other three carry none of it;
#   4. `share_basis` on the earliest claimant's entry names all four claimants — itself
#      first with source "self", the other three with source "manifest" and their own
#      manifests' from/to;
#   5. duration_s is apportioned by the same rule, session_duration_s is the session's
#      whole span on every entry, the four apportioned spans plus the unclaimed remainder
#      sum to that whole span, and started_at/ended_at stay the session's own first and
#      last instants throughout;
#   6. a session with a single claimant carries none of the share fields at all, and is
#      priced and timed exactly as an unshared session always was;
#   7. a response whose several lines straddle a claim boundary (the same API response
#      written across two timestamps, in two different ownership stretches) is still
#      billed once and to the owners of its *first* line — the sum invariant from (1)
#      still holds, and the two boundary features' totals are unchanged from (2), which
#      is false both for a walk that buckets by window and for one that dates a response
#      by its last line;
#   8. the unclaimed remainder is reported on stdout, naming the session, and
#      unclaimed_usd is exactly that remainder's own share of the session cost;
#   9. a fifth claimant whose own window is empty (`from` later than `to`) owns nothing —
#      not even the head stretch its early `from` would otherwise win it — the other four
#      shares are unchanged by its arrival, and the sum invariant still holds;
#  10. the same defect from its other side: an empty window opening *before* the session's
#      first response must not strand the head in the unclaimed remainder either;
#  11. and its costliest shape: an empty claim on a session with one real claimant must not
#      be counted as a claimant at all, or the unshared path is lost and a whole feature's
#      session is silently sliced;
#  12. a SINGLE-claimant, BRANCH-selected session that outruns its window says how much
#      lies outside it — the `may span the window boundary` warning names the dollars and
#      the seconds at or after `to` and that they are counted in full, while the same
#      warning on the share path says they are not counted. Prose only: `cost_usd.total` is
#      unchanged, which is what phase 6 pins from the other side. (Pinned until
#      cost-capture-collisions; a pin that outruns its window is now cut — phase 21);
#  13. a claimant whose `to` is moved EARLIER loses the responses past it —
#      `manifest.py set-window-to --tighten` is the repair path for a bound already
#      written, and the sum invariant from (1) survives it;
#  14. and the same warning as (12) discloses no quantity when there is none to disclose:
#      a session whose only line past `to` is an unbilled user line, under a second out,
#      keeps the qualitative sentence and says no billable response falls past `to`
#      rather than printing `$0.0000 and 0s`.
#  15. the opening stretch the earliest claimant is paid is BOUNDED by that claimant's own
#      window length: on a fresh session, `head-a` (10:00-11:00, one hour) is paid the
#      response 30 minutes before its `from` and NOT the one two hours before it, which
#      falls to the unclaimed remainder in both dollars and seconds; the warning names
#      that head's dollars and seconds apart from the rest of the remainder and names the
#      remedies for it (pin the session; move `from` back by hand, there being no
#      `set-window-to` for `from`); and an earliest claimant whose `to` is still null
#      keeps the unbounded head, since a window with no end has no length to bound by —
#      and the seconds follow the dollars there, 16200 to `head-a` and 1800 to `head-b`
#      with nothing unclaimed, on the one path that adds no cut point;
#  16. a remainder that is ALL head names no rest: two claimants whose windows chain end
#      to end over everything after the earliest `from` leave only the opening stretch
#      unowned, and the warning then drops the "and $0.0000 (0s) is the rest" clause and
#      the "For the rest" sentence rather than offering a remedy for nothing;
#  17. and the bound's edge is inclusive — a response landing exactly ON `head_bound` is
#      paid to the earliest claimant, in its cost_usd.total and in the `[bound, from)`
#      segment of its duration_s. Ruling 1 is `<=`; nothing else pins which side of the
#      edge the instant falls on.
#  18. an open co-claimant (`to: null`) is bounded provisionally by `last_branch_instant`
#      over ITS OWN branch evidence, not read as running to the end of the transcript: the
#      record names it in `open_claimants`, its `share_basis` entry carries `open: true`
#      and the `provisional_to` the split used, and the capturing feature's share is the
#      bounded one rather than the smaller share an unbounded claim would leave it;
#  19. the corpus annotation is where that provisional bound is answered for: a claimant
#      still open says nothing, one whose close stamped the same bound says nothing, and
#      one that stamped a different bound is a single WARN naming the record, both bounds
#      and `--recapture` — on stderr, since feature-capture.sh reads the pass's stdout as
#      a list of slugs;
#  20. and the whole point of deriving it with the function the close calls: with the
#      co-claimant closed at exactly that bound, a re-capture reports the same dollars.
#  21. a PINNED sole claimant is cut to its window (cost-capture-collisions): billed for
#      its window and the bounded head only, the rest in `unclaimed_usd` /
#      `unclaimed_duration_s` with both sums exact, `share_basis` naming its own claim
#      alone, no divided row, the boundary warning saying `not counted here` and nothing
#      calling it shared — in planning.json, on stdout or in report.py's output — while
#      the same pin with `to` still null cuts nothing and keeps the whole-session record.
#
# Phases 6 and 11 still pin share-solo's session: it lies wholly inside the window, so the
# cut removes nothing and the record is the unshared one, byte for byte. Phases 12 and 14
# select their sessions by branch since cost-capture-collisions (see phase 12).
#
# The other side of 18 is phase 15f, where head-a is in flight and its `branches` match no
# transcript: `last_branch_instant` finds nothing, its claim is empty, and the empty-claim
# rule drops it naming it as open with no evidence — which is why head-b's own record went
# from a 1800s share to the whole 18000s session there.
#
# Phases 1-5 and 7-8 are RED until analysis/capture_planning.py learns to share a
# multiply-claimed session — a run against today's code is expected to FAIL them, not
# crash. Phase 6 is GREEN today and must stay green: it is the no-change half of the
# contract, pinning that an unshared session is never touched by this feature.
#
# In phase 15, 15a, 15b, 15d and 15e were RED against the unbounded fallback (the
# `capture_planning.py` on `main` before `bounded-opening-stretch`), which pays `head-a`
# the 08:00 response and 08:00-11:00 of the span. 15c and 15f are GREEN on both sides and
# are the guard: the bound must move nothing on a later claimant and nothing at all while
# the earliest claimant is still in flight. Phase 3 is the same guard on the dollars —
# `share-a`'s eight-hour window still reaches its head response two hours out.
#
# Of the rework's checks (the review's four escalations), 16c and 16d were RED against the
# first build's warning, which always emitted both halves of the sentence pair; 17a, 17b
# and 17c are red only under a mutation, since the code was already right — flip either
# `moment < bound` to `<=` and all three move. 8c, 15f-duration*, 16a, 16b and 16e are
# guards, green before and after, and 16a is what keeps 16c/16d from passing vacuously on
# a session that simply has no head.

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# Physical path, not the symlinked one — see capture-guard.sh for why: roots.py resolves
# AGENT_TOOLING_DIR with Path.resolve(), so on macOS an unresolved /var/... fixture path
# matches no transcript and every assertion below passes or fails vacuously.
TMP="$(cd "$TMP" && pwd -P)"
AT="$TMP/agentTooling"
mkdir -p "$AT/analysis" "$AT/self/features"
mkdir -p "$AT/hooks" && cp "$HERE/hooks/shared_rules.py" "$AT/hooks/"  # roots.py imports it

export RATES_LIVE_LOOKUP=off  # pricing.py never fetches LiteLLM here (self/tests/README.md)
for f in pricing.py litellm_prices.py rates_history.json roots.py transcript.py capture_planning.py manifest.py routing.py report.py; do
  cp "$HERE/analysis/$f" "$AT/analysis/$f"
done
# capture_planning.py reads the brief header from ../hooks/brief_header.py (README.md).
mkdir -p "$AT/hooks" && cp "$HERE/hooks/brief_header.py" "$AT/hooks/brief_header.py"

# session_root() walks up for the nearest ancestor holding .git; without one it would
# escape the sandbox and resolve to a real repo above /tmp.
mkdir -p "$AT/.git"

source "$HERE/self/tests/fixtures/transcripts/build-transcript.sh"

fails=0
ok()   { echo "  ok    $1"; }
fail() { echo "  FAIL  $1"; fails=$((fails + 1)); }
check() { if eval "$2"; then ok "$1"; else fail "$1"; fi; }

# field PLANNING_JSON PY_EXPR — evaluates PY_EXPR against `d`, the parsed planning.json.
# Errors (a missing key, most often — the RED state before the share walk exists) are
# swallowed and read back as an empty string, so a check against them fails cleanly
# instead of crashing this script.
field() {
  python3 -c "import json,sys; d=json.load(open(sys.argv[1])); print(eval(sys.argv[2]))" "$1" "$2" 2>/dev/null
}

# close_enough A B — true (exit 0) when the two floats differ by less than 1e-9.
close_enough() {
  python3 -c "import sys; a=float(sys.argv[1]); b=float(sys.argv[2]); sys.exit(0 if abs(a - b) < 1e-9 else 1)" \
    "$1" "$2" 2>/dev/null
}

echo "session share arithmetic"

SESSION="11111111-0000-0000-0000-000000000001"
SESSION_SOLO="22222222-0000-0000-0000-000000000002"
MODEL="claude-sonnet-5"
BRANCH="unclaimedBranch"        # in no manifest's `branches`: selection is by pin alone
MANIFEST_BRANCH="pinnedOnlyBranch"  # every pinning manifest's own declared branch — matches no transcript

FAKE_HOME="$TMP/home"
PROJECTS="$FAKE_HOME/.claude/projects/$(echo "$AT" | tr '/.' '--')"
mkdir -p "$PROJECTS"

# write_manifest SLUG FROM TO SESSION_ID — the feature README whose last ```json fence
# capture reads. `branches` names a branch no transcript carries, so SESSION_ID's pin in
# `sessions` is the only route in.
# A `to` of the literal string `null` is written as the JSON null a manifest carries while
# its feature is still in flight — `feature-capture.sh` stamps a real bound. Phase
# 15f needs one; every other caller passes an instant.
# A fifth argument overrides `branches`, which is otherwise the branch no transcript
# carries. Phase 18 needs one claimant whose branch a transcript DOES carry: an open
# co-claimant is bounded by `last_branch_instant`, which selects by branch alone (a pin
# is never evidence — the coordinator a manifest pins outlives the feature).
# A SESSION_ID of `-` pins nothing, so the fifth argument's branch is the only route in:
# phases 12 and 14 are about the BRANCH-selected sole claimant, which is billed whole,
# since a pinned one is now cut to its window (phase 21, cost-capture-collisions).
write_manifest() {
  local slug="$1" frm="$2" to="$3" session_id="$4" branch="${5:-$MANIFEST_BRANCH}"
  local to_json="\"$to\""
  if [ "$to" = null ]; then to_json=null; fi
  local sessions_json="[\"$session_id\"]"
  if [ "$session_id" = - ]; then sessions_json="[]"; fi
  local dir="$AT/self/features/$slug"
  mkdir -p "$dir"
  cat > "$dir/README.md" <<EOF
# $slug

Fixture feature for self/tests/session-share.sh.

\`\`\`json
{
  "slug": "$slug",
  "branches": ["$branch"],
  "session_window": {"from": "$frm", "to": $to_json},
  "sessions": $sessions_json,
  "exclude_sessions": []
}
\`\`\`
EOF
}

capture()   { HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self "$1" 2>&1; }
recapture() { HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self "$1" --recapture 2>&1; }

PLANNING_A="$AT/self/features/share-a/planning.json"
PLANNING_B="$AT/self/features/share-b/planning.json"
PLANNING_C="$AT/self/features/share-c/planning.json"
PLANNING_D="$AT/self/features/share-d/planning.json"
PLANNING_SOLO="$AT/self/features/share-solo/planning.json"

# ── the fixture: one session, six responses, all input/cache-read/cache-creation 0 so
# cost is proportional to output tokens alone ──────────────────────────────────────────
{
  session_line "$SESSION" "$AT" "$BRANCH" "r0" "$MODEL" "2026-06-01T08:00:00.000Z" 0 1000 0 0 0
  session_line "$SESSION" "$AT" "$BRANCH" "r1" "$MODEL" "2026-06-01T10:30:00.000Z" 0 2000 0 0 0
  session_line "$SESSION" "$AT" "$BRANCH" "r2" "$MODEL" "2026-06-01T12:30:00.000Z" 0 4000 0 0 0
  session_line "$SESSION" "$AT" "$BRANCH" "r3" "$MODEL" "2026-06-01T14:30:00.000Z" 0 6000 0 0 0
  session_line "$SESSION" "$AT" "$BRANCH" "r4" "$MODEL" "2026-06-01T16:30:00.000Z" 0 12000 0 0 0
  session_line "$SESSION" "$AT" "$BRANCH" "r5" "$MODEL" "2026-06-01T20:30:00.000Z" 0 800 0 0 0
} > "$PROJECTS/$SESSION.jsonl"

# share-solo's own session, claimed by nobody else.
session_line "$SESSION_SOLO" "$AT" "$BRANCH" "s0" "$MODEL" "2026-06-01T09:00:00.000Z" 0 500 0 0 0 \
  > "$PROJECTS/$SESSION_SOLO.jsonl"

write_manifest share-a "2026-06-01T10:00:00Z" "2026-06-01T18:00:00Z" "$SESSION"
write_manifest share-b "2026-06-01T12:00:00Z" "2026-06-01T18:00:00Z" "$SESSION"
write_manifest share-c "2026-06-01T14:00:00Z" "2026-06-01T18:00:00Z" "$SESSION"
write_manifest share-d "2026-06-01T16:00:00Z" "2026-06-01T18:00:00Z" "$SESSION"
write_manifest share-solo "2026-06-01T00:00:00Z" "2026-06-01T23:59:59Z" "$SESSION_SOLO"

# Capture in order a, b, c, d, then re-capture a so its record sees the other three
# claims — a claimant not yet captured is still found through its manifest alone, and
# phase 4 is what pins that.
capture share-a   > "$TMP/capture-a.txt"
capture share-b   > "$TMP/capture-b.txt"
capture share-c   > "$TMP/capture-c.txt"
capture share-d   > "$TMP/capture-d.txt"
recapture share-a > "$TMP/capture-a2.txt"

# ── 1. the four shares plus the unclaimed remainder equal the session's own cost ──────
cost_a="$(field "$PLANNING_A" "d['cost_usd']['total']")"
cost_b="$(field "$PLANNING_B" "d['cost_usd']['total']")"
cost_c="$(field "$PLANNING_C" "d['cost_usd']['total']")"
cost_d="$(field "$PLANNING_D" "d['cost_usd']['total']")"
session_cost="$(field "$PLANNING_A" "d['sessions'][0]['session_cost_usd']")"
unclaimed="$(field "$PLANNING_A" "d['sessions'][0]['unclaimed_usd']")"
shares_sum="$(python3 -c "print(float('$cost_a')+float('$cost_b')+float('$cost_c')+float('$cost_d')+float('$unclaimed'))" 2>/dev/null)"
check "1. the four shares plus the unclaimed remainder equal the session's own cost" \
  "close_enough '$shares_sum' '$session_cost'"

# ── 2. each share is the predicted one ─────────────────────────────────────────────────
exp_a="$(python3 -c "print(10000/25800*float('$session_cost'))" 2>/dev/null)"
exp_b="$(python3 -c "print(7000/25800*float('$session_cost'))" 2>/dev/null)"
exp_c="$(python3 -c "print(5000/25800*float('$session_cost'))" 2>/dev/null)"
exp_d="$(python3 -c "print(3000/25800*float('$session_cost'))" 2>/dev/null)"
check "2a. share-a's total is its predicted share (10000/25800 of session cost)" "close_enough '$cost_a' '$exp_a'"
check "2b. share-b's total is its predicted share (7000/25800 of session cost)" "close_enough '$cost_b' '$exp_b'"
check "2c. share-c's total is its predicted share (5000/25800 of session cost)" "close_enough '$cost_c' '$exp_c'"
check "2d. share-d's total is its predicted share (3000/25800 of session cost)" "close_enough '$cost_d' '$exp_d'"

# ── 3. the head belongs to the earliest claimant ───────────────────────────────────────
without_r0_a="$(python3 -c "print(9000/25800*float('$session_cost'))" 2>/dev/null)"
check "3a. share-a's total strictly exceeds what its share would be without r0 (the head)" \
  "python3 -c \"import sys; sys.exit(0 if float('$cost_a') > float('$without_r0_a') else 1)\" 2>/dev/null"
check "3b. share-b carries no part of r0 (matches its own ratio exactly)" "close_enough '$cost_b' '$exp_b'"
check "3c. share-c carries no part of r0 (matches its own ratio exactly)" "close_enough '$cost_c' '$exp_c'"
check "3d. share-d carries no part of r0 (matches its own ratio exactly)" "close_enough '$cost_d' '$exp_d'"

# ── 4. share_basis names every claimant, this feature first, with its source ──────────
src_a="$(field "$PLANNING_A" "next(e['source'] for e in d['sessions'][0]['share_basis'] if e['feature']=='agentTooling/share-a')")"
src_b="$(field "$PLANNING_A" "next(e['source'] for e in d['sessions'][0]['share_basis'] if e['feature']=='agentTooling/share-b')")"
src_c="$(field "$PLANNING_A" "next(e['source'] for e in d['sessions'][0]['share_basis'] if e['feature']=='agentTooling/share-c')")"
src_d="$(field "$PLANNING_A" "next(e['source'] for e in d['sessions'][0]['share_basis'] if e['feature']=='agentTooling/share-d')")"
check "4a. share-a's own claim in its share_basis has source 'self'" "[ \"$src_a\" = self ]"
check "4b. share-b's claim in share-a's share_basis has source 'manifest'" "[ \"$src_b\" = manifest ]"
check "4c. share-c's claim in share-a's share_basis has source 'manifest'" "[ \"$src_c\" = manifest ]"
check "4d. share-d's claim in share-a's share_basis has source 'manifest'" "[ \"$src_d\" = manifest ]"

basis_set_ok="$(field "$PLANNING_A" "sorted(e['feature'] for e in d['sessions'][0]['share_basis']) == ['agentTooling/share-a','agentTooling/share-b','agentTooling/share-c','agentTooling/share-d']")"
check "4e. share_basis names exactly the four claimants (as a set, order not asserted)" "[ \"$basis_set_ok\" = True ]"

from_a="$(field "$PLANNING_A" "next(e['from'] for e in d['sessions'][0]['share_basis'] if e['feature']=='agentTooling/share-a')")"
to_a="$(field "$PLANNING_A" "next(e['to'] for e in d['sessions'][0]['share_basis'] if e['feature']=='agentTooling/share-a')")"
from_b="$(field "$PLANNING_A" "next(e['from'] for e in d['sessions'][0]['share_basis'] if e['feature']=='agentTooling/share-b')")"
to_b="$(field "$PLANNING_A" "next(e['to'] for e in d['sessions'][0]['share_basis'] if e['feature']=='agentTooling/share-b')")"
from_c="$(field "$PLANNING_A" "next(e['from'] for e in d['sessions'][0]['share_basis'] if e['feature']=='agentTooling/share-c')")"
to_c="$(field "$PLANNING_A" "next(e['to'] for e in d['sessions'][0]['share_basis'] if e['feature']=='agentTooling/share-c')")"
from_d="$(field "$PLANNING_A" "next(e['from'] for e in d['sessions'][0]['share_basis'] if e['feature']=='agentTooling/share-d')")"
to_d="$(field "$PLANNING_A" "next(e['to'] for e in d['sessions'][0]['share_basis'] if e['feature']=='agentTooling/share-d')")"
check "4f. share-a's own from/to in share_basis are its own manifest's bounds" \
  "[ \"$from_a\" = '2026-06-01T10:00:00Z' ] && [ \"$to_a\" = '2026-06-01T18:00:00Z' ]"
check "4g. share-b's from/to in share_basis are share-b's own manifest's bounds" \
  "[ \"$from_b\" = '2026-06-01T12:00:00Z' ] && [ \"$to_b\" = '2026-06-01T18:00:00Z' ]"
check "4h. share-c's from/to in share_basis are share-c's own manifest's bounds" \
  "[ \"$from_c\" = '2026-06-01T14:00:00Z' ] && [ \"$to_c\" = '2026-06-01T18:00:00Z' ]"
check "4i. share-d's from/to in share_basis are share-d's own manifest's bounds" \
  "[ \"$from_d\" = '2026-06-01T16:00:00Z' ] && [ \"$to_d\" = '2026-06-01T18:00:00Z' ]"

# ── 5. durations are shared by the same rule ───────────────────────────────────────────
dur_a="$(field "$PLANNING_A" "d['sessions'][0]['duration_s']")"
dur_b="$(field "$PLANNING_B" "d['sessions'][0]['duration_s']")"
dur_c="$(field "$PLANNING_C" "d['sessions'][0]['duration_s']")"
dur_d="$(field "$PLANNING_D" "d['sessions'][0]['duration_s']")"
check "5a. share-a's apportioned duration_s is 22200" "[ \"$dur_a\" = 22200 ]"
check "5b. share-b's apportioned duration_s is 7800" "[ \"$dur_b\" = 7800 ]"
check "5c. share-c's apportioned duration_s is 4200" "[ \"$dur_c\" = 4200 ]"
check "5d. share-d's apportioned duration_s is 1800" "[ \"$dur_d\" = 1800 ]"

sdur_a="$(field "$PLANNING_A" "d['sessions'][0]['session_duration_s']")"
sdur_b="$(field "$PLANNING_B" "d['sessions'][0]['session_duration_s']")"
sdur_c="$(field "$PLANNING_C" "d['sessions'][0]['session_duration_s']")"
sdur_d="$(field "$PLANNING_D" "d['sessions'][0]['session_duration_s']")"
check "5e. session_duration_s is 45000 on all four entries" \
  "[ \"$sdur_a\" = 45000 ] && [ \"$sdur_b\" = 45000 ] && [ \"$sdur_c\" = 45000 ] && [ \"$sdur_d\" = 45000 ]"

# Read from the record, never hardcoded. An earlier cut asserted the unclaimed 9000 as a
# literal, which made this check green by construction: `unclaimed_duration_s` did not
# exist, so a session that leaked time — its `unclaimed_usd` and warning were both gated
# on unclaimed *dollars*, which are zero whenever the trailing lines are non-billable —
# had nothing in the record to give it away, and this line supplied the missing seconds
# itself rather than catching their absence.
undur="$(field "$PLANNING_A" "d['sessions'][0]['unclaimed_duration_s']")"
check "5f. the unclaimed span is recorded as unclaimed_duration_s, not inferred (got ${undur:-<absent>})" \
  "[ \"$undur\" = 9000 ]"
dur_sum="$(python3 -c "print(int('$dur_a')+int('$dur_b')+int('$dur_c')+int('$dur_d')+int('$undur'))" 2>/dev/null)"
check "5g. the four apportioned durations plus the recorded unclaimed span sum to 45000" "[ \"$dur_sum\" = 45000 ]"

exp_started="$(python3 -c "from datetime import datetime, timezone; print(datetime(2026,6,1,8,0,0,tzinfo=timezone.utc).isoformat())")"
exp_ended="$(python3 -c "from datetime import datetime, timezone; print(datetime(2026,6,1,20,30,0,tzinfo=timezone.utc).isoformat())")"
st_a="$(field "$PLANNING_A" "d['sessions'][0]['started_at']")"
st_b="$(field "$PLANNING_B" "d['sessions'][0]['started_at']")"
st_c="$(field "$PLANNING_C" "d['sessions'][0]['started_at']")"
st_d="$(field "$PLANNING_D" "d['sessions'][0]['started_at']")"
en_a="$(field "$PLANNING_A" "d['sessions'][0]['ended_at']")"
en_b="$(field "$PLANNING_B" "d['sessions'][0]['ended_at']")"
en_c="$(field "$PLANNING_C" "d['sessions'][0]['ended_at']")"
en_d="$(field "$PLANNING_D" "d['sessions'][0]['ended_at']")"
check "5h. started_at is the session's own first instant on all four entries, not the share's" \
  "[ \"$st_a\" = '$exp_started' ] && [ \"$st_b\" = '$exp_started' ] && [ \"$st_c\" = '$exp_started' ] && [ \"$st_d\" = '$exp_started' ]"
check "5i. ended_at is the session's own last instant on all four entries, not the share's" \
  "[ \"$en_a\" = '$exp_ended' ] && [ \"$en_b\" = '$exp_ended' ] && [ \"$en_c\" = '$exp_ended' ] && [ \"$en_d\" = '$exp_ended' ]"

# ── 6. a session with one claimant is untouched (GREEN today, must stay green) ────────
capture share-solo > "$TMP/capture-solo.txt"

has_share_basis="$(field "$PLANNING_SOLO" "'share_basis' in d['sessions'][0]")"
has_session_cost="$(field "$PLANNING_SOLO" "'session_cost_usd' in d['sessions'][0]")"
has_session_duration="$(field "$PLANNING_SOLO" "'session_duration_s' in d['sessions'][0]")"
has_unclaimed="$(field "$PLANNING_SOLO" "'unclaimed_usd' in d['sessions'][0]")"
check "6a. a solo session's entry has no share_basis" "[ \"$has_share_basis\" = False ]"
check "6b. a solo session's entry has no session_cost_usd" "[ \"$has_session_cost\" = False ]"
check "6c. a solo session's entry has no session_duration_s" "[ \"$has_session_duration\" = False ]"
check "6d. a solo session's entry has no unclaimed_usd" "[ \"$has_unclaimed\" = False ]"

no_share_fields_in_priced="$(field "$PLANNING_SOLO" "all('share' not in p and 'full_cost_usd' not in p for p in d['priced'])")"
check "6e. no priced[] row carries share or full_cost_usd" "[ \"$no_share_fields_in_priced\" = True ]"

solo_dur="$(field "$PLANNING_SOLO" "d['sessions'][0]['duration_s']")"
check "6f. duration_s equals ended_at - started_at (a single-response session spans 0s)" "[ \"$solo_dur\" = 0 ]"

solo_total="$(field "$PLANNING_SOLO" "d['cost_usd']['total']")"
solo_priced_sum="$(field "$PLANNING_SOLO" "sum(p['cost_usd'] for p in d['priced'])")"
check "6g. cost_usd.total is the whole transcript's cost — no share subtracted" "close_enough '$solo_total' '$solo_priced_sum'"

# ── 7. a response straddling a claim boundary is billed once, to its first line's owners ─
# 58% of real responses span more than one timestamp (several content-block lines for one
# API response). r2's first line — first in *file* order, which is what
# `iter_billable_messages_at` keys on — is the 12:30 one written in the fixture above, and
# 12:30 is inside share-b's window, so r2 belongs to {share-a, share-b}. This appended
# second line lands at 11:59:59.500, before share-b's `from` of 12:00, where the ownership
# set is {share-a} alone. The two lines therefore sit in *different* ownership stretches,
# which is the whole point: an implementation that buckets lines by window and dedups
# within each bucket bills r2 once per bucket (share-a gains a whole extra 4000 tokens),
# and one that dates a response by its *last* line instead of its first hands all 4000 to
# share-a and none to share-b. Both show up as a change in 7b/7c, whose expected values
# are phase 2's — a correct walk bills r2 exactly once, split between a and b, so nothing
# moves at all.
session_line "$SESSION" "$AT" "$BRANCH" "r2" "$MODEL" "2026-06-01T11:59:59.500Z" 0 4000 0 0 0 \
  >> "$PROJECTS/$SESSION.jsonl"

recapture share-a > "$TMP/capture-a3.txt"
recapture share-b > "$TMP/capture-b3.txt"
recapture share-c > "$TMP/capture-c3.txt"
recapture share-d > "$TMP/capture-d3.txt"

cost_a2="$(field "$PLANNING_A" "d['cost_usd']['total']")"
cost_b2="$(field "$PLANNING_B" "d['cost_usd']['total']")"
cost_c2="$(field "$PLANNING_C" "d['cost_usd']['total']")"
cost_d2="$(field "$PLANNING_D" "d['cost_usd']['total']")"
session_cost2="$(field "$PLANNING_A" "d['sessions'][0]['session_cost_usd']")"
unclaimed2="$(field "$PLANNING_A" "d['sessions'][0]['unclaimed_usd']")"
shares_sum2="$(python3 -c "print(float('$cost_a2')+float('$cost_b2')+float('$cost_c2')+float('$cost_d2')+float('$unclaimed2'))" 2>/dev/null)"
check "7a. the sum invariant from (1) still holds after a boundary-straddling duplicate line" \
  "close_enough '$shares_sum2' '$session_cost2'"
check "7b. share-a is not billed r2 twice, nor billed all of it by its later line" "close_enough '$cost_a2' '$cost_a'"
check "7c. share-b keeps its half of r2 — the first line's owners, not the last line's" "close_enough '$cost_b2' '$cost_b'"

# ── 8. the unclaimed remainder is reported, not silently dropped ──────────────────────
# Reads the phase-1 capture output — the unclaimed remainder (r5, always after every
# claimant's `to`) is unaffected by phase 7's duplicate r2 line, so nothing here needs a
# fresh capture; see the header note in each phase above about not re-running one.
check "8a. capture output names the session in an unclaimed-remainder warning" \
  "grep -q '$SESSION' \"$TMP\"/capture-a.txt \"$TMP\"/capture-b.txt \"$TMP\"/capture-c.txt \"$TMP\"/capture-d.txt \"$TMP\"/capture-a2.txt"

exp_unclaimed="$(python3 -c "print(800/25800*float('$session_cost'))" 2>/dev/null)"
check "8b. unclaimed_usd is the 800/25800 share of the session cost" "close_enough '$unclaimed' '$exp_unclaimed'"

# 8c. and when there is no head, that warning is the sentence it always was. Ruling 3:
# "the tail's sentence stays as it is when the remainder is all tail". Phase 1's session
# has no head to name — share-a's window is eight hours, so its bound (02:00) is four
# hours before r0 and r0 is paid — and its whole remainder is r5, past every `to`. The
# head branch must not fire on it, and the `elif`'s wording must be byte-for-byte the
# pre-bound one. Nothing above reads it; without this, that branch could say anything.
check "8c. with no head the warning is the old tail sentence and carries no head clause" \
  "grep -q 'unclaimed by any feature — widen a claimant' \"$TMP/capture-a.txt\" \
     && grep -q 'to have it counted' \"$TMP/capture-a.txt\" \
     && ! grep -q 'opening stretch' \"$TMP/capture-a.txt\""

# ── 9. a claimant whose own window is empty is never paid the head ────────────────────
# `share-empty`'s window runs backwards (09:00 -> 03:00), so `check_empty_window` calls it
# proven to match nothing and promises it captures $0.00. It pins the session by id, which
# admits it past window matching entirely — so its window is never asked to select
# anything. Its `from` (09:00) sorts earliest of the five claims and still falls after r0
# (08:00), which is exactly the shape the head-stretch fallback pays: ranking on `from`
# alone, it hands r0 and the 08:00-09:00 opening span to a claim proven to own none of it.
# Compared against phase 7's figures because the duplicate r2 line is still in the
# transcript.
write_manifest share-empty "2026-06-01T09:00:00Z" "2026-06-01T03:00:00Z" "$SESSION"
PLANNING_EMPTY="$AT/self/features/share-empty/planning.json"

capture   share-empty > "$TMP/capture-empty.txt"
recapture share-a     > "$TMP/capture-a4.txt"
recapture share-b     > "$TMP/capture-b4.txt"
recapture share-c     > "$TMP/capture-c4.txt"
recapture share-d     > "$TMP/capture-d4.txt"

cost_empty="$(field "$PLANNING_EMPTY" "d['cost_usd']['total']")"
check "9a. an empty-window claimant's cost_usd.total is 0.00 — it owns no part of the session"   "close_enough '$cost_empty' '0'"

cost_a4="$(field "$PLANNING_A" "d['cost_usd']['total']")"
check "9b. share-a still owns the head — its total is unchanged by the empty claimant"   "close_enough '$cost_a4' '$cost_a2'"

cost_b4="$(field "$PLANNING_B" "d['cost_usd']['total']")"
cost_c4="$(field "$PLANNING_C" "d['cost_usd']['total']")"
cost_d4="$(field "$PLANNING_D" "d['cost_usd']['total']")"
check "9c. share-b is unchanged by the empty claimant" "close_enough '$cost_b4' '$cost_b2'"
check "9d. share-c is unchanged by the empty claimant" "close_enough '$cost_c4' '$cost_c2'"
check "9e. share-d is unchanged by the empty claimant" "close_enough '$cost_d4' '$cost_d2'"

session_cost4="$(field "$PLANNING_A" "d['sessions'][0]['session_cost_usd']")"
unclaimed4="$(field "$PLANNING_A" "d['sessions'][0]['unclaimed_usd']")"
shares_sum4="$(python3 -c "print(float('$cost_a4')+float('$cost_b4')+float('$cost_c4')+float('$cost_d4')+float('$cost_empty')+float('$unclaimed4'))" 2>/dev/null)"
check "9f. the sum invariant still holds with a fifth, empty-window claimant"   "close_enough '$shares_sum4' '$session_cost4'"

dur_empty="$(field "$PLANNING_EMPTY" "d['sessions'][0]['duration_s'] if d['sessions'] else 0")"
check "9g. an empty-window claimant's apportioned duration_s is 0 — no part of the head span"   "[ \"$dur_empty\" = 0 ] || [ \"$dur_empty\" = 0.0 ]"

check "9h. capture output warns that the empty window matches nothing" \
  "grep -q 'session_window is empty' \"$TMP/capture-empty.txt\""

# ── 10. an empty window earlier than the session itself does not destroy the head ─────
# The same defect from its other side. `share-empty-2` opens at 05:00, before the session's
# own first response — so with it in the ranking pool no instant is "before every `from`"
# any more, the fallback matches nothing, and the head it should have handed share-a falls
# to the unclaimed remainder instead. Nobody is overpaid here; the legitimate earliest
# claimant is silently underpaid, which is the harder failure to notice.
write_manifest share-empty-2 "2026-06-01T05:00:00Z" "2026-06-01T03:00:00Z" "$SESSION"
PLANNING_EMPTY2="$AT/self/features/share-empty-2/planning.json"

capture   share-empty-2 > "$TMP/capture-empty2.txt"
recapture share-a       > "$TMP/capture-a5.txt"
recapture share-empty   > "$TMP/capture-empty-b.txt"

cost_empty2="$(field "$PLANNING_EMPTY2" "d['cost_usd']['total']")"
check "10a. the second empty-window claimant's cost_usd.total is 0.00" \
  "close_enough '$cost_empty2' '0'"

cost_a5="$(field "$PLANNING_A" "d['cost_usd']['total']")"
check "10b. share-a still owns the head — an empty window opening before the session does not strand it" \
  "close_enough '$cost_a5' '$cost_a2'"

unclaimed5="$(field "$PLANNING_A" "d['sessions'][0]['unclaimed_usd']")"
check "10c. the unclaimed remainder is unchanged — the head did not fall into it" \
  "close_enough '$unclaimed5' '$unclaimed4'"

# ── 11. an empty claim elsewhere does not flip a solo session onto the share path ──────
# The costliest shape of the same defect. `share-solo`'s session has exactly one real
# claimant, so it must be priced whole and carry no share fields at all (phase 6). A
# second feature pinning it with a backwards window can own no part of it — but if it is
# counted as a claimant anyway, `len(intervals) <= 1` is false, the share path engages,
# and share-solo silently loses everything past its own `to` to the unclaimed remainder.
# A single malformed manifest anywhere in either corpus would do it, to any feature.
write_manifest share-solo-empty "2026-06-01T07:00:00Z" "2026-06-01T06:00:00Z" "$SESSION_SOLO"
capture   share-solo-empty > "$TMP/capture-solo-empty.txt"
recapture share-solo       > "$TMP/capture-solo2.txt"

solo_basis2="$(field "$PLANNING_SOLO" "'share_basis' in d['sessions'][0]")"
check "11a. share-solo is still unshared — an empty claim elsewhere is not a claimant" \
  "[ \"$solo_basis2\" = False ]"
solo_total2="$(field "$PLANNING_SOLO" "d['cost_usd']['total']")"
check "11b. ...and it still carries the whole session's cost, not a share of it" \
  "close_enough '$solo_total2' '$solo_total'"
solo_dur2="$(field "$PLANNING_SOLO" "d['sessions'][0]['duration_s']")"
check "11c. ...and its duration is untouched" "[ \"$solo_dur2\" = \"$solo_dur\" ]"
check "11d. capture names the offending claim rather than dropping it silently" \
  "grep -q 'empty window' \"$TMP/capture-solo2.txt\""

# ── 12. what lies outside a single-claimant session's window is quantified ────────────
# `shared-session-share` deliberately left a session nobody else claims priced in full,
# however far it outran its `to` — slicing it would trade a disclosed over-count for a
# silent under-count. The disclosure was `may span the window boundary` and it said
# nothing about size. `share-outside` is that shape: two responses, 1000 tokens inside
# the window and 3000 after it, so the dollars past `to` are exactly three quarters of
# the session's cost and a warning that named the whole session, or only the part inside,
# would print a different figure.
#
# Selected by BRANCH, not by pin, since cost-capture-collisions: the sole-claimant ruling
# (that feature's README, "The sole-claimant cut: decided") cuts a PINNED session to its
# window whatever the number of claimants, and keeps billing a branch-selected one whole.
# This phase pinned the session until then; what it asserts — the unshared path's
# disclosure, `counted in full` — is now the branch route's alone, and phase 21 is the
# pinned twin, asserting the cut. Its own branch, so it selects no other fixture session.
SESSION_OUT="44444444-0000-0000-0000-000000000004"
OUTSIDE_BRANCH="outsideBranch"
{
  session_line "$SESSION_OUT" "$AT" "$OUTSIDE_BRANCH" "o0" "$MODEL" "2026-06-01T10:00:00.000Z" 0 1000 0 0 0
  session_line "$SESSION_OUT" "$AT" "$OUTSIDE_BRANCH" "o1" "$MODEL" "2026-06-01T14:00:00.000Z" 0 3000 0 0 0
} > "$PROJECTS/$SESSION_OUT.jsonl"
write_manifest share-outside "2026-06-01T09:00:00Z" "2026-06-01T12:00:00Z" - "$OUTSIDE_BRANCH"
PLANNING_OUT="$AT/self/features/share-outside/planning.json"
capture share-outside > "$TMP/capture-outside.txt"

out_total="$(field "$PLANNING_OUT" "d['cost_usd']['total']")"
out_shared="$(field "$PLANNING_OUT" "'share_basis' in d['sessions'][0]")"
check "12a. share-outside's session has exactly one claimant — the unshared path" "[ \"$out_shared\" = False ]"
check "12b. the boundary warning fires and names the session" \
  "grep -q 'may span the window boundary' \"$TMP/capture-outside.txt\" && grep -q '$SESSION_OUT' \"$TMP/capture-outside.txt\""
# The printed figure, read back numerically rather than as a formatted string, so a
# rounding difference in the last place is not a failure and an absent figure is.
got_dollars="$(sed -n 's/.*); \$\([0-9][0-9.]*\) and .*/\1/p' "$TMP/capture-outside.txt" | head -1)"
check "12c. ... quantifying the dollars at or after to (3/4 of the session; got \$${got_dollars:-<none>})" \
  "python3 -c \"import sys; sys.exit(0 if abs(float('${got_dollars:-nan}') - 0.75*float('$out_total')) < 1e-4 else 1)\" 2>/dev/null"
check "12d. ... and the seconds, 14:00 less the 12:00 bound" "grep -q '7200s' \"$TMP/capture-outside.txt\""
check "12e. ... and that they were counted in full, this feature being the only claimant" \
  "grep -q 'counted in full' \"$TMP/capture-outside.txt\""
# The figure is prose: the session is still priced whole, so cost_usd.total strictly
# exceeds the part past `to`. Priced any other way this comparison flips.
check "12f. cost_usd.total still counts them — the single-claimant path is not sliced" \
  "python3 -c \"import sys; sys.exit(0 if float('$out_total') > float('${got_dollars:-nan}') else 1)\" 2>/dev/null"
# The other branch of the same sentence: on the share path those responses are already
# excluded by the split, so the warning must not claim they were counted. share-a's
# window closes at 18:00 and the session runs to 20:30.
check "12g. on the share path the same warning says they are not counted" \
  "grep -q 'may span the window boundary' \"$TMP/capture-a2.txt\" && grep -q 'not counted' \"$TMP/capture-a2.txt\""

# ── 13. a claimant whose `to` moves earlier loses the responses past it ───────────────
# `feature-capture.sh` stamps `to` from evidence instead of from its own wall clock,
# and `manifest.py set-window-to --tighten` is the repair for a bound already written.
# share-d's window is 16:00-18:00 and its only response is r4 at 16:30; tightening the
# bound to 16:15 must leave it owning nothing, with the session's own cost still whole
# and the part it gave up going to the claimants that still cover 16:30.
python3 -B "$AT/analysis/manifest.py" --self share-d set-window-to --tighten "2026-06-01T16:15:00Z" \
  > "$TMP/tighten-d.txt" 2>&1
check "13a. set-window-to --tighten moves share-d's bound earlier, printing old then new" \
  "grep -q '2026-06-01T18:00:00Z -> 2026-06-01T16:15:00Z' \"$TMP/tighten-d.txt\""

recapture share-a > "$TMP/capture-a6.txt"
recapture share-b > "$TMP/capture-b6.txt"
recapture share-c > "$TMP/capture-c6.txt"
recapture share-d > "$TMP/capture-d6.txt"

cost_a6="$(field "$PLANNING_A" "d['cost_usd']['total']")"
cost_b6="$(field "$PLANNING_B" "d['cost_usd']['total']")"
cost_c6="$(field "$PLANNING_C" "d['cost_usd']['total']")"
cost_d6="$(field "$PLANNING_D" "d['cost_usd']['total']")"
check "13b. share-d owns nothing once its bound precedes its only response" "close_enough '$cost_d6' '0'"
check "13c. share-c picks up the part share-d gave up — the tighten really moved money" \
  "python3 -c \"import sys; sys.exit(0 if float('$cost_c6') > float('$cost_c4') else 1)\" 2>/dev/null"

session_cost6="$(field "$PLANNING_A" "d['sessions'][0]['session_cost_usd']")"
unclaimed6="$(field "$PLANNING_A" "d['sessions'][0]['unclaimed_usd']")"
shares_sum6="$(python3 -c "print(float('$cost_a6')+float('$cost_b6')+float('$cost_c6')+float('$cost_d6')+float('$unclaimed6'))" 2>/dev/null)"
check "13d. the sum invariant from (1) survives the tightened bound" "close_enough '$shares_sum6' '$session_cost6'"

# ── 14. a quantity of nothing is not a disclosure ─────────────────────────────────────
# The boundary warning fires on the session's last LINE being past `to`, while the
# quantity counts billable RESPONSES at or after it. A trailing user line — the shape the
# last instant of a real transcript has more often than not — puts the two out of step:
# nothing billable is out there and the overrun is under a second, so the quantified
# sentence would assert a measurement of nothing ($0.0000 and 0s) where the qualitative
# one it replaced said something true. `share-quiet` is exactly that shape: one response
# well inside the window, and half a second past `to` an unbilled user line. Branch-selected
# for phase 12's reason: a pin would now cut that half-second off rather than disclose it.
SESSION_QUIET="55555555-0000-0000-0000-000000000005"
QUIET_BRANCH="quietBranch"
{
  session_line "$SESSION_QUIET" "$AT" "$QUIET_BRANCH" "q0" "$MODEL" "2026-06-01T10:00:00.000Z" 0 1000 0 0 0
  user_line "2026-06-01T12:00:00.500Z"
} > "$PROJECTS/$SESSION_QUIET.jsonl"
write_manifest share-quiet "2026-06-01T09:00:00Z" "2026-06-01T12:00:00Z" - "$QUIET_BRANCH"
PLANNING_QUIET="$AT/self/features/share-quiet/planning.json"
capture share-quiet > "$TMP/capture-quiet.txt"

quiet_shared="$(field "$PLANNING_QUIET" "'share_basis' in d['sessions'][0]")"
check "14a. share-quiet's session has exactly one claimant — the unshared path, as in 12" "[ \"$quiet_shared\" = False ]"
check "14b. the boundary warning still fires and names the session — its last line IS past to" \
  "grep -q 'may span the window boundary' \"$TMP/capture-quiet.txt\" && grep -q '$SESSION_QUIET' \"$TMP/capture-quiet.txt\""
# Read back the way 12c reads the figure it wants present; here its absence is the
# assertion, so a formatted $0.0000 fails rather than passing as "zero is zero anyway".
quiet_dollars="$(sed -n 's/.*); \$\([0-9][0-9.]*\) and .*/\1/p' "$TMP/capture-quiet.txt" | head -1)"
check "14c. ... with no dollar figure at all (got \$${quiet_dollars:-<none>})" '[[ -z "$quiet_dollars" ]]'
check "14d. ... saying instead that no billable response falls past to" \
  "grep -q 'no billable response' \"$TMP/capture-quiet.txt\""
quiet_total="$(field "$PLANNING_QUIET" "d['cost_usd']['total']")"
check "14e. ... and the session is still priced whole, the warning being prose (got \$${quiet_total:-<none>})" \
  "python3 -c \"import sys; sys.exit(0 if float('${quiet_total:-nan}') > 0 else 1)\" 2>/dev/null"

# ── 15. the opening stretch is bounded by the earliest claimant's own window length ───
# A fresh session and two fresh claimants, so nothing above is re-run or disturbed. The
# fallback in `share_owners` hands every instant before the earliest `from` to the
# earliest claimant, however far back that reaches — measured on the real session
# `2d8b1236`, a 25-minute feature was paid a 45-hour head. `head_bound` bounds it by that
# claimant's own window length: an instant no further before its `from` than its window
# is long is still the planning that led to it; earlier than that, nobody owns it and it
# falls to the unclaimed remainder exactly as the tail does.
#
# head-a's window is one hour (10:00-11:00), so its bound is 09:00. r0 at 08:00 is two
# hours out and unowned; r1 at 09:30 is inside the hour and still head-a's. Phase 3 above
# is the no-change half: share-a's window is eight hours and its head response two hours
# out, so it is still paid.
SESSION_HEAD="66666666-0000-0000-0000-000000000006"
{
  session_line "$SESSION_HEAD" "$AT" "$BRANCH" "h0" "$MODEL" "2026-06-01T08:00:00.000Z" 0 1000 0 0 0
  session_line "$SESSION_HEAD" "$AT" "$BRANCH" "h1" "$MODEL" "2026-06-01T09:30:00.000Z" 0 2000 0 0 0
  session_line "$SESSION_HEAD" "$AT" "$BRANCH" "h2" "$MODEL" "2026-06-01T10:30:00.000Z" 0 4000 0 0 0
  session_line "$SESSION_HEAD" "$AT" "$BRANCH" "h3" "$MODEL" "2026-06-01T13:00:00.000Z" 0 3000 0 0 0
} > "$PROJECTS/$SESSION_HEAD.jsonl"

write_manifest head-a "2026-06-01T10:00:00Z" "2026-06-01T11:00:00Z" "$SESSION_HEAD"
write_manifest head-b "2026-06-01T12:00:00Z" "2026-06-01T18:00:00Z" "$SESSION_HEAD"
PLANNING_HEAD_A="$AT/self/features/head-a/planning.json"
PLANNING_HEAD_B="$AT/self/features/head-b/planning.json"

capture head-a > "$TMP/capture-head-a.txt"
capture head-b > "$TMP/capture-head-b.txt"

head_session_cost="$(field "$PLANNING_HEAD_A" "d['sessions'][0]['session_cost_usd']")"
cost_head_a="$(field "$PLANNING_HEAD_A" "d['cost_usd']['total']")"
cost_head_b="$(field "$PLANNING_HEAD_B" "d['cost_usd']['total']")"
unclaimed_head="$(field "$PLANNING_HEAD_A" "d['sessions'][0]['unclaimed_usd']")"

# r1 + r2, and not r0: 6000 of the session's 10000 output tokens.
exp_head_a="$(python3 -c "print(6000/10000*float('$head_session_cost'))" 2>/dev/null)"
check "15a. head-a's total is r1 + r2 — r0, two hours before a one-hour window, is not in it" \
  "close_enough '$cost_head_a' '$exp_head_a'"

exp_head_unclaimed="$(python3 -c "print(1000/10000*float('$head_session_cost'))" 2>/dev/null)"
check "15b. unclaimed_usd is exactly r0's share of the session cost (got \$${unclaimed_head:-<absent>})" \
  "close_enough '$unclaimed_head' '$exp_head_unclaimed'"
head_shares_sum="$(python3 -c "print(float('$cost_head_a')+float('$cost_head_b')+float('$unclaimed_head'))" 2>/dev/null)"
check "15b-sum. the two totals plus the remainder equal session_cost_usd" \
  "close_enough '$head_shares_sum' '$head_session_cost'"

exp_head_b="$(python3 -c "print(3000/10000*float('$head_session_cost'))" 2>/dev/null)"
check "15c. head-b's total is r3 alone — the bound moves nothing on the later claimant" \
  "close_enough '$cost_head_b' '$exp_head_b'"

# 08:00-09:00 unowned (before head-a's bound) plus the uncovered 11:00-12:00 gap between
# the two windows; head-a's own share of the span is 09:00-11:00.
dur_head_a="$(field "$PLANNING_HEAD_A" "d['sessions'][0]['duration_s']")"
dur_head_b="$(field "$PLANNING_HEAD_B" "d['sessions'][0]['duration_s']")"
undur_head="$(field "$PLANNING_HEAD_A" "d['sessions'][0]['unclaimed_duration_s']")"
sdur_head="$(field "$PLANNING_HEAD_A" "d['sessions'][0]['session_duration_s']")"
check "15d. head-a's apportioned duration_s is 09:00-11:00 = 7200 (got ${dur_head_a:-<absent>})" \
  "[ \"$dur_head_a\" = 7200 ]"
check "15d-unclaimed. unclaimed_duration_s is the 3600 before head-a's bound plus the 3600 gap (got ${undur_head:-<absent>})" \
  "[ \"$undur_head\" = 7200 ]"
head_dur_sum="$(python3 -c "print(int('$dur_head_a')+int('$dur_head_b')+int('$undur_head'))" 2>/dev/null)"
check "15d-sum. the apportioned spans plus the remainder sum to session_duration_s (18000)" \
  "[ \"$head_dur_sum\" = 18000 ] && [ \"$sdur_head\" = 18000 ]"

# 15e. the disclosure. The head is not the tail and its remedies are not the tail's:
# widening a `to` bound cannot reach backwards, and `from` has no `set-window-to`.
head_warn_dollars="$(sed -n 's/.*of which \$\([0-9][0-9.]*\) (.*/\1/p' "$TMP/capture-head-a.txt" | head -1)"
check "15e. the unclaimed warning quantifies the head's dollars, r0's share (got \$${head_warn_dollars:-<none>})" \
  "python3 -c \"import sys; sys.exit(0 if abs(float('${head_warn_dollars:-nan}') - float('$exp_head_unclaimed')) < 1e-4 else 1)\" 2>/dev/null"
check "15e-seconds. ... and the head's seconds, separately from the rest's" \
  "grep -q '(3600s) is the opening stretch' \"$TMP/capture-head-a.txt\""
check "15e-rest. ... and what is left after it, the 3600s gap that is not head" \
  "grep -q '(3600s) is the rest' \"$TMP/capture-head-a.txt\""
check "15e-remedy-pin. ... naming the pin remedy for the head" \
  "grep -q 'pin the session to the feature that planning belongs to' \"$TMP/capture-head-a.txt\""
# The head's second remedy has a tool now (design §4), and the warning hands it over
# ready to run: the command, the earliest claimant's slug, the instant to move `from` to
# — the session's own first instant, which is the whole of the head and the earliest bound
# `set-window-from` will accept — and the session id it is being moved over. RED against
# the sentence this replaced, which said "move the earliest claimant's `from` back by
# hand (there is no `set-window-to` for `from`)": the one edit every manifest says not to
# make, offered because there was nothing else to offer.
check "15e-remedy-from. ... and the from remedy as the command that performs it, with slug, instant and session" \
  "grep -q 'set-window-from 2026-06-01T08:00:00Z --session $SESSION_HEAD' \"$TMP/capture-head-a.txt\" \
     && grep -q 'manifest.py \[--self\] head-a set-window-from' \"$TMP/capture-head-a.txt\""
check "15e-remedy-by-hand. ... and no longer tells the reader to edit the manifest by hand" \
  "! grep -q 'back by hand' \"$TMP/capture-head-a.txt\""

# 15f. an earliest claimant still in flight keeps the unbounded head. Its `to` is null
# until `feature-capture.sh` stamps it, and a window with no end has no length to bound by;
# the capture that follows the stamp applies the bound. head-a then owns r0 and r1
# outright, r2, and half of r3 (which head-b's window also covers): 8500 of 10000.
write_manifest head-a "2026-06-01T10:00:00Z" null "$SESSION_HEAD"
recapture head-a > "$TMP/capture-head-a2.txt"
recapture head-b > "$TMP/capture-head-b2.txt"

head_session_cost_f="$(field "$PLANNING_HEAD_A" "d['sessions'][0]['session_cost_usd']")"
cost_head_a_f="$(field "$PLANNING_HEAD_A" "d['cost_usd']['total']")"
has_unclaimed_f="$(field "$PLANNING_HEAD_A" "'unclaimed_usd' in d['sessions'][0]")"
exp_head_a_f="$(python3 -c "print(8500/10000*float('$head_session_cost_f'))" 2>/dev/null)"
check "15f. an in-flight earliest claimant is still paid r0 — the unbounded head is today's behaviour" \
  "close_enough '$cost_head_a_f' '$exp_head_a_f'"
check "15f-unclaimed. ... and unclaimed_usd holds none of it" "[ \"$has_unclaimed_f\" = False ]"

# The seconds side of the same exemption. This is the branch where `partition_seconds`
# gets `head_edge = None` and adds no cut point at all, so it is where "the dollars and
# the seconds cannot disagree" is least protected — and 15f above asserts only dollars.
# Derived from the same fixture: 08:00-10:00 (the unbounded head) and 10:00-12:00 (its own
# open-ended window) are head-a's whole, and the 12:00-13:00 stretch is halved with
# head-b — 7200 + 7200 + 1800 = 16200, with nothing left over.
#
# The exemption is the CAPTURING feature's alone, which is what head-b's own record says
# below. head-a is in flight and its `branches` (`$MANIFEST_BRANCH`) match no transcript,
# so from head-b's side it is an open co-claimant with no branch evidence:
# `build_claimant_index` can derive no provisional bound for it, its window is empty and
# the empty-claim rule drops it, naming it (15f-open-no-evidence). head-b is then the
# session's only claimant and is priced and timed whole, which is the unshared path and
# not a share of 1800s. Before design §2 this read 1800, head-a's `to: null` being taken
# at face value — the in-flight feature claiming to the end of every transcript, which is
# the defect that rule removes.
dur_head_a_f="$(field "$PLANNING_HEAD_A" "d['sessions'][0]['duration_s']")"
dur_head_b_f="$(field "$PLANNING_HEAD_B" "d['sessions'][0]['duration_s']")"
has_undur_f="$(field "$PLANNING_HEAD_A" "'unclaimed_duration_s' in d['sessions'][0]")"
shared_head_b_f="$(field "$PLANNING_HEAD_B" "'share_basis' in d['sessions'][0]")"
check "15f-duration. ... and the seconds follow the dollars: head-a's duration_s is the unbounded 16200 (got ${dur_head_a_f:-<absent>})" \
  "[ \"$dur_head_a_f\" = 16200 ]"
check "15f-duration-b. ... while head-b, whose open co-claimant has no evidence, owns the session's whole 18000s (got ${dur_head_b_f:-<absent>})" \
  "[ \"$dur_head_b_f\" = 18000 ] && [ \"$shared_head_b_f\" = False ]"
check "15f-open-no-evidence. ... the drop being announced, naming head-a as open with no evidence" \
  "grep -q \"claim 'agentTooling/head-a' on session $SESSION_HEAD is still open\" \"$TMP/capture-head-b2.txt\" \
     && grep -q 'no branch session of its own to bound it by' \"$TMP/capture-head-b2.txt\""
check "15f-duration-unclaimed. ... and no unclaimed_duration_s at all, as no unclaimed_usd" \
  "[ \"$has_undur_f\" = False ]"

# ── 16. a remainder that is ALL head names no rest, and offers no remedy for one ───────
# The mirror of ruling 3's tail-only sentence, which the head branch did not have: when
# the claimants' windows chain over everything after the earliest `from`, the whole
# remainder is the opening stretch, `rest` is $0.0000 and 0s, and the reader was handed
# the "widen a `to` bound" remedy for nothing at all — the remedy that provably cannot
# reach a head, since no `to` grows backwards. That shape is not exotic: one claimant
# whose window covers the session's last instant is the common case.
#
# A fresh session and two fresh claimants, chained end to end at 11:00 (`in_window` is
# half-open, so `to == from` leaves no gap) and running past the last response, so the
# only unowned instants in the span are the 08:00-09:00 before allhead-a's bound.
SESSION_ALLHEAD="77777777-0000-0000-0000-000000000007"
{
  session_line "$SESSION_ALLHEAD" "$AT" "$BRANCH" "n0" "$MODEL" "2026-06-01T08:00:00.000Z" 0 1000 0 0 0
  session_line "$SESSION_ALLHEAD" "$AT" "$BRANCH" "n1" "$MODEL" "2026-06-01T10:30:00.000Z" 0 2000 0 0 0
  session_line "$SESSION_ALLHEAD" "$AT" "$BRANCH" "n2" "$MODEL" "2026-06-01T13:00:00.000Z" 0 3000 0 0 0
} > "$PROJECTS/$SESSION_ALLHEAD.jsonl"

write_manifest allhead-a "2026-06-01T10:00:00Z" "2026-06-01T11:00:00Z" "$SESSION_ALLHEAD"
write_manifest allhead-b "2026-06-01T11:00:00Z" "2026-06-01T14:00:00Z" "$SESSION_ALLHEAD"
PLANNING_ALLHEAD_A="$AT/self/features/allhead-a/planning.json"

capture allhead-a > "$TMP/capture-allhead-a.txt"
capture allhead-b > "$TMP/capture-allhead-b.txt"

allhead_session_cost="$(field "$PLANNING_ALLHEAD_A" "d['sessions'][0]['session_cost_usd']")"
allhead_unclaimed="$(field "$PLANNING_ALLHEAD_A" "d['sessions'][0]['unclaimed_usd']")"
allhead_undur="$(field "$PLANNING_ALLHEAD_A" "d['sessions'][0]['unclaimed_duration_s']")"
# The fixture's own premise, asserted before the wording is: the remainder is 08:00-09:00
# and nothing else. Without this the two negative greps below could pass on a session that
# simply has no head, and the whole phase would be vacuous.
check "16a. the remainder really is all head — unclaimed_duration_s is the 3600 before the bound (got ${allhead_undur:-<absent>})" \
  "[ \"$allhead_undur\" = 3600 ]"
exp_allhead_unclaimed="$(python3 -c "print(1000/6000*float('$allhead_session_cost'))" 2>/dev/null)"
check "16a-usd. ... and unclaimed_usd is n0's share alone" \
  "close_enough '$allhead_unclaimed' '$exp_allhead_unclaimed'"

check "16b. the warning still names the opening stretch and its seconds" \
  "grep -q '(3600s) is the opening stretch' \"$TMP/capture-allhead-a.txt\""
check "16c. ... and does not report a rest of nothing" \
  "! grep -q 'is the rest' \"$TMP/capture-allhead-a.txt\""
check "16d. ... nor hand the reader the remedy for that nothing" \
  "! grep -q 'For the rest' \"$TMP/capture-allhead-a.txt\""
check "16e. ... while the head's own two remedies are named as before" \
  "grep -q 'the session to the feature that planning belongs to' \"$TMP/capture-allhead-a.txt\" \
     && grep -q 'set-window-from 2026-06-01T08:00:00Z --session $SESSION_ALLHEAD' \"$TMP/capture-allhead-a.txt\""

# ── 17. the bound's edge is inclusive: an instant exactly ON it is still paid ──────────
# Ruling 1 is `min_from - moment <= to - from`, so `head_bound` is the earliest payable
# instant and not the first unpayable one. Nothing pinned that: flipping either `<` to
# `<=` (in `share_owners` or in `is_unpaid_head`) moved both the dollars and the seconds
# and left every check above green — the classic off-by-one on the one boundary this
# whole feature is about.
#
# A fresh session again, since a fifth response on the phase-15 session would re-base
# every token fraction in 15a-15f. edge-a's window is one hour (10:00-11:00), so its bound
# is 09:00 exactly, and e0 sits on it. The bound is also the session's start, so
# `partition_seconds` adds no cut point for it (`start < head_edge < end` is false) and
# the 09:00-10:00 segment is judged at 09:00 by the fallback itself.
SESSION_EDGE="88888888-0000-0000-0000-000000000008"
{
  session_line "$SESSION_EDGE" "$AT" "$BRANCH" "e0" "$MODEL" "2026-06-01T09:00:00.000Z" 0 1000 0 0 0
  session_line "$SESSION_EDGE" "$AT" "$BRANCH" "e1" "$MODEL" "2026-06-01T10:30:00.000Z" 0 2000 0 0 0
  session_line "$SESSION_EDGE" "$AT" "$BRANCH" "e2" "$MODEL" "2026-06-01T13:00:00.000Z" 0 3000 0 0 0
} > "$PROJECTS/$SESSION_EDGE.jsonl"

write_manifest edge-a "2026-06-01T10:00:00Z" "2026-06-01T11:00:00Z" "$SESSION_EDGE"
write_manifest edge-b "2026-06-01T11:00:00Z" "2026-06-01T18:00:00Z" "$SESSION_EDGE"
PLANNING_EDGE_A="$AT/self/features/edge-a/planning.json"
PLANNING_EDGE_B="$AT/self/features/edge-b/planning.json"

capture edge-a > "$TMP/capture-edge-a.txt"
capture edge-b > "$TMP/capture-edge-b.txt"

edge_session_cost="$(field "$PLANNING_EDGE_A" "d['sessions'][0]['session_cost_usd']")"
cost_edge_a="$(field "$PLANNING_EDGE_A" "d['cost_usd']['total']")"
dur_edge_a="$(field "$PLANNING_EDGE_A" "d['sessions'][0]['duration_s']")"
has_unclaimed_e="$(field "$PLANNING_EDGE_A" "'unclaimed_usd' in d['sessions'][0]")"
has_undur_e="$(field "$PLANNING_EDGE_A" "'unclaimed_duration_s' in d['sessions'][0]")"

# e0 + e1: 3000 of the session's 6000 output tokens. Under a `<=` bound e0 falls to the
# remainder and this reads 2000/6000.
exp_edge_a="$(python3 -c "print(3000/6000*float('$edge_session_cost'))" 2>/dev/null)"
check "17a. a response landing exactly on head_bound is paid to the earliest claimant" \
  "close_enough '$cost_edge_a' '$exp_edge_a'"
# [09:00, 10:00) — the segment the bound opens — plus edge-a's own window. Under a `<=`
# bound the first of those two is unclaimed and this reads 3600.
check "17b. ... and the segment from the bound to its from is in its duration_s: 7200 (got ${dur_edge_a:-<absent>})" \
  "[ \"$dur_edge_a\" = 7200 ]"
check "17c. ... so nothing on this session is unclaimed, in dollars or in seconds" \
  "[ \"$has_unclaimed_e\" = False ] && [ \"$has_undur_e\" = False ]"

# ── 18. an open co-claimant is bounded by its own evidence ────────────────────────────
# Design §2. A feature that has not been captured carries `to: null`, and read as written
# that is a claim running to the end of every transcript: on a shared coordinator the
# in-flight feature took an equal share of every response from its `from` onwards, however
# long the session ran afterwards. `build_claimant_index` bounds it instead by
# `last_branch_instant(slug, ITS OWN features dir, sessions_dir)` — the identical function
# its own close will call, which is why the two figures agree, which was the objection
# that kept this derivation out.
#
# A fresh day and two fresh sessions, so nothing above is disturbed. `open-cap` is the
# feature being captured; `open-co` is in flight, pins the same session, and has a branch
# session of its own (`$SESSION_OPEN_EVIDENCE`, on `$OPEN_BRANCH`) whose last instant is
# 13:00:00 — so its provisional bound is 13:00:01Z, one second past it, exactly as its own
# capture would stamp. Ownership of the shared session is then o0 to open-cap alone
# (before open-co's `from`), o1 halved, o2 to open-cap alone (past the provisional bound):
# 5000 of 6000 output tokens. Unbounded — the behaviour this replaces — open-co would
# halve o2 as well and open-cap would hold 3500.
SESSION_OPEN="99999999-0000-0000-0000-000000000009"
SESSION_OPEN_EVIDENCE="aaaaaaaa-0000-0000-0000-00000000000a"
OPEN_BRANCH="openCoBranch"
PROVISIONAL_TO="2026-06-03T13:00:01Z"
DRIFTED_TO="2026-06-03T15:00:00Z"
{
  session_line "$SESSION_OPEN" "$AT" "$BRANCH" "o0" "$MODEL" "2026-06-03T10:00:00.000Z" 0 1000 0 0 0
  session_line "$SESSION_OPEN" "$AT" "$BRANCH" "o1" "$MODEL" "2026-06-03T12:00:00.000Z" 0 2000 0 0 0
  session_line "$SESSION_OPEN" "$AT" "$BRANCH" "o2" "$MODEL" "2026-06-03T14:00:00.000Z" 0 3000 0 0 0
} > "$PROJECTS/$SESSION_OPEN.jsonl"
session_line "$SESSION_OPEN_EVIDENCE" "$AT" "$OPEN_BRANCH" "y0" "$MODEL" "2026-06-03T13:00:00.000Z" 0 500 0 0 0 \
  > "$PROJECTS/$SESSION_OPEN_EVIDENCE.jsonl"

write_manifest open-cap "2026-06-03T09:00:00Z" "2026-06-03T18:00:00Z" "$SESSION_OPEN"
write_manifest open-co  "2026-06-03T11:00:00Z" null "$SESSION_OPEN" "$OPEN_BRANCH"
PLANNING_OPEN_CAP="$AT/self/features/open-cap/planning.json"

capture open-cap > "$TMP/capture-open-cap.txt"

open_claimants="$(field "$PLANNING_OPEN_CAP" "d['open_claimants']")"
check "18a. the record names the co-claimant that was open when it was frozen" \
  "[ \"$open_claimants\" = \"['agentTooling/open-co']\" ]"

open_flag="$(field "$PLANNING_OPEN_CAP" "next(e.get('open') for e in d['sessions'][0]['share_basis'] if e['feature']=='agentTooling/open-co')")"
open_prov="$(field "$PLANNING_OPEN_CAP" "next(e.get('provisional_to') for e in d['sessions'][0]['share_basis'] if e['feature']=='agentTooling/open-co')")"
open_to="$(field "$PLANNING_OPEN_CAP" "next(e['to'] for e in d['sessions'][0]['share_basis'] if e['feature']=='agentTooling/open-co')")"
check "18b. its share_basis entry says the claim was open" "[ \"$open_flag\" = True ]"
check "18b-prov. ... and carries the provisional bound derived for it (got ${open_prov:-<absent>})" \
  "[ \"$open_prov\" = '$PROVISIONAL_TO' ]"
check "18b-to. ... which is the bound the split used, one second past its branch session's last instant" \
  "[ \"$open_to\" = '$PROVISIONAL_TO' ]"
check "18b-self. ... while this feature's own claim, whose window is closed, carries neither key" \
  "[ \"\$(field \"$PLANNING_OPEN_CAP\" \"'open' in next(e for e in d['sessions'][0]['share_basis'] if e['feature']=='agentTooling/open-cap')\")\" = False ]"

open_session_cost="$(field "$PLANNING_OPEN_CAP" "d['sessions'][0]['session_cost_usd']")"
cost_open_cap="$(field "$PLANNING_OPEN_CAP" "d['cost_usd']['total']")"
exp_open_cap="$(python3 -c "print(5000/6000*float('$open_session_cost'))" 2>/dev/null)"
# The unbounded reading, for contrast: o2 halved as well. Asserted as NOT the answer, so
# a bound that was derived and then ignored fails here rather than passing on the sum.
exp_open_unbounded="$(python3 -c "print(3500/6000*float('$open_session_cost'))" 2>/dev/null)"
check "18c. the capturing feature's share is the bounded one, 5000/6000 of the session" \
  "close_enough '$cost_open_cap' '$exp_open_cap'"
check "18c-guard. ... and not the 3500/6000 an unbounded open claim would leave it" \
  "! close_enough '$cost_open_cap' '$exp_open_unbounded'"

# ── 19. the annotation says when a stamped bound disagrees with the provisional one ────
# The frozen record above bounded open-co at 13:00:01Z. Everything the corpus-wide
# annotation (`--annotate-frozen`, what feature-capture.sh runs) can say about that
# afterwards is whether the bound open-co's own close eventually stamped agrees. The WARN
# goes to stderr on purpose: feature-capture.sh reads this pass's stdout as a list of
# slugs, one per line.
annotate() { HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self --annotate-frozen 2>&1; }

annotate > "$TMP/annotate-open-1.txt"
check "19a. a claimant still open has stamped nothing to disagree with, and is passed over" \
  "! grep -q 'bounded agentTooling/open-co' \"$TMP/annotate-open-1.txt\""

python3 -B "$AT/analysis/manifest.py" --self open-co set-window-to "$PROVISIONAL_TO" \
  > "$TMP/stamp-open-co.txt" 2>&1
annotate > "$TMP/annotate-open-2.txt"
check "19b. a close that stamps the same bound the capture derived says nothing at all" \
  "! grep -q 'bounded agentTooling/open-co' \"$TMP/annotate-open-2.txt\""

python3 -B "$AT/analysis/manifest.py" --self open-co set-window-to --replace "$DRIFTED_TO" \
  > "$TMP/restamp-open-co.txt" 2>&1
annotate > "$TMP/annotate-open-3.txt"
check "19c. a stamped bound that differs is one WARN naming the record and both bounds" \
  "grep -q 'WARN: open-cap: planning.json bounded agentTooling/open-co at $PROVISIONAL_TO' \"$TMP/annotate-open-3.txt\" \
     && grep -q 'now stamps $DRIFTED_TO' \"$TMP/annotate-open-3.txt\""
check "19d. ... naming --recapture as what moves a frozen figure" \
  "grep 'bounded agentTooling/open-co' \"$TMP/annotate-open-3.txt\" | grep >/dev/null -- '--recapture'"
check "19e. ... exactly once for the record, not once per claim it holds" \
  "[ \"\$(grep -c 'bounded agentTooling/open-co' \"$TMP/annotate-open-3.txt\")\" = 1 ]"

# ── 20. the provisional share is the share the close reports ──────────────────────────
# The point of deriving the bound with the function the close calls: with open-co closed
# at exactly the bound the capture derived for it, a re-capture of open-cap reports the
# same dollars. Nothing else in the fixture moves, so a difference here would be the
# bounding rule disagreeing with itself across the close.
python3 -B "$AT/analysis/manifest.py" --self open-co set-window-to --replace "$PROVISIONAL_TO" \
  > "$TMP/restamp-open-co-2.txt" 2>&1
recapture open-cap > "$TMP/capture-open-cap2.txt"
cost_open_cap_closed="$(field "$PLANNING_OPEN_CAP" "d['cost_usd']['total']")"
check "20a. the share after the co-claimant's close equals the share taken while it was open" \
  "close_enough '$cost_open_cap_closed' '$cost_open_cap'"
check "20b. and the record no longer names an open claimant" \
  "[ \"\$(field \"$PLANNING_OPEN_CAP\" \"d['open_claimants']\")\" = '[]' ]"
check "20c. nor carries open/provisional_to on the claim, the bound now being stamped" \
  "[ \"\$(field \"$PLANNING_OPEN_CAP\" \"any('open' in e for e in d['sessions'][0]['share_basis'])\")\" = False ]"

# ── 21. a PINNED sole claimant is cut to its window ───────────────────────────────────
# cost-capture-collisions, "The sole-claimant cut: decided". A pin claims a session
# regardless of branch, window or cwd, and the sessions it is written for — a design session
# on `main`, a coordinator that did other work too — outrun the feature: cloud-self-gate's
# record carries a 9.7-hour design session for a 14-minute feature because a pin nobody
# else shared was billed whole. Now the single-claimant shortcut is the BRANCH route's
# alone; a pin goes through the same split two claimants do, with the claim set [itself]:
# its responses in [from, to) are its own, the opening stretch is its own as far back as the
# window is long (`head_bound`), and the rest is the disclosed unclaimed remainder.
#
# A fresh day and session, the phase-15 shape with one claimant: `cut-pin` 10:00-11:00 (one
# hour, so the head is paid back to 09:00); k0 08:00/1000 (before the bound — unclaimed),
# k1 09:30/2000 (head — paid), k2 10:30/4000 (window — paid), k3 13:00/3000 (tail —
# unclaimed). So cut-pin owns 6000 of 10000 output tokens and 09:00-11:00 of the
# 08:00-13:00 span. RED on main, which billed all 10000 and the whole 18000s.
# Phase 12 is the branch-selected twin, still billed whole; `cut-open` below is the open
# window, which cuts nothing.
SESSION_CUT="bbbbbbbb-0000-0000-0000-00000000000b"
SESSION_CUT_OPEN="cccccccc-0000-0000-0000-00000000000c"
cut_session() {
  {
    session_line "$1" "$AT" "$BRANCH" "k0" "$MODEL" "2026-06-04T08:00:00.000Z" 0 1000 0 0 0
    session_line "$1" "$AT" "$BRANCH" "k1" "$MODEL" "2026-06-04T09:30:00.000Z" 0 2000 0 0 0
    session_line "$1" "$AT" "$BRANCH" "k2" "$MODEL" "2026-06-04T10:30:00.000Z" 0 4000 0 0 0
    session_line "$1" "$AT" "$BRANCH" "k3" "$MODEL" "2026-06-04T13:00:00.000Z" 0 3000 0 0 0
  } > "$PROJECTS/$1.jsonl"
}
cut_session "$SESSION_CUT"
cut_session "$SESSION_CUT_OPEN"
write_manifest cut-pin "2026-06-04T10:00:00Z" "2026-06-04T11:00:00Z" "$SESSION_CUT"
write_manifest cut-open "2026-06-04T10:00:00Z" null "$SESSION_CUT_OPEN"
PLANNING_CUT="$AT/self/features/cut-pin/planning.json"
PLANNING_CUT_OPEN="$AT/self/features/cut-open/planning.json"
capture cut-pin > "$TMP/capture-cut.txt"
capture cut-open > "$TMP/capture-cut-open.txt"

cut_session_cost="$(field "$PLANNING_CUT" "d['sessions'][0]['session_cost_usd']")"
cut_total="$(field "$PLANNING_CUT" "d['cost_usd']['total']")"
cut_unclaimed="$(field "$PLANNING_CUT" "d['sessions'][0]['unclaimed_usd']")"
exp_cut_total="$(python3 -c "print(6000/10000*float('$cut_session_cost'))" 2>/dev/null)"
exp_cut_unclaimed="$(python3 -c "print(4000/10000*float('$cut_session_cost'))" 2>/dev/null)"
check "21a. a pinned sole claimant is billed only for its window and the bounded head: k1 + k2, 6000/10000 (got \$${cut_total:-<absent>})" \
  "close_enough '$cut_total' '$exp_cut_total'"
check "21b. the rest — k0 before the head's bound, k3 past to — is unclaimed_usd, 4000/10000 (got \$${cut_unclaimed:-<absent>})" \
  "close_enough '$cut_unclaimed' '$exp_cut_unclaimed'"
cut_sum="$(python3 -c "print(float('$cut_total')+float('$cut_unclaimed'))" 2>/dev/null)"
check "21c. and the two sum to the session's own cost exactly" "close_enough '$cut_sum' '$cut_session_cost'"
cut_dur="$(field "$PLANNING_CUT" "d['sessions'][0]['duration_s']")"
cut_undur="$(field "$PLANNING_CUT" "d['sessions'][0]['unclaimed_duration_s']")"
cut_sdur="$(field "$PLANNING_CUT" "d['sessions'][0]['session_duration_s']")"
check "21d. duration_s is the bounded head plus the window, 09:00-11:00 = 7200 (got ${cut_dur:-<absent>})" "[ \"$cut_dur\" = 7200 ]"
check "21e. unclaimed_duration_s is the 3600 before the bound plus the 7200 past to (got ${cut_undur:-<absent>})" "[ \"$cut_undur\" = 10800 ]"
check "21f. and the seconds sum to the session's whole span, 18000 (got ${cut_sdur:-<absent>})" \
  "[ \"$cut_sdur\" = 18000 ] && [ \"\$(( ${cut_dur:-0} + ${cut_undur:-0} ))\" = 18000 ]"
check "21g. share_basis names the one claim the cut used, its own, with its window" \
  "[ \"\$(field \"$PLANNING_CUT\" \"[(e['feature'], e['source'], e['from'], e['to']) for e in d['sessions'][0]['share_basis']]\")\" = \"[('agentTooling/cut-pin', 'self', '2026-06-04T10:00:00Z', '2026-06-04T11:00:00Z')]\" ]"
check "21h. no priced row is divided — there is nobody to divide with" \
  "[ \"\$(field \"$PLANNING_CUT\" \"any('share' in p or 'full_cost_usd' in p for p in d['priced'])\")\" = False ]"
check "21i. the boundary warning says the stretch past to is not counted here" \
  "grep 'may span the window boundary' \"$TMP/capture-cut.txt\" | grep >/dev/null 'not counted here'"
check "21j. ... and nothing calls a sole claimant's cut a share" \
  "! grep -q 'shared by' \"$TMP/capture-cut.txt\" && ! grep -q 'counted in full' \"$TMP/capture-cut.txt\""
check "21k. the unclaimed warning names the head apart from the rest, with the set-window-from remedy" \
  "grep -q '(3600s) is the opening stretch' \"$TMP/capture-cut.txt\" && grep -q '(7200s) is the rest' \"$TMP/capture-cut.txt\" \
     && grep -q 'cut-pin set-window-from 2026-06-04T08:00:00Z --session $SESSION_CUT' \"$TMP/capture-cut.txt\""
HOME="$FAKE_HOME" python3 "$AT/analysis/report.py" --self cut-pin > "$TMP/report-cut.txt" 2>&1; cut_report_rc=$?
check "21l. report.py renders the cut record without failing (rc $cut_report_rc)" "[ $cut_report_rc -eq 0 ]"
check "21m. ... with no shared session in it, and no shared-session footnote" \
  "[ \"\$(field \"$AT/self/features/cut-pin/report.json\" \"d['cost']['shared_sessions']\")\" = '[]' ] \
     && ! grep -q 'Sessions this feature' \"$AT/self/features/cut-pin/report.md\""
# The open window: `to` null cuts nothing at the tail, and the head stays unbounded (a window
# with no end has no length to bound by), so nothing is cut at all and the record is the
# whole-session one it always was — no share fields.
open_whole="$(field "$PLANNING_CUT_OPEN" "d['cost_usd']['total']")"
open_priced="$(field "$PLANNING_CUT_OPEN" "sum(p['cost_usd'] for p in d['priced'])")"
check "21n. a pinned sole claimant still in flight (to null) is cut nowhere — billed whole, no share fields" \
  "close_enough '$open_whole' '$open_priced' && [ \"\$(field \"$PLANNING_CUT_OPEN\" \"'share_basis' in d['sessions'][0] or 'unclaimed_usd' in d['sessions'][0]\")\" = False ]"
check "21o. ... and owns the session's whole span (got $(field "$PLANNING_CUT_OPEN" "d['sessions'][0]['duration_s']"))" \
  "[ \"\$(field \"$PLANNING_CUT_OPEN\" \"d['sessions'][0]['duration_s']\")\" = 18000 ]"

echo
if [ "$fails" -eq 0 ]; then
  echo "session-share: all checks passed"
else
  echo "session-share: $fails check(s) failed"
fi
exit $([ "$fails" -eq 0 ] && echo 0 || echo 1)
