#!/usr/bin/env bash
# Root resolution shared by run-plans.sh, run-verify.sh, run-review.sh and
# run-batch.sh. Sourced (never executed) before plan-runner-lib.sh, which needs
# REPO_DIR and FEATURES_DIR already set.
#
# Two modes, differing only in which repo's queue a run drains:
#
#   normal   REPO_DIR = the consuming repo root (this checkout's parent)
#            queue    = plans/features/<slug>/
#   --self   REPO_DIR = this agentTooling checkout
#            queue    = self/features/<slug>/
#
# Self-mode is how agentTooling builds its own features with its own harness. It lives
# here rather than in each wrapper for the same reason plan-runner-lib.sh exists: three
# copies of a two-branch path rule is three chances for the modes to drift apart, and a
# run that resolves the wrong root files its cost records under the wrong repo.

# resolve_roots <first-arg>
#
# Inspects only whether the first argument is --self; the caller does the shift, so
# nothing here mutates the caller's positional parameters.
#
# Sets, for the caller:
#   SELF_MODE          1 when --self was passed, else 0
#   REPO_DIR           the root the runner cd's to, so claude runs from there
#   FEATURES_DIR       absolute path to the per-feature tree
#   FEATURES_LABEL     that same path as a human would type it FROM REPO_DIR — used in
#                      messages, which are all printed after run_all's cd
#   SELF_ARG           "--self " or "", so a message can echo back a command line that
#                      actually reproduces this run
#   GATE_SCRIPT        the mechanical gate run-batch.sh runs after the build pass
#   GATE_SCRIPT_LABEL  that same path relative to REPO_DIR, for executor prompts
#   GATE_REPORT_LABEL  where that gate leaves its report, relative to REPO_DIR
#   PR_SCRIPT          the repo-owned PR hook run-review.sh runs after a clean pass
#   REVIEW_REPORT      absolute path the review executor writes its findings to, and
#                      the PR hook reads as the PR body
#   REVIEW_REPORT_LABEL that same path relative to REPO_DIR, for the executor prompt
#   BACKLOG_LABEL      the repo's BACKLOG file relative to REPO_DIR — the one file a
#                      commit after a clean review may touch (feature-close.sh,
#                      BACKLOG_COMMIT_SUFFIX; self/features/close-after-filing/)
# Exit code run-plans.sh uses for "paused at a level boundary — a level-verify plan is
# queued" (RUNNER.md → "Level sentinels"). Reserved: finalize_plan and run_level_gate clamp
# a child process that happens to exit with this code, so a failed plan or gate can never
# be mistaken for a pause by run-batch.sh. 64 is EX_USAGE in sysexits.h, which neither
# claude nor a gate script returns in practice; 1-3 and 127/130 are already spoken for.
LEVEL_PAUSE_RC=64

# The value of GATE_RESUME that every gate this harness runs is handed — run_level_gate,
# run-batch.sh's final gate and regate, and feature-start.sh's base gate
# (self/DESIGN-2026-10-05-cloud-execution.md §8). A gate that knows it (the template from
# version 3, self/gate.sh) then skips a check whose pass it already recorded for the same
# tree, so a gate killed with its container re-runs only what had not finished; a seeded
# gate older than that ignores the variable and runs everything, as before.
GATE_RESUME_ON="1"

# ── The verdict ───────────────────────────────────────────────────────────────
# The review report's FIRST LINE, and the three values it can mean
# (self/DESIGN-2026-09-17-close-and-review-rounds.md §3). They live here, beside the one
# reader, rather than in run-review.sh: the runner writes the prompt that asks for the
# line, and run-review.sh, run-batch.sh and feature-close.sh all read it back — three
# copies of the spelling would be three chances for a clean review to read as escalated.
VERDICT_PREFIX="Verdict:"
VERDICT_CLEAN="clean"
VERDICT_ESCALATED="escalated"
# A missing or unrecognised line. Treated exactly like escalated everywhere — fail
# closed: a report nobody can read is not a report saying the batch is fine.
VERDICT_UNREADABLE="unreadable"

# report_verdict <report-path> — clean | escalated | unreadable, on stdout, always 0.
# The report's first line only: the executor writes the verdict as its opening line and
# everything below it is prose a `grep` would find the word in.
report_verdict() {
  local report="${1:-}" first prefix value
  if [[ ! -f "$report" ]]; then echo "$VERDICT_UNREADABLE"; return 0; fi
  # The line is folded BEFORE the prefix is matched, not after: a report opening
  # `  VERDICT:  CLEAN ` — a CRLF file, an executor writing the label the way the prompt
  # shouts it — is the clean verdict it plainly is, and only a first line that says
  # something else is unreadable. The case is folded and the space trimmed by hand:
  # bash 3.2 has no ${v,,}, and ${v#${v%%[![:space:]]*}} is its leading-space trim.
  first="$(sed -n '1p' "$report" | tr -d '\r' | tr '[:upper:]' '[:lower:]')"
  first="${first#"${first%%[![:space:]]*}"}"
  prefix="$(printf '%s' "$VERDICT_PREFIX" | tr '[:upper:]' '[:lower:]')"
  case "$first" in
    "$prefix"*)
      value="${first#"$prefix"}"
      value="$(printf '%s' "$value" | tr -d '[:space:]')"
      ;;
    *) value="" ;;
  esac
  case "$value" in
    "$VERDICT_CLEAN")     echo "$VERDICT_CLEAN" ;;
    "$VERDICT_ESCALATED") echo "$VERDICT_ESCALATED" ;;
    *)                    echo "$VERDICT_UNREADABLE" ;;
  esac
}

# Where a review's escalated report is copied to, relative to the feature directory: the
# same directory the tier ladder writes NN.md into (RUNNER.md → "Red gates").
ESCALATIONS_DIR_NAME="escalations"

# ── Rounds ────────────────────────────────────────────────────────────────────
# A feature is a sequence of rounds — build → gate → verify → review — and the round is
# the number of review plans already FILED COMPLETE plus one (design §4). Held in
# TIMING_ROUND for the length of a runner pass, so every stamp of one pass carries the
# same number even though the review plan moves into complete/ halfway through it; left
# unset by stamp-timing.sh, which computes it fresh at each by-hand stamp; and taken by
# feature-close.sh from the closing review's own `plan_end` stamp, whose round is the one
# that judged the tree — the count is that script's fallback and not its answer, since a
# review capped after writing its report is filed to failed/ and counts toward no round.

# completed_review_count <slug> — review plans in review/complete/, progress logs and
# sidecars excluded.
completed_review_count() {
  local slug="${1:-}" dir f count=0
  dir="$FEATURES_DIR/$slug/review/complete"
  [[ -n "$slug" && -d "$dir" ]] || { echo 0; return 0; }
  for f in "$dir"/[0-9]*.md; do
    [[ -e "$f" && "$f" != *.progress.md ]] || continue
    is_audit_stem "$(basename "${f%.md}")" && continue   # an audit is no round of its own
    is_conformance_stem "$(basename "${f%.md}")" && continue   # nor is the conformance check
    count=$((count + 1))
  done
  echo "$count"
}

# next_round <slug> — the round the work happening now belongs to.
next_round() { echo "$(( $(completed_review_count "${1:-}") + 1 ))"; }

