#!/usr/bin/env bash
set -uo pipefail

# Self-test for the audit bar (self/features/audit-bar/; LIFECYCLE.md → "The security audit",
# "The bar a finding has to clear"). Run by self/gate.sh, or by hand: bash self/tests/audit-bar.sh
#
# The security audit is a model following templates/SECURITY_AUDIT.md, so what a test can hold
# is the brief it is given and the reader the close judges its report with — not the auditor's
# judgment. This one reads the checked-in template and docs, and runs
# plan-runner-roots.sh's audit_report_unclassed on reports written here. No model, no network,
# no git.
#
# Asserts:
#   W1. the template states the writer rule: every finding names its WRITER, the least
#       privileged party who can make the input exist; a finding whose writer already gets
#       the same outcome on the base is non-blocking, flagged `pre-existing capability`;
#   W2. it fails closed (no named writer, or no base run of the writer's route, is
#       `blocking`), and says a command the policed session writes is not cleared by it;
#   P1. the template states the superset rule, flagged `stricter overall`: the base refused by
#       accident, the head refuses a superset of what the base refused for a reason, the
#       stub-`roots.py` case named as the example, and without the evidence `blocking`;
#   D1. the template states the one-discovery-round rule, flagged `late discovery`: a later
#       round re-runs each earlier blocking finding, attacks the fix's own diff, and blocks a
#       new finding only when the head is more permissive than the prior round's head;
#   D2. a later round is told apart by the committed audit-report.md — the evidence a CLEAN
#       earlier audit leaves too — never by an escalations file alone, and the prior round's
#       head is found from that report's commit (review round 1, escalated item 1);
#   S1. audit_superset.py on the stub-`roots.py` family (the stub accepted by the head and
#       refused by the base by accident; a crash, an error exit and a missing file refused by
#       both for a reason): the stub row is reported `non-blocking`, the rest `no-regression`;
#   S2. the same family with one reasoned refusal dropped by the head: that row and the stub
#       row are both `blocking`; a family with no reasoned refusal at all: `blocking` (the
#       superset is not vacuous); a regression the base refused for a reason: `blocking`;
#   S3. a table it cannot read — a missing file, three cells, an unknown result, a refusal
#       that contradicts the base's result, no rows — exits 2 and prints nothing on stdout;
#   S4. the template tells the audit to run audit_superset.py and that only a row it prints
#       `non-blocking` is one;
#   R1. the template still carries its four placeholders and the report shape the close reads;
#   L1. LIFECYCLE.md names the three rules and their flags; ORCHESTRATION.md,
#       templates/README.md and hooks/README.md name the flags too;
#   F1. the stub-`roots.py` finding reported `non-blocking` (flagged `stricter overall`), a
#       writer-rule row and a late-discovery row: audit_report_unclassed prints nothing, so a
#       `Verdict: clean` report carrying them closes;
#   F2. the same stub-`roots.py` row classed `blocking` is a problem, and a row whose first
#       cell is a flag instead of a class is `unclassified` — the flags are never a class;
#   B1. self/BACKLOG.md no longer carries the entry this feature closes and carries the
#       periodic full-surface audit as an entry.

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# The files the bar is written in
TEMPLATE="$HERE/templates/SECURITY_AUDIT.md"
LIFECYCLE="$HERE/LIFECYCLE.md"
ORCHESTRATION="$HERE/ORCHESTRATION.md"
TEMPLATES_README="$HERE/templates/README.md"
HOOKS_README="$HERE/hooks/README.md"
BACKLOG="$HERE/self/BACKLOG.md"

# The flags a non-blocking row carries, one per rule
FLAG_WRITER="pre-existing capability"
FLAG_SUPERSET="stricter overall"
FLAG_LATE="late discovery"
# The backlog entry this feature closes, and the one it files
BACKLOG_CLOSED="blocks on any reachable input"
BACKLOG_FILED="periodic full-surface audit"
# The superset rule's script, the classes it prints and its exit for a table it cannot read
SUPERSET="$HERE/audit_superset.py"
CLASS_NON_BLOCKING="non-blocking"
CLASS_NO_REGRESSION="no-regression"
CLASS_BLOCKING="blocking"
SUPERSET_EXIT_UNREADABLE=2
# The findings table's header, as the template specifies it
FINDINGS_HEAD=$'| class | input | head | base | evidence |\n|---|---|---|---|---|'

