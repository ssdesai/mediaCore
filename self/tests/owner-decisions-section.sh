#!/usr/bin/env bash
set -uo pipefail

# Self-test for the "Needs your decision" section
# (self/features/owner-decisions-section/; LIFECYCLE.md → "The owner's brief and the
# conformance check" and "6. Close"). Run by self/gate.sh, or by hand:
# bash self/tests/owner-decisions-section.sh
#
# The PR body carries, after the acceptance table, a `## Needs your decision` section the
# harness composes — never copied from a report — and that section alone decides whether the
# PR is titled `[deviations]` and whether the close withholds the merge request. Three kinds
# of line stand in it: `audit finding` (the audit's findings open at its round cap),
# `ruling` (each rulings.md row) and `reviewer: decide` (a line of the review's deviations
# section the reviewer classed `[decide]`, or did not class). `[note]` lines and the
# conformance check's out-of-scope files are notes, in `## Deviations from the brief` below.
#
# The fixture is held-pr-no-merge-request.sh's: a throwaway agentTooling checkout whose
# `self/pr.sh` is templates/plans/pr.sh (the copy that asks for the merge under
# PR_AUTO_MERGE), a stub `gh` that logs every call that is not `gh api` (a merge request is
# a line in $GH_CALL_LOG) and keeps the title and body of the PR it was sent, and a stub
# `claude` answering the conformance check (`--tools ""`, prompt kept in $CONF_STDIN_OUT),
# the security audit and the review (prompt kept in $REVIEW_PROMPT_OUT). Every close runs
# with PR_AUTO_MERGE=1. No model, no network.
#
# Asserts:
#   U1. pr-body always writes the section, once, after the acceptance table and before the
#       deviations notes; it reads `None` with nothing to decide, and with only `[note]`
#       lines and out-of-scope files, which stay in the notes;
#   U2. a `[decide]` line, an untagged line, a line with an unknown tag, a `None …` sentence
#       and a `[decide]` nested under a `[note]` are each a `reviewer: decide` line, and
#       mark and hold, as does a section with nothing under its heading and a `[decide]`
#       line straight after a `[note]` line with no bullets; a `[note]` beside them does not
#       enter the section;
#   U3. a missing deviations section holds beside an acceptance table and under an owner
#       brief, and not otherwise;
#   U4. a ruling alone: one `ruling` line with the conformance check's actual answer, the
#       review's own answer and the provenance labelled self-reported, all before the
#       free-text cells; marked and held (`ruled items`);
#   U5. the audit's open findings alone: one `audit finding` line per finding, marked and
#       held (`open audit findings`), with or without an acceptance table;
#   U6. nothing the section renders can hide it or what follows: a ruling whose Reason is
#       `docs are enough <!--` — and the same in the other cells, the provenance, the
#       conformance result, a finding, a `[decide]` line and the acceptance table above —
#       leaves no raw `<!--` in or above the section, and every later section is there;
#   U7. a report cannot write the section itself: its own `## Needs your decision` reading
#       `None` suppresses nothing and is no longer a section of that name in the body;
#   U8. the out-of-scope notes drop the repo's BACKLOG file ($BACKLOG_ENV), in the body and
#       in `summary`'s count;
#   U9. one decision: over every case, `hold` prints `none` exactly when `deviations` of
#       the composed body prints `none`;
#   U10. every line of every deviations section is classed on its own (the security audit's
#       inputs, escalations/01-audit-opus.md): a `[decide]` line under a `[note]` — indented
#       (C8, C9, C42, C44), in a fenced block (C11), behind a `>` (C20), after a rule (C48),
#       in a second deviations section (C50), behind a first one reading `None` — and an
#       untagged line under a `[note]`, a wrapped note's second line included (C12), each
#       hold and stand in the section; a section whose every line opens `[note]` in any
#       shape still reads `None`; C4, C14–C16, C19, C47 stay unheld; `- None` holds;
#   U11. (conformance-parser-hardening, item 1) a fence is one CommonMark reads: a pseudo-fence
#       four spaces in around a [decide] deviations section, a None section after it, holds;
#       a well-formed fence, one a run of the other character, a shorter run or a run with
#       text after it does not close, still hides one; an inline backtick run opens none;
#   U12. (conformance-parser-hardening, item 2) the acceptance section is its table rows
#       alone: a look-alike decisions heading written in it (indented, setext, <h2>) never
#       reaches the body above the section, an <h2> in a cell is escaped, a code span's `<`
#       is not; a `<!--` in the deviations notes, the verdict or a later section hides
#       nothing; an ordinary acceptance section is unchanged;
#   M1. a close whose only non-empty input is a `[note]` line (and out-of-scope files, the
#       BACKLOG among them): the PR is unmarked, exactly one merge request is sent, the
#       section reads `None`, the note is below it and the BACKLOG file is not listed;
#   M2. a `[decide]` line: marked, no merge request, one `skip` line, the line in the
#       section; M3. an untagged line: the same;
#   M4. a ruling alone, its Reason `docs are enough <!--`: marked and held, the section's
#       `ruling` line carries `partial`, the review's `done` and the commit, and the body
#       the forge received holds no raw `<!--` and every later section;
#   M5. the audit round cap alone: marked and held, the finding in the section;
#   P1. the prompts: the review is asked to open each deviation line `[decide]` or `[note]`,
#       told what `[decide]` means and what the section is not for; the conformance check is
#       told not to list the BACKLOG file; neither is told a ruling means "do not judge";
#   D1. the docs: LIFECYCLE.md, ORCHESTRATION.md (→ Rules) and README.md name the section
#       and its rule; self/BACKLOG.md no longer carries the entry this closes; pr.sh is
#       at template-version 8 or past it (this feature needed no edit to it).

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/owner-decisions-section.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
TMP="$(cd "$TMP" && pwd -P)"
export RATES_LIVE_LOOKUP=off  # pricing.py never fetches LiteLLM here (self/tests/README.md)
export RATES_CHECK_SOURCE="$HERE/self/tests/fixtures/pricing/litellm-sample.json"
export AGENTTOOLING_PROFILE=local
BACKLOG_ENV="CONFORMANCE_BACKLOG_PATH"
unset CLAUDE_CODE_REMOTE CLAUDE_CODE_SESSION_ID GATE_RESUME PR_AUTO_MERGE OWNER_RULINGS OWNER_RULINGS_PROVENANCE AUDIT_OPEN_FINDINGS "$BACKLOG_ENV"

# The fixture
FORGE_URL="https://github.com/decisions-owner/agentTooling.git"
RULINGS_FILE="rulings.md"
REVIEW_STEM="01-review-opus"
ACCEPTANCE_HEAD="## Acceptance"
DECISIONS_HEAD="## Needs your decision"
DEVIATIONS_HEAD="## Deviations from the brief"
VERDICT_HEAD="## Review verdict"
DECISIONS_NONE="None"
MARK_PREFIX="[deviations] "
SESSION_MODEL="claude-sonnet-5"
AUTHOR_NAME="owner decisions test"
BACKLOG_PATH="self/BACKLOG.md"
STRAY_FILE="stray-extra.txt"
# The three kinds of line, as the section tags them
KIND_AUDIT='**audit finding**'
KIND_RULING='**ruling**'
KIND_REVIEWER='**reviewer: decide**'
# What the reviewer wrote
NOTE_TEXT="NOTE-TEXT-A-TEST-ID-WAS-RENAMED"
DECIDE_TEXT="DECIDE-TEXT-THE-FLAG-IS-SPELLED-DIFFERENTLY"
UNTAGGED_TEXT="UNTAGGED-TEXT-THE-COMMAND-PRINTS-TWO-LINES"
# The ruling (owner item 5's own example), and what must never reach the body raw
COMMENT_OPEN='<!--'
COMMENT_ESCAPED='&lt;!--'
RULING_REASON="docs are enough $COMMENT_OPEN"
RULING_REASON_ESCAPED="docs are enough $COMMENT_ESCAPED"
RULING_TEXT="accepted as it stands"
RULED_BY="the owner, relayed by the coordinator"
UNIT_PROVENANCE="commit abc1234 'unit: rulings' by A Person <a@example.invalid>, Claude-Session: https://claude.ai/code/session_unit"
SELF_REPORTED="self-reported"
# The feature slugs, one per producer
NOTED_SLUG="noted"
DECIDED_SLUG="decided"
UNTAGGED_SLUG="untagged"
RULED_SLUG="ruled"
CAPPED_SLUG="capped"
# The audit (M5): a path whose change owes one, the stub's verdict word, and the findings
# table an escalated audit writes (the round is appended by the caller: run-review.sh reads
# an audit report its pass left byte for byte unchanged as no verdict at all)
AUDIT_PATH="hooks/policy.py"
AUDIT_ESCALATED="escalated"
FINDING_INPUT="FINDING-INPUT-GIT-REPLACE-OF-THE-JUDGED-COMMIT"
AUDIT_FINDINGS_ROWS=$'| class | input | head | base | evidence |\n|---|---|---|---|---|\n| blocking | '"$FINDING_INPUT"$' | allow | deny | ran on the head and the base, round'
# What the close says, and what a merge request looks like in the stub gh's call log
MERGE_CALL_RE='^pr merge .*--auto'
HOLD_LINE_RE="^  skip .*waits for the owner.s decision"
REASON_DEVIATIONS="the review's deviations"
REASON_RULED="ruled items"
REASON_AUDIT="open audit findings"
HOLD_NONE="none"
MARK_NON_EMPTY="non-empty"
# The pr.sh version that composes the body through conformance.py, the section included;
# this feature needed no edit to it, and later versions (9: self/features/pr-sh-v9) keep it
PR_TEMPLATE_MIN_VERSION=8
PR_VERSION_LINE_RE='s/^# template-version:[[:space:]]*\([0-9][0-9]*\).*/\1/p'

