#!/usr/bin/env bash
set -uo pipefail

# Self-test for pr.sh template-version 9 (self/features/pr-sh-v9/): the three fixes that
# waited for pr.sh's next bump. Run by self/gate.sh, or by hand:
# bash self/tests/pr-sh-v9.sh
#
# Both pr.sh copies (self/pr.sh and templates/plans/pr.sh), each run from a throwaway repo
# with a bare origin, FORGE_SCRIPT naming a stub forge that logs the title it is handed and
# keeps the body's bytes, a stub `gh` on PATH only so the "no forge CLI" skip does not fire,
# and CONFORMANCE_SCRIPT naming a copy of conformance.py with a `re.py` that exits 0 planted
# beside it. The branch checked out is `+x`, a name `git check-ref-format --branch`
# accepts and a bare push reads as the force push of `x`; origin already holds an `x` that
# the local `x` has diverged from. For each copy:
#   I1. with the module planted, the PR body pr.sh sends still begins `## Acceptance` and a
#       report whose decisions section is None leaves the title the bare slug (the real
#       helper decided it: the planted one prints nothing, which would mark it);
#   I2. ... and a deviation the reviewer did not class `[note]` marks it `[deviations] <slug>`;
#   R1. the push sent `+x` as itself: origin's `+x` is the local tip, origin's `x` is not
#       force-updated, and `+x`'s upstream is `origin/+x`;
# and, once:
#   C1. the controls: the planted module does replace `re` when the helper runs without
#       `-I`, and a bare `git push -u origin +x` does force-update `x` — so I1 and R1 bite;
#   H1. harness_push (harness/lib.sh) pushes `+x` the same way: as itself, `x` untouched,
#       upstream `origin/+x`;
#   W1. the wording: both copies name the `## Needs your decision` section where they say
#       what marks the title (the mark line, the CONFORMANCE_SCRIPT contract paragraph and
#       the comment above the composing block) and no longer say "deviations from the brief
#       are listed"; the template's header says comments count;
#   V1. both copies read template-version 9, run conformance.py through `python3 -I -B`
#       and nowhere as `python3 -B "$CONFORMANCE_SCRIPT"`, and push the written-out refspec;
#   B1. self/BACKLOG.md no longer carries the two entries this closes, and still carries the
#       `-I` entry for analysis/ and hooks/.
#
# No model, no network.

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/pr-sh-v9.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
TMP="$(cd "$TMP" && pwd -P)"

# Fixture names
BASE="main"
SLUG="feat-v9"
FORCE_LOOKING_BRANCH="+x"
# The branch a bare push of FORCE_LOOKING_BRANCH would force-update
SHADOWED_BRANCH="x"
NEW_URL="https://example.invalid/o/r/pull/9"
PR_COPIES=(self/pr.sh templates/plans/pr.sh)
TEMPLATE_COPY="templates/plans/pr.sh"
EXPECTED_VERSION="9"
PLANTED_MODULE="re.py"
PLANTED_SOURCE=$'import sys\nsys.exit(0)\n'
# conformance.py's body layout and its mark (conformance.py → pr-body, deviations)
ACCEPTANCE_HEAD="## Acceptance"
DEVIATIONS_HEAD="## Deviations from the brief"
DECISIONS_SECTION="Needs your decision"
MARKED_TITLE="[deviations] $SLUG"
ROWS_DONE=$'| 1 | frob.txt:1 | done |'
DEVIATION_NONE="None"
DEVIATION_DECIDE="- [decide] reads item 1 as a README line, not a man page"
# The wording version 9 replaced, and the line that says what marks the title
STALE_MARK_WORDS="deviations from the brief are listed"
MARK_LINE_RE='^[[:space:]]*echo "  mark '
COMMENTS_COUNT_WORDS="comments included"
# The forms the copies must and must not hold
ISOLATED_CALL='"${CONFORMANCE_PYTHON[@]}" "$CONFORMANCE_SCRIPT"'
ISOLATED_PYTHON='CONFORMANCE_PYTHON=(python3 -I -B)'
UNISOLATED_CALL='python3 -B "$CONFORMANCE_SCRIPT"'
REFSPEC_PUSH='git push -q -u origin "$PUSH_HEADS_PREFIX$current_branch:$PUSH_HEADS_PREFIX$current_branch"'
VERSION_LINE_RE='s/^# template-version:[[:space:]]*\([0-9][0-9]*\).*/\1/p'
# self/BACKLOG.md entries: the two this closes, and the one it narrows
CLOSED_ENTRY_PUSH="The other \`-u origin <branch>\` pushes still take a bare branch name"
CLOSED_ENTRY_WORDING="\`pr.sh\`'s \`mark\` line and header still describe the deviations section"
NARROWED_ENTRY="A module planted in the tree still replaces the stdlib"
NARROWED_LEFT="analysis/*.py"

