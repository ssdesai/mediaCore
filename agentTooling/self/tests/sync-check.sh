#!/usr/bin/env bash
set -uo pipefail

# Self-test for sync-plans.sh --check, the template-version line, and update.sh
# (self/features/sweep-and-check/README.md). Run by self/gate.sh, or by hand:
# bash self/tests/sync-check.sh
#
# Copies the real sync-plans.sh, update.sh, templates/ and hooks/ (a missing update.sh is
# tolerated — RED until plan 77 lands, the cost-recovery.sh convention) into two
# throwaway fixtures. hooks/ rides along because sync-plans.sh calls
# hooks/wire-settings.py to wire .claude/settings.json; without it every --check would
# carry a SKIPPED line and never reach rc 0. No model, no network.
#
# Fixture A — a consuming repo at $TMP/consumer, git initted with one commit, holding
# copies of sync-plans.sh, update.sh, templates/ and hooks/ under agentTooling/. Asserts
# the --check contract: a fresh seed reports the six generated stubs, the three
# repo-owned scripts in-sync (template-version 4, 7, 2 in that order — gate.sh and
# worktree-setup.sh 2 source plans/environment.sh, and the gate resumes, since
# execution-profiles; gate.sh is at 4 since gate-readable-failures), environment.sh in-sync at 1 and cloud-setup.sh at 3 (the first not
# executable, since it is sourced), one SessionStart entry for session-start.sh that a second
# sync does not double, and the hook wiring it just wrote in-sync, with only
# PROJECT_FACTS.md unfilled, rc 1, "needs attention: 1 item(s)"; the seeded BACKLOG.md
# is in-sync rather than a second unfilled item, since an empty backlog is a correct
# steady state, and the generated plans/README.md names it; filling
# PROJECT_FACTS.md brings it to rc 0 "is in sync"; a stub edited out from under the
# template reports EDITED with the line it would drop and --check writes nothing, while
# the plain sync repairs it as OVERWROTE;
# deleting a script's template-version line reports DRIFT (both under --check and the
# plain sync, which still keeps the file), and so does a pr.sh still at 4 (4 < 9 —
# fixtures/pr-v4.sh), at 5 (5 < 9 — fixtures/pr-v5.sh, whose merge request is still
# `gh pr merge`) or at 6 (6 < 9 — fixtures/pr-v6.sh, whose already-open path leaves the
# body at round 1's); a body-only edit below a script's
# REPO-SPECIFIC marker is not drift; a deleted repo-owned script reports missing and
# the plain sync recreates it; BACKLOG.md with a repo's own entry in it survives a sync
# byte-identical and is re-seeded when deleted; a deleted environment.sh and
# cloud-setup.sh are each reported `missing` (design §7's MISSING, the BACKLOG.md line)
# and re-seeded; cloud-setup.sh is a silent no-op under the local profile or with no
# env-profile.sh beside it and runs its skeleton under cloud; environment.sh refuses to
# run as a program and sources cleanly under the gate's `set -u` in both profiles; the
# seeded gate.sh and worktree-setup.sh source plans/environment.sh when present and run
# without it; and an unknown flag is a usage error, exit 2. It also
# reads (never writes) the real checkout, asserting gate.sh/pr.sh/worktree-setup.sh
# carry the same template-version in templates/plans/ and in self/, and that the upstream
# URL is ONE string across the three places that mirror it by hand — analysis/roots.py's
# SELF_CORPUS_IDENTITY, update.sh's DEFAULT_REMOTE and the root README.md's git subtree
# commands (section 8b).
#
# Fixture B — a subtree cycle: a bare $TMP/upstream.git, a $TMP/work clone that commits
# the same three copies as main, and $TMP/consumer2, which `git subtree add`s it at
# agentTooling/, seeds plans/ and fills PROJECT_FACTS.md. Asserts update.sh: a pull with
# a clean tree brings across a new upstream file and re-runs sync-plans.sh, rc 0; a
# dirty tree refuses without pulling, naming the untracked file, rc 1; running it from
# the source checkout itself (no prefix to pull into) refuses naming "source checkout",
# rc 1; and an unknown flag is a usage error, exit 2.
#
# Depends on git subtree being available and on the three templates
# (templates/plans/{gate,pr,worktree-setup}.sh) carrying a `# template-version: <N>`
# line, which plan 77 adds — RED until then.

AT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
TMP="$(cd "$TMP" && pwd -P)"

fails=0
ok()   { echo "  ok    $1"; }
fail() { echo "  FAIL  $1"; fails=$((fails + 1)); }
check() { if eval "$2"; then ok "$1"; else fail "$1"; fi; }

# tv <file> — the template-version integer, or empty if the line is absent.
tv() { sed -n 's/^# template-version:[[:space:]]*\([0-9][0-9]*\).*/\1/p' "$1" 2>/dev/null | head -n 1; }

# ── Fixture C constants: the routing-migration fixture used by phases 13-14 below ──
# One session id and instant, reused by every consumer built for those phases.
ROUTING_LABEL_WIDTH=11                                       # sync-plans.sh's own STATUS_COL_WIDTH
ROUTING_FIXTURE_SESSION_ID="r0000000-0000-0000-0000-0000000000aa"
ROUTING_FIXTURE_CAPTURED_AT="2026-09-11T09:00:00Z"