fails=0
LAST_OUT=""
ok()   { echo "  ok    $1"; }
fail() { echo "  FAIL  $1"; fails=$((fails + 1)); if [[ -n "$LAST_OUT" ]]; then printf '%s\n' "$LAST_OUT" | tail -n 25 | sed 's/^/        | /'; fi; }
check() { LAST_OUT="${out:-}"; if eval "$2"; then ok "$1"; else fail "$1"; fi; }
out=""
gitq() { git -C "$1" "${@:2}" >/dev/null 2>&1; }

echo "owner-decisions-section"

# ── U: conformance.py alone ────────────────────────────────────────────────────
CP="$HERE/conformance.py"
U="$TMP/unit"; mkdir -p "$U"
rows() { printf '| Item | Evidence | Result |\n|---|---|---|\n%s\n' "$1"; }
DONE_ROWS=$'| 1 | a:1 | done |\n| 2 | b:1 | done |'
PARTIAL_ROWS=$'| 1 | a:1 | done |\n| 2 | no test | partial |'
# rev <file> <deviations text> — a clean report with an acceptance table and that section
rev() { printf 'Verdict: clean\n\nNo findings.\n\n%s\n\n%s\n\n%s\n\n%s\n\n## Notes\n\nA note of the review.\n' "$ACCEPTANCE_HEAD" "$(rows "$DONE_ROWS")" "$DEVIATIONS_HEAD" "$2" > "$U/$1"; }
rev rev-none.md "None"
rev rev-note.md "- [note] $NOTE_TEXT"
rev rev-decide.md "- [decide] $DECIDE_TEXT"$'\n'"- [note] $NOTE_TEXT"
rev rev-untagged.md "- $UNTAGGED_TEXT"
rev rev-unknown-tag.md "- [info] $UNTAGGED_TEXT"
rev rev-none-sentence.md "None in this round. $UNTAGGED_TEXT"
rev rev-nested.md "- [note] $NOTE_TEXT"$'\n'"    - [decide] $DECIDE_TEXT"
rev rev-wrapped-note.md "- [note] $NOTE_TEXT"$'\n'"  wraps onto a second line"$'\n'"- **[note]** another note"
rev rev-own-section.md "- [decide] $DECIDE_TEXT"$'\n\n'"$DECISIONS_HEAD"$'\n\n'"$DECISIONS_NONE"
rev rev-comment.md "- [decide] $DECIDE_TEXT $COMMENT_OPEN"
printf 'Verdict: clean\n\n%s\n\n%s\n' "$ACCEPTANCE_HEAD" "$(rows "$DONE_ROWS")" > "$U/rev-missing.md"
printf 'Verdict: clean\n\n%s\n\n%s\n\n%s\n\nNone\n' "$ACCEPTANCE_HEAD" "$(rows $'| 1 | a:1 '"$COMMENT_OPEN"$' | done |\n| 2 | b:1 | done |')" "$DEVIATIONS_HEAD" > "$U/rev-acceptance-comment.md"
printf 'Verdict: clean\n\nNo findings.\n' > "$U/rev-plain.md"
printf 'Verdict: clean\n\nNo findings.\n\n%s\n\n- [note] %s\n' "$DEVIATIONS_HEAD" "$NOTE_TEXT" > "$U/rev-plain-note.md"
printf 'Verdict: clean\n\nNo findings.\n\n%s\n\n- %s\n' "$DEVIATIONS_HEAD" "$UNTAGGED_TEXT" > "$U/rev-plain-untagged.md"
conf() { printf '## Conformance\n\n%s\n\n## Out of scope\n\n%s\n' "$(rows "$2")" "$3" > "$U/$1"; }
conf conf-ok.md "$DONE_ROWS" "None"
conf conf-partial.md "$PARTIAL_ROWS" "None"
conf conf-stray.md "$DONE_ROWS" "- $STRAY_FILE — tied to no item"$'\n'"- \`$BACKLOG_PATH\` — tied to no item"
conf conf-backlog-only.md "$DONE_ROWS" "- $BACKLOG_PATH — tied to no item"
conf conf-comment.md $'| 1 | a:1 | done |\n| 2 | b:1 | '"$COMMENT_OPEN"' |' "None"
rulings() { printf '# Owner rulings\n\n## Rulings\n\n| Item | Ruling | Reason | Ruled by |\n|---|---|---|---|\n| 2 | %s | %s | %s |\n' "$2" "$3" "$4" > "$U/$1"; }
rulings rulings.md "$RULING_TEXT" "$RULING_REASON" "$RULED_BY"
rulings rulings-all-cells.md "$RULING_TEXT $COMMENT_OPEN" "<details> $COMMENT_OPEN" "$RULED_BY $COMMENT_OPEN"
printf '%s 2 |\n' "$AUDIT_FINDINGS_ROWS" > "$U/findings.md"
printf '%s 2 %s |\n' "$AUDIT_FINDINGS_ROWS" "$COMMENT_OPEN" > "$U/findings-comment.md"

