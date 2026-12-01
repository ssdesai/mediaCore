#!/usr/bin/env bash
set -uo pipefail

# Self-test for the feature lifecycle scripts (LIFECYCLE.md;
# self/features/feature-lifecycle/README.md items 9–13;
# self/DESIGN-2026-09-16-lifecycle-restructure.md §3.1–§3.3, §4). Run by self/gate.sh, or
# by hand: bash self/tests/feature-lifecycle.sh
#
# Builds a throwaway agentTooling checkout under mktemp -d that is a real git repo with
# a bare `origin` beside it — the real feature-start.sh, feature-capture.sh,
# feature-close.sh, the four runners, plan-runner-{lib,roots}.sh, stamp-timing.sh,
# self/pr.sh and analysis/*.py, plus a stub gate, a stub hook, a stub `claude` and a stub
# `gh` on PATH — and drives the whole loop with --self: start a feature, refuse its stub
# brief, capture its cost on the branch, review it (which records a verdict and stops),
# close it — PR, stamp, capture, merge request, in that order — merge it, and watch the
# next start prune it. Under a redirected $HOME it synthesizes the transcripts the
# captures read. No model, no network; a few seconds.
#
# The rule under test, for slug S and primary checkout R: branch S, worktree
# R/.worktrees/S — inside the primary, kept out of git by the common git dir's
# info/exclude — and every session a feature costs is launched in that worktree, where it
# is claimed by branch, or pinned by id. The cost capture runs IN that worktree, on the
# branch, before the merge, and the merge is the freeze.
#
# Asserts, in order:
#   S1. feature-start.sh --self S creates branch S and worktree R/.worktrees/S off
#       origin/main (nothing at the legacy R-S), leaves the primary on main and clean —
#       `git status --porcelain` empty with the worktree nested inside it, because
#       info/exclude now carries `/.worktrees/` exactly once and every entry it already
#       held, an unterminated last line included, is intact — writes the manifest
#       (branches [S], base main, `from` in UTC with a Z, `to` null, and NO pin: the
#       session that runs the start is a router, never a claimant), a review stub carrying
#       @@TODO@@ numbered 01 whatever another feature's corpus holds, a routing record naming S
#       INSIDE the feature directory at self/features/S/routing.json, commits both as `S: start`, ran the hook and the
#       gate inside the worktree, and prints the worktree path, the `feature: <repo>/S`
#       line, feature-close.sh as what opens the PR, and a last step that says merging the
#       PR is the end of it; and the start writes nothing under the primary's .claude/ —
#       the policy .claude/settings.json is TRACKED, byte for byte what
#       hooks/wire-settings.py --self writes, so there is nothing to regenerate and no
#       settings line is printed (S1v);
#   S2. it refuses a slug that fails the pattern, a slug whose branch exists, a slug
#       whose worktree path is already taken, and being run from a worktree's copy —
#       creating nothing in each case;
#   S3. --pin (the opt-in that restores the old behaviour, and writes NO routing record:
#       a pinned session is never also a router), --no-pin (an accepted no-op),
#       --session with and without --pin, an unset environment, --method (under hand,
#       a review brief complete for a hand build — no line-start @@TODO@@, the manifest
#       named as its spec — and a Next line saying so, S3d2–S3d4), --base,
#       --no-gate, and a red gate (refuses, worktree left in place, no manifest); and
#       after seven more starts the exclude entry is still there exactly once;
#   S4. the prune: a start removes every worktree under .worktrees/ whose branch is an
#       ancestor of origin/main and whose tree is clean, deletes that local branch, leaves
#       a dirty merged one and an unmerged one alone, and pushes nothing — including when
#       the merge happened on the REMOTE and the primary's own main lags, where the first
#       start only fast-forwards main and exits 3 with the rerun command, and the rerun
#       prunes; a diverged main, a primary behind while off main, and a fast-forward git
#       refuses (an untracked file in its way) are refused with nothing moved or started;
#   S5. --open runs the repo's open-session.sh hook with the worktree path as its only
#       argument, a start without it runs nothing, and both copies of the hook read as
#       text (S5d–S5f) to send that path through both escaping layers — the shell quoting,
#       then the AppleScript escaping — with the bare single-quoted path gone.
#       self/tests/open-session.sh runs the body and checks the path survives them;
#   S6. a --self start from an agentTooling VENDORED one directory inside the primary
#       (REL_REPO non-empty) commits agentTooling/self/features/<slug>/ with the routing
#       record inside it in `S: start`, writes no nested
#       agentTooling/.claude/settings.local.json, and leaves the shipped, tracked
#       agentTooling/.claude/settings.json as the generator wrote it (S6h, S6i);
#   T1. run-review.sh files a brief whose line begins with @@TODO@@ to failed/ without
#       calling claude, and opens no PR; its refusal names the file as queued and as
#       filed, and the three things a brief must hold (T1c2);
#   C1. feature-capture.sh run from the worktree, after a commit of work, stamps `to` from
#       evidence, captures and reports, commits the cost records on the branch as
#       `S: cost records` and pushes the BRANCH: the remote's S carries planning.json,
#       report.*, the manifest with `to` set and the routing record the capture refreshed,
#       the remote's main is unchanged, and the worktree is clean and still there; a
#       delegate whose brief names S and that no route claims is a WARNING naming its id
#       and the command that pins it (`manifest.py --self S pin-subagent <id>`, C1i2),
#       never a refusal, and a sibling briefed for S-two is not named;
#   C3. the capture prints the residue the retired weekly sweep used to print (design
#       §3.5), after what planning.json claims and before its commit: the rate history's
#       checked date and its `refresh_rates.py --check` against a fixture (C3a2), one
#       `tiers` line from `refresh_rates.py --tiers` (C3a3), and the corpus-wide sessions and delegates no feature claims — the `main`
#       session with no `feature-start.sh` call is listed, the router that started S is
#       not, and neither listing makes the capture exit non-zero;
#   C2. a second capture after more work — a later transcript instant — moves `to`
#       LATER, rewrites planning.json, and meets no refusal about a frozen prior record;
#       and with C1's warned-about delegate pinned by `manifest.py pin-subagent` first,
#       that capture claims it as `pinned`, stops warning about it, and the pin rides the
#       cost commit (C2f-C2i);
#   N1. a feature no routing record names captures without a word about routing;
#   V1. a clean review pass records its verdict and stops: the pass is committed as
#       `S: review round 1` carrying its own fix, `plan_end` carries verdict=clean,
#       head=that pass commit and round=1, there is exactly one plan_end and one pass_end,
#       no PR is opened, nothing is pushed, no capture runs, the stamps are committed on
#       their own as `S: review stamps` (timing.jsonl alone) so the tree is clean, and the
#       output names the close as the next step;
#   T3. a brief that merely MENTIONS the marker mid-line is not a stub and runs; the
#       CLOSE after it finds no session to capture, and that failure is advisory to the
#       PR but not to the merge — the refusal is printed with the re-run command, the PR
#       stays open, no merge is ever requested, the stamped `to` is rolled back, and the
#       close exits non-zero;
#   T4. where pr.sh opens nothing because the forge refused (a stubbed REST failure,
#       GH_API_RC), the close still captures: the review pass made no forge call at all,
#       pr.sh exits non-zero rather than skipping, `pr_opened` carries that rc and no url,
#       nothing probed `gh auth status`, and the records are committed over the pass with
#       no "capture exited 1" and a clean worktree;
#   T5. and on the base branch itself the runner commits nothing: it says so, the
#       primary's work in progress is left uncommitted, and no forge or capture is touched;
#   P1. pr.sh honours FEATURE_BASE, refuses on the base branch, and the template and
#       self/pr.sh carry the same logic below their REPO-SPECIFIC line;
#   P2. PR_AUTO_MERGE lives behind `--merge-request` and only there: the OPEN path makes
#       no merge call even with it set; `--merge-request` with it set makes exactly one
#       `gh pr merge --auto`, asking for `--merge` and never `--squash` (both the prune
#       and the post-merge capture decide "merged" by ancestry, which a squash never
#       gives) and opens no PR of its own; unset, it exits 0 saying nothing was
#       requested; self/pr.sh never calls it; and both copies read template-version 9, the
#       body composed through an isolated conformance.py and refreshed through forge.sh pr-edit, which
#       keeps the merge request (>= 4);
#   P3. that merge request names the PR pr-find found and asks forge.sh per profile:
#       under cloud exactly one PUT …/pulls/<n>/ccr/auto_merge with merge_method=merge and
#       no `gh pr` / `gh auth status`; under local `gh pr merge <url> --auto --merge
#       --delete-branch`; a forge that cannot find the PR is a warning, exit 0, no merge;
#   X1. the close refuses every tree no clean review judged: from the primary, on a
#       feature with no completed review (naming run-review.sh), and after a commit whose
#       subject is not the harness's own follows the judged head (naming its sha), and
#       after a commit under the stamps subject that touches more than timing.jsonl —
#       each before any PR is opened;
#   V2. an escalated review: `plan_end` carries verdict=escalated, the report becomes the
#       rework brief at escalations/<stem>.md byte for byte and rides the pass commit, no
#       PR and no capture, the output names the file and the next round's steps, and the
#       close refuses;
#   V3. a report with no verdict line is `unreadable` and is treated exactly like
#       escalated, saying so;
#   RD. a rework is a new round: round 1 escalates, a by-hand checkpoint stamp during the
#       rework reads round 2, a second brief at a cheaper model reports clean with every
#       stamp carrying round 2, the pass commit is `S: review round 2`, and the close then
#       succeeds and stamps `pr_opened` with the round that closed;
#   X2. the close's order, with the template pr.sh and PR_AUTO_MERGE=1: pr create before
#       pr merge, the cost records committed on the branch and pushed, `pr_opened` riding
#       that commit with the PR url, the origin head at the merge request already carrying
#       the cost commit — the PR_AUTO_MERGE race, closed by ordering — exactly one merge
#       request, and a closing line naming the PR;
#   X3. a second close run ends at the same place: exit 0, the PR already open and no
#       second one, one record, the cost commit on top and a clean worktree; X3d its body
#       refreshed by one PATCH; X3e–X3f a refused refresh warns naming the open PR, not
#       "open it by hand", and stamps rc 1 with the url; X3g–X3h a refused push whose
#       message names an https remote is NOT taken for an open PR — the close reads a url
#       only from pr.sh's `  pr ` lines — so it says "open the PR by hand" and stamps no url;
#   X4. the close refuses exactly what the capture would, and before the PR: an untracked
#       NOTES.md.tmp inside the feature directory is not a cost record, so the close names
#       it, makes no forge call at all, and exits 0 again once it is gone;
#   X5. a seeded pr.sh at template-version 3 has no --merge-request entry point: the close
#       says so naming 3 and 4, opens the PR (one create call), asks for no merge, commits
#       the records and exits 0;
#   RC. the close's round is the one the review stamped: a round-2 review capped after
#       writing a clean report sits in review/failed/, so the completed count says 1 while
#       the banner and the pr_opened stamp both say 2;
#   RF. ... and with no `round` on the plan_end — a timing.jsonl from before rounds — the
#       close falls back to that count, and says 1;
#   B1/B2. run-batch.sh reads the verdict the same way: clean → it calls the close (PR
#       opened, records committed); escalated → exit 1, no PR, no capture, naming the
#       rework brief;
#   M1. merge S into the remote's main, start another feature: S's worktree and local
#       branch are gone, and the start pushed nothing;
#   MR. two features one router starts from the same main — the second started BEFORE the
#       first merges — merge in turn with no conflict, main carries a routing.json in each
#       feature directory, and report.py --all's Routing table holds ONE row for that
#       router naming both slugs (design 2026-09-18 §1: the defect this location fixes);
#   R1. `feature-capture.sh --recapture` post-merge from the primary refuses to widen
#       `to` (manifest unchanged), tightens an earlier bound, writes locally, commits
#       nothing and leaves the remote's refs byte-identical;
#   L1. a feature merged under the old flow and never closed — its worktree the legacy
#       sibling R-S — captures from the primary after the merge: the session launched in
#       R-S claimed by branch, `to` stamped, written locally, nothing committed or pushed;
#   C4. a rate history whose `checked` is older than the staleness threshold warns in
#       that residue and still captures: every figure depends on the history, and one
#       nobody re-checked is not a reason to leave a feature uncaptured while its
#       transcripts exist;
#   W1. a capture whose only branch session ended hours ago stamps session_window.to one
#       second after the last instant of that session AND of its delegate, whichever ran
#       later, at second resolution, not at its own wall clock;
#   W7. before the merge that bound is provisional and moves EITHER way: a hand-written
#       `to` later than the evidence is replaced by the earlier evidence;
#   W8. ... and LATER: a branch session that BEGINS after the stamped `to` (the next
#       round's runner, a rework's parent) is evidence again on a re-capture on the
#       branch, which moves `to` past its last instant — the stamped `to` does not fence
#       its own evidence (SPEC "Round 4"); that open upper bound stops at the `from` of a
#       later feature sharing the branch name; and the same late session after the merge,
#       through --recapture, neither widens the bound nor attempts to;
#   W2. a feature with no branch session at all — only a pinned session off the branch —
#       stamps `to` at capture time and says so in one line;
#   W5. a capture whose stamp fails for any reason but a refused widen refuses, names what
#       set-window-to printed, captures nothing and leaves the worktree clean;
#   W3. post-merge, --recapture over a `to` later than the evidence tightens it, printing
#       old -> new;
#   W4. manifest.py set-window-to --tighten refuses a LATER instant with its own exit
#       code 3, naming both bounds and leaving the fence byte-identical, while the bound
#       it already carries is a no-op rather than a refusal; and it refuses a bound at or
#       before the fence's `from` — an empty window — as a plain exit 1;
#   W6. while a --recapture whose evidence would WIDEN the bound warns, captures anyway
#       and leaves the published bound untouched — the one code the capture continues
#       past, which is written down in both scripts and so needs an assertion of its own;
#   A1. the frozen-record annotation runs AT CAPTURE, not in a weekly sweep: two features
#       pin one session, and capturing the second writes `also_claimed_by` onto the first's
#       frozen planning.json — every other byte of it identical — regenerates that
#       feature's report, and commits both with this feature's own cost records;
#   A2. while a sibling's record dirtied BEFORE the run — not by that annotation — refuses
#       the capture by name and leaves the tree exactly as it found it;
#   RP. a feature README still matching the real template is refused by the close,
#       naming the section, before any PR call (the fixture's own template carries real
#       prose, so every other close here describes its feature; and S1n3: the start's last
#       lines name the review brief to fill);
#   RB. a router that built its feature is refused until it is pinned;
#   F.  forge.sh against the fake `gh` (self/DESIGN-2026-10-05-cloud-execution.md §5):
#       https, https-without-.git, ssh-URL and scp-style ssh origins all give the same
#       repos/<o>/<r> (F1), a local-path origin is refused non-zero with no forge call
#       (F1e); pr-find prints nothing on a miss and the url on a hit (F2); pr-open sends
#       head, base, title and the body FILE's bytes, quotes and `$(…)` untouched (F3); a
#       stubbed REST failure exits non-zero from both verbs, printing no url, and so does
#       a POST answered with no html_url (F4); bad
#       usage exits 2 (F5); and no forge call is ever `gh pr …` or `gh auth status` (F6);
#   CB. a close on a manifest whose `branches[0]` is not the slug (`claude/<slug>`, the
#       cloud shape, design §2), run on that branch under AGENTTOOLING_PROFILE=cloud: the
#       PR is opened over REST with that
#       head against the base, `pr_opened` carries the url, the capture commits
#       `S: cost records` on that branch and pushes THAT branch (never one named after the
#       slug), the body is the review report and the title the slug, no `gh pr` or
#       `gh auth status` was called; a re-run finds the PR (pr-find) and opens no second
#       one; and the same close on a checkout of the slug-named branch is refused, naming
#       the manifest's branch, before any forge call;
#   UO. (self/features/cloud-claim-moved-cwd) a close of a feature whose fence says profile
#       "cloud", run by a session that began in the feature's checkout and that no copy of
#       whose transcript is claimed (all `HEAD`, unpinned): refused before any forge call,
#       naming `manifest.py --self <slug> pin-session <id>`, on capture_planning.py's own
#       exit code (UOc), and --allow-unclaimed does not pass it (UOd); run by a session that
#       began elsewhere it draws no such refusal (UOe); pinned but with a copy of its own
#       transcript that cannot be read, it is refused naming that file, on exit 7, and
#       --allow-unclaimed does not pass it (UOh); pinned, the close runs through,
#       silent about it, and the capture selects it `pinned` (UOf, UOg);
#   UU. (self/features/capture-unreadable-transcripts) a close of a feature whose fence says
#       profile "local", whose claimed session has a second copy that is not UTF-8: refused
#       before any forge call, naming the file, on the claim check's exit 8, and
#       --allow-unclaimed does not pass it (UUa-c); so does any unreadable file in this repo's
#       own project directory (UUe); with those gone it runs through, an unreadable delegate
#       transcript in another repo's directory named in a WARN line only (UUd, UUf);
#   CC. the capture on such a manifest: on the branch it names `branches[0]` as its mode
#       and pushes it; after the merge, with both local branches gone, it finds
#       `origin/<branches[0]>` as the merged ref;
#   X6. a consuming repo's seeded pr.sh still at template-version 4 (the frozen
#       fixtures/pr-v4.sh) is driven by the close exactly as before: it opens with
#       `gh pr create`, the url is stamped, and the merge request is still asked for.
#
# A missing script fails its assertions loudly rather than aborting the run (no `set -e`;
# every cp below tolerates absence).

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
TMP="$(cd "$TMP" && pwd -P)"
AT="$TMP/agentTooling"
ORIGIN="$TMP/origin.git"
# The forge identity of that origin: what forge.sh turns into repos/<o>/<r> (see the
# remote setup below, and F1 for the other spellings of the same repository).
FORGE_REPO_PATH="lifecycle-owner/agentTooling"
FORGE_URL="https://github.com/$FORGE_REPO_PATH.git"
mkdir -p "$AT/analysis" "$AT/self/features/old/review/complete" "$AT/templates/plans/features" "$TMP/bin"
mkdir -p "$AT/hooks" && cp "$HERE/hooks/shared_rules.py" "$AT/hooks/"  # roots.py imports it

# the role reader refuses a copy without its two modules (hook-silent-allow-sweep, item 7)
for f in feature-start.sh feature-capture.sh feature-close.sh plan-runner-roots.sh plan-runner-lib.sh \
         run-plans.sh run-verify.sh run-review.sh run-batch.sh stamp-timing.sh forge.sh env-profile.sh \
         hooks/orchestrator_role.py hooks/shared_rules.py conformance.py; do
  cp "$HERE/$f" "$AT/$f" 2>/dev/null || true
done
# conformance.py is beside the close as it is in every real checkout: without it the close
# cannot decide whether a PR waits for the owner and, failing closed, requests no merge
# (X2, X6; self/tests/held-pr-no-merge-request.sh owns the hold itself).
# The profile is forced, never inherited: a Claude Code cloud container sets
# CLAUDE_CODE_REMOTE=true, and every start and merge request below pins the LOCAL layout
# unless a phase says otherwise (P3, CB). self/tests/cloud-start.sh owns the cloud start.
export AGENTTOOLING_PROFILE=local
unset CLAUDE_CODE_REMOTE
export RATES_LIVE_LOOKUP=off  # pricing.py never fetches LiteLLM here (self/tests/README.md)
for f in pricing.py litellm_prices.py rates_history.json refresh_rates.py roots.py transcript.py capture_planning.py report.py manifest.py routing.py recover_attempts.py coordinator_check.py; do
  cp "$HERE/analysis/$f" "$AT/analysis/$f" 2>/dev/null || true
done
# capture_planning.py's --claim-check --own-session imports coordinator_check.py (UO).
# capture_planning.py reads the brief header from ../hooks/brief_header.py (README.md).
mkdir -p "$AT/hooks" && cp "$HERE/hooks/brief_header.py" "$AT/hooks/brief_header.py"
# The fixture's template carries real prose above the real machine-readable part: this
# test closes features it never describes, and the close refuses a README still matching
# its template (self/tests/feature-readme-check.sh owns that refusal).
{
  printf '# A fixture feature\n\nThe goal of a fixture feature, written out.\n\n## Plans\n\n| Plan | What it does |\n|---|---|\n| `review/incomplete/01-review-opus.md` | the review |\n\n'
  sed -n '/^## Machine-readable/,$p' "$HERE/templates/plans/features/TEMPLATE.md"
} > "$AT/templates/plans/features/TEMPLATE.md"
cp "$HERE/self/pr.sh" "$AT/self/pr.sh" 2>/dev/null || true
# The settings generator and the hook beside the tracked policy, as the real checkout has
# them; the start no longer runs the generator (S1v, S6h).
mkdir -p "$AT/hooks"
for f in policy.py env_profile.py wire-settings.py allow-repo-commands.sh; do
  cp "$HERE/hooks/$f" "$AT/hooks/$f" 2>/dev/null || true
done
# The seeded template, outside the repo: P2 runs it as a consuming repo's plans/pr.sh.
PR_TEMPLATE="$TMP/pr-template.sh"
cp "$HERE/templates/plans/pr.sh" "$PR_TEMPLATE" 2>/dev/null || true
chmod +x "$AT"/*.sh "$AT/self/pr.sh" "$PR_TEMPLATE" 2>/dev/null || true
source "$HERE/self/tests/fixtures/transcripts/build-transcript.sh"

# Stub hook: records the directory it ran in, outside the tree so nothing sweeps it up.
cat > "$AT/self/worktree-setup.sh" <<'STUB'
#!/usr/bin/env bash
pwd > "${HOOK_CWD_OUT:?}"
exit "${HOOK_STUB_RC:-0}"
STUB
# Stub open-session hook: records the one argument it was handed. The seeded script's own
# body talks to Terminal.app and is never run by a test.
cat > "$AT/self/open-session.sh" <<'STUB'
#!/usr/bin/env bash
echo "$1" > "${OPEN_ARG_OUT:?}"
exit "${OPEN_STUB_RC:-0}"
STUB
# Stub gate: the real contract — exit 0, verdict in the report's last section.
cat > "$AT/self/gate.sh" <<'STUB'
#!/usr/bin/env bash
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPORT="$HERE/self/gate-report.txt"
{ echo "# Gate report"; echo ""; echo "# VERDICT"; echo "${GATE_STUB_VERDICT:-all checks passed}"; } > "$REPORT"
exit 0
STUB
# Stub claude: one result event; records that it was called, and writes the review
# executor's report where the runner will read it back. The report's FIRST LINE is the
# verdict (design §3, run-review.sh prompt step 10): CLAUDE_REPORT_OUT says where this
# run's report goes and CLAUDE_REPORT_FIRST_LINE what it opens with — empty for V3's
# report, which carries no verdict at all.
#
# CLAUDE_STUB_BUDGET_CAP=1 reports budget exhaustion AFTER writing that report, which is
# how RC drives the one shape where a round's verdict lives in review/failed/: the cap cut
# off the turns after the verdict, so the plan is filed failed while the round it decided
# is complete (run-review.sh → capped_after_report). The same switch tiered-gates.sh uses.
cat > "$TMP/bin/claude" <<'STUB'
#!/usr/bin/env bash
touch "${CLAUDE_CALLED_OUT:-/dev/null}"
if [[ -n "${CLAUDE_REPORT_OUT:-}" ]]; then
  {
    if [[ -n "${CLAUDE_REPORT_FIRST_LINE:-}" ]]; then echo "$CLAUDE_REPORT_FIRST_LINE"; fi
    echo ""
    echo "## What the batch was supposed to do"
    echo "the stub review's body"
  } > "$CLAUDE_REPORT_OUT"
fi
if [[ "${CLAUDE_STUB_BUDGET_CAP:-0}" == 1 ]]; then
  printf '{"type":"result","subtype":"error_max_budget_usd","is_error":true,"total_cost_usd":7,"num_turns":9,"session_id":"stub","usage":{}}\n'
  exit 1
fi
printf '{"type":"result","subtype":"success","total_cost_usd":0,"num_turns":1,"session_id":"stub","usage":{}}\n'
exit 0
STUB
# Stub gh: remembers per branch that a PR was created, so a second run over the same
# branch finds it already open the way a forge would (X3), and keeps TWO logs:
#
#   GH_ARGV_LOG  every call's argv, verbatim — what the forge-adapter checks read (F, CB):
#                which verbs were called at all, `gh pr` and `gh auth status` among them;
#   GH_LOG       the forge EVENTS the older checks read: a `gh pr …` call is logged as
#                its argv, exactly as before, and a REST call (`gh api`, forge.sh's only
#                kind) as the `pr` verb it amounts to — `pr view <head>` for the GET of
#                open pulls, `pr create --base <b> --head <h> --title <t>` for the POST,
#                `pr edit <n>` for the PATCH of an open PR's body.
#                So "a PR was created against base B" reads the same whichever spelling
#                of the forge made it.
#
# `gh api` answers the two REST calls of design §5 and nothing else: GET
# repos/<o>/<r>/pulls (head=<o>:<branch>, state=open) prints the open PR's url or nothing;
# POST repos/<o>/<r>/pulls prints the new one's url, writes the body it was sent — read
# from the `-F body=@<file>` it names — to GH_BODY_OUT when that is set. GH_API_RC, set
# non-zero, fails every REST call with that code and a message on stderr: the stubbed
# REST failure T4 and F4 drive. GH_AUTH_RC still answers `auth status`, which only the
# frozen v4 pr.sh (X6) asks.
#
# `pr merge` also records the ORIGIN branch's head at the instant it was asked to merge,
# when GH_MERGE_HEAD_OUT names a file: that is what X2 asserts the cost commit is already
# inside, which is the whole of the PR_AUTO_MERGE race the close closes by ordering.
cat > "$TMP/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "${GH_ARGV_LOG:?}"
# The branch a `pr view <branch>` or a GET asks about, and the head a `pr create` or a
# POST names: one marker file per branch under $GH_PR_DIR is the whole of this stub's
# memory, a branch's slashes flattened so `claude/x` is one file.
pr_marker() { echo "${GH_PR_DIR:?}/$(printf '%s' "$1" | tr '/' '%')"; }
STUB_PR_URL="https://example.invalid/pr/1"
if [[ "${1:-}" == "api" ]]; then
  shift
  method="GET"; path=""; head=""; base=""; title=""; body=""; merge_method=""
  while (( $# )); do
    case "$1" in
      -X|--method) method="$2"; shift 2 ;;
      -f|--raw-field|-F|--field)
        flag="$1"; key="${2%%=*}"; value="${2#*=}"
        if [[ "$flag" == "-F" || "$flag" == "--field" ]] && [[ "$value" == @* ]]; then
          value="$(cat "${value#@}")"
        fi
        case "$key" in
          head) head="$value" ;;
          base) base="$value" ;;
          title) title="$value" ;;
          body) body="$value" ;;
          merge_method) merge_method="$value" ;;
        esac
        shift 2 ;;
      -q|--jq|-H|--header|--hostname) shift 2 ;;
      -*) shift ;;
      *) path="$1"; shift ;;
    esac
  done
  if [[ "${GH_API_RC:-0}" != "0" ]]; then
    echo "gh: stubbed REST failure (HTTP 502) on $method $path" >&2
    exit "$GH_API_RC"
  fi
  case "$method $path" in
    "GET repos/"*"/pulls")
      echo "pr view ${head#*:}" >> "${GH_LOG:?}"
      if [[ -f "$(pr_marker "${head#*:}")" ]]; then cat "$(pr_marker "${head#*:}")"; fi
      exit 0 ;;
    "POST repos/"*"/pulls")
      echo "pr create --base $base --head $head --title $title" >> "${GH_LOG:?}"
      if [[ -n "${GH_BODY_OUT:-}" ]]; then printf '%s' "$body" > "$GH_BODY_OUT"; fi
      # GH_API_NO_URL: a 2xx whose body carries no html_url (F4d).
      if [[ -n "${GH_API_NO_URL:-}" ]]; then exit 0; fi
      echo "$STUB_PR_URL" > "$(pr_marker "$head")"
      echo "$STUB_PR_URL"; exit 0 ;;
    # forge.sh pr-edit (pr.sh v7, the already-open path): logged as the event it amounts
    # to, with the body it was sent written to GH_BODY_OUT like the POST's (X3, CB).
    # GH_PATCH_RC fails this call alone, so the PR is found open and only the refresh is
    # refused (X3e).
    "PATCH repos/"*"/pulls/"*)
      if [[ "${GH_PATCH_RC:-0}" != "0" ]]; then
        echo "gh: stubbed REST failure (HTTP 502) on $method $path" >&2
        exit "$GH_PATCH_RC"
      fi
      echo "pr edit ${path##*/}" >> "${GH_LOG:?}"
      if [[ -n "${GH_BODY_OUT:-}" ]]; then printf '%s' "$body" > "$GH_BODY_OUT"; fi
      echo "$STUB_PR_URL"; exit 0 ;;
    # The cloud proxy's auto-merge route (forge.sh auto-merge under the cloud profile):
    # logged as the event it amounts to, with the method it asked for (P3).
    "PUT repos/"*"/ccr/auto_merge")
      echo "ccr auto_merge $path merge_method=$merge_method" >> "${GH_LOG:?}"
      exit 0 ;;
  esac
  echo "gh: the stub answers no $method $path" >&2
  exit 1