# routing_line <rest> — one "routing" status line exactly as sync-plans.sh's own
# printf "  %-${STATUS_COL_WIDTH}s%s\n" prints it.
routing_line() { printf "  %-${ROUTING_LABEL_WIDTH}s%s" "routing" "$1"; }

# write_legacy_routing_record <legacy-dir> <analysis-dir> <launched-in> — a legacy
# record naming slugs a and b in features_started, serialized with routing.py's own
# routing.serialize so the byte-equality checks in phases 13-14 compare against the
# exact bytes the migration itself would produce, not a hand-typed guess at the
# format.
write_legacy_routing_record() {
  local dir="$1" analysis_dir="$2" launched_in="$3"
  mkdir -p "$dir"
  python3 -c '
import sys
sys.path.insert(0, sys.argv[1])
import routing
record = {
    "captured_at": sys.argv[4],
    "cost_usd": 1.0,
    "duration_s": 60,
    "ended_at": sys.argv[4],
    "features_started": [{"slug": "a", "at": None}, {"slug": "b", "at": None}],
    "git_branch": "main",
    "launched_in": sys.argv[2],
    "model": "claude-opus-5",
    "session_id": sys.argv[3],
    "started_at": sys.argv[4],
}
sys.stdout.write(routing.serialize(record))
' "$analysis_dir" "$launched_in" "$ROUTING_FIXTURE_SESSION_ID" "$ROUTING_FIXTURE_CAPTURED_AT" \
    > "$dir/$ROUTING_FIXTURE_SESSION_ID.json"
}

echo "sync-check"

# ── Fixture A: a consuming repo ─────────────────────────────────────────────────
CONSUMER="$TMP/consumer"
mkdir -p "$CONSUMER/agentTooling"
cp "$AT/sync-plans.sh" "$CONSUMER/agentTooling/sync-plans.sh" 2>/dev/null || true
cp "$AT/update.sh" "$CONSUMER/agentTooling/update.sh" 2>/dev/null || true
cp -r "$AT/templates" "$CONSUMER/agentTooling/templates" 2>/dev/null || true
cp -r "$AT/hooks" "$CONSUMER/agentTooling/hooks" 2>/dev/null || true
# The detector the seeded cloud-setup.sh and environment.sh ask (section 6l onwards)
cp "$AT/env-profile.sh" "$CONSUMER/agentTooling/env-profile.sh" 2>/dev/null || true
chmod +x "$CONSUMER/agentTooling/sync-plans.sh" "$CONSUMER/agentTooling/update.sh" 2>/dev/null || true
S="$CONSUMER/agentTooling/sync-plans.sh"
unset GATE_RESUME

git -C "$CONSUMER" init -q
git -C "$CONSUMER" symbolic-ref HEAD refs/heads/main
git -C "$CONSUMER" config user.email test@example.invalid
git -C "$CONSUMER" config user.name "sync-check test"
git -C "$CONSUMER" add -A && git -C "$CONSUMER" commit -q -m "init"

"$S" >/dev/null 2>&1

# ── 1. fresh seed: everything in-sync except the unfilled skeleton ─────────────
out="$("$S" --check 2>&1)"; rc=$?
check "1a. --check rc 1 on a fresh seed (got $rc)" '[[ $rc -eq 1 ]]'
for rel in README.md interactive/README.md features/README.md features/TEMPLATE.md .gitignore ORCHESTRATOR_BRIEF.md ORCHESTRATOR_SESSION_BRIEF.md; do
  check "1b. in-sync stub $rel" "grep -qF \"  in-sync    plans/$rel\" <<<\"\$out\""
done
check "1c. gate.sh in-sync (template-version 4)" 'grep -qF "  in-sync    plans/gate.sh (template-version 4)" <<<"$out"'
check "1d. pr.sh in-sync (template-version 9)" 'grep -qF "  in-sync    plans/pr.sh (template-version 9)" <<<"$out"'
check "1e. worktree-setup.sh in-sync (template-version 2)" 'grep -qF "  in-sync    plans/worktree-setup.sh (template-version 2)" <<<"$out"'
check "1f. gate.sh, pr.sh, worktree-setup.sh lines appear in that order" \
  '[[ "$out" == *"plans/gate.sh (template-version 4)"*"plans/pr.sh (template-version 9)"*"plans/worktree-setup.sh (template-version 2)"* ]]'
# The two seeded adapters of design §7: environment.sh (profile facts, SOURCED by the gate,
# worktree-setup.sh and the repo's own scripts — so not executable) and cloud-setup.sh (the
# once-per-container step a SessionStart hook runs — executable), both repo-owned and
# versioned like the scripts above.
check "1l. environment.sh in-sync (template-version 1)" 'grep -qF "  in-sync    plans/environment.sh (template-version 1)" <<<"$out"'
check "1m. cloud-setup.sh in-sync (template-version 3)" 'grep -qF "  in-sync    plans/cloud-setup.sh (template-version 3)" <<<"$out"'
check "1n. environment.sh is seeded not executable, cloud-setup.sh executable" \
  '[[ -f "$CONSUMER/plans/environment.sh" && ! -x "$CONSUMER/plans/environment.sh" && -x "$CONSUMER/plans/cloud-setup.sh" ]]'