# latest_review_plan <slug> — the stem of the highest-numbered review plan this feature
# has FINISHED with, or nothing when none has. That plan's `plan_end` stamp is where the
# latest round's verdict is recorded.
#
# complete/ and failed/ both, because a review whose budget cap fired AFTER it wrote its
# report is filed to failed/ and its verdict is complete all the same (design §3) — while
# a review that failed for any other reason stamped no verdict, so the close refuses on
# the verdict and not on the state directory. Only complete/ counts toward the ROUND: a
# round advances when a review finishes judging, not when one is re-scoped.
#
# Highest by the stem's leading NUMBER, not by the string. A feature numbers its own plans
# from 01, and AGENT_PLANS.md → "If one feature's own numbering ever passes 99" tells the
# author who crosses it to re-pad that feature's filenames — so between the round that
# crosses that boundary and the re-padding, one feature holds stems of two widths, where
# "98-review-opus" sorts above
# "101-review-sonnet" lexically and would hand the close the earlier round's verdict. The
# numeric compare is what keeps such a feature ordered right until the widths agree again.
# `10#` because bash reads a leading zero as octal, and `08` would otherwise abort the
# caller. Equal numbers fall back to the string, which is the only case the two orders
# agree on anyway. Asserted directly in self/tests/verdict-readers.sh.
latest_review_plan() {
  local slug="${1:-}" dir f stem number latest="" latest_number=0
  [[ -n "$slug" ]] || return 0
  for dir in "$FEATURES_DIR/$slug/review/complete" "$FEATURES_DIR/$slug/review/failed"; do
    [[ -d "$dir" ]] || continue
    for f in "$dir"/[0-9]*.md; do
      [[ -e "$f" && "$f" != *.progress.md ]] || continue
      stem="$(basename "${f%.md}")"
      is_audit_stem "$stem" && continue   # the audit's verdict is read by latest_audit_plan
      is_conformance_stem "$stem" && continue   # the conformance check judges no round either
      number="${stem%%[!0-9]*}"
      number=$((10#${number:-0}))
      if (( number > latest_number )) ||
         { (( number == latest_number )) && [[ -z "$latest" || "$stem" > "$latest" ]]; }; then
        latest="$stem"
        latest_number="$number"
      fi
    done
  done
  echo "$latest"
}

# review_plan_end <slug> <plan-stem> <key> — one detail of the LAST `plan_end` stamp for
# that plan in timing.jsonl: `verdict`, `head` or `round`. Nothing when there is no such
# stamp or the key is absent, so a caller can test with [[ -n … ]]. One reader for
# run-review.sh's own stamp, run-batch.sh's branch and the close's refusals.
review_plan_end() {
  local slug="${1:-}" plan="${2:-}" key="${3:-}" path
  path="$FEATURES_DIR/$slug/timing.jsonl"
  [[ -f "$path" ]] || return 0
  jq -r --arg plan "$plan" --arg key "$key" \
    'select(.event == "plan_end" and .plan == $plan) | .[$key] // empty' "$path" 2>/dev/null \
    | tail -1
}

# ── The security audit (self/features/hook-role-hardening/, LIFECYCLE.md → "The security
# audit") ──────────────────────────────────────────────────────────────────────
# A feature whose diff against its base touches the hook — the PreToolUse policy and the
# settings that wire it — is closed only once a SEPARATE review has tried to get past the
# changed rule with concrete inputs and come back clean on the tree the review judged.
#
# The audit is a review plan, `NN-audit-<model>.md` in review/, queued by run-review.sh
# beside the round's `NN-review-<model>.md` with the same NN — so it sorts first and runs
# first in the same pass, and the review's plan_end stays the one the pass stamps. It is no
# round of its own: completed_review_count and latest_review_plan skip it. Its verdict is
# the first line of <features>/<slug>/AUDIT_REPORT_NAME, read with report_verdict, and the
# runner stamps it as an `audit_end` line carrying `plan`, `verdict` and `head` — the same
# head the review's plan_end carries, which is what ties the two to one tree.
AUDIT_STEM_RE='^[0-9]+-audit-[a-z]+$'
AUDIT_STEM_INFIX="-audit-"
AUDIT_DEFAULT_MODEL="opus"
AUDIT_REPORT_NAME="audit-report.md"
# The report's findings section and the classes its first column holds (audit_report_unclassed)
AUDIT_FINDINGS_HEADING="## Findings"
AUDIT_FINDINGS_NONE="None."
AUDIT_CLASS_BLOCKING="blocking"
AUDIT_CLASS_NON_BLOCKING="non-blocking"
AUDIT_CLASS_HEADER="class"
AUDIT_END_EVENT="audit_end"
# The cap on escalated audit rounds, and the commit subject a round's output rides
# (`<slug>: review round <N>`): at the cap the close goes on with the audit's blocking
# findings open and the PR marked, instead of refusing (self/features/audit-stopping-rule/;
# LIFECYCLE.md → "The security audit", audit_escalated_rounds below)
AUDIT_ESCALATED_ROUND_CAP=2
AUDIT_ROUND_SUBJECT_INFIX=": review round "
# The brief run-review.sh copies into review/incomplete/, relative to the tooling directory
AUDIT_TEMPLATE_REL="templates/SECURITY_AUDIT.md"
# The paths that make a diff a hook change, relative to REPO_DIR: a directory prefix ends
# in `/` and matches the bare name too (`hooks`, a symlink standing where the directory
# was), anything else is one file. They are the policy and every file that ENFORCES it:
# the hook (wire-settings.py included), Claude Code's settings directory, the scripts that
# carry the role and this audit (this file, the close, the review runner, the record
# writer, the session start), the audit's template and the record editor
# (self/features/hook-role-hardening/, security audit round 1, F6). A consuming repo carries
# the vendored copy under agentTooling/ and its own .claude/ — a subtree pull that changes
# any of them is a hook change there too.
# Round 2 (N11) added every script that calls refuse_orchestrator_session, the runner
# library and stamp writer they share, and the gate. The feature's review round 1 (B2) added
# every file the orchestrator allowlist executes and everything those import:
# orchestration-capture.sh and `analysis/` whole — its entry points import roots.py,
# routing.py, pricing.py and transcript.py, and a list of imports would drift.
AUDIT_TOOLING_PATHS=("hooks/" "analysis/" "plan-runner-roots.sh" "plan-runner-lib.sh"
                     "stamp-timing.sh" "feature-start.sh" "feature-close.sh" "run-plans.sh"
                     "run-verify.sh" "run-review.sh" "run-batch.sh" "orchestration-start.sh"
                     "orchestration-capture.sh" "session-start.sh" "self/gate.sh"
                     "templates/SECURITY_AUDIT.md")
# conformance.py joined them with the brief-conformance checks (self/features/
# brief-conformance-checks/, R2): the close refuses on what it reads and pr.sh marks the PR
# on what it prints, so a change to it is a change to an enforcing file.
AUDIT_TOOLING_PATHS+=("conformance.py")
AUDIT_SETTINGS_PATH=".claude/"
AUDIT_CONSUMER_PREFIX="agentTooling/"
# Where the default branch is looked up (audit_default_base), and a symlink's git mode
AUDIT_REMOTE="origin"
AUDIT_DEFAULT_BRANCH="main"
GIT_SYMLINK_MODE="120000"

# is_audit_stem <stem> — true for `NN-audit-<model>`.
is_audit_stem() { [[ "${1:-}" =~ $AUDIT_STEM_RE ]]; }

# ── The conformance check (self/features/brief-conformance-checks/, LIFECYCLE.md → "The
# owner's brief and the conformance check") ─────────────────────────────────────
# A feature carrying <features>/<slug>/OWNER_BRIEF.md gets a third kind of review-queue plan,
# `NN-conformance-<model>.md`, queued by run-review.sh with the review's NN and model so it
# sorts between the audit and the review (the review stays last and keeps the held plan_end).
# It is no round: completed_review_count and latest_review_plan skip it, as they skip the
# audit. Its answer is <features>/<slug>/CONFORMANCE_REPORT_NAME, written by the runner.
CONFORMANCE_STEM_RE='^[0-9]+-conformance-[a-z]+$'
CONFORMANCE_STEM_INFIX="-conformance-"
CONFORMANCE_REPORT_NAME="conformance-report.md"
OWNER_BRIEF_NAME="OWNER_BRIEF.md"
# The helper that reads the brief and the reports (executed, never sourced), and its exit
# code for a brief with no Scope section — every item is then owned, as before the section
# existed (conformance.py's EXIT_NO_SCOPE; self/tests/owner-brief-scope.sh holds the two in step)
CONFORMANCE_SCRIPT_NAME="conformance.py"
CONFORMANCE_NO_SCOPE_RC=5
# The owner's rulings on items of the brief (self/features/owner-brief-scope/):
# <features>/<slug>/rulings.md, recorded by the feature's coordinator and committed alone
# under `<slug>: rulings`. The review and the conformance check are handed it as a record
# and judge every owned item all the same; the close does not refuse on the owned items it
# names, and lists every one in the PR with the check's own answer and the commit that last
# wrote the file. hooks/wire-settings.py restates this name, and the two FEATURES_LABELs
# resolve_roots sets, in the Edit ask rule on the file (self/tests/owner-brief-scope.sh W1).
OWNER_RULINGS_NAME="rulings.md"
RULINGS_COMMIT_SUFFIX=": rulings"
# The variable conformance.py reads the repo's BACKLOG file from (its BACKLOG_PATH_ENV): the
# lifecycle requires that file of every feature, so the conformance check's out-of-scope
# listing leaves it out (self/features/owner-decisions-section/, owner item 3).
# run-review.sh and feature-close.sh export it, as backlog_path_from_top prints it.
CONFORMANCE_BACKLOG_ENV="CONFORMANCE_BACKLOG_PATH"
# The class conformance.py scope prints for an item to judge (its SCOPE_OWNED)
SCOPE_CLASS_OWNED="owned"

# is_conformance_stem <stem> — true for `NN-conformance-<model>`.
is_conformance_stem() { [[ "${1:-}" =~ $CONFORMANCE_STEM_RE ]]; }

# audit_paths — the hook paths for this layout, one per line.
audit_paths() {
  local path prefix=""
  (( ${SELF_MODE:-0} )) || prefix="$AUDIT_CONSUMER_PREFIX"
  for path in "${AUDIT_TOOLING_PATHS[@]}"; do printf '%s\n' "$prefix$path"; done
  printf '%s\n' "$AUDIT_SETTINGS_PATH"
}

# is_audit_path <path> — true when <path> is one of audit_paths, or under one that is a
# directory prefix, or is such a prefix's bare name.
is_audit_path() {
  local path="$1" hook prefix=""
  (( ${SELF_MODE:-0} )) || prefix="$AUDIT_CONSUMER_PREFIX"
  for hook in "${AUDIT_TOOLING_PATHS[@]/#/$prefix}" "$AUDIT_SETTINGS_PATH"; do
    if [[ "$hook" == */ ]]; then
      [[ "$path" == "$hook"* || "$path" == "${hook%/}" ]] && return 0
    elif [[ "$path" == "$hook" ]]; then
      return 0
    fi
  done
  return 1
}

# audit_paths_in_range <checkout> <git-diff-range> — the files of `git diff <range>` that
# are audit paths, one per line. Renames are off (`--no-renames`: a `git mv hooks x` is a
# deletion of every hooks/ file, never a rename that hides them) and names are read NUL
# separated, so a name git would quote (non-ASCII, a newline) is matched as it is.
# Submodules are never ignored (`--ignore-submodules=none`): a gitlink under an audit path is
# listed whatever `.gitmodules` or `diff.ignoreSubmodules` say (self/features/
# close-after-filing/, security audit round 2, B2). Returns 1
# when git cannot produce the diff, so a caller fails closed.
audit_paths_in_range() {
  local checkout="$1" range="$2" raw path
  raw="$(git -C "$checkout" diff --no-renames --ignore-submodules=none --name-only -z "$range" 2>/dev/null | tr '\0' '\n'; exit "${PIPESTATUS[0]}")" || return 1
  while IFS= read -r path; do
    [[ -n "$path" ]] || continue
    if is_audit_path "$path"; then echo "$path"; fi
  done <<<"$raw"
  return 0
}

# audit_diff_base <checkout> <base> — the ref a close diffs from without fetching:
# origin/<base> when that ref exists, else <base> (run-review.sh fetches first instead,
# review_diff_base).
audit_diff_base() {
  local checkout="$1" base="$2"
  if git -C "$checkout" rev-parse --verify -q "refs/remotes/origin/$base^{commit}" >/dev/null 2>&1; then
    echo "origin/$base"
  else
    echo "$base"
  fi
}

# audit_paths_touched <checkout> <diff-base> — the files of `<diff-base>...HEAD` under a
# hook path, one per line; nothing for a diff that touches none. Returns 1 when git cannot
# produce the diff, so a caller fails closed rather than reading "no hook change".
audit_paths_touched() {
  local checkout="$1" diff_base="$2" default touched extra
  touched="$(audit_paths_in_range "$checkout" "$diff_base...HEAD")" || return 1
  # Also against the default branch (round 2, N11): a manifest `base` naming the feature's
  # own commit makes `base...HEAD` empty, and the merge-base with the default branch does
  # not move with it. A default branch that cannot be found adds nothing.
  default="$(audit_default_base "$checkout")"
  if [[ -n "$default" && "$default" != "$diff_base" ]]; then
    extra="$(audit_paths_in_range "$checkout" "$default...HEAD")" || return 1
    touched="$(printf '%s\n%s\n' "$touched" "$extra" | awk 'NF && !seen[$0]++')"
  fi
  [[ -z "$touched" ]] || printf '%s\n' "$touched"
}

# audit_default_base <checkout> — the remote's default branch as a ref this checkout has
# (`origin/HEAD`'s target, else `origin/main`, else the local `main`), or nothing.
audit_default_base() {
  local checkout="$1" ref
  ref="$(git -C "$checkout" symbolic-ref -q --short "refs/remotes/$AUDIT_REMOTE/HEAD" 2>/dev/null)"
  if [[ -n "$ref" ]] && git -C "$checkout" rev-parse -q --verify "$ref^{commit}" >/dev/null 2>&1; then
    echo "$ref"; return 0
  fi
  for ref in "$AUDIT_REMOTE/$AUDIT_DEFAULT_BRANCH" "$AUDIT_DEFAULT_BRANCH"; do
    if git -C "$checkout" rev-parse -q --verify "$ref^{commit}" >/dev/null 2>&1; then
      echo "$ref"; return 0
    fi
  done
}

# audit_symlinks <checkout> — every symlink at or under an audit path in the working tree
# (tracked, or untracked and not ignored), one per line. A symlink there makes what the
# hook runs differ from what any diff of the audit paths shows (round 2, N10), so the
# review runner refuses to queue a pass over one and the close refuses a judged tree with one.
audit_symlinks() {
  local checkout="$1" path prefix=""
  (( ${SELF_MODE:-0} )) || prefix="$AUDIT_CONSUMER_PREFIX"
  for path in "${AUDIT_TOOLING_PATHS[@]/#/$prefix}" "$AUDIT_SETTINGS_PATH"; do
    path="${path%/}"
    [[ -L "$checkout/$path" ]] && echo "$path"
  done
  while IFS= read -r -d '' path; do
    is_audit_path "$path" && [[ -L "$checkout/$path" ]] && echo "$path"
  done < <(git -C "$checkout" ls-files -z --cached --others --exclude-standard 2>/dev/null)
  return 0
}

# audit_symlinks_at <checkout> <commit> — the same, for a committed tree (mode 120000).
audit_symlinks_at() {
  local checkout="$1" commit="$2" mode path
  while IFS=$'\t' read -r mode path; do
    [[ "${mode%% *}" == "$GIT_SYMLINK_MODE" ]] && is_audit_path "$path" && echo "$path"
  done < <(git -C "$checkout" ls-tree -r --full-tree "$commit" 2>/dev/null)
  return 0
}

# audit_tree_fingerprint <checkout> — one line per file under an audit path in the working
# tree (tracked, or untracked and not ignored): its path and its blob id, a symlink's by its
# target. Two equal fingerprints are one hook as far as the audit is concerned; run-review.sh
# takes one when the audit plan finishes and one at the stamp, and an audit whose hook
# changed in between is not stamped clean (security audit round 1, F3).
audit_tree_fingerprint() {
  local checkout="$1" path
  while IFS= read -r -d '' path; do
    is_audit_path "$path" || continue
    if [[ -L "$checkout/$path" ]]; then
      printf '%s link %s\n' "$path" "$(readlink "$checkout/$path")"
    elif [[ -f "$checkout/$path" ]]; then
      # The mode too (round 2, N10): an executable bit is part of what runs
      printf '%s blob %s %s\n' "$path" "$([[ -x "$checkout/$path" ]] && echo x || echo -)" \
        "$(git -C "$checkout" hash-object --no-filters -- "$path" 2>/dev/null)"
    else
      printf '%s absent\n' "$path"
    fi
  done < <(git -C "$checkout" ls-files -z --cached --others --exclude-standard 2>/dev/null)
}

# audit_plan_matches_template <template> <plan-file> [slug] — exit 0 when the plan is the
# template rendered by run-review.sh (its NN, the slug, a diff base, and a files block of
# only "- `path`" lines), 1 otherwise. The close holds the completed audit plan at the judged
# head to it, so a hand-written brief cannot stand in for the template (round 2, N8).
audit_plan_matches_template() {
  python3 -B - "$1" "$2" "${3:-}" <<'MATCH'
import re, sys
template_path, plan_path, slug = sys.argv[1:4]
try:
    template = open(template_path, encoding="utf-8").read().rstrip("\n")
    plan = open(plan_path, encoding="utf-8").read().rstrip("\n")
except (OSError, UnicodeDecodeError):
    sys.exit(1)
fields = {"{{NN}}": r"(?P<nn>[0-9]+)", "{{SLUG}}": r"(?P<slug>[a-z0-9]+(?:-[a-z0-9]+)*)",
          "{{DIFF_BASE}}": r"(?P<base>[A-Za-z0-9_./-]+)", "{{FILES}}": r"(?P<files>(?:- `[^`\n]+`\n?)+)"}
seen, pattern = set(), ""
for piece in re.split(r"(\{\{[A-Z_]+\}\})", template):
    if piece in fields:
        name = re.search(r"\?P<(\w+)>", fields[piece]).group(1)
        pattern += ("(?P=%s)" % name) if name in seen else fields[piece]
        seen.add(name)
    else:
        pattern += re.escape(piece)
match = re.fullmatch(pattern, plan)
sys.exit(0 if match and (not slug or match.group("slug") == slug) else 1)
MATCH
}

# audit_report_unclassed <report-file> — one line per problem with the report's `## Findings`
# section, nothing when every finding is classed non-blocking; always returns 0. The close
# runs it on a `Verdict: clean` report (LIFECYCLE.md → "The security audit", the repository
# owner's ruling 2026-11-16): a clean verdict means no blocking finding, so a `blocking` row,
# a row whose FIRST cell is neither class, any other line in the section, or no such section
# at all is a problem — fail closed. The class is the first cell only, so a `|` in a later
# cell (a command, in backticks) cannot move it. Problems read `blocking: <row>`,
# `unclassified: <line>` or `no <heading> section`.
audit_report_unclassed() {
  awk -v heading="$AUDIT_FINDINGS_HEADING" -v blocking="$AUDIT_CLASS_BLOCKING" \
      -v nonblocking="$AUDIT_CLASS_NON_BLOCKING" -v none="$AUDIT_FINDINGS_NONE" \
      -v classhead="$AUDIT_CLASS_HEADER" '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    { line = $0; sub(/[ \r]+$/, "", line) }
    line == heading { found = 1; inside = 1; header = 0; next }
    !inside { next }
    line ~ /^## / { inside = 0; next }
    line ~ /^[ \t]*$/ { next }
    line == none { next }
    line ~ /^\|/ {
      if (line ~ /^[-|: \t]+$/) next
      cell = substr(line, 2)
      cut = index(cell, "|")
      if (cut) cell = substr(cell, 1, cut - 1)
      cell = tolower(trim(cell)); gsub(/`/, "", cell); cell = trim(cell)
      # The header is the first row of each section, and only a row whose first cell is
      # `class`: a table with no header has its first finding read as one, never skipped
      if (!header && cell == classhead) { header = 1; next }
      if (cell == nonblocking) next
      print ((cell == blocking) ? "blocking: " : "unclassified: ") line
      next
    }
    { print "unclassified: " line }
    END { if (!found) print "no " heading " section" }
  ' "$1"
  return 0
}

# audit_escalated_rounds <checkout> <judged-head> <feature-rel> <slug> — <feature-rel> is
# relative to the checkout's top level (the close's FEATURE_REL). How many escalated audit
# rounds <judged-head> (inclusive) holds: round commits a review pass recorded
# (round_commits_recorded below — never a commit only its subject names), one per round
# number, changing <feature-rel>/audit-report.md, whose copy of that file opens `Verdict:
# escalated`. The report is read from git, never the working tree — the same trust the close
# already places in a round commit for the current report. A round the runner stamped `stale`
# counts when its report said escalated, and one whose report said clean does not. Prints the
# count (0 for a head git cannot read).
audit_escalated_rounds() {
  local checkout="$1" head="$2" feature_rel="$3" slug="$4" report_rel sha number count=0 counted=" " tmp
  report_rel="$feature_rel/$AUDIT_REPORT_NAME"
  tmp="$(mktemp "${TMPDIR:-/tmp}/audit-rounds.XXXXXX")" || { echo 0; return 0; }
  while read -r sha number; do
    [[ -n "$sha" && "$counted" != *" $number "* ]] || continue
    [[ -n "$(git -C "$checkout" diff-tree -r --root --no-commit-id --name-only "$sha" -- ":(top)$report_rel" 2>/dev/null)" ]] || continue
    git -C "$checkout" show "$sha:$report_rel" > "$tmp" 2>/dev/null || continue
    if [[ "$(report_verdict "$tmp")" == "$VERDICT_ESCALATED" ]]; then
      count=$((count + 1))
      counted+="$number "
    fi
  done < <(round_commits_recorded "$checkout" "$head" "$feature_rel" "$slug")
  rm -f "$tmp"
  echo "$count"
}

# ── Round commits, bound to the pass that made them (self/features/round-integrity/) ──
# A round is the commit run-review.sh makes under `<slug>: review round <N>` — but a subject
# is a string anyone can type, so a commit counts as round N only when a review pass RECORDED
# it: a `plan_end` line of a review plan (not the audit's, not the conformance check's) in the
# feature's timing.jsonl whose `head` is that commit's sha and whose `round` is N. The runner
# writes that line right after making the commit (run-review.sh: flush_plan_end with head=<the
# commit>), under the round the pass fixed at its start; a line written before lines carried
# a round binds its head to whatever round the subject gives (round_head_recorded): it says
# which commit its pass made, and nothing about the number. The working tree's
# timing.jsonl, which is where the close reads the judged round's own verdict and head.
# Every reader of a round — the escalated-audit-round count above, the close's carry-forward
# and the round budget — goes through these, and the close refuses a branch that holds a
# round commit no pass recorded, or two under one round number (round_commit_problems).

# round_timing_file <checkout> <feature-rel> — the feature's timing.jsonl in <checkout>'s tree
round_timing_file() {
  local top
  top="$(git -C "$1" rev-parse --show-toplevel 2>/dev/null)" || top=""
  echo "${top:-$1}/$2/timing.jsonl"
}

# What round_recorded_heads prints for a plan_end written before lines carried a round
ROUND_UNSTAMPED="*"

# round_recorded_heads <timing-file> — `<sha> <round>` for every review plan's plan_end that
# names a head (ROUND_UNSTAMPED for its round when it carries none); nothing for a missing
# file. A line jq cannot parse is skipped, not fatal.
round_recorded_heads() {
  [[ -f "$1" ]] || return 0
  jq -R -r --arg are "$AUDIT_STEM_RE" --arg cre "$CONFORMANCE_STEM_RE" '
    fromjson? | select(type == "object" and .event == "plan_end")
    | select((.head | type) == "string" and (.head | length) > 0)
    | select((.plan | type) == "string" and (.plan | length) > 0 and ((.plan | test($are)) or (.plan | test($cre)) | not))
    | "\(.head) \(.round // "'"$ROUND_UNSTAMPED"'")"' "$1" 2>/dev/null
}

# round_head_recorded <heads> <sha> <n> — status 0 when round_recorded_heads' output <heads>
# binds <sha> to round <n>: a line naming that round, or one stamped before lines carried a
# round, which binds its head to whatever round the subject gives
round_head_recorded() {
  grep -Fxq -- "$2 $3" <<<"$1" || grep -Fxq -- "$2 $ROUND_UNSTAMPED" <<<"$1"
}

# round_commits <checkout> <tip> <slug> [first-parent] — `<sha> <N>` for every commit
# reachable from <tip> whose subject is exactly `<slug>: review round <N>`, newest first.
# Every parent by default, so a round subject on a merged side branch is found too;
# `first-parent` walks the branch's own line only.
round_commits() {
  local checkout="$1" tip="$2" slug="$3" walk=() sha subject
  if [[ "${4:-}" == first-parent ]]; then walk=(--first-parent); fi
  while IFS=' ' read -r sha subject; do
    [[ -n "$sha" && "$subject" =~ ^"$slug$AUDIT_ROUND_SUBJECT_INFIX"([0-9]+)$ ]] || continue
    echo "$sha ${BASH_REMATCH[1]}"
  done < <(git -C "$checkout" log ${walk[@]+"${walk[@]}"} --format='%H %s' "$tip" -- 2>/dev/null)
}

# round_commits_recorded <checkout> <tip> <feature-rel> <slug> [first-parent] — the lines of
# round_commits a review pass recorded, newest first
round_commits_recorded() {
  local checkout="$1" tip="$2" feature_rel="$3" slug="$4" heads sha number
  heads="$(round_recorded_heads "$(round_timing_file "$checkout" "$feature_rel")")"
  [[ -n "$heads" ]] || return 0
  while read -r sha number; do
    [[ -n "$sha" ]] || continue
    if round_head_recorded "$heads" "$sha" "$number"; then echo "$sha $number"; fi
  done < <(round_commits "$checkout" "$tip" "$slug" "${5:-}")
}

# round_commit <checkout> <tip> <feature-rel> <slug> <n> — the sha of the recorded round <n>
# commit on <tip>'s first-parent line, or nothing
round_commit() {
  local sha number
  while read -r sha number; do
    if [[ -n "$sha" && "$number" == "$5" ]]; then
      echo "$sha"
      return 0
    fi
  done < <(round_commits_recorded "$1" "$2" "$3" "$4" first-parent)
}

# round_commit_problems <checkout> <tip> <feature-rel> <slug> — one line per round commit
# reachable from <tip> (every parent) that no review pass recorded, and one per round number
# that two or more round commits carry, naming the commits; nothing when every round commit
# is its own pass's
round_commit_problems() {
  local checkout="$1" tip="$2" feature_rel="$3" slug="$4" heads listed sha number others seen=" "
  heads="$(round_recorded_heads "$(round_timing_file "$checkout" "$feature_rel")")"
  listed="$(round_commits "$checkout" "$tip" "$slug")"
  while read -r sha number; do
    [[ -n "$sha" ]] || continue
    if ! round_head_recorded "$heads" "$sha" "$number"; then
      echo "commit ${sha:0:12} '$slug$AUDIT_ROUND_SUBJECT_INFIX$number' was recorded by no review pass: no review plan's plan_end in timing.jsonl names it as round $number's head"
    fi
    [[ "$seen" != *" $((10#$number)) "* ]] || continue
    seen+="$((10#$number)) "
    others="$(awk -v n="$number" -v s="$sha" '$1 != s && $2 + 0 == n + 0 { printf " %s", substr($1, 1, 12) }' <<<"$listed")"
    if [[ -n "$others" ]]; then
      echo "commits ${sha:0:12}$others all carry round $((10#$number))'s subject — a round is one commit, made by its pass"
    fi
  done <<<"$listed"
}

# ── The round budget (self/features/conformance-carry-forward/; LIFECYCLE.md → "The round
# budget") ────────────────────────────────────────────────────────────────────
# What a docs-only change may touch: a file of this name, anywhere, and the repo's BACKLOG
# file — the two kinds of file a round is reworked for that no review or audit judges as
# code. Left a regular, non-executable file (ROUND_DOCS_FILE_MODE), or deleted.
ROUND_DOCS_FILE_NAME="README.md"
ROUND_DOCS_FILE_MODE="100644"

# What a docs-only change may touch in the feature's own directory, beside its bookkeeping
# (CONFORMANCE_BOOKKEEPING): a document, by extension, left a regular non-executable file.
# A prototype/x.py or any other deliverable there is code, which the conformance diff reads.
ROUND_DOCS_FEATURE_EXTENSIONS="md txt"
# How a refusal names what a docs-only change may touch
ROUND_DOCS_WHAT="a $ROUND_DOCS_FILE_NAME or the BACKLOG left a regular file, the feature's own bookkeeping, or a .${ROUND_DOCS_FEATURE_EXTENSIONS// /, .} document in the feature's own directory left a regular file"

# round_feature_bookkeeping <rel> — status 0 when <rel>, relative to the feature's directory,
# is a member of CONFORMANCE_BOOKKEEPING: under a member ending `/`, matching a member holding
# a `*` as a glob, or equal to any other member
round_feature_bookkeeping() {
  local rel="$1" member
  for member in "${CONFORMANCE_BOOKKEEPING[@]}"; do
    case "$member" in
      */) [[ "$rel" == "$member"* ]] && return 0 ;;
      *\**) [[ "$rel" == $member ]] && return 0 ;;
      *) [[ "$rel" == "$member" ]] && return 0 ;;
    esac
  done
  return 1
}

# round_docs_path <checkout> <tree-ish> <path> <feature-rel> <backlog-rel> — status 0 when
# <path>, as <tree-ish> holds it, is one a docs-only round may change: the feature's own
# bookkeeping (round_feature_bookkeeping), which no check's diff reads; or, left a regular
# non-executable file or gone, a README.md or the BACKLOG anywhere, or a document by extension
# (ROUND_DOCS_FEATURE_EXTENSIONS) in the feature's own directory. Anything else there — a
# deliverable the conformance diff reads, a prototype/x.py — is not docs-only
# (self/features/round-integrity/, item 3). <tree-ish> empty reads the working tree's file.
round_docs_path() {
  local checkout="$1" tree="$2" path="$3" feature_rel="$4" backlog_rel="$5" mode top document=0 extension
  if [[ "$path" == "$feature_rel"/* ]]; then
    round_feature_bookkeeping "${path#"$feature_rel"/}" && return 0
    if [[ "${path##*/}" == *.* ]]; then
      for extension in $ROUND_DOCS_FEATURE_EXTENSIONS; do
        [[ "${path##*.}" == "$extension" ]] && document=1
      done
    fi
  fi
  (( document )) || [[ "${path##*/}" == "$ROUND_DOCS_FILE_NAME" || "$path" == "$backlog_rel" ]] || return 1
  if [[ -z "$tree" ]]; then
    top="$(git -C "$checkout" rev-parse --show-toplevel 2>/dev/null)" || return 1
    [[ -n "$top" ]] || return 1
    [[ ! -e "$top/$path" && ! -L "$top/$path" ]] && return 0
    [[ -f "$top/$path" && ! -L "$top/$path" && ! -x "$top/$path" ]]
    return
  fi
  # Gone from the tree is a deletion; there, its mode is read from the tree's own entry
  git -C "$checkout" cat-file -e "$tree:$path" 2>/dev/null || return 0
  mode="$(git -C "$checkout" ls-tree --full-tree "$tree" -- "$path" 2>/dev/null | awk '{ print $1; exit }')"
  [[ "$mode" == "$ROUND_DOCS_FILE_MODE" ]]
}

# round_rework_uncovered <checkout> <previous-round-sha> <feature-rel> <backlog-rel> <base-ref>
# — nothing when everything since the previous round's commit is docs-only or merge-only,
# else ONE line saying what is not. Decided from git alone, commit by commit along HEAD's
# first-parent line, so no step is anyone's judgment:
#   - a commit with one parent is docs-only when every path it changes is a docs path
#     (round_docs_path) — a commit of the feature's own records changes nothing else;
#   - a commit with two parents is merge-only when its second parent is on <base-ref> and
#     its tree is exactly what git makes of merging the two (`git merge-tree --write-tree`):
#     a conflict resolved by hand, or anything slipped into the merge, is not;
#   - anything else — more parents, a commit git cannot read — is not covered;
#   - nor is a working tree that differs from HEAD in any other path, tracked or not.
# Fail closed throughout: an empty <previous-round-sha>, a git that cannot answer, or a git
# with no `merge-tree --write-tree` leaves the round uncovered.
round_rework_uncovered() {
  local checkout="$1" previous="$2" feature_rel="$3" backlog_rel="$4" base_ref="$5"
  local sha parents first second merged path listed
  if [[ -z "$previous" ]]; then
    echo "the previous round's commit is not on this branch, so what changed since it cannot be read"
    return 0
  fi
  if ! listed="$(git -C "$checkout" rev-list --first-parent "$previous..HEAD" 2>/dev/null)"; then
    echo "git cannot list the commits since the previous round's commit ${previous:0:7}"
    return 0
  fi
  for sha in $listed; do
    parents="$(git -C "$checkout" rev-list --parents -n 1 "$sha" 2>/dev/null)" || parents=""
    read -r _ first second merged <<<"$parents"
    if [[ -z "$first" || -n "$merged" ]]; then
      echo "commit ${sha:0:7} is neither a one-parent commit nor a two-parent merge"
      return 0
    fi
    if [[ -n "$second" ]]; then
      if ! git -C "$checkout" merge-base --is-ancestor "$second" "$base_ref" 2>/dev/null; then
        echo "merge ${sha:0:7} brings in ${second:0:7}, which is not on $base_ref — only a merge of the base is merge-only"
        return 0
      fi
      merged="$(git -C "$checkout" merge-tree --write-tree "$first" "$second" 2>/dev/null | head -n 1)" || merged=""
      if [[ -z "$merged" || "$merged" != "$(git -C "$checkout" rev-parse "$sha^{tree}" 2>/dev/null)" ]]; then
        echo "merge ${sha:0:7} is not the merge git makes of its two parents — a conflict resolved by hand, or a change of its own, is not merge-only"
        return 0
      fi
      continue
    fi
    while IFS= read -r -d '' path; do
      if ! round_docs_path "$checkout" "$sha" "$path" "$feature_rel" "$backlog_rel"; then
        echo "commit ${sha:0:7} changes $path, which is not $ROUND_DOCS_WHAT — not docs-only"
        return 0
      fi
    done < <(git -C "$checkout" diff-tree -r --no-renames --no-commit-id --name-only -z "$first" "$sha" 2>/dev/null)
  done
  while IFS= read -r -d '' path; do
    if ! round_docs_path "$checkout" "" "$path" "$feature_rel" "$backlog_rel"; then
      echo "the working tree changes $path, uncommitted, which is not $ROUND_DOCS_WHAT — not docs-only"
      return 0
    fi
  done < <(git -C "$checkout" diff --no-renames --name-only -z HEAD 2>/dev/null; git -C "$checkout" ls-files --others --exclude-standard --full-name -z 2>/dev/null)
}

# audit_findings_section <report-file> — the text of every `## Findings` section of the
# report (heading line excluded, up to the next `## ` heading), as audit_report_unclassed
# reads them. The close hands it to pr.sh, as the open findings of a capped audit.
audit_findings_section() {
  awk -v heading="$AUDIT_FINDINGS_HEADING" '
    { line = $0; sub(/[ \r]+$/, "", line) }
    line == heading { inside = 1; next }
    inside && line ~ /^## / { inside = 0 }
    inside { print $0 }
  ' "$1"
}

# latest_audit_plan <slug> — the stem of the highest-numbered audit plan in review/complete/
# or review/failed/, or nothing.
latest_audit_plan() {
  local slug="${1:-}" dir f stem number latest="" latest_number=0
  [[ -n "$slug" ]] || return 0
  for dir in "$FEATURES_DIR/$slug/review/complete" "$FEATURES_DIR/$slug/review/failed"; do
    [[ -d "$dir" ]] || continue
    for f in "$dir"/[0-9]*.md; do
      [[ -e "$f" && "$f" != *.progress.md ]] || continue
      stem="$(basename "${f%.md}")"
      is_audit_stem "$stem" || continue
      number="${stem%%[!0-9]*}"
      number=$((10#${number:-0}))
      if (( number > latest_number )) || [[ -z "$latest" ]]; then
        latest="$stem"; latest_number="$number"
      fi
    done
  done
  echo "$latest"
}

# audit_end_field <slug> <plan-stem> <key> — one detail of the LAST `audit_end` stamp for
# that plan in timing.jsonl (`verdict`, `head`), or nothing.
audit_end_field() {
  local slug="${1:-}" plan="${2:-}" key="${3:-}" path
  path="$FEATURES_DIR/$slug/timing.jsonl"
  [[ -f "$path" ]] || return 0
  jq -r --arg event "$AUDIT_END_EVENT" --arg plan "$plan" --arg key "$key" \
    'select(.event == $event and .plan == $plan) | .[$key] // empty' "$path" 2>/dev/null \
    | tail -1
}

# backlog_path_from_top — the repo's BACKLOG file as a diff of this repository names it: its
# path from the git toplevel (`agentTooling/self/BACKLOG.md` where the self layout is
# vendored), which is how the conformance check's out-of-scope lines would name it. Called
# after resolve_roots.
backlog_path_from_top() {
  echo "$(git -C "$REPO_DIR" rev-parse --show-prefix 2>/dev/null)$BACKLOG_LABEL"
}

resolve_roots() {
  local first_arg="${1:-}"
  local script_dir
  script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

  if [[ "$first_arg" == "--self" ]]; then
    SELF_MODE=1
    REPO_DIR="$script_dir"
    FEATURES_DIR="$script_dir/self/features"
    FEATURES_LABEL="self/features"
    SELF_ARG="--self "
    GATE_SCRIPT="$script_dir/self/gate.sh"
    GATE_SCRIPT_LABEL="self/gate.sh"
    GATE_REPORT_LABEL="self/gate-report.txt"
    PR_SCRIPT="$script_dir/self/pr.sh"
    REVIEW_REPORT="$script_dir/self/review-report.md"
    REVIEW_REPORT_LABEL="self/review-report.md"
    BACKLOG_LABEL="self/BACKLOG.md"
  else
    SELF_MODE=0
    REPO_DIR="$(cd "$script_dir/.." && pwd)"
    FEATURES_DIR="$REPO_DIR/plans/features"
    FEATURES_LABEL="plans/features"
    SELF_ARG=""
    GATE_SCRIPT="$REPO_DIR/plans/gate.sh"
    GATE_SCRIPT_LABEL="plans/gate.sh"
    GATE_REPORT_LABEL="plans/gate-report.txt"
    PR_SCRIPT="$REPO_DIR/plans/pr.sh"
    REVIEW_REPORT="$REPO_DIR/plans/review-report.md"
    REVIEW_REPORT_LABEL="plans/review-report.md"
    BACKLOG_LABEL="plans/BACKLOG.md"
  fi
}

# ── The harness's own records ─────────────────────────────────────────────────
# Which dirty paths in a feature's checkout are records the harness wrote, and which are
# somebody's work in progress. ONE reader, here rather than in either script that calls it:
# feature-capture.sh refuses its cost commit on this and feature-close.sh refuses the PR on
# it, and a close looser than the capture is a half-written file passing the check that runs
# BEFORE the PR only to be refused by the one that runs after it — the one moment the
# refusal exists to come before.

# The harness's own records, relative to the feature directory: everything the capture, the
# report, the window stamp, the runners' timing and the start's routing record write there,
# and what the cost commit may carry. Anything else dirty is somebody's work in progress.
# `routing.json` joined them when the routing record moved inside the feature it links
# (self/DESIGN-2026-09-18-ledger-and-routing.md §1): it is a cost record of this feature
# like the rest, written by feature-start.sh and rewritten by the capture's refresh.
COST_FILES="README.md planning.json report.md report.json routing.json timing.jsonl"
# The per-plan cost sidecars, which are not flat names: <queue>/<state>/<stem>.usage.json
# under the feature directory, one level deeper again for an archived batch. These are the
# runner's own two sets — QUEUE is exactly one of the three (run-plans.sh, run-verify.sh,
# run-review.sh) and the four states are what finalize_plan routes a plan between — and
# analysis/report.py holds the same two as QUEUE_DIRS and STATE_DIRS. Matching the names
# rather than any *.usage.json is what makes the stray refusal mean something: a
# .usage.json anywhere else under the feature directory was never the harness's.
COST_USAGE_QUEUES="auto verify review"
COST_USAGE_STATES="incomplete inprogress complete failed"
USAGE_SIDECAR_SUFFIX=".usage.json"

# ── The conformance diff's view of the feature's own directory (self/features/conformance-
# feature-deliverables/; LIFECYCLE.md → "The owner's brief and the conformance check") ──
# The feature's committed copy of its latest verdict, relative to the feature directory
# (self/features/review-report-never-tracked/). The same basename as the live report on
# purpose: the generated plans/.gitignore anchors `/review-report.md` to plans/ so that it
# ignores the live one and never this one. Read by run-review.sh (which writes it) and
# feature-close.sh (which reads the acceptance table from it).
ARCHIVED_REPORT_NAME="review-report.md"
# The queue of plans a human runs by hand (RUNNER.md → "Interactive plans"), beside the
# runners' own three in COST_USAGE_QUEUES
INTERACTIVE_QUEUE_NAME="interactive"
# The builder's own account of the feature, and its mid-build checkpoint (AGENT_PLANS.md)
FEATURE_NOTES_NAME="NOTES.md"
FEATURE_CHECKPOINT_NAME="CHECKPOINT.md"
# A gate report, should one ever be copied into the feature directory (the gate writes its
# own beside the gate script, <features>/../gate-report*.txt)
GATE_REPORT_GLOB="gate-report*.txt"
# The lifecycle's own bookkeeping in a feature's directory, relative to that directory: the
# conformance check's diff (run-review.sh) and the close's carry-forward change lists and
# tracked list (feature-close.sh) leave exactly these out of it, and nothing else there; the
# close also hands them to conformance.py (`--bookkeeping`), so evidence naming one carries
# nothing. Everything else in
# the directory — a FINDINGS.md, an audit, a prototype/ — is the feature's own deliverable and
# reaches the check, so a new deliverable name needs no change here. NOTES.md of
# conformance-feature-deliverables says why each member is in it. A trailing `/` is a whole
# directory; a `*` is git's pathspec wildcard. In order: the cost record (the manifest
# README.md among it), the plan queues with their sidecars and streams, the rework briefs, the
# round's three reports, the owner's words and rulings (the prompt carries both already), the
# builder's notes and checkpoint, and a gate report.
CONFORMANCE_BOOKKEEPING=()
read -r -a CONFORMANCE_BOOKKEEPING <<<"$COST_FILES"
for bookkeeping_queue in $COST_USAGE_QUEUES "$INTERACTIVE_QUEUE_NAME"; do
  CONFORMANCE_BOOKKEEPING+=("$bookkeeping_queue/")
done
unset bookkeeping_queue
CONFORMANCE_BOOKKEEPING+=("$ESCALATIONS_DIR_NAME/" "$ARCHIVED_REPORT_NAME" "$AUDIT_REPORT_NAME"
                          "$CONFORMANCE_REPORT_NAME" "$OWNER_BRIEF_NAME" "$OWNER_RULINGS_NAME"
                          "$FEATURE_NOTES_NAME" "$FEATURE_CHECKPOINT_NAME" "$GATE_REPORT_GLOB")

# conformance_bookkeeping_excludes <feature-rel> [<magic>] — CONFORMANCE_EXCLUDES set to one
# `:(exclude)` pathspec (`:(<magic>,exclude)` with a magic, e.g. `top`) per member of
# CONFORMANCE_BOOKKEEPING, under <feature-rel>
conformance_bookkeeping_excludes() {
  local feature_rel="$1" magic="${2:+$2,}" member
  CONFORMANCE_EXCLUDES=()
  for member in "${CONFORMANCE_BOOKKEEPING[@]}"; do
    CONFORMANCE_EXCLUDES+=(":(${magic}exclude)$feature_rel/$member")
  done
}
# What feature-capture.sh's annotation step may rewrite under ANOTHER feature's directory
# in this corpus: the frozen record whose `sessions[].also_claimed_by` the claims ledger
# changed, and the two reports rendered from it. Those three files and no others — and only
# for the slugs the annotation actually returned, which is stray_paths' second argument.
ANNOTATION_FILES="planning.json report.md report.json"
# The admitted-siblings argument for every caller that has annotated nothing: the capture
# before its annotation step, and the close, which never annotates at all. Named so the two
# call sites read as the same decision rather than as two empty strings.
NO_SIBLINGS=""

# stray_labels <slug> <checkout> — the three path labels stray_paths reads, as globals.
#
# Globals rather than three more arguments, and one function rather than a copy in each
# caller: they are `git status` prefixes, all derived from the same three facts — this
# copy's REPO_DIR, the checkout it lives in, and the slug — and two callers deriving them
# apart is the drift this shared reader exists to end. Both callers call this once, before
# any stray_paths call. The names are the ones feature-capture.sh already used:
#
#   FEATURE_REL   <repo>/<features>/<slug>    this feature's own directory
#   FEATURES_REL  <repo>/<features>           the corpus above it
#   STRAY_SLUG    the slug, which tells this feature's directory from a sibling's
#
# There was a fourth, ROUTING_REL, for `<repo>/<...>/routing` — gone with the directory it
# named, now that a routing record is a `COST_FILES` entry inside the feature it links
# (self/DESIGN-2026-09-18-ledger-and-routing.md §1).
#
# <repo> is "" in a standalone checkout and `agentTooling/` where this directory is
# vendored, which is what a status line carries in front of every path.
stray_labels() {
  local slug="$1" checkout="$2" rel
  rel="${REPO_DIR#"$checkout"}"; rel="${rel#/}"
  STRAY_SLUG="$slug"
  FEATURE_REL="${rel:+$rel/}$FEATURES_LABEL/$slug"
  FEATURES_REL="${rel:+$rel/}$FEATURES_LABEL"
}

# is_cost_usage_path <feature-relative path> — one of the per-plan sidecars above:
# <queue>/<state>/… ending in .usage.json. What follows the state directory is left
# unconstrained, so an archived batch's extra level still matches.
is_cost_usage_path() {
  local name="$1" queue rest state
  case "$name" in *"$USAGE_SIDECAR_SUFFIX") ;; *) return 1 ;; esac
  case "$name" in */*/*) ;; *) return 1 ;; esac      # needs a queue AND a state above it
  queue="${name%%/*}"
  rest="${name#*/}"
  state="${rest%%/*}"
  case " $COST_USAGE_QUEUES " in *" $queue "*) ;; *) return 1 ;; esac
  case " $COST_USAGE_STATES " in *" $state "*) ;; *) return 1 ;; esac
  return 0
}