fi
echo "$*" >> "${GH_LOG:?}"
case "$1 $2" in
  "auth status") exit "${GH_AUTH_RC:-0}" ;;
  "pr view")
    if [[ -f "$(pr_marker "$3")" ]]; then cat "$(pr_marker "$3")"; exit 0; fi
    exit 1 ;;
  "pr create")
    url="$STUB_PR_URL"
    head=""
    while (( $# )); do
      if [[ "$1" == "--head" ]]; then head="$2"; fi
      shift
    done
    if [[ -n "$head" ]]; then echo "$url" > "$(pr_marker "$head")"; fi
    echo "$url"; exit 0 ;;
  "pr merge")
    # forge.sh (pr.sh v6) names the PR by its url; a v4 pr.sh names the branch. A url is
    # resolved to the branch checked out where the call was made — pr.sh's cwd, the
    # feature's checkout — since every PR this stub opens shares one url.
    merge_branch="$3"
    case "$merge_branch" in
      *://*) merge_branch="$(git rev-parse --abbrev-ref HEAD 2>/dev/null)" ;;
    esac
    if [[ -n "${GH_MERGE_HEAD_OUT:-}" ]]; then
      git -C "${GH_ORIGIN:-.}" rev-parse "refs/heads/$merge_branch" > "$GH_MERGE_HEAD_OUT" 2>/dev/null
    fi
    exit 0 ;;
esac
exit 0
STUB
chmod +x "$AT/self/worktree-setup.sh" "$AT/self/open-session.sh" "$AT/self/gate.sh" "$TMP/bin/claude" "$TMP/bin/gh"
export PATH="$TMP/bin:$PATH"
export GH_LOG="$TMP/gh.log"; : > "$GH_LOG"
export GH_ARGV_LOG="$TMP/gh-argv.log"; : > "$GH_ARGV_LOG"
export GH_ORIGIN="$ORIGIN"
# Where the stub writes the PR body a REST POST sent (CB, F3); unset, it writes nothing.
GH_BODY_FILE="$TMP/gh-body"
# The calls no forge-adapter path may make: GraphQL's `gh pr …` and the auth probe the
# cloud proxy fails (design §5), as they appear at the start of an argv line.
FORBIDDEN_FORGE_CALL_RE='^(pr |auth status)'
# The REST POST that opens a PR, as GH_ARGV_LOG records it.
REST_OPEN_CALL_RE='^api .*-X POST repos/[^ ]*/pulls'
export GH_PR_DIR="$TMP/gh-prs"; mkdir -p "$GH_PR_DIR"
export HOOK_CWD_OUT="$TMP/hook-cwd"
export OPEN_ARG_OUT="$TMP/open-arg"
export CLAUDE_CALLED_OUT="$TMP/claude-called"
# The environment switch P2 flips, and the forge call it must (or must not) produce.
unset PR_AUTO_MERGE
AUTO_MERGE_CALL_RE='^pr merge .*--auto'
# Where the stub gh records the origin branch's head at the moment of a `pr merge` (X2).
export GH_MERGE_HEAD_OUT="$TMP/merge-head"
# Where every capture's `refresh_rates.py --check` reads LiteLLM's price list from: the
# committed fixture, never the network (feature-capture.sh's RATES_CHECK_SOURCE seam). It
# differs from the seeded history, so C3 can see the check's result in the residue.
export RATES_CHECK_SOURCE="$HERE/self/tests/fixtures/pricing/litellm-sample.json"
# The first line of a review report, which is the verdict the runner reads back
# (design §3; VERDICT_PREFIX and friends in plan-runner-roots.sh).
VERDICT_LINE_CLEAN="Verdict: clean"
VERDICT_LINE_ESCALATED="Verdict: escalated"

printf 'self/gate-report*.txt\nself/review-report.md\n.claude/settings.local.json\n' > "$AT/.gitignore"
# What the generator writes into an empty directory — the TRACKED policy the checkout is
# committed with, as the real one is (self/features/self-cloud-bootstrap) — and Claude
# Code's own per-user file beside it, which nothing in a start may write.
SETTINGS_REL=".claude/settings.json"
LOCAL_SETTINGS_REL=".claude/settings.local.json"
EXPECTED_SETTINGS_DIR="$TMP/expected-settings"
mkdir -p "$EXPECTED_SETTINGS_DIR"
python3 -B "$HERE/hooks/wire-settings.py" --self --repo "$EXPECTED_SETTINGS_DIR" --write >/dev/null 2>&1
mkdir -p "$AT/.claude"
cp "$EXPECTED_SETTINGS_DIR/$SETTINGS_REL" "$AT/$SETTINGS_REL" 2>/dev/null || true
# Another feature's corpus, numbered under the rule that ran before this one: a plan
# number is a feature's own, so what this holds must not move the stub number below (S1f).
echo "an older feature's review plan, at a number nothing else may inherit" > "$AT/self/features/old/review/complete/07-review-opus.md"
printf '# old\n\n```json\n{"slug": "old", "plans": ["07-review-opus"], "branches": ["old"]}\n```\n' > "$AT/self/features/old/README.md"

git -C "$AT" init -q
git -C "$AT" symbolic-ref HEAD refs/heads/main
git -C "$AT" config user.email test@example.invalid
git -C "$AT" config user.name "lifecycle test"
git -C "$AT" add -A && git -C "$AT" commit -q -m "init"
git init -q --bare "$ORIGIN"
# Pinned, like the primary's: a bare HEAD otherwise names init.defaultBranch, and the forge
# clone below checks out nothing on a machine where that is unset (master).
git -C "$ORIGIN" symbolic-ref HEAD refs/heads/main
# The origin's URL is a GitHub one — the identity forge.sh parses `repos/<o>/<r>` from —
# while git's own transport is sent to the bare repo beside it by `url.<bare>.insteadOf`,
# so every push and fetch below stays on disk and `git remote get-url` (which expands
# insteadOf) still answers the bare path the capture's repo identity has always read.
git -C "$AT" remote add origin "$FORGE_URL"
git -C "$AT" config "url.$ORIGIN.insteadOf" "$FORGE_URL"
git -C "$AT" push -q -u origin main 2>/dev/null
git -C "$AT" branch other && git -C "$AT" push -q origin other 2>/dev/null

FAKE_HOME="$TMP/home"
mkdir -p "$FAKE_HOME/.claude/projects"
# Claude Code's project directory for a launch cwd: every `/` and `.` becomes `-`, so the
# worktree R/.worktrees/S is filed under …-R--worktrees-S.
project_dir() { echo "$FAKE_HOME/.claude/projects/$(echo "$1" | tr '/.' '--')"; }
# The layout under test: a feature's worktree is R/.worktrees/<slug>.
WORKTREES_DIR=".worktrees"
wt_path() { echo "$AT/$WORKTREES_DIR/$1"; }
EXCLUDE="$AT/.git/info/exclude"
exclude_count() { grep -cxF "/$WORKTREES_DIR/" "$EXCLUDE" 2>/dev/null; }
# An entry of the repo's own, written with no trailing newline: the start must neither
# drop it nor glue its own entry onto the end of it.
KEEP_ENTRY="keep-me-entry"
mkdir -p "$(dirname "$EXCLUDE")"
printf '%s' "$KEEP_ENTRY" >> "$EXCLUDE"

fails=0
ok()   { echo "  ok    $1"; }
fail() { echo "  FAIL  $1"; fails=$((fails + 1)); }
check() { if eval "$2"; then ok "$1"; else fail "$1"; fi; }

# fence <readme> <python expr over d> — a field of the manifest's last json fence.
fence() {
  python3 -c "import json,re,sys; t=open(sys.argv[1]).read(); m=re.findall(r'\`\`\`json\n(.*?)\n\`\`\`', t, re.S); d=json.loads(m[-1]); print(eval(sys.argv[2]))" "$1" "$2" 2>/dev/null
}
pj() { python3 -c "import json,sys; d=json.load(open(sys.argv[1])); print(eval(sys.argv[2]))" "$1" "$2" 2>/dev/null; }
# $HOME is redirected for the start too: it writes a routing record derived from the
# router's transcript, and no test may read the machine's own ~/.claude (README.md).
start() { ( cd "$TMP" && HOME="$FAKE_HOME" "$AT/feature-start.sh" --self "$@" 2>&1 ); }
# A start with no session id in the environment writes no routing record — the shape of a
# start run by a human at a shell rather than by a session, and the cheaper fixture for
# every phase below that only needs a feature to exist.
start_unrouted() { HOME="$FAKE_HOME" env -u CLAUDE_CODE_SESSION_ID "$AT/feature-start.sh" --self "$@" 2>&1; }
# start_as <session-id> <slug> [flags] — a start attributed to a named router session,
# which is what MR needs two of from one id.
start_as() {
  local id="$1"; shift
  ( cd "$TMP" && HOME="$FAKE_HOME" CLAUDE_CODE_SESSION_ID="$id" "$AT/feature-start.sh" --self "$@" 2>&1 )
}
# The routing record a start writes for the session that ran it: inside the feature
# directory it links, one per feature, never a path two features share
# (design 2026-09-18 §1). routing_record <checkout> <slug>.
routing_record() { echo "$1/self/features/$2/routing.json"; }
# capture <checkout> <slug> [flags] — THAT checkout's feature-capture.sh: a worktree's
# before the merge, the primary's after it. Run from $TMP, outside every checkout: the
# script derives every path from its own location, which is the property under test, and
# a cwd-relative git command inside it must never reach the repo running this test.
capture() {
  local checkout="$1"; shift
  (
    cd "$TMP"
    HOME="$FAKE_HOME" "$checkout/feature-capture.sh" --self "$@" 2>&1
  )
}
# review <checkout> <slug> [first-report-line] — that checkout's run-review.sh, which
# cd's to its own root. The stub claude writes REVIEW_REPORT for it — under --self that is
# <checkout>/self/review-report.md — opening with the third argument, `Verdict: clean` by
# default and empty for a report with no verdict line at all.
review() {
  local checkout="$1" slug="$2" first="${3-$VERDICT_LINE_CLEAN}"
  HOME="$FAKE_HOME" CLAUDE_REPORT_OUT="$checkout/self/review-report.md" \
    CLAUDE_REPORT_FIRST_LINE="$first" "$checkout/run-review.sh" --self "$slug" 2>&1
}
# close <checkout> <slug> [flags] — THAT checkout's feature-close.sh, run from $TMP like
# the capture: the script derives every path from its own location, and a cwd-relative git
# command inside it must never reach the repo running this test.
close() {
  local checkout="$1"; shift
  (
    cd "$TMP"
    HOME="$FAKE_HOME" "$checkout/feature-close.sh" --self "$@" 2>&1
  )
}
# batch <checkout> <slug> [first-report-line] — that checkout's run-batch.sh, whose build
# and verify queues are empty here, so what it exercises is the review pass and what the
# batch does with its verdict (B1/B2).
batch() {
  local checkout="$1" slug="$2" first="${3-$VERDICT_LINE_CLEAN}"
  HOME="$FAKE_HOME" CLAUDE_REPORT_OUT="$checkout/self/review-report.md" \
    CLAUDE_REPORT_FIRST_LINE="$first" "$checkout/run-batch.sh" --self "$slug" 2>&1
}
# plan_end_field <feature-dir> <plan-stem> <key> — a detail of the LAST `plan_end` stamp
# for that plan in timing.jsonl: the line the close, run-batch.sh and analysis/report.py
# all read a round's verdict and judged head from.
plan_end_field() {
  python3 -c "
import json, sys
value = ''
for line in open(sys.argv[1]):
    line = line.strip()
    if not line:
        continue
    try:
        event = json.loads(line)
    except ValueError:
        continue
    if event.get('event') == 'plan_end' and event.get('plan') == sys.argv[2]:
        value = event.get(sys.argv[3]) or ''
print(value)" "$1/timing.jsonl" "$2" "$3" 2>/dev/null
}
# last_event_field <feature-dir> <event> <key> — the same, for any event name.
last_event_field() {
  python3 -c "
import json, sys
value = ''
for line in open(sys.argv[1]):
    line = line.strip()
    if not line:
        continue
    try:
        event = json.loads(line)
    except ValueError:
        continue
    if event.get('event') == sys.argv[2]:
        value = event.get(sys.argv[3]) or ''
print(value)" "$1/timing.jsonl" "$2" "$3" 2>/dev/null
}
# fixture_session <worktree> <slug> <session-id> — one transcript for a session launched in
# that worktree, so the capture the close runs has a session to claim and does not refuse.
fixture_session() {
  mkdir -p "$(project_dir "$1")"
  session_line "$3" "$1" "$2" "msg-$3" "$MODEL" "$(now_z)" 100 3000 0 0 0 \
    > "$(project_dir "$1")/$3.jsonl"
}
# review_ready <slug> <session-id> — a started feature with a real brief in place of the
# stub, its build committed and a transcript to capture: the state every review pass below
# begins from. Echoes nothing; the caller already knows the paths.
review_ready() {
  local slug="$1" id="$2" wt fd stem
  wt="$(wt_path "$slug")"; fd="$wt/self/features/$slug"
  stem="$(fence "$fd/README.md" "d[\"plans\"][0]")"
  printf '# review\n\nA real brief for %s. Hold the diff to the manifest.\n' "$slug" \
    > "$fd/review/incomplete/$stem.md"
  echo "the build" > "$wt/work.txt"
  git -C "$wt" add -A
  git -C "$wt" commit -q -m "$slug: the build"
  fixture_session "$wt" "$slug" "$id"
}
# dirty_names <checkout> — the dirty paths, one per line, sorted: what a close or a capture
# is allowed to find is exactly the harness's own records.
dirty_names() { git -C "$1" status --porcelain --untracked-files=all | awk '{print $2}' | sort -u; }
branches() { git -C "$AT" for-each-ref --format='%(refname:short)' refs/heads | sort | tr '\n' ' '; }
origin_refs() { git -C "$ORIGIN" for-each-ref --format='%(refname) %(objectname)' | sort; }
now_z() { date -u '+%Y-%m-%dT%H:%M:%S.000Z'; }
# shift_z <iso> <seconds> — an instant that many seconds after another, in transcript form.
shift_z() {
  python3 -c "import sys,datetime as t; m=t.datetime.fromisoformat(sys.argv[1].replace('Z','+00:00')); print((m+t.timedelta(seconds=int(sys.argv[2]))).strftime('%Y-%m-%dT%H:%M:%S.000Z'))" "$1" "$2"
}
# bound_after <iso> — the `to` a capture stamps from that last instant: whole seconds, +1s, Z.
bound_after() {
  python3 -c "import sys,datetime as t; m=t.datetime.fromisoformat(sys.argv[1].replace('Z','+00:00')).replace(microsecond=0); print((m+t.timedelta(seconds=1)).strftime('%Y-%m-%dT%H:%M:%SZ'))" "$1"
}
# remote_has <slug> <file>... — every named file of the feature directory is on the
# REMOTE's branch <slug>.
remote_has() {
  local slug="$1" f; shift
  for f in "$@"; do
    git -C "$ORIGIN" cat-file -e "refs/heads/$slug:self/features/$slug/$f" 2>/dev/null || return 1
  done
}
# remote_fence <slug> <python expr over d> — a field of the manifest on the REMOTE's branch.
remote_fence() {
  git -C "$ORIGIN" show "refs/heads/$1:self/features/$1/README.md" > "$TMP/remote-manifest.md" 2>/dev/null
  fence "$TMP/remote-manifest.md" "$2"
}

PIN="pinpinpi-0000-0000-0000-000000000001"
MODEL="claude-sonnet-5"
export CLAUDE_CODE_SESSION_ID="$PIN"

echo "feature lifecycle"

# ── S1. a plain start ─────────────────────────────────────────────────────────
SLUG="lifecycle-one"
WT="$(wt_path "$SLUG")"
FD="$WT/self/features/$SLUG"
S1_CLAUDE_BEFORE="$(git -C "$AT" status --porcelain --ignored --untracked-files=all -- .claude)"
out="$(start "$SLUG")"; rc=$?
check "S1a. feature-start.sh exits 0 (got $rc)" '[[ $rc -eq 0 ]]'
check "S1b. worktree R-S exists on branch S" '[[ -d "$WT" && "$(git -C "$WT" branch --show-current 2>/dev/null)" == "$SLUG" ]]'
check "S1c. the primary is still on main and clean" '[[ "$(git -C "$AT" branch --show-current)" == "main" && -z "$(git -C "$AT" status --porcelain)" ]]'
check "S1d. S branched from origin/main" '[[ "$(git -C "$WT" rev-parse HEAD~1 2>/dev/null)" == "$(git -C "$AT" rev-parse origin/main)" ]]'
check "S1e. manifest: slug, branches [S], base main" '[[ "$(fence "$FD/README.md" "d[\"slug\"]")" == "$SLUG" && "$(fence "$FD/README.md" "d[\"branches\"]")" == "['"'"'$SLUG'"'"']" && "$(fence "$FD/README.md" "d[\"base\"]")" == "main" ]]'
check "S1f. manifest: method direct by default, review stub in plans" '[[ "$(fence "$FD/README.md" "d[\"method\"]")" == "direct" && "$(fence "$FD/README.md" "d[\"plans\"]")" == "['"'"'01-review-opus'"'"']" ]]'
check "S1g. manifest: from ends in Z, to is null" '[[ "$(fence "$FD/README.md" "d[\"session_window\"][\"from\"]")" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ && "$(fence "$FD/README.md" "d[\"session_window\"][\"to\"]")" == "None" ]]'
check "S1h. manifest: a plain start pins nothing — the router is never a claimant" '[[ "$(fence "$FD/README.md" "d[\"sessions\"]")" == "[]" && "$(fence "$FD/README.md" "d[\"subagents\"]")" == "[]" ]]'
check "S1i. review stub numbered 01 — a feature's own numbering, whatever the corpus holds — carrying @@TODO@@" '[[ -f "$FD/review/incomplete/01-review-opus.md" ]] && grep -q "@@TODO@@" "$FD/review/incomplete/01-review-opus.md"'
check "S1j. first commit is 'S: start' and the worktree is clean" '[[ "$(git -C "$WT" log -1 --format=%s)" == "$SLUG: start" && -z "$(git -C "$WT" status --porcelain)" ]]'
check "S1k. the hook ran inside the worktree" '[[ "$(cat "$HOOK_CWD_OUT" 2>/dev/null)" == "$WT" ]]'
check "S1l. the gate ran inside the worktree" '[[ -f "$WT/self/gate-report.txt" ]]'
# The one place to coordinate from, named as a path and never as `cd <path> && claude`:
# the Next block is read by agents, and a chained cd taught there is the shape
# CONVENTIONS.md § Shell commands and the hook both refuse.
check "S1m. output names the worktree and the feature line" 'grep -q "$WT" <<<"$out" && grep -q "feature: agentTooling/$SLUG" <<<"$out"'
check "S1m2. ... without teaching a chained cd" '! grep -qE "cd [^ ]+ (&&|;)" <<<"$out"'
check "S1n. output says the stub brief must be replaced" 'grep -q "@@TODO@@" <<<"$out"'
# The review pass records the round's verdict and stops; the close is what opens the PR
# and captures on the branch, and merging it is still the last step of a feature.
# The start's LAST lines name the one file still a stub and the sections to write, so the
# refusal of run-review.sh is never reached by surprise (item 1 of lifecycle-loose-ends).
last_lines="$(tail -n 9 <<<"$out")"
check "S1n3. the last lines name the review brief to fill, and its two sections" \
  'grep -q "self/features/$SLUG/review/incomplete/01-review-opus.md" <<<"$last_lines" && grep -q "What the feature was supposed to do" <<<"$last_lines" && grep -q "Contracts to hold it to" <<<"$last_lines"'
check "S1n2. the Next block names the close as what opens the PR, and ends at the merge" \
  'grep -q "feature-close.sh --self $SLUG" <<<"$out" && grep -qi "merge the PR" <<<"$out"'
check "S1o. the worktree is inside the primary at R/$WORKTREES_DIR/S, and nothing is at the legacy R-S" '[[ -d "$WT" && ! -e "$AT-$SLUG" ]]'
check "S1p. info/exclude carries /$WORKTREES_DIR/ exactly once (got $(exclude_count))" '[[ "$(exclude_count)" == "1" ]]'
check "S1q. ... and the entry it already held, unterminated, is intact on a line of its own" 'grep -qxF "$KEEP_ENTRY" "$EXCLUDE"'
check "S1r. nothing tracked was touched to ignore it" '[[ -z "$(git -C "$AT" diff HEAD --name-only)" ]]'
S1_RECORD="$(routing_record "$WT" "$SLUG")"
check "S1s. a routing record for the running session is written inside the feature directory" '[[ -f "$S1_RECORD" ]]'
check "S1s2. ... and nothing is written beside the corpus at self/routing/" '[[ ! -e "$WT/self/routing" ]]'
check "S1t. ... naming this slug in features_started, and the router's own id" \
  '[[ "$(pj "$S1_RECORD" "[f[\"slug\"] for f in d[\"features_started\"]]")" == *"'"'"'$SLUG'"'"'"* && "$(pj "$S1_RECORD" "d[\"session_id\"]")" == "$PIN" ]]'
check "S1u. ... and it is part of the S: start commit" \
  'git -C "$WT" show --name-only --format= HEAD | grep >/dev/null -x "self/features/$SLUG/routing.json"'
# The primary's own .claude/settings.json is TRACKED, so a start has nothing to generate
# there: the regenerate-when-missing block is gone (self-cloud-bootstrap).
check "S1v. the start wrote nothing under the primary's .claude/: no $LOCAL_SETTINGS_REL, nothing new" \
  '[[ ! -e "$AT/$LOCAL_SETTINGS_REL" && -z "$S1_CLAUDE_BEFORE" && -z "$(git -C "$AT" status --porcelain --ignored --untracked-files=all -- .claude)" ]]'
check "S1v2. ... and printed no settings line" '! grep -qE "^ +settings " <<<"$out"'
check "S1v3. ... the tracked $SETTINGS_REL byte for byte the generator's, in the primary and the worktree" \
  'cmp -s "$AT/$SETTINGS_REL" "$EXPECTED_SETTINGS_DIR/$SETTINGS_REL" && cmp -s "$WT/$SETTINGS_REL" "$EXPECTED_SETTINGS_DIR/$SETTINGS_REL"'

# ── S2. refusals create nothing ───────────────────────────────────────────────
before="$(branches)"
for bad in "Bad_Slug" "review/x" "-lead" "trail-" "two--dashes"; do
  start "$bad" >/dev/null 2>&1; rc=$?
  check "S2a. slug '$bad' is refused (got $rc)" '[[ $rc -ne 0 ]]'
done
check "S2b. no branch and no worktree was created for any of them" '[[ "$(branches)" == "$before" && ! -e "$(wt_path Bad_Slug)" && ! -e "$(wt_path review/x)" ]]'
start "$SLUG" >/dev/null 2>&1; rc=$?
check "S2c. a slug whose branch exists is refused (got $rc)" '[[ $rc -ne 0 ]]'
wt_out="$(HOME="$FAKE_HOME" "$WT/feature-start.sh" --self another 2>&1)"; rc=$?
check "S2d. the copy inside a worktree refuses (got $rc)" '[[ $rc -ne 0 ]]'
check "S2d2. ... naming the primary checkout's feature-start.sh, not the worktree path under the common root" \
  'grep -qF "it is $AT/feature-start.sh" <<<"$wt_out" && ! grep -qF "$AT/$WT" <<<"$wt_out"'
check "S2e. ... and created nothing" '[[ ! -e "$WT/$WORKTREES_DIR/another" && ! -e "$(wt_path another)" && "$(branches)" == "$before" ]]'
mkdir -p "$(wt_path lifecycle-occupied)"
start lifecycle-occupied --no-gate >/dev/null 2>&1; rc=$?
check "S2f. a slug whose worktree path is already taken is refused, creating no branch (got $rc)" '[[ $rc -ne 0 && "$(branches)" == "$before" ]]'
rmdir "$(wt_path lifecycle-occupied)"
# The optional `orchestration` key (self/features/orchestration-records): a bad slug is
# refused before anything is created, a good one lands in the committed fence, and a plain
# start's fence has no such key.
start lifecycle-orch --no-gate --orchestration "Bad/Slug" >/dev/null 2>&1; rc=$?
check "S2g. --orchestration with a bad slug is refused, creating no branch or worktree (got $rc)" '[[ $rc -eq 1 && "$(branches)" == "$before" && ! -e "$(wt_path lifecycle-orch)" ]]'
# An orchestrated start carries the owner's brief (self/features/orchestration-classifier-gaps/)
ORCH_BRIEF="$TMP/orch-owner-brief.md"
printf '# Request\n\n### 1. Do it\n\n## Scope\n\n- **Owned:** 1.\n- **Not owed:** none.\n- **Process:** none.\n' > "$ORCH_BRIEF"
start lifecycle-orch --no-gate --orchestration grp-x --owner-brief "$ORCH_BRIEF" >/dev/null 2>&1; rc=$?
ORCH_FD="$(wt_path lifecycle-orch)/self/features/lifecycle-orch"
check "S2h. --orchestration grp-x lands in the committed manifest (got $rc)" '[[ $rc -eq 0 && "$(fence "$ORCH_FD/README.md" "d[\"orchestration\"]")" == "grp-x" ]]'
check "S2i. a start without the flag writes no orchestration key" '[[ "$(fence "$FD/README.md" "\"orchestration\" in d")" == "False" ]]'

# ── S3. options ───────────────────────────────────────────────────────────────
start lifecycle-nopin --no-pin --no-gate >/dev/null 2>&1
check "S3a. --no-pin is an accepted no-op and leaves sessions empty" '[[ "$(fence "$(wt_path lifecycle-nopin)/self/features/lifecycle-nopin/README.md" "d[\"sessions\"]")" == "[]" ]]'
start lifecycle-pin --pin --no-gate >/dev/null 2>&1
check "S3a2. --pin restores the old behaviour and pins the running session" '[[ "$(fence "$(wt_path lifecycle-pin)/self/features/lifecycle-pin/README.md" "d[\"sessions\"]")" == "['"'"'$PIN'"'"']" ]]'
start lifecycle-sess --pin --session abc-123 --no-gate >/dev/null 2>&1
check "S3b. --session with --pin pins the id given" '[[ "$(fence "$(wt_path lifecycle-sess)/self/features/lifecycle-sess/README.md" "d[\"sessions\"]")" == "['"'"'abc-123'"'"']" ]]'
# One owner per session (self/features/shell-write-rewrite, part 2): a pinned session is
# this feature's, never also a router, so --pin writes no routing record — in the tree or
# in the `S: start` commit — while the pin itself is still written (S3a2, S3b above).
check "S3a3. --pin writes no routing record for the pinned session" \
  '[[ ! -e "$(routing_record "$(wt_path lifecycle-pin)" lifecycle-pin)" && ! -e "$(routing_record "$(wt_path lifecycle-sess)" lifecycle-sess)" ]]'
check "S3a4. ... and the S: start commit carries none" \
  '! git -C "$(wt_path lifecycle-pin)" show --name-only --format= HEAD | grep >/dev/null "routing.json" && [[ "$(git -C "$(wt_path lifecycle-pin)" log -1 --format=%s)" == "lifecycle-pin: start" ]]'
start lifecycle-sess-nopin --session def-456 --no-gate >/dev/null 2>&1
check "S3b2. --session without --pin pins nothing, and names the router's record" \
  '[[ "$(fence "$(wt_path lifecycle-sess-nopin)/self/features/lifecycle-sess-nopin/README.md" "d[\"sessions\"]")" == "[]" ]] && [[ "$(pj "$(routing_record "$(wt_path lifecycle-sess-nopin)" lifecycle-sess-nopin)" "d[\"session_id\"]")" == "def-456" ]]'
start_unrouted lifecycle-noenv --no-gate >/dev/null
check "S3c. no session id in the environment means no pin" '[[ "$(fence "$(wt_path lifecycle-noenv)/self/features/lifecycle-noenv/README.md" "d[\"sessions\"]")" == "[]" ]]'
check "S3c2. ... and no routing record, there being no router to record" \
  '[[ ! -e "$(routing_record "$(wt_path lifecycle-noenv)" lifecycle-noenv)" ]]'
hand_out="$(start lifecycle-hand --method hand --no-gate)"
check "S3d. --method hand is recorded" '[[ "$(fence "$(wt_path lifecycle-hand)/self/features/lifecycle-hand/README.md" "d[\"method\"]")" == "hand" ]]'
HAND_BRIEF="$(wt_path lifecycle-hand)/self/features/lifecycle-hand/review/incomplete/01-review-opus.md"
check "S3d2. ... and its review brief is complete for a hand build: no line begins with @@TODO@@" \
  '[[ -f "$HAND_BRIEF" ]] && ! grep -q "^@@TODO@@" "$HAND_BRIEF"'
check "S3d3. ... it names the manifest as the spec, the diff against origin/main, and the gate" \
  'grep -qF "self/features/lifecycle-hand/README.md" "$HAND_BRIEF" && grep -qF "git diff origin/main...HEAD" "$HAND_BRIEF" && grep -qF "self/gate.sh" "$HAND_BRIEF"'
check "S3d4. ... and the start says so, asking for the manifest paragraph and the feature's own contracts" \
  'grep -qF "complete for a hand build" <<<"$hand_out" && grep -qF "add this feature'"'"'s own contracts" <<<"$hand_out" && ! grep -qF "Replace @@TODO@@" <<<"$hand_out"'
start lifecycle-bad-method --method nope --no-gate >/dev/null 2>&1; rc=$?
check "S3e. an unknown --method is refused (got $rc)" '[[ $rc -ne 0 && ! -e "$(wt_path lifecycle-bad-method)" ]]'
start lifecycle-based --base other --no-gate >/dev/null 2>&1
check "S3f. --base other branches from origin/other" '[[ "$(git -C "$(wt_path lifecycle-based)" rev-parse HEAD~1 2>/dev/null)" == "$(git -C "$AT" rev-parse origin/other)" ]]'
check "S3g. ... and records base other" '[[ "$(fence "$(wt_path lifecycle-based)/self/features/lifecycle-based/README.md" "d[\"base\"]")" == "other" ]]'
check "S3h. --no-gate ran no gate" '[[ ! -f "$(wt_path lifecycle-based)/self/gate-report.txt" ]]'
GATE_STUB_VERDICT="one or more checks FAILED" start lifecycle-red >/dev/null 2>&1; rc=$?
check "S3i. a red gate refuses (got $rc)" '[[ $rc -ne 0 ]]'
check "S3j. ... leaving the worktree in place and writing no manifest" '[[ -d "$(wt_path lifecycle-red)" && ! -e "$(wt_path lifecycle-red)/self/features/lifecycle-red" ]]'
HOOK_STUB_RC=3 start lifecycle-hookfail --no-gate >/dev/null 2>&1; rc=$?
check "S3k. a failing hook refuses, worktree left for inspection (got $rc)" '[[ $rc -ne 0 && -d "$(wt_path lifecycle-hookfail)" && ! -e "$(wt_path lifecycle-hookfail)/self/features/lifecycle-hookfail" ]]'
check "S3l. after every start above, info/exclude still carries /$WORKTREES_DIR/ exactly once (got $(exclude_count))" '[[ "$(exclude_count)" == "1" ]] && grep -qxF "$KEEP_ENTRY" "$EXCLUDE"'
check "S3m. ... and the primary is still clean with all of them nested inside it" '[[ -z "$(git -C "$AT" status --porcelain)" ]]'

# ── S4. the prune removes merged worktrees and nothing else ───────────────────
# The whole of post-merge teardown (design 2026-09-16 §3.1): every worktree under
# .worktrees/ whose branch is an ancestor of origin/main goes, and nothing else does. The
# fixture merges two of the features above into origin/main — one left clean, one made
# dirty — and leaves lifecycle-based unmerged as the control. Both candidates are started
# unrouted (see start_unrouted).
PRUNE_CLEAN="lifecycle-merged-clean"; PRUNE_DIRTY="lifecycle-merged-dirty"
PRUNE_UNMERGED="lifecycle-based"
for slug in "$PRUNE_CLEAN" "$PRUNE_DIRTY"; do
  start_unrouted "$slug" --no-gate >/dev/null
  git -C "$AT" merge -q --no-ff -m "Merge $slug" "$slug"
done
git -C "$AT" push -q origin main 2>/dev/null
echo "work in progress" > "$(wt_path "$PRUNE_DIRTY")/uncommitted.txt"
origin_refs_before="$(origin_refs)"
out="$(start lifecycle-prunes --no-gate)"
check "S4a. the merged, clean worktree and its branch are gone" \
  '[[ ! -e "$(wt_path "$PRUNE_CLEAN")" ]] && ! git -C "$AT" show-ref --quiet "refs/heads/$PRUNE_CLEAN"'
check "S4b. ... and the start said so" 'grep -q "$PRUNE_CLEAN" <<<"$out"'
check "S4c. the merged but dirty one is left in place, with its branch" \
  '[[ -d "$(wt_path "$PRUNE_DIRTY")" ]] && git -C "$AT" show-ref --quiet "refs/heads/$PRUNE_DIRTY"'
check "S4d. ... named in one line of its own" 'grep -q "$PRUNE_DIRTY" <<<"$out"'
check "S4e. the unmerged worktree is untouched" \
  '[[ -d "$(wt_path "$PRUNE_UNMERGED")" ]] && git -C "$AT" show-ref --quiet "refs/heads/$PRUNE_UNMERGED"'
check "S4f. the primary checkout itself is never a candidate" \
  '[[ -d "$AT" && "$(git -C "$AT" branch --show-current)" == "main" && -z "$(git -C "$AT" status --porcelain)" ]]'
check "S4g. the prune pushed nothing" '[[ "$(origin_refs)" == "$origin_refs_before" ]]'

# Two starts at once (2026-09-22): another session's start has just run `git worktree add
# -b` and is still in its hook or gate, so its branch sits at origin/main with no
# `S: start` commit yet — an ancestor of origin/main that has merged nothing. Built here
# exactly as feature-start.sh's own step 4 builds it; the start that runs meanwhile must
# leave it alone.
PRUNE_FRESH="lifecycle-mid-start"
git -C "$AT" worktree add -q "$(wt_path "$PRUNE_FRESH")" -b "$PRUNE_FRESH" origin/main
out="$(start lifecycle-prunes-beside --no-gate)"
check "S4g2. a concurrent start's new branch, with no commits yet, is not pruned" \
  '[[ -d "$(wt_path "$PRUNE_FRESH")" ]] && git -C "$AT" show-ref --quiet "refs/heads/$PRUNE_FRESH" && ! grep -q "$PRUNE_FRESH" <<<"$out"'

# ... and the same when origin/main has moved on since that branch was made: it is still
# an ancestor, and still at the commit it was created at.
git -C "$AT" commit -q --allow-empty -m "main moves on"
git -C "$AT" push -q origin main 2>/dev/null
out="$(start lifecycle-prunes-later --no-gate)"
check "S4g3. ... and after origin/main has moved past its start point, it is still not pruned" \
  '[[ -d "$(wt_path "$PRUNE_FRESH")" ]] && git -C "$AT" show-ref --quiet "refs/heads/$PRUNE_FRESH" && ! grep -q "$PRUNE_FRESH" <<<"$out"'
git -C "$AT" worktree remove "$(wt_path "$PRUNE_FRESH")"
git -C "$AT" branch -q -D "$PRUNE_FRESH"

# A merged branch whose reflog no longer records its creation cannot be shown to have
# commits of its own, so it is kept, and the run says so. Two ways to lose that record:
# gc expiring the first entry (the oldest left is then a commit), and no reflog at all.
# `git reflog delete <ref>@{N}` removes one entry, the oldest being the highest N.
PRUNE_EXPIRED="lifecycle-merged-expired"; PRUNE_NOLOG="lifecycle-merged-nolog"
for slug in "$PRUNE_EXPIRED" "$PRUNE_NOLOG"; do
  start_unrouted "$slug" --no-gate >/dev/null
  git -C "$AT" merge -q --no-ff -m "Merge $slug" "$slug"
done
git -C "$AT" push -q origin main 2>/dev/null
git -C "$AT" reflog delete "refs/heads/$PRUNE_EXPIRED@{1}"
git -C "$AT" reflog delete "refs/heads/$PRUNE_NOLOG@{1}"
git -C "$AT" reflog delete "refs/heads/$PRUNE_NOLOG@{0}"
out="$(start lifecycle-prunes-unproven --no-gate)"
check "S4g4. a merged branch whose first reflog entry has expired is kept, with its branch" \
  '[[ -d "$(wt_path "$PRUNE_EXPIRED")" ]] && git -C "$AT" show-ref --quiet "refs/heads/$PRUNE_EXPIRED"'
check "S4g5. ... and one with no reflog at all" \
  '[[ -d "$(wt_path "$PRUNE_NOLOG")" ]] && git -C "$AT" show-ref --quiet "refs/heads/$PRUNE_NOLOG"'
check "S4g6. ... each named on a kept line of its own" \
  'grep -q "kept .*$PRUNE_EXPIRED" <<<"$out" && grep -q "kept .*$PRUNE_NOLOG" <<<"$out"'
for slug in "$PRUNE_EXPIRED" "$PRUNE_NOLOG"; do
  git -C "$AT" worktree remove "$(wt_path "$slug")"
  git -C "$AT" branch -q -D "$slug"
done

# The merge happened on the REMOTE and the primary's own main was never pulled — the
# ordinary shape after a PR merges on the forge. The fixture reproduces it exactly as the
# real loop makes it: self/pr.sh pushes the branch with `-u`, so its upstream is
# origin/<slug>; a second clone stands in for the forge, merging into origin/main and
# deleting the remote branch; the primary's fetch (with fetch.prune, which this checkout
# sets as many real ones do) then drops the remote-tracking ref, leaving the branch with a
# dangling upstream and the primary's main behind origin/main.
#
# `git branch -d` gets this wrong: with no upstream left it re-decides "merged" against
# HEAD — the lagging local main — and refuses, which is how a worktree came to be removed
# while the output claimed its branch had gone with it. The prune already proves ancestry
# against origin/main before it deletes anything, so the delete is `git branch -D`.
PRUNE_REMOTE="lifecycle-merged-remote"
FORGE_CLONE="$TMP/forge-clone"
git -C "$AT" config fetch.prune true
start_unrouted "$PRUNE_REMOTE" --no-gate >/dev/null
git -C "$(wt_path "$PRUNE_REMOTE")" push -q -u origin "$PRUNE_REMOTE" 2>/dev/null
git clone -q "$ORIGIN" "$FORGE_CLONE" 2>/dev/null
git -C "$FORGE_CLONE" config user.email test@example.invalid
git -C "$FORGE_CLONE" config user.name "forge"
git -C "$FORGE_CLONE" merge -q --no-ff -m "Merge $PRUNE_REMOTE" "origin/$PRUNE_REMOTE"
git -C "$FORGE_CLONE" push -q origin main 2>/dev/null
git -C "$FORGE_CLONE" push -q origin --delete "$PRUNE_REMOTE" 2>/dev/null
# A primary behind origin/main is fast-forwarded and the run stops (exit 3) before
# anything is pruned or created: the process that ran is the old copy of the script. The
# rerun is the prune.
out="$(start lifecycle-prunes-remote --no-gate)"; rc=$?
check "S4h. a primary behind origin/main: main fast-forwarded, exit 3 (got $rc)" \
  '[[ $rc -eq 3 && "$(git -C "$AT" rev-parse main)" == "$(git -C "$AT" rev-parse origin/main)" ]]'
check "S4h2. ... nothing started or pruned, and the rerun command printed" \
  '[[ ! -e "$(wt_path lifecycle-prunes-remote)" && -e "$(wt_path "$PRUNE_REMOTE")" ]] && ! git -C "$AT" show-ref --quiet refs/heads/lifecycle-prunes-remote && grep -q "Run it again" <<<"$out" && grep -q -- "--self lifecycle-prunes-remote --no-gate" <<<"$out"'
out="$(start lifecycle-prunes-remote --no-gate)"; rc=$?
check "S4h3. the rerun starts the feature (got $rc)" '[[ $rc -eq 0 && -d "$(wt_path lifecycle-prunes-remote)" ]]'
check "S4i. the worktree merged only on the remote is removed" \
  '[[ ! -e "$(wt_path "$PRUNE_REMOTE")" ]]'
check "S4j. ... and its local branch is gone, though -d would have refused it" \
  '! git -C "$AT" show-ref --quiet "refs/heads/$PRUNE_REMOTE"'
check "S4k. ... and the printed line says the branch was deleted, not kept" \
  'grep -q "pruned .*$PRUNE_REMOTE and branch $PRUNE_REMOTE" <<<"$out" && ! grep -q "kept branch $PRUNE_REMOTE" <<<"$out"'
git -C "$AT" config --unset fetch.prune

# A primary that cannot simply be fast-forwarded is refused, touching nothing: one whose
# main has diverged from origin/main, and one that is behind while not on main at all.
git -C "$FORGE_CLONE" pull -q origin main 2>/dev/null
git -C "$FORGE_CLONE" commit -q --allow-empty -m "forge moves on"
git -C "$FORGE_CLONE" push -q origin main 2>/dev/null
main_before="$(git -C "$AT" rev-parse main)"
git -C "$AT" commit -q --allow-empty -m "local only"
diverged_head="$(git -C "$AT" rev-parse main)"
out="$(start lifecycle-diverged --no-gate)"; rc=$?
check "S4l. a diverged main is refused (got $rc), main and the start untouched" \
  '[[ $rc -eq 1 && "$(git -C "$AT" rev-parse main)" == "$diverged_head" && ! -e "$(wt_path lifecycle-diverged)" ]] && grep -q "diverged" <<<"$out"'
git -C "$AT" reset -q --hard "$main_before"
git -C "$AT" checkout -q -b off-main
out="$(start lifecycle-offmain --no-gate)"; rc=$?
check "S4m. behind while off main is refused (got $rc), nothing moved or started" \
  '[[ $rc -eq 1 && "$(git -C "$AT" rev-parse main)" == "$main_before" && ! -e "$(wt_path lifecycle-offmain)" ]] && grep -q "not main" <<<"$out"'
git -C "$AT" checkout -q main
git -C "$AT" branch -q -D off-main
# ... and one on main and behind whose fast-forward git itself refuses: an untracked file
# where origin/main adds one.
IN_THE_WAY="in-the-way.txt"
printf 'forge\n' > "$FORGE_CLONE/$IN_THE_WAY"
git -C "$FORGE_CLONE" add "$IN_THE_WAY"
git -C "$FORGE_CLONE" commit -q -m "forge adds a file"
git -C "$FORGE_CLONE" push -q origin main 2>/dev/null
printf 'local\n' > "$AT/$IN_THE_WAY"
out="$(start lifecycle-inway --no-gate)"; rc=$?
check "S4n. a fast-forward git refuses is refused (got $rc), nothing moved or started" \
  '[[ $rc -eq 1 && "$(git -C "$AT" rev-parse main)" == "$main_before" && ! -e "$(wt_path lifecycle-inway)" ]] && grep -q "could not fast-forward" <<<"$out"'
rm -f "$AT/$IN_THE_WAY"
# Level the primary with origin/main for the phases below, which push main from here.
git -C "$AT" merge -q --ff-only origin/main 2>/dev/null

# ── S5. --open runs the repo's hook with the worktree path ────────────────────
rm -f "$OPEN_ARG_OUT"
start lifecycle-noopen --no-gate >/dev/null 2>&1
check "S5a. a start without --open runs no session hook" '[[ ! -e "$OPEN_ARG_OUT" ]]'
start lifecycle-opens --open --no-gate >/dev/null 2>&1
check "S5b. --open runs open-session.sh with the worktree path as its only argument" \
  '[[ "$(cat "$OPEN_ARG_OUT" 2>/dev/null)" == "$(wt_path lifecycle-opens)" ]]'
check "S5c. the seeded hook never spells a chained cd as a command" \
  '! grep -E "^[[:space:]]*(cd|pushd)[[:space:]][^|;&]*(&&|;)" "$HERE/templates/plans/open-session.sh" "$HERE/self/open-session.sh"'
# The one `cd <path> && <command>` in the tree is text for Terminal.app, whose shell
# word-splits it. Unquoted, a checkout under `~/My Projects` opens the session in the
# wrong directory — and a session is billed to the branch of the directory it was
# launched in, so the mistake is silent and lands in the ledger.
#
# At template-version 3 the quoting is two named layers rather than one pair of literal
# single quotes, because a path holding `'`, `"` or `\` broke the one
# (self/DESIGN-2026-09-18-minutes-slug-and-quoting.md §3). This is the text read; that
# the path survives BOTH layers is `self/tests/open-session.sh`, which runs the body.
SHELL_QUOTED_WORKTREE='shell_single_quote "$WORKTREE"'
APPLESCRIPT_ESCAPED_LINE='applescript_escape "$SESSION_LINE"'
BARE_QUOTED_WORKTREE="cd '\$WORKTREE'"
check "S5d. ... and both copies send the worktree path through the shell-quoting layer" \
  'grep -qF "$SHELL_QUOTED_WORKTREE" "$HERE/templates/plans/open-session.sh" && grep -qF "$SHELL_QUOTED_WORKTREE" "$HERE/self/open-session.sh"'
check "S5e. ... and through the AppleScript-escaping layer after it" \
  'grep -qF "$APPLESCRIPT_ESCAPED_LINE" "$HERE/templates/plans/open-session.sh" && grep -qF "$APPLESCRIPT_ESCAPED_LINE" "$HERE/self/open-session.sh"'
check "S5f. ... and neither still interpolates the raw path between bare single quotes" \
  '! grep -qF "$BARE_QUOTED_WORKTREE" "$HERE/templates/plans/open-session.sh" && ! grep -qF "$BARE_QUOTED_WORKTREE" "$HERE/self/open-session.sh"'

# ── S6. a --self start from a VENDORED agentTooling ───────────────────────────
# The layout every consuming repo has: agentTooling one directory inside the primary
# checkout with no .git of its own, so REPO_DIR is <primary>/agentTooling and REL_REPO is
# `agentTooling`. Every path the start commits has to carry that prefix. The feature
# directory gets it for free, by being stripped off an absolute path; the routing record
# rides inside that directory now (design 2026-09-18 §1), so the one `git add` covers it —
# where it used to be built from a label of its own, and without the prefix
# `git add self/routing/<id>.json` matched nothing, failed, and took the whole `S: start`
# commit down with it, in the one layout no scaffold exercised.
#
# Built beside the standalone scaffold rather than by rewriting it: $AT's first commit —
# the harness with its stubs, templates and analysis modules, before any start ran —
# unpacked one directory down inside a fresh consumer repo. No origin, so this start
# branches from the local main, fetches nothing and prunes nothing.
VENDOR="$TMP/consumer"
VENDOR_AT="$VENDOR/agentTooling"
VENDOR_SLUG="vendored-start"
VENDOR_WT="$VENDOR/$WORKTREES_DIR/$VENDOR_SLUG"
VENDOR_RECORD="$VENDOR_WT/agentTooling/self/features/$VENDOR_SLUG/routing.json"
mkdir -p "$VENDOR_AT"
git -C "$AT" archive "$(git -C "$AT" rev-list --max-parents=0 HEAD)" | tar -x -C "$VENDOR_AT"
printf 'a consuming repo, with agentTooling vendored one directory inside it\n' > "$VENDOR/README.md"
git -C "$VENDOR" init -q
git -C "$VENDOR" symbolic-ref HEAD refs/heads/main
git -C "$VENDOR" config user.email test@example.invalid
git -C "$VENDOR" config user.name "lifecycle test"
git -C "$VENDOR" add -A
git -C "$VENDOR" commit -q -m "init"
vendor_out="$(HOME="$FAKE_HOME" "$VENDOR_AT/feature-start.sh" --self "$VENDOR_SLUG" --no-gate 2>&1)"; rc=$?
check "S6a. a --self start from a vendored agentTooling exits 0 (got $rc)" '[[ $rc -eq 0 ]]'
check "S6b. the worktree is under the CONSUMER's .worktrees/, not agentTooling's" \
  '[[ -d "$VENDOR_WT" && ! -e "$VENDOR_AT/$WORKTREES_DIR" ]]'
check "S6c. the feature directory is at agentTooling/self/features/<slug>/" \
  '[[ -f "$VENDOR_WT/agentTooling/self/features/$VENDOR_SLUG/README.md" ]]'
check "S6d. the routing record is inside the prefixed feature directory" '[[ -f "$VENDOR_RECORD" ]]'
check "S6e. ... and rides the S: start commit, which did not abort on its pathspec" \
  '[[ "$(git -C "$VENDOR_WT" log -1 --format=%s)" == "$VENDOR_SLUG: start" ]] && git -C "$VENDOR_WT" show --name-only --format= HEAD | grep >/dev/null -x "agentTooling/self/features/$VENDOR_SLUG/routing.json"'
check "S6f. the start named the prefixed record in its output" \
  'grep -q "agentTooling/self/features/$VENDOR_SLUG/routing.json" <<<"$vendor_out"'
check "S6g. the worktree is clean and the consumer's primary untouched" \
  '[[ -z "$(git -C "$VENDOR_WT" status --porcelain)" && -z "$(git -C "$VENDOR" status --porcelain)" ]]'
# The consuming repo's hook is wired at ITS root. The vendored copy ships the tracked
# policy (loaded only by a session launched inside agentTooling/, where every path it
# names exists); the start leaves it as shipped and generates nothing beside it.
check "S6h. the start wrote no nested agentTooling/$LOCAL_SETTINGS_REL into the consumer" \
  '[[ ! -e "$VENDOR_AT/$LOCAL_SETTINGS_REL" && ! -e "$VENDOR_WT/agentTooling/$LOCAL_SETTINGS_REL" ]]'
check "S6i. ... and the shipped agentTooling/$SETTINGS_REL is as shipped: the generator's bytes" \
  'cmp -s "$VENDOR_AT/$SETTINGS_REL" "$EXPECTED_SETTINGS_DIR/$SETTINGS_REL" && cmp -s "$VENDOR_WT/agentTooling/$SETTINGS_REL" "$EXPECTED_SETTINGS_DIR/$SETTINGS_REL"'
vendor_wt_out="$(HOME="$FAKE_HOME" "$VENDOR_WT/agentTooling/feature-start.sh" --self vendored-other --no-gate 2>&1)"; rc=$?
check "S6j. the vendored copy inside a worktree refuses, naming the primary's agentTooling/feature-start.sh (got $rc)" \
  '[[ $rc -ne 0 ]] && grep -qF "it is $VENDOR_AT/feature-start.sh" <<<"$vendor_wt_out"'

# ── T1. a stub brief cannot run ───────────────────────────────────────────────
rm -f "$CLAUDE_CALLED_OUT"
review "$WT" "$SLUG" >/dev/null; rc=$?
check "T1a. run-review.sh over a @@TODO@@ brief exits non-zero (got $rc)" '[[ $rc -ne 0 ]]'
check "T1b. the brief is filed to failed/" '[[ -f "$FD/review/failed/01-review-opus.md" ]]'
check "T1c. its progress log names the marker" 'grep -q "@@TODO@@" "$FD/review/failed/01-review-opus.progress.md" 2>/dev/null'
check "T1c2. ... the exact file it was queued as and where it is now, and the three things a brief holds" \
  'grep -qF "self/features/$SLUG/review/incomplete/01-review-opus.md" "$FD/review/failed/01-review-opus.progress.md" && grep -qF "self/features/$SLUG/review/failed/01-review-opus.md" "$FD/review/failed/01-review-opus.progress.md" && grep -qF "what the feature was supposed to do, the diff to read, and the contracts to hold it to" "$FD/review/failed/01-review-opus.progress.md"'
check "T1d. claude was never called" '[[ ! -e "$CLAUDE_CALLED_OUT" ]]'
check "T1e. no PR hook ran" '! grep -q "pr create" "$GH_LOG"'
# A real brief replaces the stub, queued for T2, and the refused pass's own stamps are
# committed with it: the capture below commits cost records and nothing else, so it needs
# the build's work committed first, exactly as a real one-shot leaves it.
rm -f "$FD/review/failed/01-review-opus".*
printf '# 01 — review\n\nA real brief. Hold the diff to the manifest.\n' > "$FD/review/incomplete/01-review-opus.md"
git -C "$WT" add -A
git -C "$WT" commit -q -m "$SLUG: review brief"

# ── C1. the capture runs on the branch, and pushes the branch ─────────────────
# The session launched in the worktree, on branch S — claimed by branch — and, in the
# primary on main, a coordinator with three delegates: one briefed for S and pinned by
# nobody, which the capture claims itself (self/features/delegate-cost-claims); one briefed
# for S-two; and one whose brief opens naming S and names S-two further down — ambiguous,
# so the capture leaves it and warns. And the router's own transcript: the session that
# ran S's start, which the capture's routing refresh re-derives the record from.
SESSION_W="wwwwwwww-0000-0000-0000-000000000002"
SESSION_M="mmmmmmmm-0000-0000-0000-000000000003"
AGENT_D="d1111111111111111"
AGENT_E="e1111111111111111"
AGENT_F="f1111111111111111"
WP="$(project_dir "$WT")"; MP="$(project_dir "$AT")"; EP="$(project_dir "/elsewhere/repo")"
mkdir -p "$WP" "$MP/$SESSION_M/subagents" "$EP"
T_C1="$(now_z)"
session_line "$SESSION_W" "$WT" "$SLUG" "msg-w" "$MODEL" "$T_C1" 100 5000 0 0 0 > "$WP/$SESSION_W.jsonl"
session_line "$SESSION_M" "$AT" "main" "msg-m" "$MODEL" "$T_C1" 100 1000 0 0 0 > "$MP/$SESSION_M.jsonl"
{
  subagent_prompt_line "$SESSION_M" "$AGENT_D" "$AT" "main" "$T_C1" "feature: agentTooling/$SLUG\\nbuild it"
  subagent_line "$SESSION_M" "$AGENT_D" "$AT" "main" "msg-d" "$MODEL" "$T_C1" 100 2000 0 0 0
} > "$MP/$SESSION_M/subagents/agent-$AGENT_D.jsonl"
{
  subagent_prompt_line "$SESSION_M" "$AGENT_E" "$AT" "main" "$T_C1" "feature: agentTooling/$SLUG-two\\nbuild the other one"
  subagent_line "$SESSION_M" "$AGENT_E" "$AT" "main" "msg-e" "$MODEL" "$T_C1" 100 2000 0 0 0
} > "$MP/$SESSION_M/subagents/agent-$AGENT_E.jsonl"
{
  subagent_prompt_line "$SESSION_M" "$AGENT_F" "$AT" "main" "$T_C1" "feature: agentTooling/$SLUG\\nthen\\nfeature: agentTooling/$SLUG-two\\nbuild both"
  subagent_line "$SESSION_M" "$AGENT_F" "$AT" "main" "msg-f" "$MODEL" "$T_C1" 100 2000 0 0 0
} > "$MP/$SESSION_M/subagents/agent-$AGENT_F.jsonl"
bash_tool_line "$PIN" "$AT" "main" "msg-router" "$MODEL" "$T_C1" "./feature-start.sh --self $SLUG" 100 200 \
  > "$MP/$PIN.jsonl"
echo "the build" > "$WT/work.txt"
git -C "$WT" add -A
git -C "$WT" commit -q -m "$SLUG: the build"
origin_main_before="$(git -C "$ORIGIN" rev-parse refs/heads/main)"
out="$(capture "$WT" "$SLUG")"; rc=$?
PJ="$FD/planning.json"
check "C1a. feature-capture.sh from the worktree exits 0 (got $rc)" '[[ $rc -eq 0 ]]'
check "C1b. it commits 'S: cost records' on the branch, over the build" \
  '[[ "$(git -C "$WT" log -1 --format=%s)" == "$SLUG: cost records" && "$(git -C "$WT" log -1 --skip=1 --format=%s)" == "$SLUG: the build" ]]'
check "C1c. the branch is pushed: the remote's S is the worktree's HEAD" \
  '[[ "$(git -C "$ORIGIN" rev-parse "refs/heads/$SLUG" 2>/dev/null)" == "$(git -C "$WT" rev-parse HEAD)" ]]'
check "C1d. the remote's S carries planning.json, report.md, report.json and timing.jsonl" \
  'remote_has "$SLUG" planning.json report.md report.json timing.jsonl'
check "C1e. ... and the manifest with to stamped from evidence, one second past the session" \
  '[[ "$(remote_fence "$SLUG" "d[\"session_window\"][\"to\"]")" == "$(bound_after "$T_C1")" ]]'
check "C1f. the remote's main is unchanged" '[[ "$(git -C "$ORIGIN" rev-parse refs/heads/main)" == "$origin_main_before" ]]'
check "C1g. the worktree is clean and still present" '[[ -d "$WT" && -z "$(git -C "$WT" status --porcelain)" ]]'
check "C1h. the session launched in the worktree is claimed by branch, cwd recorded" \
  '[[ "$(pj "$PJ" "[(s[\"selected_by\"], s[\"cwd\"]) for s in d[\"sessions\"] if s[\"session_id\"]==\"$SESSION_W\"]")" == "[('"'"'branch'"'"', '"'"'$WT'"'"')]" ]]'
check "C1i. the unclaimed delegate briefed for S is auto-claimed: the capture says so, claims it as pinned, and warns about it no more" \
  'grep -q "auto-claim pinned delegate $AGENT_D" <<<"$out" && [[ "$(pj "$PJ" "[a[\"selected_by\"] for a in d[\"subagents\"] if a[\"agent_id\"]==\"$AGENT_D\"]")" == "['"'"'pinned'"'"']" ]] && ! grep "$AGENT_D" <<<"$out" | grep >/dev/null "warn"'
check "C1i1. ... and its pin, written by manifest.py, rides the cost commit to the remote's S" \
  '[[ "$(remote_fence "$SLUG" "d[\"subagents\"]")" == "['"'"'$AGENT_D'"'"']" ]]'
check "C1i2. the ambiguous one is left, said so, and is the warning naming manifest.py pin-subagent with its id, not a hand edit" \
  'grep "$AGENT_F" <<<"$out" | grep >/dev/null "ambiguous" && grep "$AGENT_F" <<<"$out" | grep "warn" | grep >/dev/null "manifest.py --self $SLUG pin-subagent $AGENT_F" && grep -q "\"subagents\"" <<<"$out"'
# The warning is this FEATURE's: only a delegate whose brief names S is a pin S's manifest
# is missing. The sibling briefed for S-two is somebody else's pin and is never warned
# about here — it is named once, in the corpus-wide residue below (C3c2), where it is one
# of the delegates nobody has claimed yet.
check "C1j. ... and the one briefed for S-two is never warned about" \
  '! grep "$AGENT_E" <<<"$out" | grep >/dev/null "warn"'
check "C1k. the router's routing record was refreshed from its transcript and rides the commit" \
  'git -C "$WT" show --name-only --format= HEAD | grep >/dev/null -x "self/features/$SLUG/routing.json" && [[ "$(pj "$S1_RECORD" "d[\"cost_usd\"] is not None")" == "True" ]]'

# ── C3. the residue the retired sweep used to print ───────────────────────────
# The corpus-wide leftovers, printed by the capture after its own report and before its
# commit (design §3.5): the rate table's date, and every session and delegate no feature
# claims. Informational — an unclaimed session is a question for a human, never a reason
# to fail a capture that did its own job. Read from the residue section alone, since the
# commit below it names the router's record by path.
residue_of() { awk '/^=== residue ===/{f=1} /^=== commit ===/{f=0} f' <<<"$1"; }
residue="$(residue_of "$out")"
check "C3a. the capture prints a residue section with the rate table's date" \
  '[[ -n "$residue" ]] && grep -q "rates  *verified " <<<"$residue"'
check "C3a2. ... and the LiteLLM check's result as news, naming a model that would change" \
  'grep -q "rates .*claude-opus-5-5" <<<"$residue" && grep -q "WARN .*refresh_rates.py" <<<"$residue"'
check "C3a3. ... and exactly one tiers line, in one of the two wordings refresh_rates.py --tiers ends on" \
  '[[ "$(grep -c "^  tiers " <<<"$residue")" -eq 1 ]] && grep -qE "^  tiers +(no model in the corpus carries a tiered rate|[0-9]+ model\(s\) carry an above-[0-9k/]+ tier: .* — tiered pricing is unbuilt, see self/BACKLOG\.md)$" <<<"$residue"'
check "C3b. ... an unclaimed listing naming the main session no feature claims" \
  'grep -q "$SESSION_M" <<<"$residue"'
check "C3c. ... and the delegates nobody claimed" 'grep -q "$AGENT_F" <<<"$residue" && ! grep -q "$AGENT_D" <<<"$residue"'
check "C3c2. ... including one briefed for another feature entirely — the residue is the corpus's, not this feature's" \
  'grep -q "$AGENT_E" <<<"$residue"'
check "C3d. ... while the router that started S is not listed as unclaimed — routing is its own category" \
  '! grep -q "$PIN" <<<"$residue"'
check "C3e. ... printed after what planning.json claims and before the commit" \
  '[[ "$(grep -n "=== what planning.json claims ===" <<<"$out" | head -1 | cut -d: -f1)" -lt "$(grep -n "=== residue ===" <<<"$out" | head -1 | cut -d: -f1)" ]] && [[ "$(grep -n "=== residue ===" <<<"$out" | head -1 | cut -d: -f1)" -lt "$(grep -n "=== commit ===" <<<"$out" | head -1 | cut -d: -f1)" ]]'
check "C3f. ... and an unclaimed session did not fail the capture" '[[ $rc -eq 0 ]]'

# ── C2. a second capture replaces the first ───────────────────────────────────
# More work on the branch: the session carries on an hour later. Before the merge the
# bound is provisional, so the second capture moves it LATER and rewrites the record —
# no frozen-record refusal, no "already captured" skip.
T_C2="$(shift_z "$T_C1" 3600)"
session_line "$SESSION_W" "$WT" "$SLUG" "msg-w2" "$MODEL" "$T_C2" 100 3000 0 0 0 >> "$WP/$SESSION_W.jsonl"
# And the remedy C1i2 named is taken: the ambiguous delegate is pinned with the command
# (self/features/manifest-pin-subagent), from the worktree's own copy — a human's word,
# which the brief alone could not be. The manifest is a cost record, so the dirty README
# passes the capture's stray check and rides its commit.
outpin="$(HOME="$FAKE_HOME" python3 -B "$WT/analysis/manifest.py" --self "$SLUG" pin-subagent "$AGENT_F" 2>&1)"; rcpin=$?
out="$(capture "$WT" "$SLUG")"; rc=$?
check "C2a. a second capture exits 0 (got $rc)" '[[ $rc -eq 0 ]]'
check "C2b. ... moving to later, onto the new last instant" \
  '[[ "$(fence "$FD/README.md" "d[\"session_window\"][\"to\"]")" == "$(bound_after "$T_C2")" ]]'
check "C2c. ... rewriting planning.json in a second cost commit" \
  '[[ "$(git -C "$WT" log -1 --format=%s)" == "$SLUG: cost records" ]] && ! git -C "$WT" diff --quiet HEAD~1 HEAD -- "self/features/$SLUG/planning.json"'
check "C2d. ... with no refusal and no already-captured skip" '! grep -qi "already captured\|refus" <<<"$out"'
check "C2e. ... and the branch pushed again" \
  '[[ "$(git -C "$ORIGIN" rev-parse "refs/heads/$SLUG" 2>/dev/null)" == "$(git -C "$WT" rev-parse HEAD)" && -z "$(git -C "$WT" status --porcelain)" ]]'
check "C2f. manifest.py pin-subagent pinned the warned-about delegate (got $rcpin: $outpin)" \
  '[[ $rcpin -eq 0 && "$outpin" == "subagents = [\"$AGENT_D\", \"$AGENT_F\"]" ]]'
check "C2g. ... and the capture claims it as pinned, under the coordinator on main" \
  '[[ "$(pj "$PJ" "[(a[\"agent_id\"], a[\"selected_by\"], a[\"parent_session_id\"]) for a in d[\"subagents\"] if a[\"agent_id\"]==\"$AGENT_F\"]")" == "[('"'"'$AGENT_F'"'"', '"'"'pinned'"'"', '"'"'$SESSION_M'"'"')]" ]]'
check "C2h. ... so it is no longer warned about" '! grep "$AGENT_F" <<<"$out" | grep >/dev/null "warn"'
check "C2i. ... and the pin rode the cost commit to the remote's S" \
  '[[ "$(remote_fence "$SLUG" "d[\"subagents\"]")" == "['"'"'$AGENT_D'"'"', '"'"'$AGENT_F'"'"']" ]]'

# ── N1. no routing record, no routing talk ────────────────────────────────────
NWT="$(wt_path lifecycle-noenv)"
mkdir -p "$(project_dir "$NWT")"
session_line "nnnnnnnn-0000-0000-0000-000000000009" "$NWT" "lifecycle-noenv" "msg-n" "$MODEL" "$(now_z)" 100 500 0 0 0 \
  > "$(project_dir "$NWT")/nnnnnnnn-0000-0000-0000-000000000009.jsonl"
out="$(capture "$NWT" lifecycle-noenv)"; rc=$?
check "N1a. a feature no routing record names captures (got $rc)" '[[ $rc -eq 0 ]]'
check "N1b. ... and says nothing about routing" '! grep -qi "routing" <<<"$out"'

# ── V1. a clean review records its verdict and stops there ───────────────────
# The review pass is a runner again (design §3): it commits its own output as
# `S: review round N`, stamps the verdict and the head it judged onto plan_end, and opens
# no PR and runs no capture. The close is what does those, and the pass names it.
rm -f "$CLAUDE_CALLED_OUT"; : > "$GH_LOG"
echo "a review-pass fix" > "$WT/fixed-by-review.txt"
before="$(branches)"
V1_STEM="01-review-opus"
origin_before="$(git -C "$ORIGIN" rev-parse "refs/heads/$SLUG")"
out="$(review "$WT" "$SLUG")"; rc=$?
check "V1a. a real brief runs clean (got $rc)" '[[ $rc -eq 0 && -e "$CLAUDE_CALLED_OUT" ]]'
check "V1b. no branch was created — S is the head" '[[ "$(branches)" == "$before" ]] && ! git -C "$AT" show-ref --quiet "refs/heads/review/$SLUG"'
check "V1c. the pass is committed as 'S: review round 1', carrying the pass's own fix" \
  '[[ "$(git -C "$WT" log -1 --skip=1 --format=%s)" == "$SLUG: review round 1" ]] && git -C "$WT" show --name-only --format= HEAD~1 | grep >/dev/null -x "fixed-by-review.txt"'
check "V1d. plan_end carries verdict=clean and head=the pass commit (got $(plan_end_field "$FD" "$V1_STEM" verdict) $(plan_end_field "$FD" "$V1_STEM" head))" \
  '[[ "$(plan_end_field "$FD" "$V1_STEM" verdict)" == "clean" && "$(plan_end_field "$FD" "$V1_STEM" head)" == "$(git -C "$WT" rev-parse HEAD~1)" ]]'
check "V1e. ... and round 1 (got $(plan_end_field "$FD" "$V1_STEM" round))" \
  '[[ "$(plan_end_field "$FD" "$V1_STEM" round)" == "1" ]]'
check "V1f. no PR was opened, nothing was pushed and no cost commit followed" \
  '! grep -q "pr create" "$GH_LOG" && [[ "$(git -C "$ORIGIN" rev-parse "refs/heads/$SLUG")" == "$origin_before" && "$(git -C "$WT" log -1 --format=%s)" == "$SLUG: review stamps" ]]'
check "V1g. the output names the close as the next step, and no PR" \
  'grep -q "feature-close.sh --self $SLUG" <<<"$out" && ! grep -q "opening PR" <<<"$out"'
check "V1h. the round ends on a clean tree (got: $(dirty_names "$WT" | tr "\n" " "))" \
  '[[ -z "$(dirty_names "$WT")" ]]'
check "V1i. ... its stamps committed as 'S: review stamps', touching timing.jsonl alone" \
  '[[ "$(git -C "$WT" log -1 --format=%s)" == "$SLUG: review stamps" && "$(git -C "$WT" show --name-only --format= HEAD)" == "self/features/$SLUG/timing.jsonl" ]]'
TAIL="$(python3 -c "
import json, sys
events = [json.loads(line) for line in open(sys.argv[1]) if line.strip()]
last = max(i for i, e in enumerate(events) if e['event'] == 'pass_start')
tail = [e['event'] for e in events[last:]]
print(' '.join(tail[-2:]), tail.count('pass_end'), tail.count('plan_end'))
" "$FD/timing.jsonl" 2>/dev/null)"
check "V1i. the pass ends plan_end then exactly one pass_end, and one plan_end for the plan (got: $TAIL)" \
  '[[ "$TAIL" == "plan_end pass_end 1 1" ]]'

# ── T3. a mid-line marker runs, and the close's failing capture is advisory ───
# A brief that merely MENTIONS the marker — "replace `@@TODO@@` before the pass" — is not a
# stub: the refusal is anchored to a line that begins with it. This feature has no session
# to capture, so the capture the CLOSE runs refuses — reported, with the command to
# re-run, the PR left open, and the merge never requested, since the whole point of the
# ordering is that nothing asks the forge to merge before the records are pushed.
HWT="$(wt_path lifecycle-hand)"
HSTEM="$(fence "$HWT/self/features/lifecycle-hand/README.md" "d[\"plans\"][0]")"
# The coordinator EXTENDS the brief the hand start wrote (S3d2) rather than replacing it:
# that brief, as written, must run with no refusal (self/features/hand-start-friction).
printf '\n- The start script leaves a stub carrying `@@TODO@@` for a planned build; hold the diff to the manifest.\n' \
  >> "$HWT/self/features/lifecycle-hand/review/incomplete/$HSTEM.md"
git -C "$HWT" add -A
git -C "$HWT" commit -q -m "lifecycle-hand: review brief"
rm -f "$CLAUDE_CALLED_OUT"; : > "$GH_LOG"
out="$(review "$HWT" lifecycle-hand)"; rc=$?
check "T3a. the hand start's own brief, extended with a line that mentions the marker mid-line, is not a stub: it runs, and the pass exits 0 (got $rc)" '[[ $rc -eq 0 && -e "$CLAUDE_CALLED_OUT" ]]'
# UB (self/features/delegate-cost-claims): nothing claims this feature's build, while C1's
# coordinator — an unclaimed session in the primary, on main — started inside its window.
# Closed as it stands, the build would be recorded at $0, so the close stops BEFORE its PR,
# naming that session with the exact pin-session command, writing nothing. The exit code
# capture_planning.py --claim-check stops with is CLAIM_CHECK_UNCLAIMED_EXIT there and
# CLAIM_CHECK_UNCLAIMED_RC in feature-close.sh; UBa2 holds the two in step.
ub_head_before="$(git -C "$HWT" rev-parse HEAD)"
ub_status_before="$(git -C "$HWT" status --porcelain --untracked-files=all)"
: > "$GH_LOG"
outub="$(close "$HWT" lifecycle-hand)"; rcub=$?
check "UBa. the close of a feature whose build nothing claims, with an unclaimed session met in its window, refuses (got $rcub)" \
  '[[ $rcub -ne 0 ]] && grep -q "no session and no delegate is claimed" <<<"$outub"'
check "UBa2. ... the stop is the claim check's own exit code, the same number in both scripts" \
  '[[ "$(sed -n "s/^CLAIM_CHECK_UNCLAIMED_RC=//p" "$HWT/feature-close.sh")" == "$(sed -n "s/^CLAIM_CHECK_UNCLAIMED_EXIT = //p" "$HWT/analysis/capture_planning.py")" ]]'
check "UBb. ... naming the session it met with the exact pin-session command" \
  'grep -qF "manifest.py --self lifecycle-hand pin-session $SESSION_M" <<<"$outub"'
check "UBc. ... and the flag that lets it through" 'grep -q -- "--allow-unclaimed" <<<"$outub"'
check "UBd. ... before any PR call, with nothing written or committed" \
  '[[ ! -s "$GH_LOG" && "$(git -C "$HWT" rev-parse HEAD)" == "$ub_head_before" && "$(git -C "$HWT" status --porcelain --untracked-files=all)" == "$ub_status_before" ]]'
UB_REASON="T3 fixture: this hand build ran in no session"
outh="$(PR_AUTO_MERGE=1 close "$HWT" lifecycle-hand --allow-unclaimed "$UB_REASON")"; rch=$?
check "UBe. --allow-unclaimed lets the close through, saying so, and records the reason in the manifest's fence" \
  'grep -q "allow     --allow-unclaimed" <<<"$outh" && [[ "$(fence "$HWT/self/features/lifecycle-hand/README.md" "d[\"allow_unclaimed\"]")" == "$UB_REASON" ]]'
check "T3b. the close over a feature with nothing to capture exits non-zero (got $rch)" '[[ $rch -ne 0 ]]'
check "T3c. ... reporting the capture's failure with the exact re-run command" \
  'grep -q "feature-capture.sh --self lifecycle-hand" <<<"$outh"'
check "T3d. ... having opened the PR all the same, and never asked for the merge" \
  'grep -q "pr create" "$GH_LOG" && ! grep -qE "$AUTO_MERGE_CALL_RE" "$GH_LOG"'
check "T3e. ... and the capture rolled its stamp back: to is still null" \
  '[[ "$(fence "$HWT/self/features/lifecycle-hand/README.md" "d[\"session_window\"][\"to\"]")" == "None" ]]'

# ── T4. where pr.sh opens nothing, the close still captures ───────────────────
# The review pass touches no forge at all now, and the close's pr.sh is the one thing that
# might not reach one. Until template-version 5 the shape was a CLI present but not logged
# in, where pr.sh probed `gh auth status`, printed `skip` and returned 0 — and the close
# stamped `pr_opened rc=0` with no url, a success on the record (design 2026-10-05 §5). The
# probe is gone: the forge is asked, and a refusal (GH_API_RC, a stubbed REST failure) is a
# non-zero exit the stamp carries. The close carries on all the same: the record is the
# feature's, not the PR's, and the capture must still find a tree holding nothing but cost
# records, which is why the runner commits its own pass and the close commits the stamps
# that followed it.
start_unrouted lifecycle-nogh --no-gate >/dev/null
GWT="$(wt_path lifecycle-nogh)"
GFD="$GWT/self/features/lifecycle-nogh"
GSTEM="$(fence "$GFD/README.md" "d[\"plans\"][0]")"
review_ready lifecycle-nogh "gggggggg-0000-0000-0000-000000000004"
echo "a review-pass fix nobody committed" > "$GWT/fixed-by-review.txt"
: > "$GH_LOG"; rm -f "$CLAUDE_CALLED_OUT"
out="$(review "$GWT" lifecycle-nogh)"; rc=$?
check "T4a. the review pass exits 0 and made no forge call of its own (got $rc)" \
  '[[ $rc -eq 0 && -e "$CLAUDE_CALLED_OUT" ]] && [[ ! -s "$GH_LOG" ]]'
check "T4b. the runner committed the pass itself, as round 1" \
  '[[ "$(git -C "$GWT" log -1 --skip=1 --format=%s)" == "lifecycle-nogh: review round 1" ]] && git -C "$GWT" show --name-only --format= HEAD~1 | grep >/dev/null -x "fixed-by-review.txt"'
: > "$GH_ARGV_LOG"
outg="$(GH_API_RC=1 close "$GWT" lifecycle-nogh)"; rcg=$?
check "T4c. the close over a forge that refused exits 0 (got $rcg)" '[[ $rcg -eq 0 ]]'
check "T4d. pr.sh failed non-zero, said so through the close, and opened nothing" \
  'grep -q "pr.sh exited [1-9]" <<<"$outg" && ! grep -q "pr create" "$GH_LOG"'
check "T4g. pr_opened carries that non-zero rc and no url (got rc '$(last_event_field "$GFD" pr_opened rc)' url '$(last_event_field "$GFD" pr_opened url)')" \
  '[[ "$(last_event_field "$GFD" pr_opened rc)" =~ ^[1-9][0-9]*$ && -z "$(last_event_field "$GFD" pr_opened url)" ]]'
check "T4h. ... and nothing on the way probed gh auth status or called gh pr" \
  '[[ -s "$GH_ARGV_LOG" ]] && ! grep -qE "$FORBIDDEN_FORGE_CALL_RE" "$GH_ARGV_LOG"'
check "T4e. ... and the capture still committed the records over the pass" \
  '[[ "$(git -C "$GWT" log -1 --format=%s)" == "lifecycle-nogh: cost records" && -f "$GFD/planning.json" ]]'
check "T4f. ... leaving the worktree clean, with no capture refusal printed" \
  '[[ -z "$(git -C "$GWT" status --porcelain)" ]] && ! grep -q "capture exited" <<<"$outg"'

# ── P1. pr.sh on its own ──────────────────────────────────────────────────────
: > "$GH_LOG"
BWT="$(wt_path lifecycle-based)"
# An empty BWT (a start that failed) must never run pr.sh in the real checkout: `cd ""` is a
# no-op, and pr.sh would commit and push the tree the gate runs in
(
  [[ -n "$BWT" ]] && cd "$BWT" || exit 1
  echo x > dirty.txt
  FEATURE_BASE=other ./self/pr.sh lifecycle-based >/dev/null 2>&1
); rc=$?
check "P1a. FEATURE_BASE names the PR base (got $rc)" '[[ $rc -eq 0 ]] && grep -q -- "pr create --base other --head lifecycle-based" "$GH_LOG"'
check "P2a. PR_AUTO_MERGE unset: no gh pr merge call" '! grep -qE "$AUTO_MERGE_CALL_RE" "$GH_LOG"'
: > "$GH_LOG"
head_before="$(git -C "$AT" rev-parse HEAD)"
(
  cd "$AT"
  echo y > dirty-main.txt
  ./self/pr.sh nothing >/dev/null 2>&1
); rc=$?
check "P1b. on the base branch pr.sh refuses (got $rc)" '[[ $rc -ne 0 ]]'
check "P1c. ... committing nothing and opening nothing" '[[ "$(git -C "$AT" rev-parse HEAD)" == "$head_before" ]] && ! grep -q "pr create" "$GH_LOG"'
rm -f "$AT/dirty-main.txt"
check "P1d. templates/plans/pr.sh and self/pr.sh carry the same logic" 'diff -q <(sed -n "/REPO-SPECIFIC/,\$p" "$HERE/templates/plans/pr.sh") <(sed -n "/REPO-SPECIFIC/,\$p" "$HERE/self/pr.sh") >/dev/null'
check "P1e. neither copy creates a branch" '! grep -q "checkout -b" "$HERE/templates/plans/pr.sh" && ! grep -q "checkout -b" "$HERE/self/pr.sh"'
# No forge adapter where FORGE_SCRIPT points: pr.sh fails before it commits or pushes.
head_before="$(git -C "$BWT" rev-parse HEAD)"
: > "$GH_ARGV_LOG"
(
  [[ -n "$BWT" ]] && cd "$BWT" || exit 1
  echo w > dirty-noforge.txt
  FORGE_SCRIPT="$TMP/no-such-forge.sh" FEATURE_BASE=other ./self/pr.sh lifecycle-based >/dev/null 2>&1
); rc=$?
check "P1f. with no forge adapter pr.sh exits non-zero (got $rc)" '[[ $rc -ne 0 ]]'
check "P1g. ... having committed nothing and asked the forge nothing" \
  '[[ "$(git -C "$BWT" rev-parse HEAD)" == "$head_before" && ! -s "$GH_ARGV_LOG" ]] && git -C "$BWT" status --porcelain | grep >/dev/null "dirty-noforge.txt"'
rm -f "$BWT/dirty-noforge.txt"

# ── P2. PR_AUTO_MERGE lives behind --merge-request, and only there ────────────
# The merge is asked for by the CLOSE, after the capture has pushed — never by the step
# that opens the PR (design §5 step 4, template-version 4). So the open path makes no
# merge call whatever the environment says, and `--merge-request` is the second entry
# point that makes it.
: > "$GH_LOG"
(
  [[ -n "$BWT" ]] && cd "$BWT" || exit 1
  echo z >> dirty.txt
  FEATURE_BASE=other PR_AUTO_MERGE=1 "$PR_TEMPLATE" lifecycle-based >/dev/null 2>&1
); rc=$?
check "P2b. the OPEN path with PR_AUTO_MERGE=1 reaches the forge and asks for no merge (got rc $rc)" \
  '[[ $rc -eq 0 && -s "$GH_LOG" ]] && ! grep -qE "$AUTO_MERGE_CALL_RE" "$GH_LOG"'
: > "$GH_LOG"
(
  [[ -n "$BWT" ]] && cd "$BWT" || exit 1
  FEATURE_BASE=other PR_AUTO_MERGE=1 "$PR_TEMPLATE" --merge-request lifecycle-based >/dev/null 2>&1
); rc=$?
check "P2b2. --merge-request with PR_AUTO_MERGE=1 makes exactly one gh pr merge --auto call (got rc $rc, $(grep -cE "$AUTO_MERGE_CALL_RE" "$GH_LOG") calls)" \
  '[[ $rc -eq 0 && "$(grep -cE "$AUTO_MERGE_CALL_RE" "$GH_LOG")" == "1" ]]'
# A merge commit, never a squash: feature-start.sh's prune and feature-capture.sh's
# post-merge path both decide "merged" by ancestry, which a squash merge never gives —
# so a squash here would strand every auto-merged feature's worktree and refuse its
# repair capture. The flag is one word in an array and nothing else asserts it.
check "P2b3. ... asking for a merge commit, never a squash" \
  'grep -qE "^pr merge .*--merge( |$)" "$GH_LOG" && ! grep -q -- "--squash" "$GH_LOG"'
check "P2b4. ... and it opened no PR of its own — the merge request is all it does" \
  '! grep -q "pr create" "$GH_LOG"'
: > "$GH_LOG"
outm="$(
  [[ -n "$BWT" ]] && cd "$BWT" || exit 1
  FEATURE_BASE=other "$PR_TEMPLATE" --merge-request lifecycle-based 2>&1
)"; rc=$?
check "P2c. --merge-request with PR_AUTO_MERGE unset exits 0, saying nothing was requested (got $rc)" \
  '[[ $rc -eq 0 ]] && grep -qi "no merge requested" <<<"$outm" && ! grep -qE "$AUTO_MERGE_CALL_RE" "$GH_LOG"'