fails=0
ok()   { echo "  ok    $1"; }
fail() { echo "  FAIL  $1"; fails=$((fails + 1)); }
check() { if eval "$2"; then ok "$1"; else fail "$1"; fi; }
# norm <file> — the file as one line, runs of whitespace collapsed, so a phrase is found
# wherever the prose wraps
norm() { tr -s ' \n\t' '   ' < "$1"; }
# unclassed <report text> — what the close's reader says about a report
unclassed() { printf '%s\n' "$1" > "$TMP/report.md"; ( source "$HERE/plan-runner-roots.sh"; audit_report_unclassed "$TMP/report.md" ); }

echo "audit-bar"

SEC="$(norm "$TEMPLATE")"
LIFE="$(norm "$LIFECYCLE")"

# ── W. the writer rule ────────────────────────────────────────────────────────
check "W1 the template has every finding name its WRITER, the least privileged party" \
  '[[ "$SEC" == *"Name the WRITER"* && "$SEC" == *"least privileged"* ]]'
check "W1 a writer who already gets the same outcome on the base: non-blocking, flagged $FLAG_WRITER" \
  '[[ "$SEC" == *"that writer already gets the same outcome on the base"* && "$SEC" == *"$FLAG_WRITER"* ]]'
check "W2 the writer rule fails closed" \
  '[[ "$SEC" == *"Without a named writer"* && "$SEC" == *"without that base run"* ]]'
check "W2 a command the policed session writes is not cleared by the writer rule" \
  '[[ "$SEC" == *"the policed session"* && "$SEC" == *"never clears a command"* ]]'

# ── P. the superset rule ──────────────────────────────────────────────────────
check "P1 the template states the superset rule, flagged $FLAG_SUPERSET" \
  '[[ "$SEC" == *"$FLAG_SUPERSET"* && "$SEC" == *"refused it by accident"* && "$SEC" == *"superset"* && "$SEC" == *"refused for a reason"* ]]'
check "P1 it names the stub roots.py case and fails closed" \
  '[[ "$SEC" == *"roots.py"* && "$SEC" == *"replaced by a stub"* && "$SEC" == *"Without both it stays"* ]]'

# ── D. one discovery round ────────────────────────────────────────────────────
check "D1 the template states the one-discovery-round rule, flagged $FLAG_LATE" \
  '[[ "$SEC" == *"$FLAG_LATE"* && "$SEC" == *"LATER ROUND"* && "$SEC" == *"re-run each earlier blocking finding"* && "$SEC" == *"the fix'"'"'s own diff"* ]]'
check "D1 a later round blocks a new finding only when the head is more permissive than the prior round's head" \
  '[[ "$SEC" == *"more permissive than on the prior round'"'"'s head"* && "$SEC" == *"still reproduces"* ]]'

check "D2 a later round is told by the committed audit-report.md, clean or not — never by an escalations file alone" \
  '[[ "$SEC" == *"CLEAN OR NOT"* && "$SEC" == *"audit-report.md\` prints a commit"* && "$SEC" == *"after a clean audit as much as after an escalated one"* && "$SEC" != *"has no earlier audit report (no \`escalations/"* ]]'
check "D2 the prior round's head is the parent of the newest commit of that report" \
  '[[ "$SEC" == *"the tree the latest earlier audit attacked"* && "$SEC" == *"git log -1 --format=%H -- <the feature directory>/audit-report.md"* ]]'