# Returned by stray_paths (below) when it could not judge the tree at all — one of the
# labels stray_labels sets was empty, so the loop never ran. A programming error,
# never a dirty tree: the caller either never called stray_labels for this checkout, or
# called it for a different slug or checkout and read the reader before calling it again.
STRAY_UNJUDGED_RC=2

# stray_paths <`git status --porcelain --untracked-files=all` output> <admitted slugs>
#
# stdout is the list of dirty paths that are NOT records the caller may commit, one per
# line; empty means every dirty path is one the harness writes: a COST_FILES name (the
# routing record among them) or a sidecar under THIS feature's directory, or one of the
# three ANNOTATION_FILES under the directory of a sibling named in <admitted slugs>
# (space-separated; empty admits none).
#
# The RETURN CODE says whether that stdout may be trusted, and every caller must check
# it: 0 means the loop below ran and stdout is the complete list; STRAY_UNJUDGED_RC means
# it did not run — FEATURE_REL, FEATURES_REL or STRAY_SLUG was not set, so
# stray_labels was never called (or was called and something after it unset one of its
# globals). A caller that reads stdout without checking the code has the fail-open bug
# back: under `set -uo pipefail`, an unset label used to let `set -u` kill only the
# command substitution's subshell that wraps this call, so `STRAY="$(stray_paths …)"`
# came back empty and read as "nothing is stray" — the close opened a PR over a dirty
# tree and the capture pushed it. Every caller here is
# `if ! STRAY="$(stray_paths …)"; then refuse …; fi`, which refuses on this explicit
# check AND on any other way the subshell can die, not only on these names going
# missing.
#
# That last arm is feature-capture.sh's annotation step, and it is the whole reason the
# admitted list is an argument rather than a rule. A record another feature froze is a cost
# record under that feature's directory, so refusing it outright would refuse every capture
# that found a shared session — while admitting it unconditionally admits a sibling's record
# somebody re-rendered by hand an hour earlier, which this run neither wrote nor commits and
# would push the branch still dirty. So: nothing before the annotation, exactly the slugs
# `capture_planning.py --annotate-frozen` returned after it, and nothing for the close,
# which annotates nothing.
stray_paths() {
  local admitted=" ${2:-} " line path rel name other
  local missing=""
  [[ -n "${FEATURE_REL:-}" ]]  || missing="FEATURE_REL"
  [[ -n "${FEATURES_REL:-}" ]] || missing="${missing:+$missing, }FEATURES_REL"
  [[ -n "${STRAY_SLUG:-}" ]]   || missing="${missing:+$missing, }STRAY_SLUG"
  if [[ -n "$missing" ]]; then
    echo "stray_paths: $missing not set — call stray_labels <slug> <checkout> first" >&2
    return "$STRAY_UNJUDGED_RC"
  fi
  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    path="${line:3}"                       # `XY <path>`; nothing here is ever a rename
    case "$path" in
      "$FEATURE_REL"/*)
        name="${path#"$FEATURE_REL"/}"
        case " $COST_FILES " in *" $name "*) continue ;; esac
        if is_cost_usage_path "$name"; then continue; fi
        ;;
      "$FEATURES_REL"/*/*)
        rel="${path#"$FEATURES_REL"/}"     # <other-slug>/<rest>
        other="${rel%%/*}"
        name="${rel#*/}"
        if [[ "$other" != "$STRAY_SLUG" ]] && [[ "$admitted" == *" $other "* ]]; then
          case " $ANNOTATION_FILES " in *" $name "*) continue ;; esac
        fi
        ;;
    esac
    echo "$path"
  done <<<"$1"
}