: > "$GH_LOG"
(
  [[ -n "$BWT" ]] && cd "$BWT" || exit 1
  FEATURE_BASE=other PR_AUTO_MERGE=1 ./self/pr.sh --merge-request lifecycle-based >/dev/null 2>&1
)
check "P2d. self/pr.sh never calls it, even with PR_AUTO_MERGE=1" '! grep -qE "$AUTO_MERGE_CALL_RE" "$GH_LOG"'
check "P2e. both copies carry template-version 9 — the body composed through an isolated conformance.py and refreshed through forge.sh pr-edit, at or past the 4 the close's merge request needs" \
  '[[ "$(sed -n "s/^# template-version:[[:space:]]*\([0-9][0-9]*\).*/\1/p" "$HERE/templates/plans/pr.sh" | head -1)" == "9" ]] && [[ "$(sed -n "s/^# template-version:[[:space:]]*\([0-9][0-9]*\).*/\1/p" "$HERE/self/pr.sh" | head -1)" == "9" ]]'

# ── P3. the merge request goes through forge.sh, which asks per profile ──────
# (self/DESIGN-2026-10-05-cloud-execution.md §5.) Local: P2b2 above is `gh pr merge
# <url> --auto --merge`, the url found by pr-find. Cloud: the proxy's REST route, PUT
# …/pulls/<n>/ccr/auto_merge with merge_method=merge, and no GraphQL `gh pr` or `gh auth
# status` anywhere on the way.
: > "$GH_LOG"; : > "$GH_ARGV_LOG"
(
  [[ -n "$BWT" ]] && cd "$BWT" || exit 1
  FEATURE_BASE=other PR_AUTO_MERGE=1 AGENTTOOLING_PROFILE=cloud "$PR_TEMPLATE" --merge-request lifecycle-based >/dev/null 2>&1
); rc=$?
check "P3a. under cloud, --merge-request with PR_AUTO_MERGE=1 exits 0 (got $rc)" '[[ $rc -eq 0 ]]'
check "P3b. ... asking exactly once, PUT repos/$FORGE_REPO_PATH/pulls/1/ccr/auto_merge with merge_method=merge" \
  '[[ "$(grep -c "^ccr auto_merge" "$GH_LOG")" == 1 ]] && grep -qxF "ccr auto_merge repos/$FORGE_REPO_PATH/pulls/1/ccr/auto_merge merge_method=merge" "$GH_LOG"'