session_entries() { python3 -c 'import json,sys; s=json.load(open(sys.argv[1])); print(sum(1 for e in (s.get("hooks") or {}).get("SessionStart") or [] for h in e.get("hooks") or [] if "session-start.sh" in h.get("command", "")))' "$1" 2>/dev/null; }
check "1o. the seed wired one SessionStart entry running agentTooling/session-start.sh" \
  '[[ "$(session_entries "$CONSUMER/.claude/settings.json")" == 1 ]]'
"$S" >/dev/null 2>&1
check "1p. ... and a second sync leaves it at one" \
  '[[ "$(session_entries "$CONSUMER/.claude/settings.json")" == 1 ]]'
check "1g. unfilled PROJECT_FACTS.md" 'grep -qF "  unfilled   plans/PROJECT_FACTS.md" <<<"$out"'
check "1h. last line: needs attention 1 item(s)" '[[ "$(tail -1 <<<"$out")" == "needs attention: 1 item(s) above." ]]'
# BACKLOG.md, seeded beside PROJECT_FACTS.md. An EMPTY backlog is the correct steady
# state for a repo that has closed everything it found, so a present one is in-sync
# rather than "unfilled" — 1h is the assertion that says so, since a second unfilled
# item would have made it 2.
check "1i. in-sync plans/BACKLOG.md" 'grep -qF "  in-sync    plans/BACKLOG.md" <<<"$out"'
check "1j. the seeded BACKLOG.md is the skeleton header and no entries" \
  '[[ -f "$CONSUMER/plans/BACKLOG.md" ]] && head -1 "$CONSUMER/plans/BACKLOG.md" | grep >/dev/null -F "# Backlog" && ! grep -q "^- " "$CONSUMER/plans/BACKLOG.md"'
# The other half of item 10: humanNetworkMap added this line to its generated
# plans/README.md by hand and the next sync overwrote it, because the stub is GENERATED
# and the template had no such entry.
check "1k. the generated plans/README.md names BACKLOG.md" 'grep -qF "BACKLOG.md" "$CONSUMER/plans/README.md"'

# ── 2. filling PROJECT_FACTS.md clears the only item ────────────────────────────
echo "extra fact" >> "$CONSUMER/plans/PROJECT_FACTS.md"
out="$("$S" --check 2>&1)"; rc=$?
check "2a. --check rc 0 after filling PROJECT_FACTS.md (got $rc)" '[[ $rc -eq 0 ]]'
check "2b. last line: in sync" '[[ "$(tail -1 <<<"$out")" == "plans/ and the hook wiring are in sync with agentTooling/." ]]'

# ── 3. a hand-edited generated stub, --check writes nothing, plain sync repairs it ─
# The stub matches no template version the fixture committed, so it is a hand edit:
# EDITED and OVERWROTE, each with the dropped line. The upstream half of the
# classification is self/tests/generated-hand-edit.sh.
echo "extra readme line" >> "$CONSUMER/plans/README.md"
cp "$CONSUMER/plans/README.md" "$TMP/README.md.before"
out="$("$S" --check 2>&1)"; rc=$?
check "3a. --check rc 1 after README.md drift (got $rc)" '[[ $rc -eq 1 ]]'
check "3b. EDITED plans/README.md line, and the line it would drop" \
  'grep -qF "  EDITED     plans/README.md (hand-edited; sync-plans.sh would drop the 1 line(s) below" <<<"$out" && grep -qxF "             | extra readme line" <<<"$out"'
check "3c. --check wrote nothing (README.md unchanged)" 'cmp -s "$CONSUMER/plans/README.md" "$TMP/README.md.before"'
out2="$("$S" 2>&1)"
check "3d. plain sync prints OVERWROTE README.md" 'grep -qF "  OVERWROTE  plans/README.md (hand-edited; dropped the 1 line(s) below" <<<"$out2"'
out3="$("$S" --check 2>&1)"; rc3=$?
check "3e. --check rc 0 again (got $rc3)" '[[ $rc3 -eq 0 ]]'

# ── 4. a repo-owned script missing its template-version line: DRIFT ─────────────
awk '!/^# template-version:/' "$CONSUMER/plans/pr.sh" > "$TMP/pr.sh.stripped" && mv "$TMP/pr.sh.stripped" "$CONSUMER/plans/pr.sh"
out="$("$S" --check 2>&1)"; rc=$?
check "4a. --check rc 1 after stripping pr.sh's version line (got $rc)" '[[ $rc -eq 1 ]]'
line="$(grep -F 'plans/pr.sh (template-version 0 < 9' <<<"$out")"
check "4b. DRIFT line for pr.sh" '[[ "$line" == "  DRIFT      plans/pr.sh (template-version 0 < 9;"* ]]'
out2="$("$S" 2>&1)"; rc2=$?
check "4c. plain sync also rc 1" '[[ $rc2 -eq 1 ]]'
line2="$(grep -F 'plans/pr.sh (template-version 0 < 9' <<<"$out2")"
check "4d. plain sync also prints the DRIFT line" '[[ "$line2" == "  DRIFT      plans/pr.sh (template-version 0 < 9;"* ]]'
check "4e. plain sync still prints kept pr.sh" 'grep -qF "  kept       plans/pr.sh" <<<"$out2"'
# A copy seeded at 4 and never hand-merged — every consuming repo the day the forge
# adapter lands (README.md → "Adopting the forge adapter"): the v4 -> v5 bump is drift
# like any other, reported by the same compare and pointing at the same hand-merge
# sections. fixtures/pr-v4.sh is the template as it stood at 4.
cp "$AT/self/tests/fixtures/pr-v4.sh" "$CONSUMER/plans/pr.sh"
out="$("$S" --check 2>&1)"; rc=$?
check "4f. --check rc 1 on a pr.sh still at template-version 4 (got $rc)" '[[ $rc -eq 1 ]]'
check "4g. ... with a DRIFT line naming 4 < 9 and the hand-merge" \
  'grep -qF "  DRIFT      plans/pr.sh (template-version 4 < 9; hand-merge, see agentTooling/README.md -> Updating)" <<<"$out"'
