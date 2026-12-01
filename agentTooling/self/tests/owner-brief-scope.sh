#!/usr/bin/env bash
set -uo pipefail

# Self-test for the owner brief's Scope section and the owner's rulings
# (self/features/owner-brief-scope/; LIFECYCLE.md → "The owner's brief and the conformance
# check"). Run by self/gate.sh, or by hand: bash self/tests/owner-brief-scope.sh
#
# The fixture is brief-conformance.sh's: a throwaway agentTooling checkout (the real scripts,
# analysis/ and hooks/ copied in) with a bare origin whose forge identity is a GitHub URL, a
# stub `claude` (a launch with `--tools ""` is the conformance check, prompt on stdin, answer
# from $CONF_SRC; any other is a review, prompt as the last argument, report from
# $REVIEW_SRC) and a stub `gh` that remembers a PR per branch and records each title and
# body. The real feature-start.sh, run-review.sh, feature-close.sh, feature-capture.sh,
# self/pr.sh and forge.sh run. No model, no network.
#
# Asserts:
#   U1. conformance.py items: a lazily numbered list (`1.` / `1.`) is numbered by position
#       (1, 2), from its first item's number (6, 7, 8); a brief whose ids still collide (two
#       lists, two headings with one number) is refused, exit 4, naming the id; a fence is
#       one CommonMark reads, in `items` and `scope` alike (U1f-U1h, conformance-parser-
#       hardening item 1);
#   U2. conformance.py scope: one `<id> <class> <title>` row per item; `items` prints the
#       owned ones only; the Scope heading is no item, at any heading level; a brief with no
#       Scope section exits 5 with every item owned, and `items` still prints them all; a
#       brief with no numbered item is one owned item whose Scope lists need no ids (prose
#       bullets, `Process items`, a dated Scope heading); a ruling takes no item out of the
#       judging — `items` and `scope` take no --rulings at all (round 2);
#   U3. ... and refuses, exit 4, naming the id or the list: an item in no list, in two
#       lists, an id the brief does not define, a missing list, no owned item, two Scope
#       sections, a list repeated by a bullet indented up to three spaces (audit X1), a label
#       the parser did not read as a list — numbered, a paragraph, nested, quoted, and the
#       eight spellings D6-D12, D14 (conformance-parser-hardening item 3); a number inside
#       prose is no id;
#   U4. conformance.py check-close: a not-owed or process item is not required in either
#       table and its OWN row that is not done is no problem; an owned item conformance
#       does not mark done is a problem unless --rulings names it with a reason — then the
#       close does not refuse on it whatever either table says, `not done` included; a
#       review row is cleared only as the owner item's own row (its id alone, or its id and
#       title): a plan line numbered like a not-owed, process or ruled item is refused like
#       any row that is not done (audit finding C); a result of `ruled` is no result; a
#       ruling with no reason, with nobody named, or on an id the brief does not define is a
#       problem;
#   U5. conformance.py rulings / pr-body / summary: the rows of a rulings table; with
#       OWNER_RULINGS the `## Needs your decision` section lists each ruled item with what
#       the conformance check actually answered for it, the provenance
#       OWNER_RULINGS_PROVENANCE carries and then its ruling, reason and who ruled
#       (self/features/owner-decisions-section/), and reads non-empty; without it the body is byte
#       for byte what it was; the summary counts every owned item by what the check said;
#   S1. feature-start.sh --owner-brief refuses a brief with no Scope section, and one whose
#       Scope leaves an item in no list, before anything is written; a valid one starts;
#   R1. the round: both prompts list the owned items only and name the others as not
#       judged; the summary counts the owned items;
#   K1. the close refuses on the owned item conformance marks partial, and says nothing of
#       the not-owed item it marks not done or the process item it has no row for;
#   T1. a rulings.md committed after the judged head under any subject but `<slug>:
#       rulings`, or under it with another file beside it, is refused as an unreviewed
#       change; one with a row that has no reason is refused naming the row;
#   K2. with `<slug>: rulings` naming the item and a reason the SAME round closes: one PR,
#       titled `[deviations] <slug>`, its decisions section naming the ruled item, the
#       reason, the conformance check's own answer for it (`partial`) and the commit that
#       last wrote rulings.md (short sha, subject, author, its Claude-Session trailer), and
#       report.json on the pushed branch under `<slug>: cost records`;
#   R2. the next round hands rulings.md to the conformance check and to the review as a
#       record and still puts the ruled item to BOTH as an item to judge — no prompt says a
#       ruling means "do not judge"; the check answers `not done` for it, the summary counts
#       that, and the close still goes on, marked, the PR saying `not done` beside the ruling;
#   A1. the audit's finding A, a forged ruling: a build commit writes rulings.md for an
#       owned item among its other files. The round runs and judges that item like any
#       other; a row only the working tree holds (hidden with `--assume-unchanged`, audit
#       B1) reaches neither prompt — they are handed git's copy at HEAD; the close goes on
#       and the PR lists the ruling with the check's real verdict (`partial`) and the build
#       commit as its provenance (sha, subject, author, no Claude-Session trailer);
#   W1. the ask rule: hooks/wire-settings.py writes an Edit ask rule for a feature's
#       rulings.md in both layouts (`plans/features/*/rulings.md`, and under --self
#       `self/features/*/rulings.md`), spelled with plan-runner-roots.sh's file name; the
#       tracked .claude/settings.json carries it and `--self --check` is green; and
#       hooks/README.md and LIFECYCLE.md state the rule and its bypassPermissions limit;
#   L1. a brief with no Scope that arrives by a later commit: run-review.sh and the close
#       each print one note and judge every item, as before; one with an invalid Scope is
#       refused by run-review.sh before anything runs.

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/owner-brief-scope.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
TMP="$(cd "$TMP" && pwd -P)"
export RATES_LIVE_LOOKUP=off  # pricing.py never fetches LiteLLM here (self/tests/README.md)
export RATES_CHECK_SOURCE="$HERE/self/tests/fixtures/pricing/litellm-sample.json"
export AGENTTOOLING_PROFILE=local
unset CLAUDE_CODE_REMOTE CLAUDE_CODE_SESSION_ID GATE_RESUME PR_AUTO_MERGE OWNER_RULINGS OWNER_RULINGS_PROVENANCE AUDIT_OPEN_FINDINGS

# The fixture
SLUG="scoped"
LEGACY_SLUG="legacy"
FORGE_URL="https://github.com/scope-owner/agentTooling.git"
FEATURE_REL="self/features/$SLUG"
OWNER_BRIEF_FILE="OWNER_BRIEF.md"
RULINGS_FILE="rulings.md"
REVIEW_STEM="01-review-opus"
ACCEPTANCE_HEAD="## Acceptance"
DEVIATIONS_HEAD="## Deviations from the brief"
# The section conformance.py composes for the owner, and how a ruling's line opens in it
# (self/features/owner-decisions-section/): the check's answer and the provenance stand
# before the row's own cells there
DECISIONS_HEAD="## Needs your decision"
RULING_LINE='^- \*\*ruling\*\* — item'
MARKED_TITLE="[deviations] $SLUG"
RULING_REASON="RULING-REASON-A-README-LINE-IS-ENOUGH"
RULED_BY="the owner, relayed by the coordinator"
SESSION_MODEL="claude-sonnet-5"
BUILD_SESSION="bbbbbbbb-0000-0000-0000-000000000001"
# conformance.py's exit codes for a refused brief, for one with no Scope section, and for a
# call it cannot read as one of its subcommands
BRIEF_REFUSED_RC=4
NO_SCOPE_RC=5
USAGE_RC=2
# The provenance of rulings.md in the PR (round 2): the variable conformance.py pr-body reads
# it from, the trailer a Claude Code session's commit carries, a session the fixture's
# rulings commit names, what the listing says of a commit with no such trailer, and the
# fixture's commit author
PROVENANCE_ENV_NAME="OWNER_RULINGS_PROVENANCE"
SESSION_TRAILER="Claude-Session"
RULINGS_SESSION="https://claude.ai/code/session_ownerbriefscopefixture"
NO_SESSION_TEXT="no $SESSION_TRAILER trailer"
AUTHOR_NAME="owner brief scope test"
UNIT_PROVENANCE="commit abc1234 'scoped: rulings' by $AUTHOR_NAME"
# The audit's finding A (A1): the reason a build's forged ruling gives, and the mark of a row
# only the working tree holds
FORGED_REASON="FORGED-REASON-THE-BUILD-SAYS-SO"
HIDDEN_ROW_MARK="HIDDEN-WORKING-TREE-ROW"
# The ask rule (W1): the settings file wire-settings.py writes, and the caveat both docs state
SETTINGS_REL=".claude/settings.json"
BYPASS_MODE="bypassPermissions"