check "P3c. ... and calling no gh pr, no gh auth status, no squash" \
  '[[ -s "$GH_ARGV_LOG" ]] && ! grep -qE "$FORBIDDEN_FORGE_CALL_RE" "$GH_ARGV_LOG" && ! grep -q "squash" "$GH_ARGV_LOG"'
P3_LOCAL_URL_CALL_RE='^pr merge https://example\.invalid/pr/1 --auto --merge --delete-branch$'
: > "$GH_LOG"
(
  [[ -n "$BWT" ]] && cd "$BWT" || exit 1
  FEATURE_BASE=other PR_AUTO_MERGE=1 "$PR_TEMPLATE" --merge-request lifecycle-based >/dev/null 2>&1
)
check "P3d. under local the same request names the PR pr-find found: gh pr merge <url> --auto --merge --delete-branch" \
  'grep -qE "$P3_LOCAL_URL_CALL_RE" "$GH_LOG"'
: > "$GH_LOG"
outp3="$(
  [[ -n "$BWT" ]] && cd "$BWT" || exit 1
  FEATURE_BASE=other PR_AUTO_MERGE=1 GH_API_RC=1 "$PR_TEMPLATE" --merge-request nothing-open 2>&1
)"; rc=$?
check "P3e. a forge that cannot find the PR leaves the merge to a human: exit 0, a warning, no merge call (got $rc)" \
  '[[ $rc -eq 0 ]] && grep -q "warn" <<<"$outp3" && ! grep -qE "$AUTO_MERGE_CALL_RE" "$GH_LOG"'