# A copy at 5 — the forge adapter's open path, its merge request still `gh pr merge`,
# GraphQL the cloud proxy refuses — is drift the same way: v6 sends the merge request
# through forge.sh auto-merge. fixtures/pr-v5.sh is the template as it stood at 5.
cp "$AT/self/tests/fixtures/pr-v5.sh" "$CONSUMER/plans/pr.sh"
out="$("$S" --check 2>&1)"; rc=$?
check "4h. --check rc 1 on a pr.sh still at template-version 5, naming 5 < 9 (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -qF "  DRIFT      plans/pr.sh (template-version 5 < 9; hand-merge, see agentTooling/README.md -> Updating)" <<<"$out"'
# A copy at 6 — which says "already open" and leaves a re-closed PR's body at round 1's —
# is drift the same way: v7 refreshes the body through forge.sh pr-edit
# (self/features/pr-body-refresh/). fixtures/pr-v6.sh is the template as it stood at 6.
cp "$AT/self/tests/fixtures/pr-v6.sh" "$CONSUMER/plans/pr.sh"
out="$("$S" --check 2>&1)"; rc=$?
check "4i. --check rc 1 on a pr.sh still at template-version 6, naming 6 < 9 (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -qF "  DRIFT      plans/pr.sh (template-version 6 < 9; hand-merge, see agentTooling/README.md -> Updating)" <<<"$out"'
cp "$CONSUMER/agentTooling/templates/plans/pr.sh" "$CONSUMER/plans/pr.sh"
chmod +x "$CONSUMER/plans/pr.sh"

# ── 5. a body-only edit below REPO-SPECIFIC is not drift ────────────────────────
gate_ln="$(grep -n 'REPO-SPECIFIC' "$CONSUMER/plans/gate.sh" | head -n 1 | cut -d: -f1)"
awk -v ln="$gate_ln" 'NR==ln{print; print "# sync-check: appended body line"; next}1' \
  "$CONSUMER/plans/gate.sh" > "$TMP/gate.sh.edited" && mv "$TMP/gate.sh.edited" "$CONSUMER/plans/gate.sh"
out="$("$S" --check 2>&1)"; rc=$?
check "5a. --check rc 0 after a body-only edit to gate.sh (got $rc)" '[[ $rc -eq 0 ]]'

# ── 6. a missing repo-owned script ───────────────────────────────────────────────
rm -f "$CONSUMER/plans/worktree-setup.sh"
out="$("$S" --check 2>&1)"; rc=$?
check "6a. --check rc 1 after removing worktree-setup.sh (got $rc)" '[[ $rc -eq 1 ]]'
check "6b. missing line for worktree-setup.sh" 'grep -qF "  missing    plans/worktree-setup.sh (never seeded; run sync-plans.sh)" <<<"$out"'
out2="$("$S" 2>&1)"
check "6c. plain sync recreates it" 'grep -qF "  created    plans/worktree-setup.sh" <<<"$out2"'
out3="$("$S" --check 2>&1)"; rc3=$?
check "6d. --check rc 0 after recreate (got $rc3)" '[[ $rc3 -eq 0 ]]'

# ── 6b. BACKLOG.md is seeded once and never overwritten ─────────────────────────
# The whole point of the stub: a repo writes entries into it, and the next
# `subtree pull` must not take them away — which is exactly what happened to
# humanNetworkMap's hand-added plans/README.md line and is why the entry now ships in
# the template instead.
printf '\n- **A real entry somebody wrote.** Assertion 6e.\n' >> "$CONSUMER/plans/BACKLOG.md"
cp "$CONSUMER/plans/BACKLOG.md" "$TMP/BACKLOG.md.before"
out2="$("$S" 2>&1)"
check "6e. plain sync keeps BACKLOG.md" 'grep -qF "  kept       plans/BACKLOG.md" <<<"$out2"'
check "6f. ...byte-identical, with the repo's own entry still in it" 'cmp -s "$CONSUMER/plans/BACKLOG.md" "$TMP/BACKLOG.md.before"'
out="$("$S" --check 2>&1)"; rc=$?
check "6g. --check rc 0 — an entry is content, not drift (got $rc)" '[[ $rc -eq 0 ]]'
rm -f "$CONSUMER/plans/BACKLOG.md"
out="$("$S" --check 2>&1)"; rc=$?
check "6h. --check rc 1 with BACKLOG.md deleted (got $rc)" '[[ $rc -eq 1 ]]'
check "6i. missing line for BACKLOG.md" 'grep -qF "  missing    plans/BACKLOG.md (never seeded; run sync-plans.sh)" <<<"$out"'
out2="$("$S" 2>&1)"
check "6j. plain sync re-seeds it" 'grep -qF "  created    plans/BACKLOG.md" <<<"$out2"'
out3="$("$S" --check 2>&1)"; rc3=$?
check "6k. --check rc 0 after re-seed (got $rc3)" '[[ $rc3 -eq 0 ]]'

