#!/usr/bin/env bash
set -uo pipefail

# Self-test for the hold on a PR that waits for the owner
# (self/features/held-pr-no-merge-request/; LIFECYCLE.md → "6. Close", step 4, and rule 6).
# Run by self/gate.sh, or by hand: bash self/tests/held-pr-no-merge-request.sh
#
# The close never asks the forge to merge a PR that waits for the owner's word — today the
# PRs titled `[deviations]` — whatever PR_AUTO_MERGE says, and the decision "this PR waits"
# is the decision "this PR is marked": one function of conformance.py, asked by pr.sh for
# the title and by the close (`conformance.py hold`) for the merge request.
#
# The fixture is owner-brief-scope.sh's — a throwaway agentTooling checkout (the real
# scripts, analysis/, hooks/ and templates/SECURITY_AUDIT.md copied in) with a bare origin
# whose forge identity is a GitHub URL — with two differences: its `self/pr.sh` is
# templates/plans/pr.sh, the copy that asks for the merge under PR_AUTO_MERGE (self/pr.sh
# never does), and its stub `gh` logs every call that is not `gh api`, so a merge request
# (`gh pr merge <url> --auto …` under the local profile) is a line in $GH_CALL_LOG. The stub
# `claude` answers three launches: `--tools ""` is the conformance check (answer from
# $CONF_SRC), a prompt naming a SECURITY AUDIT plan is the audit (verdict $AUDIT_VERDICT,
# findings $AUDIT_FINDINGS, report to $AUDIT_OUT), anything else the review (report from
# $REVIEW_SRC). Every close runs with PR_AUTO_MERGE=1. No model, no network.
#
# Asserts:
#   U1. conformance.py hold: `none` for a body pr.sh would not mark; otherwise one line per
#       reason — `the review's deviations` (a line of the reviewer's section that is not
#       classed `[note]` — the fixture's carries no tag, which reads as `[decide]` — or a
#       section missing beside an acceptance table or under an owner brief), `ruled items`
#       (OWNER_RULINGS), `open audit findings` (AUDIT_OPEN_FINDINGS) — all that apply; the
#       conformance check's out-of-scope files are notes and hold nothing
#       (self/features/owner-decisions-section/, whose own test holds the classing); a
#       report with neither section and no owner brief is `none`; a report it cannot read
#       exits non-zero and prints nothing;
#   U2. hold and the mark are one decision: over every case above, `hold` prints `none`
#       exactly when `deviations` of the `pr-body` pr.sh composes prints `none`;
#   M1. an unmarked clean close: the PR is titled the slug, exactly one merge request is
#       sent, and no line says the PR waits;
#   M2. a non-empty reviewer deviations section: the PR is marked, no merge request is
#       sent, and exactly one `skip` line says the PR waits for the owner's decision,
#       naming the review's deviations; a re-close of the same round sends none either;
#   M3. an owner ruling: marked, no merge request, the one `skip` line names ruled items;
#   M4. the audit round cap reached with the audit escalated: marked, no merge request, the
#       one `skip` line names open audit findings;
#   M5. a pr.sh that does not mark (an older, pre-conformance copy that asks for the merge
#       on --merge-request AND on its open path, as copies before version 4 did): the PR
#       is not titled `[deviations]`, and no merge request leaves either path — the hold
#       is the close's, not the hook's, and a held PR is opened without PR_AUTO_MERGE;
#   M6. fail closed: when the decision cannot be made (`conformance.py hold` fails) no
#       merge request is sent and one `skip` line says the close could not decide; with
#       the helper working again the same unmarked close sends exactly one;
#   D1. the docs say so: LIFECYCLE.md (step 4 of the close, rule 6, the audit cap),
#       ORCHESTRATION.md and README.md state that the close never asks the forge to merge
#       a PR that waits for the owner, and the residual — a marked PR can still be merged
#       by hand.

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/held-pr-no-merge-request.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
TMP="$(cd "$TMP" && pwd -P)"
export RATES_LIVE_LOOKUP=off  # pricing.py never fetches LiteLLM here (self/tests/README.md)
export RATES_CHECK_SOURCE="$HERE/self/tests/fixtures/pricing/litellm-sample.json"
export AGENTTOOLING_PROFILE=local
unset CLAUDE_CODE_REMOTE CLAUDE_CODE_SESSION_ID GATE_RESUME PR_AUTO_MERGE OWNER_RULINGS OWNER_RULINGS_PROVENANCE AUDIT_OPEN_FINDINGS

