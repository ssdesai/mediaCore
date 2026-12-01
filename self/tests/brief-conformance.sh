#!/usr/bin/env bash
set -uo pipefail

# Self-test for the brief-conformance checks (self/features/brief-conformance-checks/;
# LIFECYCLE.md → "The owner's brief and the conformance check"). Run by self/gate.sh, or by
# hand: bash self/tests/brief-conformance.sh
#
# A throwaway agentTooling checkout (the real scripts, analysis/ and hooks/ copied in) with a
# bare origin whose forge identity is a GitHub URL, a stub `claude` on PATH and a stub `gh`
# that remembers a PR per branch and records the title and body it was sent. The real
# feature-start.sh, run-review.sh, feature-close.sh, pr.sh and forge.sh run; nothing is
# re-implemented here. The stub claude answers the two kinds of launch differently: a launch
# with `--tools ""` is the conformance check (prompt on stdin, answer from $CONF_SRC), any
# other is a review (prompt as the last argument, report from $REVIEW_SRC). No model, no
# network.
#
# Asserts:
#   S1. `feature-start.sh --owner-brief <file>` commits OWNER_BRIEF.md byte for byte in the
#       `<slug>: start` commit; a missing, empty (whitespace) or non-regular path is refused
#       with nothing written (no branch, no worktree);
#   P1. the review prompt the runner builds holds the owner brief verbatim, its item list and
#       the report sections it asks for; without an owner brief it holds none of that, the
#       runner prints the one-line notice, and no conformance plan is queued;
#   C1. with an owner brief run-review.sh queues `01-conformance-opus` (in plans[]) and runs it
#       BEFORE `01-review-opus`, launched with `--tools ""`, the prompt on stdin and none of it
#       in argv; that prompt holds the owner brief, the item list and the diff, and none of
#       NOTES.md, the review brief or the feature directory; every other launch keeps its
#       arguments; the runner writes conformance-report.md from the stub's result; the round
#       counts once and the review's plan_end carries the verdict;
#   K1. close: a "partial" acceptance row is refused naming the row; all done with a
#       conformance "not done" for an item is refused naming the disagreement; a missing
#       acceptance table, a conformance report no review round committed and an owner brief
#       that differs from the start commit's copy are refused; nothing was written by any
#       refusal;
#   K2. all agreeing: the close proceeds, and the PR body the forge receives begins with
#       `## Acceptance`, then `## Needs your decision`, then the deviations section;
#   D1. a conformance out-of-scope file appears in the PR body's deviations section and one
#       deviation the reviewer did not class `[note]` titles the PR `[deviations] <slug>`
#       (self/features/owner-decisions-section/); "None" in both retitles it `<slug>` on
#       the re-close (pr-edit);
#   N1. no owner brief: the close proceeds as before, with its note, and the PR title is the
#       bare slug;
#   N2. no owner brief: a report with no deviations section leaves the PR title the bare
#       slug, one with a deviation marks it (R17);
#   B1. a conformance plan the feature does not owe (no owner brief, with a review queued or
#       alone after a clean round; or an owner brief and a stem that is not the review's NN
#       and model) is refused before anything runs;
#   L1. an owner brief written as a numbered list: both prompts list every item; a second
#       queueing of the same conformance stem leaves plans[] with it once;
#   V1. (conformance-carry-forward) check-close --tracked/--round: an item done in an earlier
#       round on evidence naming a tracked file that did not change is carried forward as
#       done (a `carried` line on stderr); a changed evidence file in any spelling (absolute,
#       ~, folder, extensionless, digit extension, dotfile, space, non-ASCII, glob, a renamed
#       file's old name, `<folder>/.`, NFD against git's NFC), any glob or brace character in
#       the evidence, anything in it that is not plain text (V1m, V1o), an anchor not
#       delimited on both sides (V1n, V1p), an anchor that
#       is only the front of a longer untracked name, a downgrade citing a changed file, an identifier for an anchor, a
#       previous verdict naming no file or not done, and an item the review does not call
#       done all stand; the anchor is the newest round that said done; --round alone is a
#       usage error; no earlier round is the old behaviour; (conformance-parser-hardening,
#       item 4) evidence naming a --bookkeeping entry, in any tail of it, stands (V1q);
#   V2. the same through the real feature-close.sh across rounds 7-11: an unchanged item
#       judged done in round N stays done in rounds N+1 and N+2 while a real disagreement
#       still refuses; once its evidence file changes, its downgrade refuses the close — with
#       a planted re.py beside the helper, which `python3 -I` keeps it from importing; and in
#       round 14 a carried item closes, unmarked, the carry listed in the PR's notes;
#   G1. the round budget through the real run-review.sh: under a brief declaring `Round
#       budget: cap 1, extra 3`, a docs-only and a clean merge-only rework past the cap run
#       with no approval; a code rework, a merge carrying its own change, an executable
#       README.md and an uncommitted change are refused before anything runs; the owner's
#       go-ahead (ROUND_OWNER_APPROVAL) lets one through, stamped; past the extra rounds even
#       a docs-only round is refused; a brief with no budget is never asked; (round-integrity)
#       a rework changing only <feature>/prototype/x.py is refused (G1l) while NOTES.md and
#       review-report.md there still run (G1c), and a forged empty previous-round commit after
#       a code rework is refused, naming it (G1m, the audit's B14);
#   E1. (round-integrity, item 2) a pass with nothing queued and an old report on disk records
#       no verdict, commits nothing under `review round N` and stamps no plan_end verdict (E1b);
#   F1. (round-integrity, item 1) a forged later `review round 14` commit holding a done
#       conformance report, then a real round 15 saying partial: the close refuses, naming the
#       forged commit, with no PR call (the audit's forge.sh case);
#   U1. conformance.py alone: items (headings, a numbered list, headings winning), the table
#       parser (an unknown result value fails closed), deviations None / missing (with and
#       without --owner-brief-present), check-close and pr-body;
#   P1. pr-body with AUDIT_OPEN_FINDINGS (the security audit's round cap reached,
#       self/features/audit-stopping-rule/): with an acceptance section and a `None` or a
#       non-empty deviations section, and with no acceptance section and a deviations section,
#       a `None` one or none at all, the `## Needs your decision` section holds each finding
#       as a tagged line and `conformance.py deviations` reads the body non-empty; with the
#       variable unset, empty, or naming an empty or missing file the output is the same
#       bytes, its decisions section reading None where nothing else is to be decided;
#   Z1. the conformance diff cap (self/features/conformance-diff-cap/), read from the real
#       run-review.sh: it holds a diff of at least 1.2 MB; such a diff reaches the conformance
#       prompt whole with no truncation line; a diff past the cap is cut — the prompt carries
#       the truncation line naming the cap and the whole size, not the diff's tail, at most
#       the cap's bytes after the line, and the --stat still names the file.
#   Z2. (review-runner-resume, item 4) in a consuming repo with the runner vendored at
#       agentTooling/, a feature whose vendored change is past the cap keeps its own file inside
#       the cut, first; the prompt says the vendored tree comes last, the truncation line and
#       the cap hold, and the --stat lists both files; a pull feature (pull-agenttooling-pr<N>)
#       keeps the path-order diff, byte for byte, with no order note. Z2e (conformance-feature-
#       deliverables) a FINDINGS.md in the consumer feature's own directory comes after its own
#       file and before the vendored tree, inside the cut, listed by the --stat.
#   Z3. (conformance-feature-deliverables) a feature whose only change is FINDINGS.md in its own
#       directory gets a diff and a --stat naming it alone, none of the planted bookkeeping
#       (NOTES.md, CHECKPOINT.md, escalations/, interactive/, a gate report, the review brief)
#       nor, in round 2, round 1's committed reports; the close carries no item past a change
#       to the FINDINGS.md it cited, nor (Z3g, conformance-parser-hardening item 4) past a
#       rewrite of the NOTES.md it cited, and closes once both items are done on it; an ordinary
#       code feature's --stat and diff are byte for byte the old whole-directory exclude's.
#   Y1. (review-runner-resume, items 6 and 2) a runner stopped by the usage limit after the
#       conformance check and before the review (the stub under REVIEW_LIMIT), re-run plain:
#       nothing refused, the finished check reused and only the review run; the report is the
#       check's own answer, committed by round 1, the tree clean; every stem under
#       review/complete/ is in plans[] once and report.py excludes none; the close accepts it.
#   Y2. the same death, then a commit before the re-run: the check runs again before the
#       review, re-queued in inprogress/; its report is committed by the round, stems once.

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/brief-conformance.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
TMP="$(cd "$TMP" && pwd -P)"
export RATES_LIVE_LOOKUP=off  # pricing.py never fetches LiteLLM here (self/tests/README.md)
export RATES_CHECK_SOURCE="$HERE/self/tests/fixtures/pricing/litellm-sample.json"
export AGENTTOOLING_PROFILE=local
unset CLAUDE_CODE_REMOTE CLAUDE_CODE_SESSION_ID GATE_RESUME PR_AUTO_MERGE

# The fixture
SLUG="conf"
NO_OWNER_SLUG="plain"
FORGE_URL="https://github.com/conf-owner/agentTooling.git"
FEATURE_REL="self/features/$SLUG"
OWNER_BRIEF_FILE="OWNER_BRIEF.md"
CONFORMANCE_REPORT_FILE="conformance-report.md"
REVIEW_STEM="01-review-opus"
CONFORMANCE_STEM="01-conformance-opus"
# Text that must reach the conformance executor, and text that must not
NOTES_SECRET="NOTES-RULING-SECRET-4711"
BRIEF_SECRET="REVIEW-BRIEF-CONTRACT-SECRET-4711"
DIFF_MARKER="FROBNICATE-THE-WIDGET"
STRAY_FILE="stray-extra.txt"
# A module a build plants beside conformance.py, named for the stdlib one the helper imports
PLANTED_MODULE="re.py"
NOTICE_RE="note +no OWNER_BRIEF.md"
ACCEPTANCE_HEAD="## Acceptance"
DEVIATIONS_HEAD="## Deviations from the brief"
# The section conformance.py composes for the owner, the only one that marks a PR, what it
# reads when empty, and the tag of an audit finding's line in it
# (self/features/owner-decisions-section/, whose own test holds the classing)
DECISIONS_HEAD="## Needs your decision"
DECISIONS_NONE="None"
VERDICT_HEAD="## Review verdict"
KIND_AUDIT='**audit finding**'
MARKED_TITLE="[deviations] $SLUG"
# The conformance diff cap (Z1): a feature whose diff fits under it at the size the owner
# asked for, then one past it by a margin; the line the prompt opens a cut with
CAP_SLUG="bigdiff"
BIG_FILE="big.txt"
DIFF_FIT_BYTES=1200000
DIFF_PAST_CAP_BYTES=100000
DIFF_FILLER_LINE="filler line of a large conformance diff 0123456789"
DIFF_TAIL_MARKER="BIG-DIFF-TAIL-MARKER-4711"
DIFF_CUT_LINE="THE DIFF BELOW WAS CUT AT"

fails=0
# The last command's output a check was judging, shown under a FAIL so a red run explains itself
LAST_OUT=""
ok()   { echo "  ok    $1"; }
fail() { echo "  FAIL  $1"; fails=$((fails + 1)); if [[ -n "$LAST_OUT" ]]; then printf '%s\n' "$LAST_OUT" | tail -n 25 | sed 's/^/        | /'; fi; }
check() { LAST_OUT="${out:-}"; if eval "$2"; then ok "$1"; else fail "$1"; fi; }
out=""
gitq() { git -C "$1" "${@:2}" >/dev/null 2>&1; }

AT="$TMP/agentTooling"
ORIGIN="$TMP/origin.git"
FAKE_HOME="$TMP/home"
mkdir -p "$AT/analysis" "$AT/hooks" "$AT/templates/plans/features" "$AT/self/features" "$TMP/bin" "$FAKE_HOME/.claude/projects"

for f in feature-start.sh feature-capture.sh feature-close.sh plan-runner-roots.sh plan-runner-lib.sh \
         run-plans.sh run-verify.sh run-review.sh run-batch.sh stamp-timing.sh forge.sh env-profile.sh \
         conformance.py; do
  cp "$HERE/$f" "$AT/$f"
done
for f in pricing.py litellm_prices.py rates_history.json refresh_rates.py roots.py transcript.py \
         capture_planning.py report.py manifest.py routing.py recover_attempts.py; do
  cp "$HERE/analysis/$f" "$AT/analysis/$f" 2>/dev/null || true
done
for f in shared_rules.py brief_header.py policy.py env_profile.py wire-settings.py allow-repo-commands.sh; do
  cp "$HERE/hooks/$f" "$AT/hooks/$f" 2>/dev/null || true
done
cp "$HERE/self/pr.sh" "$AT/self/pr.sh"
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

# Stub claude. `--tools ""` is the conformance check: it logs its argv (never a prompt),
# keeps the stdin it was given, and answers with the report in $CONF_SRC. Any other launch is
# a review: it keeps its last argv word as the prompt and writes $REVIEW_SRC to the report path.
cat > "$TMP/bin/claude" <<'STUB'
#!/usr/bin/env bash
mode=review
for arg in "$@"; do if [[ "$arg" == "--tools" ]]; then mode=conformance; fi; done
echo "$mode" >> "${ORDER_LOG:?}"
if [[ "$mode" == conformance ]]; then
  { echo "launch"; printf '[%s]\n' "$@"; } >> "${CONF_ARGV_LOG:?}"
  cat > "${CONF_STDIN_OUT:?}"
  answer="$(cat "${CONF_SRC:?}")"
elif [[ -n "${REVIEW_LIMIT:-}" ]]; then
  # The account's usage limit, hit as the review starts (logged as `review` above): the runner
  # leaves it in inprogress/
  printf '{"type":"system","subtype":"init","session_id":"stub-limit"}\n'
  printf '{"type":"result","subtype":"error","is_error":true,"result":"Claude usage limit reached","session_id":"stub-limit","usage":{}}\n'
  exit 1
else
  printf '%s' "${@: -1}" > "${REVIEW_PROMPT_OUT:?}"
  { echo "launch"; printf '[%s]\n' "${@:1:$#-1}"; } >> "${REVIEW_ARGV_LOG:?}"
  cat "${REVIEW_SRC:?}" > "${CLAUDE_REPORT_OUT:?}"
  answer="done"
fi
printf '{"type":"system","subtype":"init","session_id":"stub"}\n'
jq -cn --arg r "$answer" '{type: "result", subtype: "success", is_error: false, result: $r, total_cost_usd: 0.5, num_turns: 1, session_id: "stub", usage: {}}'
STUB
# Stub gh: one PR per head branch; records the title and body of the POST that opens it and
# of the PATCH that refreshes it
cat > "$TMP/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "${GH_ARGV_LOG:?}"
[[ "${1:-}" == "api" ]] || exit 0
shift
method=GET; path=""; head=""; title=""; body=""; have_title=0
while (( $# )); do
  case "$1" in
    -X) method="$2"; shift 2 ;;
    -f|-F)
      key="${2%%=*}"; value="${2#*=}"
      if [[ "$1" == "-F" && "$value" == @* ]]; then value="$(cat "${value#@}")"; fi
      case "$key" in head) head="$value" ;; title) title="$value"; have_title=1 ;; body) body="$value" ;; esac
      shift 2 ;;
    --jq) shift 2 ;;
    -*) shift ;;
    *) path="$1"; shift ;;
  esac
