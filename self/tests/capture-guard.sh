#!/usr/bin/env bash
set -uo pipefail

# Self-test for capture_planning.py's two guards over a committed record — the merge of
# unreachable rows (once a refusal) and the already-captured skip. Run by self/gate.sh,
# or by hand: bash self/tests/capture-guard.sh
#
# Builds a throwaway agentTooling checkout under mktemp -d — copies of
# `analysis/{pricing,roots,transcript,capture_planning}.py` — plus a synthesized
# `self/features/<slug>/` corpus and, under a redirected $HOME, the
# `~/.claude/projects/*/<session_id>.jsonl` transcripts capture reads. No model, no
# network; runs in a few seconds.
#
# What it guards. `planning.json` is a *committed* record: it is the only surviving
# account of a feature's planning cost once the session transcripts under
# ~/.claude/projects/ age out of retention — or, in a Claude Code cloud container, once
# the container that held them is gone. capture_planning.py rebuilds that file from
# those transcripts, so re-running it on a feature whose transcripts have expired finds
# nothing and, if it wrote what it found, would write $0.00 over a real recorded figure.
# That is not hypothetical — it zeroed 11 features in humanNetworkMap ($151.58 -> $0.00
# on add-component-tests among them) in one documented cadence run before any guard
# existed.
#
# The rule under test: a session the prior capture priced that is absent from the new
# scan AND has no reachable transcript is CARRIED — kept from the committed record,
# marked `carried_from` — rather than dropped, and the figure never falls. It used to
# be refused instead, with `--carry-lost` as the hand remedy; that was a laptop rule, and
# it refused at every multi-round cloud close (self/features/capture-merges-committed-
# record/, whose own test, capture-merge.sh, pins the merge's provenance rules).
# Transcript-still-reachable is the discriminator that keeps the merge from carrying
# ordinary work — a session dropped by a manifest edit is reachable and therefore
# dropped, while a session whose transcript is gone is unrecoverable and therefore kept.
#
# The second rule, in front of it: a feature that already has a `captured_at` is not
# re-captured at all unless asked. The merge above protects the figure that would be
# destroyed; the skip protects everything else in the file — `excluded_session_ids` a
# later scan can no longer see, `rates_source`, `captured_at` itself — none of which the
# merge looks at, since a re-capture that finds every priced session still reachable is
# a legitimate write that can still silently drop metadata. It also makes the cadence
# cheap: a skipped feature is never scanned.
#
# Asserts, in order:
#   1. a first capture, with no prior planning.json, writes a non-zero cost;
#   2. re-capturing while the transcript still exists rewrites the file normally —
#      nothing is carried on an ordinary re-capture;
#   3. re-capturing after the transcript is gone WRITES, carrying the row: exit 0, the
#      prior figure kept, the row marked `carried_from` with the prior capture's stamp,
#      and the session named on stdout in one WARN — never a refusal;
#   4. --force rebuilds from what the scan reaches, zeroing the total (the escape hatch
#      from the merge works);
#   5. a session dropped by a session_window edit, transcript still present, is NOT
#      carried — that is a deliberate manifest change, and it is exactly what fixing an
#      overlapping-window warning does;
#   6. a session that is gone from disk but now excluded (claimed by a usage.json as a
#      runner session) is NOT carried — reclassified, not lost;
#   7. a prior capture whose total is 0.0 is overwritable without --force — there is no
#      figure to carry;
#   8. a transcript the scan can no longer reach (an orphaned worktree's) is treated as
#      lost — carried — not as merely deselected;
#   9. a declared branch that matches no transcript is warned about;
#  10. a second run over an already-captured feature SKIPS: exit 0, planning.json byte-
#      identical (captured_at included), and the message names --recapture. It skips
#      whether or not the transcripts are still there, so the cadence over a mature
#      corpus is quiet rather than a wall of refusals;
#  11. --recapture rewrites it, and --force implies --recapture (forcing a write past
#      the frozen-cost guard cannot also be silently skipped by the one in front of it);
#  12. --all walks every feature, capturing the uncaptured and skipping the rest;
#  13. --all --recapture — the full refresh — over a corpus with an expired transcript
#      carries that feature's row and exits 0: the remaining features are still
#      captured, and nothing refuses;
#  14. an empty session_window (from == to, or from > to) is warned about, while an
#      open-ended one and a real interval written across two zone formats are not;
#  15. the naming rule, for the LEGACY layout: a session launched in the sibling worktree
#      R-<slug> a feature started before worktrees moved inside the primary still has is
#      selected and its entry records that cwd, while one launched in any other sibling
#      directory is not, and the warning names the directory it came from (the nested
#      layout's side is self/tests/worktree-claims.sh);
#  16. a capture that matches no session and no subagent writes nothing and exits
#      non-zero, naming the three causes; --force writes the honest zero.
#  17. that refusal is lifted when the only sessions on the branch are excluded ones —
#      named in the manifest's exclude_sessions, or claimed by a usage.json as a runner
#      session — because either route proves the branch name is right; capture writes
#      the zero without --force and says so, while a branch with no session at all is
#      still refused, and so is a corpus whose excluded session carries some OTHER
#  18. --all skips a feature whose session_window.to is null as in flight and writes
#      nothing; naming the slug still captures it.
#      branch (17d): the evidence is pinned to the manifest's branches, not to the
#      presence of excluded sessions in the repo, or a branch typo would read as an
#      evidenced $0.00 in every repo that has ever run a batch.
#  19. one session id with transcripts under two project directories, one a prefix of the
#      other, is priced once, every copy merged with each line once — whichever directory
#      each is in, walked or not, and for a pinned session found only elsewhere — with the
#      warning naming the session, the count, every copy with its line count and the lines
#      counted once; and `--last-branch-instant` reads the same merged session, so a `to`
#      stamped from it does not cut a pinned session short (19h-i); both readers also look
#      for a session's subagents beside every copy, not only the walked one (19j-k); and a
#      session SPLIT across the two (no line in both) is priced as their sum (19l-m,
#      self/features/capture-split-transcripts/); an unreadable copy is skipped with a
#      warning (19p-q), and the close's claim check over such files — the walked
#      directory's, a claimed session's second copy, a delegate's — names each and exits
#      CLAIM_CHECK_UNREADABLE_EXIT, while `--list-sessions` and `--list-subagents` exit 0
#      naming them and list the readable ones (19s-w), while an unreadable delegate
#      transcript in another repo's project directory is a WARN only and the check passes
#      (19x, and 19y2 where its legible header names another feature) — unless its brief
#      header, read lossily, names this feature (19y) or the
#      manifest pins it (19z), which exit CLAIM_CHECK_UNREADABLE_EXIT
#      (self/features/capture-unreadable-transcripts/).
#
# Assertions 3-7 were RED until the guard landed in analysis/capture_planning.py, and 3,
# 8 and 13 RED again until the refusal became the merge; 10-13 were RED until the skip
# did; 14 until check_empty_window did. A run against a script missing any of them is
# expected to FAIL them, not to crash.

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# Physical path, not the symlinked one. roots.py resolves AGENT_TOOLING_DIR through
# Path.resolve(), so on macOS it sees /private/var/... while mktemp -d hands back
# /var/... — and capture matches a transcript by comparing its `cwd` against that
# resolved root, so an unresolved fixture path matches nothing and every assertion
# below passes or fails vacuously on an empty scan.
TMP="$(cd "$TMP" && pwd -P)"
AT="$TMP/agentTooling"
mkdir -p "$AT/analysis" "$AT/self/features"
mkdir -p "$AT/hooks" && cp "$HERE/hooks/shared_rules.py" "$AT/hooks/"  # roots.py imports it

export RATES_LIVE_LOOKUP=off  # pricing.py never fetches LiteLLM here (self/tests/README.md)
for f in pricing.py litellm_prices.py rates_history.json roots.py transcript.py capture_planning.py routing.py; do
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