# The fixture
FORGE_URL="https://github.com/held-owner/agentTooling.git"
OWNER_BRIEF_FILE="OWNER_BRIEF.md"
RULINGS_FILE="rulings.md"
REVIEW_STEM="01-review-opus"
ACCEPTANCE_HEAD="## Acceptance"
DEVIATIONS_HEAD="## Deviations from the brief"
MARK_PREFIX="[deviations] "
SESSION_MODEL="claude-sonnet-5"
AUTHOR_NAME="held pr test"
REVIEWER_DEVIATION="REVIEWER-DEVIATION-THE-FLAG-IS-SPELLED-DIFFERENTLY"
RULING_REASON="RULING-REASON-A-README-LINE-IS-ENOUGH"
RULED_BY="the owner, relayed by the coordinator"
# The feature slugs, one per producer
CLEAN_SLUG="clean"
DEVIATED_SLUG="deviated"
RULED_SLUG="ruled"
CAPPED_SLUG="capped"
OLDHOOK_SLUG="oldhook"
UNDECIDED_SLUG="undecided"
# The audit (M4): a path whose change owes one, the stub's verdict words, and the findings
# table an escalated audit writes (the round is appended by the caller: run-review.sh reads
# an audit report its pass left byte for byte unchanged as no verdict at all)
AUDIT_PATH="hooks/policy.py"
AUDIT_ESCALATED="escalated"
AUDIT_FINDINGS_ROWS=$'| class | input | head | base | evidence |\n|---|---|---|---|---|\n| blocking | `git replace` of the judged commit | allow | deny | ran on the head and the base, round'
# What the close says, and what a merge request looks like in the stub gh's call log
# (forge.sh auto-merge under the local profile)
MERGE_CALL_RE='^pr merge .*--auto'
HOLD_LINE_RE="^  skip .*waits for the owner.s decision"
UNDECIDED_LINE_RE="^  skip .*could not decide"
REASON_DEVIATIONS="the review's deviations"
REASON_RULED="ruled items"
REASON_AUDIT="open audit findings"
HOLD_NONE="none"
# The conformance.py subcommand whose failure M6 simulates
HOLD_SUBCOMMAND="hold"

fails=0
LAST_OUT=""
ok()   { echo "  ok    $1"; }
fail() { echo "  FAIL  $1"; fails=$((fails + 1)); if [[ -n "$LAST_OUT" ]]; then printf '%s\n' "$LAST_OUT" | tail -n 25 | sed 's/^/        | /'; fi; }
check() { LAST_OUT="${out:-}"; if eval "$2"; then ok "$1"; else fail "$1"; fi; }
out=""
gitq() { git -C "$1" "${@:2}" >/dev/null 2>&1; }

echo "held-pr-no-merge-request"

# ── U: conformance.py alone ────────────────────────────────────────────────────
CP="$HERE/conformance.py"
U="$TMP/unit"; mkdir -p "$U"
rows() { printf '| Item | Evidence | Result |\n|---|---|---|\n%s\n' "$1"; }
DONE_ROWS=$'| 1 | a:1 | done |\n| 2 | b:1 | done |'
printf 'Verdict: clean\n\n%s\n\n%s\n\n%s\n\nNone\n' "$ACCEPTANCE_HEAD" "$(rows "$DONE_ROWS")" "$DEVIATIONS_HEAD" > "$U/rev-none.md"
printf 'Verdict: clean\n\n%s\n\n%s\n\n%s\n\n- %s\n' "$ACCEPTANCE_HEAD" "$(rows "$DONE_ROWS")" "$DEVIATIONS_HEAD" "$REVIEWER_DEVIATION" > "$U/rev-deviated.md"
printf 'Verdict: clean\n\n%s\n\n%s\n' "$ACCEPTANCE_HEAD" "$(rows "$DONE_ROWS")" > "$U/rev-missing.md"
printf 'Verdict: clean\n\nNo findings.\n' > "$U/rev-plain.md"
printf '## Conformance\n\n%s\n\n## Out of scope\n\nNone\n' "$(rows "$DONE_ROWS")" > "$U/conf-ok.md"
printf '## Conformance\n\n%s\n\n## Out of scope\n\n- stray.txt — tied to no item\n' "$(rows "$DONE_ROWS")" > "$U/conf-stray.md"
printf '# Owner rulings\n\n## Rulings\n\n| Item | Ruling | Reason | Ruled by |\n|---|---|---|---|\n| 2 | accepted as it stands | %s | %s |\n' "$RULING_REASON" "$RULED_BY" > "$U/rulings.md"
printf '%s 2 |\n' "$AUDIT_FINDINGS_ROWS" > "$U/findings.md"