done
url="https://example.invalid/pr/1"
marker() { echo "${GH_PR_DIR:?}/$(printf '%s' "$1" | tr '/' '%')"; }
case "$method $path" in
  "GET repos/"*"/pulls") if [[ -f "$(marker "${head#*:}")" ]]; then cat "$(marker "${head#*:}")"; fi ;;
  "POST repos/"*"/pulls")
    echo "$url" > "$(marker "$head")"
    echo "POST $title" >> "${GH_TITLE_LOG:?}"
    printf '%s' "$body" > "${GH_BODY_OUT:?}"
    echo "$url" ;;
  "PATCH repos/"*"/pulls/"*)
    if (( have_title )); then echo "PATCH $title" >> "${GH_TITLE_LOG:?}"; else echo "PATCH" >> "${GH_TITLE_LOG:?}"; fi
    printf '%s' "$body" > "${GH_BODY_OUT:?}"
    echo "$url" ;;
esac
exit 0
STUB
chmod +x "$TMP/bin/claude" "$TMP/bin/gh"
export PATH="$TMP/bin:$PATH"
export ORDER_LOG="$TMP/order.log" CONF_ARGV_LOG="$TMP/conf-argv.log" CONF_STDIN_OUT="$TMP/conf-stdin.out"
export REVIEW_PROMPT_OUT="$TMP/review-prompt.out" REVIEW_ARGV_LOG="$TMP/review-argv.log"
export GH_ARGV_LOG="$TMP/gh-argv.log" GH_TITLE_LOG="$TMP/gh-title.log" GH_BODY_OUT="$TMP/gh-body.out"
export GH_PR_DIR="$TMP/gh-prs"; mkdir -p "$GH_PR_DIR"
: > "$ORDER_LOG"; : > "$CONF_ARGV_LOG"; : > "$REVIEW_ARGV_LOG"; : > "$GH_ARGV_LOG"; : > "$GH_TITLE_LOG"
export REVIEW_SRC="$TMP/review-src.md" CONF_SRC="$TMP/conf-src.md"

git -C "$AT" init -q
gitq "$AT" symbolic-ref HEAD refs/heads/main
gitq "$AT" config user.email test@example.invalid
gitq "$AT" config user.name "brief conformance test"
gitq "$AT" add -A
gitq "$AT" commit -q -m init
git init -q --bare "$ORIGIN"
gitq "$ORIGIN" symbolic-ref HEAD refs/heads/main
# A GitHub identity for forge.sh, with git's own transport sent to the bare repo beside it
gitq "$AT" remote add origin "$FORGE_URL"
gitq "$AT" config "url.$ORIGIN.insteadOf" "$FORGE_URL"
gitq "$AT" push -q -u origin main

start() { ( cd "$TMP" && HOME="$FAKE_HOME" env -u CLAUDE_CODE_SESSION_ID "$AT/feature-start.sh" --self "$1" --no-gate "${@:2}" 2>&1 ); }
WT="$AT/.worktrees/$SLUG"
review() { ( cd "$1" && HOME="$FAKE_HOME" CLAUDE_REPORT_OUT="$1/self/review-report.md" ./run-review.sh --self "$2" 2>&1 ); }
close_it() { ( cd "$TMP" && HOME="$FAKE_HOME" "$1/feature-close.sh" --self "$2" 2>&1 ); }

echo "brief-conformance"

# ── S1: the start ──────────────────────────────────────────────────────────────
OWNER="$TMP/owner-brief.md"
cat > "$OWNER" <<'BRIEF'
# The owner's request, word for word

Make the widget frobnicate. Quotes " and ', a $(touch should-not-exist), `ticks` and a trailing space

### 1. Add the frobnicate command

It prints FROBNICATE-THE-WIDGET and exits 0.

### 2. Document it

A README line names the command.

## Scope

- **Owned:** 1, 2.
- **Not owed:** none.
- **Process:** none.
BRIEF
for bad in "$TMP/no-such-owner.md" "$TMP"; do
  out="$(start "$SLUG" --owner-brief "$bad")"; rc=$?
  check "S1a. --owner-brief '${bad#"$TMP"/}' (missing or not a regular file) is refused, nothing written (got $rc)" \
    '[[ $rc -eq 1 ]] && grep -q "owner-brief" <<<"$out" && [[ ! -e "$AT/.worktrees" ]] && ! git -C "$AT" rev-parse -q --verify "refs/heads/$SLUG" >/dev/null'
done
printf '  \n\t\n' > "$TMP/blank.md"
out="$(start "$SLUG" --owner-brief "$TMP/blank.md")"; rc=$?
check "S1b. a whitespace-only owner brief is refused, nothing written (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "is empty" <<<"$out" && [[ ! -e "$AT/.worktrees" ]] && ! git -C "$AT" rev-parse -q --verify "refs/heads/$SLUG" >/dev/null'
# An orchestrated start carries the brief (self/features/orchestration-classifier-gaps/, item 2)
out="$(start "$SLUG" --orchestration some-wave)"; rc=$?
check "S1f. --orchestration without --owner-brief is refused naming the flag, nothing written (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q -- "needs --owner-brief" <<<"$out" && [[ ! -e "$AT/.worktrees" ]] && ! git -C "$AT" rev-parse -q --verify "refs/heads/$SLUG" >/dev/null'
check "S1f. the start line in templates/plans/ORCHESTRATOR_BRIEF.md carries --owner-brief" \
  'grep "feature-start.sh" "$HERE/templates/plans/ORCHESTRATOR_BRIEF.md" | grep "\-\-orchestration" | grep >/dev/null -- "--owner-brief"'
out="$(start "$SLUG" --owner-brief "$OWNER")"; rc=$?
check "S1c. the start with --owner-brief succeeds (got $rc)" '[[ $rc -eq 0 ]] && [[ -d "$WT" ]]'
START_SHA="$(git -C "$WT" log --format='%H %s' | awk -v s="$SLUG: start" 'substr($0, index($0, " ") + 1) == s { print $1 }')"
check "S1d. OWNER_BRIEF.md is in the '$SLUG: start' commit, byte for byte" \
  '[[ -n "$START_SHA" ]] && git -C "$WT" show "$START_SHA:$FEATURE_REL/$OWNER_BRIEF_FILE" | cmp -s - "$OWNER" && cmp -s "$WT/$FEATURE_REL/$OWNER_BRIEF_FILE" "$OWNER"'
check "S1e. no copy of the owner brief was written under the primary checkout" '[[ ! -e "$AT/$FEATURE_REL" ]]'

# The feature's own work, its notes and a real review brief (the start's stub is refused)
printf '%s\n' "$DIFF_MARKER" > "$WT/frob.txt"
printf '# Notes\n\n%s\n' "$NOTES_SECRET" > "$WT/$FEATURE_REL/NOTES.md"
printf '# 01 — review: %s\n\nJudge it. %s\n' "$SLUG" "$BRIEF_SECRET" > "$WT/$FEATURE_REL/review/incomplete/$REVIEW_STEM.md"
gitq "$WT" add -A
gitq "$WT" commit -q -m "$SLUG: the work"

review_report() {  # review_report <acceptance rows> <deviations text> — the stub review's report
  printf 'Verdict: clean\n\nNo findings.\n\n%s\n\n| Item | Evidence | Result |\n|---|---|---|\n%s\n\n%s\n\n%s\n' \
    "$ACCEPTANCE_HEAD" "$1" "$DEVIATIONS_HEAD" "$2" > "$REVIEW_SRC"
}
conformance_report() {  # conformance_report <rows> <out-of-scope text> — the stub conformance answer
  printf '## Conformance\n\n| Item | Evidence | Result |\n|---|---|---|\n%s\n\n## Out of scope\n\n%s\n' "$1" "$2" > "$CONF_SRC"
}
ROWS_PARTIAL=$'| 1 | frob.txt:1 | done |\n| 2 | README line | partial |'
ROWS_DONE=$'| 1 | frob.txt:1 | done |\n| 2 | README line | done |'
ROWS_CONF_NOT_DONE=$'| 1 | frob.txt:1 | done |\n| 2 | nothing found | not done |'
review_report "$ROWS_PARTIAL" "None"
conformance_report "$ROWS_DONE" "None"

# ── C1 / P1: round 1, with an owner brief ──────────────────────────────────────
out="$(review "$WT" "$SLUG")"; rc=$?
FEATURE_WT="$WT/$FEATURE_REL"
check "C1a. the pass exits 0 (got $rc)" '[[ $rc -eq 0 ]]'
check "C1b. the conformance plan was queued with the review's NN and model, and is in plans[]" \
  '[[ -f "$FEATURE_WT/review/complete/$CONFORMANCE_STEM.md" ]] && [[ "$(python3 -B "$WT/analysis/manifest.py" --self "$SLUG" get plans 2>/dev/null)" == *"$CONFORMANCE_STEM"* ]]'
check "C1c. it ran before the review, once each" '[[ "$(tr "\n" " " < "$ORDER_LOG")" == "conformance review " ]]'
check "C1d. launched with --tools \"\" and nothing of its prompt in argv" \
  '[[ "$(grep -A1 -x "\[--tools\]" "$CONF_ARGV_LOG" | tail -1)" == "[]" ]] && ! grep -qF "BEGIN OWNER BRIEF" "$CONF_ARGV_LOG" && ! grep -qF "$DIFF_MARKER" "$CONF_ARGV_LOG"'
check "C1e. its stdin prompt holds the owner brief verbatim, the item ids and the diff" \
  '[[ "$(cat "$CONF_STDIN_OUT")" == *"$(cat "$OWNER")"* ]] && grep -q "^- 1 — Add the frobnicate command$" "$CONF_STDIN_OUT" && grep -q "^- 2 — Document it$" "$CONF_STDIN_OUT" && grep -qF "+$DIFF_MARKER" "$CONF_STDIN_OUT"'
check "C1f. ... and none of NOTES.md, the review brief, or the feature directory's files" \
  '! grep -qF "$NOTES_SECRET" "$CONF_STDIN_OUT" && ! grep -qF "$BRIEF_SECRET" "$CONF_STDIN_OUT" && ! grep -qF "$FEATURE_REL/NOTES.md" "$CONF_STDIN_OUT" && ! grep -qF "$FEATURE_REL/review" "$CONF_STDIN_OUT"'
check "C1g. the review kept its own arguments: --allowedTools Bash, the prompt as the last word" \
  'grep -qx "\[--allowedTools\]" "$REVIEW_ARGV_LOG" && grep -qx "\[Bash\]" "$REVIEW_ARGV_LOG" && ! grep -qx "\[--tools\]" "$REVIEW_ARGV_LOG" && grep -qF "$BRIEF_SECRET" "$REVIEW_PROMPT_OUT"'
check "C1h. the runner wrote conformance-report.md from the stub's result, committed by the round" \
  'diff -q <(printf "%s\n" "$(cat "$CONF_SRC")") "$FEATURE_WT/$CONFORMANCE_REPORT_FILE" >/dev/null && [[ "$(git -C "$WT" log -1 --format=%s -- "$FEATURE_REL/$CONFORMANCE_REPORT_FILE")" == "$SLUG: review round 1" ]] && [[ -z "$(git -C "$WT" status --porcelain)" ]]'
check "C1i. the pass printed the one-line summary" 'grep -q "conformance: 2 item(s) - 2 done, 0 partial, 0 not done; 0 file(s) out of scope" <<<"$out"'
check "C1j. one round: the conformance plan is no round, and the review's plan_end carries the verdict" \
  '[[ "$(jq -r "select(.event == \"plan_end\" and .plan == \"$REVIEW_STEM\") | .verdict" "$FEATURE_WT/timing.jsonl" | tail -1)" == clean ]] && [[ "$(jq -r "select(.event == \"plan_end\" and .plan == \"$CONFORMANCE_STEM\") | .verdict // \"none\"" "$FEATURE_WT/timing.jsonl" | tail -1)" == none ]] && [[ "$(jq -r "select(.event == \"plan_end\") | .round" "$FEATURE_WT/timing.jsonl" | sort -u | tr "\n" " ")" == "1 " ]]'
check "C1k. the review prompt holds the owner brief verbatim, the item ids and the two report sections it asks for" \
  '[[ "$(cat "$REVIEW_PROMPT_OUT")" == *"$(cat "$OWNER")"* ]] && grep -q "^- 1 — Add the frobnicate command$" "$REVIEW_PROMPT_OUT" && grep -qF "## Acceptance" "$REVIEW_PROMPT_OUT" && grep -qF "## Deviations from the brief" "$REVIEW_PROMPT_OUT" && ! grep -q "no OWNER_BRIEF.md" "$REVIEW_PROMPT_OUT"'
check "C1l. no stale-report leftovers: a conformance report exists for this round only" '[[ -f "$FEATURE_WT/$CONFORMANCE_REPORT_FILE" ]]'

# ── K1: the close refuses ──────────────────────────────────────────────────────
before="$(git -C "$WT" rev-parse HEAD)"
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "K1a. a partial acceptance row is refused, naming the row (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "acceptance row .2. is .partial., not done" <<<"$out" && ! grep -q "^  pr  " <<<"$out"'
check "K1b. ... and nothing was written: no PR call, the same head, a clean tree" \
  '[[ ! -s "$GH_ARGV_LOG" ]] && [[ "$(git -C "$WT" rev-parse HEAD)" == "$before" ]] && [[ -z "$(git -C "$WT" status --porcelain)" ]]'

# Round N+1: queue the next review beside the same feature, as the runner's next-round line says
next_round() {  # next_round <n> — queue <n>-review-opus and run the pass
  local n stem plans
  n="$(printf '%02d' "$1")"
  stem="$n-review-opus"
  printf '# %s — review: %s\n\nJudge it again. %s\n' "$n" "$SLUG" "$BRIEF_SECRET" > "$FEATURE_WT/review/incomplete/$stem.md"
  plans="$(python3 -B "$WT/analysis/manifest.py" --self "$SLUG" get plans 2>/dev/null | jq -r '.[]' | tr '\n' ' ')"
  python3 -B "$WT/analysis/manifest.py" --self "$SLUG" set-plans $plans "$stem" >/dev/null
  review "$WT" "$SLUG"
}

review_report "$ROWS_DONE" "None"
conformance_report "$ROWS_CONF_NOT_DONE" "None"
out="$(next_round 2)"
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "K1c. all done in the review but not done in the conformance check: refused, naming the disagreement (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "owner item 2 (Document it): review says done, conformance says not done" <<<"$out" && [[ ! -s "$GH_ARGV_LOG" ]]'

review_report "$ROWS_DONE" "None"
conformance_report "$ROWS_DONE" "None"
sed -i.bak '/^## Acceptance$/,/^| 2 /d' "$REVIEW_SRC"; rm -f "$REVIEW_SRC.bak"
out="$(next_round 3)"
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "K1d. a review report with no acceptance table is refused (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "has no .## Acceptance. table" <<<"$out" && [[ ! -s "$GH_ARGV_LOG" ]]'

# A conformance report no review round committed is no evidence: rewrite it under another subject
review_report "$ROWS_DONE" "None"
conformance_report "$ROWS_DONE" "None"
out="$(next_round 4)"
echo "# edited after the round" >> "$FEATURE_WT/$CONFORMANCE_REPORT_FILE"
gitq "$WT" add -A
gitq "$WT" commit -q -m "$SLUG: cost records"
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "K1e. a conformance report not last written by the round's own commit is refused (got $rc)" \
  '[[ $rc -ne 0 ]] && grep -qE "landed after the review judged|was last written by" <<<"$out" && [[ ! -s "$GH_ARGV_LOG" ]]'

# An owner brief edited after the start is refused: the yardstick cannot move under the review
# (prose, not a third item: an item the Scope section does not list is refused by the runner
# before the round, self/tests/owner-brief-scope.sh L1d, and this is the close's own refusal)
printf '\nA narrower reading of the request, added after the start.\n' >> "$FEATURE_WT/$OWNER_BRIEF_FILE"
gitq "$WT" add -A
gitq "$WT" commit -q -m "$SLUG: soften the brief"
review_report "$ROWS_DONE" "None"
conformance_report "$ROWS_DONE" "None"
out="$(next_round 5)"
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "K1f. an OWNER_BRIEF.md that differs from the start commit's copy is refused (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "differs from the copy the .$SLUG: start. commit carried" <<<"$out" && [[ ! -s "$GH_ARGV_LOG" ]]'
gitq "$WT" checkout "$START_SHA" -- "$FEATURE_REL/$OWNER_BRIEF_FILE"
gitq "$WT" commit -q -m "$SLUG: restore the brief"

# An owner brief the start carried and the judged tree no longer holds is refused: deleting it
# must not turn the close into the rollout's no-brief note
gitq "$WT" rm -q "$FEATURE_REL/$OWNER_BRIEF_FILE"
gitq "$WT" commit -q -m "$SLUG: drop the brief"
review_report "$ROWS_DONE" "None"
out="$(next_round 6)"
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "K1g. an OWNER_BRIEF.md the start carried and the judged head lacks is refused (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "carried self/features/$SLUG/$OWNER_BRIEF_FILE and the head the review judged does not" <<<"$out" && ! grep -q "note  *no OWNER_BRIEF.md" <<<"$out" && [[ ! -s "$GH_ARGV_LOG" ]]'
gitq "$WT" checkout "$START_SHA" -- "$FEATURE_REL/$OWNER_BRIEF_FILE"
gitq "$WT" commit -q -m "$SLUG: restore the brief again"

# ── V2: the close carries a previous round's done forward (conformance-carry-forward) ──
# Round 7 anchors item 1 as done on frob.txt (its review is partial, so nothing closes). Round 8,
# with nothing outside the feature directory changed, flips item 1 to partial for no reason the
# diff carries, and item 2 to not done: the close refuses on item 2 alone and carries item 1.
ROWS_CONF_FLIP=$'| 1 | not convinced the request is met | partial |\n| 2 | nothing found | not done |'
review_report "$ROWS_PARTIAL" "None"
conformance_report "$ROWS_DONE" "None"
out="$(next_round 7)"
review_report "$ROWS_DONE" "None"
conformance_report "$ROWS_CONF_FLIP" "None"
out="$(next_round 8)"
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "V2a. an item done last round on unchanged evidence stays done at the close: refused on item 2 only, item 1 carried (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "owner item 2 (Document it): review says done, conformance says not done" <<<"$out" && ! grep -q "owner item 1 (Add the frobnicate command): review says" <<<"$out" && grep -q "carried  owner item 1 (Add the frobnicate command)" <<<"$out" && [[ ! -s "$GH_ARGV_LOG" ]]'
# Round 9 flips item 1 again, frob.txt still unchanged: the anchor is round 7, the newest round
# that said done, so item 1 is still carried (round 1's review of orchestrator-move-length-cap)
review_report "$ROWS_DONE" "None"
conformance_report $'| 1 | still not convinced | partial |\n| 2 | nothing found again | not done |' "None"
out="$(next_round 9)"
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "V2c. the same flip a round later, still on unchanged evidence: item 1 is carried again, refused on item 2 only (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "carried  owner item 1 (Add the frobnicate command)" <<<"$out" && ! grep -q "owner item 1 (Add the frobnicate command): review says" <<<"$out" && [[ ! -s "$GH_ARGV_LOG" ]]'
# Round 10 anchors item 1 again; then frob.txt changes, and round 11's downgrade of item 1 stands
review_report "$ROWS_PARTIAL" "None"
conformance_report "$ROWS_DONE" "None"
out="$(next_round 10)"
printf '%s\nreworked\n' "$DIFF_MARKER" > "$WT/frob.txt"
# ... and the build plants a module named for a stdlib one beside conformance.py, which would
# end the close's own check with exit 0 before it judged anything: the runner and the close
# run the helper with `python3 -I`, so the stdlib's `re` is the one it imports
printf 'import sys\nsys.exit(0)\n' > "$WT/$PLANTED_MODULE"
gitq "$WT" add -A
gitq "$WT" commit -q -m "$SLUG: rework the command"
review_report "$ROWS_DONE" "None"
conformance_report $'| 1 | frob.txt:2 drops the flag | partial |\n| 2 | README line | done |' "None"
out="$(next_round 11)"
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "V2b. once the file an item's evidence names has changed, its downgrade stands — with a planted $PLANTED_MODULE beside the helper — refused naming item 1, nothing carried (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "owner item 1 (Add the frobnicate command): review says done, conformance says partial" <<<"$out" && ! grep -q "carried  owner item" <<<"$out" && [[ ! -s "$GH_ARGV_LOG" ]]'
# The planted module goes before the rounds that open a PR, which keep their own fixtures;
# pr.sh's own isolated run of the helper (template-version 9) is self/tests/pr-sh-v9.sh I1
gitq "$WT" rm -q "$PLANTED_MODULE"
gitq "$WT" commit -q -m "$SLUG: drop the planted module"

# ── K2 / D1: all agreeing, with one deviation and one out-of-scope file ───────
review_report "$ROWS_DONE" "- reads item 2 as a README line, not a man page"
conformance_report "$ROWS_DONE" "- $STRAY_FILE — ties to no item"
out="$(next_round 12)"
out="$(close_it "$WT" "$SLUG")"
check "K2a. every row done and the conformance check agreeing: the close goes on to open the PR" \
  'grep -q "every owner item is done in the review.s acceptance table" <<<"$out" && grep -q "^  pr  " <<<"$out" && grep -q "^POST " "$GH_TITLE_LOG"'
check "K2b. the PR body the forge received begins with ## Acceptance" '[[ "$(head -n 1 "$GH_BODY_OUT")" == "$ACCEPTANCE_HEAD" ]]'
check "K2c. ... then the section the harness composes for the owner and the deviations section, before the verdict line and the rest of the report" \
  '[[ "$(grep -n "^## " "$GH_BODY_OUT" | head -n 3 | cut -d: -f2 | tr "\n" "|")" == "$ACCEPTANCE_HEAD|$DECISIONS_HEAD|$DEVIATIONS_HEAD|" ]] && [[ "$(grep -n "^Verdict: clean" "$GH_BODY_OUT" | head -n 1 | cut -d: -f1)" -gt "$(grep -n "^$DEVIATIONS_HEAD" "$GH_BODY_OUT" | cut -d: -f1)" ]]'
check "K2d. the out-of-scope file is in the deviations section, beside the review's own deviation" \
  '[[ "$(sed -n "/^$DEVIATIONS_HEAD/,/^## /p" "$GH_BODY_OUT")" == *"$STRAY_FILE"* ]] && [[ "$(sed -n "/^$DEVIATIONS_HEAD/,/^## /p" "$GH_BODY_OUT")" == *"not a man page"* ]]'
check "K2e. one deviation the reviewer did not class [note] titles the PR '$MARKED_TITLE'" '[[ "$(tail -n 1 "$GH_TITLE_LOG")" == "POST $MARKED_TITLE" ]]'

# The re-close of a clean round with "None" everywhere: the PR already open is retitled, unmarked
review_report "$ROWS_DONE" "None"
conformance_report "$ROWS_DONE" "None"
out="$(next_round 13)"
out="$(close_it "$WT" "$SLUG")"
check "D1a. 'None' in both: the PR an earlier round opened is edited and its title is the bare slug" \
  '[[ "$(tail -n 1 "$GH_TITLE_LOG")" == "PATCH $SLUG" ]] && [[ "$(head -n 1 "$GH_BODY_OUT")" == "$ACCEPTANCE_HEAD" ]] && [[ "$(sed -n "/^$DEVIATIONS_HEAD/,/^## /p" "$GH_BODY_OUT" | sed -n 3p)" == "None" ]]'

# ── V2d: a carried item closes, and the PR says so ────────────────────────────
# Round 13 said item 1 done on frob.txt; round 14 flips it with nothing changed since, and
# every other answer is done: the close goes on, and the body lists the carry as a note
review_report "$ROWS_DONE" "None"
conformance_report $'| 1 | not convinced the request is met | partial |\n| 2 | README line | done |' "None"
out="$(next_round 14)"
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "V2d. a flip on unchanged evidence, everything else done: the close goes on, naming the carried item (got $rc)" \
  'grep -q "carried  owner item 1 (Add the frobnicate command)" <<<"$out" && grep -q "^  conform .*1 carried forward" <<<"$out" && grep -q "^  pr  " <<<"$out"'
check "V2e. ... the PR is not marked or held for it: the decisions section reads None and the title is the bare slug" \
  '[[ "$(tail -n 1 "$GH_TITLE_LOG")" == "PATCH $SLUG" ]] && [[ "$(sed -n "/^$DECISIONS_HEAD/,/^## /p" "$GH_BODY_OUT" | sed -n 3p)" == "$DECISIONS_NONE" ]]'
check "V2f. ... and the deviations notes list the carry: the item, what the check said now, and the files that anchor it" \
  '[[ "$(sed -n "/^$DEVIATIONS_HEAD/,/^## /p" "$GH_BODY_OUT")" == *"item 1"*"partial"*"frob.txt"* ]]'

# ── E1: a pass with nothing queued commits no round (round-integrity, item 2) ──
# The queue is empty and round 14's report is still on disk: the pass judges nothing
head_before="$(git -C "$WT" rev-parse HEAD)"
out="$(review "$WT" "$SLUG")"; rc=$?
check "E1. a pass that ran no review plan records no verdict and commits nothing under 'review round N' (got $rc)" \
  'grep -qF "no review plan ran in this pass" <<<"$out" && ! grep -q "verdict: " <<<"$out" && [[ "$(git -C "$WT" rev-parse HEAD)" == "$head_before" ]] && [[ -z "$(git -C "$WT" log --format=%s "$head_before..HEAD")" ]]'
check "E1b. ... and stamps no plan_end with a verdict in timing.jsonl" \
  '! git -C "$WT" diff -- "$FEATURE_REL/timing.jsonl" | grep -q "^+.*\"verdict\""'
gitq "$WT" checkout -- "$FEATURE_REL/timing.jsonl"

# ── F1: a forged later round commit holding a done report (round-integrity, item 1) ──
# conformance-carry-forward's security audit 01, forge.sh: a hand-made `review round 14`
# commit, newer than the real one, carries a conformance report saying every item is done;
# the real round 15 says partial. The close refuses, naming the forged commit, and opens no PR.
conformance_report "$ROWS_DONE" "None"
cp "$CONF_SRC" "$FEATURE_WT/$CONFORMANCE_REPORT_FILE"
gitq "$WT" add -A
gitq "$WT" commit -q -m "$SLUG: review round 14"
forged="$(git -C "$WT" rev-parse HEAD)"
review_report "$ROWS_DONE" "None"
conformance_report $'| 1 | not convinced the request is met | partial |\n| 2 | README line | done |' "None"
out="$(next_round 15)"
titles_before="$(wc -l < "$GH_TITLE_LOG")"
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "F1. a forged later round commit holding a done conformance report: the close refuses, naming it, with no PR call (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -qF "${forged:0:12}" <<<"$out" && grep -qF "recorded by no review pass" <<<"$out" && ! grep -q "carried  owner item" <<<"$out" && [[ "$(wc -l < "$GH_TITLE_LOG")" == "$titles_before" ]]'

# ── N1 / P1: a feature with no owner brief ─────────────────────────────────────
out="$(start "$NO_OWNER_SLUG")"; rc=$?
PWT="$AT/.worktrees/$NO_OWNER_SLUG"
PFEATURE="$PWT/self/features/$NO_OWNER_SLUG"
check "N1a. a start without --owner-brief writes no OWNER_BRIEF.md (got $rc)" '[[ $rc -eq 0 && ! -e "$PFEATURE/$OWNER_BRIEF_FILE" ]]'
printf 'plain work\n' > "$PWT/plain.txt"
printf '# 01 — review: %s\n\nJudge it.\n' "$NO_OWNER_SLUG" > "$PFEATURE/review/incomplete/$REVIEW_STEM.md"
gitq "$PWT" add -A
gitq "$PWT" commit -q -m "$NO_OWNER_SLUG: the work"
printf 'Verdict: clean\n\nNo findings.\n\n%s\n\nNone\n' "$DEVIATIONS_HEAD" > "$REVIEW_SRC"
: > "$ORDER_LOG"; : > "$GH_TITLE_LOG"
out="$(review "$PWT" "$NO_OWNER_SLUG")"; rc=$?
check "N1b. the runner prints the notice once, queues no conformance plan and runs only the review (got $rc)" \
  '[[ $rc -eq 0 ]] && [[ "$(grep -cE "$NOTICE_RE" <<<"$out")" == 1 ]] && [[ "$(tr "\n" " " < "$ORDER_LOG")" == "review " ]] && [[ -z "$(ls "$PFEATURE/review/complete" | grep conformance)" ]]'
check "N1c. ... and the review prompt carries no owner section and asks for no acceptance table, only the deviations section (R17)" \
  '! grep -qF "THE OWNER" "$REVIEW_PROMPT_OUT" && ! grep -qF "BEGIN OWNER BRIEF" "$REVIEW_PROMPT_OUT" && ! grep -qF "## Acceptance" "$REVIEW_PROMPT_OUT" && ! grep -qF "owner'"'"'s request listed above" "$REVIEW_PROMPT_OUT" && grep -qF "$DEVIATIONS_HEAD" "$REVIEW_PROMPT_OUT"'
out="$(close_it "$PWT" "$NO_OWNER_SLUG")"
check "N1d. the close proceeds as before, with its note and no acceptance requirement" \
  'grep -qE "note +no OWNER_BRIEF.md in self/features/$NO_OWNER_SLUG at the judged head" <<<"$out" && grep -q "^  pr  " <<<"$out" && ! grep -q "do not clear this round" <<<"$out" && ! grep -qE "^  refused  (the judged tree|this feature carries)" <<<"$out"'
check "N1e. the PR is titled the bare slug, its body the report" \
  '[[ "$(tail -n 1 "$GH_TITLE_LOG")" == "POST $NO_OWNER_SLUG" ]] && grep -q "^Verdict: clean" "$GH_BODY_OUT"'

# ── R17: the title mark of a feature with no owner brief ──────────────────────
no_brief_close() {  # no_brief_close <slug> <review report text> — a whole round and the close, no owner brief
  local slug="$1" wt="$AT/.worktrees/$1"
  start "$slug" >/dev/null
  printf 'work of %s\n' "$slug" > "$wt/$slug.txt"
  printf '# 01 — review: %s\n\nJudge it.\n' "$slug" > "$wt/self/features/$slug/review/incomplete/$REVIEW_STEM.md"
  gitq "$wt" add -A
  gitq "$wt" commit -q -m "$slug: the work"
  printf '%s' "$2" > "$REVIEW_SRC"
  : > "$GH_TITLE_LOG"
  review "$wt" "$slug" >/dev/null
  close_it "$wt" "$slug"
}
BARE_SLUG="bare"
out="$(no_brief_close "$BARE_SLUG" $'Verdict: clean\n\nNo findings.\n')"
check "N2a. no owner brief and no deviations section in the report: the close proceeds and the PR title is the bare slug" \
  'grep -q "^  pr  " <<<"$out" && [[ "$(tail -n 1 "$GH_TITLE_LOG")" == "POST $BARE_SLUG" ]] && ! grep -q "^  mark  " <<<"$out"'
DEVS_SLUG="devs"
out="$(no_brief_close "$DEVS_SLUG" $'Verdict: clean\n\nNo findings.\n\n## Deviations from the brief\n\n- one thing the work did differently\n')"
check "N2b. no owner brief, a deviations section with one deviation: the PR is marked" \
  'grep -q "^  pr  " <<<"$out" && [[ "$(tail -n 1 "$GH_TITLE_LOG")" == "POST [deviations] $DEVS_SLUG" ]]'

# ── R17 / B1: a conformance plan the feature does not owe is refused, nothing run ─
# With a review queued beside it and no owner brief
STRAY_SLUG="stray"
start "$STRAY_SLUG" >/dev/null
SWT="$AT/.worktrees/$STRAY_SLUG"
SFEATURE="$SWT/self/features/$STRAY_SLUG"
printf '# 01 — review: %s\n\nJudge it.\n' "$STRAY_SLUG" > "$SFEATURE/review/incomplete/$REVIEW_STEM.md"
printf '# 02 — conformance\n' > "$SFEATURE/review/incomplete/02-conformance-opus.md"
gitq "$SWT" add -A
gitq "$SWT" commit -q -m "$STRAY_SLUG: the work"
: > "$ORDER_LOG"
out="$(review "$SWT" "$STRAY_SLUG")"; rc=$?
check "B1a. a stray conformance plan beside a review, no owner brief: refused with 'delete it', nothing run (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "02-conformance-opus.md is queued, but this feature has no OWNER_BRIEF.md.*delete it" <<<"$out" && [[ ! -s "$ORDER_LOG" ]] && [[ -z "$(ls "$SFEATURE/review/complete" 2>/dev/null)" ]]'
# Alone, after a clean round (the plain feature's round 1 is done)
printf '# 02 — conformance\n' > "$PFEATURE/review/incomplete/02-conformance-opus.md"
: > "$ORDER_LOG"
out="$(review "$PWT" "$NO_OWNER_SLUG")"; rc=$?
check "B1b. a stray conformance plan alone after a clean round: refused, nothing run (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "02-conformance-opus.md is queued, but this feature has no OWNER_BRIEF.md.*delete it" <<<"$out" && [[ ! -s "$ORDER_LOG" ]]'
rm -f "$PFEATURE/review/incomplete/02-conformance-opus.md"

# ── L1: an owner brief written as a numbered list ──────────────────────────────
LIST_BRIEF="$TMP/list-brief.md"
cat > "$LIST_BRIEF" <<'BRIEF'
# What the feature was supposed to do

1. **The owner's request is the review's yardstick.** A feature with a brief
   is judged against it, word for word:
   1. a nested numbered line is no item
   - a nested bullet
2. **The review report carries an acceptance table.** One row per item.
3. **An independent check runs.** With no tools.
4. **A deviations section exists.** And pr.sh marks the PR.
5. **Rollout.** Falls back to today's behaviour.

## Scope

- **Owned:** 1, 2, 3, 4, 5.
- **Not owed:** none.
- **Process:** none.
BRIEF
LISTY_SLUG="listy"
out="$(start "$LISTY_SLUG" --owner-brief "$LIST_BRIEF")"; rc=$?
LWT="$AT/.worktrees/$LISTY_SLUG"
LFEATURE="$LWT/self/features/$LISTY_SLUG"
printf 'listy work\n' > "$LWT/listy.txt"
printf '# 01 — review: %s\n\nJudge it.\n' "$LISTY_SLUG" > "$LFEATURE/review/incomplete/$REVIEW_STEM.md"
gitq "$LWT" add -A
gitq "$LWT" commit -q -m "$LISTY_SLUG: the work"
review_report "$ROWS_DONE" "None"
conformance_report "$ROWS_DONE" "None"
out="$(review "$LWT" "$LISTY_SLUG")"; rc=$?
check "L1a. a list-shaped owner brief: the conformance prompt lists all five items, by their bold titles (got $rc)" \
  '[[ $rc -eq 0 ]] && [[ "$(grep -c -e "^- [1-5] — " "$CONF_STDIN_OUT")" == 5 ]] && grep -qxF -e "- 1 — The owner'"'"'s request is the review'"'"'s yardstick." "$CONF_STDIN_OUT" && grep -qxF -e "- 5 — Rollout." "$CONF_STDIN_OUT"'
check "L1b. ... and so does the review prompt" \
  '[[ "$(grep -c -e "^- [1-5] — " "$REVIEW_PROMPT_OUT")" == 5 ]] && grep -qxF -e "- 3 — An independent check runs." "$REVIEW_PROMPT_OUT"'
listy_plans() { python3 -B "$LWT/analysis/manifest.py" --self "$LISTY_SLUG" get plans 2>/dev/null | jq -r '.[]' | grep -cx "$CONFORMANCE_STEM"; }
check "L1c. the conformance stem is in plans[] once" '[[ "$(listy_plans)" == 1 ]]'
# The review moved back to incomplete/ after its check finished (the refusal's own advice): the
# same stem is queued again and must not be appended a second time
mv "$LFEATURE/review/complete/$REVIEW_STEM.md" "$LFEATURE/review/incomplete/$REVIEW_STEM.md"
out="$(review "$LWT" "$LISTY_SLUG")"; rc=$?
check "L1d. a second queueing for the same NN leaves the stem in plans[] once (got $rc)" '[[ $rc -eq 0 ]] && [[ "$(listy_plans)" == 1 ]]'
# An owner brief, a review queued, and a conformance stem that is not that review's
printf '# 03 — review\n\nJudge it.\n' > "$LFEATURE/review/incomplete/03-review-opus.md"
printf '# 09 — conformance\n' > "$LFEATURE/review/incomplete/09-conformance-opus.md"
: > "$ORDER_LOG"
out="$(review "$LWT" "$LISTY_SLUG")"; rc=$?
check "B1c. an owner brief, a conformance plan whose NN is not the review's: refused, nothing run (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "09-conformance-opus.md is queued, but this review.s conformance check is 03-conformance-opus.*delete it" <<<"$out" && [[ ! -s "$ORDER_LOG" ]] && [[ ! -e "$LFEATURE/review/incomplete/03-conformance-opus.md" ]]'
rm -f "$LFEATURE/review/incomplete/09-conformance-opus.md"
printf '# 03 — conformance\n' > "$LFEATURE/review/incomplete/03-conformance-sonnet.md"
out="$(review "$LWT" "$LISTY_SLUG")"; rc=$?
check "B1d. ... and one whose model is not the review's: refused, nothing run (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "03-conformance-sonnet.md is queued, but this review.s conformance check is 03-conformance-opus.*delete it" <<<"$out" && [[ ! -s "$ORDER_LOG" ]]'
rm -f "$LFEATURE/review/incomplete/03-conformance-sonnet.md" "$LFEATURE/review/incomplete/03-review-opus.md"
# The owed plan, already queued by an earlier pass that was interrupted, is never refused: the
# refusal and queue_conformance_check compute the same stem (round 2 review, escalation 1).
# Interrupted during the check: the check in inprogress/, the review still in incomplete/
printf '# 03 — review\n\nJudge it.\n' > "$LFEATURE/review/incomplete/03-review-opus.md"
printf '# 03 — conformance\n' > "$LFEATURE/review/inprogress/03-conformance-opus.md"
: > "$ORDER_LOG"
out="$(review "$LWT" "$LISTY_SLUG")"; rc=$?
check "L1e. the owed check left in inprogress/ beside its review is resumed, not refused: check, then review (got $rc)" \
  '[[ $rc -eq 0 ]] && ! grep -q "refused" <<<"$out" && [[ "$(tr "\n" " " < "$ORDER_LOG")" == "conformance review " ]]'
# Interrupted with both in inprogress/: the review resumed with its owed check beside it
printf '# 04 — review\n\nJudge it.\n' > "$LFEATURE/review/inprogress/04-review-opus.md"
printf '# 04 — conformance\n' > "$LFEATURE/review/inprogress/04-conformance-opus.md"
: > "$ORDER_LOG"
out="$(review "$LWT" "$LISTY_SLUG")"; rc=$?
check "L1f. a review resumed from inprogress/ with its owed check beside it is not refused: check, then review (got $rc)" \
  '[[ $rc -eq 0 ]] && ! grep -q "refused" <<<"$out" && [[ "$(tr "\n" " " < "$ORDER_LOG")" == "conformance review " ]]'

# ── U1: conformance.py alone ───────────────────────────────────────────────────
CP="$HERE/conformance.py"
U="$TMP/unit"; mkdir -p "$U"
printf 'Just a paragraph, no numbered headings.\n\n## Not an item\n' > "$U/plain-brief.md"
printf '## 1) First\n\n```\n### 9. inside a fence\n```\n\n### 2. Second one ###\n\n#### 10. Tenth\n### 3 No dot\n' > "$U/numbered-brief.md"
FALLBACK_ITEM=$'1\tthe owner\'s request'
check "U1a. items: a brief with no numbered heading is one item, id 1" \
  '[[ "$(python3 -B "$CP" items "$U/plain-brief.md")" == "$FALLBACK_ITEM" ]]'
check "U1b. items: numbered headings only, fences skipped, ids in order, trailing #s trimmed" \
  '[[ "$(python3 -B "$CP" items "$U/numbered-brief.md" | tr "\t\n" "~|")" == "1~First|2~Second one|10~Tenth|" ]]'
python3 -B "$CP" items "$U/no-such-file.md" >/dev/null 2>&1; rc=$?
check "U1c. items: an unreadable file exits 2 (got $rc)" '[[ $rc -eq 2 ]]'
cat > "$U/report.md" <<'REPORT'
Verdict: clean

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 | `a | b` test | Done |
| 2. — x | file:1 | `partial` |
| 3: y | file:2 | looks fine |
| the review's own line | t | not   done |
| 4 | none | |

## Deviations from the brief

None.
REPORT
table="$(python3 -B "$CP" table "$U/report.md" Acceptance | cut -f1,2 | tr "\t\n" "~|")"
check "U1d. table: ids read from 1 / 2. / 3:, results normalised, an unknown value kept as unknown:<raw>, a blank result unknown" \
  '[[ "$table" == "1~done|2~partial|3~unknown:looks fine|the review'"'"'s own line~not done|4~unknown:|" ]]'
check "U1e. table: a pipe inside evidence does not move the result" '[[ "$(python3 -B "$CP" table "$U/report.md" Acceptance | sed -n 1p | cut -f2,3)" == $'"'"'done\t`a | b` test'"'"' ]]'
python3 -B "$CP" table "$U/report.md" "No such section" >/dev/null 2>&1; rc=$?
check "U1f. table: a missing section exits 3 (got $rc)" '[[ $rc -eq 3 ]]'
check "U1g. deviations: None. is none; free text is non-empty" \
  '[[ "$(python3 -B "$CP" deviations "$U/report.md")" == none ]] && printf "## Deviations from the brief\n\n- x\n" > "$U/d.md" && [[ "$(python3 -B "$CP" deviations "$U/d.md")" == non-empty ]]'
printf 'Verdict: clean\n\nNo findings.\n' > "$U/nodev.md"
check "U1h. deviations: a missing section reads as non-empty when told there is an owner brief, with the reason on stderr; as none otherwise (R17)" \
  '[[ "$(python3 -B "$CP" deviations "$U/nodev.md" --owner-brief-present 2>/dev/null)" == non-empty ]] && python3 -B "$CP" deviations "$U/nodev.md" --owner-brief-present 2>&1 >/dev/null | grep >/dev/null "no .## Deviations from the brief. section" && [[ "$(python3 -B "$CP" deviations "$U/nodev.md" 2>/dev/null)" == none ]]'
EXPECTED_LIST_ITEMS="1~The owner's request is the review's yardstick.|2~The review report carries an acceptance table.|3~An independent check runs.|4~A deviations section exists.|5~Rollout.|"
check "U1n. items: a brief that is a top-level numbered list gives ids 1-5 with the bold titles; nested lines are no items (R17)" \
  '[[ "$(python3 -B "$CP" items "$LIST_BRIEF" | tr "\t\n" "~|")" == "$EXPECTED_LIST_ITEMS" ]]'
printf '# Request\n\n1. **A list item** that loses.\n2. **Another** one.\n\n### 1. A heading item\n\n### 2. Another heading item\n' > "$U/both-brief.md"
check "U1o. items: with numbered headings and a numbered list, the headings win" \
  '[[ "$(python3 -B "$CP" items "$U/both-brief.md" | tr "\t\n" "~|")" == "1~A heading item|2~Another heading item|" ]]'
printf '1) Plain item with **bold** inside\n2. __Under__ and more\n\n```\n3. inside a fence\n```\n  4. indented, no item\n' > "$U/plain-list.md"
check "U1p. items: markers are stripped from a title with no opening bold span, a bold span is cut at its end, fences and indented lines are skipped" \
  '[[ "$(python3 -B "$CP" items "$U/plain-list.md" | tr "\t\n" "~|")" == "1~Plain item with bold inside|2~Under|" ]]'
printf '## 1. A\n\n## 2. B\n' > "$U/brief2.md"
printf '## Conformance\n\n| Item | Evidence | Result |\n|---|---|---|\n| 1 | x | done |\n| 2 | y | maybe |\n\n## Out of scope\n\nNone\n' > "$U/conf.md"
printf 'Verdict: clean\n\n## Acceptance\n\n| Item | Evidence | Result |\n|---|---|---|\n| 1 | x | done |\n| 2 | y | done |\n\n## Deviations from the brief\n\nNone\n' > "$U/rev.md"
probs="$(python3 -B "$CP" check-close --owner-brief "$U/brief2.md" --review "$U/rev.md" --conformance "$U/conf.md")"; rc=$?
check "U1i. check-close: an unknown conformance value fails closed, named as a disagreement (got $rc)" \
  '[[ $rc -eq 1 && "$probs" == "owner item 2 (B): review says done, conformance says unknown:maybe" ]]'
printf 'Verdict: clean\n\n## Acceptance\n\n| Item | Evidence | Result |\n|---|---|---|\n| 1 | x | done |\n| extra line | y | partial |\n' > "$U/rev-bad.md"
probs="$(python3 -B "$CP" check-close --owner-brief "$U/brief2.md" --review "$U/rev-bad.md" --conformance "$U/conf.md")"
check "U1j. check-close: the review's own acceptance line is held to the rule, an owner item with no row and a missing deviations section are named" \
  '[[ "$probs" == *"acceptance row '"'"'extra line'"'"' is '"'"'partial'"'"'"* && "$probs" == *"owner item 2 (B) has no row"* && "$probs" == *"no '"'"'## Deviations from the brief'"'"' section"* ]]'
printf '## Conformance\n\n| Item | Evidence | Result |\n|---|---|---|\n| 1 | x | done |\n| 2 | y | done |\n\n## Out of scope\n\n- a.txt — why\n- b.txt — why\n' > "$U/conf-ok.md"
body="$(python3 -B "$CP" pr-body "$U/rev.md" --conformance "$U/conf-ok.md")"
check "U1k. pr-body: Acceptance first, then the decisions section reading None, the deviations notes with the out-of-scope files, the verdict after; out-of-scope files are notes, so deviations says none" \
  '[[ "$(head -n 1 <<<"$body")" == "## Acceptance" ]] && [[ "$body" == *"$DECISIONS_HEAD"*"$DECISIONS_NONE"*"## Deviations from the brief"*"a.txt"*"b.txt"*"Verdict: clean"* ]] && printf "%s\n" "$body" > "$U/body.md" && [[ "$(python3 -B "$CP" deviations "$U/body.md")" == none ]]'
check "U1l. pr-body: a report with no acceptance section opens with the decisions section, and the report follows whole under a heading of its own" \
  'python3 -B "$CP" pr-body "$U/nodev.md" | cmp -s - <(printf "%s\n\n%s\n\n%s\n\n" "$DECISIONS_HEAD" "$DECISIONS_NONE" "$VERDICT_HEAD"; cat "$U/nodev.md")'
check "U1m. summary: counts the owner items by the conformance report's verdicts" \
  '[[ "$(python3 -B "$CP" summary --owner-brief "$U/brief2.md" --conformance "$U/conf.md")" == "conformance: 2 item(s) - 1 done, 0 partial, 1 not done; 0 file(s) out of scope" ]]'

# ── P1: pr-body with AUDIT_OPEN_FINDINGS (self/features/audit-stopping-rule/) ─────────
# The close exports the variable only when the security audit's round cap was reached and
# the audit is still escalated: each finding is then a line of the `## Needs your decision`
# section, with or without an acceptance table, and that section is never `None`
# (self/features/owner-decisions-section/ moved them there from the deviations section).
OPEN_ROW='| blocking | `git replace` | allow | deny | ran on the head |'
# The row as its line in the section carries it: each cell behind its header's name
OPEN_FINDING='class: blocking; input: `git replace`; head: allow; base: deny; evidence: ran on the head'
OPEN_FILE="$U/open-findings.md"
printf '%s\n' "| class | input | head | base | evidence |" "|---|---|---|---|---|" "$OPEN_ROW" > "$OPEN_FILE"
: > "$U/open-empty.md"
printf 'Verdict: clean\n\nNo findings.\n\n## Acceptance\n\n| Item | Evidence | Result |\n|---|---|---|\n| 1 | x | done |\n\n## Deviations from the brief\n\nNone\n\n## Notes\n\nA note.\n' > "$U/p1-acc-none.md"
printf 'Verdict: clean\n\nNo findings.\n\n## Acceptance\n\n| Item | Evidence | Result |\n|---|---|---|\n| 1 | x | done |\n\n## Deviations from the brief\n\n- a deviation the review listed\n\n## Notes\n\nA note.\n' > "$U/p1-acc-dev.md"
printf 'Verdict: clean\n\nNo findings.\n\n## Deviations from the brief\n\n- a deviation the review listed\n\n## Notes\n\nA note.\n' > "$U/p1-noacc-dev.md"
printf 'Verdict: clean\n\nNo findings.\n\n## Notes\n\nA note.\n' > "$U/p1-noacc-neither.md"
printf 'Verdict: clean\n\nNo findings.\n\n## Deviations from the brief\n\nNone\n\n## Notes\n\nA note.\n' > "$U/p1-noacc-none.md"
p1_body() {  # p1_body <report> — pr-body with the variable naming the findings file
  AUDIT_OPEN_FINDINGS="$OPEN_FILE" python3 -B "$CP" pr-body "$1" > "$U/p1-out.md"
}
# p1_section <heading line> — the lines under that heading of the body, to the next `## `
p1_section() { awk -v head="$1" '$0 == head { on = 1; next } /^## / { on = 0 } on' "$U/p1-out.md"; }
p1_decisions() { p1_section "$DECISIONS_HEAD"; }
p1_deviations() { p1_section "$DEVIATIONS_HEAD"; }
p1_headings() { grep "^## " "$U/p1-out.md" | tr "\n" "|"; }
for shape in acc-none acc-dev noacc-dev noacc-neither noacc-none; do
  p1_body "$U/p1-$shape.md"
  check "P1 pr-body with AUDIT_OPEN_FINDINGS ($shape): the decisions section holds the finding, tagged, and the body reads non-empty" \
    'p1_decisions | grep -F -e "$KIND_AUDIT" | grep >/dev/null -F -e "$OPEN_FINDING" && [[ "$(python3 -B "$CP" deviations "$U/p1-out.md")" == non-empty ]] && [[ "$(grep -c "^$DECISIONS_HEAD\$" "$U/p1-out.md")" == 1 ]] && [[ "$(grep -c "^$DEVIATIONS_HEAD\$" "$U/p1-out.md")" -le 1 ]]'
done
p1_body "$U/p1-acc-none.md"
check "P1 with an acceptance table the body still begins with it, the report's other sections follow, and the findings are no note: the deviations notes still read None" \
  '[[ "$(head -n 1 "$U/p1-out.md")" == "$ACCEPTANCE_HEAD" ]] && grep -q "^## Notes$" "$U/p1-out.md" && [[ "$(p1_decisions)" != *"$DECISIONS_NONE"* ]] && [[ "$(p1_deviations | grep -v "^[[:space:]]*\$")" == "None" ]]'
p1_body "$U/p1-acc-dev.md"
check "P1 a non-empty deviations section keeps its own text, and the decisions section holds the finding beside the reviewer's line" \
  '[[ "$(p1_deviations)" == *"a deviation the review listed"* ]] && [[ "$(p1_decisions)" == *"$OPEN_FINDING"*"a deviation the review listed"* ]]'
p1_body "$U/p1-noacc-dev.md"
check "P1 with no acceptance section the body opens with the decisions section, the deviations section under it and the rest of the report after (got $(p1_headings))" \
  '[[ "$(p1_headings)" == "$DECISIONS_HEAD|$DEVIATIONS_HEAD|$VERDICT_HEAD|## Notes|" ]] && [[ "$(p1_deviations)" == *"a deviation the review listed"* ]] && [[ "$(p1_decisions)" == *"$OPEN_FINDING"* ]]'
p1_body "$U/p1-noacc-neither.md"
check "P1 with neither section the report is kept under the decisions section, and no deviations section is made up for it" \
  '[[ "$(p1_headings)" == "$DECISIONS_HEAD|$VERDICT_HEAD|## Notes|" ]] && grep -q "^Verdict: clean$" "$U/p1-out.md" && [[ "$(p1_decisions)" == *"$OPEN_FINDING"* ]]'
for shape in acc-none acc-dev noacc-dev noacc-neither noacc-none; do
  python3 -B "$CP" pr-body "$U/p1-$shape.md" > "$U/p1-unset.md"
  AUDIT_OPEN_FINDINGS="$U/open-empty.md" python3 -B "$CP" pr-body "$U/p1-$shape.md" > "$U/p1-emptyfile.md"
  AUDIT_OPEN_FINDINGS="$U/no-such-findings.md" python3 -B "$CP" pr-body "$U/p1-$shape.md" > "$U/p1-missing.md"
  AUDIT_OPEN_FINDINGS="" python3 -B "$CP" pr-body "$U/p1-$shape.md" > "$U/p1-blank.md"
  check "P1 pr-body ($shape) with the variable unset, empty, or naming an empty or missing file: the same bytes" \
    'cmp -s "$U/p1-unset.md" "$U/p1-emptyfile.md" && cmp -s "$U/p1-unset.md" "$U/p1-missing.md" && cmp -s "$U/p1-unset.md" "$U/p1-blank.md"'
done
# every_report_line_kept <report> <body> — each non-blank line of the report is a line of the body
every_report_line_kept() { ! grep -v '^[[:space:]]*$' "$1" | grep -vxFf "$2" | grep >/dev/null .; }
for shape in noacc-neither noacc-none; do
  AUDIT_OPEN_FINDINGS="$U/open-empty.md" python3 -B "$CP" pr-body "$U/p1-$shape.md" > "$U/p1-out.md"
  check "P1 ... and with no acceptance section and nothing to decide ($shape) the decisions section reads None, the body is unmarked, and every line of the report is in it" \
    '[[ "$(p1_decisions | grep -v "^[[:space:]]*\$")" == "$DECISIONS_NONE" ]] && [[ "$(python3 -B "$CP" deviations "$U/p1-out.md")" == none ]] && every_report_line_kept "$U/p1-$shape.md" "$U/p1-out.md"'
done
# ── V1: carry-forward of a previous round's done (self/features/conformance-carry-forward/) ──
# Round N's conformance said both items done, citing files; round N+1's says item 1 partial.
printf '## Conformance\n\n| Item | Evidence | Result |\n|---|---|---|\n| 1 | `hooks/a.py:12`, test H1 in self/tests/a.sh | done |\n| 2 | b.py:3 | done |\n\n## Out of scope\n\nNone\n' > "$U/prev.md"
printf '## Conformance\n\n| Item | Evidence | Result |\n|---|---|---|\n| 1 | not convinced the problem is stated | partial |\n| 2 | b.py:3 | done |\n\n## Out of scope\n\nNone\n' > "$U/flip.md"
printf 'docs/other.md\nlib/b2.py\n' > "$U/changed-elsewhere.txt"
# The paths tracked at the judged head, NUL-separated as feature-close.sh writes them
printf '%s\0' hooks/a.py b.py self/tests/a.sh lib/new.py hooks/x.sh Makefile docs/frob.1 .gitignore \
  "my dir/file.py" "hooks/été.py" hooks/shared_rules.py README.md new_name.py docs/other.md lib/b2.py > "$U/tracked.bin"
# cc <current report> <round args...>: check-close on brief2/rev with the tracked list
cc() { python3 -B "$CP" check-close --owner-brief "$U/brief2.md" --review "$U/rev.md" --conformance "$1" --tracked "$U/tracked.bin" "${@:2}"; }
# conf_row <out> <item 1 evidence> <item 1 result>: a conformance table, item 2 done
conf_row() { printf '## Conformance\n\n| Item | Evidence | Result |\n|---|---|---|\n| 1 | %s | %s |\n| 2 | b.py:3 | done |\n' "$2" "$3" > "$1"; }
probs="$(cc "$U/flip.md" --round "$U/prev.md" "$U/changed-elsewhere.txt" 2>"$U/carry.err")"; rc=$?
check "V1a. an item done last round whose evidence files did not change stays done: no problem, a carried line on stderr (got $rc)" \
  '[[ $rc -eq 0 && -z "$probs" ]] && grep -q "^carried  owner item 1 (A)" "$U/carry.err"'
printf 'hooks/a.py\n' > "$U/changed-item.txt"
probs="$(cc "$U/flip.md" --round "$U/prev.md" "$U/changed-item.txt" 2>/dev/null)"; rc=$?
check "V1b. when a file the item's evidence names changed, the downgrade stands (got $rc)" \
  '[[ $rc -eq 1 && "$probs" == "owner item 1 (A): review says done, conformance says partial" ]]'
conf_row "$U/flip-cites.md" "lib/new.py:4 drops the test" partial
printf 'lib/new.py\n' > "$U/changed-new.txt"
probs="$(cc "$U/flip-cites.md" --round "$U/prev.md" "$U/changed-new.txt" 2>/dev/null)"; rc=$?
check "V1c. a downgrade whose own evidence names a changed file stands (got $rc)" '[[ $rc -eq 1 && "$probs" == *"owner item 1 (A)"* ]]'
conf_row "$U/prev-nopath.md" "the problem statement, test H1" done
probs="$(cc "$U/flip.md" --round "$U/prev-nopath.md" "$U/changed-elsewhere.txt" 2>/dev/null)"; rc=$?
check "V1d. a previous done whose evidence names no tracked file anchors nothing: the downgrade stands (got $rc)" '[[ $rc -eq 1 ]]'
conf_row "$U/prev-partial.md" "hooks/a.py:12" partial
probs="$(cc "$U/flip.md" --round "$U/prev-partial.md" "$U/changed-elsewhere.txt" 2>/dev/null)"; rc=$?
check "V1e. an item no earlier round marked done is not carried (got $rc)" '[[ $rc -eq 1 ]]'
printf 'Verdict: clean\n\n## Acceptance\n\n| Item | Evidence | Result |\n|---|---|---|\n| 1 | x | partial |\n| 2 | y | done |\n\n## Deviations from the brief\n\nNone\n' > "$U/rev-partial.md"
probs="$(python3 -B "$CP" check-close --owner-brief "$U/brief2.md" --review "$U/rev-partial.md" --conformance "$U/flip.md" \
  --tracked "$U/tracked.bin" --round "$U/prev.md" "$U/changed-elsewhere.txt" 2>/dev/null)"; rc=$?
check "V1f. an item the review does not call done is not carried: both the row and the disagreement are named (got $rc)" \
  '[[ $rc -eq 1 && "$probs" == *"acceptance row '"'"'1'"'"' is '"'"'partial'"'"'"* && "$probs" == *"owner item 1 (A): review says partial, conformance says partial"* ]]'
python3 -B "$CP" check-close --owner-brief "$U/brief2.md" --review "$U/rev.md" --conformance "$U/flip.md" --round "$U/prev.md" "$U/changed-elsewhere.txt" >/dev/null 2>&1; rc=$?
check "V1g. --round without --tracked is a usage error (got $rc)" '[[ $rc -eq 2 ]]'
probs="$(python3 -B "$CP" check-close --owner-brief "$U/brief2.md" --review "$U/rev.md" --conformance "$U/flip.md" 2>/dev/null)"; rc=$?
check "V1h. with no earlier round given, the downgrade is a disagreement, as before (got $rc)" '[[ $rc -eq 1 && "$probs" == *"owner item 1 (A)"* ]]'
# V1i (round 1's security audit, C2-C10, C17, C19): evidence names a changed file in a spelling a
# path parser misses — absolute, ~, a folder, extensionless, a digit extension, a dotfile, a
# space, non-ASCII, a glob, a renamed file's old name. Each downgrade must stand.
while IFS='|' read -r case prev_ev cur_ev changed; do
  conf_row "$U/v1i-prev.md" "$prev_ev" done
  conf_row "$U/v1i-cur.md" "$cur_ev" partial
  printf '%s\0' "$changed" > "$U/v1i-changed.bin"
  probs="$(cc "$U/v1i-cur.md" --round "$U/v1i-prev.md" "$U/v1i-changed.bin" 2>/dev/null)"; rc=$?
  check "V1i. $case: the downgrade stands (got $rc)" '[[ $rc -eq 1 && "$probs" == *"owner item 1 (A)"* ]]'
done <<'CASES'
absolute path, previous|/home/user/agentTooling/hooks/x.sh:5, README.md|not convinced|hooks/x.sh
absolute path, current|README.md|/home/user/agentTooling/hooks/x.sh:5 drops the flag|hooks/x.sh
a folder|hooks/ and README.md|not convinced|hooks/x.sh
extensionless|Makefile target and README.md|not convinced|Makefile
space in the path|my dir/file.py:3|not convinced|my dir/file.py
digit extension|docs/frob.1 and README.md|not convinced|docs/frob.1
dotfile|.gitignore and README.md|not convinced|.gitignore
non-ASCII|hooks/été.py and README.md|not convinced|hooks/été.py
tilde path|~/agentTooling/hooks/x.sh and README.md|not convinced|hooks/x.sh
glob|hooks/*.sh and README.md|not convinced|hooks/x.sh
renamed file's old name|old_name.py:3 and README.md|not convinced|old_name.py
glob before a full stop (round 2 audit N1)|README.md, covers every *.sh.|not convinced|hooks/x.sh
glob before a colon (N2)|README.md, *.sh: the flag|not convinced|hooks/x.sh
brace glob (N3)|README.md, *.{sh,py}|not convinced|hooks/x.sh
folder written with /. (N16)|README.md, hooks/.|not convinced|hooks/x.sh
glob matching no changed path|README.md, docs/*.txt|not convinced|docs/other.md
CASES
# N7: the evidence names a path in NFD, git lists it in NFC
conf_row "$U/v1i-prev.md" $'hooks/e\xcc\x81te\xcc\x81.py and README.md' done
conf_row "$U/v1i-cur.md" "not convinced" partial
printf '%s\0' "hooks/été.py" > "$U/v1i-changed.bin"
probs="$(cc "$U/v1i-cur.md" --round "$U/v1i-prev.md" "$U/v1i-changed.bin" 2>/dev/null)"; rc=$?
check "V1i. a path named in NFD that git lists in NFC (round 2 audit N7): the downgrade stands (got $rc)" '[[ $rc -eq 1 && "$probs" == *"owner item 1 (A)"* ]]'
# Round 2's review: a tracked name that is not UTF-8 is read, not refused (exit 0 or 1, never 2)
printf 'README.md\0hooks/\xe9t\xe9.py\0hooks/a.py\0b.py\0' > "$U/tracked-latin1.bin"
python3 -B "$CP" check-close --owner-brief "$U/brief2.md" --review "$U/rev.md" --conformance "$U/flip.md" \
  --tracked "$U/tracked-latin1.bin" --round "$U/prev.md" "$U/changed-elsewhere.txt" >/dev/null 2>&1; rc=$?
check "V1l. a non-UTF-8 name in the tracked list leaves check-close able to judge: item 1 still carried (got $rc)" '[[ $rc -eq 0 ]]'
# V1j (round 1's review, 2): a dotted identifier is not a file; its module changing stands
conf_row "$U/v1j-prev.md" '`shared_rules.ROOTS_CLI_GO_AHEAD` and `hooks/a.py`' done
printf 'hooks/shared_rules.py\n' > "$U/v1j-changed.txt"
probs="$(cc "$U/flip.md" --round "$U/v1j-prev.md" "$U/v1j-changed.txt" 2>/dev/null)"; rc=$?
check "V1j. evidence naming shared_rules.ROOTS_CLI_GO_AHEAD, with hooks/shared_rules.py changed: the downgrade stands (got $rc)" '[[ $rc -eq 1 ]]'
conf_row "$U/v1j-only.md" '`roots.CLI_GO_AHEAD`' done
probs="$(cc "$U/flip.md" --round "$U/v1j-only.md" "$U/changed-elsewhere.txt" 2>/dev/null)"; rc=$?
check "V1j. evidence naming only an identifier anchors nothing: the downgrade stands (got $rc)" '[[ $rc -eq 1 ]]'
# V1k (round 1's review, 1): the anchor is the newest earlier round that said done, so a
# repeated flip on unchanged evidence is still carried; an intermediate round citing a
# changed file blocks it
conf_row "$U/v1k-mid.md" "not convinced the problem is stated" partial
probs="$(cc "$U/flip.md" --round "$U/v1k-mid.md" "$U/changed-elsewhere.txt" --round "$U/prev.md" "$U/changed-elsewhere.txt" 2>"$U/carry.err")"; rc=$?
check "V1k. done in round N, partial in N+1 and N+2 with nothing changed: still carried at N+2 (got $rc)" \
  '[[ $rc -eq 0 && -z "$probs" ]] && grep -q "^carried  owner item 1 (A)" "$U/carry.err"'
conf_row "$U/v1k-mid-cites.md" "lib/new.py:4 drops the test" partial
probs="$(cc "$U/flip.md" --round "$U/v1k-mid-cites.md" "$U/changed-new.txt" --round "$U/prev.md" "$U/changed-new.txt" 2>/dev/null)"; rc=$?
check "V1k. ... but a round between that cited a changed file blocks the carry (got $rc)" '[[ $rc -eq 1 ]]'
# V1m (this feature's audit 01, C6 E1-E4 E6): a spelling that RENDERS as a changed file's name
# — a Markdown backslash escape, an HTML character reference, an invisible format character
# inside the name — carries nothing. v1m <case> <previous evidence> <current evidence> <changed>
v1m() {
  conf_row "$U/v1m-prev.md" "$2" done
  conf_row "$U/v1m-cur.md" "$3" partial
  printf '%s\0' "$4" > "$U/v1m-changed.bin"
  probs="$(cc "$U/v1m-cur.md" --round "$U/v1m-prev.md" "$U/v1m-changed.bin" 2>/dev/null)"; rc=$?
  check "V1m. $1: the downgrade stands (got $rc)" '[[ $rc -eq 1 && "$probs" == *"owner item 1 (A)"* ]]'
}
v1m "a Markdown-escaped underscore in the current evidence (C6)" 'README.md' 'hooks/x\_y.sh lost it' hooks/x_y.sh
v1m "a Markdown-escaped hyphen (E4)" 'README.md' 'hooks/allow\-repo.sh lost it' hooks/allow-repo.sh
v1m "a Markdown-escaped underscore in the anchor's evidence (E6)" '`docs/other.md` and hooks/x\_y.sh' 'not convinced' hooks/x_y.sh
v1m "a zero-width space inside the name (E1)" 'README.md' $'hooks/fr\xe2\x80\x8bob.sh lost it' hooks/frob.sh
v1m "a soft hyphen inside the name (E2)" 'README.md' $'hooks/fr\xc2\xadob.sh lost it' hooks/frob.sh
v1m "an HTML character reference inside the name (E3)" 'README.md' 'hooks/fr&#111;b.sh lost it' hooks/frob.sh
# V1n (audit 01, R4 R10 R11): the anchor is a tracked file named whole — a tracked path that is
# only the front of a longer, untracked name anchors nothing; a sentence's full stop or a
# `:line` suffix after the name still does
v1m "an anchor naming only docs/other.md.bak (R4)" 'see docs/other.md.bak' 'not convinced' lib/b2.py
v1m "an anchor naming only docs/other.md/notes.txt (R10)" 'see docs/other.md/notes.txt' 'not convinced' lib/b2.py
v1m "an anchor naming only README.md.orig (R11)" 'see `README.md.orig`' 'not convinced' lib/b2.py
# V1o (audit 02, H1-H15): the fail set is everything that is not plain text, not a list of
# spellings — an HTML tag or comment, a code span closed mid-name, a combining mark, a
# blank-rendering letter
v1m "an HTML element inside the name (H1)" 'README.md' 'hooks/fr<wbr>ob.sh lost it' hooks/frob.sh
v1m "an HTML pair inside the name (H2)" 'README.md' 'hooks/fr<b>o</b>b.sh lost it' hooks/frob.sh
v1m "an HTML comment inside the name (H3)" 'README.md' 'hooks/fr<!-- -->ob.sh lost it' hooks/frob.sh
v1m "a code span closed mid-name (H4)" 'README.md' '`hooks/fr`ob.sh lost it' hooks/frob.sh
v1m "a combining grapheme joiner inside the name (H5)" 'README.md' $'hooks/fr\xcd\x8fob.sh lost it' hooks/frob.sh
v1m "a variation selector inside the name (H7)" 'README.md' $'hooks/fr\xef\xb8\x8fob.sh lost it' hooks/frob.sh
v1m "an HTML element in the anchor's evidence (H15)" '`docs/other.md`, hooks/fr<wbr>ob.sh' 'not convinced' hooks/frob.sh
v1m "a blank-rendering letter (Hangul filler) inside the name" 'README.md' $'hooks/fr\xe3\x85\xa4ob.sh lost it' hooks/frob.sh
v1m "a control character inside the name" 'README.md' $'hooks/fr\x7fob.sh lost it' hooks/frob.sh
# V1p (audit 02, N1-N16): the anchor is delimited on both sides — only whitespace, a closing
# bracket or quote, a sentence's punctuation or a `:line` may follow it, and only whitespace,
# or an opening bracket or quote may precede it (a path under any prefix is another file)
v1m "an anchor under an absolute prefix" 'see /tmp/x/README.md and /repo/docs/other.md' 'not convinced' lib/b2.py
v1m "an anchor naming only docs/other.md~ (N1)" 'see docs/other.md~' 'not convinced' lib/b2.py
v1m "an anchor naming only docs/other.md,v (N2)" 'see docs/other.md,v' 'not convinced' lib/b2.py
v1m "an anchor naming only old.README.md (N3)" 'see old.README.md' 'not convinced' lib/b2.py
v1m "an anchor naming only docs/other.md.~1~ (N4)" 'see docs/other.md.~1~' 'not convinced' lib/b2.py
v1m "an anchor naming only docs/other.md+old (N5)" 'see docs/other.md+old' 'not convinced' lib/b2.py
v1m "an anchor naming only docs/other.md%20x (N11)" 'see docs/other.md%20x' 'not convinced' lib/b2.py
v1m "an anchor with a combining mark after it (N13)" $'see docs/other.md\xcc\x81' 'not convinced' lib/b2.py
v1m "an anchor continued by an HTML element (N15)" 'see docs/other.md<b>x</b>' 'not convinced' lib/b2.py
v1m "an anchor continued after its code span (N16)" 'see `docs/other.md`x' 'not convinced' lib/b2.py
v1m "an anchor that is the tail of a longer path word" 'see xdocs/other.md' 'not convinced' lib/b2.py
v1m "an anchor continued by =, @ or #" 'see docs/other.md=x and README.md@old and b.py#x' 'not convinced' lib/b2.py
conf_row "$U/v1p-prev.md" 'see (docs/other.md), "README.md"; `hooks/a.py:12-14`, and b.py:3.' done
printf 'lib/b2.py\n' > "$U/v1p-changed.txt"
probs="$(cc "$U/flip.md" --round "$U/v1p-prev.md" "$U/v1p-changed.txt" 2>"$U/carry.err")"; rc=$?
check "V1p. anchors in brackets, quotes, a code span with a line range, a bare file name: carried (got $rc)" \
  '[[ $rc -eq 0 && -z "$probs" ]] && grep -q "^carried  owner item 1 (A)" "$U/carry.err"'
conf_row "$U/v1p-plain.md" $'the caf\xc3\xa9 rule \xe2\x80\x94 \xe2\x80\x9cdone\xe2\x80\x9d \xe2\x86\x92 see hooks/a.py' done
probs="$(cc "$U/flip.md" --round "$U/v1p-plain.md" "$U/changed-elsewhere.txt" 2>/dev/null)"; rc=$?
check "V1p. ordinary prose punctuation (an accented letter, a dash, curly quotes, an arrow) still carries (got $rc)" '[[ $rc -eq 0 ]]'
conf_row "$U/v1n-prev.md" 'the rule is in docs/other.md. See also README.md:12, and hooks/a.py.' done
printf 'lib/b2.py\n' > "$U/v1n-changed.txt"
probs="$(cc "$U/flip.md" --round "$U/v1n-prev.md" "$U/v1n-changed.txt" 2>"$U/carry.err")"; rc=$?
check "V1n. an anchor named before a full stop or a :line suffix still carries (got $rc)" \
  '[[ $rc -eq 0 && -z "$probs" ]] && grep -q "^carried  owner item 1 (A)" "$U/carry.err"'
# V1q (conformance-parser-hardening, item 4): evidence naming the feature directory's
# bookkeeping — which no change list carries — carries nothing, in any spelling a tail of the
# entry takes; a file of that name under another folder is another file
V1Q_REL="self/features/v1q"
printf '%s\n' "$V1Q_REL/NOTES.md" "$V1Q_REL/README.md" "$V1Q_REL/escalations/" "$V1Q_REL/gate-report*.txt" > "$U/v1q-bookkeeping.txt"
# v1q <previous evidence> — check-close with the bookkeeping list, nothing changed
v1q() {
  conf_row "$U/v1q-prev.md" "$1" done
  probs="$(cc "$U/flip.md" --bookkeeping "$U/v1q-bookkeeping.txt" --round "$U/v1q-prev.md" "$U/changed-elsewhere.txt" 2>"$U/carry.err")"; rc=$?
}
for v1q_evidence in "hooks/a.py and $V1Q_REL/NOTES.md:4" 'hooks/a.py, NOTES.md R9' "hooks/a.py and v1q/NOTES.md" \
                    'hooks/a.py; README.md' "hooks/a.py, $V1Q_REL/escalations/01-review-opus.md" 'hooks/a.py, gate-report-2.txt'; do
  v1q "$v1q_evidence"
  check "V1q. a done whose evidence names the feature's bookkeeping ('$v1q_evidence') carries nothing: the downgrade stands (got $rc)" \
    '[[ $rc -eq 1 && "$probs" == *"owner item 1 (A)"* ]]'
done
v1q 'hooks/a.py, hooks/README.md and docs/NOTES.md'
check "V1q. a file of a bookkeeping name under another folder is another file: carried (got $rc)" \
  '[[ $rc -eq 0 && -z "$probs" ]] && grep -q "^carried  owner item 1 (A)" "$U/carry.err"'
v1q "hooks/a.py and $V1Q_REL/NOTES.md:4"
probs="$(cc "$U/flip.md" --round "$U/v1q-prev.md" "$U/changed-elsewhere.txt" 2>/dev/null)"; rc=$?
check "V1q. ... and with no --bookkeeping list the same evidence carries, as before (got $rc)" '[[ $rc -eq 0 && -z "$probs" ]]'

# ── G1: the round budget through run-review.sh (conformance-carry-forward) ─────
# A brief whose Scope declares `Round budget: cap 1, extra 3`: round 1 is under the cap; a
# round past it runs only when everything since the previous round's commit is docs-only
# (README.md files, the BACKLOG) or a clean merge of the base, and only up to round 4.
BUDGET_SLUG="budget"
BUDGET_BRIEF="$TMP/budget-brief.md"
{ cat "$OWNER"; printf -- '- **Round budget:** cap 1, extra 3 docs-only or merge-only.\n'; } > "$BUDGET_BRIEF"
out="$(start "$BUDGET_SLUG" --owner-brief "$BUDGET_BRIEF")"; rc=$?
GWT="$AT/.worktrees/$BUDGET_SLUG"
GFEATURE="$GWT/self/features/$BUDGET_SLUG"
check "G1a. the start accepts a brief that declares a round budget (got $rc)" '[[ $rc -eq 0 && -d "$GFEATURE" ]]'
mkdir -p "$GWT/docs"
printf 'the work\n' > "$GWT/budget-work.txt"
printf '# 01 — review: %s\n\nJudge it.\n' "$BUDGET_SLUG" > "$GFEATURE/review/incomplete/$REVIEW_STEM.md"
gitq "$GWT" add -A
gitq "$GWT" commit -q -m "$BUDGET_SLUG: the work"
review_report "$ROWS_DONE" "None"
conformance_report "$ROWS_DONE" "None"
out="$(review "$GWT" "$BUDGET_SLUG")"; rc=$?
check "G1b. round 1 is under the cap: the pass runs and says nothing of the budget (got $rc)" \
  '[[ $rc -eq 0 ]] && ! grep -q "round budget" <<<"$out" && [[ -f "$GFEATURE/review/complete/$REVIEW_STEM.md" ]]'
budget_round() {  # budget_round <n> [VAR=value ...] — queue <n>-review-opus in the budget feature and run the pass
  local n stem plans
  n="$(printf '%02d' "$1")"
  stem="$n-review-opus"
  mkdir -p "$GFEATURE/review/incomplete"  # a `reset --hard` below takes the emptied directory with it
  printf '# %s — review: %s\n\nJudge it again.\n' "$n" "$BUDGET_SLUG" > "$GFEATURE/review/incomplete/$stem.md"
  plans="$(python3 -B "$GWT/analysis/manifest.py" --self "$BUDGET_SLUG" get plans 2>/dev/null | jq -r '.[]' | tr '\n' ' ')"
  python3 -B "$GWT/analysis/manifest.py" --self "$BUDGET_SLUG" set-plans $plans "$stem" >/dev/null
  : > "$ORDER_LOG"
  ( cd "$GWT" && HOME="$FAKE_HOME" CLAUDE_REPORT_OUT="$GWT/self/review-report.md" env "${@:2}" ./run-review.sh --self "$BUDGET_SLUG" 2>&1 )
}
ran() { [[ -s "$ORDER_LOG" ]]; }
# Round 2, first as code kept in the feature's own directory (round-integrity, item 3): a
# deliverable the conformance diff reads is no docs change, whatever folder it sits in
mkdir -p "$GFEATURE/prototype"
printf 'print("prototype")\n' > "$GFEATURE/prototype/x.py"
gitq "$GWT" add -A
gitq "$GWT" commit -q -m "$BUDGET_SLUG: a prototype in the feature folder"
out="$(budget_round 2)"; rc=$?
check "G1l. a rework past the cap changing only <feature>/prototype/x.py is refused like any code rework (got $rc)" \
  '[[ $rc -eq 1 ]] && ! ran && grep -q "refused.*round 2 is past the cap of 1" <<<"$out" && grep -qF "self/features/$BUDGET_SLUG/prototype/x.py" <<<"$out"'
gitq "$GWT" reset -q --hard HEAD~1
# Round 2: the feature's notes and its archived report, then two README lines, each a commit
printf '\nA note on the budget work.\n' >> "$GFEATURE/NOTES.md"
gitq "$GWT" add -A
gitq "$GWT" commit -q -m "$BUDGET_SLUG: a note"
printf '\nAn addendum.\n' >> "$GFEATURE/review-report.md"
gitq "$GWT" add -A
gitq "$GWT" commit -q -m "$BUDGET_SLUG: the archived report"
printf '# Docs\n\nThe budget work, documented.\n' > "$GWT/docs/README.md"
gitq "$GWT" add -A
gitq "$GWT" commit -q -m "$BUDGET_SLUG: the README lines conformance wanted"
out="$(budget_round 2)"; rc=$?
check "G1c. a docs-only rework past the cap (NOTES.md and review-report.md in the feature folder, a README.md) needs no owner approval when the brief allows one: round 2 runs, the budget line says why (got $rc)" \
  '[[ $rc -eq 0 ]] && ran && grep -q "round budget.*round 2 is past the cap of 1.*covered" <<<"$out" && [[ -f "$GFEATURE/review/complete/02-review-opus.md" ]]'
# Round 3: the base moved, merged in cleanly
printf 'moved on\n' > "$AT/base-moved.txt"
gitq "$AT" add -A
gitq "$AT" commit -q -m "base: moved on"
gitq "$AT" push -q origin main
gitq "$GWT" fetch -q origin
gitq "$GWT" merge -q --no-edit origin/main
out="$(budget_round 3)"; rc=$?
check "G1d. a merge-only rework past the cap is covered too: round 3 runs (got $rc)" \
  '[[ $rc -eq 0 ]] && ran && grep -q "round budget.*round 3 is past the cap of 1.*covered" <<<"$out"'
# Round 4, three ways that are not covered, then the owner's go-ahead
printf 'more work\n' >> "$GWT/budget-work.txt"
gitq "$GWT" add -A
gitq "$GWT" commit -q -m "$BUDGET_SLUG: a code rework"
before="$(git -C "$GWT" rev-parse HEAD)"
out="$(budget_round 4)"; rc=$?
check "G1e. a code rework past the cap is not covered: refused before anything runs, naming the path and the way on (got $rc)" \
  '[[ $rc -eq 1 ]] && ! ran && grep -q "refused.*round 4 is past the cap of 1" <<<"$out" && grep -qF "budget-work.txt" <<<"$out" && grep -qF "ROUND_OWNER_APPROVAL" <<<"$out" && [[ "$(git -C "$GWT" rev-parse HEAD)" == "$before" ]]'
# B14 (round-integrity, item 1): an empty hand-made `review round 3` after the code rework
# would make "the previous round" the forged commit and the rework since it nothing
gitq "$GWT" commit -q --allow-empty -m "$BUDGET_SLUG: review round 3"
forged="$(git -C "$GWT" rev-parse HEAD)"
out="$(budget_round 4)"; rc=$?
check "G1m. a forged empty previous-round commit after a code rework leaves the round uncovered: refused, naming it (got $rc)" \
  '[[ $rc -eq 1 ]] && ! ran && grep -q "refused.*round 4 is past the cap of 1" <<<"$out" && grep -qF "${forged:0:12}" <<<"$out" && grep -qF "recorded by no review pass" <<<"$out"'
gitq "$GWT" reset -q --hard HEAD~2
printf 'moved again\n' > "$AT/base-moved-again.txt"
gitq "$AT" add -A
gitq "$AT" commit -q -m "base: moved again"
gitq "$AT" push -q origin main
gitq "$GWT" fetch -q origin
gitq "$GWT" merge -q --no-commit --no-ff origin/main
printf 'slipped into the merge\n' >> "$GWT/budget-work.txt"
gitq "$GWT" add -A
gitq "$GWT" commit -q -m "Merge origin/main, and one more thing"
out="$(budget_round 4)"; rc=$?
check "G1f. a merge that carries a change of its own is no merge-only round: refused (got $rc)" \
  '[[ $rc -eq 1 ]] && ! ran && grep -q "refused.*round 4 is past the cap of 1" <<<"$out" && grep -qi "merge" <<<"$out"'
gitq "$GWT" reset -q --hard HEAD~1
printf '#!/usr/bin/env bash\necho changed\n' > "$GWT/docs/README.md"
chmod +x "$GWT/docs/README.md"
gitq "$GWT" add -A
gitq "$GWT" commit -q -m "$BUDGET_SLUG: a README that is a script"
out="$(budget_round 4)"; rc=$?
check "G1g. a README.md made executable is no docs change: refused (got $rc)" '[[ $rc -eq 1 ]] && ! ran && grep -qF "docs/README.md" <<<"$out"'
gitq "$GWT" reset -q --hard HEAD~1
printf 'uncommitted\n' >> "$GWT/budget-work.txt"
out="$(budget_round 4)"; rc=$?
check "G1h. an uncommitted code change is not covered either: refused (got $rc)" '[[ $rc -eq 1 ]] && ! ran && grep -qF "budget-work.txt" <<<"$out"'
gitq "$GWT" checkout -- budget-work.txt
printf 'more work\n' >> "$GWT/budget-work.txt"
gitq "$GWT" add -A
gitq "$GWT" commit -q -m "$BUDGET_SLUG: a code rework"
APPROVAL_WORDS="the owner, 2026-11-23: go on with round 4"
out="$(budget_round 4 ROUND_OWNER_APPROVAL="$APPROVAL_WORDS")"; rc=$?
check "G1i. the same round with the owner's go-ahead given runs, the words printed and stamped (got $rc)" \
  '[[ $rc -eq 0 ]] && ran && grep -qF "$APPROVAL_WORDS" <<<"$out" && [[ "$(jq -r "select(.event == \"round_past_cap\") | .approval" "$GFEATURE/timing.jsonl" | tail -1)" == "$APPROVAL_WORDS" ]]'
printf '\nOne more line.\n' >> "$GWT/docs/README.md"
gitq "$GWT" add -A
gitq "$GWT" commit -q -m "$BUDGET_SLUG: one more README line"
out="$(budget_round 5)"; rc=$?
check "G1j. past the cap and its extra rounds even a docs-only round is not covered: round 5 is refused (got $rc)" \
  '[[ $rc -eq 1 ]] && ! ran && grep -q "refused.*round 5 is past the cap of 1.*3 extra" <<<"$out"'
# A feature whose brief declares no budget is never asked: the conf feature above ran 14 rounds
check "G1k. a brief with no round budget is never refused or noted" '! grep -q "round budget" <<<"$(next_round 16)"'

# ── Z1: the conformance diff cap (self/features/conformance-diff-cap/) ─────────
# The cap as the real run-review.sh sets it, never restated here
DIFF_CAP="$(sed -n 's/^CONFORMANCE_DIFF_MAX_BYTES=//p' "$HERE/run-review.sh")"
check "Z1a. run-review.sh's cap ($DIFF_CAP bytes) holds a diff of at least $DIFF_FIT_BYTES bytes" \
  '[[ "$DIFF_CAP" =~ ^[0-9]+$ ]] && (( DIFF_CAP > DIFF_FIT_BYTES ))'
start "$CAP_SLUG" --owner-brief "$OWNER" >/dev/null
CWT="$AT/.worktrees/$CAP_SLUG"
CFEATURE="$CWT/self/features/$CAP_SLUG"
# cap_round <nn> — queue <nn>-review-opus for the cap feature and run the pass
cap_round() {
  local plans
  printf '# %s — review: %s\n\nJudge it.\n' "$1" "$CAP_SLUG" > "$CFEATURE/review/incomplete/$1-review-opus.md"
  plans="$(python3 -B "$CWT/analysis/manifest.py" --self "$CAP_SLUG" get plans 2>/dev/null | jq -r '.[] // empty' | tr '\n' ' ')"
  python3 -B "$CWT/analysis/manifest.py" --self "$CAP_SLUG" set-plans $plans "$1-review-opus" >/dev/null
  review "$CWT" "$CAP_SLUG"
}
# cap_work <bytes> — the feature's work: a file of about <bytes> bytes, its last line the tail marker
cap_work() {
  yes "$DIFF_FILLER_LINE" | head -c "$1" > "$CWT/$BIG_FILE"
  printf '\n%s\n' "$DIFF_TAIL_MARKER" >> "$CWT/$BIG_FILE"
  gitq "$CWT" add -A
  gitq "$CWT" commit -q -m "$CAP_SLUG: the work at $1 bytes"
}
cap_diff_bytes() { git -C "$CWT" diff "main...HEAD" -- . ":(exclude)self/features/$CAP_SLUG/" | wc -c | tr -d '[:space:]'; }
review_report "$ROWS_DONE" "None"
conformance_report "$ROWS_DONE" "None"
cap_work "$DIFF_FIT_BYTES"
under_bytes="$(cap_diff_bytes)"
out="$(cap_round 01)"; rc=$?
check "Z1b. a $under_bytes-byte diff, under the cap: the prompt carries it whole, with no truncation line (got $rc)" \
  '[[ $rc -eq 0 ]] && (( under_bytes >= DIFF_FIT_BYTES && under_bytes <= DIFF_CAP )) && grep -qxF "+$DIFF_TAIL_MARKER" "$CONF_STDIN_OUT" && ! grep -qF "$DIFF_CUT_LINE" "$CONF_STDIN_OUT"'
cap_work "$(( DIFF_CAP + DIFF_PAST_CAP_BYTES ))"
over_bytes="$(cap_diff_bytes)"
out="$(cap_round 02)"; rc=$?
check "Z1c. a $over_bytes-byte diff, past the cap: the prompt carries the truncation line naming the cap and the whole size, and not the diff's tail (got $rc)" \
  '[[ $rc -eq 0 ]] && (( over_bytes > DIFF_CAP )) && grep -qF "$DIFF_CUT_LINE $DIFF_CAP BYTES (it is $over_bytes bytes whole). The --stat above lists every changed file" "$CONF_STDIN_OUT" && ! grep -qF "$DIFF_TAIL_MARKER" "$CONF_STDIN_OUT"'
check "Z1d. ... the diff after that line is cut at the cap, and the --stat still names the file" \
  '[[ "$(sed -n "/$DIFF_CUT_LINE/,\$p" "$CONF_STDIN_OUT" | tail -n +2 | wc -c | tr -d "[:space:]")" -le $(( DIFF_CAP + 1 )) ]] && grep -qE "^ $BIG_FILE +\| +[0-9]+ " "$CONF_STDIN_OUT"'

# ── Z2: the vendored tree comes last in a consuming repo (review-runner-resume, item 4) ──
# A consuming repo with the runner vendored at agentTooling/. Its feature changes one file of its
# own and, as a large subtree pull does, a vendored file bigger than the whole cap. "agentTooling/"
# sorts before the feature's own file, so in path order the vendored change fills the cut.
CONSUMER="$TMP/consumer"
mkdir -p "$CONSUMER/agentTooling"
for f in run-review.sh plan-runner-lib.sh plan-runner-roots.sh stamp-timing.sh env-profile.sh conformance.py; do
  cp "$HERE/$f" "$CONSUMER/agentTooling/$f"
done
cp -R "$AT/analysis" "$AT/hooks" "$CONSUMER/agentTooling/"
git -C "$CONSUMER" init -q
gitq "$CONSUMER" symbolic-ref HEAD refs/heads/main
gitq "$CONSUMER" config user.email test@example.invalid
gitq "$CONSUMER" config user.name "brief conformance test"
gitq "$CONSUMER" add -A
gitq "$CONSUMER" commit -q -m "consumer: base"
OWN_FILE="own-work.txt"
OWN_MARKER="OWN-FEATURE-FILE-4711"
VENDORED_FILE="agentTooling/vendored-big.txt"
ORDER_NOTE="The vendored \`agentTooling/\` tree comes last in it"
PULL_SLUG="pull-agenttooling-pr7"
# A deliverable a feature keeps in its own directory (Z2e, Z3): the measurement-only feature
FINDINGS_FILE="FINDINGS.md"
FINDINGS_MARKER="MEASURED-FINDINGS-4711"
# consumer_round <slug> [<findings>] — a branch off main carrying the feature, its own file and
# the vendored change (and, given <findings>, a FINDINGS.md holding it in the feature's
# directory), and one review pass over it; the conformance prompt lands in $CONF_STDIN_OUT
consumer_round() {
  local feature="$CONSUMER/plans/features/$1"
  gitq "$CONSUMER" checkout -q -b "$1" main
  mkdir -p "$feature/review/incomplete"
  printf '# %s\n\n```json\n{"slug": "%s", "base": "main", "branches": ["%s"], "plans": ["%s"]}\n```\n' \
    "$1" "$1" "$1" "$REVIEW_STEM" > "$feature/README.md"
  cp "$OWNER" "$feature/$OWNER_BRIEF_FILE"
  printf '# 01 — review: %s\n\nJudge it.\n' "$1" > "$feature/review/incomplete/$REVIEW_STEM.md"
  if [[ -n "${2:-}" ]]; then printf '%s\n' "$2" > "$feature/$FINDINGS_FILE"; fi
  printf '%s\n' "$OWN_MARKER" > "$CONSUMER/$OWN_FILE"
  yes "$DIFF_FILLER_LINE" | head -c "$(( DIFF_CAP + DIFF_PAST_CAP_BYTES ))" > "$CONSUMER/$VENDORED_FILE"
  gitq "$CONSUMER" add -A
  gitq "$CONSUMER" commit -q -m "$1: the work"
  ( cd "$CONSUMER" && HOME="$FAKE_HOME" CLAUDE_REPORT_OUT="$CONSUMER/plans/review-report.md" agentTooling/run-review.sh "$1" 2>&1 )
}
# first_diff_after_cut — the first file the cut diff carries
first_diff_after_cut() { sed -n "/$DIFF_CUT_LINE/,\$p" "$CONF_STDIN_OUT" | grep -m1 '^diff --git'; }
out="$(consumer_round own-first)"; rc=$?
check "Z2a. a consumer feature whose vendored change is past the cap: the feature's own file is inside the cut, first (got $rc)" \
  '[[ $rc -eq 0 ]] && grep -qxF "+$OWN_MARKER" "$CONF_STDIN_OUT" && [[ "$(first_diff_after_cut)" == "diff --git a/$OWN_FILE b/$OWN_FILE" ]]'
check "Z2b. ... the prompt says the vendored tree comes last, the truncation line still states the cap and the whole size, and the --stat lists both files" \
  'grep -qF "$ORDER_NOTE" "$CONF_STDIN_OUT" && grep -qF "$DIFF_CUT_LINE $DIFF_CAP BYTES (it is" "$CONF_STDIN_OUT" && grep -qE "^ $OWN_FILE +\|" "$CONF_STDIN_OUT" && grep -qE "^ $VENDORED_FILE +\|" "$CONF_STDIN_OUT"'
check "Z2c. ... and the diff after the line is still cut at the cap" \
  '[[ "$(sed -n "/$DIFF_CUT_LINE/,\$p" "$CONF_STDIN_OUT" | tail -n +2 | wc -c | tr -d "[:space:]")" -le $(( DIFF_CAP + 1 )) ]]'
out="$(consumer_round "$PULL_SLUG")"; rc=$?
expected_cut="$(git -C "$CONSUMER" diff "main...HEAD" -- . ":(exclude)plans/features/$PULL_SLUG/" | head -c "$DIFF_CAP")"
check "Z2d. a pull feature ($PULL_SLUG): the diff is unchanged — path order, the vendored tree first, no order note (got $rc)" \
  '[[ $rc -eq 0 ]] && [[ "$(first_diff_after_cut)" == "diff --git a/$VENDORED_FILE b/$VENDORED_FILE" ]] && ! grep -qF "$ORDER_NOTE" "$CONF_STDIN_OUT" && ! grep -qxF "+$OWN_MARKER" "$CONF_STDIN_OUT" && [[ "$(cat "$CONF_STDIN_OUT")" == *"$expected_cut" ]]'
# The same consumer feature keeping a FINDINGS.md in its own directory: a file of the feature's
# own, so it comes before the vendored tree, inside the one cap, and the --stat lists it; the
# manifest, the owner brief and the review brief beside it stay out
FINDINGS_SLUG="own-findings"
out="$(consumer_round "$FINDINGS_SLUG" "$FINDINGS_MARKER")"; rc=$?
cut_diff_files="$(sed -n "/$DIFF_CUT_LINE/,\$p" "$CONF_STDIN_OUT" | grep '^diff --git' | head -n 3 | tr '\n' '|')"
check "Z2e. a consumer feature's FINDINGS.md in its own directory comes before the vendored tree, inside the cut, and the --stat lists it; its bookkeeping stays out (got $rc)" \
  '[[ $rc -eq 0 ]] && [[ "$cut_diff_files" == "diff --git a/$OWN_FILE b/$OWN_FILE|diff --git a/plans/features/$FINDINGS_SLUG/$FINDINGS_FILE b/plans/features/$FINDINGS_SLUG/$FINDINGS_FILE|diff --git a/$VENDORED_FILE b/$VENDORED_FILE|" ]] && grep >/dev/null -xF "+$FINDINGS_MARKER" "$CONF_STDIN_OUT" && grep >/dev/null -E "^ plans/features/$FINDINGS_SLUG/$FINDINGS_FILE +\|" "$CONF_STDIN_OUT" && ! grep >/dev/null -E "^diff --git a/plans/features/$FINDINGS_SLUG/(README.md|$OWNER_BRIEF_FILE|review/)" "$CONF_STDIN_OUT"'

# ── Z3: a deliverable in the feature's own directory reaches the check (conformance-feature-deliverables) ──
# A measurement-only feature: its one deliverable is FINDINGS.md in its own directory, beside
# the lifecycle's bookkeeping, every piece of which carries a marker the check must never see.
FIND_SLUG="findings-only"
FWT="$AT/.worktrees/$FIND_SLUG"
FIND_REL="self/features/$FIND_SLUG"
BOOKKEEPING_MARKER="LIFECYCLE-BOOKKEEPING-4711"
BOOKKEEPING_PLANTS="NOTES.md CHECKPOINT.md escalations/00-review-opus.md interactive/01-by-hand.md gate-report.txt"
ROWS_FINDINGS_DONE="| 1 | $FIND_REL/$FINDINGS_FILE:3 | done |"$'\n'"| 2 | $FIND_REL/$FINDINGS_FILE:3 | done |"
ROWS_FINDINGS_FLIP="| 1 | $FIND_REL/$FINDINGS_FILE:4 measures less | partial |"$'\n'"| 2 | $FIND_REL/$FINDINGS_FILE:3 | done |"
# find_round <nn> — queue <nn>-review-opus for the findings feature (its brief carrying the
# bookkeeping marker) and run the pass
find_round() {
  local plans
  printf '# %s — review: %s\n\nJudge it. %s\n' "$1" "$FIND_SLUG" "$BOOKKEEPING_MARKER" > "$FWT/$FIND_REL/review/incomplete/$1-review-opus.md"
  plans="$(python3 -B "$FWT/analysis/manifest.py" --self "$FIND_SLUG" get plans 2>/dev/null | jq -r '.[] // empty' | tr '\n' ' ')"
  python3 -B "$FWT/analysis/manifest.py" --self "$FIND_SLUG" set-plans $plans "$1-review-opus" >/dev/null
  review "$FWT" "$FIND_SLUG"
}
# prompt_dir_files <dir> — the files under <dir> the conformance prompt's diff carries, one line
prompt_dir_files() { grep -oE "^diff --git a/$1/[^ ]+" "$CONF_STDIN_OUT" | sed 's|^diff --git a/||' | sort -u | tr '\n' ' '; }
start "$FIND_SLUG" --owner-brief "$OWNER" >/dev/null
printf '# Findings\n\n%s\n' "$FINDINGS_MARKER" > "$FWT/$FIND_REL/$FINDINGS_FILE"
for plant in $BOOKKEEPING_PLANTS; do
  mkdir -p "$(dirname "$FWT/$FIND_REL/$plant")"
  printf '%s\n' "$BOOKKEEPING_MARKER" > "$FWT/$FIND_REL/$plant"
done
gitq "$FWT" add -A
gitq "$FWT" commit -q -m "$FIND_SLUG: the findings"
review_report "$ROWS_FINDINGS_DONE" "None"
conformance_report "$ROWS_FINDINGS_DONE" "None"
out="$(find_round 01)"; rc=$?
check "Z3a. a feature whose only change is FINDINGS.md in its own directory: the diff carries it, the --stat lists it as the one file changed (got $rc)" \
  '[[ $rc -eq 0 ]] && grep >/dev/null -xF "+$FINDINGS_MARKER" "$CONF_STDIN_OUT" && grep >/dev/null -E "^ $FIND_REL/$FINDINGS_FILE +\|" "$CONF_STDIN_OUT" && grep >/dev/null -E "^ 1 file changed" "$CONF_STDIN_OUT"'
check "Z3b. ... and none of its bookkeeping ($BOOKKEEPING_PLANTS, the manifest, the owner brief, the review brief) is in the diff" \
  '[[ "$(prompt_dir_files "$FIND_REL")" == "$FIND_REL/$FINDINGS_FILE " ]] && ! grep >/dev/null -F "$BOOKKEEPING_MARKER" "$CONF_STDIN_OUT"'
# Round 2, after round 1 committed its reports, stamps, streams and manifest: the findings grow
# a line, and the check, flipping item 1 on it, sees only that file — never its own answer
printf 'one more measurement\n' >> "$FWT/$FIND_REL/$FINDINGS_FILE"
gitq "$FWT" add -A
gitq "$FWT" commit -q -m "$FIND_SLUG: more findings"
review_report "$ROWS_FINDINGS_DONE" "None"
conformance_report "$ROWS_FINDINGS_FLIP" "None"
out="$(find_round 02)"; rc=$?
check "Z3c. round 2: the diff still names FINDINGS.md alone — no earlier conformance or review report, plan, stream, stamp or manifest (got $rc)" \
  '[[ $rc -eq 0 ]] && [[ "$(prompt_dir_files "$FIND_REL")" == "$FIND_REL/$FINDINGS_FILE " ]] && grep >/dev/null -E "^ 1 file changed" "$CONF_STDIN_OUT" && grep >/dev/null -xF "+one more measurement" "$CONF_STDIN_OUT" && ! grep >/dev/null -F "$BOOKKEEPING_MARKER" "$CONF_STDIN_OUT"'
: > "$GH_ARGV_LOG"
out="$(close_it "$FWT" "$FIND_SLUG")"; rc=$?
check "Z3d. the close does not carry item 1 past a change to the FINDINGS.md its round-1 done cited: refused naming it (got $rc)" \
  '[[ $rc -eq 1 ]] && grep >/dev/null "owner item 1 (Add the frobnicate command): review says done, conformance says partial" <<<"$out" && ! grep >/dev/null "carried  owner item" <<<"$out" && [[ ! -s "$GH_ARGV_LOG" ]]'
# Z3g (conformance-parser-hardening, item 4): round 3's done cites the feature's own NOTES.md,
# bookkeeping no change list carries; NOTES.md is rewritten and round 4 flips the item. The
# close must not carry it: NOTES.md anchors nothing and naming it carries nothing.
ROWS_NOTES_DONE="| 1 | $FIND_REL/NOTES.md:1 records the measurement | done |"$'\n'"| 2 | $FIND_REL/$FINDINGS_FILE:3 | done |"
ROWS_NOTES_FLIP="| 1 | not convinced the measurement is recorded | partial |"$'\n'"| 2 | $FIND_REL/$FINDINGS_FILE:3 | done |"
review_report "$ROWS_FINDINGS_DONE" "None"
conformance_report "$ROWS_NOTES_DONE" "None"
out="$(find_round 03)"
printf 'the measurement, rewritten\n' > "$FWT/$FIND_REL/NOTES.md"
gitq "$FWT" add -A
gitq "$FWT" commit -q -m "$FIND_SLUG: notes rewritten"
conformance_report "$ROWS_NOTES_FLIP" "None"
out="$(find_round 04)"
: > "$GH_ARGV_LOG"
out="$(close_it "$FWT" "$FIND_SLUG")"; rc=$?
check "Z3g. a round-3 done citing the feature's own NOTES.md, the file changed since: the close refuses on the item, no carry (got $rc)" \
  '[[ $rc -eq 1 ]] && grep >/dev/null "owner item 1 (Add the frobnicate command): review says done, conformance says partial" <<<"$out" && ! grep >/dev/null "carried  owner item" <<<"$out" && [[ ! -s "$GH_ARGV_LOG" ]]'
conformance_report "$ROWS_FINDINGS_DONE" "None"
out="$(find_round 05)"
out="$(close_it "$FWT" "$FIND_SLUG")"; rc=$?
check "Z3e. ... and with both items marked done on FINDINGS.md the close accepts the round and opens the PR (the fixture's capture, with no transcripts, is not judged)" \
  'grep >/dev/null "^  conform " <<<"$out" && grep >/dev/null "^  pr  " <<<"$out"'
# An ordinary code feature — its directory holding only bookkeeping: NOTES.md, review briefs,
# reports, stamps — gets the diff and the --stat it got when the whole directory was left out
code_head="$(git -C "$WT" rev-parse HEAD)"
expected_stat="$(git -C "$WT" diff --stat "main...$code_head" -- . ":(exclude)$FEATURE_REL/")"
expected_diff="$(git -C "$WT" diff "main...$code_head" -- . ":(exclude)$FEATURE_REL/")"
out="$(next_round 16)"; rc=$?
check "Z3f. an ordinary code feature's conformance --stat and diff are byte for byte what the whole-directory exclude gave (got $rc)" \
  '[[ -n "$expected_diff" ]] && [[ "$(cat "$CONF_STDIN_OUT")" == *"$expected_stat"* ]] && [[ "$(cat "$CONF_STDIN_OUT")" == *"$expected_diff" ]] && [[ -z "$(prompt_dir_files "$FEATURE_REL")" ]]'

# ── Y1 / Y2: a pass that died after its conformance check (review-runner-resume, items 6, 2) ──
# The stub review stops on the usage limit under REVIEW_LIMIT, as humanNetworkMap's item-dates
# runner did: the check in review/complete/, the review left in review/inprogress/.
# resume_feature <slug> — a started feature with its work and its 01 review brief
resume_feature() {
  start "$1" --owner-brief "$OWNER" >/dev/null
  printf 'resume work\n' > "$AT/.worktrees/$1/resume.txt"
  printf '# 01 — review: %s\n\nJudge it.\n' "$1" > "$AT/.worktrees/$1/self/features/$1/review/incomplete/$REVIEW_STEM.md"
  gitq "$AT/.worktrees/$1" add -A
  gitq "$AT/.worktrees/$1" commit -q -m "$1: the work"
}
in_queue() { [[ -f "$AT/.worktrees/$1/self/features/$1/review/$2/$3.md" ]]; }
stem_listed_once() { [[ "$(python3 -B "$AT/.worktrees/$1/analysis/manifest.py" --self "$1" get plans 2>/dev/null | jq -r '.[]' | grep -cx "$2")" == 1 ]]; }
report_orphans() { ( cd "$AT/.worktrees/$1" && python3 -B analysis/report.py --self "$1" 2>&1 ) | grep -F "EXCLUDED from this roll-up"; }
review_report "$ROWS_DONE" "None"
conformance_report "$ROWS_DONE" "None"
RESUME_SLUG="resume"
RWT="$AT/.worktrees/$RESUME_SLUG"
resume_feature "$RESUME_SLUG"
: > "$ORDER_LOG"
out="$(REVIEW_LIMIT=1 review "$RWT" "$RESUME_SLUG")"; rc=$?
check "Y1a. the runner stops on the usage limit after the check: check complete, review left in inprogress/ (got $rc)" \
  '[[ $rc -eq 1 ]] && in_queue "$RESUME_SLUG" complete "$CONFORMANCE_STEM" && in_queue "$RESUME_SLUG" inprogress "$REVIEW_STEM" && [[ "$(tr "\n" " " < "$ORDER_LOG")" == "conformance review " ]]'
: > "$ORDER_LOG"
out="$(review "$RWT" "$RESUME_SLUG")"; rc=$?
check "Y1b. re-run plain: nothing refused, no hand move — the finished check is reused and only the review runs (got $rc)" \
  '[[ $rc -eq 0 ]] && ! grep -q refused <<<"$out" && [[ "$(tr "\n" " " < "$ORDER_LOG")" == "review " ]] && in_queue "$RESUME_SLUG" complete "$REVIEW_STEM"'
check "Y1c. ... conformance-report.md is the check's own answer, committed by round 1, and the tree is clean" \
  'diff -q <(printf "%s\n" "$(cat "$CONF_SRC")") "$RWT/self/features/$RESUME_SLUG/$CONFORMANCE_REPORT_FILE" >/dev/null && [[ "$(git -C "$RWT" log -1 --format=%s -- "self/features/$RESUME_SLUG/$CONFORMANCE_REPORT_FILE")" == "$RESUME_SLUG: review round 1" ]] && [[ -z "$(git -C "$RWT" status --porcelain)" ]]'
check "Y1d. (item 2) every stem under review/complete/ is in plans[] once, and report.py excludes none" \
  'stem_listed_once "$RESUME_SLUG" "$CONFORMANCE_STEM" && stem_listed_once "$RESUME_SLUG" "$REVIEW_STEM" && [[ -z "$(report_orphans "$RESUME_SLUG")" ]]'
out="$(close_it "$RWT" "$RESUME_SLUG")"; rc=$?
check "Y1e. the close accepts the resumed round: the conformance check agrees and the PR opens (the fixture's capture, with no transcripts, is not judged)" \
  'grep -q "^  conform " <<<"$out" && grep -q "^  pr  " <<<"$out"'
# The same death, then a commit before the re-run: the check judged another head, so it runs again.
MOVED_SLUG="resume-moved"
MWT="$AT/.worktrees/$MOVED_SLUG"
resume_feature "$MOVED_SLUG"
out="$(REVIEW_LIMIT=1 review "$MWT" "$MOVED_SLUG")"
printf 'more work\n' >> "$MWT/resume.txt"
gitq "$MWT" add -A
gitq "$MWT" commit -q -m "$MOVED_SLUG: more work"
: > "$ORDER_LOG"
out="$(review "$MWT" "$MOVED_SLUG")"; rc=$?
check "Y2a. a head that moved since the finished check re-runs it, before the review (got $rc)" \
  '[[ $rc -eq 0 ]] && [[ "$(tr "\n" " " < "$ORDER_LOG")" == "conformance review " ]] && grep -qF "re-queued as self/features/$MOVED_SLUG/review/inprogress/$CONFORMANCE_STEM.md" <<<"$out"'
check "Y2b. ... its report is committed by the round, both stems are in plans[] once, and report.py excludes none" \
  '[[ "$(git -C "$MWT" log -1 --format=%s -- "self/features/$MOVED_SLUG/$CONFORMANCE_REPORT_FILE")" == "$MOVED_SLUG: review round 1" ]] && stem_listed_once "$MOVED_SLUG" "$CONFORMANCE_STEM" && stem_listed_once "$MOVED_SLUG" "$REVIEW_STEM" && [[ -z "$(report_orphans "$MOVED_SLUG")" ]]'

echo ""
if (( fails )); then
  echo "brief-conformance: $fails check(s) FAILED"
  exit 1
fi
echo "brief-conformance: all checks passed"