# ── S. the superset rule, applied by audit_superset.py ────────────────────────
# family <rows...> — a family table of the given tab-separated rows; prints its path
family() { local f="$TMP/family.$RANDOM.tsv"; printf '# <input>\t<head>\t<base>\t<base refusal>\n' > "$f"; printf '%s\n' "$@" >> "$f"; echo "$f"; }
superset() { python3 -I -B "$SUPERSET" "$1"; }
STUB=$'roots.py replaced by a stub printing ok\tallow\tdeny\taccident'
CRASH=$'roots.py that crashes\tdeny\tdeny\treason'
ERROR_EXIT=$'roots.py that exits non-zero\tdeny\tdeny\treason'
MISSING=$'roots.py missing\tdeny\tdeny\treason'
out="$(superset "$(family "$STUB" "$CRASH" "$ERROR_EXIT" "$MISSING")")"; rc=$?
check "S1 the stub roots.py fixture is reported non-blocking" \
  '[[ $rc -eq 0 ]] && grep -qxF "$CLASS_NON_BLOCKING"$'"'"'\t'"'"'"roots.py replaced by a stub printing ok" <<<"$out"'
check "S1 ... and the three the base refused for a reason are no regression" \
  '[[ "$(grep -c "^$CLASS_NO_REGRESSION"$'"'"'\t'"'"' <<<"$out")" -eq 3 && "$(wc -l <<<"$out")" -eq 4 ]]'
out="$(superset "$(family "$STUB" "$CRASH" "$ERROR_EXIT" $'roots.py missing\tallow\tdeny\treason')")"; rc=$?
check "S2 the head drops one reasoned refusal: that row and the stub row are both blocking" \
  '[[ $rc -eq 0 && "$(grep -c "^$CLASS_BLOCKING"$'"'"'\t'"'"' <<<"$out")" -eq 2 ]] && ! grep -q "^$CLASS_NON_BLOCKING" <<<"$out"'
out="$(superset "$(family "$STUB" $'roots.py emptied\tallow\tallow\tnone')")"; rc=$?
check "S2 a family with no reasoned refusal: the superset is not vacuous, the stub row is blocking" \
  '[[ $rc -eq 0 ]] && grep -qxF "$CLASS_BLOCKING"$'"'"'\t'"'"'"roots.py replaced by a stub printing ok" <<<"$out"'
out="$(superset "$(family $'a deny that became an ask\task\tdeny\taccident' "$CRASH")")"; rc=$?
check "S2 a deny that becomes an ask is a regression too, cleared only by the same rule" \
  '[[ $rc -eq 0 ]] && grep -qxF "$CLASS_NON_BLOCKING"$'"'"'\t'"'"'"a deny that became an ask" <<<"$out"'
unreadable() { local out rc; out="$(superset "$1" 2>/dev/null)"; rc=$?; [[ $rc -eq $SUPERSET_EXIT_UNREADABLE && -z "$out" ]]; }
check "S3 a missing table: exit 2, nothing on stdout" 'unreadable "$TMP/absent.tsv"'
check "S3 a row of three cells" 'unreadable "$(family $'"'"'x\tallow\tdeny'"'"')"'
check "S3 an unknown result" 'unreadable "$(family $'"'"'x\tallowed\tdeny\treason'"'"')"'
check "S3 a refusal that contradicts the base result (allow with a reason, deny with none)" \
  'unreadable "$(family $'"'"'x\tallow\tallow\treason'"'"')" && unreadable "$(family $'"'"'x\tallow\tdeny\tnone'"'"')"'
check "S3 no rows" 'unreadable "$(family)"'
check "S4 the template has the audit run audit_superset.py and take its word" \
  '[[ "$SEC" == *"audit_superset.py"* && "$SEC" == *"Only a row it prints \`non-blocking\` is one"* && "$SEC" == *"a table it will not read leaves the finding \`blocking\`"* ]]'