fails=0
LAST_OUT=""
ok()   { echo "  ok    $1"; }
fail() { echo "  FAIL  $1"; fails=$((fails + 1)); if [[ -n "$LAST_OUT" ]]; then printf '%s\n' "$LAST_OUT" | tail -n 25 | sed 's/^/        | /'; fi; }
check() { LAST_OUT="${out:-}"; if eval "$2"; then ok "$1"; else fail "$1"; fi; }
out=""
gitq() { git -C "$1" "${@:2}" >/dev/null 2>&1; }

echo "owner-brief-scope"

# ── U: conformance.py alone ────────────────────────────────────────────────────
CP="$HERE/conformance.py"
U="$TMP/unit"; mkdir -p "$U"
flat() { tr '\t\n' '~|'; }

printf '# Request\n\n1. **Add A.** The first.\n1. **Add B.** The second.\n' > "$U/lazy.md"
check "U1a. items: a lazily numbered list (1. / 1.) prints ids 1 and 2" \
  '[[ "$(python3 -B "$CP" items "$U/lazy.md" | flat)" == "1~Add A.|2~Add B.|" ]]'
printf '6. Sixth\n6. Seventh\n\n6. Eighth\n' > "$U/lazy-six.md"
check "U1b. items: numbered by position from the first item's number (6, 7, 8), across a blank line" \
  '[[ "$(python3 -B "$CP" items "$U/lazy-six.md" | flat)" == "6~Sixth|7~Seventh|8~Eighth|" ]]'
printf '1. One\n2. Two\n\nA paragraph between two lists.\n\n1. Again one\n' > "$U/two-lists.md"
out="$(python3 -B "$CP" items "$U/two-lists.md" 2>&1)"; rc=$?
check "U1c. items: two lists that both start at 1 collide and the brief is refused, naming the id (got $rc)" \
  '[[ $rc -eq $BRIEF_REFUSED_RC ]] && grep -q "id 1 " <<<"$out" && grep -q "Again one" <<<"$out"'
printf '## 1. A\n\n## 1. B\n' > "$U/dup-headings.md"
out="$(python3 -B "$CP" items "$U/dup-headings.md" 2>&1)"; rc=$?
check "U1d. items: two headings with one number are refused, naming the id (got $rc)" \
  '[[ $rc -eq $BRIEF_REFUSED_RC ]] && grep -q "id 1 " <<<"$out"'
printf '1. One\n   continued\nlazy continuation\n2. Two\n' > "$U/lazy-cont.md"
check "U1e. items: a continuation line straight under an item does not end its list" \
  '[[ "$(python3 -B "$CP" items "$U/lazy-cont.md" | cut -f1 | tr "\n" " ")" == "1 2 " ]]'
# U1f-U1h (conformance-parser-hardening, item 1): a fence as CommonMark reads one, in the
# item and Scope parsers alike
printf '## 1. A\n\n````\n## 2. Fake\n```\n~~~\n## 3. Fake\n````\n\n## 2. B\n' > "$U/fenced-items.md"
check "U1f. items: a four-backtick fence, which neither three backticks nor ~~~ close, hides the headings in it" \
  '[[ "$(python3 -B "$CP" items "$U/fenced-items.md" | flat)" == "1~A|2~B|" ]]'
printf '## 1. A\n\n    ```\n## 2. B\n    ```\n' > "$U/indented-fence-items.md"
check "U1g. items: a run of backticks four spaces in opens no fence, so the heading after it is an item" \
  '[[ "$(python3 -B "$CP" items "$U/indented-fence-items.md" | flat)" == "1~A|2~B|" ]]'
printf '## 1. A\n\n    ~~~\n## Scope\n\n- **Owned:** 1.\n- **Not owed:** none.\n- **Process:** none.\n    ~~~\n' > "$U/indented-fence-scope.md"
python3 -B "$CP" scope "$U/indented-fence-scope.md" >/dev/null 2>&1; rc=$?
printf '## 1. A\n\n~~~\n```\n## Scope\n\n- **Owned:** 1.\n~~~\n' > "$U/fenced-scope.md"
python3 -B "$CP" scope "$U/fenced-scope.md" >/dev/null 2>&1; rc_fenced=$?
check "U1h. scope: a Scope section under a four-space pseudo-fence is read (got $rc); one inside a ~~~ fence that backticks do not close is not (got $rc_fenced)" \
  '[[ $rc -eq 0 && $rc_fenced -eq $NO_SCOPE_RC ]]'

scoped_brief() {  # scoped_brief <file> <scope lines> — four numbered headings and a Scope section
  printf '# Request\n\n### 1. Add the command\n\nText.\n\n### 2. Document it\n\n### 3. Measure the fleet\n\n### 4. Start and close the feature\n\n## Scope\n\n%s\n' "$2" > "$1"
}
GOOD_SCOPE=$'- **Owned:** 1, 2.\n- **Not owed:** 3 — the fleet measurement is the metrics\n  feature'"'"$'s, see its 2 design notes.\n- **Process:** 4.'
scoped_brief "$U/scoped.md" "$GOOD_SCOPE"
out="$(python3 -B "$CP" scope "$U/scoped.md" 2>&1)"; rc=$?
check "U2a. scope: one row per item with its class; the Scope heading is no item; a number inside prose is no id (got $rc)" \
  '[[ $rc -eq 0 ]] && [[ "$(flat <<<"$out")" == "1~owned~Add the command|2~owned~Document it|3~not owed~Measure the fleet|4~process~Start and close the feature|" ]]'
check "U2b. items: only the owned items" \
  '[[ "$(python3 -B "$CP" items "$U/scoped.md" | flat)" == "1~Add the command|2~Document it|" ]]'
printf '1. **Add A.**\n1. **Add B.**\n\n#### Scope ####\n\n* Owned: 1 and 2\n* not owed: none\n* PROCESS: nothing\n' > "$U/scoped-list.md"
out="$(python3 -B "$CP" scope "$U/scoped-list.md" 2>&1)"; rc=$?
check "U2c. scope: a list brief, a Scope heading at another level, plain labels in any case, 'and' between ids (got $rc)" \
  '[[ $rc -eq 0 ]] && [[ "$(flat <<<"$out")" == "1~owned~Add A.|2~owned~Add B.|" ]]'
printf '### 1. A\n\n### 2. B\n' > "$U/no-scope.md"
out="$(python3 -B "$CP" scope "$U/no-scope.md" 2>/dev/null)"; rc=$?
check "U2d. scope: no Scope section exits $NO_SCOPE_RC with every item owned (got $rc)" \
  '[[ $rc -eq $NO_SCOPE_RC ]] && [[ "$(flat <<<"$out")" == "1~owned~A|2~owned~B|" ]]'
check "U2e. ... saying so on stderr, and items still prints them all, exit 0" \
  '{ python3 -B "$CP" scope "$U/no-scope.md" 2>&1 >/dev/null || true; } | grep >/dev/null "no .## Scope. section" && [[ "$(python3 -B "$CP" items "$U/no-scope.md" | flat)" == "1~A|2~B|" ]]'

rulings_file() {  # rulings_file <file> <rows>
  printf '# Owner rulings\n\n## Rulings\n\n| Item | Ruling | Reason | Ruled by |\n|---|---|---|---|\n%s\n' "$2" > "$1"
}
rulings_file "$U/rulings.md" "| 2 | accepted as it stands | $RULING_REASON | $RULED_BY |"
python3 -B "$CP" items "$U/scoped.md" --rulings "$U/rulings.md" >/dev/null 2>&1; rc_items=$?
python3 -B "$CP" scope "$U/scoped.md" --rulings "$U/rulings.md" >/dev/null 2>&1; rc_scope=$?
check "U2f. a ruling takes no item out of the judging: items and scope take no --rulings (usage, got $rc_items and $rc_scope)" \
  '[[ $rc_items -eq $USAGE_RC && $rc_scope -eq $USAGE_RC ]]'