# ── 6l. environment.sh and cloud-setup.sh: missing is reported, like BACKLOG.md ──
rm -f "$CONSUMER/plans/environment.sh" "$CONSUMER/plans/cloud-setup.sh"
out="$("$S" --check 2>&1)"; rc=$?
check "6l. --check rc 1 with environment.sh and cloud-setup.sh deleted (got $rc)" '[[ $rc -eq 1 ]]'
check "6m. missing line for environment.sh" 'grep -qF "  missing    plans/environment.sh (never seeded; run sync-plans.sh)" <<<"$out"'
check "6n. missing line for cloud-setup.sh" 'grep -qF "  missing    plans/cloud-setup.sh (never seeded; run sync-plans.sh)" <<<"$out"'
check "6o. ... two items, nothing else" '[[ "$(tail -1 <<<"$out")" == "needs attention: 2 item(s) above." ]]'
out2="$("$S" 2>&1)"
check "6p. plain sync re-seeds both" \
  'grep -qF "  created    plans/environment.sh" <<<"$out2" && grep -qF "  created    plans/cloud-setup.sh" <<<"$out2"'
out3="$("$S" --check 2>&1)"; rc3=$?
check "6q. --check rc 0 after re-seed (got $rc3)" '[[ $rc3 -eq 0 ]]'

# ── 6r. the seeded files do what design §7 says ──────────────────────────────────
# cloud-setup.sh is a no-op outside the cloud profile (it asks env-profile.sh, never the
# variables), and runs its body under it; with no detector beside it, it does nothing.
CS="$CONSUMER/plans/cloud-setup.sh"
out="$(cd "$CONSUMER" && env -u CLAUDE_CODE_REMOTE AGENTTOOLING_PROFILE=local "$CS" 2>&1)"; rc=$?
check "6r. cloud-setup.sh under the local profile: rc 0, prints nothing (got $rc: $out)" '[[ $rc -eq 0 && -z "$out" ]]'
out="$(cd "$CONSUMER" && env -u CLAUDE_CODE_REMOTE AGENTTOOLING_PROFILE=cloud "$CS" 2>&1)"; rc=$?
check "6s. cloud-setup.sh under the cloud profile: rc 0, its skeleton says it is unconfigured (got $rc)" \
  '[[ $rc -eq 0 ]] && grep -qF "cloud-setup.sh" <<<"$out"'
mv "$CONSUMER/agentTooling/env-profile.sh" "$TMP/env-profile.sh.aside"
out="$(cd "$CONSUMER" && env -u CLAUDE_CODE_REMOTE AGENTTOOLING_PROFILE=cloud "$CS" 2>&1)"; rc=$?
mv "$TMP/env-profile.sh.aside" "$CONSUMER/agentTooling/env-profile.sh"
check "6t. ... and with no detector beside it, rc 0 and nothing done (got $rc: $out)" '[[ $rc -eq 0 && -z "$out" ]]'
# environment.sh is sourced, never executed, and the seeded skeleton sources cleanly under
# the gate's `set -u` in both profiles.
out="$(cd "$CONSUMER" && bash "$CONSUMER/plans/environment.sh" 2>&1)"; rc=$?
check "6u. environment.sh run as a program refuses, saying to source it (got $rc)" \
  '[[ $rc -ne 0 ]] && grep -qi "source" <<<"$out"'
# (Run through bash: section 5's awk rewrite of plans/gate.sh dropped its mode bits.)
for prof in local cloud; do
  rm -f "$CONSUMER/plans/gate-report.txt"
  out="$(cd "$CONSUMER" && env -u CLAUDE_CODE_REMOTE AGENTTOOLING_PROFILE="$prof" bash "$CONSUMER/plans/gate.sh" 2>&1)"; rc=$?
  check "6v. the seeded gate sources the skeleton environment.sh under set -u ($prof): rc 0 (got $rc)" \
    '[[ $rc -eq 0 ]] && grep -q "^# VERDICT" "$CONSUMER/plans/gate-report.txt"'