# level_expectations <sentinel-path>
#
# A sentinel (NN-gate.md) may say what its level does NOT own, so the gate's verdict is
# about this level and not about tests that are red by design until a level above builds
# them (the first tiered pilot spent a tier-1 and a tier-2 pass on a level that was green
# everywhere it owned). Two directives, each on its own line, each optional:
#
#   expected-red: <glob> [<glob>...]   test paths the gate's test run ignores at this level
#   defer: <label>, <label>, ...       gate sections recorded as deferred, not run
#
# Exported for the repo's gate.sh as GATE_EXPECTED_RED (space-separated) and GATE_DEFERRED
# (comma-separated); both empty for the final gate, which owns everything. A gate.sh that
# predates these ignores them and behaves as before.
level_expectations() {
  local sentinel="${1:-}"
  GATE_EXPECTED_RED=""
  GATE_DEFERRED=""
  [[ -f "$sentinel" ]] || { export GATE_EXPECTED_RED GATE_DEFERRED; return 0; }
  GATE_EXPECTED_RED="$(sed -n 's/^expected-red:[[:space:]]*//p' "$sentinel" | tr '\n' ' ' | sed 's/[[:space:]]*$//')"
  GATE_DEFERRED="$(sed -n 's/^defer:[[:space:]]*//p' "$sentinel" | tr '\n' ',' | sed 's/,[[:space:]]*$//')"
  export GATE_EXPECTED_RED GATE_DEFERRED
}