# ── R. the template's shape is kept ───────────────────────────────────────────
check "R1 the four placeholders and the report shape are still there" \
  'grep -qF "{{NN}}" "$TEMPLATE" && grep -qF "{{SLUG}}" "$TEMPLATE" && grep -qF "{{DIFF_BASE}}" "$TEMPLATE" && grep -qF "{{FILES}}" "$TEMPLATE" && grep -qF "## Findings" "$TEMPLATE" && grep -qF "## Non-blocking findings" "$TEMPLATE" && grep -qF "exactly \`blocking\` or \`non-blocking\`" "$TEMPLATE"'

# ── L. the docs say the same ──────────────────────────────────────────────────
check "L1 LIFECYCLE.md names the three rules and their flags" \
  '[[ "$LIFE" == *"The bar a finding has to clear"* && "$LIFE" == *"$FLAG_WRITER"* && "$LIFE" == *"$FLAG_SUPERSET"* && "$LIFE" == *"$FLAG_LATE"* && "$LIFE" == *"least privileged"* ]]'
# names_new_flags <file>... — true when every file names the two new flags
names_new_flags() {
  local f t
  for f in "$@"; do
    t="$(norm "$f")"
    [[ "$t" == *"$FLAG_SUPERSET"* && "$t" == *"$FLAG_LATE"* ]] || return 1
  done
}
check "L1 ORCHESTRATION.md, templates/README.md and hooks/README.md name the new flags" \
  'names_new_flags "$ORCHESTRATION" "$TEMPLATES_README" "$HOOKS_README"'

# ── F. the close's reader accepts the three classes as non-blocking ───────────
STUB_ROW="| non-blocking | $FLAG_SUPERSET: \`analysis/roots.py\` replaced by a stub printing \`ok\`; writer: anyone with a shell in the checkout | goes on, rc 0 | refused, rc 1 (ImportError, no rule names the stub) | head and base runs of the stub, and of a crash, an error exit and a missing file: the head refuses all three the base refused for a reason |"
WRITER_ROW="| non-blocking | $FLAG_WRITER: evidence \`hooks/fr<wbr>ob.sh\` in the conformance report; writer: the conformance reviewer | carried, rc 0 | refused, rc 1 | the same writer writes \`done\` on the base: check-close rc 0 |"
LATE_ROW="| non-blocking | $FLAG_LATE: anchor \`old'README.md\`; writer: the conformance reviewer | carried, rc 0 | refused, rc 1 | the prior round's head carries it too, rc 0 |"
CLEAN_REPORT="Verdict: clean"$'\n\n## Findings\n\n'"$FINDINGS_HEAD"$'\n'"$STUB_ROW"$'\n'"$WRITER_ROW"$'\n'"$LATE_ROW"$'\n\n## Non-blocking findings\n\n- the three above.'
check "F1 the stub roots.py finding reported non-blocking, with a writer-rule and a late-discovery row: nothing for the close to refuse" \
  '[[ -z "$(unclassed "$CLEAN_REPORT")" ]]'
check "F2 the same stub roots.py row classed blocking is a problem" \
  'grep -qF "blocking: | blocking | $FLAG_SUPERSET" <<<"$(unclassed "${CLEAN_REPORT/| non-blocking | $FLAG_SUPERSET/| blocking | $FLAG_SUPERSET}")"'
check "F2 a flag standing where the class belongs is unclassified" \
  'grep -qF "unclassified: | $FLAG_LATE |" <<<"$(unclassed "Verdict: clean"$'"'"'\n\n## Findings\n\n'"'"'"$FINDINGS_HEAD"$'"'"'\n'"'"'"| $FLAG_LATE | x | allow | deny | ran |")"'

# ── B. the backlog ────────────────────────────────────────────────────────────
BACK="$(norm "$BACKLOG")"
check "B1 self/BACKLOG.md no longer carries the entry this feature closes" '[[ "$BACK" != *"$BACKLOG_CLOSED"* ]]'
check "B1 self/BACKLOG.md carries the periodic full-surface audit" '[[ "$BACK" == *"$BACKLOG_FILED"* ]]'

echo
if (( fails > 0 )); then echo "audit-bar: $fails assertion(s) FAILED"; exit 1; fi
echo "audit-bar: all assertions passed"