rm -f "$BWT/dirty.txt"
if [[ -n "$BWT" ]]; then   # `git -C ""` is the cwd: never the real checkout
  git -C "$BWT" add -A
  git -C "$BWT" commit -q -m "lifecycle-based: the pr.sh runs' leftovers" 2>/dev/null
fi

# ── X1. the close refuses every tree no clean review judged ───────────────────
# The four refusals of design §5 step 1, each naming what to do. The shim is gone: this
# is the real script, and it is the only way out of a feature.
refs_before="$(origin_refs)"
: > "$GH_LOG"
outx="$(close "$AT" "$SLUG")"; rcx=$?
check "X1a. from the primary, not on the feature's branch, the close refuses (got $rcx)" \
  '[[ $rcx -ne 0 ]] && grep -q "$SLUG" <<<"$outx"'
check "X1b. ... changing nothing and opening nothing" \
  '[[ -z "$(git -C "$AT" status --porcelain)" && "$(origin_refs)" == "$refs_before" ]] && ! grep -q "pr create" "$GH_LOG"'
outx="$(close "$(wt_path lifecycle-nopin)" lifecycle-nopin)"; rcx=$?
check "X1c. a feature with no completed review is refused, naming run-review.sh (got $rcx)" \
  '[[ $rcx -ne 0 ]] && grep -q "run-review.sh" <<<"$outx"'
# The tree being closed must be the tree the review judged: a fix after the review is a
# new round, not a footnote on the old one.
echo "a fix that landed after the review" > "$WT/late-fix.txt"
git -C "$WT" add -A
git -C "$WT" commit -q -m "$SLUG: a fix nobody reviewed"
fixed_sha="$(git -C "$WT" rev-parse --short HEAD)"
: > "$GH_LOG"
outx="$(close "$WT" "$SLUG")"; rcx=$?
check "X1d. a commit with a non-harness subject after the judged head is refused, naming its sha (got $rcx)" \
  '[[ $rcx -ne 0 ]] && grep -q "$fixed_sha" <<<"$outx"'
check "X1e. ... before any PR is opened" '! grep -q "pr create" "$GH_LOG"'
# The stamps subject is admitted only for a commit of timing.jsonl alone: written over any
# other change, it is a change no review has read.
echo "a change disguised as the round's stamps" > "$WT/disguised.txt"
git -C "$WT" add -A
git -C "$WT" commit -q -m "$SLUG: review stamps"
disguised_sha="$(git -C "$WT" rev-parse --short HEAD)"
outx="$(close "$WT" "$SLUG")"; rcx=$?
check "X1f. a 'S: review stamps' commit touching more than timing.jsonl is refused, naming its sha (got $rcx)" \
  '[[ $rcx -ne 0 ]] && grep -q "$disguised_sha" <<<"$outx" && ! grep -q "pr create" "$GH_LOG"'

# ── V2. an escalated review is a round that stops ─────────────────────────────
# Nothing after the review runs: the report becomes the rework brief in the same
# escalations/ directory the tier ladder writes into, and the next step is a new round.
start_unrouted lifecycle-escalated --no-gate >/dev/null
EWT="$(wt_path lifecycle-escalated)"
EFD="$EWT/self/features/lifecycle-escalated"
ESTEM="$(fence "$EFD/README.md" "d[\"plans\"][0]")"
review_ready lifecycle-escalated "eeeeeeee-0000-0000-0000-00000000000b"
: > "$GH_LOG"; rm -f "$CLAUDE_CALLED_OUT"
oute="$(review "$EWT" lifecycle-escalated "$VERDICT_LINE_ESCALATED")"; rce=$?
check "V2a. an escalated review pass exits 0 — a verdict is not a failure (got $rce)" \
  '[[ $rce -eq 0 && -e "$CLAUDE_CALLED_OUT" ]]'
check "V2b. plan_end carries verdict=escalated and round 1 (got $(plan_end_field "$EFD" "$ESTEM" verdict))" \
  '[[ "$(plan_end_field "$EFD" "$ESTEM" verdict)" == "escalated" && "$(plan_end_field "$EFD" "$ESTEM" round)" == "1" ]]'
check "V2c. the report is the rework brief at escalations/<stem>.md, byte for byte" \
  'cmp -s "$EWT/self/review-report.md" "$EFD/escalations/$ESTEM.md"'
check "V2d. ... and it rides the pass commit, 'lifecycle-escalated: review round 1'" \
  '[[ "$(git -C "$EWT" log -1 --skip=1 --format=%s)" == "lifecycle-escalated: review round 1" ]] && git -C "$EWT" show --name-only --format= HEAD~1 | grep >/dev/null -x "self/features/lifecycle-escalated/escalations/$ESTEM.md"'
check "V2e. no PR, no capture, nothing pushed" \
  '! grep -q "pr create" "$GH_LOG" && [[ ! -e "$EFD/planning.json" ]] && ! git -C "$ORIGIN" show-ref --quiet "refs/heads/lifecycle-escalated"'
check "V2f. the output names the brief's path, that a rework is a new round, and that the pass adds the stem to plans[] itself (review-runner-resume)" \
  'grep -q "escalations/$ESTEM.md" <<<"$oute" && grep -qi "next round" <<<"$oute" && grep -qF "adds its stem to plans[]" <<<"$oute" && ! grep -q "set-plans" <<<"$oute"'
: > "$GH_LOG"
oute2="$(close "$EWT" lifecycle-escalated)"; rce2=$?
check "V2g. the close after an escalated round refuses, naming the brief (got $rce2)" \
  '[[ $rce2 -ne 0 ]] && grep -q "escalations/$ESTEM.md" <<<"$oute2" && ! grep -q "pr create" "$GH_LOG"'

# ── V3. a report with no verdict fails closed ─────────────────────────────────
# A missing or unrecognised first line is `unreadable` and is treated exactly like
# escalated, with a line saying the report carried no verdict.
start_unrouted lifecycle-noverdict --no-gate >/dev/null
NVWT="$(wt_path lifecycle-noverdict)"
NVFD="$NVWT/self/features/lifecycle-noverdict"
NVSTEM="$(fence "$NVFD/README.md" "d[\"plans\"][0]")"
review_ready lifecycle-noverdict "vvvvvvvv-0000-0000-0000-00000000000d"
: > "$GH_LOG"
outv="$(review "$NVWT" lifecycle-noverdict "")"; rcv=$?
check "V3a. a review whose report opens with no verdict line exits 0 (got $rcv)" '[[ $rcv -eq 0 ]]'
check "V3b. plan_end carries verdict=unreadable (got $(plan_end_field "$NVFD" "$NVSTEM" verdict))" \
  '[[ "$(plan_end_field "$NVFD" "$NVSTEM" verdict)" == "unreadable" ]]'
check "V3c. ... and it says the report carried no verdict" 'grep -qi "no .*verdict" <<<"$outv"'
check "V3d. treated exactly like escalated: the brief is written, no PR, no capture" \
  '[[ -f "$NVFD/escalations/$NVSTEM.md" ]] && ! grep -q "pr create" "$GH_LOG" && [[ ! -e "$NVFD/planning.json" ]]'
outv2="$(close "$NVWT" lifecycle-noverdict)"; rcv2=$?
check "V3e. and the close refuses it too (got $rcv2)" '[[ $rcv2 -ne 0 ]]'