# manifest_field <readme> <key> — one field from the LAST ```json fence of a feature
# manifest, the fence analysis/capture_planning.py reads. A string prints bare, anything
# else as JSON; absent or null prints nothing, so a caller can test with [[ -n ... ]].
# Through jq so a manifest's markdown is parsed in exactly one place on the shell side.
#   base="$(manifest_field "$FEATURES_DIR/$FEATURE_SLUG/README.md" base)"
manifest_field() {
  local readme="$1" key="$2"
  [[ -f "$readme" ]] || return 0
  awk '/^```json[[:space:]]*$/{buf=""; f=1; next} /^```[[:space:]]*$/{if(f){last=buf}; f=0; next} f{buf=buf $0 "\n"} END{printf "%s", last}' "$readme" \
    | jq -r --arg k "$key" '.[$k] // empty | if type == "string" then . else tojson end' 2>/dev/null
}

# manifest_branch <readme> <slug> — the feature's branch: the fence's `branches[0]`
# (self/DESIGN-2026-10-05-cloud-execution.md §2 — every script reads it from here, none
# derives it from the slug). Locally that IS the slug, which is what feature-start.sh
# writes; in a cloud container it is the session's assigned `claude/…` branch. A fence
# with no `branches`, an empty list, a non-list, or no readable manifest at all prints
# the slug: what every manifest written before this reader holds, so the fallback can
# only ever reproduce the old rule, never invent a branch.
#   branch="$(manifest_branch "$FEATURES_DIR/$FEATURE_SLUG/README.md" "$FEATURE_SLUG")"
manifest_branch() {
  local readme="$1" slug="$2" branch
  branch="$(manifest_field "$readme" branches \
    | jq -r 'if type == "array" then (.[0] // empty) else empty end | select(type == "string")' 2>/dev/null)"
  echo "${branch:-$slug}"
}