fails=0
ok()   { echo "  ok    $1"; }
fail() { echo "  FAIL  $1"; fails=$((fails + 1)); }
check() { if eval "$2"; then ok "$1"; else fail "$1"; fi; }

# The profile is forced per call, never inherited from the machine (self/tests/README.md).
unset CLAUDE_CODE_REMOTE
export AGENTTOOLING_PROFILE=local
export GIT_AUTHOR_NAME="pr-sh-v9 test" GIT_AUTHOR_EMAIL="test@example.invalid"
export GIT_COMMITTER_NAME="pr-sh-v9 test" GIT_COMMITTER_EMAIL="test@example.invalid"

gitq() { git -C "$1" "${@:2}" >/dev/null 2>&1; }

mkdir -p "$TMP/bin"
# Stub forge: logs `<verb> <title>` for pr-open and keeps the body's bytes in
# FORGE_BODY_OUT; pr-find finds nothing, so every run opens.
cat > "$TMP/bin/forge-stub" <<'STUB'
#!/usr/bin/env bash
verb="$1"; shift
case "$verb" in
  pr-find) exit 0 ;;
  pr-open) echo "open $3" >> "$FORGE_LOG"; cat "$4" > "$FORGE_BODY_OUT"; echo "$STUB_NEW_URL" ;;
  *) echo "unexpected $verb" >> "$FORGE_LOG"; exit 1 ;;
esac
STUB
printf '#!/usr/bin/env bash\nexit 0\n' > "$TMP/bin/gh"
chmod +x "$TMP/bin/forge-stub" "$TMP/bin/gh"

# The helper, with the module planted beside it
HELPER_DIR="$TMP/helper"
mkdir -p "$HELPER_DIR"
cp "$HERE/conformance.py" "$HELPER_DIR/conformance.py"
printf '%s' "$PLANTED_SOURCE" > "$HELPER_DIR/$PLANTED_MODULE"

# report <deviations text> <file> — a review report pr-body composes
report() {
  printf 'Verdict: clean\n\nNo findings.\n\n%s\n\n| Item | Evidence | Result |\n|---|---|---|\n%s\n\n%s\n\n%s\n' \
    "$ACCEPTANCE_HEAD" "$ROWS_DONE" "$DEVIATIONS_HEAD" "$1" > "$2"
}
report "$DEVIATION_NONE" "$TMP/report-none.md"
report "$DEVIATION_DECIDE" "$TMP/report-decide.md"

# fixture <dir> — a repo with a bare origin: `main`, an `x` on origin that the local `x`
# has diverged from, and `+x` checked out with a commit of its own. Prints nothing.
fixture() {
  local d="$1"
  git init -q --bare -b "$BASE" "$d/origin.git"
  git init -q -b "$BASE" "$d/repo"
  echo base > "$d/repo/f.txt"
  gitq "$d/repo" add f.txt; gitq "$d/repo" commit -m base
  gitq "$d/repo" remote add origin "$d/origin.git"
  gitq "$d/repo" push -q origin "$BASE"
  gitq "$d/repo" checkout -b "$SHADOWED_BRANCH"
  echo on-origin > "$d/repo/x.txt"; gitq "$d/repo" add x.txt; gitq "$d/repo" commit -m "x on origin"
  gitq "$d/repo" push -q origin "$SHADOWED_BRANCH"
  gitq "$d/repo" reset -q --hard "$BASE"
  echo diverged > "$d/repo/x.txt"; gitq "$d/repo" add x.txt; gitq "$d/repo" commit -m "x diverged locally"
  gitq "$d/repo" checkout -b "$FORCE_LOOKING_BRANCH" "$BASE"
  echo feature > "$d/repo/feat.txt"; gitq "$d/repo" add feat.txt; gitq "$d/repo" commit -m feature
}
origin_sha() { git -C "$1/origin.git" rev-parse -q --verify "refs/heads/$2" 2>/dev/null; }
local_sha()  { git -C "$1/repo" rev-parse -q --verify "refs/heads/$2" 2>/dev/null; }
upstream_of() { git -C "$1/repo" for-each-ref --format='%(upstream:short)' "refs/heads/$2"; }