printf '# Request\n\nBuild the metrics, as described.\n\n## Scope (orchestrator, 2026-11-21)\n\n- **Owned:** the metrics, per run and per project, their API and their 3 tests.\n- **Not owed:** any change to the stored records. The measurement (item 4) is another feature'"'"'s.\n- **Process items** (start, gate, review, close) are not acceptance items.\n' > "$U/unnumbered.md"
out="$(python3 -B "$CP" scope "$U/unnumbered.md" 2>&1)"; rc=$?
check "U2g. scope: a brief with no numbered item is one owned item, and its Scope lists need no ids (got $rc)" \
  '[[ $rc -eq 0 ]] && [[ "$(flat <<<"$out")" == "1~owned~the owner'"'"'s request|" ]]'
printf '# Request\n\nBuild the metrics.\n\n## Scope\n\n- **Owned:** the metrics.\n- **Not owed:** the rest.\n' > "$U/unnumbered-short.md"
python3 -B "$CP" scope "$U/unnumbered-short.md" >/dev/null 2>&1; rc=$?
check "U2h. ... but it still needs all three lists (got $rc)" '[[ $rc -eq $BRIEF_REFUSED_RC ]]'

scope_refused() {  # scope_refused <label> <scope lines> <pattern the refusal must hold>
  local pattern="$3"
  scoped_brief "$U/bad.md" "$2"
  out="$(python3 -B "$CP" scope "$U/bad.md" 2>&1)"; rc=$?
  check "U3. scope refused: $1 (got $rc)" '[[ $rc -eq $BRIEF_REFUSED_RC ]] && grep -qE "$pattern" <<<"$out"'
  python3 -B "$CP" items "$U/bad.md" >/dev/null 2>&1; rc=$?
  check "U3. ... and items refuses the same brief (got $rc)" '[[ $rc -eq $BRIEF_REFUSED_RC ]]'
}
scope_refused "an item in no list" $'- **Owned:** 1, 2.\n- **Not owed:** 3.\n- **Process:** none.' "item 4 .*in no "
scope_refused "an item in two lists" $'- **Owned:** 1, 2, 3.\n- **Not owed:** 3.\n- **Process:** 4.' "item 3 .*(owned.*not owed|two)"
scope_refused "an id the brief does not define" $'- **Owned:** 1, 2, 9.\n- **Not owed:** 3.\n- **Process:** 4.' "9 .*(not an item|does not define|no item)"
scope_refused "a missing list" $'- **Owned:** 1, 2, 3, 4.\n- **Not owed:** none.' "[Pp]rocess"
scope_refused "no owned item" $'- **Owned:** none.\n- **Not owed:** 1, 2, 3.\n- **Process:** 4.' "no (owned )?item"
scope_refused "a list written twice" $'- **Owned:** 1, 2.\n- **Owned:** 3.\n- **Not owed:** none.\n- **Process:** 4.' "[Oo]wned.*(twice|more than once|2)"
scope_refused "a list repeated by a bullet indented two spaces, which a renderer shows at the same level (audit X1)" \
  $'  - **Owned:** 1, 2.\n- **Owned:** 1.\n- **Not owed:** 2, 3.\n- **Process:** 4.' "[Oo]wned.*(twice|more than once|2)"
scope_refused "... or three" $'- **Owned:** 1.\n   - **Not owed:** none.\n- **Not owed:** 2, 3.\n- **Process:** 4.' "[Nn]ot owed.*(twice|more than once|2)"
# A label the parser does not read as a list still renders (owner-brief-scope's audit X6/X7;
# self/features/conformance-carry-forward/): refused wherever a line of the section carries one
scope_refused "a numbered-list Owned decoy above the real bullets (audit X6)" \
  $'1. **Owned:** 1, 2, 3.\n\n- **Owned:** 1, 2.\n- **Not owed:** 3.\n- **Process:** 4.' "[Oo]wned.*label.*not read"
scope_refused "a plain-paragraph Owned decoy (audit X7)" \
  $'Owned: 1, 2, 3.\n\n- **Owned:** 1, 2.\n- **Not owed:** 3.\n- **Process:** 4.' "[Oo]wned.*label.*not read"
scope_refused "a Not owed decoy on a bullet nested four spaces deep" \
  $'- **Owned:** 1, 2.\n    - **Not owed:** none.\n- **Not owed:** 3.\n- **Process:** 4.' "[Nn]ot owed.*label.*not read"
scope_refused "a Process decoy behind a blockquote marker" \
  $'> **Process:** none.\n\n- **Owned:** 1, 2.\n- **Not owed:** 3.\n- **Process:** 4.' "[Pp]rocess.*label.*not read"
# The eight spellings conformance-carry-forward's audit 01 found the rule did not see (D6-D12,
# D14; self/features/conformance-parser-hardening/, item 3): each renders as a label list the
# parser never read, and each refuses, beside a well-formed Scope
DECOY_REFUSAL="[Oo]wned.*label.*not read"
scope_refused "a fullwidth colon (D6)" "$GOOD_SCOPE"$'\n**Owned**\xef\xbc\x9a2.' "$DECOY_REFUSAL"
scope_refused "an HTML tag around the label (D7)" "$GOOD_SCOPE"$'\n<b>Owned:</b> 2.' "$DECOY_REFUSAL"
scope_refused "a zero-width space inside the label (D8)" "$GOOD_SCOPE"$'\n- Ow\xe2\x80\x8bned: 2.' "$DECOY_REFUSAL"
scope_refused "single-asterisk emphasis (D9)" "$GOOD_SCOPE"$'\n- *Owned:* 2.' "$DECOY_REFUSAL"
scope_refused "a table row (D10)" "$GOOD_SCOPE"$'\n\n| Owned: | 2 |' "$DECOY_REFUSAL"
scope_refused "a heading, the one that ends the section (D11)" "$GOOD_SCOPE"$'\n\n### Owned: 2' "$DECOY_REFUSAL"
scope_refused "a task marker (D12)" "$GOOD_SCOPE"$'\n- [x] **Owned:** 2.' "$DECOY_REFUSAL"
scope_refused "a backslash-escaped list marker (D14)" "$GOOD_SCOPE"$'\n\\- **Not owed:** 2.' "[Nn]ot owed.*label.*not read"
scoped_brief "$U/wrapped.md" $'- **Owned:** 1, 2.\n- **Not owed:** 3 — the measurement, which is\n  owned by another feature and process there.\n- **Process:** 4.'
python3 -B "$CP" scope "$U/wrapped.md" >/dev/null 2>&1; rc=$?
check "U3. a wrapped bullet line that merely uses the words, with no label and colon opening it, is no decoy (got $rc)" '[[ $rc -eq 0 ]]'

# The round budget (self/features/conformance-carry-forward/): an optional fourth bullet
scoped_brief "$U/budget.md" "$GOOD_SCOPE"$'\n- **Round budget:** cap 3, extra 2 docs-only or merge-only.'
out="$(python3 -B "$CP" round-budget "$U/budget.md" 2>&1)"; rc=$?
check "U3r. round-budget: a declared budget prints its cap and its extra rounds (got $rc: $out)" '[[ $rc -eq 0 && "$out" == $'"'"'3\t2'"'"' ]]'
check "U3s. ... and the brief's scope reads as before" '[[ "$(python3 -B "$CP" scope "$U/budget.md" | flat)" == "$(python3 -B "$CP" scope "$U/scoped.md" | flat)" ]]'
out="$(python3 -B "$CP" round-budget "$U/scoped.md" 2>&1)"; rc=$?
check "U3t. round-budget: a brief that declares none prints nothing, exit 0 (got $rc)" '[[ $rc -eq 0 && -z "$out" ]]'
out="$(python3 -B "$CP" round-budget "$U/no-scope.md" 2>&1)"; rc=$?
check "U3u. round-budget: a brief with no Scope section declares none (got $rc)" '[[ $rc -eq 0 && -z "$out" ]]'
scope_refused "a round budget with no numbers" "$GOOD_SCOPE"$'\n- **Round budget:** a few docs rounds.' "[Rr]ound budget"
scope_refused "a round budget with one number" "$GOOD_SCOPE"$'\n- **Round budget:** cap 3.' "[Rr]ound budget"
scope_refused "a round budget with three numbers" "$GOOD_SCOPE"$'\n- **Round budget:** cap 3, extra 2, then 1.' "[Rr]ound budget"
scope_refused "a round budget with a cap of 0" "$GOOD_SCOPE"$'\n- **Round budget:** cap 0, extra 1.' "[Rr]ound budget"
scope_refused "a round budget that is not small" "$GOOD_SCOPE"$'\n- **Round budget:** cap 3, extra 9.' "[Rr]ound budget.*(small|at most)"
scope_refused "a round budget whose cap is past any real round count (audit 01, BA)" "$GOOD_SCOPE"$'\n- **Round budget:** cap 99999999999999999999, extra 0.' "[Rr]ound budget.*cap"
scope_refused "a round budget written twice" "$GOOD_SCOPE"$'\n- **Round budget:** cap 3, extra 1.\n- **Round budget:** cap 9, extra 3.' "[Rr]ound budget.*more than once"
scope_refused "a round budget decoy in a numbered list" "$GOOD_SCOPE"$'\n1. **Round budget:** cap 9, extra 3.' "[Rr]ound budget.*label.*not read"
python3 -B "$CP" round-budget "$U/bad.md" >/dev/null 2>&1; rc=$?
check "U3v. round-budget refuses a brief scope refuses (got $rc)" '[[ $rc -eq $BRIEF_REFUSED_RC ]]'