done
# The gate and worktree-setup.sh source plans/environment.sh when it is present: a
# repo-owned environment.sh that leaves a mark when sourced shows both read it.
ENV_MARK="$TMP/environment-sourced"
cp "$CONSUMER/plans/environment.sh" "$TMP/environment.sh.seeded" 2>/dev/null
printf ': > "%s.$(basename "$0")"\n' "$ENV_MARK" > "$CONSUMER/plans/environment.sh"
(cd "$CONSUMER" && bash "$CONSUMER/plans/gate.sh" >/dev/null 2>&1)
(cd "$CONSUMER" && bash "$CONSUMER/plans/worktree-setup.sh" >/dev/null 2>&1)
check "6w. plans/gate.sh sources plans/environment.sh" '[[ -e "$ENV_MARK.gate.sh" ]]'
check "6x. plans/worktree-setup.sh sources plans/environment.sh" '[[ -e "$ENV_MARK.worktree-setup.sh" ]]'
rm -f "$CONSUMER/plans/environment.sh"
out="$(cd "$CONSUMER" && bash "$CONSUMER/plans/worktree-setup.sh" 2>&1)"; rc=$?
(cd "$CONSUMER" && bash "$CONSUMER/plans/gate.sh" >/dev/null 2>&1); rc_gate=$?
check "6y. ... and both run without one (worktree-setup rc $rc, gate rc $rc_gate)" \
  '[[ $rc -eq 0 && $rc_gate -eq 0 ]]'
cp "$TMP/environment.sh.seeded" "$CONSUMER/plans/environment.sh" 2>/dev/null

# ── 7. usage ──────────────────────────────────────────────────────────────────
"$S" --bogus >/dev/null 2>&1; rc=$?
check "7a. --bogus: exit 2 (got $rc)" '[[ $rc -eq 2 ]]'

# ── 8. the real checkout's copies agree with its templates (read-only) ──────────
for f in gate.sh pr.sh worktree-setup.sh open-session.sh; do
  tver="$(tv "$AT/templates/plans/$f")"
  sver="$(tv "$AT/self/$f")"
  check "8. $f: template-version is a non-empty integer and self/$f matches (template=$tver self=$sver)" \
    '[[ "$tver" =~ ^[0-9]+$ ]] && [[ "$tver" == "$sver" ]]'
done

# ── 8b. one upstream URL across roots.py, update.sh and README.md (read-only) ────────
# The same string is written by hand in three places and all three comments say they move
# together; this is what enforces it. The failure mode is silent and is the one
# self-corpus-identity exists to stop: move the remote in update.sh and not in roots.py
# and every new --self ledger claim carries a `repo` matching none of the historical rows,
# so one feature deduplicates against nothing and is counted twice. Three literal sources,
# one check, no model and no network — the parse is a literal read of each file, never an
# import of the repo's own configuration through some other layer.
identity_expr='import sys; sys.path.insert(0, sys.argv[1]); import roots; print(roots.SELF_CORPUS_IDENTITY)'
roots_identity="$(python3 -c "$identity_expr" "$AT/analysis" 2>/dev/null)"
update_remote="$(sed -n 's/^DEFAULT_REMOTE="\(.*\)"$/\1/p' "$AT/update.sh" | head -n 1)"
check "8b. analysis/roots.py declares a non-empty SELF_CORPUS_IDENTITY (got '$roots_identity')" \
  '[[ -n "$roots_identity" ]]'
check "8c. update.sh's DEFAULT_REMOTE is the same string (got '$update_remote')" \
  '[[ -n "$update_remote" && "$update_remote" == "$roots_identity" ]]'
check "8d. the root README.md's git subtree commands name it too" \
  'grep -F "git subtree" "$AT/README.md" | grep >/dev/null -F "$roots_identity"'

# ── Fixture B: a subtree cycle ───────────────────────────────────────────────────
UPSTREAM="$TMP/upstream.git"
WORK="$TMP/work"
CONSUMER2="$TMP/consumer2"

git init -q --bare "$UPSTREAM"
git clone -q "$UPSTREAM" "$WORK" 2>/dev/null
git -C "$WORK" symbolic-ref HEAD refs/heads/main
git -C "$WORK" config user.email test@example.invalid
git -C "$WORK" config user.name "sync-check test"
cp "$AT/sync-plans.sh" "$WORK/sync-plans.sh" 2>/dev/null || true
cp "$AT/update.sh" "$WORK/update.sh" 2>/dev/null || true
cp -r "$AT/templates" "$WORK/templates" 2>/dev/null || true
cp -r "$AT/hooks" "$WORK/hooks" 2>/dev/null || true
chmod +x "$WORK/sync-plans.sh" "$WORK/update.sh" 2>/dev/null || true
git -C "$WORK" add -A && git -C "$WORK" commit -q -m "upstream: sync-plans, update, templates"
git -C "$WORK" push -q origin main

mkdir -p "$CONSUMER2"
git -C "$CONSUMER2" init -q
git -C "$CONSUMER2" symbolic-ref HEAD refs/heads/main
git -C "$CONSUMER2" config user.email test@example.invalid
git -C "$CONSUMER2" config user.name "sync-check test"
echo "consumer2 root" > "$CONSUMER2/README.md"
git -C "$CONSUMER2" add -A && git -C "$CONSUMER2" commit -q -m "init"
git -C "$CONSUMER2" subtree add --prefix=agentTooling "$UPSTREAM" main --squash >/dev/null 2>&1
"$CONSUMER2/agentTooling/sync-plans.sh" >/dev/null 2>&1
echo "consumer2 fact" >> "$CONSUMER2/plans/PROJECT_FACTS.md"
git -C "$CONSUMER2" add -A && git -C "$CONSUMER2" commit -q -m "seed plans and fill facts"
# update.sh pulls only on a started feature's branch (LIFECYCLE.md -> "Propagate"), so
# the pulls below run on one — its branch and committed manifest, as a start leaves them.
# The refusals off such a branch are self/tests/propagation-pull.sh's.
PULL_SLUG="pull-agenttooling-pr9"
git -C "$CONSUMER2" checkout -q -b "$PULL_SLUG"
mkdir -p "$CONSUMER2/plans/features/$PULL_SLUG"
printf '# pull\n\n```json\n{"slug": "%s", "method": "hand", "plans": [], "branches": ["%s"]}\n```\n' \
  "$PULL_SLUG" "$PULL_SLUG" > "$CONSUMER2/plans/features/$PULL_SLUG/README.md"