# ── C1: the controls ──────────────────────────────────────────────────────────
echo "C1: the controls"
check "C1a. without -I the planted $PLANTED_MODULE replaces re: the helper prints nothing for deviations" \
  '[[ -z "$(python3 -B "$HELPER_DIR/conformance.py" deviations "$TMP/report-none.md" 2>/dev/null)" ]]'
check "C1b. with -I the real helper answers none for a report with no decision" \
  '[[ "$(python3 -I -B "$HELPER_DIR/conformance.py" deviations "$TMP/report-none.md" 2>/dev/null)" == "none" ]]'
check "C1c. git accepts '$FORCE_LOOKING_BRANCH' as a branch name" \
  'git check-ref-format --branch "$FORCE_LOOKING_BRANCH" >/dev/null 2>&1'
CTL="$TMP/control"; mkdir -p "$CTL"; fixture "$CTL"
ctl_before="$(origin_sha "$CTL" "$SHADOWED_BRANCH")"
gitq "$CTL/repo" push -q -u origin "$FORCE_LOOKING_BRANCH"
check "C1d. a bare 'git push -u origin $FORCE_LOOKING_BRANCH' force-updates origin's $SHADOWED_BRANCH — the hazard is real" \
  '[[ "$(origin_sha "$CTL" "$SHADOWED_BRANCH")" != "$ctl_before" && "$(origin_sha "$CTL" "$SHADOWED_BRANCH")" == "$(local_sha "$CTL" "$SHADOWED_BRANCH")" ]]'

# ── I1 / I2 / R1: each copy ────────────────────────────────────────────────────
for copy in "${PR_COPIES[@]}"; do
  echo "$copy"
  d="$TMP/$(echo "$copy" | tr '/.' '__')"
  mkdir -p "$d"; fixture "$d"
  cp "$HERE/$copy" "$d/repo-pr.sh"
  x_before="$(origin_sha "$d" "$SHADOWED_BRANCH")"
  run_pr() {  # run_pr <report> — pr.sh from the repo root, the helper planted, a fresh log
    : > "$d/forge.log"; : > "$d/body.out"
    ( cd "$d/repo" && PATH="$TMP/bin:$PATH" FORGE_SCRIPT="$TMP/bin/forge-stub" FORGE_LOG="$d/forge.log" \
        FORGE_BODY_OUT="$d/body.out" STUB_NEW_URL="$NEW_URL" FEATURE_BASE="$BASE" \
        CONFORMANCE_SCRIPT="$HELPER_DIR/conformance.py" bash "$d/repo-pr.sh" "$SLUG" "$1" 2>&1 )
  }
  out="$(run_pr "$TMP/report-none.md")"; rc=$?
  check "I1a. [$copy] exits 0 and prints the PR url (got $rc)" '[[ $rc -eq 0 ]] && grep >/dev/null -F "  pr      $NEW_URL" <<<"$out"'
  check "I1b. [$copy] with $PLANTED_MODULE planted beside the helper, the body sent begins $ACCEPTANCE_HEAD" \
    '[[ "$(head -n 1 "$d/body.out")" == "$ACCEPTANCE_HEAD" ]]'
  check "I1c. [$copy] ... and a report with no decision leaves the title the bare slug, no mark line" \
    '[[ "$(cat "$d/forge.log")" == "open $SLUG" ]] && ! grep >/dev/null "^  mark" <<<"$out"'
  out="$(run_pr "$TMP/report-decide.md")"; rc=$?
  check "I2. [$copy] a deviation the reviewer did not class [note] titles it '$MARKED_TITLE', and the mark line names the $DECISIONS_SECTION section" \
    '[[ $rc -eq 0 ]] && [[ "$(cat "$d/forge.log")" == "open $MARKED_TITLE" ]] && grep "^  mark" <<<"$out" | grep >/dev/null -F "$DECISIONS_SECTION"'
  check "R1a. [$copy] origin's $FORCE_LOOKING_BRANCH is the local tip" \
    '[[ -n "$(origin_sha "$d" "$FORCE_LOOKING_BRANCH")" && "$(origin_sha "$d" "$FORCE_LOOKING_BRANCH")" == "$(local_sha "$d" "$FORCE_LOOKING_BRANCH")" ]]'
  check "R1b. [$copy] origin's $SHADOWED_BRANCH was not force-updated" '[[ "$(origin_sha "$d" "$SHADOWED_BRANCH")" == "$x_before" ]]'
  check "R1c. [$copy] $FORCE_LOOKING_BRANCH tracks origin/$FORCE_LOOKING_BRANCH" \
    '[[ "$(upstream_of "$d" "$FORCE_LOOKING_BRANCH")" == "origin/$FORCE_LOOKING_BRANCH" ]]'
  check "R1d. [$copy] the push line names the branch as it is" 'grep >/dev/null -F "  push    $FORCE_LOOKING_BRANCH -> origin" <<<"$out"'