scoped_brief "$U/two-scopes.md" "$GOOD_SCOPE"
printf '\n## Scope\n\n- **Owned:** 1, 2, 3, 4.\n- **Not owed:** none.\n- **Process:** none.\n' >> "$U/two-scopes.md"
out="$(python3 -B "$CP" scope "$U/two-scopes.md" 2>&1)"; rc=$?
check "U3. scope refused: two Scope sections (got $rc)" '[[ $rc -eq $BRIEF_REFUSED_RC ]] && grep -qi "scope" <<<"$out"'

# check-close: brief items 1, 2 owned, 3 not owed, 4 process
rows() { printf '| Item | Evidence | Result |\n|---|---|---|\n%s\n' "$1"; }
printf 'Verdict: clean\n\n## Acceptance\n\n%s\n\n## Deviations from the brief\n\nNone\n' "$(rows $'| 1 | a:1 | done |\n| 2 | b:1 | done |')" > "$U/rev.md"
printf '## Conformance\n\n%s\n\n## Out of scope\n\nNone\n' "$(rows $'| 1 | a:1 | done |\n| 2 | b:1 | done |\n| 3 | nothing | not done |')" > "$U/conf-ok.md"
printf '## Conformance\n\n%s\n\n## Out of scope\n\nNone\n' "$(rows $'| 1 | a:1 | done |\n| 2 | b:1 | partial |\n| 3 | nothing | not done |')" > "$U/conf-partial.md"
close_check() { python3 -B "$CP" check-close --owner-brief "$U/scoped.md" --review "${1:-$U/rev.md}" --conformance "${2:-$U/conf-ok.md}" "${@:3}" 2>&1; }
out="$(close_check)"; rc=$?
check "U4a. check-close: a not-owed item marked not done and a process item with no row are no problem (got $rc)" '[[ $rc -eq 0 && -z "$out" ]]'
printf 'Verdict: clean\n\n## Acceptance\n\n%s\n\n## Deviations from the brief\n\nNone\n' "$(rows $'| 1 | a:1 | done |\n| 2 | b:1 | done |\n| 3 | another feature | not done |\n| 4 | the close | partial |')" > "$U/rev-extra.md"
out="$(close_check "$U/rev-extra.md")"; rc=$?
check "U4b. check-close: a not-owed or process item's own review row (its id alone) that is not done is no problem (got $rc)" '[[ $rc -eq 0 && -z "$out" ]]'
# review_with <file> <extra rows> — the clean review table plus rows of the review's own
review_with() {
  printf 'Verdict: clean\n\n## Acceptance\n\n%s\n\n## Deviations from the brief\n\nNone\n' "$(rows $'| 1 | a:1 | done |\n| 2 | b:1 | done |\n'"$2")" > "$1"
}
review_with "$U/rev-titled.md" $'| 3 — Measure the fleet | another feature | not done |\n| `4`: Start and close the feature | the close | partial |'
out="$(close_check "$U/rev-titled.md")"; rc=$?
check "U4n. check-close: ... and so is its own row spelled with its id and title (got $rc)" '[[ $rc -eq 0 && -z "$out" ]]'
review_with "$U/rev-plan3.md" '| 3. plan line: gate green | gate.sh | not done |'
out="$(close_check "$U/rev-plan3.md")"; rc=$?
check "U4o. check-close: a plan line numbered like not-owed item 3 is not that item's row: 'not done' refuses, naming the row (audit C1, got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "acceptance row .3\. plan line: gate green. is .not done." <<<"$out"'
review_with "$U/rev-plan4.md" '| 4 — plan line | gate.sh | partial |'
out="$(close_check "$U/rev-plan4.md")"; rc=$?
check "U4p. check-close: a plan line numbered like process item 4, 'partial', refuses the same way (audit C3, got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "acceptance row .4 — plan line. is .partial." <<<"$out"'
review_with "$U/rev-plan2.md" '| 2. plan line: the docs build | docs.sh | not done |'
out="$(close_check "$U/rev-plan2.md" "$U/conf-partial.md" --rulings "$U/rulings.md")"; rc=$?
check "U4q. check-close: ... and one numbered like RULED item 2 is refused too, the ruling notwithstanding (got $rc)" \
  '[[ $rc -eq 1 ]] && [[ "$(wc -l <<<"$out" | tr -d " ")" == 1 ]] && grep -q "acceptance row .2\. plan line: the docs build. is .not done." <<<"$out"'
check "U4r. check-close: the refusal says how an owner item's row and a plan line's row are spelled" \
  'grep -q "not that item.s own row" <<<"$out"'
out="$(close_check "$U/rev.md" "$U/conf-partial.md")"; rc=$?
check "U4c. check-close: an owned item conformance marks partial is the one problem (got $rc)" \
  '[[ $rc -eq 1 && "$out" == "owner item 2 (Document it): review says done, conformance says partial" ]]'
out="$(close_check "$U/rev.md" "$U/conf-partial.md" --rulings "$U/rulings.md")"; rc=$?
check "U4d. check-close: ... and no problem once --rulings names it with a reason (got $rc)" '[[ $rc -eq 0 && -z "$out" ]]'
printf 'Verdict: clean\n\n## Acceptance\n\n%s\n\n## Deviations from the brief\n\nNone\n' "$(rows $'| 1 | a:1 | done |\n| 2 | b:1 | partial |')" > "$U/rev-partial.md"
out="$(close_check "$U/rev-partial.md" "$U/conf-partial.md" --rulings "$U/rulings.md")"; rc=$?
check "U4e. check-close: the ruling covers the review's row for the item too (got $rc)" '[[ $rc -eq 0 && -z "$out" ]]'
out="$(close_check "$U/rev-partial.md" "$U/conf-partial.md")"; rc=$?
check "U4f. check-close: without it the review's partial row is named (got $rc)" '[[ $rc -eq 1 ]] && grep -q "acceptance row .2. is .partial." <<<"$out"'
rulings_file "$U/rulings-noreason.md" "| 2 | accepted | | $RULED_BY |"
out="$(close_check "$U/rev.md" "$U/conf-partial.md" --rulings "$U/rulings-noreason.md")"; rc=$?
check "U4g. check-close: a ruling with no reason waives nothing and is named (got $rc)" '[[ $rc -ne 0 ]] && grep -q "item 2" <<<"$out" && grep -qi "reason" <<<"$out"'
rulings_file "$U/rulings-nobody.md" "| 2 | accepted | $RULING_REASON | |"
out="$(close_check "$U/rev.md" "$U/conf-partial.md" --rulings "$U/rulings-nobody.md")"; rc=$?
check "U4h. check-close: a ruling that names nobody waives nothing and is named (got $rc)" '[[ $rc -ne 0 ]] && grep -q "item 2" <<<"$out" && grep -qi "ruled by" <<<"$out"'
rulings_file "$U/rulings-other.md" $'| 2 | accepted | '"$RULING_REASON"' | '"$RULED_BY"$' |\n| 9 | accepted | not ours | the owner |'
out="$(close_check "$U/rev.md" "$U/conf-partial.md" --rulings "$U/rulings-other.md")"; rc=$?
check "U4i. check-close: a ruling on an id the brief does not define is a problem, named (got $rc)" '[[ $rc -ne 0 ]] && grep -q "item 9" <<<"$out"'
printf '## Conformance\n\n%s\n\n## Out of scope\n\nNone\n' "$(rows $'| 1 | a:1 | done |\n| 2 | the owner ruled | not done |')" > "$U/conf-notdone.md"
out="$(close_check "$U/rev.md" "$U/conf-notdone.md" --rulings "$U/rulings.md")"; rc=$?
check "U4k. check-close: a ruled item conformance marks 'not done' is cleared all the same (got $rc)" '[[ $rc -eq 0 && -z "$out" ]]'
printf '## Conformance\n\n%s\n\n## Out of scope\n\nNone\n' "$(rows '| 1 | a:1 | done |')" > "$U/conf-norow.md"
out="$(close_check "$U/rev.md" "$U/conf-norow.md" --rulings "$U/rulings.md")"; rc=$?
check "U4s. check-close: ... and one it gave no row at all (got $rc)" '[[ $rc -eq 0 && -z "$out" ]]'
printf '## Conformance\n\n%s\n\n## Out of scope\n\nNone\n' "$(rows $'| 1 | a:1 | done |\n| 2 | the owner ruled | ruled |')" > "$U/conf-ruled.md"
out="$(close_check "$U/rev.md" "$U/conf-ruled.md" --rulings "$U/rulings.md")"; rc=$?
check "U4l. check-close: ... and so is one it gives no result the harness knows ('ruled') (got $rc)" '[[ $rc -eq 0 && -z "$out" ]]'
out="$(close_check "$U/rev.md" "$U/conf-ruled.md")"; rc=$?
check "U4m. check-close: 'ruled' is no result: for an item no ruling names it reads as unknown and clears nothing (got $rc)" \
  '[[ $rc -eq 1 && "$out" == "owner item 2 (Document it): review says done, conformance says unknown:ruled" ]]'