# ── Pushing the feature's branch ───────────────────────────────────────────────
# The one place the lifecycle scripts run `git push` (self/features/cloud-checkpoint-push/):
# feature-capture.sh pushes with it after its cost commit, and under the cloud profile
# feature-start.sh and run-review.sh push with it as a checkpoint after the commits they
# make, since a container is reclaimed with whatever it never pushed. No retry and no
# backoff: a failed checkpoint is advisory, and every later checkpoint and the close's
# capture push the whole branch again.
# The remote a feature's branch is pushed to (feature-capture.sh's ORIGIN_REMOTE, the same
# string; hooks/allow-repo-commands.sh spells the same name for the approval it gives).
PUSH_REMOTE="origin"
# push_feature_branch's return codes
PUSH_RC_FAILED=1
PUSH_RC_NO_REMOTE=2
# A checkpoint push is unattended: a remote that wants credentials fails it rather than
# waiting on a prompt nobody will answer (git's own GIT_TERMINAL_PROMPT switch)
CHECKPOINT_TERMINAL_PROMPT="0"
# The lead of the lines a checkpoint push prints, in feature-start.sh's column layout
CHECKPOINT_PUSHED_LEAD="  push      "
CHECKPOINT_WARN_LEAD="  warn      "

# push_feature_branch <checkout> <branch> — `git push -q -u origin
# refs/heads/<branch>:refs/heads/<branch>` in <checkout>. The refspec is written out in full so
# that no branch name can be read as another one: a bare `+main` is the force-push refspec of
# `main` (self/features/orchestration-start-branch-v2, round 2's audit). Prints nothing of its
# own. Returns 0 pushed, PUSH_RC_NO_REMOTE when the repository has no origin (nothing was
# tried), PUSH_RC_FAILED when git refused.
#   push_feature_branch "$CHECKOUT" "$FEATURE_BRANCH"; rc=$?
PUSH_HEADS_PREFIX="refs/heads/"
push_feature_branch() {
  local checkout="$1" branch="$2"
  git -C "$checkout" remote get-url "$PUSH_REMOTE" >/dev/null 2>&1 || return "$PUSH_RC_NO_REMOTE"
  git -C "$checkout" push -q -u "$PUSH_REMOTE" "$PUSH_HEADS_PREFIX$branch:$PUSH_HEADS_PREFIX$branch" \
    || return "$PUSH_RC_FAILED"
  return 0
}