done

# ── H1: harness_push ───────────────────────────────────────────────────────────
echo "H1: harness_push"
H="$TMP/harness"; mkdir -p "$H"; fixture "$H"
h_before="$(origin_sha "$H" "$SHADOWED_BRANCH")"
( source "$HERE/harness/lib.sh" && harness_push "$H/repo" "$FORCE_LOOKING_BRANCH" ) >/dev/null 2>&1; rc=$?
check "H1a. harness_push returns 0 (got $rc) and origin's $FORCE_LOOKING_BRANCH is the local tip" \
  '[[ $rc -eq 0 ]] && [[ -n "$(origin_sha "$H" "$FORCE_LOOKING_BRANCH")" && "$(origin_sha "$H" "$FORCE_LOOKING_BRANCH")" == "$(local_sha "$H" "$FORCE_LOOKING_BRANCH")" ]]'
check "H1b. origin's $SHADOWED_BRANCH was not force-updated" '[[ "$(origin_sha "$H" "$SHADOWED_BRANCH")" == "$h_before" ]]'
check "H1c. $FORCE_LOOKING_BRANCH tracks origin/$FORCE_LOOKING_BRANCH" \
  '[[ "$(upstream_of "$H" "$FORCE_LOOKING_BRANCH")" == "origin/$FORCE_LOOKING_BRANCH" ]]'

# ── W1 / V1: the text of both copies ───────────────────────────────────────────
echo "W1 / V1: the copies' text"
for copy in "${PR_COPIES[@]}"; do
  f="$HERE/$copy"
  check "W1a. [$copy] the mark line names the $DECISIONS_SECTION section" \
    'grep -E "$MARK_LINE_RE" "$f" | grep >/dev/null -F "$DECISIONS_SECTION"'
  check "W1b. [$copy] the CONFORMANCE_SCRIPT paragraph and the composing comment name it too (three mentions at least)" \
    '[[ "$(grep -c -F "$DECISIONS_SECTION" "$f")" -ge 3 ]]'
  check "W1c. [$copy] no longer says '$STALE_MARK_WORDS'" '! grep >/dev/null -F "$STALE_MARK_WORDS" "$f"'
  check "V1a. [$copy] reads template-version $EXPECTED_VERSION" \
    '[[ "$(sed -n "$VERSION_LINE_RE" "$f" | head -n 1)" == "$EXPECTED_VERSION" ]]'
  check "V1b. [$copy] runs conformance.py isolated, twice, and never as '$UNISOLATED_CALL'" \
    'grep >/dev/null -xF "$ISOLATED_PYTHON" "$f" && [[ "$(grep -c -F "$ISOLATED_CALL" "$f")" -eq 2 ]] && ! grep >/dev/null -F "$UNISOLATED_CALL" "$f"'
  check "V1c. [$copy] pushes the written-out refspec" 'grep >/dev/null -F "$REFSPEC_PUSH" "$f"'
done
check "W1d. the template's header says comments count toward a bump" \
  'sed -n "1,10p" "$HERE/$TEMPLATE_COPY" | grep >/dev/null -F "$COMMENTS_COUNT_WORDS"'

# ── B1: the BACKLOG ───────────────────────────────────────────────────────────
echo "B1: self/BACKLOG.md"
check "B1a. the bare-push entry is gone" '! grep >/dev/null -F "$CLOSED_ENTRY_PUSH" "$HERE/self/BACKLOG.md"'
check "B1b. the mark-wording entry is gone" '! grep >/dev/null -F "$CLOSED_ENTRY_WORDING" "$HERE/self/BACKLOG.md"'
check "B1c. the -I entry stays, for $NARROWED_LEFT and hooks/" \
  'grep >/dev/null -F "$NARROWED_ENTRY" "$HERE/self/BACKLOG.md" && grep >/dev/null -F "$NARROWED_LEFT" "$HERE/self/BACKLOG.md"'

echo
if (( fails )); then echo "pr-sh-v9: $fails check(s) FAILED"; exit 1; fi
echo "pr-sh-v9: all checks passed"