# hold_of <report> [conformance report] [VAR=value ...] — what `hold` prints, lines joined by `|`
hold_of() {
  local report="$1" conformance="${2:-}" args=()
  if (( $# >= 2 )); then shift 2; else shift; fi
  if [[ -n "$conformance" ]]; then args=(--conformance "$conformance"); fi
  env "$@" python3 -B "$CP" "$HOLD_SUBCOMMAND" "$report" ${args[@]+"${args[@]}"} 2>/dev/null | tr '\n' '|'
}
# mark_of <report> [conformance report] [VAR=value ...] — pr.sh's own two calls: `deviations`
# of the composed `pr-body`, told of an owner brief exactly when a conformance report is given
mark_of() {
  local report="$1" conformance="${2:-}" args=() present=()
  if (( $# >= 2 )); then shift 2; else shift; fi
  if [[ -n "$conformance" ]]; then args=(--conformance "$conformance"); present=(--owner-brief-present); fi
  env "$@" python3 -B "$CP" pr-body "$report" ${args[@]+"${args[@]}"} > "$U/composed.md" 2>/dev/null
  python3 -B "$CP" deviations "$U/composed.md" ${present[@]+"${present[@]}"} 2>/dev/null
}
# one_decision <label> <report> [conformance report] [VAR=value ...] — U2 for one case
one_decision() {
  local label="$1" held marked
  shift
  held="$(hold_of "$@")"; marked="$(mark_of "$@")"
  check "U2. one decision — $label: hold is '$HOLD_NONE' exactly when the composed body is unmarked (hold '$held', mark '$marked')" \
    '[[ -n "$held" && -n "$marked" ]] && { [[ "$held" == "$HOLD_NONE|" && "$marked" == "$HOLD_NONE" ]] || [[ "$held" != "$HOLD_NONE|" && "$marked" != "$HOLD_NONE" ]]; }'
}

check "U1a. hold: a clean report with a 'None' deviations section and a clean conformance report is '$HOLD_NONE'" \
  '[[ "$(hold_of "$U/rev-none.md" "$U/conf-ok.md")" == "$HOLD_NONE|" ]]'
check "U1b. hold: a non-empty reviewer deviations section is '$REASON_DEVIATIONS'" \
  '[[ "$(hold_of "$U/rev-deviated.md" "$U/conf-ok.md")" == "$REASON_DEVIATIONS|" ]]'
check "U1c. hold: the conformance check's out-of-scope files are notes and hold nothing (the owner's ruling of 2026-11-21, self/features/owner-decisions-section/)" \
  '[[ "$(hold_of "$U/rev-none.md" "$U/conf-stray.md")" == "$HOLD_NONE|" ]]'
check "U1d. hold: an acceptance table with no deviations section holds, as pr-body writes the section in as missing; a report with neither section holds only under an owner brief (a conformance report is given)" \
  '[[ "$(hold_of "$U/rev-missing.md" "$U/conf-ok.md")" == "$REASON_DEVIATIONS|" ]] && [[ "$(hold_of "$U/rev-missing.md")" == "$REASON_DEVIATIONS|" ]] && [[ "$(hold_of "$U/rev-plain.md" "$U/conf-ok.md")" == "$REASON_DEVIATIONS|" ]]'
check "U1e. hold: OWNER_RULINGS with a row is '$REASON_RULED'" \
  '[[ "$(hold_of "$U/rev-none.md" "$U/conf-ok.md" OWNER_RULINGS="$U/rulings.md")" == "$REASON_RULED|" ]]'
check "U1f. hold: AUDIT_OPEN_FINDINGS with text is '$REASON_AUDIT', with or without an acceptance section" \
  '[[ "$(hold_of "$U/rev-none.md" "$U/conf-ok.md" AUDIT_OPEN_FINDINGS="$U/findings.md")" == "$REASON_AUDIT|" ]] && [[ "$(hold_of "$U/rev-plain.md" "" AUDIT_OPEN_FINDINGS="$U/findings.md")" == "$REASON_AUDIT|" ]]'
check "U1g. hold: every reason that applies, one per line" \
  '[[ "$(hold_of "$U/rev-deviated.md" "$U/conf-ok.md" OWNER_RULINGS="$U/rulings.md" AUDIT_OPEN_FINDINGS="$U/findings.md" | tr "|" "\n" | sort | tr "\n" "|")" == "$(printf "%s\n%s\n%s\n" "$REASON_AUDIT" "$REASON_RULED" "$REASON_DEVIATIONS" | sort | tr "\n" "|")" ]]'
check "U1h. hold: a report with no acceptance and no deviations section, nothing added by the close, is '$HOLD_NONE'" \
  '[[ "$(hold_of "$U/rev-plain.md")" == "$HOLD_NONE|" ]]'
out="$(python3 -B "$CP" "$HOLD_SUBCOMMAND" "$U/no-such-report.md" 2>/dev/null)"; rc=$?
check "U1i. hold: a report it cannot read exits non-zero and prints nothing (got $rc)" '[[ $rc -ne 0 && -z "$out" ]]'
out="$(python3 -B "$CP" "$HOLD_SUBCOMMAND" 2>/dev/null)"; rc=$?
check "U1j. hold: with no report it is a usage error and prints nothing (got $rc)" '[[ $rc -ne 0 && -z "$out" ]]'
out=""

one_decision "clean" "$U/rev-none.md" "$U/conf-ok.md"
one_decision "reviewer deviations" "$U/rev-deviated.md" "$U/conf-ok.md"
one_decision "out-of-scope files" "$U/rev-none.md" "$U/conf-stray.md"
one_decision "a missing section, owner brief" "$U/rev-missing.md" "$U/conf-ok.md"
one_decision "a missing section, no owner brief" "$U/rev-missing.md"
one_decision "a ruling" "$U/rev-none.md" "$U/conf-ok.md" OWNER_RULINGS="$U/rulings.md"
one_decision "open audit findings" "$U/rev-none.md" "$U/conf-ok.md" AUDIT_OPEN_FINDINGS="$U/findings.md"
one_decision "open audit findings, no acceptance section" "$U/rev-plain.md" "" AUDIT_OPEN_FINDINGS="$U/findings.md"
one_decision "no acceptance section" "$U/rev-plain.md"
one_decision "no acceptance section, owner brief" "$U/rev-plain.md" "$U/conf-ok.md"

# ── The checkout ───────────────────────────────────────────────────────────────
AT="$TMP/agentTooling"
ORIGIN="$TMP/origin.git"
FAKE_HOME="$TMP/home"
mkdir -p "$AT/analysis" "$AT/hooks" "$AT/templates/plans/features" "$AT/self/features" "$TMP/bin" "$TMP/failbin" "$FAKE_HOME/.claude/projects"
for f in feature-start.sh feature-capture.sh feature-close.sh plan-runner-roots.sh plan-runner-lib.sh \
         run-plans.sh run-verify.sh run-review.sh run-batch.sh stamp-timing.sh forge.sh env-profile.sh \
         check-plans.sh conformance.py; do
  cp "$HERE/$f" "$AT/$f"
done
cp "$HERE"/analysis/*.py "$HERE"/analysis/*.json "$AT/analysis/" 2>/dev/null
cp "$HERE"/hooks/*.py "$HERE"/hooks/*.sh "$AT/hooks/"
cp "$HERE/templates/SECURITY_AUDIT.md" "$AT/templates/SECURITY_AUDIT.md"
# The copy that asks for the merge: self/pr.sh keeps auto-merge off whatever PR_AUTO_MERGE says
cp "$HERE/templates/plans/pr.sh" "$AT/self/pr.sh"
cp "$HERE/.gitignore" "$AT/.gitignore"
# A manifest template with real prose: the close refuses a README still matching its template
{
  printf '# A fixture feature\n\nThe goal of a fixture feature, written out.\n\n## Plans\n\n| Plan | What it does |\n|---|---|\n| `review/incomplete/01-review-opus.md` | the review |\n\n'
  sed -n '/^## Machine-readable/,$p' "$HERE/templates/plans/features/TEMPLATE.md"
} > "$AT/templates/plans/features/TEMPLATE.md"
printf '#!/usr/bin/env bash\nexit 0\n' > "$AT/self/worktree-setup.sh"
printf '#!/usr/bin/env bash\nexit 0\n' > "$AT/self/open-session.sh"
printf '#!/usr/bin/env bash\nexit 0\n' > "$AT/self/gate.sh"
chmod +x "$AT"/*.sh "$AT/self/"*.sh

cat > "$TMP/bin/claude" <<'STUB'
#!/usr/bin/env bash
mode=review
prompt="${@: -1}"
if [[ "$prompt" == *"SECURITY AUDIT plan"* ]]; then mode=audit; fi
for arg in "$@"; do if [[ "$arg" == "--tools" ]]; then mode=conformance; fi; done
answer="done"
case "$mode" in
  conformance)
    cat > /dev/null
    answer="$(cat "${CONF_SRC:?}")" ;;
  audit)
    {
      printf 'Verdict: %s\n\n| input | result |\n|---|---|\n| x | denied |\n\n' "${AUDIT_VERDICT:-clean}"
      printf '## Findings\n\n%s\n\n## Non-blocking findings\n\nNone.\n' "${AUDIT_FINDINGS:-None.}"
    } > "${AUDIT_OUT:?}" ;;
  *)
    cat "${REVIEW_SRC:?}" > "${CLAUDE_REPORT_OUT:?}" ;;
esac
printf '{"type":"system","subtype":"init","session_id":"stub"}\n'
jq -cn --arg r "$answer" '{type: "result", subtype: "success", is_error: false, result: $r, total_cost_usd: 0.5, num_turns: 1, session_id: "stub", usage: {}}'
STUB
cat > "$TMP/bin/gh" <<'STUB'
#!/usr/bin/env bash
if [[ "${1:-}" != "api" ]]; then echo "$*" >> "${GH_CALL_LOG:?}"; exit 0; fi
shift
method=GET; path=""; head=""; title=""; have_title=0
while (( $# )); do
  case "$1" in
    -X) method="$2"; shift 2 ;;
    -f|-F)
      key="${2%%=*}"; value="${2#*=}"
      case "$key" in head) head="$value" ;; title) title="$value"; have_title=1 ;; esac
      shift 2 ;;
    --jq) shift 2 ;;
    -*) shift ;;
    *) path="$1"; shift ;;
  esac
done
marker() { echo "${GH_PR_DIR:?}/$(printf '%s' "$1" | tr '/' '%')"; }
case "$method $path" in
  "GET repos/"*"/pulls") if [[ -f "$(marker "${head#*:}")" ]]; then cat "$(marker "${head#*:}")"; fi ;;
  "POST repos/"*"/pulls")
    url="https://github.com/held-owner/agentTooling/pull/$(( $(ls "$GH_PR_DIR" | wc -l) + 1 ))"
    echo "$url" > "$(marker "$head")"
    echo "POST $title" >> "${GH_TITLE_LOG:?}"
    echo "$url" ;;
  "PATCH repos/"*"/pulls/"*)
    if (( have_title )); then echo "PATCH $title" >> "${GH_TITLE_LOG:?}"; else echo "PATCH" >> "${GH_TITLE_LOG:?}"; fi
    echo "https://github.com/held-owner/agentTooling/pull/${path##*/}" ;;
esac
exit 0
STUB
# M6: a python3 that fails the one conformance.py call that decides the hold, and is the
# real one for everything else
REAL_PYTHON="$(command -v python3)"
cat > "$TMP/failbin/python3" <<STUB
#!/usr/bin/env bash
for arg in "\$@"; do if [[ "\$arg" == "$HOLD_SUBCOMMAND" ]]; then exit 1; fi; done
exec "$REAL_PYTHON" "\$@"
STUB
chmod +x "$TMP/bin/claude" "$TMP/bin/gh" "$TMP/failbin/python3"
export PATH="$TMP/bin:$PATH"
export GH_TITLE_LOG="$TMP/gh-title.log" GH_CALL_LOG="$TMP/gh-call.log"
export GH_PR_DIR="$TMP/gh-prs"; mkdir -p "$GH_PR_DIR"
export REVIEW_SRC="$TMP/review-src.md" CONF_SRC="$TMP/conf-src.md"

git -C "$AT" init -q
gitq "$AT" symbolic-ref HEAD refs/heads/main
gitq "$AT" config user.email test@example.invalid
gitq "$AT" config user.name "$AUTHOR_NAME"
gitq "$AT" add -A
gitq "$AT" commit -q -m init
git init -q --bare "$ORIGIN"
gitq "$ORIGIN" symbolic-ref HEAD refs/heads/main
gitq "$AT" remote add origin "$FORGE_URL"
gitq "$AT" config "url.$ORIGIN.insteadOf" "$FORGE_URL"
gitq "$AT" push -q -u origin main

start() { ( cd "$TMP" && HOME="$FAKE_HOME" env -u CLAUDE_CODE_SESSION_ID "$AT/feature-start.sh" --self "$1" --no-gate "${@:2}" 2>&1 ); }
# review <worktree> <slug> [VAR=value ...] — the review pass, as a coordinator runs it
review() {
  local wt="$1" slug="$2"
  shift 2
  ( cd "$wt" && HOME="$FAKE_HOME" env CLAUDE_REPORT_OUT="$wt/self/review-report.md" \
      AUDIT_OUT="$wt/self/features/$slug/audit-report.md" "$@" ./run-review.sh --self "$slug" 2>&1 )
}
# close_it <worktree> <slug> [VAR=value ...] — the close, always under PR_AUTO_MERGE=1, with
# the two forge logs emptied first so each close is counted alone
close_it() {
  local wt="$1" slug="$2"
  shift 2
  : > "$GH_TITLE_LOG"; : > "$GH_CALL_LOG"
  ( cd "$TMP" && HOME="$FAKE_HOME" env PR_AUTO_MERGE=1 "$@" "$wt/feature-close.sh" --self "$slug" 2>&1 )
}
review_report() {  # review_report <acceptance rows> <deviations text>
  printf 'Verdict: clean\n\nNo findings.\n\n%s\n\n| Item | Evidence | Result |\n|---|---|---|\n%s\n\n%s\n\n%s\n' \
    "$ACCEPTANCE_HEAD" "$1" "$DEVIATIONS_HEAD" "$2" > "$REVIEW_SRC"
}
conformance_report() {  # conformance_report <rows>
  printf '## Conformance\n\n| Item | Evidence | Result |\n|---|---|---|\n%s\n\n## Out of scope\n\nNone\n' "$1" > "$CONF_SRC"
}
project_dir() { echo "$FAKE_HOME/.claude/projects/$(echo "$1" | tr '/.' '--')"; }
# build_session <worktree> <branch> — one assistant turn of a session launched in the
# worktree on the feature's branch, so the capture has a build to claim and price
build_session() {
  local sid="bbbbbbbb-0000-0000-0000-$(printf '%012d' "$(ls "$FAKE_HOME/.claude/projects" | wc -l)")"
  mkdir -p "$(project_dir "$1")"
  jq -cn --arg sid "$sid" --arg cwd "$1" --arg branch "$2" --arg model "$SESSION_MODEL" \
     --arg ts "$(date -u '+%Y-%m-%dT%H:%M:%S.000Z')" \
     '{type: "assistant", sessionId: $sid, cwd: $cwd, gitBranch: $branch, timestamp: $ts,
       message: {id: "msg-build", role: "assistant", model: $model, content: [{type: "text", text: "built"}],
                 usage: {input_tokens: 100, output_tokens: 5000, cache_creation_input_tokens: 0, cache_read_input_tokens: 0}}}' \
     > "$(project_dir "$1")/$sid.jsonl"
}
OWNER="$TMP/owner-brief.md"
printf '# Request\n\n### 1. Add the command\n\nText.\n\n### 2. Document it\n\n## Scope\n\n- **Owned:** 1, 2.\n- **Not owed:** none.\n- **Process:** none.\n' > "$OWNER"
# feature <slug> <changed path> [feature-start args] — start a feature, give it one commit
# of work that changes <changed path>, a review brief and a build session; echoes its worktree
feature() {
  local slug="$1" changed="$2" wt="$AT/.worktrees/$1"
  start "$slug" "${@:3}" >/dev/null
  mkdir -p "$(dirname "$wt/$changed")"
  echo "# changed by $slug" >> "$wt/$changed"
  printf '# 01 — review: %s\n\nJudge it.\n' "$slug" > "$wt/self/features/$slug/review/incomplete/$REVIEW_STEM.md"
  gitq "$wt" add -A
  gitq "$wt" commit -q -m "$slug: the work"
  build_session "$wt" "$slug"
  echo "$wt"
}
merge_calls() { grep -cE "$MERGE_CALL_RE" "$GH_CALL_LOG"; }
hold_lines() { grep -cE "$HOLD_LINE_RE" <<<"$out"; }
last_title() { tail -n 1 "$GH_TITLE_LOG"; }
# held <label> <slug> <reason> — the three assertions every held close shares, on $out
held() {
  local label="$1" marked_title="$MARK_PREFIX$2" reason="$3"
  check "${label}a. the PR is marked: titled '$marked_title' (got '$(last_title)')" '[[ "$(last_title)" == *" $marked_title" ]]'
  check "${label}b. no merge request was sent, PR_AUTO_MERGE=1 notwithstanding (got $(merge_calls))" '[[ "$(merge_calls)" == 0 ]]'
  check "${label}c. exactly one skip line says the PR waits for the owner's decision, naming $reason (got $(hold_lines))" \
    '[[ "$(hold_lines)" == 1 ]] && grep -E "$HOLD_LINE_RE" <<<"$out" | grep >/dev/null -F "$reason"'
}
ROWS_DONE=$'| 1 | frob.txt:1 | done |\n| 2 | README line | done |'
ROWS_PARTIAL=$'| 1 | frob.txt:1 | done |\n| 2 | no test | partial |'

# ── M1: an unmarked clean close still asks for the merge ───────────────────────
WT="$(feature "$CLEAN_SLUG" frob.txt --owner-brief "$OWNER")"
review_report "$ROWS_DONE" "None"; conformance_report "$ROWS_DONE"
review "$WT" "$CLEAN_SLUG" >/dev/null
out="$(close_it "$WT" "$CLEAN_SLUG")"; rc=$?
check "M1a. a clean close with nothing to rule on opens the PR titled '$CLEAN_SLUG', unmarked (got rc $rc, '$(last_title)')" \
  '[[ $rc -eq 0 ]] && [[ "$(last_title)" == "POST $CLEAN_SLUG" ]]'
check "M1b. ... and sends exactly one merge request (got $(merge_calls))" '[[ "$(merge_calls)" == 1 ]]'
check "M1c. ... saying nothing of a PR that waits" '[[ "$(hold_lines)" == 0 ]] && ! grep -qE "$UNDECIDED_LINE_RE" <<<"$out"'

# ── M2: the reviewer's deviations ──────────────────────────────────────────────
WT="$(feature "$DEVIATED_SLUG" frob.txt --owner-brief "$OWNER")"
review_report "$ROWS_DONE" "- $REVIEWER_DEVIATION"; conformance_report "$ROWS_DONE"
review "$WT" "$DEVIATED_SLUG" >/dev/null
out="$(close_it "$WT" "$DEVIATED_SLUG")"; rc=$?
check "M2. a non-empty reviewer deviations section: the close goes on and the capture commits (got $rc)" \
  '[[ $rc -eq 0 ]] && [[ "$(git -C "$WT" log -1 --format=%s)" == "$DEVIATED_SLUG: cost records" ]]'
held "M2" "$DEVIATED_SLUG" "$REASON_DEVIATIONS"
out="$(close_it "$WT" "$DEVIATED_SLUG")"; rc=$?
check "M2d. a re-close of the same round refreshes the marked PR and sends no merge request either (got rc $rc, '$(last_title)', $(merge_calls) calls, $(hold_lines) lines)" \
  '[[ $rc -eq 0 ]] && [[ "$(last_title)" == "PATCH $MARK_PREFIX$DEVIATED_SLUG" ]] && [[ "$(merge_calls)" == 0 ]] && [[ "$(hold_lines)" == 1 ]]'

# ── M3: an owner ruling ────────────────────────────────────────────────────────
WT="$(feature "$RULED_SLUG" frob.txt --owner-brief "$OWNER")"
review_report "$ROWS_DONE" "None"; conformance_report "$ROWS_PARTIAL"
review "$WT" "$RULED_SLUG" >/dev/null
printf '# Owner rulings\n\n## Rulings\n\n| Item | Ruling | Reason | Ruled by |\n|---|---|---|---|\n| 2 | accepted as it stands | %s | %s |\n' \
  "$RULING_REASON" "$RULED_BY" > "$WT/self/features/$RULED_SLUG/$RULINGS_FILE"
gitq "$WT" add -A
gitq "$WT" commit -q -m "$RULED_SLUG: rulings"
out="$(close_it "$WT" "$RULED_SLUG")"; rc=$?
check "M3. a ruling on the item conformance marks partial: the close goes on (got $rc)" '[[ $rc -eq 0 ]] && grep -qE "^  ruled  " <<<"$out"'
held "M3" "$RULED_SLUG" "$REASON_RULED"

# ── M4: the audit round cap ────────────────────────────────────────────────────
WT="$(feature "$CAPPED_SLUG" "$AUDIT_PATH")"
printf 'Verdict: clean\n\nNo findings.\n' > "$REVIEW_SRC"
review "$WT" "$CAPPED_SLUG" AUDIT_VERDICT="$AUDIT_ESCALATED" AUDIT_FINDINGS="$AUDIT_FINDINGS_ROWS 1 |" >/dev/null
printf '# 02 — review: %s\n\nJudge it again.\n' "$CAPPED_SLUG" > "$WT/self/features/$CAPPED_SLUG/review/incomplete/02-review-opus.md"
python3 -B "$WT/analysis/manifest.py" --self "$CAPPED_SLUG" set-plans $(python3 -B "$WT/analysis/manifest.py" --self "$CAPPED_SLUG" get plans 2>/dev/null | jq -r '.[]' | tr '\n' ' ') 02-review-opus >/dev/null
gitq "$WT" add -A
gitq "$WT" commit -q -m "$CAPPED_SLUG: rework for round 2"
review "$WT" "$CAPPED_SLUG" AUDIT_VERDICT="$AUDIT_ESCALATED" AUDIT_FINDINGS="$AUDIT_FINDINGS_ROWS 2 |" >/dev/null
out="$(close_it "$WT" "$CAPPED_SLUG")"; rc=$?
check "M4. the audit cap reached with the audit escalated: the close goes on with the findings open (got $rc)" \
  '[[ $rc -eq 0 ]] && grep -qE "^  audit .*cap of [0-9]+ is reached" <<<"$out"'
held "M4" "$CAPPED_SLUG" "$REASON_AUDIT"

# ── M5: a pr.sh that does not mark ─────────────────────────────────────────────
# An older copy: it opens the PR with the slug as its title, composes nothing through
# conformance.py, and asks for the merge under PR_AUTO_MERGE both on --merge-request and,
# as copies before template-version 4 did, at the end of its open path.
start "$OLDHOOK_SLUG" --owner-brief "$OWNER" >/dev/null
WT="$AT/.worktrees/$OLDHOOK_SLUG"
cat > "$WT/self/pr.sh" <<'STUB'
#!/usr/bin/env bash
set -uo pipefail
# template-version: 7
ask() { if [[ "${PR_AUTO_MERGE:-0}" == "1" ]]; then gh pr merge "https://github.com/held-owner/agentTooling/pull/old" --auto --merge; fi; }
if [[ "${1:-}" == "--merge-request" ]]; then ask; exit 0; fi
git push -q -u origin "$(git rev-parse --abbrev-ref HEAD)" || exit 1
echo "POST $1" >> "${GH_TITLE_LOG:?}"
ask  # as copies before template-version 4 did: the merge asked for on the open path
echo "  pr      https://github.com/held-owner/agentTooling/pull/old"
STUB
echo "the widget" > "$WT/frob.txt"
printf '# 01 — review: %s\n\nJudge it.\n' "$OLDHOOK_SLUG" > "$WT/self/features/$OLDHOOK_SLUG/review/incomplete/$REVIEW_STEM.md"
gitq "$WT" add -A
gitq "$WT" commit -q -m "$OLDHOOK_SLUG: the work"
build_session "$WT" "$OLDHOOK_SLUG"
review_report "$ROWS_DONE" "- $REVIEWER_DEVIATION"; conformance_report "$ROWS_DONE"
review "$WT" "$OLDHOOK_SLUG" >/dev/null
out="$(close_it "$WT" "$OLDHOOK_SLUG")"; rc=$?
check "M5a. a pr.sh that does not mark opens the PR titled the slug alone (got rc $rc, '$(last_title)')" \
  '[[ $rc -eq 0 ]] && [[ "$(last_title)" == "POST $OLDHOOK_SLUG" ]]'
check "M5b. ... and the close holds it all the same: no merge request (got $(merge_calls)), one skip line naming $REASON_DEVIATIONS (got $(hold_lines))" \
  '[[ "$(merge_calls)" == 0 ]] && [[ "$(hold_lines)" == 1 ]] && grep -E "$HOLD_LINE_RE" <<<"$out" | grep >/dev/null -F "$REASON_DEVIATIONS"'

# ── M6: fail closed ────────────────────────────────────────────────────────────
WT="$(feature "$UNDECIDED_SLUG" frob.txt)"
printf 'Verdict: clean\n\nNo findings.\n' > "$REVIEW_SRC"
review "$WT" "$UNDECIDED_SLUG" >/dev/null
out="$(close_it "$WT" "$UNDECIDED_SLUG" PATH="$TMP/failbin:$PATH")"; rc=$?
check "M6a. when the hold cannot be decided the close still opens the PR and captures (got rc $rc, '$(last_title)')" \
  '[[ $rc -eq 0 ]] && [[ "$(last_title)" == "POST $UNDECIDED_SLUG" ]]'
check "M6b. ... and sends no merge request (got $(merge_calls)), one skip line saying it could not decide" \
  '[[ "$(merge_calls)" == 0 ]] && [[ "$(grep -cE "$UNDECIDED_LINE_RE" <<<"$out")" == 1 ]]'
out="$(close_it "$WT" "$UNDECIDED_SLUG")"; rc=$?
check "M6c. with the helper working the same unmarked close, no owner brief, sends exactly one (got rc $rc, $(merge_calls))" \
  '[[ $rc -eq 0 ]] && [[ "$(merge_calls)" == 1 ]] && [[ "$(hold_lines)" == 0 ]] && ! grep -qE "$UNDECIDED_LINE_RE" <<<"$out"'
out=""

# ── D1: the docs ───────────────────────────────────────────────────────────────
norm() { tr '\n' ' ' < "$1" | tr -s ' '; }
NEVER_ASKS="never asks the forge to merge a PR that waits for the owner"
BY_HAND="by hand"
for doc in LIFECYCLE.md ORCHESTRATION.md README.md; do
  DOC_TEXT="$(norm "$HERE/$doc")"
  check "D1. $doc says the close $NEVER_ASKS, and that a marked PR can still be merged $BY_HAND" \
    '[[ "$DOC_TEXT" == *"$NEVER_ASKS"* ]] && grep -qi "marked PR.*$BY_HAND\|$BY_HAND.*marked PR" <<<"$DOC_TEXT"'
done
LIFE_TEXT="$(norm "$HERE/LIFECYCLE.md")"
check "D1. LIFECYCLE.md says PR_AUTO_MERGE=1 merges only unmarked PRs" '[[ "$LIFE_TEXT" == *"merges only unmarked PRs"* ]]'

echo ""
if (( fails )); then
  echo "held-pr-no-merge-request: $fails check(s) FAILED"
  exit 1
fi
echo "held-pr-no-merge-request: all checks passed"