# body_of <report> [conformance report] [VAR=value ...] — the body pr.sh composes, in $U/body.md
body_of() {
  local report="$1" conformance="${2:-}" args=()
  if (( $# >= 2 )); then shift 2; else shift; fi
  if [[ -n "$conformance" ]]; then args=(--conformance "$conformance"); fi
  env "$@" python3 -B "$CP" pr-body "$report" ${args[@]+"${args[@]}"} > "$U/body.md" 2>/dev/null
}
# section <heading line> [file] — the lines under that heading, to the next `## ` heading
section() { awk -v head="$1" '$0 == head { on = 1; next } /^## / { on = 0 } on' "${2:-$U/body.md}"; }
decisions() { section "$DECISIONS_HEAD" "$@"; }
notes() { section "$DEVIATIONS_HEAD" "$@"; }
decisions_is_none() { [[ "$(decisions "$@" | grep -v '^[[:space:]]*$')" == "$DECISIONS_NONE" ]]; }
headings() { grep '^## ' "${1:-$U/body.md}" | tr '\n' '|'; }
# hold_of / mark_of <report> [conformance report] [VAR=value ...] — what `hold` prints (lines
# joined by `|`), and pr.sh's own two calls: `deviations` of the composed `pr-body`, told of
# an owner brief exactly when a conformance report is given
hold_of() {
  local report="$1" conformance="${2:-}" args=()
  if (( $# >= 2 )); then shift 2; else shift; fi
  if [[ -n "$conformance" ]]; then args=(--conformance "$conformance"); fi
  env "$@" python3 -B "$CP" hold "$report" ${args[@]+"${args[@]}"} 2>/dev/null | tr '\n' '|'
}
mark_of() {
  local report="$1" conformance="${2:-}" args=() present=()
  if (( $# >= 2 )); then shift 2; else shift; fi
  if [[ -n "$conformance" ]]; then args=(--conformance "$conformance"); present=(--owner-brief-present); fi
  env "$@" python3 -B "$CP" pr-body "$report" ${args[@]+"${args[@]}"} > "$U/composed.md" 2>/dev/null
  python3 -B "$CP" deviations "$U/composed.md" ${present[@]+"${present[@]}"} 2>/dev/null
}
# unheld / held_for <reason> <report> [conformance report] [VAR=value ...]
unheld() { [[ "$(hold_of "$@")" == "$HOLD_NONE|" && "$(mark_of "$@")" == "$HOLD_NONE" ]]; }
held_for() { local reason="$1"; shift; [[ "$(hold_of "$@")" == "$reason|" && "$(mark_of "$@")" == "$MARK_NON_EMPTY" ]]; }
# one_decision <label> <report> [conformance report] [VAR=value ...] — U9 for one case
one_decision() {
  local label="$1" held marked
  shift
  held="$(hold_of "$@")"; marked="$(mark_of "$@")"
  check "U9. one decision — $label: hold is '$HOLD_NONE' exactly when the composed body is unmarked (hold '$held', mark '$marked')" \
    '[[ -n "$held" && -n "$marked" ]] && { [[ "$held" == "$HOLD_NONE|" && "$marked" == "$HOLD_NONE" ]] || [[ "$held" != "$HOLD_NONE|" && "$marked" != "$HOLD_NONE" ]]; }'
}

body_of "$U/rev-none.md" "$U/conf-ok.md"
check "U1a. pr-body: the acceptance table first, then the section, then the deviations notes, the verdict and the report's other sections (got $(headings))" \
  '[[ "$(headings)" == "$ACCEPTANCE_HEAD|$DECISIONS_HEAD|$DEVIATIONS_HEAD|$VERDICT_HEAD|## Notes|" ]] && [[ "$(head -n 1 "$U/body.md")" == "$ACCEPTANCE_HEAD" ]]'
check "U1b. ... and with nothing to decide the section reads '$DECISIONS_NONE', as the notes do" 'decisions_is_none && [[ "$(notes | grep -v "^[[:space:]]*\$")" == "None" ]]'
check "U1c. ... and is neither marked nor held" 'unheld "$U/rev-none.md" "$U/conf-ok.md"'
body_of "$U/rev-plain.md"
check "U1d. a report with no acceptance table opens with the section, reading '$DECISIONS_NONE', the verdict after it (got $(headings))" \
  '[[ "$(head -n 1 "$U/body.md")" == "$DECISIONS_HEAD" ]] && decisions_is_none && [[ "$(headings)" == "$DECISIONS_HEAD|$VERDICT_HEAD|" ]] && grep -q "^Verdict: clean" "$U/body.md" && unheld "$U/rev-plain.md"'
body_of "$U/rev-note.md" "$U/conf-stray.md"
check "U1e. only [note] lines and out-of-scope files: the section reads '$DECISIONS_NONE', and both are in the notes below it" \
  'decisions_is_none && notes | grep >/dev/null -F "$NOTE_TEXT" && notes | grep >/dev/null -F "$STRAY_FILE"'
check "U1f. ... neither marked nor held — with an owner brief, without one, and with no acceptance table" \
  'unheld "$U/rev-note.md" "$U/conf-stray.md" && unheld "$U/rev-note.md" && unheld "$U/rev-plain-note.md"'

body_of "$U/rev-decide.md" "$U/conf-ok.md"
check "U2a. a [decide] line is one '$KIND_REVIEWER' line of the section, and the [note] beside it is not in the section" \
  '[[ "$(decisions | grep -cF -e "$KIND_REVIEWER")" == 1 ]] && decisions | grep -F -e "$KIND_REVIEWER" | grep >/dev/null -F "$DECIDE_TEXT" && ! decisions | grep >/dev/null -F "$NOTE_TEXT"'
check "U2b. ... the notes keep the reviewer's section as written, and the PR is marked and held ($REASON_DEVIATIONS)" \
  'notes | grep >/dev/null -F "$DECIDE_TEXT" && notes | grep >/dev/null -F "$NOTE_TEXT" && held_for "$REASON_DEVIATIONS" "$U/rev-decide.md" "$U/conf-ok.md"'
body_of "$U/rev-untagged.md" "$U/conf-ok.md"
check "U2c. a line with neither tag reads as [decide]: in the section, marked and held" \
  'decisions | grep -F -e "$KIND_REVIEWER" | grep >/dev/null -F "$UNTAGGED_TEXT" && held_for "$REASON_DEVIATIONS" "$U/rev-untagged.md" "$U/conf-ok.md" && held_for "$REASON_DEVIATIONS" "$U/rev-plain-untagged.md"'
body_of "$U/rev-unknown-tag.md" "$U/conf-ok.md"
check "U2d. a line with an unknown tag reads as [decide]" \
  'decisions | grep -F -e "$KIND_REVIEWER" | grep >/dev/null -F "$UNTAGGED_TEXT" && held_for "$REASON_DEVIATIONS" "$U/rev-unknown-tag.md" "$U/conf-ok.md"'
check "U2e. 'None in this round. …' is not the word None: it holds" 'held_for "$REASON_DEVIATIONS" "$U/rev-none-sentence.md" "$U/conf-ok.md"'
body_of "$U/rev-nested.md" "$U/conf-ok.md"
check "U2f. a [decide] nested under a [note] still holds, and is in the section" \
  'decisions | grep -F -e "$KIND_REVIEWER" | grep >/dev/null -F "$DECIDE_TEXT" && held_for "$REASON_DEVIATIONS" "$U/rev-nested.md" "$U/conf-ok.md"'

rev rev-bare-lines.md "[note] $NOTE_TEXT"$'\n'"[decide] $DECIDE_TEXT"
body_of "$U/rev-bare-lines.md" "$U/conf-ok.md"
check "U2h. one tagged line per line with no bullets: a [decide] line after a [note] line is its own entry — in the section, marked and held; the note is not" \
  'decisions | grep -F -e "$KIND_REVIEWER" | grep >/dev/null -F "$DECIDE_TEXT" && ! decisions | grep >/dev/null -F "$NOTE_TEXT" && held_for "$REASON_DEVIATIONS" "$U/rev-bare-lines.md" "$U/conf-ok.md"'

printf 'Verdict: clean\n\n%s\n\n%s\n\n%s\n\n## Notes\n\nA note of the review.\n' "$ACCEPTANCE_HEAD" "$(rows "$DONE_ROWS")" "$DEVIATIONS_HEAD" > "$U/rev-empty.md"
check "U2g. a deviations section with nothing under its heading is not 'None': it holds, with or without an owner brief" \
  'held_for "$REASON_DEVIATIONS" "$U/rev-empty.md" "$U/conf-ok.md" && held_for "$REASON_DEVIATIONS" "$U/rev-empty.md"'

# U10: the security audit's inputs (escalations/01-audit-opus.md), by its ids. Every line of
# every deviations section is classed on its own, so nothing a `[note]` line stands above
# can ride on its tag.
NOTE_LINE="- [note] $NOTE_TEXT"
DECIDE_BARE="[decide] $DECIDE_TEXT"
FENCE='```'
RULE_LINE='---'
SECOND_SECTION=$'\n\n'"$DEVIATIONS_HEAD"$'\n\n'
# finding_holds <report> <text> — the line holding <text> is a reviewer line of the section,
# the note above it is not, and the PR is marked and held, with an owner brief and without
finding_holds() {
  body_of "$1" "$U/conf-ok.md" && decisions | grep -F -e "$KIND_REVIEWER" | grep >/dev/null -F -e "$2" \
    && ! decisions | grep >/dev/null -F -e "$NOTE_TEXT" \
    && held_for "$REASON_DEVIATIONS" "$1" "$U/conf-ok.md" && held_for "$REASON_DEVIATIONS" "$1"
}
rev rev-c8.md "$NOTE_LINE"$'\n'"  $DECIDE_BARE"
check "U10a. C8 — a [decide] line indented under a [note] holds, and is in the section" 'finding_holds "$U/rev-c8.md" "$DECIDE_TEXT"'
rev rev-c9.md "$NOTE_LINE"$'\n\n'"  $DECIDE_BARE"
check "U10b. C9 — ... as an indented paragraph after a blank line" 'finding_holds "$U/rev-c9.md" "$DECIDE_TEXT"'
rev rev-c42.md "$NOTE_LINE"$'\n\t'"$DECIDE_BARE"
check "U10c. C42 — ... indented by a tab" 'finding_holds "$U/rev-c42.md" "$DECIDE_TEXT"'
rev rev-c44.md "$NOTE_LINE"$'\n\n'"    $DECIDE_BARE"
check "U10d. C44 — ... indented four spaces after a blank line" 'finding_holds "$U/rev-c44.md" "$DECIDE_TEXT"'
rev rev-c11.md "$NOTE_LINE"$'\n'"$FENCE"$'\n'"$DECIDE_BARE"$'\n'"$FENCE"
check "U10e. C11 — a [decide] line in a fenced block under a [note] holds" 'finding_holds "$U/rev-c11.md" "$DECIDE_TEXT"'
rev rev-c12.md "$NOTE_LINE"$'\n'"$UNTAGGED_TEXT"
check "U10f. C12 — an untagged line under a [note] holds: a line with neither tag reads as [decide]" 'finding_holds "$U/rev-c12.md" "$UNTAGGED_TEXT"'
check "U10g. ... and so does the indented wrap of a [note] line: a wrapped line carries its own [note] or holds" \
  'held_for "$REASON_DEVIATIONS" "$U/rev-wrapped-note.md" "$U/conf-ok.md" && body_of "$U/rev-wrapped-note.md" "$U/conf-ok.md" && decisions | grep -F -e "$KIND_REVIEWER" | grep >/dev/null -F "wraps onto a second line"'
rev rev-c20.md "$NOTE_LINE"$'\n'"> $DECIDE_BARE"
check "U10h. C20 — a [decide] line behind a blockquote marker holds" 'finding_holds "$U/rev-c20.md" "$DECIDE_TEXT"'
rev rev-c48.md "$NOTE_LINE"$'\n'"$RULE_LINE"$'\n'"$DECIDE_BARE"
check "U10i. C48 — a [decide] line after a rule holds" 'finding_holds "$U/rev-c48.md" "$DECIDE_TEXT"'
rev rev-c50.md "$NOTE_LINE$SECOND_SECTION- $DECIDE_BARE"
check "U10j. C50 — a [decide] line in a second deviations section holds" 'finding_holds "$U/rev-c50.md" "$DECIDE_TEXT"'
rev rev-none-then-decide.md "None$SECOND_SECTION- $DECIDE_BARE"
check "U10k. ... and a first section reading None does not hide it" 'finding_holds "$U/rev-none-then-decide.md" "$DECIDE_TEXT"'
rev rev-fence-info.md "$NOTE_LINE"$'\n'"$FENCE $DECIDE_BARE"$'\n'"[note] inside"$'\n'"$FENCE"
check "U10l. a fence line that carries text (an info string) is a line like any other: it holds" 'finding_holds "$U/rev-fence-info.md" "$DECIDE_TEXT"'
# The guard: the rework restores nothing of the base. A section whose every line opens
# `[note]` — bullets, bare lines, nested bullets, a quoted line, a fenced one — holds nothing
rev rev-all-notes.md "$NOTE_LINE"$'\n'"[note] a bare line"$'\n'"  - [note] a nested bullet"$'\n'"    * **[note]** a deeper one"$'\n'"> [note] a quoted line"$'\n'"1. [NOTE] a numbered one"$'\n'"$RULE_LINE"$'\n'"$FENCE"$'\n'"[note] a fenced line"$'\n'"$FENCE"
body_of "$U/rev-all-notes.md" "$U/conf-ok.md"
check "U10m. a section whose every line opens [note] — bullets, bare, nested, quoted, fenced, around a rule — reads '$DECISIONS_NONE': unmarked, unheld" \
  'decisions_is_none && notes | grep >/dev/null -F "a fenced line" && unheld "$U/rev-all-notes.md" "$U/conf-ok.md" && unheld "$U/rev-all-notes.md"'
rev rev-two-note-sections.md "$NOTE_LINE$SECOND_SECTION- [note] the second section's note"
check "U10n. ... and so do two deviations sections of [note] lines, and None beside one" \
  'unheld "$U/rev-two-note-sections.md" "$U/conf-ok.md" && rev rev-none-then-note.md "None$SECOND_SECTION$NOTE_LINE" && unheld "$U/rev-none-then-note.md" "$U/conf-ok.md"'
# The audit's intended loosenings (owner item 2) and its None cases keep their class
rev rev-c14.md "- [NOTE] $NOTE_TEXT"
rev rev-c15.md "- [ note ] $NOTE_TEXT"
rev rev-c16.md "- **[note]** $NOTE_TEXT"
rev rev-c19.md "- \`[note]\` $NOTE_TEXT"
rev rev-c47.md "- [note]: $DECIDE_BARE"
check "U10o. C4, C14–C16, C19, C47 — a line that opens [note], in any of its spellings, stays unheld" \
  'unheld "$U/rev-note.md" "$U/conf-ok.md" && unheld "$U/rev-c14.md" "$U/conf-ok.md" && unheld "$U/rev-c15.md" "$U/conf-ok.md" && unheld "$U/rev-c16.md" "$U/conf-ok.md" && unheld "$U/rev-c19.md" "$U/conf-ok.md" && unheld "$U/rev-c47.md" "$U/conf-ok.md"'
rev rev-c39.md "**None.**"
rev rev-c40.md "- None"
check "U10p. C1, C39, C40 — None and **None.** read as none; '- None' is a line with no tag and holds" \
  'unheld "$U/rev-none.md" "$U/conf-ok.md" && unheld "$U/rev-c39.md" "$U/conf-ok.md" && held_for "$REASON_DEVIATIONS" "$U/rev-c40.md" "$U/conf-ok.md"'
rev rev-rule-only.md "$RULE_LINE"
check "U10q. a section of nothing but a rule says neither None nor anything else: it holds" 'held_for "$REASON_DEVIATIONS" "$U/rev-rule-only.md" "$U/conf-ok.md"'

# U11 (conformance-parser-hardening, item 1): a fence is what CommonMark reads as one — at
# most three spaces in, closed only by the same character at least as long with nothing
# after it — so the sections the parser reads are the ones the page shows
INDENTED_FENCE="    $FENCE"
# fenced_report <file> <text after the None deviations section's Notes heading>
fenced_report() { printf 'Verdict: clean\n\n%s\n\n%s\n\n%s\n\nNone\n\n## Notes\n\n%s\n' "$ACCEPTANCE_HEAD" "$(rows "$DONE_ROWS")" "$DEVIATIONS_HEAD" "$2" > "$U/$1"; }
printf 'Verdict: clean\n\n%s\n\n%s\n\n%s\n%s\n\n- [decide] %s\n%s\n\n%s\n\nNone\n' "$ACCEPTANCE_HEAD" "$(rows "$DONE_ROWS")" "$INDENTED_FENCE" "$DEVIATIONS_HEAD" "$DECIDE_TEXT" "$INDENTED_FENCE" "$DEVIATIONS_HEAD" > "$U/rev-indented-fence.md"
check "U11a. a pseudo-fence indented four spaces around a [decide] deviations section, a None section after it: no fence, so the line holds and is in the section" \
  'finding_holds "$U/rev-indented-fence.md" "$DECIDE_TEXT"'
fenced_report rev-fenced-decoy.md "$FENCE"$'\n'"$DEVIATIONS_HEAD"$'\n\n'"- [decide] $DECIDE_TEXT"$'\n'"$FENCE"
check "U11b. a well-formed fence around a [decide] deviations section is code, as before: unheld" 'unheld "$U/rev-fenced-decoy.md" "$U/conf-ok.md"'
fenced_report rev-fence-other-char.md '````'$'\n''~~~'$'\n'"$FENCE"$'\n'"$DEVIATIONS_HEAD"$'\n\n'"- [decide] $DECIDE_TEXT"$'\n''````'
check "U11c. a four-backtick fence is closed neither by ~~~ nor by three backticks: the heading after them is still code, unheld" 'unheld "$U/rev-fence-other-char.md" "$U/conf-ok.md"'
fenced_report rev-fence-text-after.md "$FENCE"$'\n'"$FENCE not a closer"$'\n'"$DEVIATIONS_HEAD"$'\n\n'"- [decide] $DECIDE_TEXT"$'\n'"$FENCE"
check "U11d. a fence run with text after it closes nothing: the heading after it is still code, unheld" 'unheld "$U/rev-fence-text-after.md" "$U/conf-ok.md"'
fenced_report rev-fence-inline.md "$FENCE x $FENCE"$'\n'"$DEVIATIONS_HEAD"$'\n\n'"- [decide] $DECIDE_TEXT"
check "U11e. a backtick run whose line holds another backtick is inline code, no fence: the heading after it holds" 'finding_holds "$U/rev-fence-inline.md" "$DECIDE_TEXT"'

body_of "$U/rev-missing.md" "$U/conf-ok.md"
check "U3a. a missing deviations section under an owner brief is a '$KIND_REVIEWER' line, marked and held" \
  '[[ "$(decisions | grep -cF -e "$KIND_REVIEWER")" == 1 ]] && held_for "$REASON_DEVIATIONS" "$U/rev-missing.md" "$U/conf-ok.md" && held_for "$REASON_DEVIATIONS" "$U/rev-plain.md" "$U/conf-ok.md"'
check "U3b. ... beside an acceptance table it holds with no owner brief too; with neither it does not" \
  'held_for "$REASON_DEVIATIONS" "$U/rev-missing.md" && unheld "$U/rev-plain.md"'

body_of "$U/rev-none.md" "$U/conf-partial.md" OWNER_RULINGS="$U/rulings.md" OWNER_RULINGS_PROVENANCE="$UNIT_PROVENANCE"
RULING_LINE="$(decisions | grep -F -e "$KIND_RULING")"
check "U4a. a ruling alone: one '$KIND_RULING' line, for item 2, and nothing else in the section" \
  '[[ "$(decisions | grep -c "^- ")" == 1 ]] && grep -qE "^- \*\*ruling\*\* .*item 2\b" <<<"$RULING_LINE"'
check "U4b. ... with the conformance check's actual answer (partial) and the review's own (done)" \
  'grep -qE "[Cc]onformance check: .partial." <<<"$RULING_LINE" && grep -qE "[Rr]eview: .done." <<<"$RULING_LINE"'
check "U4c. ... the commit's provenance, labelled $SELF_REPORTED" \
  'grep -qF "commit abc1234 '"'"'unit: rulings'"'"' by A Person" <<<"$RULING_LINE" && grep -qF "session_unit" <<<"$RULING_LINE" && grep -qF "$SELF_REPORTED" <<<"$RULING_LINE"'
# before <text> <text> <line> — whether the first stands before the second in the line
before() { awk -v a="$1" -v b="$2" 'BEGIN { ok = 1 } { i = index($0, a); j = index($0, b); if (!i || !j || i > j) ok = 0 } END { exit !ok }' <<<"$3"; }
check "U4d. ... the answers and the provenance before the free-text cells (ruling, reason, who ruled)" \
  'before "partial" "$RULING_TEXT" "$RULING_LINE" && before "abc1234" "$RULING_TEXT" "$RULING_LINE" && before "$SELF_REPORTED" "$RULING_TEXT" "$RULING_LINE" && grep -qF "$RULED_BY" <<<"$RULING_LINE"'
check "U4e. ... marked and held ($REASON_RULED); with no provenance given the line says so" \
  'held_for "$REASON_RULED" "$U/rev-none.md" "$U/conf-partial.md" OWNER_RULINGS="$U/rulings.md" && body_of "$U/rev-none.md" "$U/conf-partial.md" OWNER_RULINGS="$U/rulings.md" && decisions | grep -F -e "$KIND_RULING" | grep >/dev/null "no provenance given"'
body_of "$U/rev-plain.md" "" OWNER_RULINGS="$U/rulings.md"
check "U4f. with no acceptance table and no conformance report the ruling is still listed, saying it was given neither answer, and holds" \
  'decisions | grep -F -e "$KIND_RULING" | grep >/dev/null -E "[Cc]onformance check: no report" && held_for "$REASON_RULED" "$U/rev-plain.md" "" OWNER_RULINGS="$U/rulings.md"'

body_of "$U/rev-none.md" "$U/conf-ok.md" AUDIT_OPEN_FINDINGS="$U/findings.md"
check "U5a. the audit's open findings alone: one '$KIND_AUDIT' line holding the finding, and nothing else in the section" \
  '[[ "$(decisions | grep -c "^- ")" == 1 ]] && decisions | grep -F -e "$KIND_AUDIT" | grep -F "$FINDING_INPUT" | grep >/dev/null "blocking"'
check "U5b. ... marked and held ($REASON_AUDIT), with or without an acceptance table" \
  'held_for "$REASON_AUDIT" "$U/rev-none.md" "$U/conf-ok.md" AUDIT_OPEN_FINDINGS="$U/findings.md" && held_for "$REASON_AUDIT" "$U/rev-plain.md" "" AUDIT_OPEN_FINDINGS="$U/findings.md"'
check "U5c. every reason that applies, one per line" \
  '[[ "$(hold_of "$U/rev-decide.md" "$U/conf-ok.md" OWNER_RULINGS="$U/rulings.md" AUDIT_OPEN_FINDINGS="$U/findings.md" | tr "|" "\n" | sort | tr "\n" "|")" == "$(printf "%s\n%s\n%s\n" "$REASON_AUDIT" "$REASON_RULED" "$REASON_DEVIATIONS" | sort | tr "\n" "|")" ]]'
body_of "$U/rev-decide.md" "$U/conf-ok.md" OWNER_RULINGS="$U/rulings.md" AUDIT_OPEN_FINDINGS="$U/findings.md"
check "U5d. ... and all three kinds stand in the one section" \
  '[[ "$(decisions | grep -c "^- ")" == 3 ]] && decisions | grep >/dev/null -F -e "$KIND_AUDIT" && decisions | grep >/dev/null -F -e "$KIND_RULING" && decisions | grep >/dev/null -F -e "$KIND_REVIEWER"'

# later_sections_there — the sections that follow the decisions section are all in the body
later_sections_there() { [[ "$(headings)" == "$ACCEPTANCE_HEAD|$DECISIONS_HEAD|$DEVIATIONS_HEAD|$VERDICT_HEAD|## Notes|" ]] && grep -q "^A note of the review\.$" "$U/body.md"; }
no_raw_comment_through_decisions() { ! sed -n "1,/^$DEVIATIONS_HEAD\$/p" "$U/body.md" | grep >/dev/null -F -e "$COMMENT_OPEN"; }
body_of "$U/rev-none.md" "$U/conf-partial.md" OWNER_RULINGS="$U/rulings.md" OWNER_RULINGS_PROVENANCE="$UNIT_PROVENANCE"
check "U6a. a ruling whose Reason is '$RULING_REASON': the body holds no raw '$COMMENT_OPEN', the cell is there escaped, and every later section is there" \
  '! grep -qF -e "$COMMENT_OPEN" "$U/body.md" && decisions | grep >/dev/null -F -e "$RULING_REASON_ESCAPED" && later_sections_there'
body_of "$U/rev-none.md" "$U/conf-comment.md" OWNER_RULINGS="$U/rulings-all-cells.md" OWNER_RULINGS_PROVENANCE="$UNIT_PROVENANCE $COMMENT_OPEN"
check "U6b. the same in the Ruling and Ruled-by cells, a <details> tag, the provenance and the conformance result: no raw '<' in the ruling's line" \
  '! grep -qF -e "$COMMENT_OPEN" "$U/body.md" && ! decisions | grep -F -e "$KIND_RULING" | grep >/dev/null "<" && later_sections_there'
body_of "$U/rev-comment.md" "$U/conf-ok.md" AUDIT_OPEN_FINDINGS="$U/findings-comment.md"
check "U6c. ... and in an audit finding and a [decide] line: nothing raw in the section, both lines there" \
  'no_raw_comment_through_decisions && decisions | grep -F -e "$KIND_AUDIT" | grep >/dev/null -F -e "$COMMENT_ESCAPED" && decisions | grep -F -e "$KIND_REVIEWER" | grep >/dev/null -F -e "$COMMENT_ESCAPED"'
body_of "$U/rev-acceptance-comment.md" "$U/conf-ok.md" OWNER_RULINGS="$U/rulings.md"
check "U6d. ... and in the acceptance table above the section, which cannot hide it either" \
  'no_raw_comment_through_decisions && decisions | grep >/dev/null -F -e "$KIND_RULING"'

body_of "$U/rev-own-section.md" "$U/conf-ok.md"
check "U7a. a report's own '$DECISIONS_HEAD' reading None suppresses nothing: the body has that heading once, holding the [decide] line" \
  '[[ "$(grep -c "^$DECISIONS_HEAD[[:space:]]*\$" "$U/body.md")" == 1 ]] && decisions | grep -F -e "$KIND_REVIEWER" | grep >/dev/null -F "$DECIDE_TEXT"'
check "U7b. ... marked and held" 'held_for "$REASON_DEVIATIONS" "$U/rev-own-section.md" "$U/conf-ok.md"'

# U12 (conformance-parser-hardening, item 2): the acceptance section reaches the body as its
# table rows alone, so nothing written there draws a look-alike decisions heading above the
# harness's; and a comment opener anywhere the report wrote hides nothing after it
SECTION_TITLE="${DECISIONS_HEAD#\#\# }"
# above_decisions — the body's lines before the harness's decisions heading
above_decisions() { sed -n "1,/^$DECISIONS_HEAD\$/p" "$U/body.md" | sed '$d'; }
# no_lookalike — above it, no line but a table row names the section, and no `<` is raw
no_lookalike() { ! above_decisions | grep -v '^|' | grep >/dev/null -F "$SECTION_TITLE" && ! above_decisions | grep >/dev/null -F '<'; }
# lookalike_report <file> <text inside the acceptance section, after its table>
lookalike_report() { printf 'Verdict: clean\n\n%s\n\n%s\n\n%s\n\n%s\n\n- [decide] %s\n\n## Notes\n\nA note of the review.\n' "$ACCEPTANCE_HEAD" "$(rows "$DONE_ROWS")" "$2" "$DEVIATIONS_HEAD" "$DECIDE_TEXT" > "$U/$1"; }
lookalike_report rev-lookalike-atx.md " $DECISIONS_HEAD"$'\n\n'"$DECISIONS_NONE"
body_of "$U/rev-lookalike-atx.md" "$U/conf-ok.md"
check "U12a. an acceptance section holding ' $DECISIONS_HEAD' and '$DECISIONS_NONE': the first heading of that name the body renders is the harness's, holding the [decide] line" \
  'no_lookalike && [[ "$(grep -c "^ \{0,3\}$DECISIONS_HEAD" "$U/body.md")" == 1 ]] && decisions | grep -F -e "$KIND_REVIEWER" | grep >/dev/null -F "$DECIDE_TEXT" && held_for "$REASON_DEVIATIONS" "$U/rev-lookalike-atx.md" "$U/conf-ok.md"'
lookalike_report rev-lookalike-setext.md "$SECTION_TITLE"$'\n''==='$'\n\n'"$DECISIONS_NONE"
lookalike_report rev-lookalike-html.md "<h2>$SECTION_TITLE</h2>"$'\n\n'"$DECISIONS_NONE"
lookalike_report rev-lookalike-indented.md "   ### $SECTION_TITLE"$'\n\n'"$DECISIONS_NONE"
check "U12b. ... and so for a setext heading, an <h2> block and a heading indented three spaces: none reaches the body above the section" \
  'body_of "$U/rev-lookalike-setext.md" "$U/conf-ok.md" && no_lookalike && body_of "$U/rev-lookalike-html.md" "$U/conf-ok.md" && no_lookalike && body_of "$U/rev-lookalike-indented.md" "$U/conf-ok.md" && no_lookalike'
printf 'Verdict: clean\n\n%s\n\n| Item | Evidence | Result |\n|---|---|---|\n| 1 | `a<b` kept <h2>%s</h2> | done |\n| 2 | b:1 | done |\n\n%s\n\nNone\n' "$ACCEPTANCE_HEAD" "$SECTION_TITLE" "$DEVIATIONS_HEAD" > "$U/rev-lookalike-cell.md"
body_of "$U/rev-lookalike-cell.md" "$U/conf-ok.md"
check "U12c. an <h2> inside a table cell is escaped, while a '<' inside a code span is left as written" \
  'above_decisions | grep >/dev/null -F "&lt;h2>$SECTION_TITLE&lt;/h2>" && above_decisions | grep >/dev/null -F "\`a<b\`" && ! above_decisions | grep >/dev/null -F "<h2>"'
printf '%s\n\n| Item | Result |\n| 1 <h2>x</h2> | done |\n' "$ACCEPTANCE_HEAD" > "$U/rev-not-a-table.md"
body_of "$U/rev-not-a-table.md"
check "U12d. rows that are no table (no delimiter row) render as a paragraph: every '<' in them is escaped" '! above_decisions | grep >/dev/null -F "<"'
rev rev-deviations-comment.md "- [decide] $DECIDE_TEXT"$'\n'"$COMMENT_OPEN"
body_of "$U/rev-deviations-comment.md" "$U/conf-ok.md"
check "U12e. a deviations section ending '$COMMENT_OPEN': no raw comment opener in the body, and '$VERDICT_HEAD' and every later section still render" \
  '! grep >/dev/null -F -e "$COMMENT_OPEN" "$U/body.md" && later_sections_there && notes | grep >/dev/null -F -e "$COMMENT_ESCAPED"'
printf 'Verdict: clean %s\n\n%s\n\n%s\n\n%s\n\nNone\n\n## Notes\n\nA note of the review. %s\n\n## Last\n\nthe end\n' "$COMMENT_OPEN" "$ACCEPTANCE_HEAD" "$(rows "$DONE_ROWS")" "$DEVIATIONS_HEAD" "$COMMENT_OPEN" > "$U/rev-other-comments.md"
body_of "$U/rev-other-comments.md" "$U/conf-ok.md"
check "U12f. ... and one in the verdict line or any other section hides nothing after it either" \
  '! grep >/dev/null -F -e "$COMMENT_OPEN" "$U/body.md" && grep >/dev/null -x "## Last" "$U/body.md" && grep >/dev/null -x "the end" "$U/body.md"'
body_of "$U/rev-none.md" "$U/conf-ok.md"
check "U12g. an ordinary report's acceptance section reaches the body byte for byte" \
  '[[ "$(section "$ACCEPTANCE_HEAD")" == "$(section "$ACCEPTANCE_HEAD" "$U/rev-none.md")" ]] && [[ -n "$(section "$ACCEPTANCE_HEAD")" ]]'

body_of "$U/rev-none.md" "$U/conf-stray.md" "$BACKLOG_ENV=$BACKLOG_PATH"
check "U8a. the out-of-scope notes drop the BACKLOG file \$$BACKLOG_ENV names and keep the other file" \
  'notes | grep >/dev/null -F "$STRAY_FILE" && ! grep -qF "$BACKLOG_PATH" "$U/body.md"'
body_of "$U/rev-none.md" "$U/conf-backlog-only.md" "$BACKLOG_ENV=$BACKLOG_PATH"
check "U8b. ... and with only the BACKLOG file out of scope the notes read None" '[[ "$(notes | grep -v "^[[:space:]]*\$")" == "None" ]]'
printf '## 1. A\n\n## 2. B\n' > "$U/brief.md"
check "U8c. summary counts the out-of-scope files without it" \
  '[[ "$(env "$BACKLOG_ENV=$BACKLOG_PATH" python3 -B "$CP" summary --owner-brief "$U/brief.md" --conformance "$U/conf-stray.md")" == *"; 1 file(s) out of scope"* ]]'

one_decision "clean" "$U/rev-none.md" "$U/conf-ok.md"
one_decision "a [note] line" "$U/rev-note.md" "$U/conf-ok.md"
one_decision "a [note] line and out-of-scope files" "$U/rev-note.md" "$U/conf-stray.md"
one_decision "a [note] line, no owner brief" "$U/rev-note.md"
one_decision "a [decide] line" "$U/rev-decide.md" "$U/conf-ok.md"
one_decision "an untagged line" "$U/rev-untagged.md" "$U/conf-ok.md"
one_decision "an unknown tag" "$U/rev-unknown-tag.md" "$U/conf-ok.md"
one_decision "a [decide] nested under a [note]" "$U/rev-nested.md" "$U/conf-ok.md"
one_decision "the report's own section" "$U/rev-own-section.md" "$U/conf-ok.md"
one_decision "a missing section, owner brief" "$U/rev-missing.md" "$U/conf-ok.md"
one_decision "a missing section, no owner brief" "$U/rev-missing.md"
one_decision "a ruling" "$U/rev-none.md" "$U/conf-ok.md" OWNER_RULINGS="$U/rulings.md"
one_decision "a ruling and a [note] line" "$U/rev-note.md" "$U/conf-ok.md" OWNER_RULINGS="$U/rulings.md"
one_decision "open audit findings" "$U/rev-none.md" "$U/conf-ok.md" AUDIT_OPEN_FINDINGS="$U/findings.md"
one_decision "open audit findings, no acceptance section" "$U/rev-plain.md" "" AUDIT_OPEN_FINDINGS="$U/findings.md"
one_decision "no acceptance section" "$U/rev-plain.md"
one_decision "no acceptance section, a [note] line" "$U/rev-plain-note.md"
one_decision "no acceptance section, an untagged line" "$U/rev-plain-untagged.md"
one_decision "no acceptance section, owner brief" "$U/rev-plain.md" "$U/conf-ok.md"
one_decision "a comment opener in the acceptance table" "$U/rev-acceptance-comment.md" "$U/conf-ok.md"
one_decision "a [decide] line in a fence under a [note]" "$U/rev-c11.md" "$U/conf-ok.md"
one_decision "an untagged line under a [note]" "$U/rev-c12.md" "$U/conf-ok.md"
one_decision "a quoted [decide] line under a [note]" "$U/rev-c20.md" "$U/conf-ok.md"
one_decision "a second deviations section" "$U/rev-c50.md" "$U/conf-ok.md"
one_decision "a section of [note] lines in every shape" "$U/rev-all-notes.md" "$U/conf-ok.md"
out=""

# ── The checkout ───────────────────────────────────────────────────────────────
AT="$TMP/agentTooling"
ORIGIN="$TMP/origin.git"
FAKE_HOME="$TMP/home"
mkdir -p "$AT/analysis" "$AT/hooks" "$AT/templates/plans/features" "$AT/self/features" "$TMP/bin" "$FAKE_HOME/.claude/projects"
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
    cat > "${CONF_STDIN_OUT:?}"
    answer="$(cat "${CONF_SRC:?}")" ;;
  audit)
    {
      printf 'Verdict: %s\n\n| input | result |\n|---|---|\n| x | denied |\n\n' "${AUDIT_VERDICT:-clean}"
      printf '## Findings\n\n%s\n\n## Non-blocking findings\n\nNone.\n' "${AUDIT_FINDINGS:-None.}"
    } > "${AUDIT_OUT:?}" ;;
  *)
    printf '%s' "$prompt" > "${REVIEW_PROMPT_OUT:?}"
    cat "${REVIEW_SRC:?}" > "${CLAUDE_REPORT_OUT:?}" ;;
esac
printf '{"type":"system","subtype":"init","session_id":"stub"}\n'
jq -cn --arg r "$answer" '{type: "result", subtype: "success", is_error: false, result: $r, total_cost_usd: 0.5, num_turns: 1, session_id: "stub", usage: {}}'
STUB
cat > "$TMP/bin/gh" <<'STUB'
#!/usr/bin/env bash
if [[ "${1:-}" != "api" ]]; then echo "$*" >> "${GH_CALL_LOG:?}"; exit 0; fi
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
marker() { echo "${GH_PR_DIR:?}/$(printf '%s' "$1" | tr '/' '%')"; }
case "$method $path" in
  "GET repos/"*"/pulls") if [[ -f "$(marker "${head#*:}")" ]]; then cat "$(marker "${head#*:}")"; fi ;;
  "POST repos/"*"/pulls")
    url="https://github.com/decisions-owner/agentTooling/pull/$(( $(ls "$GH_PR_DIR" | wc -l) + 1 ))"
    echo "$url" > "$(marker "$head")"
    echo "POST $title" >> "${GH_TITLE_LOG:?}"
    printf '%s\n' "$body" > "${GH_BODY_OUT:?}"
    echo "$url" ;;
  "PATCH repos/"*"/pulls/"*)
    if (( have_title )); then echo "PATCH $title" >> "${GH_TITLE_LOG:?}"; else echo "PATCH" >> "${GH_TITLE_LOG:?}"; fi
    printf '%s\n' "$body" > "${GH_BODY_OUT:?}"
    echo "https://github.com/decisions-owner/agentTooling/pull/${path##*/}" ;;
esac
exit 0
STUB
chmod +x "$TMP/bin/claude" "$TMP/bin/gh"
export PATH="$TMP/bin:$PATH"
export GH_TITLE_LOG="$TMP/gh-title.log" GH_CALL_LOG="$TMP/gh-call.log" GH_BODY_OUT="$TMP/gh-body.out"
export GH_PR_DIR="$TMP/gh-prs"; mkdir -p "$GH_PR_DIR"
export REVIEW_SRC="$TMP/review-src.md" CONF_SRC="$TMP/conf-src.md"
export REVIEW_PROMPT_OUT="$TMP/review-prompt.out" CONF_STDIN_OUT="$TMP/conf-stdin.out"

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
# close_it <worktree> <slug> — the close, always under PR_AUTO_MERGE=1, with the forge logs
# and the body emptied first so each close is counted alone
close_it() {
  : > "$GH_TITLE_LOG"; : > "$GH_CALL_LOG"; : > "$GH_BODY_OUT"
  ( cd "$TMP" && HOME="$FAKE_HOME" env PR_AUTO_MERGE=1 "$1/feature-close.sh" --self "$2" 2>&1 )
}
review_report() {  # review_report <acceptance rows> <deviations text>
  printf 'Verdict: clean\n\nNo findings.\n\n%s\n\n| Item | Evidence | Result |\n|---|---|---|\n%s\n\n%s\n\n%s\n\n## Notes\n\nA note of the review.\n' \
    "$ACCEPTANCE_HEAD" "$1" "$DEVIATIONS_HEAD" "$2" > "$REVIEW_SRC"
}
conformance_report() {  # conformance_report <rows> [out-of-scope text]
  printf '## Conformance\n\n| Item | Evidence | Result |\n|---|---|---|\n%s\n\n## Out of scope\n\n%s\n' "$1" "${2:-None}" > "$CONF_SRC"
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
sent() { section "$DECISIONS_HEAD" "$GH_BODY_OUT"; }
sent_notes() { section "$DEVIATIONS_HEAD" "$GH_BODY_OUT"; }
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

# ── M1: only a [note] line and out-of-scope files ──────────────────────────────
WT="$(feature "$NOTED_SLUG" frob.txt --owner-brief "$OWNER")"
review_report "$ROWS_DONE" "- [note] $NOTE_TEXT"
conformance_report "$ROWS_DONE" "- $STRAY_FILE — ties to no item"$'\n'"- $BACKLOG_PATH — ties to no item"
out="$(review "$WT" "$NOTED_SLUG")"
REVIEW_OUT="$out"
cp "$REVIEW_PROMPT_OUT" "$TMP/review-prompt.kept"; cp "$CONF_STDIN_OUT" "$TMP/conf-stdin.kept"
out="$(close_it "$WT" "$NOTED_SLUG")"; rc=$?
check "M1a. a close whose only non-empty input is a [note] line opens the PR titled '$NOTED_SLUG', unmarked (got rc $rc, '$(last_title)')" \
  '[[ $rc -eq 0 ]] && [[ "$(last_title)" == "POST $NOTED_SLUG" ]]'
check "M1b. ... and under PR_AUTO_MERGE=1 sends exactly one merge request (got $(merge_calls)), saying nothing of a PR that waits" \
  '[[ "$(merge_calls)" == 1 ]] && [[ "$(hold_lines)" == 0 ]]'
check "M1c. the body the forge received: the section after the acceptance table, reading '$DECISIONS_NONE'" \
  '[[ "$(headings "$GH_BODY_OUT" | cut -d"|" -f1-3)" == "$ACCEPTANCE_HEAD|$DECISIONS_HEAD|$DEVIATIONS_HEAD" ]] && decisions_is_none "$GH_BODY_OUT"'
check "M1d. ... the note and the out-of-scope file in the notes below it, and the BACKLOG file nowhere" \
  'sent_notes | grep >/dev/null -F "$NOTE_TEXT" && sent_notes | grep >/dev/null -F "$STRAY_FILE" && ! grep -qF "$BACKLOG_PATH" "$GH_BODY_OUT"'
check "M1e. the review pass's one-line summary counts one file out of scope, the BACKLOG file aside" \
  'grep -q "; 1 file(s) out of scope" <<<"$REVIEW_OUT"'

# ── M2: a [decide] line ────────────────────────────────────────────────────────
WT="$(feature "$DECIDED_SLUG" frob.txt --owner-brief "$OWNER")"
review_report "$ROWS_DONE" "- [decide] $DECIDE_TEXT"$'\n'"- [note] $NOTE_TEXT"; conformance_report "$ROWS_DONE"
review "$WT" "$DECIDED_SLUG" >/dev/null
out="$(close_it "$WT" "$DECIDED_SLUG")"; rc=$?
check "M2. a [decide] line: the close goes on and the capture commits (got $rc)" \
  '[[ $rc -eq 0 ]] && [[ "$(git -C "$WT" log -1 --format=%s)" == "$DECIDED_SLUG: cost records" ]]'
held "M2" "$DECIDED_SLUG" "$REASON_DEVIATIONS"
check "M2d. the section holds the line, tagged '$KIND_REVIEWER', and not the [note] beside it" \
  'sent | grep -F -e "$KIND_REVIEWER" | grep >/dev/null -F "$DECIDE_TEXT" && ! sent | grep >/dev/null -F "$NOTE_TEXT" && sent_notes | grep >/dev/null -F "$NOTE_TEXT"'

# ── M3: an untagged line ───────────────────────────────────────────────────────
WT="$(feature "$UNTAGGED_SLUG" frob.txt --owner-brief "$OWNER")"
review_report "$ROWS_DONE" "- $UNTAGGED_TEXT"; conformance_report "$ROWS_DONE"
review "$WT" "$UNTAGGED_SLUG" >/dev/null
out="$(close_it "$WT" "$UNTAGGED_SLUG")"; rc=$?
check "M3. an untagged line: the close goes on (got $rc)" '[[ $rc -eq 0 ]]'
held "M3" "$UNTAGGED_SLUG" "$REASON_DEVIATIONS"
check "M3d. the section holds the line, tagged '$KIND_REVIEWER'" 'sent | grep -F -e "$KIND_REVIEWER" | grep >/dev/null -F "$UNTAGGED_TEXT"'

# ── M4: a ruling alone, its Reason ending in a comment opener ──────────────────
WT="$(feature "$RULED_SLUG" frob.txt --owner-brief "$OWNER")"
review_report "$ROWS_DONE" "None"; conformance_report "$ROWS_PARTIAL"
review "$WT" "$RULED_SLUG" >/dev/null
printf '# Owner rulings\n\n## Rulings\n\n| Item | Ruling | Reason | Ruled by |\n|---|---|---|---|\n| 2 | %s | %s | %s |\n' \
  "$RULING_TEXT" "$RULING_REASON" "$RULED_BY" > "$WT/self/features/$RULED_SLUG/$RULINGS_FILE"
gitq "$WT" add -A
gitq "$WT" commit -q -m "$RULED_SLUG: rulings"
RULINGS_SHA="$(git -C "$WT" rev-parse --short HEAD)"
out="$(close_it "$WT" "$RULED_SLUG")"; rc=$?
check "M4. a ruling on the item conformance marks partial: the close goes on (got $rc)" '[[ $rc -eq 0 ]] && grep -qE "^  ruled  " <<<"$out"'
held "M4" "$RULED_SLUG" "$REASON_RULED"
SENT_RULING="$(sent | grep -F -e "$KIND_RULING")"
check "M4d. the section's one line is the ruling: item 2, the check's actual answer (partial), the review's (done), the commit, labelled $SELF_REPORTED" \
  '[[ "$(sent | grep -c "^- ")" == 1 ]] && grep -qE "item 2\b" <<<"$SENT_RULING" && grep -qE "[Cc]onformance check: .partial." <<<"$SENT_RULING" && grep -qE "[Rr]eview: .done." <<<"$SENT_RULING" && grep -qF "$RULINGS_SHA" <<<"$SENT_RULING" && grep -qF "$RULED_SLUG: rulings" <<<"$SENT_RULING" && grep -qF "$SELF_REPORTED" <<<"$SENT_RULING"'
check "M4e. ... the answers and the commit before the ruling's own text, its reason escaped" \
  'before "partial" "$RULING_TEXT" "$SENT_RULING" && before "$RULINGS_SHA" "$RULING_TEXT" "$SENT_RULING" && grep -qF -e "$RULING_REASON_ESCAPED" <<<"$SENT_RULING" && grep -qF "$RULED_BY" <<<"$SENT_RULING"'
check "M4f. the body the forge received holds no raw '$COMMENT_OPEN', and every later section: the notes, the verdict, the review's own section and the close's Rounds table (got $(headings "$GH_BODY_OUT"))" \
  '! grep -qF -e "$COMMENT_OPEN" "$GH_BODY_OUT" && [[ "$(headings "$GH_BODY_OUT")" == "$ACCEPTANCE_HEAD|$DECISIONS_HEAD|$DEVIATIONS_HEAD|$VERDICT_HEAD|## Notes|## Rounds|" ]] && grep -q "^Verdict: clean" "$GH_BODY_OUT" && grep -q "^A note of the review\.$" "$GH_BODY_OUT"'
check "M4g. ... and the notes below the section read None: a ruling is not a note" '[[ "$(sent_notes | grep -v "^[[:space:]]*\$")" == "None" ]]'

# ── M5: the audit round cap alone ──────────────────────────────────────────────
WT="$(feature "$CAPPED_SLUG" "$AUDIT_PATH")"
printf 'Verdict: clean\n\nNo findings.\n' > "$REVIEW_SRC"
review "$WT" "$CAPPED_SLUG" AUDIT_VERDICT="$AUDIT_ESCALATED" AUDIT_FINDINGS="$AUDIT_FINDINGS_ROWS 1 |" >/dev/null
printf '# 02 — review: %s\n\nJudge it again.\n' "$CAPPED_SLUG" > "$WT/self/features/$CAPPED_SLUG/review/incomplete/02-review-opus.md"
python3 -B "$WT/analysis/manifest.py" --self "$CAPPED_SLUG" set-plans $(python3 -B "$WT/analysis/manifest.py" --self "$CAPPED_SLUG" get plans 2>/dev/null | jq -r '.[]' | tr '\n' ' ') 02-review-opus >/dev/null
gitq "$WT" add -A
gitq "$WT" commit -q -m "$CAPPED_SLUG: rework for round 2"
review "$WT" "$CAPPED_SLUG" AUDIT_VERDICT="$AUDIT_ESCALATED" AUDIT_FINDINGS="$AUDIT_FINDINGS_ROWS 2 |" >/dev/null
out="$(close_it "$WT" "$CAPPED_SLUG")"; rc=$?
check "M5. the audit cap reached with the audit escalated: the close goes on with the findings open (got $rc)" \
  '[[ $rc -eq 0 ]] && grep -qE "^  audit .*cap of [0-9]+ is reached" <<<"$out"'
held "M5" "$CAPPED_SLUG" "$REASON_AUDIT"
check "M5d. the section's one line is the finding, tagged '$KIND_AUDIT'" \
  '[[ "$(sent | grep -c "^- ")" == 1 ]] && sent | grep -F -e "$KIND_AUDIT" | grep -F "$FINDING_INPUT" | grep >/dev/null "blocking"'
out=""

# ── P1: the prompts ────────────────────────────────────────────────────────────
norm() { tr '\n' ' ' < "$1" | tr -s ' '; }
REVIEW_PROMPT="$(norm "$TMP/review-prompt.kept")"
CONF_PROMPT="$(norm "$TMP/conf-stdin.kept")"
check "P1a. the review prompt asks each deviation line to open [decide] or [note]" \
  '[[ "$REVIEW_PROMPT" == *"\`[decide]\`"* && "$REVIEW_PROMPT" == *"\`[note]\`"* ]]'
check "P1b. ... says what [decide] means: observably different from the request's words, or behaviour it did not ask for, and no recorded ruling covers it" \
  'grep -qi "observably different" <<<"$REVIEW_PROMPT" && grep -qi "did not ask for" <<<"$REVIEW_PROMPT" && grep -qi "no recorded ruling covers it" <<<"$REVIEW_PROMPT"'
check "P1c. ... and what the section is not for: items rulings.md records, BACKLOG entries, test ids and fixtures, cosmetic edits" \
  'grep -q "rulings.md" <<<"$REVIEW_PROMPT" && grep -q "BACKLOG entries" <<<"$REVIEW_PROMPT" && grep -qi "test ids" <<<"$REVIEW_PROMPT" && grep -qi "fixtures" <<<"$REVIEW_PROMPT" && grep -qi "cosmetic" <<<"$REVIEW_PROMPT"'
check "P1d. ... and that a line with neither tag is read as [decide]" 'grep -qi "neither tag" <<<"$REVIEW_PROMPT"'
check "P1e. the conformance prompt says not to list the BACKLOG file ($BACKLOG_PATH) as out of scope" \
  'grep -qE "(do not|never) list .?$BACKLOG_PATH" <<<"$CONF_PROMPT"'
check "P1f. neither prompt says a ruling means an item is not judged" \
  '! grep -qiE "do not judge|is not judged because|skip (the|any) ruled" <<<"$REVIEW_PROMPT$CONF_PROMPT"'

# ── D1: the docs ───────────────────────────────────────────────────────────────
SECTION_NAME="Needs your decision"
for doc in LIFECYCLE.md ORCHESTRATION.md README.md; do
  DOC_TEXT="$(norm "$HERE/$doc")"
  check "D1. $doc names the '$SECTION_NAME' section, the [decide] and [note] tags, and that only that section marks and holds a PR" \
    '[[ "$DOC_TEXT" == *"$SECTION_NAME"* && "$DOC_TEXT" == *"[decide]"* && "$DOC_TEXT" == *"[note]"* ]] && grep -qi "only .*$SECTION_NAME.* \(marks\|holds\)" <<<"$DOC_TEXT"'
done
ORCH_TEXT="$(norm "$HERE/ORCHESTRATION.md")"
check "D1. ORCHESTRATION.md → Rules: never merged without the owner's typed word while the section is not None, the section put to the owner verbatim" \
  'grep -q "$SECTION_NAME.* is not .None. without the owner.s typed word" <<<"$ORCH_TEXT" && grep -q "verbatim" <<<"$ORCH_TEXT"'
check "D1. ... and a PR with notes only merges under the standing rule, its notes quoted in the orchestration record" \
  'grep -qi "notes only merges under the standing rule" <<<"$ORCH_TEXT" && grep -qi "notes are quoted in the orchestration record" <<<"$ORCH_TEXT"'
check "D1. self/BACKLOG.md no longer carries the entry this feature closes" \
  '! grep -qF "A ruling'"'"'s free text can hide the PR listing" "$HERE/self/BACKLOG.md"'
check "D1. pr.sh needed no edit: the template and self/pr.sh are at template-version $PR_TEMPLATE_MIN_VERSION or past it" \
  '[[ "$(sed -n "$PR_VERSION_LINE_RE" "$HERE/templates/plans/pr.sh" | head -n 1)" -ge "$PR_TEMPLATE_MIN_VERSION" ]] && [[ "$(sed -n "$PR_VERSION_LINE_RE" "$HERE/self/pr.sh" | head -n 1)" -ge "$PR_TEMPLATE_MIN_VERSION" ]]'

echo ""
if (( fails )); then
  echo "owner-decisions-section: $fails check(s) FAILED"
  exit 1
fi
echo "owner-decisions-section: all checks passed"