# ── RD. a rework is a new round, and the close ends it ────────────────────────
# The measured defect, run forwards: an escalated round, a rework, a second review brief
# at a cheaper model, and a clean verdict — with every stamp of the second round carrying
# round 2, and the close the only way out.
start_unrouted lifecycle-rounds --no-gate >/dev/null
RWT="$(wt_path lifecycle-rounds)"
RFD="$RWT/self/features/lifecycle-rounds"
RSTEM1="$(fence "$RFD/README.md" "d[\"plans\"][0]")"
RSTEM2="$(printf '%02d' "$((10#${RSTEM1%%-*} + 1))")-review-sonnet"
review_ready lifecycle-rounds "rrrrrrrr-0000-0000-0000-00000000000c"
outr="$(review "$RWT" lifecycle-rounds "$VERDICT_LINE_ESCALATED")"
check "RDa. round 1 escalates, and its stamps say round 1" \
  '[[ "$(plan_end_field "$RFD" "$RSTEM1" verdict)" == "escalated" && "$(plan_end_field "$RFD" "$RSTEM1" round)" == "1" ]]'
# A by-hand stamp computes the round fresh, so a direct implementer's checkpoint stamps
# during the rework read round 2 with nobody passing anything.
HOME="$FAKE_HOME" "$RWT/stamp-timing.sh" --self lifecycle-rounds checkpoint status=implementing >/dev/null
check "RDb. a by-hand checkpoint stamp during the rework reads round 2 (got $(last_event_field "$RFD" checkpoint round))" \
  '[[ "$(last_event_field "$RFD" checkpoint round)" == "2" ]]'
echo "the rework, briefed from the escalations file" > "$RWT/rework.txt"
git -C "$RWT" add -A
git -C "$RWT" commit -q -m "lifecycle-rounds: the rework"
printf '# review\n\nRe-review, scoped to the escalations of round 1.\n' \
  > "$RFD/review/incomplete/$RSTEM2.md"
: > "$GH_LOG"
outr2="$(review "$RWT" lifecycle-rounds)"
check "RDc. the second round's plan_end carries verdict=clean and round 2 (got $(plan_end_field "$RFD" "$RSTEM2" verdict) $(plan_end_field "$RFD" "$RSTEM2" round))" \
  '[[ "$(plan_end_field "$RFD" "$RSTEM2" verdict)" == "clean" && "$(plan_end_field "$RFD" "$RSTEM2" round)" == "2" ]]'
check "RDd. ... and its pass commit is 'lifecycle-rounds: review round 2'" \
  '[[ "$(git -C "$RWT" log -1 --skip=1 --format=%s)" == "lifecycle-rounds: review round 2" ]]'
outr3="$(PR_AUTO_MERGE=1 close "$RWT" lifecycle-rounds)"; rcr3=$?
check "RDe. the close after a clean second round exits 0 (got $rcr3)" '[[ $rcr3 -eq 0 ]]'
check "RDf. ... opening the PR and committing the records on the branch" \
  'grep -q "pr create" "$GH_LOG" && [[ "$(git -C "$RWT" log -1 --format=%s)" == "lifecycle-rounds: cost records" && -f "$RFD/planning.json" ]]'
check "RDg. ... and under self/pr.sh no merge is ever requested, whatever PR_AUTO_MERGE says" \
  '! grep -qE "$AUTO_MERGE_CALL_RE" "$GH_LOG"'
check "RDh. the pr_opened stamp carries the round that closed (got $(last_event_field "$RFD" pr_opened round))" \
  '[[ "$(last_event_field "$RFD" pr_opened round)" == "2" ]]'

# ── X2. the close's order, and the race it closes ─────────────────────────────
# PR → pr_opened → cost records pushed → merge request, and nothing out of order: the
# origin head at the instant the forge is asked to merge already carries the cost commit,
# which is the whole of the PR_AUTO_MERGE race this feature closes by ordering.
start_unrouted lifecycle-closed --no-gate >/dev/null
XWT="$(wt_path lifecycle-closed)"
XFD="$XWT/self/features/lifecycle-closed"
XSTEM="$(fence "$XFD/README.md" "d[\"plans\"][0]")"
# The close runs the REPO-OWNED pr.sh, and auto-merge lives in the template's copy —
# self/pr.sh keeps AUTO_MERGE=0. Committed on this branch (review_ready's commit takes
# it), so the tree the close checks is clean.
cp "$PR_TEMPLATE" "$XWT/self/pr.sh"
chmod +x "$XWT/self/pr.sh"
review_ready lifecycle-closed "cccccccc-0000-0000-0000-00000000000e"
review "$XWT" lifecycle-closed >/dev/null
: > "$GH_LOG"; rm -f "$GH_MERGE_HEAD_OUT"
outx2="$(PR_AUTO_MERGE=1 close "$XWT" lifecycle-closed)"; rcx2=$?
check "X2a. the close after a clean round exits 0 (got $rcx2)" '[[ $rcx2 -eq 0 ]]'
check "X2b. pr create came before pr merge" \
  '[[ "$(grep -n "pr create" "$GH_LOG" | head -1 | cut -d: -f1)" -lt "$(grep -n "pr merge" "$GH_LOG" | head -1 | cut -d: -f1)" ]]'
check "X2c. the cost records are committed on the branch and pushed" \
  '[[ "$(git -C "$XWT" log -1 --format=%s)" == "lifecycle-closed: cost records" ]] && [[ "$(git -C "$ORIGIN" rev-parse refs/heads/lifecycle-closed)" == "$(git -C "$XWT" rev-parse HEAD)" ]]'
check "X2d. the pr_opened stamp carries the PR url and rides that commit" \
  '[[ "$(last_event_field "$XFD" pr_opened url)" == *example.invalid* ]] && git -C "$XWT" show "HEAD:self/features/lifecycle-closed/timing.jsonl" | grep >/dev/null "pr_opened"'
check "X2e. the origin head at the pr merge call already carried the cost commit" \
  '[[ -s "$GH_MERGE_HEAD_OUT" ]] && [[ "$(cat "$GH_MERGE_HEAD_OUT")" == "$(git -C "$XWT" rev-parse HEAD)" ]]'
check "X2f. exactly one merge request (got $(grep -cE "$AUTO_MERGE_CALL_RE" "$GH_LOG"))" \
  '[[ "$(grep -cE "$AUTO_MERGE_CALL_RE" "$GH_LOG")" == "1" ]]'
check "X2g. the close ends by naming the PR and saying nothing runs after the merge" \
  'grep -q "example.invalid" <<<"$outx2" && grep -qi "merge the PR" <<<"$outx2"'

# ── X3. a second close run ends at the same place ─────────────────────────────
outx3="$(PR_AUTO_MERGE=1 close "$XWT" lifecycle-closed)"; rcx3=$?
check "X3a. a second close exits 0 (got $rcx3)" '[[ $rcx3 -eq 0 ]]'
check "X3b. ... finding the PR already open, and opening no second one" \
  'grep -qi "already open" <<<"$outx3" && [[ "$(grep -c "pr create" "$GH_LOG")" == "1" ]]'
check "X3c. ... with one record, the cost commit still on top and the worktree clean" \
  '[[ "$(git -C "$XWT" log -1 --format=%s)" == "lifecycle-closed: cost records" && -f "$XFD/planning.json" && -z "$(git -C "$XWT" status --porcelain)" ]]'
check "X3d. ... and refreshing the open PR's body with one PATCH (pr.sh v7, self/features/pr-body-refresh/)" \
  'grep -q "body refreshed" <<<"$outx3" && [[ "$(grep -c "^pr edit 1$" "$GH_LOG")" == "1" ]]'
# The refresh refused: pr.sh exits 1 with the PR open, so the close must not say "open the
# PR by hand" — it names the open PR and the stale body — and the stamp keeps the url.
outx3e="$(GH_PATCH_RC=1 close "$XWT" lifecycle-closed)"; rcx3e=$?
check "X3e. a refused refresh: the close still exits 0, warning that the PR at its url is open with a stale body (got $rcx3e)" \
  '[[ $rcx3e -eq 0 ]] && grep -q "with the PR open at https://example.invalid/pr/1" <<<"$outx3e" && ! grep -q "open the PR by hand" <<<"$outx3e"'
check "X3f. ... and pr_opened carries rc 1 with that url (got rc '$(last_event_field "$XFD" pr_opened rc)' url '$(last_event_field "$XFD" pr_opened url)')" \
  '[[ "$(last_event_field "$XFD" pr_opened rc)" == "1" && "$(last_event_field "$XFD" pr_opened url)" == "https://example.invalid/pr/1" ]]'
# A refused push names the REMOTE's url (a cloud container's origin is an http proxy url),
# and pr.sh runs `git push … 2>&1`: the close must read a PR url only from pr.sh's `  pr `
# lines, never take the remote for an open PR. A `git` wrapper ahead on PATH for this one
# close refuses pr.sh's push alone (`git push -q -u origin …`, no `-C`), the way git does;
# the capture's `git -C <checkout> push` goes through, so the close still exits 0.
X3G_REMOTE_URL="https://example.invalid/proxy/git/lifecycle-owner/agentTooling"
REAL_GIT="$(command -v git)"
mkdir -p "$TMP/gitfail"
cat > "$TMP/gitfail/git" <<STUB
#!/usr/bin/env bash
if [[ "\${1:-}" == "push" ]]; then
  echo "error: failed to push some refs to '$X3G_REMOTE_URL'" >&2
  exit 1
fi
exec "$REAL_GIT" "\$@"
STUB
chmod +x "$TMP/gitfail/git"
outx3g="$(PATH="$TMP/gitfail:$PATH" close "$XWT" lifecycle-closed)"; rcx3g=$?
check "X3g. a refused push whose message names an https remote: the close says to open the PR by hand, not that it is open (got $rcx3g)" \
  '[[ $rcx3g -eq 0 ]] && grep -qF "$X3G_REMOTE_URL" <<<"$outx3g" && grep -q "open the PR by hand" <<<"$outx3g" && ! grep -q "with the PR open at" <<<"$outx3g"'
check "X3h. ... and pr_opened carries rc 1 with no url (got url '$(last_event_field "$XFD" pr_opened url)')" \
  '[[ "$(last_event_field "$XFD" pr_opened rc)" == "1" && -z "$(last_event_field "$XFD" pr_opened url)" ]]'

# ── X4. the close refuses exactly what the capture would ─────────────────────
# One stray reader (self/features/lifecycle-records-and-numbering/README.md, slice A): the
# close's pre-PR check is `stray_paths` from plan-runner-roots.sh, admitting no sibling's
# annotation files. A half-written file INSIDE the feature directory is not a cost record,
# and it is refused HERE — before the PR — rather than by the capture after one is open.
: > "$GH_LOG"
STRAY_TMP="$XFD/NOTES.md.tmp"
: > "$STRAY_TMP"
outx4="$(close "$XWT" lifecycle-closed)"; rcx4=$?
check "X4a. an untracked non-record inside the feature directory refuses the close (got $rcx4)" \
  '[[ $rcx4 -ne 0 ]]'
check "X4b. ... naming that path" \
  'grep -q "self/features/lifecycle-closed/NOTES.md.tmp" <<<"$outx4"'
check "X4c. ... before any PR call — the forge stub logged nothing" '[[ ! -s "$GH_LOG" ]]'
check "X4d. ... and saying nothing was written and no PR was opened" \
  'grep -q "nothing was written, and no PR was opened" <<<"$outx4"'
rm -f "$STRAY_TMP"
outx4b="$(PR_AUTO_MERGE=1 close "$XWT" lifecycle-closed)"; rcx4b=$?
check "X4e. with it removed the same close exits 0 — the refusal was that path and nothing else (got $rcx4b)" \
  '[[ $rcx4b -eq 0 ]]'

# ── X5. a seeded pr.sh older than template-version 4 ─────────────────────────
# The consuming repo that has not hand-merged the version-4 edits (README.md → "Adopting
# rounds and the close"): its pr.sh has no --merge-request entry point, so the close says
# so once, naming both versions, and skips the request — the open path is never asked to
# merge, that being the race the ordering closes. The fixture is the real template with
# its version line rewritten, committed on the branch like any repo-owned hook.
start_unrouted lifecycle-pre4 --no-gate >/dev/null
P4WT="$(wt_path lifecycle-pre4)"
P4FD="$P4WT/self/features/lifecycle-pre4"
PRE4_VERSION=3
# The version whose --merge-request entry point the close needs (feature-close.sh's
# PR_MERGE_REQUEST_VERSION; P2e pins both real copies at it).
MERGE_REQUEST_VERSION=4
sed "s/^# template-version:.*/# template-version: $PRE4_VERSION/" "$PR_TEMPLATE" > "$P4WT/self/pr.sh"
chmod +x "$P4WT/self/pr.sh"
check "X5a. the fixture pr.sh reads template-version $PRE4_VERSION" \
  '[[ "$(sed -n "s/^# template-version:[[:space:]]*\([0-9][0-9]*\).*/\1/p" "$P4WT/self/pr.sh" | head -1)" == "$PRE4_VERSION" ]]'
review_ready lifecycle-pre4 "p4p4p4p4-0000-0000-0000-000000000011"
review "$P4WT" lifecycle-pre4 >/dev/null
: > "$GH_LOG"
outp4="$(PR_AUTO_MERGE=1 close "$P4WT" lifecycle-pre4)"; rcp4=$?
check "X5b. the close over a pre-4 pr.sh still exits 0 (got $rcp4)" '[[ $rcp4 -eq 0 ]]'
check "X5c. ... saying it skipped the merge request, naming version $PRE4_VERSION and the $MERGE_REQUEST_VERSION it needs" \
  'grep -q "template-version $PRE4_VERSION, older than $MERGE_REQUEST_VERSION" <<<"$outp4"'
check "X5d. ... calling the forge exactly once, to open the PR (got $(grep -c "pr create" "$GH_LOG") create calls)" \
  '[[ "$(grep -c "pr create" "$GH_LOG")" == "1" ]]'
check "X5e. ... and never asking for the merge" '! grep -q "pr merge" "$GH_LOG"'
check "X5f. ... with the cost records committed on the branch all the same" \
  '[[ "$(git -C "$P4WT" log -1 --format=%s)" == "lifecycle-pre4: cost records" && -f "$P4FD/planning.json" ]]'

# ── RC. the close's round comes from the stamp, not from the count ───────────
# A review whose budget cap fired AFTER it wrote its report is filed to review/failed/ with
# a complete verdict (run-review.sh → capped_after_report), so it counts toward no round:
# completed_review_count says 1 while the round that judged this tree is 2. The close reads
# `round` off the review's own plan_end, and only falls back to the count (RF).
start_unrouted lifecycle-capped --no-gate >/dev/null
CPWT="$(wt_path lifecycle-capped)"
CPFD="$CPWT/self/features/lifecycle-capped"
CPSTEM1="$(fence "$CPFD/README.md" "d[\"plans\"][0]")"
CPSTEM2="$(printf '%02d' "$((10#${CPSTEM1%%-*} + 1))")-review-sonnet"
review_ready lifecycle-capped "cpcpcpcp-0000-0000-0000-000000000012"
review "$CPWT" lifecycle-capped >/dev/null
printf '# review\n\nRound 2, re-reading the same tree.\n' > "$CPFD/review/incomplete/$CPSTEM2.md"
# The capped branch proves the report is THIS round's by comparing its content with the
# fingerprint taken before the pass (run-review.sh → report_fingerprint). The stub writes
# the same bytes every time, so round 1's report would read as unchanged; a real round 2
# never writes its predecessor's report, and removing it is how this fixture says so.
rm -f "$CPWT/self/review-report.md"
: > "$GH_LOG"
export CLAUDE_STUB_BUDGET_CAP=1
outc="$(review "$CPWT" lifecycle-capped)"; rcc=$?
unset CLAUDE_STUB_BUDGET_CAP
check "RCa. a review capped after its report exits non-zero (got $rcc)" '[[ $rcc -ne 0 ]]'
check "RCb. ... filed to review/failed/, with round 1's plan still the only one complete" \
  '[[ -f "$CPFD/review/failed/$CPSTEM2.md" && -f "$CPFD/review/complete/$CPSTEM1.md" ]] && [[ "$(ls "$CPFD/review/complete"/[0-9]*.md | grep -vc "progress")" == "1" ]]'
check "RCc. ... stamping verdict=clean, round=2 and the head it judged (got $(plan_end_field "$CPFD" "$CPSTEM2" verdict) round $(plan_end_field "$CPFD" "$CPSTEM2" round))" \
  '[[ "$(plan_end_field "$CPFD" "$CPSTEM2" verdict)" == "clean" && "$(plan_end_field "$CPFD" "$CPSTEM2" round)" == "2" && "$(plan_end_field "$CPFD" "$CPSTEM2" head)" == "$(git -C "$CPWT" rev-parse HEAD~1)" ]]'
outc2="$(close "$CPWT" lifecycle-capped)"; rcc2=$?
check "RCd. the close over that round exits 0 (got $rcc2)" '[[ $rcc2 -eq 0 ]]'
check "RCe. ... naming round 2 in its banner, not the completed count of 1" \
  'grep -q "round     2 of .lifecycle-capped." <<<"$outc2"'
check "RCf. ... and stamping pr_opened with round 2 (got $(last_event_field "$CPFD" pr_opened round))" \
  '[[ "$(last_event_field "$CPFD" pr_opened round)" == "2" ]]'

# ── RF. ... falling back to the count for a stamp written before rounds ──────
# A timing.jsonl from before every line carried its round: the close has nothing to read,
# and completed_review_count is the answer it had. Here that is 1 — the round-2 plan is in
# failed/ — so the fallback is visible as a different number from RC's.
python3 - "$CPFD/timing.jsonl" <<'PY'
import json, sys
path = sys.argv[1]
out = []
for line in open(path):
    line = line.strip()
    if not line:
        continue
    event = json.loads(line)
    if event.get("event") == "plan_end":
        event.pop("round", None)
    out.append(json.dumps(event))
open(path, "w").write("\n".join(out) + "\n")
PY
outc3="$(close "$CPWT" lifecycle-capped)"; rcc3=$?
check "RFa. a close whose plan_end carries no round still exits 0 (got $rcc3)" '[[ $rcc3 -eq 0 ]]'
check "RFb. ... falling back to the completed-review count, which is 1 here" \
  'grep -q "round     1 of .lifecycle-capped." <<<"$outc3"'
check "RFc. ... and stamping pr_opened with that round (got $(last_event_field "$CPFD" pr_opened round))" \
  '[[ "$(last_event_field "$CPFD" pr_opened round)" == "1" ]]'

# ── B1/B2. the batch ends a round the way the close does ──────────────────────
# Runners are runners: the batch reads the verdict exactly as the close does, and either
# calls the close or names the brief and stops. Its build and verify queues are empty
# here, which is a clean no-op, so what runs is the review pass and what follows it.
start_unrouted lifecycle-batch --no-gate >/dev/null
BBWT="$(wt_path lifecycle-batch)"
BBFD="$BBWT/self/features/lifecycle-batch"
review_ready lifecycle-batch "aaaaaaaa-0000-0000-0000-00000000000f"
: > "$GH_LOG"
outb="$(batch "$BBWT" lifecycle-batch)"; rcb=$?
check "B1a. a batch whose review is clean exits 0 (got $rcb)" '[[ $rcb -eq 0 ]]'
check "B1b. ... calling the close: the PR is opened" 'grep -q "pr create" "$GH_LOG"'
# The subject match is a string test and not `git log | grep -q`: this file runs under
# `set -o pipefail`, and a `grep -q` that exits on the first match leaves git dead of
# SIGPIPE, which pipefail then reports as a failed pipeline.
check "B1b2. ... and the cost record is written and committed on the branch (HEAD: $(git -C "$BBWT" log -1 --format=%s 2>&1))" \
  '[[ -f "$BBFD/planning.json" ]] && [[ "$(git -C "$BBWT" log --format=%s)" == *"lifecycle-batch: cost records"* ]]'
check "B1c. ... and saying so" 'grep -q "feature-close.sh" <<<"$outb"'
start_unrouted lifecycle-batch-red --no-gate >/dev/null
RBWT="$(wt_path lifecycle-batch-red)"
RBFD="$RBWT/self/features/lifecycle-batch-red"
RBSTEM="$(fence "$RBFD/README.md" "d[\"plans\"][0]")"
review_ready lifecycle-batch-red "fafafafa-0000-0000-0000-000000000010"
: > "$GH_LOG"
outb2="$(batch "$RBWT" lifecycle-batch-red "$VERDICT_LINE_ESCALATED")"; rcb2=$?
check "B2a. a batch whose review escalates exits 1 (got $rcb2)" '[[ $rcb2 -eq 1 ]]'
check "B2b. ... opening no PR and capturing nothing" \
  '! grep -q "pr create" "$GH_LOG" && [[ ! -e "$RBFD/planning.json" ]]'
check "B2c. ... and naming the rework brief" 'grep -q "escalations/$RBSTEM.md" <<<"$outb2"'

# ── M1. merge, then the next start prunes ─────────────────────────────────────
git -C "$AT" merge -q --no-ff -m "Merge $SLUG" "$SLUG"
git -C "$AT" push -q origin main 2>/dev/null
refs_before="$(origin_refs)"
out="$(start_unrouted lifecycle-after-merge --no-gate)"
check "M1a. the start after the merge removed S's worktree and local branch" \
  '[[ ! -e "$WT" ]] && ! git -C "$AT" show-ref --quiet "refs/heads/$SLUG"'
check "M1b. ... saying so" 'grep -q "pruned .*$SLUG" <<<"$out"'
check "M1c. ... and pushed nothing" '[[ "$(origin_refs)" == "$refs_before" ]]'

# ── MR. two features, one router, merged in turn ──────────────────────────────
# The defect the per-feature record closes (design 2026-09-18 §1). Under
# `<corpus>/routing/<session-id>.json`, two features one router starts before either
# merges each ADD that one path with different content, and the second merge is an add/add
# conflict a human resolves by hand — which is what happened to `policy-module` on
# 2026-09-18. The second start below happens BEFORE the first merges, and that is the
# whole fixture: started after, `main` already carries the file and every later branch
# merely modifies it.
MR_ROUTER="rrrrrrrr-0000-0000-0000-000000000010"
MR_A="routing-merge-one"
MR_B="routing-merge-two"
T_MR="$(now_z)"
report_all() { ( cd "$TMP" && HOME="$FAKE_HOME" python3 -B "$AT/analysis/report.py" --self --all 2>&1 ); }
bash_tool_line "$MR_ROUTER" "$AT" "main" "msg-mr1" "$MODEL" "$T_MR" \
  "./feature-start.sh --self $MR_A" 100 200 > "$MP/$MR_ROUTER.jsonl"
start_as "$MR_ROUTER" "$MR_A" --no-gate >/dev/null
# The router grows between the two starts — its first start has reached the transcript by
# the time it opens the second — so the two records differ in `features_started` and in
# `captured_at`. That difference is exactly what made the two sides conflict, and what
# `load_records` now resolves by keeping the later capture.
bash_tool_line "$MR_ROUTER" "$AT" "main" "msg-mr2" "$MODEL" "$(shift_z "$T_MR" 600)" \
  "./feature-start.sh --self $MR_B" 100 200 >> "$MP/$MR_ROUTER.jsonl"
start_as "$MR_ROUTER" "$MR_B" --no-gate >/dev/null
MR_A_REC="$(routing_record "$(wt_path "$MR_A")" "$MR_A")"
MR_B_REC="$(routing_record "$(wt_path "$MR_B")" "$MR_B")"
check "MRa. each feature carries its own copy of the one router's record" \
  '[[ -f "$MR_A_REC" && -f "$MR_B_REC" ]]'
check "MRb. ... and the two copies differ, as the two conflicting sides did" \
  '! cmp -s "$MR_A_REC" "$MR_B_REC"'
git -C "$AT" merge -q --no-ff -m "Merge $MR_A" "$MR_A" >/dev/null 2>&1; rc=$?
check "MRc. the first feature merges into main (got $rc)" '[[ $rc -eq 0 ]]'
mr_out="$(git -C "$AT" merge --no-ff -m "Merge $MR_B" "$MR_B" 2>&1)"; rc=$?
check "MRd. the SECOND merges too, with no conflict and no hand resolution (got $rc)" \
  '[[ $rc -eq 0 ]] && ! grep -qi "conflict" <<<"$mr_out" && [[ -z "$(git -C "$AT" ls-files --unmerged)" ]]'
check "MRe. main carries both records, one inside each feature directory" \
  'git -C "$AT" cat-file -e "HEAD:self/features/$MR_A/routing.json" 2>/dev/null && git -C "$AT" cat-file -e "HEAD:self/features/$MR_B/routing.json" 2>/dev/null'
mr_table="$(report_all | awk '/Routing overhead/{f=1} f')"
check "MRf. the Routing table holds exactly one row for that router (got $(grep -c "| $MR_ROUTER |" <<<"$mr_table"))" \
  '[[ "$(grep -c "| $MR_ROUTER |" <<<"$mr_table")" == "1" ]]'
check "MRg. ... naming both features it started — the later capture is the superset" \
  'grep "| $MR_ROUTER |" <<<"$mr_table" | grep >/dev/null "$MR_A" && grep "| $MR_ROUTER |" <<<"$mr_table" | grep >/dev/null "$MR_B"'

# ── T5. on the base branch itself the runner commits nothing ──────────────────
# The complement of T4. The runner's own commit is gated on being on a branch that is not
# this feature's base: on `main` there is no feature branch to commit to, and committing
# the primary's work in progress is the one thing the branch rule exists to prevent. The
# runner says so itself now — there is no pr.sh call in this pass to say it for it.
: > "$GH_LOG"
T5_BRIEF="$AT/self/features/$SLUG/review/incomplete/99-review-opus.md"
T5_ERR="$TMP/t5-brief.err"
mkdir -p "$(dirname "$T5_BRIEF")" 2>"$T5_ERR"
printf '# review\n\nA real brief run from the primary. Hold the diff to the manifest.\n' \
  2>>"$T5_ERR" > "$T5_BRIEF"
check "T5-pre. the brief exists before the review runs, and writing it printed nothing on stderr" \
  '[[ -s "$T5_BRIEF" && ! -s "$T5_ERR" ]]'
echo "work in progress in the primary" > "$AT/scratch.txt"
head_before="$(git -C "$AT" rev-parse HEAD)"
out="$(review "$AT" "$SLUG")"
check "T5a. a review run from the primary on main commits nothing" \
  '[[ "$(git -C "$AT" rev-parse HEAD)" == "$head_before" ]]'
check "T5b. ... saying it is on the feature's base and left the output uncommitted" \
  'grep -q "this feature.s base" <<<"$out"'
check "T5c. ... leaving the work in progress uncommitted where it was" \
  '[[ -f "$AT/scratch.txt" ]] && git -C "$AT" status --porcelain | grep >/dev/null "scratch.txt"'
check "T5d. ... and touching no forge and no capture" \
  '! grep -q "pr create" "$GH_LOG" && ! grep -q "=== capture" <<<"$out"'
rm -f "$AT/scratch.txt"
git -C "$AT" add -A
git -C "$AT" commit -q -m "$SLUG: the base-branch run's local records" 2>/dev/null

# ── R1. --recapture after the merge: tighten only, write locally, push nothing ─
MANIFEST_ONE="$AT/self/features/$SLUG/README.md"
T_R="$(shift_z "$T_C2" 3600)"
session_line "$SESSION_W" "$WT" "$SLUG" "msg-w3" "$MODEL" "$T_R" 100 1000 0 0 0 >> "$WP/$SESSION_W.jsonl"
to_before="$(fence "$MANIFEST_ONE" "d[\"session_window\"][\"to\"]")"
refs_before="$(origin_refs)"; head_before="$(git -C "$AT" rev-parse HEAD)"
out="$(capture "$AT" "$SLUG" --recapture)"; rc=$?
check "R1a. --recapture from the primary after the merge exits 0 (got $rc)" '[[ $rc -eq 0 ]]'
check "R1b. ... refusing to widen: the manifest's to is unchanged ($to_before)" \
  '[[ -n "$to_before" && "$(fence "$MANIFEST_ONE" "d[\"session_window\"][\"to\"]")" == "$to_before" ]] && grep -q "never widened" <<<"$out"'
check "R1c. ... committing nothing and pushing nothing" \
  '[[ "$(git -C "$AT" rev-parse HEAD)" == "$head_before" && "$(origin_refs)" == "$refs_before" ]]'
LATE_BOUND="2030-01-01T00:00:00Z"
set_bound() {
  python3 - "$1" "$2" "$3" <<'PY'
import json, re, sys
path, key, value = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(path).read()
match = list(re.finditer(r"```json\n(.*?)\n```", text, re.S))[-1]
fence = match.group(1)
new = json.dumps(None if value == "null" else value)
fence, n = re.subn(r'("%s"\s*:\s*)("[^"]*"|null)' % key, lambda m: m.group(1) + new, fence, count=1)
assert n == 1, "no %r bound in the fence of %s" % (key, path)
open(path, "w").write(text[: match.start(1)] + fence + text[match.end(1):])
PY
}
set_bound "$MANIFEST_ONE" to "$LATE_BOUND"
git -C "$AT" add -A
git -C "$AT" commit -q -m "$SLUG: a bound stamped too late, and the repair's local records"
refs_before="$(origin_refs)"; head_before="$(git -C "$AT" rev-parse HEAD)"
out="$(capture "$AT" "$SLUG" --recapture)"; rc=$?
check "R1d. an earlier bound tightens (got $rc): $LATE_BOUND -> the evidence" \
  '[[ $rc -eq 0 ]] && grep -q "$LATE_BOUND -> $(bound_after "$T_R")" <<<"$out" && [[ "$(fence "$MANIFEST_ONE" "d[\"session_window\"][\"to\"]")" == "$(bound_after "$T_R")" ]]'
check "R1e. ... written locally: nothing committed, the remote's refs byte-identical" \
  '[[ "$(git -C "$AT" rev-parse HEAD)" == "$head_before" && "$(origin_refs)" == "$refs_before" && -n "$(git -C "$AT" status --porcelain)" ]]'
check "R1f. ... and it says the human opens the PR" 'grep -qi "open a PR" <<<"$out"'
git -C "$AT" add -A
git -C "$AT" commit -q -m "$SLUG: the repair's records"

# ── L1. merged under the old flow, never closed: capture from the primary ─────
# A feature started before the lifecycle restructure, in the legacy sibling layout R-S,
# merged, and never captured — the shape consuming repos have in flight today.
SLUGL="lifecycle-legacy"; LWT="$AT-$SLUGL"
start_unrouted "$SLUGL" --no-gate >/dev/null
git -C "$AT" worktree move "$(wt_path "$SLUGL")" "$LWT"
git -C "$AT" merge -q --no-ff -m "Merge $SLUGL" "$SLUGL"
git -C "$AT" push -q origin main 2>/dev/null
SESSION_L="llllllll-0000-0000-0000-000000000008"
mkdir -p "$(project_dir "$LWT")"
session_line "$SESSION_L" "$LWT" "$SLUGL" "msg-l" "$MODEL" "$(now_z)" 100 5000 0 0 0 \
  > "$(project_dir "$LWT")/$SESSION_L.jsonl"
check "L0. the fixture's premise: branch S is checked out at the legacy R-S, merged, never captured" \
  '[[ -d "$LWT" && ! -e "$(wt_path "$SLUGL")" && ! -e "$AT/self/features/$SLUGL/planning.json" ]]'
refs_before="$(origin_refs)"; head_before="$(git -C "$AT" rev-parse HEAD)"
outl="$(capture "$AT" "$SLUGL")"; rcl=$?
PJL="$AT/self/features/$SLUGL/planning.json"
check "L1a. a merged, never-captured legacy feature captures from the primary (got $rcl)" '[[ $rcl -eq 0 ]]'
check "L1b. ... claiming the session launched in R-S by branch, cwd recorded" \
  '[[ "$(pj "$PJL" "[(s[\"selected_by\"], s[\"cwd\"]) for s in d[\"sessions\"] if s[\"session_id\"]==\"$SESSION_L\"]")" == "[('"'"'branch'"'"', '"'"'$LWT'"'"')]" ]]'
check "L1c. ... stamping to" '[[ "$(fence "$AT/self/features/$SLUGL/README.md" "d[\"session_window\"][\"to\"]")" != "None" ]]'
check "L1d. ... locally: nothing committed and nothing pushed" \
  '[[ "$(git -C "$AT" rev-parse HEAD)" == "$head_before" && "$(origin_refs)" == "$refs_before" ]] && grep -qi "nothing committed" <<<"$outl"'
git -C "$AT" add -A
git -C "$AT" commit -q -m "$SLUGL: the legacy capture's records"

# ── C4. a stale rate table is news, not a refusal ─────────────────────────────
# The other half of the residue. Every dollar the capture just printed is tokens times
# that table, so its age belongs beside the numbers — and a table nobody has re-checked
# must not stop a feature being captured while its transcripts still exist. Run against
# the primary's copy, where the capture commits nothing, so the edit below cannot reach a
# cost commit.
cp "$AT/analysis/rates_history.json" "$TMP/rates_history.json.before"
python3 - "$AT/analysis/rates_history.json" <<'PY'
import json, sys
path = sys.argv[1]
history = json.load(open(path))
assert "checked" in history, "no checked date in %s" % path
history["checked"] = "2000-01-01"
open(path, "w").write(json.dumps(history, indent=2) + "\n")
PY
outs="$(capture "$AT" "$SLUGL")"; rcs=$?
check "C4a. a capture over a stale rate history still exits 0 (got $rcs)" '[[ $rcs -eq 0 ]]'
check "C4b. ... warning in the residue that the history needs re-checking" \
  'grep -q "rate history is stale" <<<"$(residue_of "$outs")"'
cp "$TMP/rates_history.json.before" "$AT/analysis/rates_history.json"
# That run rewrote the legacy feature's report locally, as every post-merge capture does.
# Commit it: the starts below refuse a primary with work in progress in it.
git -C "$AT" add -A
git -C "$AT" commit -q -m "$SLUGL: the stale-table run's records" 2>/dev/null

# ── W. session_window.to is stamped from evidence, before the capture ─────────
# All three features are started before any of them merges: every start prunes the
# merged worktrees, and W1–W7 run inside theirs.
SLUGW="lifecycle-window"; WTW="$(wt_path "$SLUGW")"
SLUGN="lifecycle-nobranch"; WTN="$(wt_path "$SLUGN")"
PIN_N="nbnbnbnb-0000-0000-0000-000000000006"
SLUGK="lifecycle-nokey"; WTK="$(wt_path "$SLUGK")"
start_unrouted "$SLUGW" --no-gate >/dev/null
# --pin as well as --session: pinning is opt-in now (S1h), and W2's whole premise is a
# feature whose only claimed session is a pinned one off the branch.
start "$SLUGN" --no-gate --pin --session "$PIN_N" >/dev/null 2>&1
start_unrouted "$SLUGK" --no-gate >/dev/null
MW_WT="$WTW/self/features/$SLUGW/README.md"

# W1. The window's `from` moves back to a fixed instant, so a session hours in the past is
# inside it. The session opens at 12:00 and its last line is at 12:45; its DELEGATE runs
# on to 13:00 — the ordinary shape of a build, an implementer outliving its coordinator's
# last line. The two instants that decide the bound carry `.700`, so the bound is also
# evidence that the whole-second truncation happened. The middle line at 12:45 is what W6
# needs: the only line that can put a hand-written bound between a selected session's
# start and its end.
set_bound "$MW_WT" from "2026-06-01T00:00:00Z"
git -C "$WTW" commit -q -am "$SLUGW: an earlier window"
SESSION_WIN="wnwnwnwn-0000-0000-0000-000000000005"
AGENT_WIN="a1111111111111115"
mkdir -p "$(project_dir "$WTW")/$SESSION_WIN/subagents"
{
  session_line "$SESSION_WIN" "$WTW" "$SLUGW" "msg-w1" "$MODEL" "2026-06-01T12:00:00.700Z" 100 5000 0 0 0
  session_line "$SESSION_WIN" "$WTW" "$SLUGW" "msg-w1b" "$MODEL" "2026-06-01T12:45:00.000Z" 100 1000 0 0 0
} > "$(project_dir "$WTW")/$SESSION_WIN.jsonl"
subagent_line "$SESSION_WIN" "$AGENT_WIN" "$WTW" "$SLUGW" "msg-w1a" "$MODEL" "2026-06-01T13:00:00.700Z" 100 2000 0 0 0 \
  > "$(project_dir "$WTW")/$SESSION_WIN/subagents/agent-$AGENT_WIN.jsonl"
outw="$(capture "$WTW" "$SLUGW")"; rcw=$?
to_w="$(fence "$MW_WT" "d[\"session_window\"][\"to\"]")"
check "W1a. a capture whose branch session ended hours ago exits 0 (got $rcw)" '[[ $rcw -eq 0 ]]'
check "W1b. session_window.to is one second past the last instant of the session's DELEGATE, not of the session or of the capture's clock (got $to_w)" '[[ "$to_w" == "2026-06-01T13:00:01Z" ]]'
check "W1c. ... and the session and delegate it was derived from are both still captured — the bound is exclusive" '[[ "$(pj "$WTW/self/features/$SLUGW/planning.json" "[s[\"session_id\"] for s in d[\"sessions\"]]")" == "['"'"'$SESSION_WIN'"'"']" && "$(pj "$WTW/self/features/$SLUGW/planning.json" "[a[\"agent_id\"] for a in d[\"subagents\"]]")" == "['"'"'$AGENT_WIN'"'"']" ]]'
check "W1d. ... and the bound is at second resolution though the evidence carried milliseconds" '[[ "$to_w" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]]'

# W7. Before the merge `to` is provisional, and it moves either way: C2 moved it later;
# here a bound written by hand LATER than the evidence is brought back onto it.
set_bound "$MW_WT" to "2026-06-02T00:00:00Z"
git -C "$WTW" commit -q -am "$SLUGW: a bound past the evidence"
out7="$(capture "$WTW" "$SLUGW")"; rc7=$?
check "W7a. before the merge a later hand-written to is moved EARLIER onto the evidence (got $rc7)" \
  '[[ $rc7 -eq 0 && "$(fence "$MW_WT" "d[\"session_window\"][\"to\"]")" == "2026-06-01T13:00:01Z" ]] && grep -q "2026-06-02T00:00:00Z -> 2026-06-01T13:00:01Z" <<<"$out7"'

# W8. ... and it moves LATER: more work on the branch after a capture is a session that
# BEGINS after the `to` that capture stamped — the next round's review runner, a rework
# implementer's parent, a new coordinator. Read through the window as stamped, it was never
# admitted, so once a feature had been captured its `to` could never move later (SPEC.md
# "Round 4"). The late session is planted on its own and excluded again before the
# merge, so W3's tighten still lands on the W1 evidence.
SESSION_WIN_LATE="wnwnwnwn-0000-0000-0000-000000000009"
LATE_SESSION_FILE="$(project_dir "$WTW")/$SESSION_WIN_LATE.jsonl"
LATE_BOUND_W8="2026-06-01T14:30:01Z"
{
  session_line "$SESSION_WIN_LATE" "$WTW" "$SLUGW" "msg-w8" "$MODEL" "2026-06-01T14:00:00.000Z" 100 1000 0 0 0
  session_line "$SESSION_WIN_LATE" "$WTW" "$SLUGW" "msg-w8b" "$MODEL" "2026-06-01T14:30:00.700Z" 100 1000 0 0 0
} > "$LATE_SESSION_FILE"
out8="$(capture "$WTW" "$SLUGW")"; rc8=$?
to_8="$(fence "$MW_WT" "d[\"session_window\"][\"to\"]")"
check "W8a. a re-capture on the branch after a session that began past the stamped to moves to LATER, past that session's last instant (got $rc8, $to_8)" \
  '[[ $rc8 -eq 0 && "$to_8" == "$LATE_BOUND_W8" ]] && grep -q "2026-06-01T13:00:01Z -> $LATE_BOUND_W8" <<<"$out8"'
check "W8b. ... and the capture under that bound prices the late session beside the first" \
  '[[ "$(pj "$WTW/self/features/$SLUGW/planning.json" "sorted(s[\"session_id\"] for s in d[\"sessions\"])")" == "['"'"'$SESSION_WIN'"'"', '"'"'$SESSION_WIN_LATE'"'"']" ]]'
# The open upper bound is not open past a NEXT feature on the same branch name — a cloud
# container's `claude/…` branch reused after the merge, its next feature chained at a
# `from` of its own. An untracked successor manifest sharing the branch, from 13:30, puts
# the late session (14:00) on the successor's side; removed before anything commits.
NEXT_W_DIR="$WTW/self/features/$SLUGW-next"
li_ignore_to() { HOME="$FAKE_HOME" python3 -B "$WTW/analysis/capture_planning.py" --self --last-branch-instant "$SLUGW" --ignore-to 2>&1; }
li_open="$(li_ignore_to)"
mkdir -p "$NEXT_W_DIR"
cp "$MW_WT" "$NEXT_W_DIR/README.md"
set_bound "$NEXT_W_DIR/README.md" from "2026-06-01T13:30:00Z"
set_bound "$NEXT_W_DIR/README.md" to null
li_chained="$(li_ignore_to)"
rm -rf "$NEXT_W_DIR"
check "W8c. --last-branch-instant --ignore-to is the open evidence ($li_open), stopped at a later feature's from on the same branch ($li_chained)" \
  '[[ "$li_open" == "$LATE_BOUND_W8" && "$li_chained" == "2026-06-01T13:00:01Z" ]]'
# Back onto the W1 evidence for the phases after this one: the late session is disowned
# with `exclude_sessions` (hand-written — that list has no writer), not deleted, because a
# re-capture refuses a session its record priced whose transcript has gone.
set_excluded() {
  python3 - "$1" "$2" <<'PY'
import json, re, sys
path, ids = sys.argv[1], json.loads(sys.argv[2])
text = open(path).read()
match = list(re.finditer(r"```json\n(.*?)\n```", text, re.S))[-1]
fence, n = re.subn(r'("exclude_sessions"\s*:\s*)\[[^\]]*\]', lambda m: m.group(1) + json.dumps(ids), match.group(1), count=1)
assert n == 1, "no exclude_sessions in the fence of %s" % path
open(path, "w").write(text[: match.start(1)] + fence + text[match.end(1):])
PY
}
set_excluded "$MW_WT" "[\"$SESSION_WIN_LATE\"]"
git -C "$WTW" commit -q -am "$SLUGW: the late session disowned"
out8r="$(capture "$WTW" "$SLUGW")"; rc8r=$?
check "W8d. (fixture) with the late session excluded the branch capture is back on the W1 evidence (got $rc8r)" \
  '[[ $rc8r -eq 0 && "$(fence "$MW_WT" "d[\"session_window\"][\"to\"]")" == "2026-06-01T13:00:01Z" && -z "$(git -C "$WTW" status --porcelain)" ]]'

# W2. No branch session at all: the pinned session is off the branch and in another
# checkout, so it is claimed by id and is not evidence of when work on the branch
# stopped. The capture falls back to its own clock and announces it.
session_line "$PIN_N" "/elsewhere/repo" "main" "msg-n" "$MODEL" "2026-02-02T00:00:00.000Z" 100 3000 0 0 0 \
  > "$EP/$PIN_N.jsonl"
before_z="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
outn="$(capture "$WTN" "$SLUGN")"; rcn=$?
to_n="$(fence "$WTN/self/features/$SLUGN/README.md" "d[\"session_window\"][\"to\"]")"
check "W2a. a feature whose only session is pinned off the branch captures 0 (got $rcn)" '[[ $rcn -eq 0 ]]'
check "W2b. ... announcing that to was stamped at capture time" 'grep -q "no branch session — to stamped at capture time" <<<"$outn"'
check "W2c. ... with to at this run's clock, not the pinned session's instant (got $to_n)" '[[ "$to_n" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]] && [[ ! "$to_n" < "$before_z" ]]'

# W5. A stamp that fails for any other reason stops the capture. `set-window-to` exits
# non-zero for several reasons, and only the refused widen (post-merge, W6) is the
# capture's business to continue past. A fence with no `to` key at all leaves the window
# OPEN on a feature about to be captured and pushed; the capture refuses, names what
# set-window-to printed rather than a cause that did not happen, and writes nothing.
python3 - "$WTK/self/features/$SLUGK/README.md" <<'PY'
import re, sys
path = sys.argv[1]
text = open(path).read()
match = list(re.finditer(r"```json\n(.*?)\n```", text, re.S))[-1]
fence, n = re.subn(r',\s*"to":\s*(?:"[^"]*"|null)', "", match.group(1), count=1)
assert n == 1, "no `to` bound to drop from %s" % path
open(path, "w").write(text[: match.start(1)] + fence + text[match.end(1):])
PY
git -C "$WTK" commit -q -am "$SLUGK: a fence with no to bound"
# A real branch session, so the capture this run never reaches WOULD have succeeded:
# without it the capture would refuse for matching nothing and W5a would pass whatever the
# stamp did.
SESSION_K="kkkkkkkk-0000-0000-0000-000000000007"
mkdir -p "$(project_dir "$WTK")"
session_line "$SESSION_K" "$WTK" "$SLUGK" "msg-k" "$MODEL" "$(now_z)" 100 5000 0 0 0 \
  > "$(project_dir "$WTK")/$SESSION_K.jsonl"
k_head="$(git -C "$WTK" rev-parse HEAD)"
outk="$(capture "$WTK" "$SLUGK")"; rck=$?
check "W5a. a capture whose stamp fails for anything but a refused widen exits non-zero (got $rck)" '[[ $rck -ne 0 ]]'
check "W5b. ... naming what set-window-to printed, not the widen refusal that did not happen" 'grep -q "bound in the fence" <<<"$outk" && ! grep -q "never widened" <<<"$outk"'
check "W5c. ... writing no planning.json — the capture was never reached" '[[ ! -e "$WTK/self/features/$SLUGK/planning.json" ]]'
check "W5d. ... and committing nothing, leaving the worktree clean" '[[ -z "$(git -C "$WTK" status --porcelain)" && "$(git -C "$WTK" rev-parse HEAD)" == "$k_head" ]]'

# Merge the window feature: W3, W4 and W6 are the post-merge repair path, run from the
# primary's copy against the manifest main now carries.
git -C "$AT" merge -q --no-ff -m "Merge $SLUGW" "$SLUGW"
git -C "$AT" push -q origin main 2>/dev/null
MW="$AT/self/features/$SLUGW/README.md"

# W8, after the merge: the same late session, its exclusion lifted, through --recapture.
# The post-merge path reads the window as written, so the session that begins after `to`
# is not evidence there at all: the bound stays, and no widen is even attempted — a run
# that took the on-branch reading here would offer the later bound and print the refusal.
set_excluded "$MW" "[]"
git -C "$AT" commit -q -am "$SLUGW: the late session owned again"
out8m="$(capture "$AT" "$SLUGW" --recapture)"; rc8m=$?
check "W8e. post-merge, --recapture with a session past the merged to exits 0 (got $rc8m)" '[[ $rc8m -eq 0 ]]'
check "W8f. ... leaving the merged bound where it was" '[[ "$(fence "$MW" "d[\"session_window\"][\"to\"]")" == "2026-06-01T13:00:01Z" ]]'
check "W8g. ... and never offering the later bound: no widen refused, because none was attempted" '! grep -q "never widened" <<<"$out8m" && ! grep -q "$LATE_BOUND_W8" <<<"$out8m"'
# Disowned again, so W3's later hand-written bound tightens onto the W1 evidence alone.
set_excluded "$MW" "[\"$SESSION_WIN_LATE\"]"
git -C "$AT" add -A
git -C "$AT" commit -q -m "$SLUGW: the post-merge W8 run's records, the late session disowned" 2>/dev/null

# W3. The repair path for a `to` stamped too late: --recapture re-derives the evidence and
# TIGHTENS the bound onto it.
set_bound "$MW" to "2026-06-02T00:00:00Z"
git -C "$AT" commit -q -am "$SLUGW: a bound stamped too late"
outt="$(capture "$AT" "$SLUGW" --recapture)"; rct=$?
check "W3a. --recapture over a to later than the evidence exits 0 (got $rct)" '[[ $rct -eq 0 ]]'
check "W3b. ... printing old -> new" 'grep -q "2026-06-02T00:00:00Z -> 2026-06-01T13:00:01Z" <<<"$outt"'
check "W3c. ... and the fence carries the tightened bound" '[[ "$(fence "$MW" "d[\"session_window\"][\"to\"]")" == "2026-06-01T13:00:01Z" ]]'
git -C "$AT" add -A
git -C "$AT" commit -q -m "$SLUGW: the repair's records"

# W4. A bound is never widened, by any path, and it is never written at or before its own
# `from` either. The refusal must name both instants: with --tighten unimplemented,
# argparse also exits non-zero, so exit code alone is vacuous — and the two refusals carry
# DIFFERENT codes, because feature-capture.sh continues past exactly one of them (W6).
cp "$MW" "$TMP/window-manifest.before"
outr="$(python3 -B "$AT/analysis/manifest.py" --self "$SLUGW" set-window-to --tighten 2027-01-01T00:00:00Z 2>&1)"; rcr=$?
check "W4a. set-window-to --tighten refuses a later instant, with the widen refusal's own exit code (got $rcr, want 3)" '[[ $rcr -eq 3 ]]'
check "W4b. ... naming the bound it holds and the one it was offered" 'grep -q "2026-06-01T13:00:01Z" <<<"$outr" && grep -q "2027-01-01T00:00:00Z" <<<"$outr"'
check "W4c. ... and leaving the fence byte-identical" 'cmp -s "$TMP/window-manifest.before" "$MW"'
# The bound it already carries is a no-op, not a refusal: every repair run re-derives the
# same evidence (recover-at-close.sh C12).
oute="$(python3 -B "$AT/analysis/manifest.py" --self "$SLUGW" set-window-to --tighten 2026-06-01T13:00:01Z 2>&1)"; rce=$?
check "W4d. ... while the bound it already carries is a no-op, exit 0 (got $rce)" '[[ $rce -eq 0 ]] && cmp -s "$TMP/window-manifest.before" "$MW"'
# The other end of the same fence. Tightening is inwards, and far enough inwards is an
# EMPTY window: `is_empty_window` drops such a claim from every other feature's split, so
# the feature would own nothing and only a WARN at the next capture would say so. It is a
# plain failure, not the widen refusal — the capture must stop on it — and it is
# unreachable from evidence, since a branch-selected session starts at or after `from`.
outf="$(python3 -B "$AT/analysis/manifest.py" --self "$SLUGW" set-window-to --tighten 2026-05-31T23:00:00Z 2>&1)"; rcf=$?
check "W4e. ... and refuses a bound BEFORE the fence's from, as a plain failure not the widen code (got $rcf, want 1)" '[[ $rcf -eq 1 ]]'
check "W4f. ... naming the from it holds and the bound it was offered" 'grep -q "2026-06-01T00:00:00Z" <<<"$outf" && grep -q "2026-05-31T23:00:00Z" <<<"$outf"'
check "W4g. ... and leaving the fence byte-identical" 'cmp -s "$TMP/window-manifest.before" "$MW"'
outb="$(python3 -B "$AT/analysis/manifest.py" --self "$SLUGW" set-window-to --tighten 2026-06-01T00:00:00Z 2>&1)"; rcb=$?
check "W4h. ... and a bound exactly AT from is refused too — an empty window owns nothing (got $rcb)" '[[ $rcb -eq 1 ]] && cmp -s "$TMP/window-manifest.before" "$MW"'
check "W4i. ... and none of the four refusals dirtied the primary" '[[ -z "$(git -C "$AT" status --porcelain)" ]]'

# ── W6. ... and the one code the capture does continue past ───────────────────
# The complement of W5: the tolerated code is written down TWICE — WIDEN_REFUSED_EXIT in
# manifest.py, WIDEN_REFUSED_RC in feature-capture.sh, since bash cannot import it — so
# nothing but an assertion keeps the two in step, and a drift would turn every declined
# widen into a refused capture. Move the bound EARLIER than its evidence by hand, so
# --recapture's tighten would have to widen it: the capture must warn, capture anyway, and
# leave the published bound exactly where it found it.
set_bound "$MW" to "2026-06-01T12:30:00Z"
git -C "$AT" commit -q -am "$SLUGW: a bound tighter than the evidence"
outv="$(capture "$AT" "$SLUGW" --recapture)"; rcv=$?
check "W6a. --recapture whose evidence would WIDEN the bound still captures, exit 0 (got $rcv)" '[[ $rcv -eq 0 ]]'
check "W6b. ... warning that the bound was left as it is" 'grep -q "never widened" <<<"$outv"'
check "W6c. ... and leaving the published bound untouched" '[[ "$(fence "$MW" "d[\"session_window\"][\"to\"]")" == "2026-06-01T12:30:00Z" ]]'

# ── A1. the frozen-record annotation runs at capture ──────────────────────────
# What the retired sweep's `capture_planning.py --all` used to do (design §3.5): a
# feature frozen BEFORE another feature claimed the same session could never say so. The
# capture now refreshes `sessions[].also_claimed_by` on every frozen record in the corpus
# it can see — a ledger read, no transcript opened, no figure touched — and regenerates
# the report that renders it. Scoped to this checkout's corpus, which on a branch is the
# records merged into it: two features sharing one session, the second capturing after
# the first has merged.
SLUG_ONE="lifecycle-share-one"; SLUG_TWO="lifecycle-share-two"
SHARED="shshshsh-0000-0000-0000-00000000000a"
# set_pin <manifest> <session-id> — pin one session id into the fence's `sessions` array,
# which is how a session neither feature's branch selects is claimed by both.
set_pin() {
  python3 - "$1" "$2" <<'PY'
import json, re, sys
path, session = sys.argv[1], sys.argv[2]
text = open(path).read()
match = list(re.finditer(r"```json\n(.*?)\n```", text, re.S))[-1]
fence, n = re.subn(r'("sessions"\s*:\s*)\[[^]]*\]',
                   lambda m: m.group(1) + json.dumps([session]), match.group(1), count=1)
assert n == 1, "no `sessions` array in the fence of %s" % path
open(path, "w").write(text[: match.start(1)] + fence + text[match.end(1):])
PY
}
# record_but_annotation <planning.json> — the record with every `also_claimed_by` dropped:
# the part the annotation must leave exactly as it found it.
record_but_annotation() {
  python3 -c "
import json, sys
d = json.load(open(sys.argv[1]))
for s in d.get('sessions') or []:
    s.pop('also_claimed_by', None)
print(json.dumps(d, sort_keys=True))" "$1" 2>/dev/null
}

# The shared session runs at a FIXED instant, and both features' `from` is moved back
# behind it: a window is what decides a shared session's split, and a fixture whose
# instant is "now" lands before the second feature's `from` — which a start stamps when it
# runs — so the second capture would claim nothing of it and the annotation under test
# would depend on how long this file takes to get here.
SHARED_AT="2026-06-01T12:00:00.700Z"
SHARED_WINDOW_FROM="2026-06-01T00:00:00Z"
session_line "$SHARED" "/elsewhere/repo" "main" "msg-share" "$MODEL" "$SHARED_AT" 100 6000 0 0 0 \
  > "$EP/$SHARED.jsonl"

start_unrouted "$SLUG_ONE" --no-gate >/dev/null
WT_ONE="$(wt_path "$SLUG_ONE")"
set_pin "$WT_ONE/self/features/$SLUG_ONE/README.md" "$SHARED"
set_bound "$WT_ONE/self/features/$SLUG_ONE/README.md" from "$SHARED_WINDOW_FROM"
git -C "$WT_ONE" commit -q -am "$SLUG_ONE: pin the shared session"
out="$(capture "$WT_ONE" "$SLUG_ONE")"; rc=$?
check "A1a. the first feature captures the shared session (got $rc)" \
  '[[ $rc -eq 0 && "$(pj "$WT_ONE/self/features/$SLUG_ONE/planning.json" "[s[\"session_id\"] for s in d[\"sessions\"]]")" == "['"'"'$SHARED'"'"']" ]]'
git -C "$AT" merge -q --no-ff -m "Merge $SLUG_ONE" "$SLUG_ONE"
git -C "$AT" push -q origin main 2>/dev/null
start_unrouted "$SLUG_TWO" --no-gate >/dev/null
WT_TWO="$(wt_path "$SLUG_TWO")"
ONE_PJ="$WT_TWO/self/features/$SLUG_ONE/planning.json"
ONE_REPORT="$WT_TWO/self/features/$SLUG_ONE/report.json"
check "A1b. the premise: the second feature's branch carries the first's frozen record" '[[ -f "$ONE_PJ" ]]'
before_record="$(record_but_annotation "$ONE_PJ")"
cp "$ONE_REPORT" "$TMP/one-report.before.json" 2>/dev/null
set_pin "$WT_TWO/self/features/$SLUG_TWO/README.md" "$SHARED"
set_bound "$WT_TWO/self/features/$SLUG_TWO/README.md" from "$SHARED_WINDOW_FROM"
git -C "$WT_TWO" commit -q -am "$SLUG_TWO: pin the shared session"
out="$(capture "$WT_TWO" "$SLUG_TWO")"; rc=$?
check "A1c. capturing the second feature exits 0 (got $rc)" '[[ $rc -eq 0 ]]'
check "A1d. the first's frozen record now names the second as a co-claimant" \
  'grep -q "$SLUG_TWO" <<<"$(pj "$ONE_PJ" "d[\"sessions\"][0].get(\"also_claimed_by\")")"'
check "A1e. ... and every other byte of that record is as it was" \
  '[[ -n "$before_record" && "$(record_but_annotation "$ONE_PJ")" == "$before_record" ]]'
check "A1f. ... its report was regenerated to render it" \
  '[[ -f "$ONE_REPORT" ]] && ! cmp -s "$TMP/one-report.before.json" "$ONE_REPORT"'
check "A1g. ... and both ride the second feature's cost commit" \
  '[[ "$(git -C "$WT_TWO" log -1 --format=%s)" == "$SLUG_TWO: cost records" ]] && git -C "$WT_TWO" show --name-only --format= HEAD | grep >/dev/null -x "self/features/$SLUG_ONE/planning.json" && git -C "$WT_TWO" show --name-only --format= HEAD | grep >/dev/null -x "self/features/$SLUG_ONE/report.json"'
check "A1h. ... leaving the worktree clean" '[[ -z "$(git -C "$WT_TWO" status --porcelain)" ]]'
check "A1i. the capture said which record it annotated" 'grep -q "annotate .*$SLUG_ONE" <<<"$out"'

# ── A2. a sibling's cost record dirty BEFORE the run is a stranger's work ─────
# The other half of the one stray reader (slice A). A1 is the admitted case: the three
# ANNOTATION_FILES under a sibling's directory, dirtied by this run's own annotation step,
# ride the cost commit. Everything before that step is strict — `report.py <other>` run by
# hand in the worktree leaves a record this run did not write, and the capture used to
# neither refuse it nor commit it, pushing the branch with the tree still dirty.
SIBLING_REL="self/features/$SLUG_ONE/report.md"
echo "a report somebody re-rendered by hand before this run" >> "$WT_TWO/$SIBLING_REL"
outa2="$(capture "$WT_TWO" "$SLUG_TWO")"; rca2=$?
check "A2a. a capture with a sibling's report.md dirty before the run refuses (got $rca2)" \
  '[[ $rca2 -ne 0 ]]'
check "A2b. ... naming that path" 'grep -q "$SIBLING_REL" <<<"$outa2"'
check "A2c. ... and writing nothing: that one path is still the only dirt (got: $(dirty_names "$WT_TWO" | tr "\n" " "))" \
  '[[ "$(dirty_names "$WT_TWO")" == "$SIBLING_REL" ]]'
git -C "$WT_TWO" checkout -- "$SIBLING_REL"

# ── RB. a router that built its feature is refused until it is pinned ─────────
# self/features/router-built-pin: the session that ran feature-start.sh without --pin is
# the feature's router, and its cost is routing overhead. When that same session then
# works in the feature's worktree, it built the feature, and without a pin the build's
# cost is in nobody's total. The close refuses before the PR and names the remedy,
# `manifest.py pin-session`; once pinned, the same close exits 0 and the pin rides the
# cost-records commit.
RB_SLUG="lifecycle-router-built"
RB_ROUTER="rb000000-0000-0000-0000-000000000030"
RB_PROJ="$(project_dir "$AT")"
mkdir -p "$RB_PROJ"
bash_tool_line "$RB_ROUTER" "$AT" "main" "msg-rb1" "$MODEL" "$(now_z)" \
  "./feature-start.sh --self $RB_SLUG" 100 200 > "$RB_PROJ/$RB_ROUTER.jsonl"
start_as "$RB_ROUTER" "$RB_SLUG" --no-gate >/dev/null
RBWT="$(wt_path "$RB_SLUG")"
RBFD="$RBWT/self/features/$RB_SLUG"
review_ready "$RB_SLUG" "rb000000-0000-0000-0000-000000000031"
review "$RBWT" "$RB_SLUG" >/dev/null
# The router then moved into the worktree and worked there, instead of a coordinator
# launched in it.
bash_tool_line "$RB_ROUTER" "$RBWT" "main" "msg-rb2" "$MODEL" "$(now_z)" "ls" 100 200 \
  >> "$RB_PROJ/$RB_ROUTER.jsonl"
rb_status_before="$(git -C "$RBWT" status --porcelain --untracked-files=all)"
rb_head_before="$(git -C "$RBWT" rev-parse HEAD)"
: > "$GH_LOG"
outrb="$(close "$RBWT" "$RB_SLUG")"; rcrb=$?
check "RBa. the close refuses a feature its unpinned router built (got $rcrb)" \
  '[[ $rcrb -ne 0 ]] && grep -q "$RB_ROUTER" <<<"$outrb"'
check "RBb. ... naming the remedy, pin-session with that id" \
  'grep -q "pin-session $RB_ROUTER" <<<"$outrb"'
check "RBb2. ... and the evidence: the transcript line that made it a builder, its cwd in the worktree" \
  'grep -qF "cwd $RBWT" <<<"$outrb"'
check "RBc. ... before any PR call, and with nothing written or committed" \
  '[[ ! -s "$GH_LOG" && "$(git -C "$RBWT" rev-parse HEAD)" == "$rb_head_before" && "$(git -C "$RBWT" status --porcelain --untracked-files=all)" == "$rb_status_before" ]]'
outpin="$(HOME="$FAKE_HOME" python3 -B "$RBWT/analysis/manifest.py" --self "$RB_SLUG" pin-session "$RB_ROUTER" 2>&1)"; rcpin=$?
check "RBd. pin-session adds the router to the fence's sessions (exit $rcpin)" \
  '[[ $rcpin -eq 0 && "$(fence "$RBFD/README.md" "d[\"sessions\"] == [\"$RB_ROUTER\"]")" == "True" ]]'
cp "$RBFD/README.md" "$TMP/rb-manifest.after-pin"
HOME="$FAKE_HOME" python3 -B "$RBWT/analysis/manifest.py" --self "$RB_SLUG" pin-session "$RB_ROUTER" >/dev/null 2>&1
check "RBe. ... and a second pin of the same id changes nothing" \
  'cmp -s "$TMP/rb-manifest.after-pin" "$RBFD/README.md"'
outrb2="$(close "$RBWT" "$RB_SLUG")"; rcrb2=$?
check "RBf. pinned, the same close exits 0 — the refusal was the missing pin and nothing else (got $rcrb2)" \
  '[[ $rcrb2 -eq 0 ]]'
check "RBg. ... and the pin rides the cost-records commit" \
  '[[ "$(git -C "$RBWT" log -1 --format=%s)" == "$RB_SLUG: cost records" ]] && git -C "$RBWT" show "HEAD:self/features/$RB_SLUG/README.md" | grep >/dev/null "$RB_ROUTER"'

# ── RP. the close refuses a feature README still matching its template ───────
# The fixture's template carries real prose, so a README that went back to the template's
# placeholders is what the close must refuse — naming the section, before any PR call, with
# nothing written. The unit cases (a filled README, a hand pull's, each section) are
# self/tests/feature-readme-check.sh's.
RP_SLUG="lifecycle-readme-blank"
start "$RP_SLUG" --no-gate >/dev/null 2>&1
RPWT="$(wt_path "$RP_SLUG")"
RPFD="$RPWT/self/features/$RP_SLUG"
review_ready "$RP_SLUG" "rb000000-0000-0000-0000-000000000041"
{
  printf '# <Feature title>\n\n<One paragraph: what this feature delivers and why.>\n\n'
  sed -n '/^## Plans/,$p' "$RPFD/README.md"
} > "$TMP/rp-readme"
cp "$TMP/rp-readme" "$RPFD/README.md"
# This worktree judges against the real template, whose placeholders the blank README keeps.
cp "$HERE/templates/plans/features/TEMPLATE.md" "$RPWT/templates/plans/features/TEMPLATE.md"
git -C "$RPWT" add -A >/dev/null 2>&1
git -C "$RPWT" commit -q -m "$RP_SLUG: blank the README" >/dev/null 2>&1
review "$RPWT" "$RP_SLUG" >/dev/null
rp_head_before="$(git -C "$RPWT" rev-parse HEAD)"
: > "$GH_LOG"
outrp="$(close "$RPWT" "$RP_SLUG")"; rcrp=$?
check "RPa. the close refuses a README still matching its template (got $rcrp)" \
  '[[ $rcrp -ne 0 ]] && grep -q "still matches its template" <<<"$outrp"'
check "RPb. ... naming the section to fill" 'grep -q "title and opening paragraph" <<<"$outrp"'
check "RPc. ... before any PR call, with nothing committed" \
  '[[ ! -s "$GH_LOG" && "$(git -C "$RPWT" rev-parse HEAD)" == "$rp_head_before" ]]'

# ── CB. the close on a manifest whose branch is not the slug ─────────────────
# self/DESIGN-2026-10-05-cloud-execution.md §2: every script reads the feature's branch
# from the manifest's `branches[0]`, never from the slug. In a cloud container that is the
# session's assigned `claude/…` branch — the only one it may push — checked out in the
# feature's checkout. Locally `branches[0]` IS the slug, which is why every close above
# runs unchanged. The fixture is that shape built by hand, as this feature's own manifest
# was (the cloud start is execution-profiles'): the feature's checkout on `claude/<slug>`,
# the fence naming it, and the session transcript carrying it as its gitBranch.
#
# set_fence_list <manifest> <key> <json-list> — replace one list in the fence.
set_fence_list() {
  python3 - "$1" "$2" "$3" <<'PY'
import json, re, sys
path, key, value = sys.argv[1], sys.argv[2], json.loads(sys.argv[3])
text = open(path).read()
match = list(re.finditer(r"```json\n(.*?)\n```", text, re.S))[-1]
fence, n = re.subn(r'("%s"\s*:\s*)\[[^]]*\]' % key,
                   lambda m: m.group(1) + json.dumps(value), match.group(1), count=1)
assert n == 1, "no %r list in the fence of %s" % (key, path)
open(path, "w").write(text[: match.start(1)] + fence + text[match.end(1):])
PY
}
CB_SLUG="lifecycle-cloud"
CB_BRANCH="claude/$CB_SLUG"
start_unrouted "$CB_SLUG" --no-gate >/dev/null
CBWT="$(wt_path "$CB_SLUG")"
CBFD="$CBWT/self/features/$CB_SLUG"
CBSTEM="$(fence "$CBFD/README.md" "d[\"plans\"][0]")"
git -C "$CBWT" checkout -q -b "$CB_BRANCH"
set_fence_list "$CBFD/README.md" branches "[\"$CB_BRANCH\"]"
printf '# review\n\nA real brief for %s. Hold the diff to the manifest.\n' "$CB_SLUG" \
  > "$CBFD/review/incomplete/$CBSTEM.md"
echo "the cloud build" > "$CBWT/cloud-work.txt"
git -C "$CBWT" add -A
git -C "$CBWT" commit -q -m "$CB_SLUG: the build"
fixture_session "$CBWT" "$CB_BRANCH" "cbcbcbcb-0000-0000-0000-000000000040"
check "CB0. the fixture's premise: the checkout is on $CB_BRANCH and the fence's branches[0] names it" \
  '[[ "$(git -C "$CBWT" branch --show-current)" == "$CB_BRANCH" && "$(fence "$CBFD/README.md" "d[\"branches\"][0]")" == "$CB_BRANCH" ]]'
review "$CBWT" "$CB_SLUG" >/dev/null
: > "$GH_LOG"; : > "$GH_ARGV_LOG"; rm -f "$GH_BODY_FILE"
# Under the CLOUD profile (design §5's first assertion): the close's forge path is the
# same REST path in both places, so every check below holds there too.
outcb="$(GH_BODY_OUT="$GH_BODY_FILE" AGENTTOOLING_PROFILE=cloud close "$CBWT" "$CB_SLUG")"; rccb=$?
check "CBa. the close on the manifest's branch, not the slug's, exits 0 (got $rccb)" '[[ $rccb -eq 0 ]]'
check "CBb. it opened the PR over REST, POST repos/$FORGE_REPO_PATH/pulls, head $CB_BRANCH, base main" \
  'grep -E "$REST_OPEN_CALL_RE" "$GH_ARGV_LOG" | grep -F "repos/$FORGE_REPO_PATH/pulls" | grep -F "head=$CB_BRANCH" | grep >/dev/null -F "base=main"'
check "CBc. ... titled with the slug" 'grep -E "$REST_OPEN_CALL_RE" "$GH_ARGV_LOG" | grep >/dev/null -F "title=$CB_SLUG"'
check "CBd. ... with the review's report as the body, read from the file the close wrote" \
  'grep -q "^$VERDICT_LINE_CLEAN" "$GH_BODY_FILE" 2>/dev/null && grep -q "the stub review.s body" "$GH_BODY_FILE"'
check "CBe. pr_opened carries rc 0 and the PR url (got rc '$(last_event_field "$CBFD" pr_opened rc)' url '$(last_event_field "$CBFD" pr_opened url)')" \
  '[[ "$(last_event_field "$CBFD" pr_opened rc)" == "0" && "$(last_event_field "$CBFD" pr_opened url)" == *example.invalid* ]]'
check "CBf. the capture committed '$CB_SLUG: cost records' on $CB_BRANCH and pushed THAT branch" \
  '[[ "$(git -C "$CBWT" branch --show-current)" == "$CB_BRANCH" && "$(git -C "$CBWT" log -1 --format=%s)" == "$CB_SLUG: cost records" && "$(git -C "$ORIGIN" rev-parse "refs/heads/$CB_BRANCH" 2>/dev/null)" == "$(git -C "$CBWT" rev-parse HEAD)" ]]'
check "CBg. ... and nothing under the slug's name reached the origin" \
  '! git -C "$ORIGIN" show-ref --verify --quiet "refs/heads/$CB_SLUG"'
check "CBh. no call on the way was gh pr or gh auth status" \
  '[[ -s "$GH_ARGV_LOG" ]] && ! grep -qE "$FORBIDDEN_FORGE_CALL_RE" "$GH_ARGV_LOG"'
: > "$GH_ARGV_LOG"
outcb2="$(close "$CBWT" "$CB_SLUG")"; rccb2=$?
check "CBi. a second close finds the PR with pr-find and opens no second one (got $rccb2)" \
  '[[ $rccb2 -eq 0 ]] && grep -qi "already open" <<<"$outcb2" && grep -q "^api .*repos/$FORGE_REPO_PATH/pulls" "$GH_ARGV_LOG" && ! grep -qE "$REST_OPEN_CALL_RE" "$GH_ARGV_LOG"'
# The same checkout on the branch named after the slug: under the old rule the right one,
# under the manifest's the wrong one — and a cloud session could not push it anyway.
git -C "$CBWT" checkout -q -B "$CB_SLUG"
: > "$GH_ARGV_LOG"
outcb3="$(close "$CBWT" "$CB_SLUG")"; rccb3=$?
check "CBj. on the slug-named branch the close refuses, naming the manifest's branch (got $rccb3)" \
  '[[ $rccb3 -ne 0 ]] && grep -q "refused" <<<"$outcb3" && grep -qF "$CB_BRANCH" <<<"$outcb3"'
check "CBk. ... before any forge call" '[[ ! -s "$GH_ARGV_LOG" ]]'
git -C "$CBWT" checkout -q "$CB_BRANCH"

# ── CC. the capture on such a manifest ────────────────────────────────────────
# On the branch: the mode is recognised by `branches[0]`, and that branch is what is
# pushed. (After the merge — the post-merge half — is the last block of this file, since
# it merges into main.)
fixture_session "$CBWT" "$CB_BRANCH" "cbcbcbcb-0000-0000-0000-000000000042"
outcc="$(capture "$CBWT" "$CB_SLUG")"; rccc=$?
check "CCa. a capture on $CB_BRANCH exits 0 in on-branch mode, naming that branch (got $rccc)" \
  '[[ $rccc -eq 0 ]] && grep -qF "mode      on branch $CB_BRANCH" <<<"$outcc"'
check "CCb. ... and pushes $CB_BRANCH, the remote's copy at the checkout's HEAD" \
  'grep -qF "push      $CB_BRANCH -> origin" <<<"$outcc" && [[ "$(git -C "$ORIGIN" rev-parse "refs/heads/$CB_BRANCH" 2>/dev/null)" == "$(git -C "$CBWT" rev-parse HEAD)" ]]'

# ── UC. the cloud shape of the unclaimed build ────────────────────────────────
# self/features/delegate-cost-claims, the case it was written for: a coordinator launched
# outside any repo (a cloud container's /home/user) spawns the implementer, whose transcript
# records branch HEAD, so no branch claims it. On the cloud profile, on `claude/<slug>`:
# a headerless implementer is met in the window and the close stops before its PR, naming
# its pin-subagent command; once a second delegate briefed `feature: agentTooling/<slug>`
# exists, the close's check counts it as claimed, the close runs through, and the capture
# pins it itself — the pin riding the cost commit.
UC_SLUG="lifecycle-cloud-delegate"
UC_BRANCH="claude/$UC_SLUG"
UC_COORD="ucucucuc-0000-0000-0000-000000000050"
UC_HEADLESS="c5c5c5c5c5c5c5c51"
UC_BRIEFED="c5c5c5c5c5c5c5c52"
start_unrouted "$UC_SLUG" --no-gate >/dev/null
UCWT="$(wt_path "$UC_SLUG")"
UCFD="$UCWT/self/features/$UC_SLUG"
UCSTEM="$(fence "$UCFD/README.md" "d[\"plans\"][0]")"
git -C "$UCWT" checkout -q -b "$UC_BRANCH"
set_fence_list "$UCFD/README.md" branches "[\"$UC_BRANCH\"]"
printf '# review\n\nA real brief for %s. Hold the diff to the manifest.\n' "$UC_SLUG" \
  > "$UCFD/review/incomplete/$UCSTEM.md"
echo "the delegated build" > "$UCWT/delegated-work.txt"
git -C "$UCWT" add -A
git -C "$UCWT" commit -q -m "$UC_SLUG: the build"
review "$UCWT" "$UC_SLUG" >/dev/null
UCP="$(project_dir "/home/coordinator")"
mkdir -p "$UCP/$UC_COORD/subagents"
T_UC="$(now_z)"
session_line "$UC_COORD" "/home/coordinator" "HEAD" "msg-uc" "$MODEL" "$T_UC" 100 100 0 0 0 > "$UCP/$UC_COORD.jsonl"
{
  subagent_prompt_line "$UC_COORD" "$UC_HEADLESS" "/home/coordinator" "HEAD" "$T_UC" "Build four fixes with no header."
  subagent_line "$UC_COORD" "$UC_HEADLESS" "/home/coordinator" "HEAD" "msg-uch" "$MODEL" "$T_UC" 100 2000 0 0 0
} > "$UCP/$UC_COORD/subagents/agent-$UC_HEADLESS.jsonl"
uc_head_before="$(git -C "$UCWT" rev-parse HEAD)"
: > "$GH_LOG"; : > "$GH_ARGV_LOG"
outuc="$(AGENTTOOLING_PROFILE=cloud close "$UCWT" "$UC_SLUG")"; rcuc=$?
check "UCa. on the cloud profile, a close whose build nothing claims stops, naming the headless implementer's pin-subagent command (got $rcuc)" \
  '[[ $rcuc -ne 0 ]] && grep -qF "manifest.py --self $UC_SLUG pin-subagent $UC_HEADLESS" <<<"$outuc"'
check "UCb. ... before any forge call, with nothing committed" \
  '[[ ! -s "$GH_ARGV_LOG" && "$(git -C "$UCWT" rev-parse HEAD)" == "$uc_head_before" ]]'
{
  subagent_prompt_line "$UC_COORD" "$UC_BRIEFED" "/home/coordinator" "HEAD" "$T_UC" "feature: agentTooling/$UC_SLUG\\nbuild it"
  subagent_line "$UC_COORD" "$UC_BRIEFED" "/home/coordinator" "HEAD" "msg-ucb" "$MODEL" "$T_UC" 100 3000 0 0 0
} > "$UCP/$UC_COORD/subagents/agent-$UC_BRIEFED.jsonl"
outuc2="$(AGENTTOOLING_PROFILE=cloud close "$UCWT" "$UC_SLUG")"; rcuc2=$?
check "UCc. with a delegate briefed for the feature the close runs through: the check counts it as claimed (got $rcuc2)" \
  '[[ $rcuc2 -eq 0 ]] && grep -q "auto-claim would pin delegate $UC_BRIEFED" <<<"$outuc2" && grep -q "the build is claimed" <<<"$outuc2"'
check "UCd. ... the PR is opened and the capture pins it itself, the pin riding the cost commit pushed to $UC_BRANCH" \
  'grep -E "$REST_OPEN_CALL_RE" "$GH_ARGV_LOG" | grep >/dev/null -F "head=$UC_BRANCH" && grep -q "auto-claim pinned delegate $UC_BRIEFED" <<<"$outuc2" && [[ "$(git -C "$UCWT" log -1 --format=%s)" == "$UC_SLUG: cost records" ]] && git -C "$ORIGIN" show "refs/heads/$UC_BRANCH:self/features/$UC_SLUG/README.md" | grep >/dev/null "$UC_BRIEFED"'
check "UCe. ... and planning.json claims it as pinned, the headless one not at all" \
  '[[ "$(pj "$UCFD/planning.json" "sorted((a[\"agent_id\"], a[\"selected_by\"]) for a in d[\"subagents\"])")" == "[('"'"'$UC_BRIEFED'"'"', '"'"'pinned'"'"')]" ]]'

# ── UO. the cloud close's own session, unclaimed ──────────────────────────────
# self/features/cloud-claim-moved-cwd: the session running a cloud close began in the
# feature's checkout — its implementer — but no copy of its transcript is claimed (every line
# `gitBranch: HEAD`, and the start never pinned it: humanNetworkMap's pull-agenttooling-pr192
# was started by a vendored copy older than the pin). The close refuses before its PR, naming
# the one pin-session command, and --allow-unclaimed does not pass it; a session that began
# elsewhere draws no such refusal; once pinned, the close runs through and the capture
# selects it by that pin. The fence's profile is what makes the close ask (manifest.py get).
# set_fence_string <manifest> <key> <value> — replace one string value in the fence.
set_fence_string() {
  python3 - "$1" "$2" "$3" <<'PY'
import json, re, sys
path, key, value = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(path).read()
match = list(re.finditer(r"```json\n(.*?)\n```", text, re.S))[-1]
fence, n = re.subn(r'("%s"\s*:\s*)"[^"]*"' % key,
                   lambda m: m.group(1) + json.dumps(value), match.group(1), count=1)
assert n == 1, "no %r string in the fence of %s" % (key, path)
open(path, "w").write(text[: match.start(1)] + fence + text[match.end(1):])
PY
}
UO_SLUG="lifecycle-cloud-own"
UO_BRANCH="claude/$UO_SLUG"
UO_SID="uouououo-0000-0000-0000-000000000060"
start_unrouted "$UO_SLUG" --no-gate >/dev/null
UOWT="$(wt_path "$UO_SLUG")"
UOFD="$UOWT/self/features/$UO_SLUG"
UOSTEM="$(fence "$UOFD/README.md" "d[\"plans\"][0]")"
git -C "$UOWT" checkout -q -b "$UO_BRANCH"
set_fence_list "$UOFD/README.md" branches "[\"$UO_BRANCH\"]"
set_fence_string "$UOFD/README.md" profile cloud
printf '# review\n\nA real brief for %s. Hold the diff to the manifest.\n' "$UO_SLUG" \
  > "$UOFD/review/incomplete/$UOSTEM.md"
echo "the implementer's build" > "$UOWT/own-work.txt"
git -C "$UOWT" add -A
git -C "$UOWT" commit -q -m "$UO_SLUG: the build"
review "$UOWT" "$UO_SLUG" >/dev/null
fixture_session "$UOWT" "HEAD" "$UO_SID"
uo_head_before="$(git -C "$UOWT" rev-parse HEAD)"
: > "$GH_LOG"; : > "$GH_ARGV_LOG"
outuo="$(CLAUDE_CODE_SESSION_ID="$UO_SID" close "$UOWT" "$UO_SLUG")"; rcuo=$?
check "UOa. the cloud close run by its unclaimed implementer refuses, naming the session and the one pin-session command (got $rcuo)" \
  '[[ $rcuo -ne 0 ]] && grep -qF "is '"'"'$UO_SLUG'"'"''"'"'s implementer" <<<"$outuo" && grep -qF "manifest.py --self $UO_SLUG pin-session $UO_SID" <<<"$outuo"'
check "UOb. ... before any forge call, with nothing committed" \
  '[[ ! -s "$GH_ARGV_LOG" && "$(git -C "$UOWT" rev-parse HEAD)" == "$uo_head_before" ]]'
check "UOc. ... the stop is the claim check's own exit code, the same number in both scripts" \
  '[[ "$(sed -n "s/^CLAIM_CHECK_OWN_UNCLAIMED_RC=//p" "$UOWT/feature-close.sh")" == "$(sed -n "s/^CLAIM_CHECK_OWN_UNCLAIMED_EXIT = //p" "$UOWT/analysis/capture_planning.py")" ]]'
outuo2="$(CLAUDE_CODE_SESSION_ID="$UO_SID" close "$UOWT" "$UO_SLUG" --allow-unclaimed "not a reason")"; rcuo2=$?
check "UOd. --allow-unclaimed does not pass it, and records no reason (got $rcuo2)" \
  '[[ $rcuo2 -ne 0 ]] && grep -qF "pin-session $UO_SID" <<<"$outuo2" && [[ -z "$(fence "$UOFD/README.md" "d.get(\"allow_unclaimed\") or \"\"")" ]]'
outuo3="$(CLAUDE_CODE_SESSION_ID="$UC_COORD" close "$UOWT" "$UO_SLUG")"
check "UOe. a close run by a session that began outside the checkout draws no implementer refusal" \
  '! grep -qF "s implementer" <<<"$outuo3"'
HOME="$FAKE_HOME" python3 -B "$UOWT/analysis/manifest.py" --self "$UO_SLUG" pin-session "$UO_SID" >/dev/null
# UOh: pinned — claimed — but a second copy of its transcript cannot be read (bytes that are
# not UTF-8): the close refuses, naming the file, on its own exit code; --allow-unclaimed does
# not pass it. The copy is then taken away, as the refusal says, and UOf runs as before.
UO_BAD_DIR="$(project_dir "$TMP/uo-moved")"
mkdir -p "$UO_BAD_DIR"
printf '\xff\xfe not utf-8\n' > "$UO_BAD_DIR/$UO_SID.jsonl"
: > "$GH_ARGV_LOG"
outuo5="$(CLAUDE_CODE_SESSION_ID="$UO_SID" close "$UOWT" "$UO_SLUG" --allow-unclaimed "not a reason")"; rcuo5=$?
check "UOh. pinned but with an unreadable copy of its own transcript, the close refuses naming the file, --allow-unclaimed or not, before any forge call (got $rcuo5)" \
  '[[ $rcuo5 -ne 0 && ! -s "$GH_ARGV_LOG" ]] && grep -qF "$UO_BAD_DIR/$UO_SID.jsonl" <<<"$outuo5" && grep -qF "cannot be read" <<<"$outuo5" && [[ "$(sed -n "s/^CLAIM_CHECK_OWN_UNREADABLE_RC=//p" "$UOWT/feature-close.sh")" == "$(sed -n "s/^CLAIM_CHECK_OWN_UNREADABLE_EXIT = //p" "$UOWT/analysis/capture_planning.py")" ]]'
rm -rf "$UO_BAD_DIR"
: > "$GH_ARGV_LOG"
outuo4="$(CLAUDE_CODE_SESSION_ID="$UO_SID" close "$UOWT" "$UO_SLUG")"; rcuo4=$?
check "UOf. pinned, the same close runs through, silent about its own session (got $rcuo4)" \
  '[[ $rcuo4 -eq 0 ]] && ! grep -qF "s implementer" <<<"$outuo4" && grep -E "$REST_OPEN_CALL_RE" "$GH_ARGV_LOG" | grep >/dev/null -F "head=$UO_BRANCH"'
check "UOg. ... and the capture selects the implementer by that pin" \
  '[[ "$(pj "$UOFD/planning.json" "\",\".join(s[\"selected_by\"] for s in d[\"sessions\"] if s[\"session_id\"] == \"$UO_SID\")")" == pinned ]]'

# ── UU. a non-cloud close over a claimed session's unreadable copy ────────────
# self/features/capture-unreadable-transcripts, item 3: UOh's shape on a feature whose fence
# says profile "local", where no --own-session is asked. The session is claimed by branch,
# and a second copy of it under another project directory is not UTF-8. The close refuses,
# naming the file, on the claim check's exit 8 — as a cloud close refuses on 7 — where it
# once priced the readable copy and went on; --allow-unclaimed does not pass it. Taken away,
# as the refusal says, the same close runs through.
UU_SLUG="lifecycle-unreadable-copy"
UU_SID="uuuuuuuu-0000-0000-0000-000000000061"
start_unrouted "$UU_SLUG" --no-gate >/dev/null
UUWT="$(wt_path "$UU_SLUG")"
UUFD="$UUWT/self/features/$UU_SLUG"
review_ready "$UU_SLUG" "$UU_SID"
review "$UUWT" "$UU_SLUG" >/dev/null
UU_BAD_DIR="$(project_dir "$TMP/uu-moved")"
mkdir -p "$UU_BAD_DIR"
printf '\xff\xfe not utf-8\n' > "$UU_BAD_DIR/$UU_SID.jsonl"
uu_head_before="$(git -C "$UUWT" rev-parse HEAD)"
: > "$GH_ARGV_LOG"
outuu="$(close "$UUWT" "$UU_SLUG" --allow-unclaimed "not a reason")"; rcuu=$?
check "UUa. a local close whose claimed session has an unreadable second copy refuses, naming the file, --allow-unclaimed or not (got $rcuu)" \
  '[[ "$(fence "$UUFD/README.md" "d[\"profile\"]")" != cloud && $rcuu -ne 0 ]] && grep -qF "$UU_BAD_DIR/$UU_SID.jsonl" <<<"$outuu" && grep -qF "cannot be read" <<<"$outuu" && [[ -z "$(fence "$UUFD/README.md" "d.get(\"allow_unclaimed\") or \"\"")" ]]'
check "UUb. ... before any forge call, with nothing committed" \
  '[[ ! -s "$GH_ARGV_LOG" && "$(git -C "$UUWT" rev-parse HEAD)" == "$uu_head_before" ]]'
check "UUc. ... the stop is the claim check's own exit code, the same number in both scripts" \
  '[[ -n "$(sed -n "s/^CLAIM_CHECK_UNREADABLE_RC=//p" "$UUWT/feature-close.sh")" && "$(sed -n "s/^CLAIM_CHECK_UNREADABLE_RC=//p" "$UUWT/feature-close.sh")" == "$(sed -n "s/^CLAIM_CHECK_UNREADABLE_EXIT = //p" "$UUWT/analysis/capture_planning.py")" ]]'
rm -rf "$UU_BAD_DIR"
# Round 2: any unreadable file in this repo's own project directory refuses too, whosever it
# is; one in another repo's directory, of a session and delegate this feature does not claim,
# is a WARN line and the close goes on.
UU_REPO_BAD="$(project_dir "$UUWT")/uuuuuuuu-0000-0000-0000-0000000000bd.jsonl"
printf '\xff\xfe not utf-8\n' > "$UU_REPO_BAD"
: > "$GH_ARGV_LOG"
outuu3="$(close "$UUWT" "$UU_SLUG")"; rcuu3=$?
check "UUe. an unreadable transcript of an unclaimed session in this repo's own project directory refuses as well, naming it (got $rcuu3)" \
  '[[ $rcuu3 -ne 0 && ! -s "$GH_ARGV_LOG" ]] && grep -qF "$UU_REPO_BAD" <<<"$outuu3" && grep -qF "cannot be read" <<<"$outuu3"'
rm -f "$UU_REPO_BAD"
UU_FOREIGN_DIR="$(project_dir "$TMP/another-repo")"
UU_FOREIGN_AGENT="$UU_FOREIGN_DIR/uuuuuuuu-0000-0000-0000-0000000000fe/subagents/agent-foreign.jsonl"
mkdir -p "$(dirname "$UU_FOREIGN_AGENT")"
printf '\xff\xfe not utf-8\n' > "$UU_FOREIGN_AGENT"
: > "$GH_ARGV_LOG"
outuu2="$(close "$UUWT" "$UU_SLUG")"; rcuu2=$?
check "UUd. with the copy taken away, the same close runs through and opens its PR, though another repo holds an unreadable delegate transcript (got $rcuu2)" \
  '[[ $rcuu2 -eq 0 ]] && grep -E "$REST_OPEN_CALL_RE" "$GH_ARGV_LOG" | grep >/dev/null -F "head=$UU_SLUG"'
check "UUf. ... naming that file in a WARN line" \
  'grep -F "$UU_FOREIGN_AGENT" <<<"$outuu2" | grep >/dev/null "WARN: "'
rm -rf "$UU_FOREIGN_DIR"

# ── CD. a fence with no branches reads as the slug ────────────────────────────
# Every manifest written before this feature names its slug in `branches`, and a fence
# whose list is empty is read the same way rather than as "no branch" — the ruling in
# self/features/cloud-close/NOTES.md. Only the mode line matters here: with no branch
# declared the capture has nothing to claim by branch, and what it does about that is
# capture_planning.py's business, not this one's.
CD_SLUG="lifecycle-nobranches"
start_unrouted "$CD_SLUG" --no-gate >/dev/null
CDWT="$(wt_path "$CD_SLUG")"
set_fence_list "$CDWT/self/features/$CD_SLUG/README.md" branches "[]"
git -C "$CDWT" commit -q -am "$CD_SLUG: a fence with no branches"
outcd="$(capture "$CDWT" "$CD_SLUG" --no-push)"
check "CDa. a fence with an empty branches list is read as the slug: on-branch mode on $CD_SLUG" \
  'grep -qF "mode      on branch $CD_SLUG" <<<"$outcd"'

# ── F. forge.sh against the fake gh ───────────────────────────────────────────
# The adapter on its own (design §5): the only code that talks to the forge, over `gh api`
# REST and nothing else. Each fixture is a bare-minimum git checkout with forge.sh at its
# root — forge.sh reads the origin of the checkout it lives in, as every script here
# derives its paths from its own location.
FORGE_TMP="$TMP/forge"
mkdir -p "$FORGE_TMP"
F_OWNER_REPO="forge-owner/forge-repo"
# forge_checkout <dir> [origin-url] — a git checkout with forge.sh at its root.
forge_checkout() {
  git init -q "$1"
  cp "$HERE/forge.sh" "$1/forge.sh" 2>/dev/null
  cp "$HERE/env-profile.sh" "$1/env-profile.sh" 2>/dev/null
  mkdir -p "$1/hooks"
  cp "$HERE/hooks/env_profile.py" "$1/hooks/env_profile.py" 2>/dev/null
  chmod +x "$1/forge.sh" 2>/dev/null
  if [[ -n "${2:-}" ]]; then git -C "$1" remote add origin "$2"; fi
}
# forge_path_of <dir> — the repos/<o>/<r> its pr-find asked the forge about.
forge_path_of() {
  : > "$GH_ARGV_LOG"
  "$1/forge.sh" pr-find some-branch >/dev/null 2>&1
  grep -oE "repos/[^ ]+/pulls" "$GH_ARGV_LOG" | head -1
}
F_SPELLINGS=(
  "https://github.com/$F_OWNER_REPO.git"
  "https://github.com/$F_OWNER_REPO"
  "ssh://git@github.com/$F_OWNER_REPO.git"
  "git@github.com:$F_OWNER_REPO.git"
  "git@github.com:$F_OWNER_REPO"
)
f_index=0
for spelling in "${F_SPELLINGS[@]}"; do
  f_index=$((f_index + 1))
  forge_checkout "$FORGE_TMP/origin-$f_index" "$spelling"
  f_got="$(forge_path_of "$FORGE_TMP/origin-$f_index")"
  check "F1. origin $spelling gives repos/$F_OWNER_REPO/pulls (got '$f_got')" \
    '[[ "$f_got" == "repos/$F_OWNER_REPO/pulls" ]]'
done
forge_checkout "$FORGE_TMP/local-origin" "$ORIGIN"
: > "$GH_ARGV_LOG"
"$FORGE_TMP/local-origin/forge.sh" pr-find some-branch >/dev/null 2>&1; rcf=$?
check "F1e. a local-path origin names no forge repository: refused non-zero, with no forge call (got $rcf)" \
  '[[ $rcf -ne 0 && ! -s "$GH_ARGV_LOG" ]]'
forge_checkout "$FORGE_TMP/no-origin"
"$FORGE_TMP/no-origin/forge.sh" pr-find some-branch >/dev/null 2>&1; rcf=$?
check "F1f. ... and so is a checkout with no origin at all (got $rcf)" '[[ $rcf -ne 0 && ! -s "$GH_ARGV_LOG" ]]'

F_DIR="$FORGE_TMP/origin-1"
: > "$GH_ARGV_LOG"
outf="$("$F_DIR/forge.sh" pr-find forge/nothing-open)"; rcf=$?
check "F2a. pr-find with no open PR exits 0 and prints nothing (got $rcf, '$outf')" '[[ $rcf -eq 0 && -z "$outf" ]]'
check "F2b. ... asking for open pulls whose head is <owner>:<branch>" \
  'grep "^api " "$GH_ARGV_LOG" | grep -F "repos/$F_OWNER_REPO/pulls" | grep -F "head=forge-owner:forge/nothing-open" | grep >/dev/null -F "state=open"'
# A body that would do damage if anything on the way expanded it rather than reading it.
F_BODY="$FORGE_TMP/body.md"
F_INJECTED="$FORGE_TMP/injected"
printf '%s\n' "$VERDICT_LINE_CLEAN" "" "a \"quoted\" line, a \$(touch $F_INJECTED), a \`touch $F_INJECTED\` and a \$HOME" > "$F_BODY"
F_TITLE="a title with spaces & a \$(dollar)"
rm -f "$GH_BODY_FILE"
outf="$(GH_BODY_OUT="$GH_BODY_FILE" "$F_DIR/forge.sh" pr-open forge/feature main "$F_TITLE" "$F_BODY")"; rcf=$?
check "F3a. pr-open exits 0 and prints exactly the new PR's url (got $rcf, '$outf')" \
  '[[ $rcf -eq 0 && "$outf" == "https://example.invalid/pr/1" ]]'
check "F3b. ... having POSTed head, base and title to repos/$F_OWNER_REPO/pulls" \
  'grep -E "$REST_OPEN_CALL_RE" "$GH_ARGV_LOG" | grep -F "repos/$F_OWNER_REPO/pulls" | grep -F "head=forge/feature" | grep -F "base=main" | grep >/dev/null -F "title=$F_TITLE"'
check "F3c. ... and the body file's bytes, nothing expanded" \
  '[[ "$(cat "$GH_BODY_FILE" 2>/dev/null)" == "$(cat "$F_BODY")" && ! -e "$F_INJECTED" ]]'
outf="$("$F_DIR/forge.sh" pr-find forge/feature)"; rcf=$?
check "F2c. pr-find on a branch with an open PR prints its url (got $rcf, '$outf')" \
  '[[ $rcf -eq 0 && "$outf" == "https://example.invalid/pr/1" ]]'
outf="$(GH_API_RC=1 "$F_DIR/forge.sh" pr-find forge/feature)"; rcf=$?
check "F4a. a REST failure fails pr-find non-zero, printing no url (got $rcf, '$outf')" '[[ $rcf -ne 0 && -z "$outf" ]]'
outf="$(GH_API_RC=1 "$F_DIR/forge.sh" pr-open forge/other main title "$F_BODY")"; rcf=$?
check "F4b. ... and pr-open likewise (got $rcf, '$outf')" '[[ $rcf -ne 0 && -z "$outf" ]]'
outf="$("$F_DIR/forge.sh" pr-open forge/no-body main title "$FORGE_TMP/no-such-body.md" 2>/dev/null)"; rcf=$?
check "F4c. a body file that does not exist fails pr-open before any POST (got $rcf)" \
  '[[ $rcf -ne 0 && -z "$outf" ]] && ! grep -qF "head=forge/no-body" "$GH_ARGV_LOG"'
outf="$(GH_API_NO_URL=1 "$F_DIR/forge.sh" pr-open forge/no-url main title "$F_BODY" 2>/dev/null)"; rcf=$?
check "F4d. a POST answered with no html_url fails pr-open non-zero, printing nothing (got $rcf, '$outf')" \
  '[[ $rcf -ne 0 && -z "$outf" ]]'
"$F_DIR/forge.sh" >/dev/null 2>&1; rcu1=$?
"$F_DIR/forge.sh" pr-merge x >/dev/null 2>&1; rcu2=$?
"$F_DIR/forge.sh" pr-open forge/other main >/dev/null 2>&1; rcu3=$?
"$F_DIR/forge.sh" pr-find >/dev/null 2>&1; rcu4=$?
check "F5. no verb, an unknown verb, and a verb short of its arguments are usage errors, exit 2 (got $rcu1 $rcu2 $rcu3 $rcu4)" \
  '[[ $rcu1 -eq 2 && $rcu2 -eq 2 && $rcu3 -eq 2 && $rcu4 -eq 2 ]]'
check "F6. no call forge.sh made was gh pr, gh auth status or GraphQL" \
  '[[ -s "$GH_ARGV_LOG" ]] && ! grep -qE "$FORBIDDEN_FORGE_CALL_RE" "$GH_ARGV_LOG" && ! grep -q "graphql" "$GH_ARGV_LOG"'

# ── X6. a seeded pr.sh at template-version 4 is driven exactly as before ──────
# A consuming repo that has not hand-merged the forge adapter (README.md → "Adopting the
# forge adapter") keeps its v4 pr.sh, whose open path is `gh pr`: the close hands it the
# same arguments, stamps the url it prints, and still asks it for the merge, since 4 is
# the version with --merge-request. fixtures/pr-v4.sh is the template as it stood at 4.
X6_SLUG="lifecycle-v4"
start_unrouted "$X6_SLUG" --no-gate >/dev/null
X6WT="$(wt_path "$X6_SLUG")"
X6FD="$X6WT/self/features/$X6_SLUG"
cp "$HERE/self/tests/fixtures/pr-v4.sh" "$X6WT/self/pr.sh" 2>/dev/null
chmod +x "$X6WT/self/pr.sh"
check "X6a. the fixture pr.sh reads template-version 4" \
  '[[ "$(sed -n "s/^# template-version:[[:space:]]*\([0-9][0-9]*\).*/\1/p" "$X6WT/self/pr.sh" | head -1)" == "4" ]]'
review_ready "$X6_SLUG" "x6x6x6x6-0000-0000-0000-000000000043"
review "$X6WT" "$X6_SLUG" >/dev/null
: > "$GH_LOG"; : > "$GH_ARGV_LOG"
outx6="$(PR_AUTO_MERGE=1 close "$X6WT" "$X6_SLUG")"; rcx6=$?
check "X6b. the close over a v4 pr.sh exits 0 (got $rcx6)" '[[ $rcx6 -eq 0 ]]'
check "X6c. ... which opened the PR its own way, gh pr create against main" \
  'grep -q "^pr create --base main --head $X6_SLUG" "$GH_ARGV_LOG"'
check "X6d. ... the url it printed stamped on pr_opened with rc 0" \
  '[[ "$(last_event_field "$X6FD" pr_opened rc)" == "0" && "$(last_event_field "$X6FD" pr_opened url)" == *example.invalid* ]]'
check "X6e. ... and the merge requested once, v4 having the entry point (got $(grep -cE "$AUTO_MERGE_CALL_RE" "$GH_LOG"))" \
  '[[ "$(grep -cE "$AUTO_MERGE_CALL_RE" "$GH_LOG")" == "1" ]]'
check "X6f. ... with the cost records committed on the branch" \
  '[[ "$(git -C "$X6WT" log -1 --format=%s)" == "$X6_SLUG: cost records" && -f "$X6FD/planning.json" ]]'

# ── CC (after the merge). the merged ref is origin/<branches[0]> ──────────────
# The cloud feature merges, its checkout and BOTH local branches go — the assigned one
# and the slug-named one CBj made — so the only ref left is the remote-tracking
# `origin/claude/<slug>` the capture's push recorded. The repair capture from the primary
# reads `branches[0]` off the manifest main now carries and finds that ref.
git -C "$AT" merge -q --no-ff -m "Merge $CB_BRANCH" "$CB_BRANCH"
git -C "$AT" push -q origin main 2>/dev/null
git -C "$AT" worktree remove --force "$CBWT"
git -C "$AT" branch -q -D "$CB_BRANCH" "$CB_SLUG"
check "CC0. the premise: no local branch left, origin/$CB_BRANCH still known" \
  '! git -C "$AT" show-ref --verify --quiet "refs/heads/$CB_BRANCH" && ! git -C "$AT" show-ref --verify --quiet "refs/heads/$CB_SLUG" && git -C "$AT" show-ref --verify --quiet "refs/remotes/origin/$CB_BRANCH"'
outcc2="$(capture "$AT" "$CB_SLUG" --recapture)"; rccc2=$?
check "CCc. the post-merge capture finds origin/$CB_BRANCH as the merged ref (got $rccc2)" \
  '[[ $rccc2 -eq 0 ]] && grep -qF "merged    origin/$CB_BRANCH is an ancestor of main" <<<"$outcc2"'

echo
if (( fails > 0 )); then echo "feature-lifecycle: $fails assertion(s) FAILED"; exit 1; fi
echo "feature-lifecycle: all assertions passed"