SLUG="frozen-cost"
FEATURE_DIR="$AT/self/features/$SLUG"
PLANNING="$FEATURE_DIR/planning.json"
BRANCH="someFeatureBranch"
MODEL="claude-sonnet-5"
SESSION_A="aaaaaaaa-0000-0000-0000-000000000001"
SESSION_B="bbbbbbbb-0000-0000-0000-000000000002"

# $HOME is redirected so the fixture transcripts are the only ones on disk — a real
# ~/.claude/projects/ would otherwise leak sessions into every scan below.
FAKE_HOME="$TMP/home"
# Claude Code's project-dir name for a cwd: every `/` and `.` becomes `-`. mktemp's
# `tmp.XXXX` puts a `.` in this path, so a `/`-only fixture names a dir nothing matches.
PROJECTS="$FAKE_HOME/.claude/projects/$(echo "$AT" | tr '/.' '--')"
mkdir -p "$PROJECTS"

mkdir -p "$FEATURE_DIR"

# write_manifest [FROM] [TO] — the feature README whose last ```json fence capture reads.
write_manifest() {
  # Default `to` is a far bound, not null: capture --all skips an open window as in
  # flight (phase 18), and every --all phase here means to walk this feature.
  local frm="${1:-null}" to="${2:-2099-01-01T00:00:00.000Z}"
  [ "$frm" != "null" ] && frm="\"$frm\""
  [ "$to" != "null" ] && to="\"$to\""
  cat > "$FEATURE_DIR/README.md" <<EOF
# $SLUG

Fixture feature for self/tests/capture-guard.sh.

\`\`\`json
{
  "slug": "$SLUG",
  "branches": ["$BRANCH"],
  "session_window": {"from": $frm, "to": $to},
  "exclude_sessions": []
}
\`\`\`
EOF
}

# write_transcript SESSION_ID TIMESTAMP OUTPUT_TOKENS
write_transcript() {
  session_line "$1" "$AT" "$BRANCH" "msg-$1" "$MODEL" "$2" 100 "$3" 0 0 0 \
    > "$PROJECTS/$1.jsonl"
}

capture() { HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self "$SLUG" "$@" 2>&1; }
# Every phase below that means "rebuild the file" says so, because the default is now to
# skip a feature that already has one. The frozen-cost assertions are about what happens
# once the scan actually runs, so they all go through here; the raw `capture` is reserved
# for the phases testing the skip itself and for a genuinely first capture.
recapture() { capture --recapture "$@"; }
capture_all() { HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self --all "$@" 2>&1; }

total_of() { python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['cost_usd']['total'])" "$1"; }

echo "capture_planning frozen-cost guard"

# ── 1. first capture, nothing to protect ──────────────────────────────────────
write_manifest
write_transcript "$SESSION_A" "2026-07-01T10:00:00.000Z" 5000
capture > "$TMP/out1.txt"
first_total="$(total_of "$PLANNING")"
check "1. first capture writes a non-zero cost" \
  "python3 -c \"import sys; sys.exit(0 if float('$first_total') > 0 else 1)\""

# ── 2. re-capture with the transcript still present ───────────────────────────
recapture > "$TMP/out2.txt"
rc2=$?
check "2. re-capture with transcript present is allowed" "[ $rc2 -eq 0 ]"
check "2b. re-capture with transcript present preserves the total" \
  "python3 -c \"import sys; sys.exit(0 if abs(float('$(total_of "$PLANNING")') - float('$first_total')) < 1e-9 else 1)\""

# ── 3. transcript aged out — the case that used to destroy the figure ─────────
cp "$PLANNING" "$TMP/planning.before.json"
prior_stamp3="$(python3 -c "import json;print(json.load(open('$TMP/planning.before.json'))['captured_at'])")"
rm "$PROJECTS/$SESSION_A.jsonl"
recapture > "$TMP/out3.txt"
rc3=$?
check "3. re-capture after the transcript is gone writes (exit 0), carrying the row" "[ $rc3 -eq 0 ]"
check "3b. the prior figure survives in the merged record" \
  "python3 -c \"import sys; sys.exit(0 if abs(float('$(total_of "$PLANNING")') - float('$first_total')) < 1e-9 else 1)\""
check "3c. the carried row is stamped with the capture that priced it" \
  "[ \"\$(python3 -c \"import json;print([s.get('carried_from') for s in json.load(open('$PLANNING'))['sessions']])\")\" = \"['$prior_stamp3']\" ]"
check "3d. one WARN names the session, and nothing refuses" \
  "grep 'carried' '$TMP/out3.txt' | grep >/dev/null '$SESSION_A' && ! grep -qi 'REFUSING' '$TMP/out3.txt'"

# ── 4. --force is the escape hatch from the merge ─────────────────────────────
capture --force > "$TMP/out4.txt"
rc4=$?
check "4. --force rebuilds from what the scan reaches" "[ $rc4 -eq 0 ]"
check "4b. --force actually zeroed the total" \
  "python3 -c \"import sys; sys.exit(0 if float('$(total_of "$PLANNING")') == 0.0 else 1)\""

# ── 5. a window edit that drops a live session is not loss ────────────────────
# Restore a two-session capture, then narrow the window so B falls outside it. Both
# transcripts stay on disk, so the dropped session is reproducible — the shape of
# fixing an overlapping-window warning between two features sharing a branch.
write_manifest
write_transcript "$SESSION_A" "2026-07-01T10:00:00.000Z" 5000
write_transcript "$SESSION_B" "2026-07-09T10:00:00.000Z" 5000
recapture > /dev/null
two_total="$(total_of "$PLANNING")"
write_manifest null "2026-07-05T00:00:00.000Z"
recapture > "$TMP/out5.txt"
rc5=$?
check "5. a window edit dropping a live session is allowed" "[ $rc5 -eq 0 ]"
check "5b. the narrowed window really did drop a session" \
  "python3 -c \"import sys; sys.exit(0 if float('$(total_of "$PLANNING")') < float('$two_total') else 1)\""
check "5c. and the deselected session was not carried" \
  "! grep -q '$SESSION_B' '$PLANNING' && ! grep -q 'carried' '$TMP/out5.txt'"

# ── 6. gone from disk but reclassified as a runner session ────────────────────
# B's transcript disappears, but a usage.json now claims it — its cost is accounted
# for as build cost, so dropping it from planning is a correction, not a loss.
write_manifest
write_transcript "$SESSION_A" "2026-07-01T10:00:00.000Z" 5000
write_transcript "$SESSION_B" "2026-07-09T10:00:00.000Z" 5000
recapture > /dev/null
rm "$PROJECTS/$SESSION_B.jsonl"
mkdir -p "$FEATURE_DIR/auto/complete"
printf '{"plan":"01-x","attempts":[{"session_id":"%s","outcome":"complete","total_cost_usd":1.0}]}\n' \
  "$SESSION_B" > "$FEATURE_DIR/auto/complete/01-x.usage.json"
recapture > "$TMP/out6.txt"
rc6=$?
check "6. a vanished session now claimed by a usage.json is allowed" "[ $rc6 -eq 0 ]"
check "6b. and it is dropped, not carried" \
  "! grep -q '$SESSION_B' '$PLANNING' && ! grep -q 'carried' '$TMP/out6.txt'"
rm -rf "$FEATURE_DIR/auto"

# ── 7. nothing to protect when the prior total is zero ────────────────────────
write_manifest
rm -f "$PROJECTS/$SESSION_A.jsonl" "$PROJECTS/$SESSION_B.jsonl"
capture --force > /dev/null
check "7. prior capture is zero-cost" \
  "python3 -c \"import sys; sys.exit(0 if float('$(total_of "$PLANNING")') == 0.0 else 1)\""
write_transcript "$SESSION_A" "2026-07-01T10:00:00.000Z" 5000
recapture > "$TMP/out7.txt"
rc7=$?
check "7b. overwriting a zero-cost capture needs no --force" "[ $rc7 -eq 0 ]"

# ── 8. a transcript the scan can no longer reach is lost, not merely deselected ──
# The exact shape that re-zeroed two features after the guard shipped: planning ran from
# a git worktree (…/musicMap-levels) that has since been removed. Its project directory
# still contains the fragment of the repo's own, so the scan walks it — but every line's
# cwd is the worktree, so repo_match fails and the session can never be selected from
# this checkout again. A guard that asks only "does a file with this id exist somewhere"
# finds it and vouches for it, and the overwrite proceeds to $0.00, exit 0, no --force.
# Under the merge the same mistake would drop the row instead of carrying it, so the
# assertion is the same: the figure survives.
write_manifest
rm -f "$PROJECTS"/*.jsonl
write_transcript "$SESSION_A" "2026-07-01T10:00:00.000Z" 5000
recapture > /dev/null
reachable_total="$(total_of "$PLANNING")"
check "8. baseline: the session is priced while reachable" \
  "python3 -c \"import sys; sys.exit(0 if float('$reachable_total') > 0 else 1)\""

# Move it into an orphaned worktree's project dir, rewriting cwd to that worktree.
WORKTREE="$AT-levels"
WT_PROJECTS="$FAKE_HOME/.claude/projects/$(echo "$WORKTREE" | tr '/.' '--')"
mkdir -p "$WT_PROJECTS"
session_line "$SESSION_A" "$WORKTREE" "$BRANCH" "msg-$SESSION_A" "$MODEL" \
  "2026-07-01T10:00:00.000Z" 100 5000 0 0 0 > "$WT_PROJECTS/$SESSION_A.jsonl"
rm -f "$PROJECTS/$SESSION_A.jsonl"

cp "$PLANNING" "$TMP/planning.before8.json"
recapture > "$TMP/out8.txt"
rc8=$?
check "8b. an unreachable transcript is carried, not silently zeroed" \
  "[ $rc8 -eq 0 ] && grep 'carried' '$TMP/out8.txt' | grep >/dev/null '$SESSION_A'"
check "8c. the priced figure survives" \
  "python3 -c \"import sys; sys.exit(0 if abs(float('$(total_of "$PLANNING")') - float('$reachable_total')) < 1e-9 else 1)\""
rm -rf "$WT_PROJECTS"

# ── 9. a declared branch that matches no transcript is called out ─────────────
# A mistyped or reprefixed branch name (e.g. "ssdesai/foo" for a branch actually named
# "foo") matches nothing, and every session on it goes uncounted — the feature reports
# $0.00 and reads as "planning was free" rather than "the manifest is wrong".
rm -f "$FEATURE_DIR/planning.json" "$PROJECTS"/*.jsonl
write_transcript "$SESSION_A" "2026-07-01T10:00:00.000Z" 5000
cat > "$FEATURE_DIR/README.md" <<EOF
# $SLUG

\`\`\`json
{
  "slug": "$SLUG",
  "branches": ["$BRANCH", "ssdesai/$BRANCH"],
  "session_window": {"from": null, "to": null},
  "exclude_sessions": []
}
\`\`\`
EOF
capture > "$TMP/out9.txt"
check "9. a branch matching no transcript is warned about" \
  "grep -q 'ssdesai/$BRANCH' '$TMP/out9.txt'"
check "9b. a branch that did match is not warned about" \
  "! grep -q \"branch '$BRANCH'\" '$TMP/out9.txt'"

# ── 10. an already-captured feature is left alone ─────────────────────────────
# The frozen-cost guard only asks whether a re-capture would drop a priced session. A
# re-capture that drops nothing priced still rewrites captured_at, rates_source and
# excluded_session_ids — and that last one shrinks as runner transcripts age out, so a
# clean-looking re-run quietly forgets which sessions were runner cost. Nothing should
# rewrite a frozen record without being asked.
write_manifest
rm -f "$PLANNING" "$PROJECTS"/*.jsonl
write_transcript "$SESSION_A" "2026-07-01T10:00:00.000Z" 5000
capture > /dev/null
cp "$PLANNING" "$TMP/planning.before10.json"
prior_at="$(python3 -c "import json;print(json.load(open('$TMP/planning.before10.json'))['captured_at'])")"
prior_total="$(python3 -c "import json;print('%.4f' % json.load(open('$TMP/planning.before10.json'))['cost_usd']['total'])")"

capture > "$TMP/out10.txt"
rc10=$?
check "10. a second run over a captured feature exits 0" "[ $rc10 -eq 0 ]"
check "10b. planning.json is byte-identical, captured_at included" \
  "cmp -s '$TMP/planning.before10.json' '$PLANNING'"
check "10c. the skip says how to rebuild it" \
  "grep -q -- '--recapture' '$TMP/out10.txt'"
check "10d. the skip names the prior capture time" \
  "grep -qF '$prior_at' '$TMP/out10.txt'"
# A frozen $0.00 is the one prior capture worth revisiting, and after a skip the warning
# that normally explains a zero (check_unmatched_branches) has no scan to speak from — so
# the recorded figure has to be on the skip line itself.
check "10e. the skip states the frozen total" \
  "grep -qF '\$$prior_total' '$TMP/out10.txt'"

# The cadence runs over a whole corpus, most of it years-old features whose transcripts
# are long gone. Those must be skipped like any other captured feature — quietly, not as
# a refusal, which is a failure exit and reads as something needing attention.
rm -f "$PROJECTS"/*.jsonl
capture > "$TMP/out10f.txt"
rc10f=$?
check "10f. a captured feature whose transcripts are gone is skipped, not refused" \
  "[ $rc10f -eq 0 ] && ! grep -qi 'refus' '$TMP/out10f.txt'"
check "10g. and its planning.json is still untouched" \
  "cmp -s '$TMP/planning.before10.json' '$PLANNING'"

# ── 11. asking for it rebuilds it ─────────────────────────────────────────────
write_transcript "$SESSION_A" "2026-07-01T10:00:00.000Z" 5000
recapture > "$TMP/out11.txt"
rc11=$?
check "11. --recapture rebuilds an already-captured feature" \
  "[ $rc11 -eq 0 ] && ! cmp -s '$TMP/planning.before10.json' '$PLANNING'"

# --force is the harder ask of the two: it overwrites past the frozen-cost guard. The
# skip sitting in front of that guard must not swallow it.
cp "$PLANNING" "$TMP/planning.before11b.json"
capture --force > "$TMP/out11b.txt"
rc11b=$?
check "11b. --force implies --recapture rather than being skipped" \
  "[ $rc11b -eq 0 ] && ! cmp -s '$TMP/planning.before11b.json' '$PLANNING'"

# ── 12. --all walks the corpus, populating only what is new ───────────────────
SLUG2="frozen-cost-two"
DIR2="$AT/self/features/$SLUG2"
BRANCH2="otherFeatureBranch"
SESSION_C="cccccccc-0000-0000-0000-000000000003"
mkdir -p "$DIR2"
cat > "$DIR2/README.md" <<EOF
# $SLUG2

Second fixture feature, so --all has something to walk.

\`\`\`json
{
  "slug": "$SLUG2",
  "branches": ["$BRANCH2"],
  "session_window": {"from": null, "to": "2099-01-01T00:00:00.000Z"},
  "exclude_sessions": []
}
\`\`\`
EOF
session_line "$SESSION_C" "$AT" "$BRANCH2" "msg-$SESSION_C" "$MODEL" \
  "2026-07-02T10:00:00.000Z" 100 5000 0 0 0 > "$PROJECTS/$SESSION_C.jsonl"

cp "$PLANNING" "$TMP/planning.before12.json"
capture_all > "$TMP/out12.txt"
rc12=$?
check "12. --all exits 0 when nothing is refused" "[ $rc12 -eq 0 ]"
check "12b. --all captures the feature that had none" "[ -f '$DIR2/planning.json' ]"
check "12c. --all leaves the already-captured feature untouched" \
  "cmp -s '$TMP/planning.before12.json' '$PLANNING'"
check "12d. --all reports on both features" \
  "grep -q '$SLUG:' '$TMP/out12.txt' && grep -q '$SLUG2:' '$TMP/out12.txt'"

HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self --all "$SLUG" \
  > "$TMP/out12e.txt" 2>&1
rc12e=$?
check "12e. --all with a slug is rejected rather than half-honoured" "[ $rc12e -ne 0 ]"

# ── 13. the full refresh over a mature corpus carries, and nothing refuses ────
# --all --recapture over a mature corpus WILL meet expired transcripts. Each such
# feature's rows are carried and the run goes on, exit 0: one old feature must not make
# the whole refresh read as something needing attention.
rm -f "$PROJECTS/$SESSION_A.jsonl"
cp "$PLANNING" "$TMP/planning.before13.json"
before13_total="$(total_of "$TMP/planning.before13.json")"
cp "$DIR2/planning.json" "$TMP/two.before13.json"
capture_all --recapture > "$TMP/out13.txt"
rc13=$?
check "13. --all --recapture exits 0 when a feature's transcript is gone — nothing refuses" \
  "[ $rc13 -eq 0 ] && ! grep -qi 'REFUSING' '$TMP/out13.txt' && grep -q ', 0 refused' '$TMP/out13.txt'"
check "13b. that feature's figure survives, its row carried" \
  "python3 -c \"import sys; sys.exit(0 if abs(float('$(total_of "$PLANNING")') - float('$before13_total')) < 1e-9 else 1)\" && grep -q 'carried_from' '$PLANNING'"
check "13c. and the features after it are still captured" \
  "! cmp -s '$TMP/two.before13.json' '$DIR2/planning.json'"

# ── 14. an empty session_window is called out ─────────────────────────────────
# The sibling of assertion 9, by a different route: `from == to` on a half-open window
# matches nothing, so every session on the branch is dropped and the feature freezes at
# $0.00 while the branch name is perfectly correct. Two features in this corpus shipped
# that way and held $38.76 of real planning cost at zero. Unlike the overlap warning
# this is proven from the manifest alone, so it must fire even though the branch matches
# and the transcripts are present.
rm -f "$FEATURE_DIR/planning.json" "$PROJECTS"/*.jsonl
write_transcript "$SESSION_A" "2026-07-01T10:00:00.000Z" 5000

write_manifest "2026-07-01T09:00:00Z" "2026-07-01T09:00:00Z"
capture > "$TMP/out14.txt"
check "14. an empty window (from == to) is warned about" \
  "grep -q 'session_window is empty' '$TMP/out14.txt'"
check "14b. the empty window really does match nothing — no planning.json is written" \
  "[ ! -f '$PLANNING' ]"

# Backwards is the same emptiness, and must not read as a valid window.
write_manifest "2026-07-01T12:00:00Z" "2026-07-01T08:00:00Z"
capture --recapture > "$TMP/out14c.txt"
check "14c. an inverted window (from > to) is warned about too" \
  "grep -q 'session_window is empty' '$TMP/out14c.txt'"

# The check compares instants, not strings: these two bounds are 09:00Z and 13:00Z, so
# the window is a real four-hour interval despite `from` sorting above `to` as text.
write_manifest "2026-07-01T05:00:00-04:00" "2026-07-01T13:00:00Z"
capture --recapture > "$TMP/out14d.txt"
check "14d. a non-empty window written across two zone formats is not warned about" \
  "! grep -q 'session_window is empty' '$TMP/out14d.txt'"
check "14e. that window still selects its session" \
  "python3 -c \"import sys; sys.exit(0 if float('\$(total_of '$PLANNING')') > 0 else 1)\""

# An open-ended side is unbounded, never empty.
write_manifest
capture --recapture > "$TMP/out14f.txt"
check "14f. an open-ended window is not warned about" \
  "! grep -q 'session_window is empty' '$TMP/out14f.txt'"

# ── 15. the naming rule, legacy layout: R-<slug> is still the feature's worktree ──
# Before worktrees moved inside the primary (self/tests/worktree-claims.sh has the
# nested R/.worktrees/<slug> side), a feature's worktree was the sibling R-S, and a
# feature started then keeps it until it closes. Its transcript lives in that path's
# own project directory with every line's cwd = R-S — a sibling of R, so the old prefix
# test (cwd under R) dropped it. Capture derives R-S from the slug and accepts it, so a
# --recapture of such a feature still finds its sessions; any other sibling stays out,
# and the warning says where it was seen.
write_manifest
rm -f "$PLANNING" "$PROJECTS"/*.jsonl
FEATURE_WT="$AT-$SLUG"
FEATURE_WT_PROJECTS="$FAKE_HOME/.claude/projects/$(echo "$FEATURE_WT" | tr '/.' '--')"
OTHER_WT="$AT-other"
OTHER_WT_PROJECTS="$FAKE_HOME/.claude/projects/$(echo "$OTHER_WT" | tr '/.' '--')"
mkdir -p "$FEATURE_WT_PROJECTS" "$OTHER_WT_PROJECTS"
session_line "$SESSION_A" "$FEATURE_WT" "$BRANCH" "msg-$SESSION_A" "$MODEL" \
  "2026-07-01T10:00:00.000Z" 100 5000 0 0 0 > "$FEATURE_WT_PROJECTS/$SESSION_A.jsonl"
session_line "$SESSION_B" "$OTHER_WT" "$BRANCH" "msg-$SESSION_B" "$MODEL" \
  "2026-07-01T11:00:00.000Z" 100 5000 0 0 0 > "$OTHER_WT_PROJECTS/$SESSION_B.jsonl"
capture > "$TMP/out15.txt"
rc15=$?
check "15. a session launched in R-<slug> is selected" \
  "[ $rc15 -eq 0 ] && [ \"\$(python3 -c \"import json;print([s['session_id'] for s in json.load(open('$PLANNING'))['sessions']])\")\" = \"['$SESSION_A']\" ]"
check "15b. its entry records the cwd it was launched in, and that it was selected by branch" \
  "[ \"\$(python3 -c \"import json;s=json.load(open('$PLANNING'))['sessions'][0];print(s['cwd'], s['selected_by'])\")\" = '$FEATURE_WT branch' ]"
check "15c. a session in another sibling directory is not selected" \
  "! grep -q '$SESSION_B' '$PLANNING'"
check "15d. and the warning names the directory it was launched from" \
  "grep -q '$OTHER_WT' '$TMP/out15.txt'"
rm -rf "$FEATURE_WT_PROJECTS" "$OTHER_WT_PROJECTS"

# ── 16. nothing matched: no silent zero ───────────────────────────────────────
# The frozen \$0.00 that reads as "planning was free". A first capture that matches
# nothing must not leave a file behind for --all to protect ever after.
write_manifest
rm -f "$PLANNING" "$PROJECTS"/*.jsonl
capture > "$TMP/out16.txt"
rc16=$?
check "16. a capture that matches nothing exits non-zero" "[ $rc16 -ne 0 ]"
check "16b. and writes no planning.json" "[ ! -f '$PLANNING' ]"
check "16c. naming the three causes and the command for each" \
  "grep -q 'git branch --list' '$TMP/out16.txt' && grep -qi 'aged out' '$TMP/out16.txt' && grep -qi 'launched' '$TMP/out16.txt'"
capture --force > "$TMP/out16d.txt"
rc16d=$?
check "16d. --force writes the honest zero" \
  "[ $rc16d -eq 0 ] && [ \"\$(total_of '$PLANNING')\" = '0.0' ]"
# Under --all the refusal counts like any other: the run goes on and exits non-zero.
rm -f "$PLANNING"
capture_all > "$TMP/out16e.txt"
rc16e=$?
check "16e. --all counts the refusal and exits non-zero" \
  "[ $rc16e -ne 0 ] && [ ! -f '$PLANNING' ] && grep -q 'refused' '$TMP/out16e.txt'"

# ── 17. an evidenced zero: excluded sessions met on the branch lift the refusal ──
# A feature whose only sessions on its branch are excluded ones — runner sessions a
# usage.json already prices, or ids the manifest excludes — has still been seen on that
# branch: the name is right, and the $0.00 is evidenced rather than suspicious. Unlike
# assertion 16, this case must not need --force.

# 17a. the manifest's exclude_sessions names the one session that carries the branch.
rm -f "$FEATURE_DIR/planning.json" "$PROJECTS"/*.jsonl
write_transcript "$SESSION_A" "2026-07-01T10:00:00.000Z" 5000
cat > "$FEATURE_DIR/README.md" <<EOF
# $SLUG

\`\`\`json
{
  "slug": "$SLUG",
  "branches": ["$BRANCH"],
  "session_window": {"from": null, "to": null},
  "exclude_sessions": ["$SESSION_A"]
}
\`\`\`
EOF
capture > "$TMP/out17a.txt"
rc17a=$?
check "17a. a manifest-excluded session carrying the branch is not refused" "[ $rc17a -eq 0 ]"
check "17a2. planning.json is written" "[ -f '$PLANNING' ]"
check "17a3. sessions is empty" \
  "python3 -c \"import json,sys; sys.exit(0 if json.load(open('$PLANNING'))['sessions'] == [] else 1)\""
check "17a4. excluded_session_ids holds it" \
  "python3 -c \"import json,sys; sys.exit(0 if '$SESSION_A' in json.load(open('$PLANNING'))['excluded_session_ids'] else 1)\""
check "17a5. cost_usd.total is 0" \
  "[ \"\$(total_of '$PLANNING')\" = '0.0' ]"
check "17a6. stdout says the zero is evidenced" \
  "grep -qi 'evidenced' '$TMP/out17a.txt'"

# 17b. the manifest excludes nothing; a usage.json elsewhere claims the session as a
# runner session (attempts[].session_id) — the other route collect_excluded_session_ids
# checks.
write_manifest
rm -f "$FEATURE_DIR/planning.json" "$PROJECTS"/*.jsonl
write_transcript "$SESSION_A" "2026-07-01T10:00:00.000Z" 5000
mkdir -p "$FEATURE_DIR/auto/complete"
printf '{"plan":"01-x","attempts":[{"session_id":"%s","outcome":"complete","total_cost_usd":1.0}]}\n' \
  "$SESSION_A" > "$FEATURE_DIR/auto/complete/01-x-haiku.usage.json"
capture > "$TMP/out17b.txt"
rc17b=$?
check "17b. a runner session claimed by a usage.json is not refused" "[ $rc17b -eq 0 ]"
check "17b2. planning.json is written" "[ -f '$PLANNING' ]"
check "17b3. sessions is empty" \
  "python3 -c \"import json,sys; sys.exit(0 if json.load(open('$PLANNING'))['sessions'] == [] else 1)\""
check "17b4. excluded_session_ids holds it" \
  "python3 -c \"import json,sys; sys.exit(0 if '$SESSION_A' in json.load(open('$PLANNING'))['excluded_session_ids'] else 1)\""
check "17b5. cost_usd.total is 0" \
  "[ \"\$(total_of '$PLANNING')\" = '0.0' ]"
check "17b6. stdout says the zero is evidenced" \
  "grep -qi 'evidenced' '$TMP/out17b.txt'"
rm -rf "$FEATURE_DIR/auto"

# 17c. no session at all still refuses — the two outcomes side by side.
write_manifest
rm -f "$FEATURE_DIR/planning.json" "$PROJECTS"/*.jsonl
capture > "$TMP/out17c.txt"
rc17c=$?
check "17c. a branch no transcript carries is still refused" "[ $rc17c -ne 0 ]"
check "17c2. and writes no planning.json" "[ ! -f '$PLANNING' ]"

# 17d. the evidence has to be on THIS feature's branch. A corpus with an excluded session
# on some other branch is every repo that has ever run a batch, so if that alone lifted
# the refusal a typo'd `branches` would read as an evidenced $0.00 — the one failure the
# refusal exists to catch. Unlike 17c the corpus is not empty: the transcript is there,
# in a claimable directory, runner-excluded exactly as in 17b, and carries branch `other`.
rm -f "$FEATURE_DIR/planning.json" "$PROJECTS"/*.jsonl
session_line "$SESSION_A" "$AT" "other" "msg-$SESSION_A" "$MODEL" \
  "2026-07-01T10:00:00.000Z" 100 5000 0 0 0 > "$PROJECTS/$SESSION_A.jsonl"
mkdir -p "$FEATURE_DIR/auto/complete"
printf '{"plan":"01-x","attempts":[{"session_id":"%s","outcome":"complete","total_cost_usd":1.0}]}\n' \
  "$SESSION_A" > "$FEATURE_DIR/auto/complete/01-x-haiku.usage.json"
cat > "$FEATURE_DIR/README.md" <<EOF
# $SLUG

\`\`\`json
{
  "slug": "$SLUG",
  "branches": ["typo"],
  "session_window": {"from": null, "to": null},
  "exclude_sessions": []
}
\`\`\`
EOF
capture > "$TMP/out17d.txt"
rc17d=$?
check "17d. an excluded session on another branch is not evidence for a typo'd one" \
  "[ $rc17d -ne 0 ]"
check "17d2. and writes no planning.json" "[ ! -f '$PLANNING' ]"
check "17d3. the refusal is the three-cause one, naming the branch check" \
  "grep -q 'git branch --list' '$TMP/out17d.txt' && ! grep -qi 'evidenced' '$TMP/out17d.txt'"
rm -rf "$FEATURE_DIR/auto"

# ── 18: --all skips a feature whose window is still open ─────────────────────
# A corpus-wide run must not freeze a feature feature-capture.sh has not captured: a
# record written here would make that capture skip as "already captured" and report the
# premature figure. Naming the slug still captures it.
write_manifest "2026-07-01T00:00:00.000Z" null
rm -f "$PLANNING"
HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self --all > "$TMP/out18.txt" 2>&1
check "18a. --all reports the open-window feature as in flight" \
  "grep -q '^$SLUG: in flight' '$TMP/out18.txt' && grep -q 'in flight' '$TMP/out18.txt'"
check "18b. and writes no planning.json for it" "[ ! -f '$PLANNING' ]"
capture > "$TMP/out18c.txt"
check "18c. naming the slug does not skip it as in flight" "! grep -q 'in flight' '$TMP/out18c.txt'"
rm -f "$PLANNING"

# ── 19: one session id, two transcripts, priced once ─────────────────────────
# A working directory that moves starts a second `<id>.jsonl` under the other project
# directory: either the whole session again from its first line (the first file stops
# growing and the second is its superset), or only what came after the move (19l-m). The
# capture merges every copy, each line once, prices that, and warns — whichever directory
# each copy is in, and whether or not the walk reaches it.
SESSION_C="cccccccc-0000-0000-0000-000000000003"
OTHER_PROJECT="$FAKE_HOME/.claude/projects/-moved-working-directory"
FIRST_INSTANT="2026-07-01T10:00:00.000Z"
LATER_INSTANT="2026-07-01T10:30:00.000Z"
SHORT_OUTPUT=1000
LONG_OUTPUT=4000
short_copy() { session_line "$SESSION_C" "$AT" "$BRANCH" "msg-c1" "$MODEL" "$FIRST_INSTANT" 100 "$SHORT_OUTPUT" 0 0 0; }
long_copy() {
  short_copy
  session_line "$SESSION_C" "$AT" "$BRANCH" "msg-c2" "$MODEL" "$LATER_INSTANT" 100 "$LONG_OUTPUT" 0 0 0
}
mkdir -p "$OTHER_PROJECT"
rm -f "$PROJECTS"/*.jsonl "$OTHER_PROJECT"/*.jsonl
write_manifest "2026-07-01T00:00:00.000Z"

# The reference: the long copy alone.
long_copy > "$PROJECTS/$SESSION_C.jsonl"
rm -f "$PLANNING"; capture > "$TMP/out19ref.txt"
long_total="$(total_of "$PLANNING")"
rm -f "$PROJECTS/$SESSION_C.jsonl"
short_copy > "$PROJECTS/$SESSION_C.jsonl"
rm -f "$PLANNING"; capture > "$TMP/out19short.txt"
short_total="$(total_of "$PLANNING")"
check "19a. (fixture) the long copy costs more than the short one" \
  "python3 -c \"import sys; sys.exit(0 if float('$long_total') > float('$short_total') > 0 else 1)\""
check "19b. a lone copy draws no copies warning" "! grep -q 'project directories' '$TMP/out19ref.txt'"

# The short copy in the repo's directory, the long one in a directory the walk never reaches.
long_copy > "$OTHER_PROJECT/$SESSION_C.jsonl"
rm -f "$PLANNING"; capture > "$TMP/out19c.txt"
check "19c. the overlapping copies are priced once, as the long copy alone, though only the shorter is in the walked directory" \
  "python3 -c \"import sys; sys.exit(0 if abs(float('$(total_of "$PLANNING")') - float('$long_total')) < 1e-9 else 1)\" && [ \"\$(python3 -c \"import json;print(len(json.load(open('$PLANNING'))['sessions']))\")\" = 1 ]"
check "19d. ... and the warning names the session, the count, every copy merged and the line counted once" \
  "grep -qF 'session $SESSION_C has transcripts in 2 project directories; priced as one session, every copy merged: ' '$TMP/out19c.txt' && grep -qF '$OTHER_PROJECT/$SESSION_C.jsonl (2 lines)' '$TMP/out19c.txt' && grep -qF '$PROJECTS/$SESSION_C.jsonl (1 lines)' '$TMP/out19c.txt' && grep -qF '; 1 line(s) held by more than one copy counted once' '$TMP/out19c.txt'"

# The long copy in the repo's directory, the short one elsewhere: the same answer.
rm -f "$PROJECTS/$SESSION_C.jsonl" "$OTHER_PROJECT/$SESSION_C.jsonl"
long_copy > "$PROJECTS/$SESSION_C.jsonl"
short_copy > "$OTHER_PROJECT/$SESSION_C.jsonl"
rm -f "$PLANNING"; capture > "$TMP/out19e.txt"
check "19e. the long copy in the walked directory is priced once as well" \
  "python3 -c \"import sys; sys.exit(0 if abs(float('$(total_of "$PLANNING")') - float('$long_total')) < 1e-9 else 1)\""
check "19f. ... naming both copies" \
  "grep -qF '$PROJECTS/$SESSION_C.jsonl (2 lines)' '$TMP/out19e.txt' && grep -qF '$OTHER_PROJECT/$SESSION_C.jsonl (1 lines)' '$TMP/out19e.txt'"

# A pin finds both copies too: the session is pinned, and neither copy is in the walked set.
rm -f "$PROJECTS/$SESSION_C.jsonl" "$OTHER_PROJECT/$SESSION_C.jsonl"
SECOND_PROJECT="$FAKE_HOME/.claude/projects/-second-moved-directory"
mkdir -p "$SECOND_PROJECT"
short_copy > "$OTHER_PROJECT/$SESSION_C.jsonl"
long_copy > "$SECOND_PROJECT/$SESSION_C.jsonl"
write_manifest "2026-07-01T00:00:00.000Z"
python3 - "$FEATURE_DIR/README.md" "$SESSION_C" <<'PY'
import json, re, sys
path, session = sys.argv[1], sys.argv[2]
text = open(path).read()
match = list(re.finditer(r"```json\n(.*?)\n```", text, re.S))[-1]
fence = json.loads(match.group(1))
fence["branches"] = ["no-such-branch"]
fence["sessions"] = [session]
open(path, "w").write(text[: match.start(1)] + json.dumps(fence, indent=2) + text[match.end(1):])
PY
rm -f "$PLANNING"; capture > "$TMP/out19g.txt"
check "19g. a pinned session filed under two directories elsewhere is priced once, both merged" \
  "python3 -c \"import sys; sys.exit(0 if abs(float('$(total_of "$PLANNING")') - float('$long_total')) < 1e-9 else 1)\" && grep -qF 'session $SESSION_C has transcripts in 2 project directories; priced as one session, every copy merged: ' '$TMP/out19g.txt' && grep -qF '$SECOND_PROJECT/$SESSION_C.jsonl (2 lines)' '$TMP/out19g.txt'"

# The window evidence reads the same copy the capture prices: the short copy in the walked
# directory, the long one elsewhere, and `to` stamped from that evidence must lie past the
# long copy's end — or a pinned session is cut to a window that ends with the short copy.
rm -f "$OTHER_PROJECT/$SESSION_C.jsonl" "$SECOND_PROJECT/$SESSION_C.jsonl"
short_copy > "$PROJECTS/$SESSION_C.jsonl"
long_copy > "$OTHER_PROJECT/$SESSION_C.jsonl"
write_manifest "2026-07-01T00:00:00.000Z" null
EVIDENCE_BOUND="2026-07-01T10:30:01Z"
evidence="$(HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self --last-branch-instant "$SLUG" --ignore-to 2>&1)"
check "19h. --last-branch-instant reads the later copy: one second past its last instant (got $evidence)" \
  "[ \"\$evidence\" = '$EVIDENCE_BOUND' ]"
python3 - "$FEATURE_DIR/README.md" "$SESSION_C" "$EVIDENCE_BOUND" <<'PY'
import json, re, sys
path, session, bound = sys.argv[1:4]
text = open(path).read()
match = list(re.finditer(r"```json\n(.*?)\n```", text, re.S))[-1]
fence = json.loads(match.group(1))
fence["sessions"] = [session]
fence["session_window"]["to"] = bound
open(path, "w").write(text[: match.start(1)] + json.dumps(fence, indent=2) + text[match.end(1):])
PY
rm -f "$PLANNING"; capture > "$TMP/out19i.txt"
check "19i. a pinned session under a bound stamped from that evidence is priced whole, from the later copy" \
  "python3 -c \"import sys; sys.exit(0 if abs(float('$(total_of "$PLANNING")') - float('$long_total')) < 1e-9 else 1)\""

# A subagent filed beside the later copy only: both readers look for a session's subagents
# under every copy's project directory, not just the walked one.
AGENT_C="agentc00-0000-0000-0000-000000000004"
AGENT_START_INSTANT="2026-07-01T10:31:00.000Z"
AGENT_END_INSTANT="2026-07-01T10:45:00.000Z"
AGENT_END_BOUND="2026-07-01T10:45:01Z"
AGENT_OUTPUT=7000
mkdir -p "$OTHER_PROJECT/$SESSION_C/subagents"
{
  subagent_prompt_line "$SESSION_C" "$AGENT_C" "$AT" "$BRANCH" "$AGENT_START_INSTANT" "a delegate"
  subagent_line "$SESSION_C" "$AGENT_C" "$AT" "$BRANCH" "msg-$AGENT_C" "$MODEL" "$AGENT_END_INSTANT" 100 "$AGENT_OUTPUT" 0 0 0
} > "$OTHER_PROJECT/$SESSION_C/subagents/agent-$AGENT_C.jsonl"
write_manifest "2026-07-01T00:00:00.000Z" null
evidence="$(HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self --last-branch-instant "$SLUG" --ignore-to 2>&1)"
check "19j. --last-branch-instant counts a subagent filed beside the later copy only (got $evidence)" \
  "[ \"\$evidence\" = '$AGENT_END_BOUND' ]"
rm -f "$PLANNING"; capture > "$TMP/out19k.txt"
check "19k. the capture prices that subagent too: the total rises past the long copy's" \
  "python3 -c \"import sys; sys.exit(0 if float('$(total_of "$PLANNING")') > float('$long_total') + 1e-9 else 1)\" && [ \"\$(python3 -c \"import json;print(len(json.load(open('$PLANNING')).get('subagents', [])))\")\" = 1 ]"

# A split: the walked directory holds the session up to the move, the other only what came
# after (no line in both). Both stretches are the session's cost, so the capture prices
# their sum — the long copy's two responses — where pricing either file alone under-priced it.
rm -rf "$OTHER_PROJECT/$SESSION_C"
rm -f "$PROJECTS/$SESSION_C.jsonl" "$OTHER_PROJECT/$SESSION_C.jsonl"
short_copy > "$PROJECTS/$SESSION_C.jsonl"
session_line "$SESSION_C" "$AT" "$BRANCH" "msg-c2" "$MODEL" "$LATER_INSTANT" 100 "$LONG_OUTPUT" 0 0 0 > "$OTHER_PROJECT/$SESSION_C.jsonl"
write_manifest "2026-07-01T00:00:00.000Z"
rm -f "$PLANNING"; capture > "$TMP/out19l.txt"
check "19l. a session split across two directories is priced as the sum of both, once" \
  "python3 -c \"import sys; sys.exit(0 if abs(float('$(total_of "$PLANNING")') - float('$long_total')) < 1e-9 else 1)\" && [ \"\$(python3 -c \"import json;print(len(json.load(open('$PLANNING'))['sessions']))\")\" = 1 ]"
check "19m. ... and the warning says both were merged, with no line counted twice" \
  "grep -qF '$PROJECTS/$SESSION_C.jsonl (1 lines), $OTHER_PROJECT/$SESSION_C.jsonl (1 lines); 0 line(s) held by more than one copy counted once' '$TMP/out19l.txt'"

# A subagent split as its session is (self/features/gate-speed/, item 3): the delegate ran
# while the working directory moved, so its transcript is filed under both of the session's
# directories, each holding a stretch. It is one delegate, priced as the sum of both
# stretches — the same total as the whole transcript in one file — where the capture once
# priced the first file it met and passed over the second as the same agent id.
AGENT_SPLIT_FIRST_INSTANT="2026-07-01T10:32:00.000Z"
AGENT_SPLIT_LATER_INSTANT="2026-07-01T10:40:00.000Z"
AGENT_SPLIT_END_BOUND="2026-07-01T10:40:01Z"
AGENT_SPLIT_FIRST_OUTPUT=3000
AGENT_SPLIT_LATER_OUTPUT=5000
agent_split_first() {
  subagent_prompt_line "$SESSION_C" "$AGENT_C" "$AT" "$BRANCH" "$AGENT_START_INSTANT" "a delegate"
  subagent_line "$SESSION_C" "$AGENT_C" "$AT" "$BRANCH" "msg-a1" "$MODEL" "$AGENT_SPLIT_FIRST_INSTANT" 100 "$AGENT_SPLIT_FIRST_OUTPUT" 0 0 0
}
agent_split_later() {
  subagent_line "$SESSION_C" "$AGENT_C" "$AT" "$BRANCH" "msg-a2" "$MODEL" "$AGENT_SPLIT_LATER_INSTANT" 100 "$AGENT_SPLIT_LATER_OUTPUT" 0 0 0
}
mkdir -p "$PROJECTS/$SESSION_C/subagents" "$OTHER_PROJECT/$SESSION_C/subagents"
{ agent_split_first; agent_split_later; } > "$PROJECTS/$SESSION_C/subagents/agent-$AGENT_C.jsonl"
rm -f "$PLANNING"; capture > "$TMP/out19n-whole.txt"
agent_whole_total="$(total_of "$PLANNING")"
agent_split_first > "$PROJECTS/$SESSION_C/subagents/agent-$AGENT_C.jsonl"
agent_split_later > "$OTHER_PROJECT/$SESSION_C/subagents/agent-$AGENT_C.jsonl"
rm -f "$PLANNING"; capture > "$TMP/out19n.txt"
check "19n. a subagent split across the session's two directories is priced as the sum of both, once" \
  "python3 -c \"import sys; sys.exit(0 if float('$agent_whole_total') > float('$long_total') and abs(float('$(total_of "$PLANNING")') - float('$agent_whole_total')) < 1e-9 else 1)\" && [ \"\$(python3 -c \"import json;print(len(json.load(open('$PLANNING')).get('subagents', [])))\")\" = 1 ]"
evidence="$(HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self --last-branch-instant "$SLUG" --ignore-to 2>&1)"
check "19o. --last-branch-instant reads the split subagent as one: one second past its later stretch (got $evidence)" \
  "[ \"\$evidence\" = '$AGENT_SPLIT_END_BOUND' ]"
rm -rf "$PROJECTS/$SESSION_C" "$OTHER_PROJECT/$SESSION_C"

# One unreadable copy (item 3): the later copy is not UTF-8, so it cannot be read. The
# capture skips it with a warning naming the file and prices the copy it could read, where
# it once stopped on the decode error; an unreadable file in the walked directory is passed
# over the same way.
printf '\377\376{"not": "utf-8"}\n' > "$OTHER_PROJECT/$SESSION_C.jsonl"
UNREADABLE_WALKED="$PROJECTS/dddddddd-0000-0000-0000-00000000000d.jsonl"
printf '\377\376\n' > "$UNREADABLE_WALKED"
rm -f "$PLANNING"; capture > "$TMP/out19p.txt"; rc19p=$?
check "19p. an unreadable copy is skipped, not fatal: the capture prices the readable copy alone (exit $rc19p)" \
  "[ $rc19p -eq 0 ] && python3 -c \"import sys; sys.exit(0 if abs(float('$(total_of "$PLANNING")') - float('$short_total')) < 1e-9 else 1)\""
check "19q. ... with a warning naming each unreadable file" \
  "grep -qF 'transcript $OTHER_PROJECT/$SESSION_C.jsonl could not be read' '$TMP/out19p.txt' && grep -qF 'transcript $UNREADABLE_WALKED could not be read' '$TMP/out19p.txt'"

# The close's claim check over the same files (self/features/capture-unreadable-transcripts,
# item 1): the session is claimed, yet a non-UTF-8 `*.jsonl` sits beside it in the walked
# directory, its second copy is not UTF-8 and one of its delegates' transcripts is not
# either. The check names every one and stops on its own exit code, where it once dropped
# the capture's warnings and passed. The listings over the same fixture (item 2) skip each
# file with a warning naming it, exit 0 and list the readable session and delegate.
UNREADABLE_AGENT="$PROJECTS/$SESSION_C/subagents/agent-unreadable.jsonl"
mkdir -p "$PROJECTS/$SESSION_C/subagents"
agent_split_first > "$PROJECTS/$SESSION_C/subagents/agent-$AGENT_C.jsonl"
printf '\377\376\n' > "$UNREADABLE_AGENT"
UNREADABLE_EXIT="$(sed -n 's/^CLAIM_CHECK_UNREADABLE_EXIT = //p' "$AT/analysis/capture_planning.py")"
HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self --claim-check "$SLUG" > "$TMP/out19s.txt" 2>&1; rc19s=$?
check "19s. the claim check over a claimed session with unreadable transcripts beside it exits $UNREADABLE_EXIT, not 0 (got $rc19s)" \
  "[ -n '$UNREADABLE_EXIT' ] && [ $rc19s -eq '$UNREADABLE_EXIT' ]"
check "19t. ... naming every unreadable file: the walked one, the second copy, the delegate's" \
  "grep -qF 'transcript $UNREADABLE_WALKED could not be read' '$TMP/out19s.txt' && grep -qF 'transcript $OTHER_PROJECT/$SESSION_C.jsonl could not be read' '$TMP/out19s.txt' && grep -qF 'transcript $UNREADABLE_AGENT could not be read' '$TMP/out19s.txt'"
HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self --list-sessions > "$TMP/out19u.txt" 2>&1; rc19u=$?
check "19u. --list-sessions over the same fixture exits 0, names the unreadable file and lists the readable session (got $rc19u)" \
  "[ $rc19u -eq 0 ] && grep -qF 'transcript $UNREADABLE_WALKED could not be read' '$TMP/out19u.txt' && grep -qF '$SESSION_C' '$TMP/out19u.txt'"
HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self --list-subagents > "$TMP/out19v.txt" 2>&1; rc19v=$?
check "19v. --list-subagents over it exits 0, names the unreadable delegate and lists the readable one (got $rc19v)" \
  "[ $rc19v -eq 0 ] && grep -qF 'transcript $UNREADABLE_AGENT could not be read' '$TMP/out19v.txt' && grep -qF '$AGENT_C' '$TMP/out19v.txt'"
rm -f "$UNREADABLE_WALKED" "$OTHER_PROJECT/$SESSION_C.jsonl" "$UNREADABLE_AGENT"
HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self --claim-check "$SLUG" > "$TMP/out19w.txt" 2>&1; rc19w=$?
check "19w. ... with the unreadable files gone, the same claim check passes, the build claimed (got $rc19w)" \
  "[ $rc19w -eq 0 ] && grep -qF 'the build is claimed' '$TMP/out19w.txt'"
# Round 2: exit 8 only for a file this feature could claim. A delegate transcript that is not
# UTF-8 under another repo's project directory, of a session this feature never claims, is met
# by the auto-claim's scan of every project directory — a named WARN line, and the check goes
# on; it once refused every close on the machine.
FOREIGN_SESSION="ffffffff-0000-0000-0000-00000000000f"
FOREIGN_AGENT="$FAKE_HOME/.claude/projects/-another-repo/$FOREIGN_SESSION/subagents/agent-foreign.jsonl"
mkdir -p "$(dirname "$FOREIGN_AGENT")"
printf '\377\376\n' > "$FOREIGN_AGENT"
HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self --claim-check "$SLUG" > "$TMP/out19x.txt" 2>&1; rc19x=$?
check "19x. an unreadable delegate transcript in another repo's project directory is a WARN naming it, and the claim check passes (got $rc19x)" \
  "[ $rc19x -eq 0 ] && grep -F 'transcript $FOREIGN_AGENT could not be read' '$TMP/out19x.txt' | grep >/dev/null '^WARN: ' && grep -qF 'the build is claimed' '$TMP/out19x.txt'"
rm -rf "$FAKE_HOME/.claude/projects/-another-repo"
# Round 3: the same place, but the delegate's brief still names this feature on its first
# line, and only a later line is not UTF-8. Read lossily, the header claims it: exit 8,
# naming the file — the cross-checkout delegate the brief header exists for.
BRIEFED_AGENT="$FAKE_HOME/.claude/projects/-another-repo/$FOREIGN_SESSION/subagents/agent-briefed.jsonl"
mkdir -p "$(dirname "$BRIEFED_AGENT")"
{
  subagent_prompt_line "$FOREIGN_SESSION" "briefed" "/elsewhere" "$BRANCH" "$AGENT_START_INSTANT" "feature: agentTooling/$SLUG\\nthe brief"
  printf '\377\376 not utf-8\n'
} > "$BRIEFED_AGENT"
HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self --claim-check "$SLUG" > "$TMP/out19y.txt" 2>&1; rc19y=$?
check "19y. an unreadable delegate under another repo whose brief header still names this feature exits $UNREADABLE_EXIT, naming it (got $rc19y)" \
  "[ $rc19y -eq '$UNREADABLE_EXIT' ] && grep -F 'transcript $BRIEFED_AGENT could not be read' '$TMP/out19y.txt' | grep >/dev/null '^  unreadable  '"
rm -rf "$FAKE_HOME/.claude/projects/-another-repo"
# ... its counter-case: the same file, its legible header naming another feature
# (`<slug>-two`, a partial match being no match): a WARN, and the check passes.
mkdir -p "$(dirname "$BRIEFED_AGENT")"
{
  subagent_prompt_line "$FOREIGN_SESSION" "briefed" "/elsewhere" "$BRANCH" "$AGENT_START_INSTANT" "feature: agentTooling/$SLUG-two\\nthe brief"
  printf '\377\376 not utf-8\n'
} > "$BRIEFED_AGENT"
HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self --claim-check "$SLUG" > "$TMP/out19y2.txt" 2>&1; rc19y2=$?
check "19y2. ... whose legible header names another feature is a WARN naming it, and the claim check passes (got $rc19y2)" \
  "[ $rc19y2 -eq 0 ] && grep -F 'transcript $BRIEFED_AGENT could not be read' '$TMP/out19y2.txt' | grep >/dev/null '^WARN: ' && grep -qF 'the build is claimed' '$TMP/out19y2.txt'"
rm -rf "$FAKE_HOME/.claude/projects/-another-repo"
# ... and a delegate this manifest pins, its unreadable transcript under another repo's
# session that nothing claims (no header readable at all): the pin claims it, exit 8.
PINNED_AGENT_ID="agentp00-0000-0000-0000-000000000005"
PINNED_AGENT="$FAKE_HOME/.claude/projects/-another-repo/$FOREIGN_SESSION/subagents/agent-$PINNED_AGENT_ID.jsonl"
mkdir -p "$(dirname "$PINNED_AGENT")"
printf '\377\376\n' > "$PINNED_AGENT"
cat > "$FEATURE_DIR/README.md" <<EOF
# $SLUG

Fixture feature for self/tests/capture-guard.sh.

\`\`\`json
{
  "slug": "$SLUG",
  "branches": ["$BRANCH"],
  "session_window": {"from": "2026-07-01T00:00:00.000Z", "to": "2099-01-01T00:00:00.000Z"},
  "exclude_sessions": [],
  "subagents": ["$PINNED_AGENT_ID"]
}
\`\`\`
EOF
HOME="$FAKE_HOME" python3 "$AT/analysis/capture_planning.py" --self --claim-check "$SLUG" > "$TMP/out19z.txt" 2>&1; rc19z=$?
check "19z. an unreadable transcript of a delegate the manifest pins, under another repo's unclaimed session, exits $UNREADABLE_EXIT, naming it (got $rc19z)" \
  "[ $rc19z -eq '$UNREADABLE_EXIT' ] && grep -F 'transcript $PINNED_AGENT could not be read' '$TMP/out19z.txt' | grep >/dev/null '^  unreadable  '"
rm -rf "$FAKE_HOME/.claude/projects/-another-repo"
write_manifest "2026-07-01T00:00:00.000Z"
rm -rf "$PROJECTS/$SESSION_C"

# Parsed once (item 3): a session with one copy is read by the walk, and `load_session` takes
# those lines rather than parsing the file again. Every transcript file the capture reads is
# counted, in-process, and none may be read twice.
PARSE_COUNT_SCRIPT="$TMP/parse-count.py"
cat > "$PARSE_COUNT_SCRIPT" <<'PY'
import collections, os, sys
capture_py, slug = sys.argv[1], sys.argv[2]
sys.path.insert(0, os.path.dirname(capture_py))
import capture_planning
counts = collections.Counter()
read = capture_planning.load_transcript_lines
def counting(path):
    counts[str(path)] += 1
    return read(path)
capture_planning.load_transcript_lines = counting
sys.argv = [capture_py, "--self", slug]
try:
    capture_planning.main()
except SystemExit:
    pass
print("PARSES", max(counts.values()) if counts else 0, len(counts))
PY
rm -f "$PLANNING"
parses="$(HOME="$FAKE_HOME" python3 "$PARSE_COUNT_SCRIPT" "$AT/analysis/capture_planning.py" "$SLUG" 2>&1 | grep '^PARSES')"
check "19r. a single-copy session's transcript is parsed once by the capture (got: $parses)" \
  "[ \"\$parses\" = 'PARSES 1 1' ]"
rm -rf "$OTHER_PROJECT" "$SECOND_PROJECT"
rm -f "$PROJECTS"/*.jsonl "$PLANNING"

echo
if [ "$fails" -eq 0 ]; then
  echo "capture-guard: all checks passed"
else
  echo "capture-guard: $fails check(s) failed"
fi
exit $([ "$fails" -eq 0 ] && echo 0 || echo 1)