git -C "$CONSUMER2" add -A && git -C "$CONSUMER2" commit -q -m "$PULL_SLUG: start"

echo "marker" > "$WORK/MARKER.txt"
git -C "$WORK" add -A && git -C "$WORK" commit -q -m "add MARKER.txt"
git -C "$WORK" push -q origin main

# ── 9. a clean pull ────────────────────────────────────────────────────────────
out="$(cd "$CONSUMER2/plans" && ../agentTooling/update.sh --remote "$UPSTREAM" 2>&1)"; rc=$?
check "9a. update.sh --remote: rc 0 (got $rc)" '[[ $rc -eq 0 ]]'
check "9b. MARKER.txt pulled in" '[[ -e "$CONSUMER2/agentTooling/MARKER.txt" ]]'
check "9c. output contains the pull line" 'grep -qF "  pull   agentTooling <- " <<<"$out"'
check "9d. output contains the sync line" 'grep -qF "  sync   agentTooling/sync-plans.sh" <<<"$out"'
subj="$(git -C "$CONSUMER2" log -1 --format=%s)"
check "9e. newest commit subject is a subtree merge or squash" '[[ "$subj" == "Merge commit"* || "$subj" == *"Squashed"* ]]'

# ── 10. a dirty tree refuses without pulling ─────────────────────────────────────
touch "$CONSUMER2/untracked.txt"
echo "marker2" > "$WORK/MARKER2.txt"
git -C "$WORK" add -A && git -C "$WORK" commit -q -m "add MARKER2.txt"
git -C "$WORK" push -q origin main
out="$(cd "$CONSUMER2/plans" && ../agentTooling/update.sh --remote "$UPSTREAM" 2>&1)"; rc=$?
check "10a. update.sh --remote with a dirty tree: rc 1 (got $rc)" '[[ $rc -eq 1 ]]'
check "10b. output names untracked.txt" 'grep -qF "untracked.txt" <<<"$out"'
check "10c. MARKER2.txt not pulled" '[[ ! -e "$CONSUMER2/agentTooling/MARKER2.txt" ]]'
rm -f "$CONSUMER2/untracked.txt"

# ── 11. run from the source checkout itself ──────────────────────────────────────
out="$("$WORK/update.sh" 2>&1)"; rc=$?
check "11a. update.sh from the source checkout: rc 1 (got $rc)" '[[ $rc -eq 1 ]]'
check "11b. output mentions source checkout" 'grep -qF "source checkout" <<<"$out"'

# ── 12. usage ──────────────────────────────────────────────────────────────────
"$CONSUMER2/agentTooling/update.sh" --bogus >/dev/null 2>&1; rc=$?
check "12a. update.sh --bogus: exit 2 (got $rc)" '[[ $rc -eq 2 ]]'

# ── Fixture C: the routing migration (self/features/ledger-and-routing/escalations/
# 01-review-opus.md) ─────────────────────────────────────────────────────────────
# sync-plans.sh's write path is the only place a consuming repo's legacy
# plans/routing/<id>.json ever moves: migrate_routing (sync-plans.sh:194) is called
# only at :284, after the stub and script copies, and never from the --check branch
# above it. Fixture A's $CONSUMER never copied analysis/{routing,pricing,roots,
# transcript}.py, so migrate_routing's own guard
# (`[[ -f "$ROUTING_MODULE" ]] || return 0`) always returned before routing.py
# --migrate was ever run — none of dropping the call, moving it to --check, or a
# features root that disagrees with sync-plans.sh's own PLANS_DIR would have turned
# this file red. A scaffold of its own, copying those four modules in.

# ── 13. the write path moves the legacy record ──────────────────────────────────
RC_CONSUMER="$TMP/consumer-routing"
mkdir -p "$RC_CONSUMER/agentTooling/analysis"
cp "$AT/sync-plans.sh" "$RC_CONSUMER/agentTooling/sync-plans.sh" 2>/dev/null || true
cp -r "$AT/templates" "$RC_CONSUMER/agentTooling/templates" 2>/dev/null || true
cp -r "$AT/hooks" "$RC_CONSUMER/agentTooling/hooks" 2>/dev/null || true
export RATES_LIVE_LOOKUP=off  # pricing.py never fetches LiteLLM here (self/tests/README.md)
for f in routing.py pricing.py litellm_prices.py rates_history.json roots.py transcript.py; do
  cp "$AT/analysis/$f" "$RC_CONSUMER/agentTooling/analysis/$f" 2>/dev/null || true