# checkpoint_push <checkout> <branch> — push_feature_branch as a checkpoint: one line when it
# pushed, one warning when it failed, nothing at all with no origin, and always status 0 —
# the caller's exit status is its own. The CALLER decides whether this is a cloud session
# (profile_is_cloud, env-profile.sh): under the local profile it is never called.
#   if profile_is_cloud; then checkpoint_push "$WORKTREE" "$FEATURE_BRANCH"; fi
checkpoint_push() {
  local checkout="$1" branch="$2" rc
  GIT_TERMINAL_PROMPT="$CHECKPOINT_TERMINAL_PROMPT" push_feature_branch "$checkout" "$branch"
  rc=$?
  case "$rc" in
    0) echo "${CHECKPOINT_PUSHED_LEAD}$branch -> $PUSH_REMOTE" ;;
    "$PUSH_RC_NO_REMOTE") ;;
    *) echo "${CHECKPOINT_WARN_LEAD}could not push $branch to $PUSH_REMOTE — advisory: the next checkpoint, or feature-close.sh, pushes it again" ;;
  esac
  return 0
}

# How a manifest is named inside a feature directory (session-start.sh's and update.sh's
# MANIFEST_NAME, the same string)
STARTED_MANIFEST_NAME="README.md"

# started_features_on <repo-dir> <features-label> <branch> — the slug of every TRACKED
# manifest under <repo-dir>/<features-label>/<slug>/README.md whose branch
# (manifest_branch) is <branch>, one per line, sorted; nothing for an empty branch. The
# one answer to "which feature is started on this branch", for session-start.sh's
# orientation and update.sh's cloud fallback (self/features/cloud-pull-fixes/): in a cloud
# container the branch is the session's `claude/…` one, so the slug cannot be derived
# from it. `git grep` narrows the manifests to those that mention the branch at all, so a
# corpus of hundreds costs one search; manifest_branch then decides. Tracked only: an
# untracked manifest is a start nobody committed, which is not a started feature. Merged
# or not, a manifest naming the branch is that branch's feature: one session holds one
# branch holds one feature, and a second feature is a new session.
#   while IFS= read -r slug; do …; done < <(started_features_on "$REPO_DIR" "$FEATURES_LABEL" "$branch")
started_features_on() {
  local repo_dir="$1" label="$2" branch="$3" rel slug
  [[ -n "$branch" ]] || return 0
  while IFS= read -r rel; do
    slug="${rel#"$label"/}"; slug="${slug%/"$STARTED_MANIFEST_NAME"}"
    [[ "$slug" != */* ]] || continue
    if [[ "$(manifest_branch "$repo_dir/$rel" "$slug")" == "$branch" ]]; then
      echo "$slug"
    fi
  done < <(git -C "$repo_dir" grep -l -F -e "$branch" -- "$label/*/$STARTED_MANIFEST_NAME" 2>/dev/null | sort)
}

# ── The orchestrator role ─────────────────────────────────────────────────────
# A session whose id is an orchestration record's fence `session` is an orchestrator, and an
# orchestrator builds nothing (LIFECYCLE.md → "Orchestrator and implementer sessions";
# self/features/orchestrator-role-guard/). The rule is written once, in
# hooks/orchestrator_role.py, which the hook imports too; this is its shell reader, here
# beside manifest_branch because every lifecycle script already sources this file.
ORCHESTRATOR_ROLE_MODULE="hooks/orchestrator_role.py"
# The exit code of a refusal, and the line's shape — what every `refuse()` in the lifecycle
# scripts prints, so a runner without a `refuse()` of its own says it the same way
ORCHESTRATOR_REFUSED_RC=1
ORCHESTRATOR_REFUSED_LEAD="  refused  "

# The module the role rule imports beside it; a copy missing either file cannot read the role
ORCHESTRATOR_SHARED_MODULE="hooks/shared_rules.py"
# What orchestrator_record_for_session returns when the rule cannot be read
ORCHESTRATOR_ROLE_BROKEN_RC=2

# orchestrator_record_for_session <session-id> — the path of the record naming that session,
# or nothing for an empty id or no match. Returns ORCHESTRATOR_ROLE_BROKEN_RC, printing the
# module to blame, when the rule cannot be read: a copy without hooks/orchestrator_role.py or
# hooks/shared_rules.py, or a module that crashes — a broken install is never "no record"
# (self/features/hook-silent-allow-sweep/, item 7). No side effects.
#   record="$(orchestrator_record_for_session "${CLAUDE_CODE_SESSION_ID:-}")"
orchestrator_record_for_session() {
  local session="${1:-}" tooling module rel output
  [[ -n "$session" ]] || return 0
  tooling="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  module="$tooling/$ORCHESTRATOR_ROLE_MODULE"
  for rel in "$ORCHESTRATOR_ROLE_MODULE" "$ORCHESTRATOR_SHARED_MODULE"; do
    if [[ ! -f "$tooling/$rel" ]]; then
      echo "$tooling/$rel"
      return "$ORCHESTRATOR_ROLE_BROKEN_RC"
    fi
  done
  # `--`: an id is never a flag
  if ! output="$(python3 -B "$module" -- "$tooling" "$session" 2>/dev/null)"; then
    echo "$module"
    return "$ORCHESTRATOR_ROLE_BROKEN_RC"
  fi
  [[ -z "$output" ]] || echo "$output"
}

# refuse_orchestrator_session <session-id> — when a record names that session, prints
# `  refused  <reason>` on stderr and exits ORCHESTRATOR_REFUSED_RC; so does a role rule that
# cannot be read (the reason names the module); otherwise returns 0 silently. One line in
# each script that builds, placed before its first write.
refuse_orchestrator_session() {
  local session="${1:-}" tooling reason record rc=0
  record="$(orchestrator_record_for_session "$session")" || rc=$?
  if [[ "$rc" -ne 0 ]]; then
    echo "${ORCHESTRATOR_REFUSED_LEAD}the orchestrator-role rule cannot be read: $record is missing or fails to run, so this session cannot be shown not to be an orchestrator and building is refused; restore the tooling's hooks/ (a fresh subtree pull), then run this again" >&2
    exit "$ORCHESTRATOR_REFUSED_RC"
  fi
  [[ -n "$record" ]] || return 0
  tooling="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  reason="$(python3 -B "$tooling/$ORCHESTRATOR_ROLE_MODULE" --reason -- "$tooling" "$session" 2>/dev/null)"
  echo "${ORCHESTRATOR_REFUSED_LEAD}${reason}" >&2
  exit "$ORCHESTRATOR_REFUSED_RC"
}

# The remote whose tracking branches a detached HEAD is matched against, and the symbolic
# `<remote>/HEAD` entry, which names no branch of its own
ATTACH_REMOTE="origin"
ATTACH_REMOTE_HEAD="HEAD"

# attachable_branches <repo-dir> <features-label> — on a detached HEAD, every branch HEAD
# can be re-attached to without moving the working tree, one per line, sorted; nothing on
# a branch (self/features/detached-at-branch-tip-attach/). A branch qualifies when a
# tracked manifest names it as branches[0] (started_features_on), its remote-tracking tip
# refs/remotes/origin/<branch> IS HEAD's commit, and its local ref is absent or an ancestor
# of HEAD — the shape a cloud session gets when the platform re-checks-out a cached clone,
# whose local branch is stale, detached at the requested revision. The one reading
# attach-branch.sh acts on and session-start.sh names; hooks/allow-repo-commands.sh's
# attachable_branch makes the same one in Python. Read-only, no network.
#   while IFS= read -r branch; do …; done < <(attachable_branches "$REPO_DIR" "$FEATURES_LABEL")
attachable_branches() {
  local repo_dir="$1" label="$2" branch
  ! git -C "$repo_dir" symbolic-ref -q HEAD >/dev/null 2>&1 || return 0
  while IFS= read -r branch; do
    [[ -n "$branch" && "$branch" != "$ATTACH_REMOTE_HEAD" ]] || continue
    [[ -n "$(started_features_on "$repo_dir" "$label" "$branch")" ]] || continue
    if git -C "$repo_dir" rev-parse -q --verify "refs/heads/$branch" >/dev/null 2>&1; then
      git -C "$repo_dir" merge-base --is-ancestor "refs/heads/$branch" HEAD 2>/dev/null || continue
    fi
    echo "$branch"
  done < <(git -C "$repo_dir" for-each-ref --points-at HEAD --format='%(refname:lstrip=3)' \
             "refs/remotes/$ATTACH_REMOTE" 2>/dev/null | sort)
}

# ── The repo's display name ───────────────────────────────────────────────────
# What the repo half of `feature: <repo>/<slug>` says. agentTooling's own corpus is
# declared, not derived: this is repo_display_name(roots.SELF_CORPUS_IDENTITY) in
# analysis/capture_planning.py, and a vendored copy's checkout is the consumer's, whose
# name would be wrong (self/tests/claimant-case.sh C7c holds the two equal).
SELF_REPO_DISPLAY_NAME="agentTooling"
GIT_REMOTE_SUFFIX=".git"

# feature_repo_name <checkout> — the repo half of a brief's `feature: <repo>/<slug>` line,
# by the same rule as analysis/capture_planning.py's repo_display_name: the last path
# segment of the checkout's `origin` URL without `.git` (`git@host:o/musicMap.git` and
# `https://host/o/musicMap` are both `musicMap`), else the checkout's directory name;
# `agentTooling` under SELF_MODE=1. The directory alone is wrong for a clone whose
# directory differs from the repo (a lowercase cloud clone, a `wt-` scratch tree). The
# capture compares the repo half case-insensitively (self/features/cloud-pull-fixes/), so
# a clone whose ORIGIN is lowercase still matches.
feature_repo_name() {
  local checkout="$1" url tail
  if (( ${SELF_MODE:-0} )); then
    echo "$SELF_REPO_DISPLAY_NAME"
    return 0
  fi
  url="$(git -C "$checkout" remote get-url origin 2>/dev/null)"
  url="${url%/}"
  tail="${url##*/}"; tail="${tail##*:}"; tail="${tail%"$GIT_REMOTE_SUFFIX"}"
  if [[ -n "$tail" ]]; then
    echo "$tail"
  else
    basename "$checkout"
  fi
}

# Append one wall-clock event to the feature's timing.jsonl. A plan's own duration is in
# its usage.json, but everything between plans is invisible from inside an executor:
# the gates, the parallelism a batch got, the stretch from first plan to PR. This is
# the record of that — one JSON line per event, UTC to the second, built by jq so a
# value with a quote in it cannot break the file. analysis/report.py reads it into the
# report's "Time" section; a feature without one simply has no wall-clock figures.
# Small and committed, like the usage sidecars. Silent when no feature is resolved yet.
#
# Every line also carries its `round` (above): TIMING_ROUND when a caller has fixed one
# for the pass, else computed fresh from review/complete/. A line written before this
# existed carries none and is read as round 1. Like every other detail it is a STRING,
# which is what analysis/report.py's readers expect of a timing detail.
#   stamp_timing <event> [key=value ...]     e.g. stamp_timing gate_end level=05 rc=0
stamp_timing() {
  local event="$1"; shift
  [[ -n "${FEATURE_SLUG:-}" && -d "$FEATURES_DIR/$FEATURE_SLUG" ]] || return 0
  local path="$FEATURES_DIR/$FEATURE_SLUG/timing.jsonl"
  local round="${TIMING_ROUND:-}"
  if [[ -z "$round" ]]; then round="$(next_round "$FEATURE_SLUG")"; fi
  local args=(--arg at "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" --arg event "$event")
  local expr='{at: $at, event: $event}'
  local kv key
  for kv in "$@"; do
    key="${kv%%=*}"
    args+=(--arg "$key" "${kv#*=}")
    expr+=" + {$key: \$$key}"
  done
  # LAST, after the caller's details: the key order of a line is what several tests read
  # it back by (`"event":"pass_start","queue":"auto"`), and a round inserted between the
  # event and its details would break every one of them for no gain. It is also why this
  # one wins over a `round=` a caller passed as a detail — jq takes the later key — so the
  # way to fix a round is TIMING_ROUND, which is what the close and the runners use.
  args+=(--arg round "$round")
  expr+=' + {round: $round}'
  jq -cn "${args[@]}" "$expr" >> "$path" 2>/dev/null || true
}