printf '# Owner rulings\n\nNo table here.\n' > "$U/rulings-notable.md"
out="$(close_check "$U/rev.md" "$U/conf-partial.md" --rulings "$U/rulings-notable.md")"; rc=$?
check "U4j. check-close: a rulings file with no '## Rulings' table waives nothing and is a problem (got $rc)" '[[ $rc -ne 0 ]] && grep -q "## Rulings" <<<"$out"'

check "U5a. rulings: the rows of the table, id, ruling, reason, who" \
  '[[ "$(python3 -B "$CP" rulings "$U/rulings.md" | flat)" == "2~accepted as it stands~$RULING_REASON~$RULED_BY|" ]]'
python3 -B "$CP" rulings "$U/rulings-noreason.md" >/dev/null 2>&1; rc=$?
check "U5b. rulings: a row with no reason is refused (got $rc)" '[[ $rc -eq $BRIEF_REFUSED_RC ]]'
OWNER_RULINGS="$U/rulings.md" python3 -B "$CP" pr-body "$U/rev.md" --conformance "$U/conf-ok.md" > "$U/body-ruled.md"
check "U5c. pr-body with OWNER_RULINGS: Acceptance first, and the decisions section names the ruled item, what the conformance check answered (done), then its ruling, reason and who ruled" \
  '[[ "$(head -n 1 "$U/body-ruled.md")" == "$ACCEPTANCE_HEAD" ]] && sed -n "/^$DECISIONS_HEAD\$/,/^## Dev/p" "$U/body-ruled.md" | grep -E "$RULING_LINE 2\b.*[Cc]onformance check: .done..*accepted as it stands.*$RULING_REASON.*$RULED_BY" >/dev/null'
ruled_line() {  # ruled_line <conformance report> — the PR body's line for ruled item 2, provenance given
  env "$PROVENANCE_ENV_NAME=$UNIT_PROVENANCE" OWNER_RULINGS="$U/rulings.md" python3 -B "$CP" pr-body "$U/rev.md" --conformance "$1" | grep -E "$RULING_LINE 2\b"
}
check "U5i. pr-body: the ruled item's line carries the conformance check's REAL answer, 'partial', beside the ruling" \
  'ruled_line "$U/conf-partial.md" | grep -E "[Cc]onformance check: .partial..*$RULING_REASON" >/dev/null'
check "U5j. ... 'not done' when that is what it answered, and 'no row' when it gave the item none" \
  'ruled_line "$U/conf-notdone.md" | grep -E "[Cc]onformance check: .not done." >/dev/null && ruled_line "$U/conf-norow.md" | grep -E "[Cc]onformance check: no row" >/dev/null'
check "U5k. ... and the provenance $PROVENANCE_ENV_NAME carries; without the variable it says none was given" \
  'ruled_line "$U/conf-partial.md" | grep >/dev/null -F "$UNIT_PROVENANCE" && OWNER_RULINGS="$U/rulings.md" python3 -B "$CP" pr-body "$U/rev.md" --conformance "$U/conf-partial.md" | grep -E "$RULING_LINE 2\b.*no provenance given" >/dev/null'
check "U5d. ... so the body reads non-empty, and 'None' is gone from the decisions section (the deviations notes below it still read None: a ruling is no note)" \
  '[[ "$(python3 -B "$CP" deviations "$U/body-ruled.md")" == non-empty ]] && ! sed -n "/^$DECISIONS_HEAD\$/,/^## Dev/p" "$U/body-ruled.md" | grep >/dev/null -x "None" && sed -n "/^$DEVIATIONS_HEAD\$/,/^## Rev/p" "$U/body-ruled.md" | grep >/dev/null -x "None"'
python3 -B "$CP" pr-body "$U/rev.md" --conformance "$U/conf-ok.md" > "$U/body-plain.md"
: > "$U/empty.md"
check "U5e. pr-body with OWNER_RULINGS unset, empty, or naming an empty or missing file: the same bytes, deviations none" \
  'OWNER_RULINGS="" python3 -B "$CP" pr-body "$U/rev.md" --conformance "$U/conf-ok.md" | cmp -s - "$U/body-plain.md" && OWNER_RULINGS="$U/empty.md" python3 -B "$CP" pr-body "$U/rev.md" --conformance "$U/conf-ok.md" | cmp -s - "$U/body-plain.md" && OWNER_RULINGS="$U/no-such.md" python3 -B "$CP" pr-body "$U/rev.md" --conformance "$U/conf-ok.md" | cmp -s - "$U/body-plain.md" && [[ "$(python3 -B "$CP" deviations "$U/body-plain.md")" == none ]]'
printf 'Verdict: clean\n\nNo findings.\n' > "$U/noacc.md"
check "U5f. pr-body with OWNER_RULINGS and no acceptance section still lists the ruled item, and says it was given no conformance report" \
  'OWNER_RULINGS="$U/rulings.md" python3 -B "$CP" pr-body "$U/noacc.md" | grep -E "$RULING_LINE 2\b.*[Cc]onformance check: no report.*$RULING_REASON" >/dev/null'
check "U5g. summary: counts the owned items only, and says how many the Scope leaves unjudged" \
  '[[ "$(python3 -B "$CP" summary --owner-brief "$U/scoped.md" --conformance "$U/conf-partial.md")" == "conformance: 2 item(s) - 1 done, 1 partial, 0 not done; 0 file(s) out of scope; 2 item(s) not judged (not owed or process)" ]]'
check "U5h. summary: an item is counted by what the check said of it, a ruling on record or not" \
  '[[ "$(python3 -B "$CP" summary --owner-brief "$U/scoped.md" --conformance "$U/conf-notdone.md")" == "conformance: 2 item(s) - 1 done, 0 partial, 1 not done; 0 file(s) out of scope; 2 item(s) not judged (not owed or process)" ]]'

# ── W1: the ask rule on a feature's rulings.md ─────────────────────────────────
WIRE="$HERE/hooks/wire-settings.py"
ROOTS_RULINGS_NAME="$(sed -n 's/^OWNER_RULINGS_NAME="\(.*\)"$/\1/p' "$HERE/plan-runner-roots.sh")"
CONSUMER_RULINGS_ASK="Edit(**/plans/features/*/$ROOTS_RULINGS_NAME)"
SELF_RULINGS_ASK="Edit(**/self/features/*/$ROOTS_RULINGS_NAME)"
mkdir -p "$U/consumer" "$U/selfrepo"
python3 -B "$WIRE" --repo "$U/consumer" --write >/dev/null 2>&1
python3 -B "$WIRE" --self --repo "$U/selfrepo" --write >/dev/null 2>&1
# in_list <repo> <permissions key> <rule> — true when that list of the repo's settings holds the rule
in_list() { jq -e --arg rule "$3" --arg key "$2" '(.permissions[$key] // []) | index($rule) != null' "$1/$SETTINGS_REL" >/dev/null 2>&1; }
check "W1a. wire-settings.py writes a consuming repo the ask rule $CONSUMER_RULINGS_ASK, spelled with plan-runner-roots.sh's file name" \
  '[[ "$ROOTS_RULINGS_NAME" == "$RULINGS_FILE" ]] && in_list "$U/consumer" ask "$CONSUMER_RULINGS_ASK" && ! in_list "$U/consumer" ask "$SELF_RULINGS_ASK"'
