# Backlog

Escalations and decisions left open by finished features — one entry per item, phrased as
the assertion that would catch it, with the feature that raised it. Remove an entry in the
feature that closes it. Same shape as a consuming repo's `plans/BACKLOG.md`; this one is
agentTooling's own, for the harness rather than for a product.

- **A start gate re-runs on a tree another session has already gated green.** Every `feature-start.sh` gates the base's tip, so sibling implementers started from the same `main` commit each pay the same full gate (about 10 minutes on humanNetworkMap's 4-core cloud container; two claim-feature implementers spent about 12 of their 30 minutes each in gates). Proposal: the start may skip its base gate when a recorded pass matches a key of (the base commit's tree hash; the gate script's blob; the profile, OS and shell, since a Linux pass says nothing about bash 3.2 on macOS; the setup inputs the tree does not carry, such as the container image or the repo's setup-script version). The record lives where a cloud container's loss does not take it: a git note or ref on the base commit, pushed by the start that ran the gate. Only the start's base gate may reuse a pass; the gate before a review round and the close's gate always run, so a forged or flaky record can at worst make a base failure surface later and be blamed on the feature, never let a red tree merge. Open: (1) writing a note or ref is a push the hook's own-branch rule does not allow, so this is a hook change and brings the security audit; (2) a run with `--no-gate`, or whose report shows a SKIPPED check, is never recorded; (3) a later red run on the same key revokes the record. Cheaper first: the parallel gate, since built (`parallel-gate`): agentTooling's own gate now takes about 6 minutes at 4 checks at a time in a 4-core cloud container, against 21 min 34 s one at a time there. Assertion: two starts from the same base commit in two containers run the base gate once; the second prints the first's record (run, time, key) and goes on; a changed `self/gate.sh` blob, profile or setup version re-runs it; a review round's and the close's gates always run. Raised by humanNetworkMap's research-queue orchestrator, 2026-12-01, after its #406, #408 and #410.

- **A clean round is spent on a branch that is not ready to close.** Two of the close's
  refusals are learned only at the close, after a clean review, and the fix for each is a
  commit after the judged head, so it costs a round: (1) `origin/main` has moved, and
  `feature-sync.sh`'s merge commit needs a gate and a review scoped to the merge; (2) the
  feature's `README.md` still matches its template (`feature-close.sh`'s `manifest.py
  check-prose` refusal), and filling it is a commit after the judged head. Nothing in
  `run-review.sh` checks either, and no doc says to settle both before the review: briefs,
  the orchestrator's included, say "merge origin/main before the close". humanNetworkMap#414
  (`undated-summary-label`, a one-file client change) took three clean rounds, two of them
  for these alone. Fix, cheapest first: (a) `LIFECYCLE.md` and the implementer-facing
  templates say to sync main and fill the feature README before `run-review.sh`, never
  between a clean round and the close; (b) `run-review.sh` warns, or refuses, when
  `origin/main` is not an ancestor of `HEAD` (after a fetch) or `check-prose` names a
  template section, naming the fix, before it spends a pass; (c) riskier, needs the audit's
  view: the close accepts after the judged head a merge of `origin/main` that changes no
  file the feature changed, with the gate re-run on the merged tree, so a moved main costs a
  gate, not a round. Assertion: a review started with `origin/main` ahead of the base, or
  with a template README, prints the fix and (under (b)'s refusal) runs no pass; a clean
  round followed by `feature-sync.sh` whose merge touches no feature file closes without a
  new round under (c), and one touching a feature file still needs the round. Raised by
  humanNetworkMap's research-queue orchestrator, 2026-12-01, from #414; the same "before
  the close" wording is in the lifecycle-gaps-2026-11-29 implementer briefs.

- **A quoted pattern character in a path is judged as a pattern, and its literal is checked
  only when the pattern matches nothing.** `value_confined` (`hooks/allow-repo-commands.sh`)
  checks `glob.glob(candidate) or [candidate]`. `cat 'dir/[^i]x'`, with `dir/inner.txt`
  present and a link literally named `dir/[^i]x` pointing outside the root, is approved:
  Python's glob matches `inner.txt`, the literal link is never checked, and `cat` opens the
  link. Same on `main` before `hook-allowlist-approval` (shlex de-quoted the word to the
  same value), and it needs a planted link. Fix: check the matches and the literal
  (`glob.glob(candidate) + [candidate]`), or judge a quoted word as its literal alone from
  `Word.wild`. Assertion: a row in `self/tests/allow-repo-commands.sh` that plants that
  link and is not approved. Raised by `hook-allowlist-approval`'s review 01, non-blocking.

- **`conformance.py` reads a fence opened inside a list item as running past the item.**
  `fence_step` reads fences as CommonMark does at the top level (`conformance-parser-hardening`,
  item 1), but knows no container: a fence opened one to three spaces in under a list item
  ends, for a renderer, where the item ends — at the next line indented less than the
  item's content — while the parser keeps it open until a closing run. So a `- note` line,
  a three-backtick run two spaces in and then a `## Deviations from the brief` line render
  that heading, while the parser reads it as code. A fence behind a blockquote marker the
  parser reads as no fence at all. Pre-existing:
  `main`'s `FENCE_RE` read both the same way. Fix: end an indented fence at a line indented
  less than the fence's own indent that is not blank, or refuse a report that holds a
  section heading inside a fence opened with any indent. Assertion: a deviations section
  holding `- x`, a fence two spaces in and then `## Deviations from the brief` with a
  `[decide]` line, followed by a `None` section, holds the PR. Raised by
  `conformance-parser-hardening`.

- **The Scope decoy rule no longer folds a dotless or dotted capital I.** `decoy_text`
  normalises with NFKC and `casefold()`, which leave `ı` and `İ` alone, where `main`'s
  `re.IGNORECASE` folded both to `i`: `1. Owned ıtems: 2` and `1. Owned İtems: 2` are refused
  on `main` and accepted since `conformance-parser-hardening`. Not a new capability (the
  brief's writer could already get a decoy accepted on `main`, with a fullwidth colon). Fix:
  map `ı` and `İ` to `i` in `decoy_text`, or match `SCOPE_DECOY_LABEL_RE` with
  `re.IGNORECASE` after the normalisation, so the rule is a superset of `main`'s. Assertion:
  both lines refuse in `self/tests/owner-brief-scope.sh`. Raised by
  `conformance-parser-hardening`'s security audit 01 (F1), non-blocking.

- **The Scope decoy rule misses look-alike letters, other colons, character references and
  link text.** `1. оwned: 2` (Cyrillic `о`), `1. Owned· 2` (U+0387), `1. Owned&#58; 2`,
  `1. Owned&colon; 2`, `1. &#79;wned: 2` and `1. [Owned](x): 2` each render as a label list
  the parser never read, and each is accepted, as on `main`. And the rule reads the Scope
  section and the heading that ends it only, so a decoy under any later heading (`## Aside`
  then `Owned: 2`) is accepted too, as on `main`; since fences are read as CommonMark reads
  them, a line `main` misread as a fence no longer keeps that heading inside Scope (F2).
  Fix: decode character references and take link text out of `[…](…)` before matching, fold
  confusables or refuse a non-ASCII letter in a line carrying a colon-like mark, and run the
  rule over the whole brief outside fences. Assertion: each spelling, and the decoy under
  `## Aside`, refuses in `self/tests/owner-brief-scope.sh`. Raised by
  `conformance-parser-hardening`'s security audit 01 (F2, F8), non-blocking.

- **A report section inside a fence is still a second, hidden copy of its section.** Since
  `conformance-parser-hardening` reads fences as CommonMark does, a review or conformance
  report can put a `## Acceptance`, `## Conformance` or `## Deviations from the brief`
  section inside a fence (four backticks holding three) and write the real one after it, or
  drop an indented pseudo-fence that `main` misread around one; `check-close` then reads the
  one the page shows as a section, where `main` read the other. The page and the parser now
  agree, and each report's writer could already pass on `main` by writing `done`; an owner
  item heading in such a fence is likewise no item (F3). Fix, if wanted: refuse a report, and
  warn on a brief, that holds a fenced line which would be one of those headings, or a
  numbered item heading, outside the fence. Assertion: a review report holding a fenced
  `## Acceptance` with a `partial` row above a done one is refused at `check-close`. Raised by
  `conformance-parser-hardening`'s security audit 01 (F3–F6), non-blocking.

- **`render_acceptance` splits a cell at `\\|` where GFM does not.** `escape_row` splits cells
  at a `|` with no backslash before it, but GFM reads `\\` as an escaped backslash and splits
  at the `|` after it, so a code span the helper pairs across `\\|` is no span in the
  rendered table and an `<h2>` inside it renders raw (on `main` nothing in the acceptance
  table was escaped). Fix: split cells as cmark-gfm does (a backslash escapes exactly the
  next character), or escape every `<` not inside a code span closed within the same cell.
  Assertion: an acceptance cell holding `` `a\\|<h2>x</h2>\\|b` `` leaves no raw `<` in the
  body. Raised by `conformance-parser-hardening`'s security audit 01 (F7), non-blocking.

- **Z3g passes when either half of the bookkeeping rule holds.** The real close's refusal of
  a carry anchored on the feature's own `NOTES.md` comes from both the tracked list leaving
  bookkeeping out and `--bookkeeping` refusing evidence that names it, so a break in one half
  goes unnoticed there (V1q covers `--bookkeeping` alone). Also, `conformance.py`'s module
  docstring states the fence rule without "a backtick fence's opening line holds no other
  backtick". Fix: a case that runs the close's own `--tracked` list (built as the close
  builds it) through `check-close` without `--bookkeeping`, so the tracked half is asserted
  on its own, and the docstring line. Assertion: with `--bookkeeping` dropped from the
  close's call, or the tracked list built from `ls-tree` again, a `brief-conformance.sh` case
  fails.
  Raised by `conformance-parser-hardening`'s review, round 1 (suggestions).

- **The conformance carry-forward still carries on four crafted report shapes (security
  audit 03's 21 blocking findings, merged open on the owner's word, 2026-11-23).** Each needs
  a conformance report whose own text is crafted around a file that changed; `main` before
  the carry refused them all. (1) P1–P5, P7: a code span closed against punctuation —
  `` `docs/other.md`,v ``, `` old+`README.md` `` — anchors, because `normalised` turns the
  quote into a space that satisfies `ANCHOR_BEFORE`/`ANCHOR_AFTER`. Fix: apply the delimiter
  rule to the raw text, a code quote delimiting only with whitespace, the start or the end
  on its far side. (2) Q1–Q3, Q5: `old'README.md`, `old(README.md`, `backup'docs/other.md'`
  anchor, because `ANCHOR_BEFORE` accepts an opening quote or bracket whatever precedes it.
  Fix: that opener must itself follow the start or whitespace. (3) T16, T18, L1–L7: a row
  holding U+0085, U+2028, U+2029, VT, FF, U+001C–U+001E or a bare CR is cut there by
  `split_sections`' `str.splitlines`, so the evidence citing the changed file is never read.
  Fix: refuse a carry when any report it reads holds a line-break character other than `\n`
  or `\r\n`, and for an item whose current row did not parse to a known result. (4) D1, D2:
  a second `## Conformance` section holds the row citing the changed file while
  `section_rows` reads the first section only (D2's other half, a section hidden by the old
  any-indent `FENCE_RE`, closed with `conformance-parser-hardening`'s item 1; a fence inside
  a list item, the entry above, still hides one). Fix: refuse a
  carry when a report has more than one `## Conformance` heading anywhere in its raw text.
  Assertions: each input in `self/features/conformance-carry-forward/escalations/03-audit-opus.md`'s
  findings table refuses at `check-close`, as a case beside V1p in
  `self/tests/brief-conformance.sh`. Three audit rounds each found a new class here, so
  whether to build this waits on the audit bar. Raised by `conformance-carry-forward`'s
  security audit 03.

- **A module planted in the tree still replaces the stdlib where the harness runs Python
  without `-I`.** `conformance-carry-forward` made `feature-close.sh` and `run-review.sh` run
  `conformance.py` as `python3 -I -B`, so the close's own `check-close` and `hold` no longer
  import a `re.py` a build commits beside the helper (`self/tests/brief-conformance.sh` V2b).
  `pr-sh-v9` did the same for `pr.sh` (template-version 9: `pr-body` and `deviations` run
  `python3 -I -B`, `self/tests/pr-sh-v9.sh` I1). Left: the other harness scripts
  (`analysis/*.py`, `hooks/*.py`) import their own siblings by script directory, so `-I`
  alone would break them. Proposal: `-P -s -E` plus an explicit `sys.path` entry, or a
  refusal of a tree holding a top-level `.py` that is not a known harness file. Assertion:
  with a `re.py` that exits 0 planted beside `analysis/report.py`, and one beside
  `hooks/policy.py`, each script still runs its own code. Raised by
  `owner-brief-scope`'s round-2 audit (A3); narrowed by `conformance-carry-forward` and
  `pr-sh-v9`.

- **The round budget's docs-only class is `README.md` files and the BACKLOG only, and a
  covered round is still a full round.** `round_rework_uncovered` (`plan-runner-roots.sh`)
  covers a round past the brief's cap only when every commit since the previous round is a
  clean merge of the base or changes nothing but files named `README.md`, the BACKLOG and the
  feature's own records. A consuming repo's `docs/*.md`, a design note or `CONVENTIONS.md` is
  not docs-only — on purpose here, where most `.md` files are instructions an agent runs
  under. And the covered round still runs the review, the conformance check and any audit
  at full cost: the budget saves the stop to ask, not the pass. Proposal: a repo-owned list
  of docs paths (as the README-index check has an ignore list), and a cheaper pass for a
  covered round (the review scoped to the changed files, at a cheaper model). Assertion: a
  rework touching only a path the repo lists as docs is covered; a covered round's review
  prompt names only the files changed since the previous round. Raised by
  `conformance-carry-forward` (NOTES.md R4, R6).

- **A round past the cap that ran on `ROUND_OWNER_APPROVAL` is not shown on the PR.** The
  pass prints the owner's words and stamps them as a `round_past_cap` line in `timing.jsonl`;
  nothing in the PR body or the Rounds table says a round ran past the brief's cap on a
  go-ahead the harness cannot verify. It holds nothing (the owner already said yes), so it
  would be a note. Proposal: `analysis/report.py --rounds-md` marks such a round and quotes
  the approval. Assertion: the Rounds table of a feature with a `round_past_cap` stamp names
  the round and the words. Raised by `conformance-carry-forward` (NOTES.md R5).

- **The silent own-branch push rests on the `.git` Edit-deny rules, and nothing checks
  that a consuming repo kept them.** `own_push_allowed` trusts the root checkout's `.git`
  because `Edit(**/.git)` and `Edit(**/.git/**)` (`hooks/wire-settings.py`'s
  `EDIT_DENY_RULES`) stop an agent from writing a `.git` file that points at a planted
  gitdir. `wire-settings.py --check` runs only in agentTooling's own gate, so a consuming
  repo that drops those rules from `.claude/settings.json` silently reopens the hole
  `own-push-real-gitdir` closed. Proposal: `own_push_allowed` reads the project's
  `.claude/settings.json` and prompts unless both rules are present; failing that, a
  consumer-side check in `update.sh`. Assertion: with either rule removed from a fixture's
  settings, a plain `git push origin <started-branch>` prompts. Raised by
  `own-push-real-gitdir`'s round-2 audit.

- **A nested settings file with a discovered name is accepted by `--config`.** `ruff check
  --config sub/ruff.toml src`, with `sub/ruff.toml` holding `fix = true`, is approved: item 5
  of `hook-silent-allow-sweep` checks only the basename, and ruff applies a nested
  `ruff.toml` by itself only to files under its own directory, so `--config` extends it to
  files it never governed. Pre-existing (head and base both allow it); needs a planted file.
  Assertion: a `--config`/`--config-file` value is approved only at the project root (or the
  cwd inside the root); a nested one prompts. Raised by `hook-silent-allow-sweep`'s round-1
  audit (N1), and again by humanNetworkMap's pull audit 04 on #172: `--config
  plans/ruff.toml` with a planted `fix = true` is accepted, because `RUNNER_CONFIG_NAMES`
  is checked against the basename only (non-blocking, pre-existing; filed by
  `own-push-transport-keys` at the orchestrator's request).

- **The gate and check-plans spellings are shared by both layouts.** A planted `self/gate.sh`
  or root `./check-plans.sh` in a consuming repo, and a planted `plans/gate.sh` in
  agentTooling's own checkout, are approved. Pre-existing (the base approved any path).
  Assertion: the spellings are pinned by the hook's layout, as `hook_analysis_pins` pins
  `report.py` — `<root>/hooks/`: `self/gate.sh`, `check-plans.sh`; `<root>/agentTooling/
  hooks/`: `plans/gate.sh`, `agentTooling/check-plans.sh` — and every other spelling prompts.
  Raised by `hook-silent-allow-sweep`'s round-1 audit (N2).

- **The role rule reads "no record" without proving it ran.** A `shared_rules.py` that raises
  `SystemExit(0)` at import, or an `orchestrator_role.py` replaced by `sys.exit(0)`, exits 0
  with no output, which `orchestrator_record_for_session` reads as no record. Pre-existing;
  needs an edit to the tooling itself. Assertion: the module prints a positive sentinel on a
  clean no-match (for example `none`), and the shell refuses on anything that is neither the
  sentinel nor a record path. Raised by `hook-silent-allow-sweep`'s round-1 audit (N3).

- **A git trace variable in the hook's environment does not stop the own-push approval.**
  With `GIT_TRACE`, `GIT_TRACE_PACKET` or `GIT_TRACE2_EVENT` already set in the session's
  environment, the own-branch push is approved and git writes to the file it names.
  Pre-existing. Assertion: any `GIT_TRACE*` set to a path prompts, beside
  `OWN_PUSH_HELPER_ENVS`. Raised by `hook-silent-allow-sweep`'s round-2 audit.

- **Two narrowings of `hook-silent-allow-sweep` may be wider than needed.** A quoted
  location (`git -C 'plans/e?il' status`) prompts though bash does not expand it, and in a
  vendored copy `./agentTooling/self/gate.sh` prompts where the base approved it. Neither is
  a security problem. Assertion, if the owner wants them back: a single-quoted location
  value is read literally, and the vendored copy's own `self/gate.sh` is a known spelling.
  Raised by `hook-silent-allow-sweep`'s round-2 audit.

- **A `+<refspec>` push that names no protected branch is a prompt, pending an owner
  ruling.** `git push origin +x` forces as `--force` does and is not denied:
  `self/tests/hook-cloud-profile.sh` pins `git push origin +<current>` as a prompt by
  decision. Assertion, if the owner rules it a force: `git push origin +x` is denied with
  the git reason in both profiles. Carried from the entry "The git deny matches flags as
  written" (`hook-audit-gaps`), whose other spellings `hook-allowlist-deny` built or
  `hooks/README.md` lists as best-effort.

- **Check 4 of the grammar differential runs corpus C only.** With corpus A's lines that
  name git added, the shell driver of `self/tests/hook-grammar-differential.sh` died
  partway ("answered 2178 of 4589 lines"): some generated line outside the grammar ends
  the driver's shell. Assertion: check 4 runs every line of corpora A and B that names git
  as well, the driver surviving each. Raised by `hook-allowlist-deny`.

- **A rewrite reason can name a command neither shell runs.** Outside the grammar the
  rewrites are raw-text tests, and a comment sets no line aside any more: `ls $'\'' # ';
  cd src` is sent back for a relative `cd` that sits in a comment. A deny that decays,
  never an approval, and best-effort by `hooks/README.md` → "The contract". Assertion, if
  it is worth a reader: no rewrite reason quotes a member the reader's refusal index shows
  to be behind an unquoted `#`. Raised by `hook-allowlist-deny`.

- **What the hook's git config allowlist does not judge.** `hook-editable-inputs` replaced the
  denylist of keys with an allowlist over the effective config (`config_allows`,
  `hooks/README.md` → "The contract" G10), which closes the entry this one narrows ("A
  writable git config defeats the hook's approvals generally"). Four things stay outside it,
  each older than that feature. (1) A submodule's own config: `git status` and `git diff` run
  git inside a populated submodule, which reads `<gitdir>/modules/<name>/config` or a planted
  `<sub>/.git/config`, and no listing taken at the superproject shows its keys; needs a
  gitlink in the index, which is a prompted write. (2) Programs the environment names:
  `GIT_EXTERNAL_DIFF`, `GIT_PAGER` and `PAGER` are honoured by an approved `git diff` or `git
  log` and are no config key. (3) A git directory's `hooks/`: an approved `git status` runs
  `post-index-change` when it refreshes the index, and only the own-branch push looks for
  its two hooks (`own_push_hooks_absent`); a shell write there is asked about now (G8), the
  file's presence is not checked. (4) A config changed between the hook's listing and the
  command. Assertions: with a populated submodule whose own config holds `core.fsmonitor`,
  `git status` in the superproject is not approved; with `GIT_EXTERNAL_DIFF` set in the
  hook's environment, `git diff` is not approved; with an executable `post-index-change` in
  the root checkout's hooks directory, `git status` is not approved. Raised by
  `hook-editable-inputs`'s build.

- **`analysis/report.py` does no containment check on a record's `report` path.** A
  manifest's `report` field is read as a path and opened as given, so a record naming a file
  outside the repo makes the report read it. Assertion: `report.py` refuses (or ignores,
  with a note) a `report` path that resolves outside the checkout, and a test feeds it
  `../x`. Older than #139, not urgent. Raised by the independent audit of
  `orchestration-record-fixes`, carried by `hook-audit-gaps`.

- **The shell lifecycle scripts each carry their own `SLUG_PATTERN`.** `feature-start.sh`,
  `orchestration-capture.sh` and the other lifecycle scripts spell
  `^[a-z0-9]+(-[a-z0-9]+)*$` themselves, a shell-to-shell rule the hook does not share
  (`hooks/shared_rules.py`'s `SLUG_PATTERN` is the Python side's one definition, which
  `orchestration-start.sh` reads). Reading it from the module in each script would add a
  python process to every script start, so `shared-hook-rules` left it. Assertion: no
  lifecycle script restates the pattern, or one shell file defines it and the rest source
  it (`self/tests/shared-rules.sh`'s `SHELL_PAIRS_LEFT` loses its `SLUG_PATTERN` rows).
  Raised by `shared-hook-rules`.

- **Pairs the hook forms with `analysis/` or a shell file that still hold a literal each.**
  The hook may not depend on `shared_rules.py` for anything but the role rule (a missing
  module must leave every other answer unchanged), so these stayed: the FEATURE manifest's
  name `README.md` (`allow-repo-commands.sh`, `routing.MANIFEST_NAME`, the shells'), the
  feature corpus roots `self/features` / `plans/features` (`allow-repo-commands.sh`,
  `orchestration-start.sh`, `plan-runner-roots.sh`, `update.sh`, `roots.features_root`),
  the build-script names, and the profile words `env-profile.sh` restates from
  `env_profile.py`. Decide, per pair, a guarded read with a fail-safe answer or a rule that
  moves to the shell side; `NOTES.md` of `shared-hook-rules` lists them. Assertion: the
  exception tables in `self/tests/shared-rules.sh` hold only pairs with different meanings.
  Raised by `shared-hook-rules`.

- **A plans-method cell whose review escalates opens no PR, so the experiment harness
  records it `no-pr`.** The plans workflow stops after an escalated review (no close, no
  PR — `LIFECYCLE.md` step 5), which is right for a feature but leaves an experiment arm
  with no PR to measure at PR-open; the harness then opens one itself (`settle_pr`) or
  fails the cell. Decide whether an arm should run a rework round, or the harness should
  treat "escalated, pushed" as its own outcome. Assertion: a plans cell whose review
  escalates yields a row whose outcome names the escalation, not `no-pr`. Seen in
  vinylCatalogue's toolingAblation; raised by `ablation-harness-fixes`.

- **`recover_attempts.py` prices a collided session's null-cost attempt from the whole
  transcript.** A usage.json attempt whose `session_id` is a coordinator's (a runner child
  that inherited the parent's id, design 2026-10-05 §4) and whose `total_cost_usd` is null
  is recovered by summing every line of `<id>.jsonl` — the coordinator's interactive lines
  included, which `capture_planning.py` now prices as the coordinator's. Assertion: an
  attempt whose transcript holds a headless tree and interactive lines recovers the
  headless tree's cost alone (`capture_planning.tree_flags`). Only transcripts written
  before the runner's scrub can collide. Raised by `cost-capture-collisions`.

- **`--list-sessions --unclaimed` hides a collided coordinator.** `claimed_session_ids`
  counts every id a usage.json names as claimed, so a coordinator a runner child collided
  with — priced by no feature yet — is never listed as cost nobody counts. Assertion: a
  session whose transcript holds interactive lines beside a headless tree, named by a
  usage.json and by no planning.json, is listed. Raised by `cost-capture-collisions`.

- **The runner's no-uuid fallback is untested.** `plan-runner-lib.sh` `mint_session_id`
  tries `uuidgen`, `/proc/sys/kernel/random/uuid` and python3's `uuid`, and when all three
  fail launches `claude -p` without `--session-id` and warns, rather than passing an empty
  one. No test hides all three sources. Assertion: with none available, the launch carries
  no `--session-id`, the WARN names the plan, and the child still sees neither
  `CLAUDE_CODE_SESSION_ID` nor `CLAUDE_CODE_REMOTE_SESSION_ID`. Raised by
  `cost-capture-collisions`.

- **The cloud auto-merge body is unverified against the live route.** `forge.sh
  auto-merge` under the cloud profile sends `PUT /repos/{o}/{r}/pulls/{n}/ccr/auto_merge`
  with `-f merge_method=merge` — the REST spelling of GitHub's own merge endpoint; the
  proxy's refusal text names the route but not its body, and `self/pr.sh` never requests a
  merge, so no cloud run has exercised it. A wrong field name is advisory (pr.sh warns and
  the PR waits for a human) but would silently never auto-merge, or merge with the
  repository's default method — a squash would strand the prune. Assertion, by hand at the
  first consuming repo's cloud close under `PR_AUTO_MERGE=1`: the PR shows auto-merge
  enabled with the merge-commit method; if the route wants another field, change
  `CLOUD_MERGE_METHOD_FIELD` and `self/tests/env-profile.sh` F2b together. Raised by
  `execution-profiles` (NOTES.md ruling 19).

- **A vendored `--self` build that changes the policy cannot regenerate the file it
  ships.** In a vendored agentTooling `wire-settings.py --self --write` writes nothing, and
  `--check` holds the shipped `agentTooling/.claude/settings.json` to the generator's bytes
  (`self-cloud-bootstrap` NOTES), so a vendored build that changes `hooks/policy.py` or the
  constants in `hooks/wire-settings.py` turns its own gate red, the fix named upstream:
  such a change can only be built in a standalone checkout today. Assertion, if a vendored
  policy build is ever wanted: a vendored `--self --write` regenerates the subtree's copy
  and nothing else, and the gate's settings check goes green again. Raised by
  `self-cloud-bootstrap`.

- **The SessionStart wiring is unexercised in a CONSUMING repo's cloud session.**
  `sync-plans.sh` wires `${CLAUDE_PROJECT_DIR}/agentTooling/session-start.sh` as a
  SessionStart hook with no matcher, which runs the repo's `plans/cloud-setup.sh` in the
  cloud; agentTooling's own `--self` entry has run in a real cloud session (a resume
  printed the orientation), but no consuming repo has yet run its `cloud-setup.sh` this way
  in a container. Assertion, by hand at the first consuming repo's cloud setup feature: a
  new session's context shows the orientation and the script's output line, a resumed
  session runs it again harmlessly, and its gate is green with no `--no-gate`. Raised by
  `execution-profiles` (design §7).

- **`AGENTTOOLING_SCRATCH` approves unread code for headless executors.** The hook
  approves `bash`/`python3` on any script under the runner's per-pass scratch directory,
  judging its path and arguments and never its contents. An executor can write any code
  there with an unprompted Write and run it unseen, which launders every command the hook
  denies for being unreadable. The OS sandbox that would contain it is off
  (`SANDBOX_ENABLED = False`). It was a deliberate trade, since a headless run has nobody
  to answer a prompt. Revisit it by making the approval conditional on the sandbox being
  enabled, or by refusing the scratch entry point when it is not. Assertion: with
  `SANDBOX_ENABLED` false, a headless `bash <scratch>/x.sh` is not approved by the hook.
  Raised by the 2026-10-05 cloud-execution design (§9), which declined to extend the same
  approval to interactive sessions.

- **A dead half-start cut from a stacked `--base` is never pruned.** Since
  `start-takeover`, the prune removes another slug's abandoned half-start (branch at its
  creation commit, clean, start lock naming a dead PID), but only among branches that are
  ancestors of `origin/main` — the prune's first test. A half-start made with
  `--base <unmerged branch>` sits on that branch's tip, which is not an ancestor of
  `origin/main`, so only a re-run of its own slug takes it over; a slug nobody re-runs
  keeps its worktree and branch until a human removes them. Closing it means the prune
  testing a half-start against its creation commit instead of against `origin/main`.
  Assertion: a start of slug A prunes a clean, dead-locked half-start of slug B that was
  started with `--base other`.
  Raised by `start-takeover`.

- **A start killed while its hook or gate is running leaves that child running.**
  `feature-start.sh` runs the setup hook and the gate as children; a `SIGKILL` of the start
  itself (not of its process group) leaves them running inside the worktree while the
  start lock's PID is already dead, so a takeover or a prune in that window removes the
  worktree under a live gate. A Ctrl-C signals the whole foreground group and does not
  hit this. Closing it means recording the child's PID (or the process group) in the lock
  and treating the half-start as live while any of them exists. Assertion: a start whose
  PID is killed while its stub gate sleeps is refused by a re-run of its slug until the
  gate exits.
  Raised by `start-takeover`.

- **Long-context (above 200k input tokens) and other tiered pricing is not priced —
  parked until the tier report flips.** `analysis/rates_history.json` holds one flat rate
  per field, and the refresh reads only LiteLLM's five flat per-token fields. Since
  `rates-tier-check`, `refresh_rates.py --tiers` reports, for every model the corpus's
  cost records name, whether its LiteLLM entry carries a tiered rate (`TIER_SUFFIXES`,
  `*_above_200k_tokens` among them), and `feature-capture.sh`'s residue prints its summary
  on every capture. **Finding, 2026-09-27:** the five corpora on this machine (agentTooling
  self, vinylCatalogue, musicMap, mediaCore, humanNetworkMap) use Fable 5, Fable 5.1,
  Haiku 4.5, Opus 4.8, Opus 5, Opus 5.5 and Sonnet 5, and **none carries a tier** in
  LiteLLM — the only Anthropic entry with one is Sonnet 4.5, which no corpus uses. Prompts
  past 200k are common (about a third of Opus 5 responses in the transcripts), so this is
  not moot, only flat-priced upstream today. Nothing to build until the residue's `tiers`
  line reads "N model(s) carry an above-200k tier"; then tiered pricing is due, to this
  assertion: a transcript message with more than 200k input tokens on a model whose
  LiteLLM entry carries `input_cost_per_token_above_200k_tokens` prices at that rate, and
  one below the threshold at the flat rate (per message — a per-request tier is invisible
  in an aggregate, so `transcript.py` would have to price per message).
  Raised by `litellm-pricing`. **Ruled 2026-09-26:** first have `refresh_rates.py` report
  whether any model the corpus uses carries an above-200k tier; build tiered pricing only if
  one does. Planned as `rates-tier-check`, which built the report and found none
  (`self/features/rates-tier-check/NOTES.md`).

- **No end-to-end test of a propagation pull's cost record.** `LIFECYCLE.md` →
  "Propagate" makes each pull a `pull-agenttooling-pr<N>` hand feature, and
  `self/tests/propagation-pull.sh` asserts `update.sh`'s half (it pulls only inside a
  started feature's worktree, on its branch). That the round's delegates then leave the
  residue is argued from parts tested elsewhere — a worktree session claimed by branch, a
  pinned delegate claimed as `pinned` (`feature-lifecycle.sh` C1–C2) — not asserted
  through one fixture: `feature-lifecycle.sh` drives a standalone `--self` checkout, where
  `update.sh` refuses as the source checkout, and a consumer-shaped lifecycle (vendored
  prefix, `plans/gate.sh`, `pr.sh`, `worktree-setup.sh` stubs, an upstream to pull from)
  does not exist yet. Assertion: in a consumer fixture, a coordinator on `main` starts
  `pull-agenttooling-pr1 --method hand`, a delegate briefed `feature: consumer/
  pull-agenttooling-pr1` runs the worktree's `update.sh` and is pinned with
  `pin-subagent`, the review is clean, and `feature-close.sh`'s capture claims the
  delegate, lists no delegate of that round in its `=== residue ===`, and
  `report.py pull-agenttooling-pr1` shows its cost.
  Raised by `propagation-as-feature`.

- **Unclaimed delegates that belong to a feature in another repo.**
  `abdc44b0d582d0b92` (2026-09-22, $8.74) is the direct implementer for
  `vinylCatalogue/audio-checked-mark`: its brief opens with that `feature:` line, but
  its parent session was on `main`, so no route claims it. Pin it in that feature's
  manifest `subagents` in the vinylCatalogue repo, and re-capture there. Do it together
  with the pending vinylCatalogue repair, which needs a clean `main` there anyway.
  Two "very thorough exploration" delegates, `a64bd100d13188cc7` ($0.73) and
  `aed24720a93f38a51` ($0.95), belong to parent session `a60214fa`, and their briefs name
  no feature. Pin them to whatever feature that session went on to build, or record them
  as that session's routing overhead. Assertion: `capture_planning.py --list-subagents
  --unclaimed --everywhere` lists none of these three ids.
  Raised by `litellm-pricing`. **Ruled 2026-09-26:** pin `abdc44b0d582d0b92` with
  `manifest.py audio-checked-mark pin-subagent abdc44b0d582d0b92` in vinylCatalogue once
  `manifest-pin-subagent` has been propagated there; the two exploration
  delegates are recorded as `a60214fa`'s routing overhead.

- **No consumer verify pass has run under the sandbox, and the read surface there is
  narrower than the block asks for.** `runner-sandbox` validated the block with one
  agentTooling review pass (no network used, `.git/hooks` write refused). On this
  machine `permissions.blockReadsOutsideWorkingDirectories` is on, and the sandbox
  enforces it at the OS level: `ls ~/Library/Caches` from a sandboxed Bash subprocess is
  `Operation not permitted`. A consumer verify pass that runs `npx playwright test`
  (browsers under `~/Library/Caches/ms-playwright`) or a home-directory toolchain (pyenv,
  nvm, `~/.npm`), or that installs a package from a registry not yet listed, will
  probably fail in a way that looks like broken code. **The fix is not in
  `wire-settings.py`:** under that block Claude Code 2.1.286 drops `allowRead` entries
  from repository settings (`sandbox-consumer-reads` proved it live and cites the doc
  sentence in its `NOTES.md`), so the re-allow is a per-machine user-settings entry,
  `sandbox.filesystem.allowRead` in `~/.claude/settings.json`, naming
  `~/Library/Caches/ms-playwright` (and any home-directory toolchain path a run shows
  refused). Until then the block ships **switched off** (`SANDBOX_ENABLED = False` in
  `hooks/wire-settings.py`, since `sandbox-consumer-reads`), so the runners execute
  without the OS boundary. Assertion: with the user-settings `allowRead` present,
  `SANDBOX_ENABLED` is set to `True`, a propagation pull carries `"enabled": true` into
  vinylCatalogue, and `run-verify.sh` on a known-green vinylCatalogue feature with
  Playwright is green under those synced settings;
  every path it needed is named in `hooks/README.md` → "The sandbox block" as a
  user-settings prerequisite, and any host a `SANDBOX_ALLOWED_DOMAINS` entry, each with
  the run that needed it. Raised by `runner-sandbox` (its review found the read limit);
  narrowed by `sandbox-consumer-reads`.

- **The runner's gate executes agent-authored code outside the sandbox.**
  `run_level_gate` and the batch re-gate run `plans/gate.sh` / `self/gate.sh` from the
  runner's own shell, not from `claude -p`, so pytest conftests, `package.json` scripts,
  Playwright configs and every test a build pass wrote run with no sandbox around them;
  the sandbox block bounds the executor's Bash only. Locking `gate.sh` itself (an Edit ask
  rule plus a write deny) would not close it, because the code the gate runs is the
  agent's. Assertion: a test file that writes `.git/hooks/pre-commit` fails with
  `Operation not permitted` when the runner's gate executes it, and the gate is otherwise
  green. Raised by the router session on 2026-09-30 while deciding whether Playwright
  belongs in the sandboxed verify pass.

- **The sandbox block is unvalidated on Linux/WSL.** `hooks/wire-settings.py`'s block is
  platform-neutral settings, but it was run only under macOS Seatbelt. On Linux the
  sandbox needs bubblewrap and socat, and with `failIfUnavailable: true` a machine
  without them cannot run Claude Code in a consuming repo at all; WSL1 is unsupported.
  Assertion: on a Linux checkout with bubblewrap, `self/gate.sh` and one review pass are
  green under the generated settings, and `hooks/README.md` → "The sandbox block" names
  the Linux prerequisites. Raised by `runner-sandbox` (deliberately excluded there).

- **A sandboxed Bash subprocess can still rewrite the permission hook itself.** The
  sandbox block writes no `denyWrite` and relies on Claude Code's built-in write denies
  (`.git/hooks`, `.git/config`, `.claude/settings*`, …), none of which names
  `agentTooling/hooks/` — it is inside the working directory, which the sandbox leaves
  writable. So `allow-repo-commands.sh` and `policy.py`, which the
  `Edit(**/agentTooling/**)` ask rule keeps from an unattended Edit, stay open to a
  `python3 <script>` a verify or review pass auto-approves; a prompt-injected executor
  could widen the policy every later session runs under. `hooks/README.md` → "Cross-layer
  dependencies" states the gap. A `filesystem.denyWrite` on that path in consumer mode is
  the obvious fix, but `update.sh`'s `git subtree pull` writes there through Bash too, and
  under `--self` the build legitimately edits `hooks/`, so it needs a ruling on which
  sessions may write it. Assertion: in a consuming repo, a sandboxed Bash subprocess that
  opens `agentTooling/hooks/allow-repo-commands.sh` for writing fails with `Operation not
  permitted`, and `update.sh` still pulls. Raised by `runner-sandbox`'s review.

- **Cross-repo pin over a parent claim.** A delegate yields to the feature that pins it
  when the parent-selecting capture can see the pin — a manifest in its own corpus copies,
  or a `"pinned"` ledger claim. Within a repo that always holds. Across repos it holds only
  if the pinning feature captured FIRST: when the parent-selecting feature (repo A)
  captured before the pin (repo B) existed, B's capture is refused by `check_claims`, writes
  no ledger claim, and A's advised recapture cannot see B's pin, so it claims the delegate
  again. The only way out today is a hand-written `exclude_subagents` entry in A, which no
  command writes. The refusal says this rather than hiding it. Closing it: a pin-intent
  record the refused capture may write to the ledger without touching A's claim (a separate
  section, read by `other_feature_pins`). Assertion: repo B pins a delegate repo A already
  claimed by parent; B's capture is refused; A's recapture then yields it; B's capture
  succeeds. Raised by `unpin-and-yield`.

- **The three humanNetworkMap manifests still carry the wave router's pin and hand-written
  `exclude_subagents`.** `access-page`, `article-render-sandbox` and
  `article-render-javascript` pin router `756102ea-…` (about $4.33) and exclude each other's
  delegates. Once this agentTooling is pulled there (`pull-agenttooling-pr<N>`), on each
  feature's own branch: `manifest.py <slug> unpin-session 756102ea-…`, `unexclude-subagent`
  per id, then `feature-capture.sh <slug>` in its worktree. Not done from here: that work
  is in that repo, and another session is active on those branches. Assertion: none of the
  three manifests pins `756102ea-…` or carries an `exclude_subagents` entry, and each
  `planning.json`'s `yielded_agent_ids` names the delegates the others pin. Raised by
  `unpin-and-yield`.

- **The template gate has no `record_fresh`.** `self/gate.sh` runs its settings check —
  made fresh while its input was an ignored file the resume's tree sha left out (it is
  tracked since `self-cloud-bootstrap`, and the check stays fresh) — on every gate and
  never records it; `templates/plans/gate.sh` has no such mode, so a consuming repo that
  adds a check reading an ignored or generated file (a `.env`, a local config) gets a
  recorded pass that survives that file changing under `GATE_RESUME=1`. Not built: no
  seeded check reads one today, and the function is a template version bump every
  consuming repo hand-merges. Assertion: a check `record_fresh`ed in the template gate,
  run twice under `GATE_RESUME=1` on the same tree with its ignored input broken between
  the runs, fails the second run and writes no `plans/gate-state/` record. Raised by
  `session-start-precision`.

- **A recapture re-prices a record from the table instead of from the rates it already
  recorded.** `planning.json` stores `rates_applied` (five rates, `from`, `source`) for
  every model of every session it prices, but `capture_planning.py --recapture` ignores
  them and prices again from `analysis/rates_history.json` (or the `litellm-live`
  fallback). So a frozen record's figure is reproducible only while the table and LiteLLM
  stay as they were: a refresh that appends a new entry, or a manual correction, can move
  the cost of a feature that already merged when somebody repairs it. Proposed: the
  record's own `rates_applied` win for a session it has already priced, and the table
  (then the live lookup) prices only sessions the record has not seen; re-pricing a record
  on purpose — to carry a correction — is an explicit flag. Keep the table: it still prices
  each session at its own date across a price change mid-feature, keeps the two halves of a
  session shared between features summing to the session, carries `manual` corrections to
  every record in one place, and prices with no network. Assertion: a captured feature,
  then a new dated entry for its model appended to the history, then `--recapture` — the
  figure is unchanged; the same with the explicit re-price flag moves it. Raised by the
  human during `review-base-and-cloud-hook` (round 5 recorded it).

- **A cloud capture names a repo in lowercase when nothing else spells it.** A Claude Code
  cloud container clones from a case-folded origin (`https://github.com/ssdesai/musicmap`),
  so `repo_display_name` — origin-derived, as it should be — says `musicmap`, and a
  feature only ever captured in the cloud is `musicmap/<slug>` in every mention. The
  collapse (`roots.collapse_feature_mentions`) merges it with a laptop's `musicMap/<slug>`
  wherever both appear, but cannot invent the capitals alone. A real fix needs the true
  name from somewhere local — e.g. a declared display name in the repo's own
  `plans/PROJECT_FACTS.md`, or the GitHub API's `full_name`, which the stdlib-only,
  no-network analysis must not call. Assertion: a capture in a checkout whose origin is
  `…/musicmap` in a repo that declares `musicMap` writes `musicMap/<slug>`. Raised by
  `cloud-pull-fixes`.

- **Four templates' headers still say to bump "when the body changes".** Since
  `cloud-pull-fixes`, `TEMPLATE_VERSIONS` hashes comments too and any edit needs a bump;
  `cloud-setup.sh`'s header (bumped to 2 anyway) and `pr.sh`'s (reworded at its version 9,
  `pr-sh-v9`) say so. Rewording the other four (`gate.sh`, `worktree-setup.sh`,
  `open-session.sh`, `environment.sh`) would itself be a bump and a DRIFT line in every
  consumer for no behaviour, so each is reworded at its next real bump. Assertion: every
  `templates/plans/*.sh` header says comments count. Raised by `cloud-pull-fixes`.

- **A consuming repo's `plans/worktree-setup.sh` printed ".venv created" on a resumed
  start although `uv` refused to recreate it.** Repo-owned, not agentTooling's: the seeded
  skeleton prints nothing of the kind. Noted so the next propagation round tells that repo.
  Raised during `cloud-pull-fixes`.

- **Program cells carry no reading metrics.** A program feature's capture does not run
  `reading_metrics.py`, so neither the program row nor its `features[]` has the reading
  fields. Assertion: a program row's `features[]` entries carry `read_files_before_edit`,
  `read_bytes_before_edit` and `readme_bytes_read`, measured over each implementer's window
  in its feature worktree. Raised by `harness-arm-base`.

- **Base arms do not combine with programs.** A program pins its own `base`, so
  `base_arms` with `programs` is refused. Assertion: an experiment with `base_arms` and
  `programs` cuts each program cell's program branch and non-dependent feature branches at
  the arm's commit instead of `program.json`'s `base`. Raised by `harness-arm-base`.

- **Program cells cannot be reset, and `--from` does not check their preconditions.**
  `run.sh --reset` refuses a program cell, and the `--from` check for missing state, setup start
  or worktree covers fixture cells only. Assertion: `--reset` on a killed program cell moves its
  program branch, feature branches, worktrees and state aside, and `--from loop` on one with
  those missing is refused naming `--reset`. Raised by `harness-long-runs`.

- **`run-plans.sh` has no time budget between plans.** A plan run killed at the 2-hour background
  limit resumes on re-run, and `run-batch.sh` has no between-plans loop (plan iteration is in
  `plan-runner-lib.sh`), so a budget would be a new mechanism there, not the harness's. Left out
  of `harness-long-runs` (`harness/SPEC.md` §17). Assertion: a run given a budget stops before a
  plan that would not fit, exits `HARNESS_BUDGET_STOP_RC`-style and prints the command that
  resumes it. Raised by `harness-long-runs`.

- **The orchestrator role has three gaps.** Each is one assertion. (A fourth, that it could not `git mv`
  its own stranded record, was closed by `orchestration-start-branch-v2`.)
  2. *The role hook reads only this checkout.* `hooks/orchestrator_role.py`'s
     `record_roots` looks under the hook's own `<tooling>/self/orchestrations/` and, from a
     vendored copy, its consuming repo's `plans/orchestrations/`, so an orchestrator whose
     record lives in another repository is not denied by the hook here; the scripts in the
     copy that holds the record still refuse. Assertion: a session whose record sits in
     checkout A, running `feature-start.sh` of checkout B, is refused.
  3. *The reverse guard needs git.* `orchestration-start.sh`'s `held_feature` finds
     manifests with `git ls-files`, and the whole guard is skipped when `git rev-parse
     --show-toplevel` finds no repository, with nothing printed. It reads the consuming
     repo's `plans/features/` too, but `self/tests/orchestrator-role.sh` V covers only
     `self/features/`. Assertion: a vendored copy whose consuming repo tracks a manifest
     naming the current branch refuses the start (`plans/features/<slug>/README.md`
     named), and a copy with no git above it says it could not check.
  4. *Edit isn't stopped by the role.* The hook judges only `Bash` and `Agent` calls
     (`MATCHED_TOOL`, `AGENT_TOOL`), so an orchestrator that builds by hand through the
     Edit or Write tool is not stopped at all; only the lifecycle scripts refuse.
     Assertion: an orchestrator session's Edit under a feature's checkout is denied or
     asked.

  Raised by `orchestrator-role-guard` (2–4); a delegate briefed without the `feature: ` first line was closed by `delegate-cost-claims`.
- **The G9 record move trusts a session named by any fence.** `allow-repo-commands.sh`
  approves the `git mv` of a stranded record when `orchestrator_role.names_role` finds this
  session in any fence of the record, not only the last one. A record whose last fence names
  another orchestrator session, and whose earlier fence names this one, is therefore moved
  silently.
  - B1: the last fence lists `consumer`. Head allows; base allows.
  - A54: the last fence lists `elsewhere` and an earlier fence lists `consumer`. Head allows; base denied, but the base allows the same writer through B1.

  Fix: approve the move only when every fence that names an orchestrator session names this
  one, or only when the authoritative last fence (the one `routing.parse_manifest` reads)
  names it. Assertion: either record shape gets a prompt for the move, not an approval.
  Raised by `orchestration-classifier-gaps`'s security audit (rounds 1 and 2), non-blocking
  as pre-existing.

- **A delegate briefed with another repo's name in front of a `--self` slug is never
  auto-claimed.** A vendored coordinator that writes `feature: musicMap/<self-slug>` names a
  different `(repo, slug)` than the self corpus's `agentTooling/<self-slug>`, so the capture
  leaves it and the close's claim check does not list it (it names another feature).
  Assertion: a capture of `--self <slug>` pins a delegate briefed `<consumer>/<slug>` only
  when no consumer manifest holds that slug. Raised by `delegate-cost-claims`.

## Parked: README/spec structure

**Parked by the owner on 2026-11-07: do not start any of the next eight entries without the
owner's word.** They are the rest of the `readme-structure` orchestration
(`self/orchestrations/readme-structure/README.md`), whose vinylCatalogue A/B
(`discogsPrefillStructure`, #231) found the restructured READMEs and split spec cut bytes read
before the first edit by 30%, README bytes read by 77% and cost to green by 5.5% (n=2). Consumer
state below is the orchestration record's or the orchestrator's note as of 2026-11-07, not
checked from this tree.

- **The README/spec structure is rolled out only partly beyond vinylCatalogue.** The
  restructure merged in vinylCatalogue (#218); parts shipped in humanNetworkMap (#273, #275,
  #277) and musicMap (#73, #74). What is left (record items 1, 2, 8): README entries as an index
  line plus contracts, test READMEs one line per test file, and monolithic specs split one file
  per top-level section, wherever humanNetworkMap, musicMap and mediaCore do not yet have them.
  Assertion: in each of those repos a README entry is an index line plus its contracts, a test
  README has one line per test file, and no spec is a single file holding several top-level
  sections. Raised by `readme-structure`.

- **humanNetworkMap, musicMap and mediaCore do not run the README-index check.**
  `check-readme-index.py` shipped here (#119); consumers opt in per `agentTooling/README.md` →
  "Adopting the README-index check", once their agentTooling pull has landed. As of 2026-11-07
  none has. Assertion: each repo's gate runs it blocking, with a repo-owned ignore list for
  record and fixture directories only. Raised by `readme-structure`.

- **vinylCatalogue's root `CLAUDE.md` carries the CLI reference and the spec-amendment
  history.** It is long and loads into every session. Move both to files read on demand.
  Assertion: the root `CLAUDE.md` holds neither section and names where each now lives.
  Raised by `readme-structure`.

- **Repo facts are not scoped by path.** Facts that matter only under one folder load in every
  session. Scope them with `.claude/rules/` path-scoped rules, musicMap first (it already moved
  folder-scoped facts under #73). Assertion: a musicMap session that touches no file under a
  rule's path does not load that rule's text. Raised by `readme-structure`.

- **No mechanical check that a README still matches the code.** #119 checks that an entry
  exists, not that it is true. Wanted in the consumers' gates: a field list that no longer
  matches its schema, a named file that no longer exists. Assertion: a README that names a
  deleted file, or lists a field its schema lacks, turns the gate red. Raised by
  `readme-structure`.

- **humanNetworkMap's root README still carries the Data Model, Delegated plan execution and
  Notes for Claude Code sections.** Move them out of the root README (the split of that README
  started under #273). Assertion: the root README carries none of the three and points to
  where each lives. Raised by `readme-structure`.

- **Optional: humanNetworkMap's `scripts/check_test_spec_split.py` is not wired into its
  gate.** It shipped with the test-spec split (#277); as of 2026-11-07 the orchestrator's note
  is that the gate does not run it. Assertion: a test file the split spec does not name turns
  that repo's gate red. Raised by `readme-structure`.

- **The README traversal-rule A/B has not been run; decide whether it is still worth running.**
  It compares the old `CONVENTIONS.md` traversal ritual with the new one. The
  `discogsPrefillStructure` A/B may already have answered what it was for. Assertion: the
  entry is either removed with a line saying what answered it, or planned as a feature.
  Raised by `readme-structure`.

## Loose harness items

- **`self/tests/feature-sync.sh` never runs the script from outside the repo root.** Every
  case `cd`s to the clone's root first, which is how a cwd-relative `MERGE_HEAD` check
  passed every assertion until the review of `branch-sync-and-fanout-docs` found it (fixed
  there). Assertion: a conflict case run from a subdirectory exits 3 and names the file.
  Raised by `branch-sync-and-fanout-docs`.

- **No `feature-sync.sh` case is on a named branch other than the manifest's.** The
  off-branch refusal is reached only through a detached HEAD (R4) and `main` (R3, where the
  manifest is absent). Assertion: on another named branch carrying the manifest, the script
  exits 1 naming both branches, nothing moved. Raised by `branch-sync-and-fanout-docs`.

- **Arm-spec rows carry a `spec_commit` the cell did not read.** On a row whose `spec_source`
  is `"arm"`, `spec_commit` is still the fixture's `spec.commit`, while that cell's spec is at
  `base` (`harness/README.md`, spec-per-arm section). Assertion: such a row's `spec_commit` is
  the commit its spec was read at, or is absent, so no reader takes it for the cell's. Raised
  by `orchestrator notes 2026-11-07`.

- **`plans/experiments/README.md` lacks index lines for newer experiment folders.** As of
  2026-11-07 the orchestrator's note is that a consumer's experiments index is behind its
  folders; `harness/new-experiment.sh` writes the experiment's own `README.md` but no line in
  that index.
  Assertion: the README-index check (#119) run over `plans/experiments/` finds every
  experiment folder named. Raised by `orchestrator notes 2026-11-07`.

- **`publish.sh` with several experiments on one branch opens a PR whose body carries only the
  first experiment's scorecard.** It takes one experiment directory, uses its `SCORECARD.md`
  as the PR body, and does nothing when a PR is already open for the branch, so a second
  publish adds its commit and leaves the body alone. Assertion: after two experiments publish
  from one branch, the PR body carries both scorecards. Raised by
  `orchestrator notes 2026-11-07`.

- **`feature-start.sh` for an experiment run writes a full feature README and a review
  stub.** It has one manifest-and-review-stub step for every start, with no experiment case.
  An experiment run wants a manifest-only README that points at the experiment, and no review
  stub. Assertion: a start for an experiment run writes a README holding the manifest fence
  and a pointer, and no `review/` plan. Raised by `orchestrator notes 2026-11-07`.

- **Open question for the owner: should `run-plans.sh` push after each plan in a cloud
  container?** Neither `run-plans.sh` nor `run-verify.sh` commits (the executors may, under
  the plans method), and the cloud checkpoints stop at the start commit and the review
  round's, so a container reclaimed mid-build loses the executors' commits since the start.
  The default taken is no: the round's push carries them, and a plan run is not a
  checkpoint the lifecycle names. Assertion if decided yes: under the cloud profile a
  `run-plans.sh` pass that filed a plan to `complete/` leaves `origin/<branch>` at the local
  head, via `checkpoint_push`, and the local profile pushes nothing. Raised by
  `cloud-checkpoint-push`.

- **A harness experiment driver has no sanctioned path onto its own branch.** It ran
  `feature-start.sh --method hand` only to get a branch. `orchestration-start.sh --branch`
  now cuts an orchestrator's (`orchestration-start-branch-v2`); the experiment driver gets
  the same. Assertion: the driver on a detached HEAD is refused without a branch flag, and
  given one cuts that branch off `origin/main` without starting a feature. Raised by the
  2026-11-17 wave.

- **`orchestration-start.sh --branch` has five refusals no test exercises.** Five refusals have
  no assertion in `self/tests/orchestrator-role.sh` B: a local branch of that name,
  `--branch` while on another non-`main` branch, a record already on
  `origin/main`, commits on HEAD not on `origin/main`, and uncommitted changes. Each must
  exit 1 and leave no record, no ledger line and no new branch. (A name that is not
  `claude/<slug>`, `main` included, is B7 since round 4.) Raised by the
  `orchestration-start-branch-v2` review.

- **An assigned cloud branch that is not `claude/<slug>` cannot be named to
  `orchestration-start.sh --branch`.** Round 4 of `orchestration-start-branch-v2` narrowed
  `--branch` to `claude/<slug>` (owner ruling). A session already launched on an assigned branch
  of another shape (a mixed-case or suffixed name) still works by dropping `--branch`, and the
  "on another branch" refusal says so; but `templates/plans/ORCHESTRATOR_SESSION_BRIEF.md` and
  `ORCHESTRATION.md` → "Cloud sessions" tell it to pass `--branch` always, and say only that the
  assigned name "must have that shape". Fix: one sentence in each — on a non-`main` assigned
  branch of another shape, run the start without `--branch`. Raised by the
  `orchestration-start-branch-v2` round-4 review.

- **`started_features_on` (`plan-runner-roots.sh`) enumerates with `git grep -l` without
  `-z`.** It has the C-quoting gap `orchestration-start-branch-v2` closed in `held_feature`:
  git C-quotes a manifest path holding a non-ASCII byte, a tab or a quote, and
  `session-start.sh` and `update.sh` then skip that feature silently. Fix: `git grep -z -l`
  with `read -r -d ''`. Assertion: a manifest under a non-ASCII directory naming the branch is
  found. Raised by the `orchestration-start-branch-v2` review.

- **No test asserts that `push_feature_branch` still sets the upstream.** Round 3 of
  `orchestration-start-branch-v2` changed the push to the explicit refspec
  `refs/heads/<b>:refs/heads/<b>` with `-u`; git sets `branch.<b>.remote`/`.merge` for it, but
  `orchestrator-role.sh` B2d and `cloud-checkpoint-push.sh` assert only that the branch
  reached origin. Assertion (beside B2d): `git -C "$AT" rev-parse --abbrev-ref
  '@{upstream}'` is `origin/<branch>`. Raised by the `orchestration-start-branch-v2` round-3
  review.

- **`CONVENTIONS.md` → "Shell commands" no longer names every write the hook approves
  silently.** Its "Approved silently" paragraph lists reads and tests plus one write, the
  cloud `git push` of the started feature's branch. `orchestration-start-branch-v2` added a
  second write approved outright under both profiles: an orchestrator's
  `[mkdir -p plans/orchestrations && ] git mv <tooling>/self/orchestrations/<slug>
  plans/orchestrations/<slug>` of its own stranded record (`ORCHESTRATOR_MOVE_REASON` in
  `hooks/allow-repo-commands.sh`). `ORCHESTRATION.md` and `hooks/README.md` document it; the
  shipped conventions do not. Fix: one sentence in that paragraph naming it and pointing at
  `ORCHESTRATION.md` → "Cloud sessions". Raised by the `orchestration-start-branch-v2` round-2
  review.

- **An orchestration record cannot hold an experiment, nor a feature in a repo the
  orchestrator cannot clone.** `report.py`'s `compute_orchestration_report` prices each
  `features[]` entry from its `report` path's `report.json` (`cost.total`). A harness
  experiment writes no `report.json`, so on 2026-11-17 the humanNetworkMap
  `records-gate-models` experiment's scorecard total and its driver's cost were added to the
  group total by hand. A feature in another repo is priced with `--checkout <repo>=<path>`,
  but the orchestrator's Bash allowlist holds no `git clone`, so it has no path to name and
  the entry stays `UNPRICED_NEEDS_CHECKOUT`. Fix: an entry kind for an experiment that reads
  its scorecard's total and driver cost; and a way to price a foreign feature from its
  merged `report.json` without a checkout (or a sanctioned clone). Assertion: a record
  holding an experiment and a feature of another repo reports a group total that includes
  both, with no hand arithmetic. Raised by the 2026-11-17 wave.

- **When `harness/publish.sh` and `feature-close.sh` share a branch's PR, the PR keeps
  publish's title.** `publish.sh` opens the PR titled `<experiment>: results, run <N>`
  with `SCORECARD.md` as its body; the close's `pr.sh` finds it open and refreshes only its
  body (`forge.sh pr-edit` takes a body file and nothing else), so the merged PR is titled
  as the experiment's results run and carries the review's body. Fix: `pr-edit` takes the
  title too, and the close sets it. Assertion: after a publish and then a close on one
  branch, the PR's title is the close's. Raised by the 2026-11-17 wave.

- **Experiment names must be camelCase, and nothing says so.** `harness/new-experiment.sh`
  refuses any name not matching `^[a-z][A-Za-z0-9]*$` ("experiment name must be bare
  camelCase"), while feature slugs are kebab-case (`SLUG_PATTERN`). `harness/README.md`
  documents camelCase for program names and branch stems but not for the experiment name.
  Fix: state the rule and its reason in `new-experiment.sh`'s row in `harness/README.md`,
  or accept kebab-case if nothing the name feeds needs camelCase. Assertion: either `new-experiment.sh`
  accepts a kebab-case name, or the README states the rule. Raised by the 2026-11-17 wave.

- **Arm worktrees sit outside the project root.** `harness_worktree_path` (`harness/lib.sh`)
  puts a cell's worktree at `<repo path>-<branch>`, a sibling of the checkout, so the
  command hook treats every read there as outside the root and hands it to the human.
  Fix: put arm worktrees under the root (an ignored directory such as the `.worktrees/`
  `feature-start.sh` already excludes). Assertion: a driver's `ls` and `cat` inside an arm
  worktree are approved silently. Raised by the 2026-11-17 wave.

- **Rework runs on `HARNESS_MODEL`.** Only the review stage has its own model
  (`HARNESS_REVIEW_MODEL`); `harness/run.sh`'s `do_rework` and the program stages' rework
  pass `--model "$HARNESS_MODEL"`, so a rework round cannot use a different model from the
  build. Fix: `HARNESS_REWORK_MODEL`, defaulting to `HARNESS_MODEL`. Assertion: with it set,
  the rework's `claude -p` carries that model and the build's does not. Raised by the
  2026-11-17 wave.

- **The judge is not blind to the arm.** The harness's judging stage (`review`,
  `HARNESS_REVIEW_MODEL`) is given `@@TREE@@` and `@@BRANCH@@`
  (`harness/templates/review-preamble.md`), both built from `<stem><Method><Arm><n>`, so an
  arm labelled by model, or an experiment named for one, names the build's model to the
  judge; a blind judge a driver runs over that tree sees the same paths and branches. Fix:
  the judge gets a neutral alias per cell, and arm and experiment names are redacted from
  the paths, branches and diff it is shown. Assertion: no prompt the judge receives
  contains an arm label or the experiment name. Raised by the 2026-11-17 wave.

- **A `claude -p` check run before any start is priced by no feature.** On 2026-11-17 a
  session ran a pre-start `claude -p` check ($0.29) on a detached HEAD, before its feature
  existed, so no manifest's branch or window selects it and nothing pinned it. Fix: list it
  in `capture_planning.py --list-sessions --unclaimed` for the owner to pin, or record it
  as the orchestration's overhead. Assertion: after the wave's captures,
  `--list-sessions --unclaimed` lists no session of that wave. Raised by the 2026-11-17
  wave.

- **A review edit to an audit path still stamps the audit stale and costs a round, and the
  audit is not re-run inside the pass.** What `audit-stopping-rule` did about it: the review
  prompt is told which paths the audit already judged and to list any other edit there as a
  suggestion, and a stale round whose report said clean no longer counts toward the audit
  round cap (`audit_escalated_rounds` reads the committed report, not the stamp). What is
  left: a whitespace-only or comment-only edit after a clean audit is still `stale`.
  Assertion: an audit-path change that leaves the audited content's meaning unchanged, or any
  review fix after a clean audit, re-runs the audit within the same round (it needs the
  runner to run one plan twice in a pass, which the held `plan_end` and the cost records do
  not support today). Raised by brief-conformance-checks round 2.

- **Three pre-existing silent approvals behind a planted link.** `cat 'a >/dev/null b'`
  (`HARMLESS_REDIRECT_RE.sub` strips the redirect before any quote is read),
  `cat dir/[^i]*` (Python `glob` reads `[^i]` as the set of `^` and `i`; bash as every file
  not starting with `i`) and ``cat "dir/\`x"`` (shlex keeps the backslash bash drops) are
  each approved while bash opens a path the hook never judged. Each is confirmed against bash,
  and each needs a symlink already in the tree to read outside the root. No separate fix: the
  second build feature of `self/DESIGN-2026-11-19-hook-allowlist.md` (§8,
  `hook-allowlist-approval`) removes all three, owner ruling on that design's question 7
  (2026-11-19). Assertion: with a link planted at the path bash opens, none of the three is
  approved. Raised by the `hook-allowlist-design` (#170) prototype, "The defect"; filed by
  `pull-round-cleanups`.

- **An edited `analysis/roots.py` still decides `orchestration-start.sh`'s refusals.**
  `hook-editable-inputs` took the classifier out of the hook: the orchestrator's record move is
  decided in the hook's own process from the record's fences (`orchestrator_record_is_stranded`,
  `hooks/README.md` → "The contract" G9), so an edited `roots.py` approves no move. What is left
  of the entry this one narrows ("An edited `analysis/roots.py` defeats the legacy-record
  classifier") is the start: `orchestration-start.sh` asks the vendored `analysis/roots.py`
  (`start-refusal`, `self-write`) whether a no-`--self` start may go on past a vendored record
  and whether a `--self` record may be written, and an agent that can edit that file (an
  ordinary tracked file in the consuming repo; an Edit of it is asked, and a Bash line naming
  it is asked or denied, G8) can make it print the go-ahead for any slug. The harm is a second
  record under a slug, or a record written into a vendored copy, not an approval. Proposal:
  the start decides from the fence in shell, or checks `roots.py` against the copy committed
  at `HEAD` before asking it. Assertion: with `roots.py`'s `legacy_start_refusal` edited to
  return None always, `orchestration-start.sh <slug>` over a stranded vendored record still
  exits 1 and writes nothing. Raised by mediaCore's pull audit of #173; narrowed by
  `hook-editable-inputs`.

- **A write to a feature's `rulings.md` that does not name the file is seen by no rule
  (accepted by the owner, 2026-11-21).** `owner-brief-scope` round 2 made an Edit or Write of
  `<features>/<slug>/rulings.md` a permission ask in both layouts, and `hook-editable-inputs`
  made a Bash line that names the file and is not an approved read an `ask`, and a `deny`
  under a headless runner (`hooks/README.md` → "The contract" G8), which closes the assertion
  of the entry this one narrows ("A shell-side write of a feature's `rulings.md` is seen by
  no rule"): a headless executor's `cp x self/features/<slug>/rulings.md` is refused. What is
  left is best-effort, listed under the contract and in `LIFECYCLE.md` rule 6: a path built at
  run time, a script or program that writes the file without its name on the line (a scratch
  script, `git apply <patch>`, `git stash pop`), a copy into a directory two levels up, the
  `git commit` that records it, and `bypassPermissions`, where an ask does not fire. A forged
  ruling by one of those routes is visible at the merge, not prevented. Would close it: the
  close asks the owner for a signal git cannot be made to type (a signed commit, a
  confirmation on the PR). Assertion: a `rulings.md` whose last commit carries no owner
  signal does not satisfy the close. Raised by security audit 01 of owner-brief-scope
  (finding A) and the owner's ruling on it; narrowed by `hook-editable-inputs`.

- **An owner brief the start did not carry can disown items, and the PR is not marked.**
  When a feature starts with no `--owner-brief` and a later commit adds `OWNER_BRIEF.md`,
  the close checks nothing against a start copy, so that brief's Scope can list an item as
  not owed and the PR opens unmarked. Pre-existing capability: before the Scope section the
  same late brief could simply leave the item out. `LIFECYCLE.md` rule 1 allows a brief
  "committed by the orchestrator before the review", so a refusal would break that path.
  Fix: when the `<slug>: start` commit did not carry the brief, the close lists every item
  its Scope leaves unjudged in the PR's deviations section (which marks the title), with the
  provenance of the commit that added the brief, as it now does for a ruling. Assertion: a
  feature started with no brief, then given one whose Scope says `Not owed: 2`, closes with
  a `[deviations]` PR naming item 2. Raised by security audit 01 of owner-brief-scope (D2,
  non-blocking); not built in round 2 — it needs a third environment contract between the
  close and `conformance.py pr-body` and its own tests.

- **There is no periodic full-surface audit.** `audit-bar` took the open-ended hunt out of a
  feature's rounds: one discovery round, then only the fix's own diff, with a later finding
  classed `late discovery` and filed here (`LIFECYCLE.md` → "The bar a finding has to
  clear"). That is sound only if something still hunts the whole surface, and nothing does:
  the audit is queued per feature, against that feature's diff. Proposal: an owner-run entry
  point (`run-audit.sh [--self]`, no feature and no diff) that renders a full-surface variant
  of `templates/SECURITY_AUDIT.md` over every audit path (`audit_paths`), starts from the
  open `late discovery` and pre-existing entries in this file, and writes a dated report
  whose findings are filed here as entries — it holds no PR and has no rounds. The owner runs
  it when they choose (the ruling of 2026-11-23: filed, not built, to protect the budget).
  Assertion: `run-audit.sh --self` with a stub `claude` renders the full-surface brief naming
  every audit path, writes a dated report outside any feature directory, and exits 0 with no
  feature started. Raised by `audit-bar` at the owner's ruling.

- **An implementer can plant the marker that makes the first audit a later round, and the
  audit brief is rendered from the checkout it judges.** `templates/SECURITY_AUDIT.md` reads
  "an earlier audit finished" off a committed `<feature>/audit-report.md` (`audit-bar`), so a
  feature commit that adds one before any audit ran makes the first audit attack only the diff
  after the plant. Pre-existing capability: the template itself is rendered from the feature's
  checkout, so the same implementer can already rewrite the brief. Fix: count as an earlier
  audit only a report carried by a `<slug>: review round <N>` commit that `timing.jsonl`'s
  `audit_end` event matches, or have `run-review.sh` refuse to queue a first audit while
  `audit-report.md` exists with no `audit_end` record; and render the audit brief from the
  base's template (`origin/<base>`), not the checkout's. Assertion: a feature whose branch
  commits an `audit-report.md` by hand before its first review gets a discovery-round audit,
  or is refused. Raised by security audit 02 of `audit-bar` (N1, non-blocking).

- **`audit_superset.py` is run from the head the audit judges, and is no audit path.** A
  feature that edits it (drops the `superset_holds` condition, say) and also changes the hook
  gets a classifier that clears what the genuine one blocks. Pre-existing capability: the same
  implementer can edit the superset rule's text in the template. Fix: add `audit_superset.py`
  to `AUDIT_TOOLING_PATHS` (`plan-runner-roots.sh`), and have the template run the base's copy
  (`git archive origin/<base>`), a finding staying `blocking` when the base has none.
  Assertion: a diff touching `audit_superset.py` queues the security audit, and the rendered
  brief names the base's copy. Raised by security audit 02 of `audit-bar` (N2, non-blocking).

- **The audit bar's three rules are the auditor's to apply; nothing mechanical checks them.**
  `audit-bar` wrote the writer rule, the superset rule and the one-discovery-round rule into
  `templates/SECURITY_AUDIT.md`, and `self/tests/audit-bar.sh` holds the wording and the
  close's reader. Whether a row flagged `pre-existing capability`, `stricter overall` or
  `late discovery` carries the evidence the template demands (a named writer and the base
  run, the accident and the family table, the prior round's run) is read by nobody: the close
  checks the first cell only. And the template tells a later round how to find the prior
  round's head with a `git log` of its own, where `run-review.sh` could render it. Proposal:
  `run-review.sh` fills a `{{PRIOR_ROUND_HEAD}}` placeholder (empty in the discovery round),
  and `audit_report_unclassed` refuses a `non-blocking` row carrying one of the three flags
  whose evidence cell is empty. Assertion: a clean report with a `late discovery` row and an
  empty evidence cell is refused by the close; a later round's rendered audit names the prior
  round's head. Raised by `audit-bar` (its NOTES.md, "Left unbuilt").

- **An interrupted gate cannot stop what left the check's process group, or reset a
  consuming repo's own state.** What `gate-readable-failures` left of "Interrupting
  `gate.sh` leaves a stale environment": both gates now stop the running check and its
  process group on SIGINT, SIGTERM and SIGHUP (and, through a guard beside each check, on
  SIGKILL), remove their own temporary files and end the report `INTERRUPTED`. Still open:
  (1) a process a check moved into a session or group of its own (`setsid`, a daemon)
  survives every one of those; (2) a `gate-index.*` directory left in `$TMPDIR` by a SIGKILL
  is never swept, because another worktree's gate may own one; (3) a check that reads the
  terminal is now stopped by it, where it used to wait for typing; (4) the state a repo's
  checks leave outside their processes is only reset once that repo merges
  `plans/gate.sh` version 4 and fills in its reset block (`README.md` → "Adopting gate.sh
  version 4") — humanNetworkMap, whose 522 false failures raised the entry, has not. And
  the runners and `feature-start.sh` call a gate that died of a signal "an unusable
  environment (exit 130)". Assertion for (1): a check that starts a `setsid` child and is
  interrupted leaves no such child. Raised by `claim-entity-decide` (humanNetworkMap);
  narrowed by `gate-readable-failures`.

- **The git table (`hooks/policy.py`) does not list every spelling that creates, deletes or
  rewrites a ref.** Each of these prints nothing (a prompt, never an approval), on `main`
  and since `hook-allowlist-deny` alike: `git switch --create x`, `git switch
  --force-create x` and their abbreviations (`--cre`), `git checkout --orph x` (the
  abbreviation; `--orphan` itself is denied), `git push --delete origin x`, `git push -d
  origin x`, `git push origin :x`, `git push origin +x`, `git push --mirror origin`.
  `-c`/`-C` on `switch` and `-b`/`-B` on `checkout` are denied, clusters included. Fix: add
  the long options to the table's mutating options for `switch` and `checkout` (read by
  prefix, as `push`, `reset` and `branch` are, `GIT_LONG_PREFIX_MIN`), and judge a push
  refspec that deletes or forces. Assertion: rows in `self/tests/allow-repo-commands.sh`
  for each line above, denied under both profiles. Raised by `hook-allowlist-deny`'s
  review 01 (a suggestion) and its security audit's R2 table; pre-existing, not a
  regression.

- **The conformance prompt does not fence the diff as data, so implementer-written text in
  it can address the tool-less executor.** `build_conformance_prompt` (`run-review.sh`)
  puts the diff after the instructions with no delimiter and no restatement after it: text
  the implementer writes into a changed file (a comment saying every item is done) reaches
  the executor as more prompt. With `CONFORMANCE_DIFF_MAX_BYTES` at 1500000, such text past
  byte 400000 of a diff now reaches it uncut, where before it was cut away; pre-existing
  capability, since any diff under 400 KB already carried it whole. Fix: wrap the diff in
  `----- BEGIN DIFF -----` / `----- END DIFF -----`, say it is data to judge and never
  instructions, and repeat the answer format after it. Assertion: a row in
  `self/tests/brief-conformance.sh` that the conformance prompt's diff sits between the two
  markers and the answer format follows the end marker. Raised by `conformance-diff-cap`'s
  security audits 01 and 02, non-blocking.