done
chmod +x "$RC_CONSUMER/agentTooling/sync-plans.sh" 2>/dev/null || true
RC_S="$RC_CONSUMER/agentTooling/sync-plans.sh"

mkdir -p "$RC_CONSUMER/plans/features/a" "$RC_CONSUMER/plans/features/b"
write_legacy_routing_record "$RC_CONSUMER/plans/routing" "$RC_CONSUMER/agentTooling/analysis" "$RC_CONSUMER"
RC_LEGACY="$RC_CONSUMER/plans/routing/$ROUTING_FIXTURE_SESSION_ID.json"
RC_TARGET_A="$RC_CONSUMER/plans/features/a/routing.json"
RC_TARGET_B="$RC_CONSUMER/plans/features/b/routing.json"
cp "$RC_LEGACY" "$TMP/routing-legacy.before"
RC_EXPECT_MOVED_A="$(routing_line "moved  $RC_LEGACY -> $RC_TARGET_A")"
RC_EXPECT_MOVED_B="$(routing_line "moved  $RC_LEGACY -> $RC_TARGET_B")"

out="$("$RC_S" 2>&1)"
check "13a. write path leaves plans/features/a/routing.json byte-equal to the legacy record" \
  'cmp -s "$TMP/routing-legacy.before" "$RC_TARGET_A"'
check "13b. ...and plans/features/b/routing.json too" \
  'cmp -s "$TMP/routing-legacy.before" "$RC_TARGET_B"'
check "13c. plans/routing/ is removed entirely" '[[ ! -d "$RC_CONSUMER/plans/routing" ]]'
check "13d. one routing 'moved' line for slug a, naming source and target" \
  'grep -qF "$RC_EXPECT_MOVED_A" <<<"$out"'
check "13e. one routing 'moved' line for slug b, naming source and target" \
  'grep -qF "$RC_EXPECT_MOVED_B" <<<"$out"'
check "13f. exactly two routing-migration 'moved' lines printed" \
  '[[ "$(grep -c "^  routing    moved  " <<<"$out")" -eq 2 ]]'

# ── 13g-h. a second write-path sync over the same corpus is a no-op ─────────────
out2="$("$RC_S" 2>&1)"
check "13g. a second write-path sync prints no routing line" \
  '! grep -q "^  routing    " <<<"$out2"'
check "13h. ...and changes nothing" \
  'cmp -s "$TMP/routing-legacy.before" "$RC_TARGET_A" && cmp -s "$TMP/routing-legacy.before" "$RC_TARGET_B" && [[ ! -d "$RC_CONSUMER/plans/routing" ]]'

# ── 14. --check never migrates ───────────────────────────────────────────────────
# A fresh copy of the same fixture: --check (sync-plans.sh's MODE == "check" branch)
# never calls migrate_routing, which sits below it, on the write path only.
RC_CHECK="$TMP/consumer-routing-check"
mkdir -p "$RC_CHECK/agentTooling/analysis"
cp "$AT/sync-plans.sh" "$RC_CHECK/agentTooling/sync-plans.sh" 2>/dev/null || true
cp -r "$AT/templates" "$RC_CHECK/agentTooling/templates" 2>/dev/null || true
cp -r "$AT/hooks" "$RC_CHECK/agentTooling/hooks" 2>/dev/null || true
for f in routing.py pricing.py litellm_prices.py rates_history.json roots.py transcript.py; do
  cp "$AT/analysis/$f" "$RC_CHECK/agentTooling/analysis/$f" 2>/dev/null || true
done
chmod +x "$RC_CHECK/agentTooling/sync-plans.sh" 2>/dev/null || true
RC_CHECK_S="$RC_CHECK/agentTooling/sync-plans.sh"
"$RC_CHECK_S" >/dev/null 2>&1
mkdir -p "$RC_CHECK/plans/features/a" "$RC_CHECK/plans/features/b"
write_legacy_routing_record "$RC_CHECK/plans/routing" "$RC_CHECK/agentTooling/analysis" "$RC_CHECK"
RC_CHECK_LEGACY="$RC_CHECK/plans/routing/$ROUTING_FIXTURE_SESSION_ID.json"
cp "$RC_CHECK_LEGACY" "$TMP/routing-check-legacy.before"

out3="$("$RC_CHECK_S" --check 2>&1)"
check "14a. --check leaves plans/routing/<id>.json in place" '[[ -f "$RC_CHECK_LEGACY" ]]'
check "14b. ...byte-identical" 'cmp -s "$TMP/routing-check-legacy.before" "$RC_CHECK_LEGACY"'
check "14c. --check writes no routing.json into plans/features/a" \
  '[[ ! -e "$RC_CHECK/plans/features/a/routing.json" ]]'
check "14d. ...nor plans/features/b" \
  '[[ ! -e "$RC_CHECK/plans/features/b/routing.json" ]]'
check "14e. --check output names no routing migration" \
  '! grep -q "^  routing    " <<<"$out3" && ! grep -q "moved  " <<<"$out3"'

echo
if (( fails > 0 )); then echo "sync-check: $fails assertion(s) FAILED"; exit 1; fi
echo "sync-check: all assertions passed"