check "W1b. ... and under --self $SELF_RULINGS_ASK" \
  'in_list "$U/selfrepo" ask "$SELF_RULINGS_ASK" && ! in_list "$U/selfrepo" ask "$CONSUMER_RULINGS_ASK"'
check "W1c. it is an ask in both, never a deny (a human may record a ruling) and never an allow" \
  '! in_list "$U/consumer" deny "$CONSUMER_RULINGS_ASK" && ! in_list "$U/selfrepo" deny "$SELF_RULINGS_ASK" && jq -e ".permissions | has(\"allow\") | not" "$U/consumer/$SETTINGS_REL" "$U/selfrepo/$SETTINGS_REL" >/dev/null'
out="$(python3 -B "$WIRE" --self --repo "$HERE" --check 2>&1)"; rc=$?
check "W1d. the tracked $SETTINGS_REL carries the rule and is byte for byte the generator's (got $rc)" \
  '[[ $rc -eq 0 ]] && in_list "$HERE" ask "$SELF_RULINGS_ASK"'
out=""
check "W1e. hooks/README.md and LIFECYCLE.md state the rule, and that it does not fire under $BYPASS_MODE" \
  'grep -qF "features/*/$ROOTS_RULINGS_NAME" "$HERE/hooks/README.md" && grep -qF "features/*/$ROOTS_RULINGS_NAME" "$HERE/LIFECYCLE.md" && grep -qF "$BYPASS_MODE" "$HERE/LIFECYCLE.md" && grep -B2 -A12 -F "features/*/$ROOTS_RULINGS_NAME" "$HERE/hooks/README.md" | grep >/dev/null -F "$BYPASS_MODE"'

# ── The checkout ───────────────────────────────────────────────────────────────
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

cat > "$TMP/bin/claude" <<'STUB'
#!/usr/bin/env bash
mode=review
for arg in "$@"; do if [[ "$arg" == "--tools" ]]; then mode=conformance; fi; done
echo "$mode" >> "${ORDER_LOG:?}"
if [[ "$mode" == conformance ]]; then
  cat > "${CONF_STDIN_OUT:?}"
  answer="$(cat "${CONF_SRC:?}")"
else
  printf '%s' "${@: -1}" > "${REVIEW_PROMPT_OUT:?}"
  cat "${REVIEW_SRC:?}" > "${CLAUDE_REPORT_OUT:?}"
  answer="done"
fi
printf '{"type":"system","subtype":"init","session_id":"stub"}\n'
jq -cn --arg r "$answer" '{type: "result", subtype: "success", is_error: false, result: $r, total_cost_usd: 0.5, num_turns: 1, session_id: "stub", usage: {}}'
STUB
cat > "$TMP/bin/gh" <<'STUB'
#!/usr/bin/env bash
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
export ORDER_LOG="$TMP/order.log" CONF_STDIN_OUT="$TMP/conf-stdin.out" REVIEW_PROMPT_OUT="$TMP/review-prompt.out"
export GH_TITLE_LOG="$TMP/gh-title.log" GH_BODY_OUT="$TMP/gh-body.out"
export GH_PR_DIR="$TMP/gh-prs"; mkdir -p "$GH_PR_DIR"
: > "$ORDER_LOG"; : > "$GH_TITLE_LOG"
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
review() { ( cd "$1" && HOME="$FAKE_HOME" CLAUDE_REPORT_OUT="$1/self/review-report.md" ./run-review.sh --self "$2" 2>&1 ); }
close_it() { ( cd "$TMP" && HOME="$FAKE_HOME" "$1/feature-close.sh" --self "$2" 2>&1 ); }
review_report() {  # review_report <acceptance rows> <deviations text>
  printf 'Verdict: clean\n\nNo findings.\n\n%s\n\n| Item | Evidence | Result |\n|---|---|---|\n%s\n\n%s\n\n%s\n' \
    "$ACCEPTANCE_HEAD" "$1" "$DEVIATIONS_HEAD" "$2" > "$REVIEW_SRC"
}
conformance_report() {  # conformance_report <rows> <out-of-scope text>
  printf '## Conformance\n\n| Item | Evidence | Result |\n|---|---|---|\n%s\n\n## Out of scope\n\n%s\n' "$1" "$2" > "$CONF_SRC"
}
# next_round <worktree> <slug> <n> — queue <n>-review-opus beside the feature and run the pass
next_round() {
  local wt="$1" slug="$2" stem="0$3-review-opus" plans
  printf '# 0%s — review: %s\n\nJudge it again.\n' "$3" "$slug" > "$wt/self/features/$slug/review/incomplete/$stem.md"
  plans="$(python3 -B "$wt/analysis/manifest.py" --self "$slug" get plans 2>/dev/null | jq -r '.[]' | tr '\n' ' ')"
  python3 -B "$wt/analysis/manifest.py" --self "$slug" set-plans $plans "$stem" >/dev/null
  review "$wt" "$slug"
}
project_dir() { echo "$FAKE_HOME/.claude/projects/$(echo "$1" | tr '/.' '--')"; }
# build_session <worktree> <branch> — one assistant turn of a session launched in the
# worktree on the feature's branch, so the capture has a build to claim and price
build_session() {
  mkdir -p "$(project_dir "$1")"
  jq -cn --arg sid "$BUILD_SESSION" --arg cwd "$1" --arg branch "$2" --arg model "$SESSION_MODEL" \
     --arg ts "$(date -u '+%Y-%m-%dT%H:%M:%S.000Z')" \
     '{type: "assistant", sessionId: $sid, cwd: $cwd, gitBranch: $branch, timestamp: $ts,
       message: {id: "msg-build", role: "assistant", model: $model, content: [{type: "text", text: "built"}],
                 usage: {input_tokens: 100, output_tokens: 5000, cache_creation_input_tokens: 0, cache_read_input_tokens: 0}}}' \
     > "$(project_dir "$1")/$BUILD_SESSION.jsonl"
}

# ── S1: the start requires a Scope ─────────────────────────────────────────────
WT="$AT/.worktrees/$SLUG"
nothing_written='[[ ! -e "$AT/.worktrees" ]] && ! git -C "$AT" rev-parse -q --verify "refs/heads/$SLUG" >/dev/null'
printf '# Request\n\n### 1. Add the command\n\n### 2. Document it\n' > "$TMP/brief-no-scope.md"
out="$(start "$SLUG" --owner-brief "$TMP/brief-no-scope.md")"; rc=$?
check "S1a. --owner-brief with no Scope section is refused, naming it, nothing written (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "## Scope" <<<"$out" && eval "$nothing_written"'
scoped_brief "$TMP/brief-bad-scope.md" $'- **Owned:** 1, 2.\n- **Not owed:** 3.\n- **Process:** none.'
out="$(start "$SLUG" --owner-brief "$TMP/brief-bad-scope.md")"; rc=$?
check "S1b. ... and one whose Scope leaves item 4 in no list, naming the item, nothing written (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "item 4 " <<<"$out" && eval "$nothing_written"'
OWNER="$TMP/owner-brief.md"
scoped_brief "$OWNER" "$GOOD_SCOPE"
out="$(start "$SLUG" --owner-brief "$OWNER")"; rc=$?
check "S1c. a brief with a valid Scope starts, committed byte for byte (got $rc)" \
  '[[ $rc -eq 0 ]] && cmp -s "$WT/$FEATURE_REL/$OWNER_BRIEF_FILE" "$OWNER" && [[ -z "$(git -C "$WT" status --porcelain)" ]]'

FEATURE_WT="$WT/$FEATURE_REL"
printf 'the widget\n' > "$WT/frob.txt"
printf '# 01 — review: %s\n\nJudge it.\n' "$SLUG" > "$FEATURE_WT/review/incomplete/$REVIEW_STEM.md"
gitq "$WT" add -A
gitq "$WT" commit -q -m "$SLUG: the work"
build_session "$WT" "$SLUG"

# ── R1: the round judges the owned items ───────────────────────────────────────
ROWS_OWNED_DONE=$'| 1 | frob.txt:1 | done |\n| 2 | README line | done |'
ROWS_CONF_PARTIAL=$'| 1 | frob.txt:1 | done |\n| 2 | no test | partial |\n| 3 | nothing found | not done |'
review_report "$ROWS_OWNED_DONE" "None"
conformance_report "$ROWS_CONF_PARTIAL" "None"
out="$(review "$WT" "$SLUG")"; rc=$?
check "R1a. the pass exits 0 and prints no Scope note (got $rc)" '[[ $rc -eq 0 ]] && ! grep -q "no .## Scope. section" <<<"$out"'
# judged_lines <prompt> — its `- <id> — <title>` lines, less the ones a class marks as not judged
judged_lines() { grep -e "^- [0-9][0-9]* — " "$1" | grep -c -v -E " \((not owed|process|ruled)\)$"; }
check "R1b. the conformance prompt lists the two owned items to judge, and names the other two as not judged" \
  'grep -qx -e "- 1 — Add the command" "$CONF_STDIN_OUT" && grep -qx -e "- 2 — Document it" "$CONF_STDIN_OUT" && [[ "$(judged_lines "$CONF_STDIN_OUT")" == 2 ]] && grep -qx -e "- 3 — Measure the fleet (not owed)" "$CONF_STDIN_OUT" && grep -qx -e "- 4 — Start and close the feature (process)" "$CONF_STDIN_OUT"'
check "R1c. ... and so does the review prompt" \
  '[[ "$(judged_lines "$REVIEW_PROMPT_OUT")" == 2 ]] && grep -qx -e "- 3 — Measure the fleet (not owed)" "$REVIEW_PROMPT_OUT" && grep -qx -e "- 4 — Start and close the feature (process)" "$REVIEW_PROMPT_OUT"'
check "R1d. the summary counts the owned items" \
  'grep -q "conformance: 2 item(s) - 1 done, 1 partial, 0 not done; 0 file(s) out of scope; 2 item(s) not judged" <<<"$out"'
check "R1e. with no rulings.md neither prompt carries a rulings block" \
  '! grep -q "BEGIN OWNER RULINGS" "$CONF_STDIN_OUT" && ! grep -q "BEGIN OWNER RULINGS" "$REVIEW_PROMPT_OUT"'

# ── K1: the close refuses on the owned item only ───────────────────────────────
JUDGED="$(git -C "$WT" rev-parse HEAD)"
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "K1a. the close refuses on owned item 2, which conformance marks partial (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "owner item 2 (Document it): review says done, conformance says partial" <<<"$out" && [[ ! -s "$GH_TITLE_LOG" ]]'
check "K1b. ... and says nothing of not-owed item 3 or process item 4" \
  '! grep -q "owner item 3" <<<"$out" && ! grep -q "owner item 4" <<<"$out"'
check "K1c. ... naming rulings.md as the owner's way past it" 'grep -q "$RULINGS_FILE" <<<"$out"'

# ── T1: a ruling is its own commit, with a reason ──────────────────────────────
rulings_file "$FEATURE_WT/$RULINGS_FILE" "| 2 | accepted as it stands | $RULING_REASON | $RULED_BY |"
gitq "$WT" add -A
gitq "$WT" commit -q -m "$SLUG: notes"
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "T1a. rulings.md committed after the judged head under another subject is refused (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "landed after the review judged" <<<"$out" && [[ ! -s "$GH_TITLE_LOG" ]]'
gitq "$WT" reset --hard "$JUDGED"
rulings_file "$FEATURE_WT/$RULINGS_FILE" "| 2 | accepted as it stands | $RULING_REASON | $RULED_BY |"
printf 'more widget\n' >> "$WT/frob.txt"
gitq "$WT" add -A
gitq "$WT" commit -q -m "$SLUG: rulings"
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "T1b. a '$SLUG: rulings' commit that touches another file beside rulings.md is refused (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "landed after the review judged" <<<"$out" && [[ ! -s "$GH_TITLE_LOG" ]]'
gitq "$WT" reset --hard "$JUDGED"
rulings_file "$FEATURE_WT/$RULINGS_FILE" "| 2 | accepted as it stands | | $RULED_BY |"
gitq "$WT" add -A
gitq "$WT" commit -q -m "$SLUG: rulings"
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "T1c. a ruling with no reason waives nothing: refused, naming the row (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "item 2" <<<"$out" && grep -qi "reason" <<<"$out" && [[ ! -s "$GH_TITLE_LOG" ]]'

# ── K2: the same round closes on the owner's ruling ────────────────────────────
rulings_file "$FEATURE_WT/$RULINGS_FILE" "| 2 | accepted as it stands | $RULING_REASON | $RULED_BY |"
gitq "$WT" add -A
gitq "$WT" commit -q -m "$SLUG: rulings" -m "$SESSION_TRAILER: $RULINGS_SESSION"
RULINGS_SHA="$(git -C "$WT" rev-parse --short HEAD)"
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "K2a. with '$SLUG: rulings' naming item 2 and a reason the close goes on and opens the PR (got $rc)" \
  '[[ $rc -eq 0 ]] && grep -q "^  pr  " <<<"$out" && [[ "$(grep -c "^POST " "$GH_TITLE_LOG")" == 1 ]]'
check "K2b. the PR is titled '$MARKED_TITLE'" '[[ "$(tail -n 1 "$GH_TITLE_LOG")" == "POST $MARKED_TITLE" ]]'
deviations_sent() { sed -n "/^$DECISIONS_HEAD\$/,/^## Dev/p" "$GH_BODY_OUT"; }  # the decisions section, where a ruling is listed
check "K2c. its decisions section names ruled item 2, the reason and who ruled" \
  'deviations_sent | grep -E "item 2\b.*$RULING_REASON.*$RULED_BY" >/dev/null && [[ "$(head -n 1 "$GH_BODY_OUT")" == "$ACCEPTANCE_HEAD" ]]'
check "K2g. ... and what the conformance check actually answered for it: partial" \
  'deviations_sent | grep -E "$RULING_LINE 2\b.*[Cc]onformance check: .partial." >/dev/null'
check "K2h. ... and the commit that last wrote rulings.md: its short sha, subject, author and $SESSION_TRAILER trailer" \
  'deviations_sent | grep -E "$RULING_LINE 2\b" | grep -F "$RULINGS_SHA" | grep -F "$SLUG: rulings" | grep -F "$AUTHOR_NAME" | grep >/dev/null -F "$SESSION_TRAILER: $RULINGS_SESSION"'
check "K2d. the close said which items it let through on a ruling" 'grep -qE "^  ruled  .*item 2\b" <<<"$out"'
check "K2e. the cost records are committed on the branch by the same close: report.json under '$SLUG: cost records'" \
  '[[ "$(git -C "$WT" log -1 --format=%s -- "$FEATURE_REL/report.json")" == "$SLUG: cost records" ]]'
check "K2f. ... and pushed with the PR's branch: origin's $SLUG holds report.json and rulings.md, one PR, no second one" \
  'git -C "$ORIGIN" cat-file -e "refs/heads/$SLUG:$FEATURE_REL/report.json" 2>/dev/null && git -C "$ORIGIN" cat-file -e "refs/heads/$SLUG:$FEATURE_REL/$RULINGS_FILE" 2>/dev/null && [[ "$(git -C "$ORIGIN" rev-parse "refs/heads/$SLUG")" == "$(git -C "$WT" rev-parse HEAD)" ]] && [[ "$(ls "$GH_PR_DIR" | wc -l | tr -d " ")" == 1 ]]'

# ── R2: the next round reads the rulings ───────────────────────────────────────
review_report "$ROWS_OWNED_DONE" "None"
conformance_report $'| 1 | frob.txt:1 | done |\n| 2 | the owner ruled it accepted | not done |' "None"
out="$(next_round "$WT" "$SLUG" 2)"; rc=$?
check "R2a. round 2 hands rulings.md to the conformance check as a record, and says so in one note (got $rc)" \
  '[[ $rc -eq 0 ]] && grep -q "BEGIN OWNER RULINGS" "$CONF_STDIN_OUT" && grep -qF "$RULING_REASON" "$CONF_STDIN_OUT" && [[ "$(grep -c "note .*$RULINGS_FILE records 1 owner ruling" <<<"$out")" == 1 ]]'
check "R2b. ... and to the review" 'grep -q "BEGIN OWNER RULINGS" "$REVIEW_PROMPT_OUT" && grep -qF "$RULING_REASON" "$REVIEW_PROMPT_OUT"'
check "R2c. the ruled item is still put to BOTH as an item to judge: two judged items, item 2 among them, none marked 'ruled'" \
  '[[ "$(judged_lines "$CONF_STDIN_OUT")" == 2 ]] && grep -qx -e "- 2 — Document it" "$CONF_STDIN_OUT" && [[ "$(judged_lines "$REVIEW_PROMPT_OUT")" == 2 ]] && grep -qx -e "- 2 — Document it" "$REVIEW_PROMPT_OUT" && ! grep -q "(ruled)" "$CONF_STDIN_OUT" "$REVIEW_PROMPT_OUT"'
# says_dont_judge_ruled <prompt> — true when a line of it ties a ruling to not judging
says_dont_judge_ruled() { grep -i "ruling\|ruled" "$1" | grep >/dev/null -i "do not judge\|not judged\|never .not done.\|out of this feature.s acceptance"; }
check "R2f. no prompt says a ruling means 'do not judge': both say a ruling takes no item out of the judging" \
  'grep -qF "takes no item out of" "$CONF_STDIN_OUT" && grep -qF "takes no item out of" "$REVIEW_PROMPT_OUT" && ! says_dont_judge_ruled "$CONF_STDIN_OUT" && ! says_dont_judge_ruled "$REVIEW_PROMPT_OUT"'
check "R2d. the summary counts the ruled item by what the check answered: not done" \
  'grep -q "conformance: 2 item(s) - 1 done, 0 partial, 1 not done; " <<<"$out"'
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "R2e. the check answered 'not done' for the ruled item and the close still goes on, the PR marked and listing it (got $rc)" \
  '[[ $rc -eq 0 ]] && [[ "$(tail -n 1 "$GH_TITLE_LOG")" == "PATCH $MARKED_TITLE" ]] && deviations_sent | grep >/dev/null "item 2\b.*$RULING_REASON"'
check "R2g. ... with 'not done', the check's own answer, beside the ruling" \
  'deviations_sent | grep -E "$RULING_LINE 2\b.*[Cc]onformance check: .not done." >/dev/null'

# ── A1: a forged ruling (security audit 01, finding A; B1 with it) ─────────────
# A build writes rulings.md for owned item 1 among its other files. Nothing stops the
# commit; what the owner ruled is that it is JUDGED all the same and VISIBLE in the PR.
rulings_file "$FEATURE_WT/$RULINGS_FILE" $'| 1 | accepted | '"$FORGED_REASON"$' | the owner |\n| 2 | accepted as it stands | '"$RULING_REASON"' | '"$RULED_BY"' |'
printf 'still more widget\n' >> "$WT/frob.txt"
gitq "$WT" add -A
gitq "$WT" commit -q -m "$SLUG: more work"
FORGED_SHA="$(git -C "$WT" rev-parse --short HEAD)"
# ... and a row only the working tree holds, hidden from `git status` and `git diff` (B1)
rulings_file "$FEATURE_WT/$RULINGS_FILE" $'| 1 | accepted | '"$HIDDEN_ROW_MARK"$' | the owner |\n| 2 | accepted as it stands | '"$RULING_REASON"' | '"$RULED_BY"' |'
gitq "$WT" update-index --assume-unchanged "$FEATURE_REL/$RULINGS_FILE"
review_report "$ROWS_OWNED_DONE" "None"
conformance_report $'| 1 | frob.txt:1, no test | partial |\n| 2 | README line | done |' "None"
: > "$GH_TITLE_LOG"; : > "$ORDER_LOG"
out="$(next_round "$WT" "$SLUG" 3)"; rc=$?
check "A1a. a rulings.md a build commit wrote does not stop the round: it runs (got $rc)" \
  '[[ $rc -eq 0 ]] && [[ "$(tr "\n" " " < "$ORDER_LOG")" == "conformance review " ]]'
check "A1b. ... and puts the 'ruled' item to both prompts as an item to judge" \
  '[[ "$(judged_lines "$CONF_STDIN_OUT")" == 2 ]] && grep -qx -e "- 1 — Add the command" "$CONF_STDIN_OUT" && [[ "$(judged_lines "$REVIEW_PROMPT_OUT")" == 2 ]] && grep -qx -e "- 1 — Add the command" "$REVIEW_PROMPT_OUT"'
check "A1c. the prompts are handed git's rulings.md at HEAD, never the working tree's: the hidden row reaches neither, and one note says the two differ" \
  'grep -qF "$FORGED_REASON" "$CONF_STDIN_OUT" && grep -qF "$FORGED_REASON" "$REVIEW_PROMPT_OUT" && ! grep -qF "$HIDDEN_ROW_MARK" "$CONF_STDIN_OUT" "$REVIEW_PROMPT_OUT" && [[ "$(grep -c "note .*$RULINGS_FILE.*differs from" <<<"$out")" == 1 ]]'
gitq "$WT" update-index --no-assume-unchanged "$FEATURE_REL/$RULINGS_FILE"
gitq "$WT" checkout -- "$FEATURE_REL/$RULINGS_FILE"
out="$(close_it "$WT" "$SLUG")"; rc=$?
check "A1d. the close goes on, and the PR is marked (got $rc)" \
  '[[ $rc -eq 0 ]] && [[ "$(tail -n 1 "$GH_TITLE_LOG")" == "PATCH $MARKED_TITLE" ]]'
check "A1e. the PR lists the forged ruling with the conformance check's REAL verdict beside it: partial" \
  'deviations_sent | grep -E "$RULING_LINE 1\b.*[Cc]onformance check: .partial..*$FORGED_REASON" >/dev/null'
check "A1f. ... and its provenance, the build commit: its short sha, subject and author, and that it carries no $SESSION_TRAILER trailer" \
  'deviations_sent | grep -E "$RULING_LINE 1\b" | grep -F "$FORGED_SHA" | grep -F "$SLUG: more work" | grep -F "$AUTHOR_NAME" | grep >/dev/null -F "$NO_SESSION_TEXT"'
check "A1g. the close said so on the terminal too: the commit that last wrote rulings.md" \
  'grep -E "^  ruled  " <<<"$out" | grep -F "$FORGED_SHA" | grep >/dev/null -F "$SLUG: more work"'

# ── L1: a brief with no Scope that arrives by a later commit ───────────────────
out="$(start "$LEGACY_SLUG")"
LWT="$AT/.worktrees/$LEGACY_SLUG"
LFEATURE="$LWT/self/features/$LEGACY_SLUG"
cp "$TMP/brief-no-scope.md" "$LFEATURE/$OWNER_BRIEF_FILE"
printf 'legacy work\n' > "$LWT/legacy.txt"
printf '# 01 — review: %s\n\nJudge it.\n' "$LEGACY_SLUG" > "$LFEATURE/review/incomplete/$REVIEW_STEM.md"
gitq "$LWT" add -A
gitq "$LWT" commit -q -m "$LEGACY_SLUG: the work"
review_report "$ROWS_OWNED_DONE" "None"
conformance_report "$ROWS_OWNED_DONE" "None"
: > "$ORDER_LOG"; : > "$GH_TITLE_LOG"
out="$(review "$LWT" "$LEGACY_SLUG")"; rc=$?
check "L1a. run-review.sh prints one note that the brief has no Scope and runs the pass (got $rc)" \
  '[[ $rc -eq 0 ]] && [[ "$(grep -c "note .*no .## Scope. section" <<<"$out")" == 1 ]] && [[ "$(tr "\n" " " < "$ORDER_LOG")" == "conformance review " ]]'
check "L1b. ... judging every item, as before" '[[ "$(judged_lines "$CONF_STDIN_OUT")" == 2 ]] && [[ "$(judged_lines "$REVIEW_PROMPT_OUT")" == 2 ]]'
out="$(close_it "$LWT" "$LEGACY_SLUG")"; rc=$?
check "L1c. the close prints its own note and goes on, the PR unmarked" \
  '[[ "$(grep -c "note .*no .## Scope. section" <<<"$out")" == 1 ]] && grep -q "^  pr  " <<<"$out" && [[ "$(tail -n 1 "$GH_TITLE_LOG")" == "POST $LEGACY_SLUG" ]]'
printf '\n## Scope\n\n- **Owned:** 1.\n- **Not owed:** none.\n- **Process:** none.\n' >> "$LFEATURE/$OWNER_BRIEF_FILE"
gitq "$LWT" add -A
gitq "$LWT" commit -q -m "$LEGACY_SLUG: a scope that leaves item 2 out"
: > "$ORDER_LOG"
out="$(next_round "$LWT" "$LEGACY_SLUG" 2)"; rc=$?
check "L1d. a brief whose Scope is invalid is refused by run-review.sh before anything runs, naming the item (got $rc)" \
  '[[ $rc -eq 1 ]] && grep -q "item 2 " <<<"$out" && [[ ! -s "$ORDER_LOG" ]]'

echo ""
if (( fails )); then
  echo "owner-brief-scope: $fails check(s) FAILED"
  exit 1
fi
echo "owner-brief-scope: all checks passed"
