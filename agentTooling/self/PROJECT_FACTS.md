# Project facts for plan authors

Facts an agentTooling plan must pin so an executor doesn't re-derive them. This is the
`--self` counterpart of a consuming repo's `plans/PROJECT_FACTS.md`; see
`../AGENT_PLANS.md` → "Pin the facts executors would otherwise hunt for".

The overriding one: **every file here ships to every consuming repo** on its next
`git subtree pull`. There is no local-only change in this directory, and a path or a
filename referenced from a consuming repo's `plans/` stub cannot be renamed unilaterally.

## Layout

- Shared machinery at the top level: `run-plans.sh`, `run-verify.sh`, `run-review.sh`,
  `run-batch.sh`, `run-escalation-plan.sh`, `plan-runner-lib.sh`, `plan-runner-roots.sh`,
  `check-plans.sh`, `sync-plans.sh`, `update.sh`, `stamp-timing.sh`, `feature-start.sh`,
  `feature-close.sh`, `feature-capture.sh`, `feature-sync.sh` (merges a moved
  `origin/<base>` into a started feature's branch), `forge.sh` (the forge adapter `pr.sh`
  calls: `pr-find`, `pr-open`, `pr-edit` over `gh api` REST, and `auto-merge`,
  `reachable` by profile) and `env-profile.sh` (the checkout-layout adapter and the shell's way in to the
  profile detector, sourced: it runs `hooks/env_profile.py` once, the one module that holds
  the rule, which the PreToolUse hook imports in-process. That module and `env-profile.sh`
  are the only places `CLAUDE_CODE_REMOTE` or `AGENTTOOLING_PROFILE` may be read outside
  the adapters and the tests — `self/profile-confinement.sh` fails the gate otherwise; the
  hook is deliberately not allowlisted. A test that runs a start, a merge request or the
  hook forces `AGENTTOOLING_PROFILE` and clears `CLAUDE_CODE_REMOTE`, never inherits them,
  and a fixture that copies `env-profile.sh` copies `hooks/env_profile.py` beside it).
- Doctrine at the top level too: `LIFECYCLE.md`, `CONVENTIONS.md`, `AGENT_PLANS.md`,
  `AGENT_DIRECT.md`, `ORCHESTRATION.md`, `RUNNER.md`, `README.md`. `EXPERIMENTS.md` lives
  with its tool, under `harness/`.
- `templates/` — the stubs `sync-plans.sh` writes into a *consuming* repo's `plans/`.
  Never edited in the consuming repo. Seven are generated and overwritten every sync (`ORCHESTRATOR_BRIEF.md` for an implementer session and
  `ORCHESTRATOR_SESSION_BRIEF.md` for the orchestrator's own among them);
  eight are seeded once and then repo-owned (`PROJECT_FACTS.md`, `BACKLOG.md`, `gate.sh`,
  `pr.sh`, `worktree-setup.sh`, `open-session.sh`, and the environment adapters
  `environment.sh` and `cloud-setup.sh`). Nothing repo-specific ever goes in here.
- A **failing** section of `self/gate-report.txt` lists the check's `FAIL` lines that
  scrolled above its 40-line tail (under `failure lines: …`), and a gate stopped by a
  signal ends its report `# VERDICT` / `INTERRUPTED by SIG<name> — …` and exits non-zero
  (`self/features/gate-readable-failures`, template-version 4) — neither is a result to
  triage as a red tree until the gate has been run to its end.
- `self/gate.sh` is **resumable** like the template it tracks (since template-version 3): under
  `GATE_RESUME=1`, which the runners and `feature-start.sh` set, a check that already
  passed on the same tree is skipped, its state in the ignored `self/gate-state/`; the tree
  sha leaves out `self/features/` (the runners' records), so a check that reads the corpus
  resumes across corpus edits. A
  coordinator re-running the gate by hand after a restart sets it too. The gate is the
  coordinator's to run, never an implementer's (`AGENT_DIRECT.md` → "Long runs belong to
  the coordinator").
- `self/gate.sh` runs its checks **`GATE_JOBS` at a time**, 4 by default; `GATE_JOBS=1` is
  the sequential gate (`self/features/parallel-gate`). The checks block only queues —
  `record`, `record_info`, `record_fresh`, `record_skip`, and `gate_say` for a banner line
  (a bare `echo` there would print before any check ran) — and `gate_drain` after it runs
  the queue; stdout and the report come out in label order, the same bytes at any N apart
  from durations. A pass is recorded the moment its check ends. Each check runs with a
  `TMPDIR` of its own; a new check that must write a fixed path outside it and its own
  `mktemp -d` (the checkout, `$HOME`, a port, a lock) goes on `GATE_SOLO_LABELS` with its
  reason and runs alone. `GATE_FIRST_LABELS` names the longest checks, started first. About
  6 minutes in a 4-core cloud container, 21 at `GATE_JOBS=1`. The template gate stays
  sequential.
- `analysis/` — stdlib-only Python 3 cost tooling.
- `hooks/` — the permission policy: the `PreToolUse` hook, the `policy.py` table both it
  and the wiring read (the git deny's constants and the `bash_deny_rules()` that renders
  their `permissions.deny` twin, plus the hook-only cloud entries that render nothing),
  the profile detector `env_profile.py` (never `profile.py`, which would shadow the
  standard library), and the helper that wires them.
  This checkout's policy is one file at the top level, `.claude/settings.json`,
  **tracked** and generated by
  `python3 -B hooks/wire-settings.py --self --repo <root> --write`, never by hand
  (`self/features/self-cloud-bootstrap/`) — so a fresh clone or cloud container has the
  hook and the deny rules from its first tool call, with no step outside the repo. After
  changing the constants, run that write and commit the file. Its hook command is guarded,
  a silent no-op where `${CLAUDE_PROJECT_DIR}/hooks/allow-repo-commands.sh` does not exist;
  it ships with the subtree, where only a session launched inside `agentTooling/` loads
  it. `self/gate.sh` records the matching `--check` as a blocking check, and under
  `--self` that check is **byte for byte**, so editing the constants without re-running
  the write fails the gate — and so does editing the file. It carries no allow rule;
  its own `Edit(/.claude/**)` deny rule means it cannot be changed with the Edit tool,
  and `hooks/` itself is an `Edit` **ask** rule, which prompts an attended session and
  refuses a headless one. A Bash line that names a file under `hooks/` (or a feature's
  `rulings.md`, `analysis/roots.py`, a `.git` directory's `config` or `hooks/`) and is not
  an approved read gets the same split from the hook itself: asked when attended, denied
  under a headless runner (`hooks/README.md` → "Editable inputs"). Running a hook module
  (`python3 -B hooks/wire-settings.py …`) and `git add`/`git commit` of one are not that
  rule's; `cp`, `mv`, a redirect and `git restore` are, so change those files with the Edit
  tool. `.claude/settings.local.json` is git-ignored: Claude Code's
  own per-user file of "don't ask again" grants, which nothing here generates.
- `self/` — this corpus. Not generated from `templates/`. `self/tests/` holds the
  harness's own behavioural checks, run by `self/gate.sh`.
- `check-readme-index.py` — the README-index checker, stdlib Python at the top level,
  always run `python3 -B` (it writes nothing). `self/gate.sh` runs it blocking over this
  checkout with `self/readme-index-ignore`, so a new tracked file needs its line in its
  folder's `README.md` — the ignore list is for records, never for a missing entry. Its
  docstring is the one statement of its rules.

## Commands

- Start a feature: `./feature-start.sh --self <slug> [--method direct|plans|hand] [--open]`
  (in a Claude Code cloud container, `[--branch <name>]` too: there the container is the
  worktree, the feature runs on the session's assigned branch, and the session that starts
  it is its coordinator, which the start pins in `sessions` when its transcript begins in
  the checkout — `../LIFECYCLE.md` step 2; the local layout below is unchanged; a
  BACKLOG-only change takes `--backlog` instead, no record at all),
  from
  the primary checkout — it makes branch `<slug>` and worktree `<repo>/.worktrees/<slug>`
  (inside the primary, ignored through the common git dir's `info/exclude`) and writes
  `self/features/<slug>/` there, the routing record `self/features/<slug>/routing.json`
  for the session that ran it among them. That session is a **router** and is never pinned: coordinate
  the feature from a session launched inside the worktree, which `--open` does for you
  through `self/open-session.sh`. `--pin` is the opt-in for the rare case where the
  starting session really is the feature's coordinator, and writes no routing record — a
  pinned session is never also a router. Each start also prunes the feature
  worktrees whose branches have merged into `origin/main`. A feature started before that layout has the sibling
  `<repo>-<slug>` instead, and captures the same way. `feature-start.sh` refuses to run
  from a worktree.
- **Pushes (cloud only, `self/features/cloud-checkpoint-push/`).** One function pushes the
  feature's branch — `push_feature_branch` in `plan-runner-roots.sh` (`git push -q -u
  origin refs/heads/<branch>:refs/heads/<branch>`, the refspec written out so no name is read
  as another ref; skipped with no `origin`) — and `feature-capture.sh` (fatal on a
  failure) and `checkpoint_push` (advisory, one line either way) both call it. Under the
  `cloud` profile `feature-start.sh` checkpoints after `<slug>: start` and `run-review.sh`
  (which sources `env-profile.sh` when it sits beside it) after the stamps commit; local
  runs push nothing. `run-plans.sh` and `run-verify.sh` push nothing. A test that runs a
  start or a review forces the profile as usual; one that copies `run-review.sh` without
  `env-profile.sh` runs it as local.
- Close a feature: `./feature-close.sh --self <slug> [--no-push]`, **from the feature's
  worktree, on its branch** — the manifest fence's `branches[0]`, which is the slug
  locally and the session's assigned `claude/…` branch in a cloud container; no script
  derives the branch from the slug — the only way out, and what `run-batch.sh --self`
  calls on a clean round. It refuses unless the latest completed review's `plan_end` carries
  `verdict=clean` and `HEAD` is the `head` that stamp names (or that sha followed only by
  `<slug>: cost records` / `<slug>: PR`, `<slug>: review stamps` touching the feature's
  `timing.jsonl` alone, or `<slug>: backlog` touching `self/BACKLOG.md` alone — the
  coordinator filing a clean round's non-blocking findings), then: `self/pr.sh` (through `./forge.sh`, `gh
  api` REST — never `gh pr` or `gh auth status`) → the `pr_opened` stamp →
  `./feature-capture.sh` → `self/pr.sh --merge-request`, in that order. Under `self/pr.sh`
  the merge is never requested (`AUTO_MERGE=0`), and under any `pr.sh` the close sends no
  merge request for a PR that waits for the owner (`conformance.py hold`; a `[deviations]`
  PR), printing a `skip` line instead — a test that wants to see a merge request closes an
  unmarked PR through `templates/plans/pr.sh` with `conformance.py` beside the close. See `../LIFECYCLE.md` → step 6.
- Capture a feature's cost: `./feature-capture.sh --self <slug>`, **from the feature's
  worktree, on its branch** — `./feature-close.sh --self <slug>` runs it after `self/pr.sh`,
  so by hand it is only a re-run after a refusal. It stamps
  `to`, captures, reports, refreshes the router's routing record, commits the cost records
  on the branch and pushes that branch (`branches[0]`). Merging the PR is the last step; nothing runs
  after it. From the primary after a merge it captures a feature merged under the old flow
  and never closed, or repairs one with `--recapture`, writing locally and committing and
  pushing nothing. See `../LIFECYCLE.md`.
- Mechanical gate: `./self/gate.sh [NN]` — writes `self/gate-report.txt`, plus
  `self/gate-report.NN.txt` when given a level label.
- Lint: `./check-plans.sh --self <slug>` — run by `./run-batch.sh --self <slug>` first,
  exits 1 on lint failures.
- Build: `./run-plans.sh --self <slug>`; verify: `./run-verify.sh --self <slug>`;
  review: `./run-review.sh --self <slug>`; all three plus the close on a clean round:
  `./run-batch.sh --self <slug>`. The review pass records the round's verdict — the first
  line of `self/review-report.md` (ignored; the runner copies it to
  `self/features/<slug>/review-report.md`, which the round commit carries), `Verdict:
  clean` or `Verdict: escalated` — and stops;
  an escalated round's rework is briefed from
  `self/features/<slug>/escalations/<review-stem>.md` and is a new round.
- **There is no sweep.** `sweep.sh` is retired: the rates line, the corpus-wide unclaimed
  listings and the frozen-record annotation are printed or run by `./feature-capture.sh`,
  and what is left are repair tools (`analysis/README.md` → "Repair tools").
- Cost: `python3 analysis/backfill_usage.py --self`,
  `python3 analysis/capture_planning.py --self --all` (captures features with no
  `planning.json`; a single `<slug>` works too, and `--recapture` rebuilds one that is
  already captured), `python3 analysis/capture_planning.py --self --annotate-frozen`
  (refresh the corpus's `also_claimed_by` from the claims ledger; the capture runs it),
  `python3 analysis/report.py --self <slug>`, `python3 analysis/report.py --self --all`
  (writes any missing `report.json` first, then the trend table),
  `python3 analysis/manifest.py [--self] <slug> set-plans <stem>...`, and the pins —
  `… pin-session <id>` and `… pin-subagent <agent-id>`, the only writers of the fence's
  `sessions` and `subagents`, and their inverses `… unpin-session <id>`,
  `… unpin-subagent <agent-id>` and `… unexclude-subagent <agent-id>` (the legacy
  `exclude_subagents` has no writer).
- `--self` is always the **first** argument, before any slug.
- **Who builds (owner's rule, 2026-10-30; `../LIFECYCLE.md` step 1).** The coordinator's
  context is for deciding and briefing; building, testing, debugging and drafting go to the
  cheapest model that can do them, and the method is chosen by that, not by diff size.
  Default `--method direct` on Sonnet with the session as coordinator; `--method hand` only
  when the brief would be longer than the diff and the diff is under about fifty lines.
  Sonnet for implementation, test writing, debugging and doc drafting from rulings; Haiku
  for mechanical edits with no judgement (renames, field-list updates, applying a review's
  "fix" lines); Opus only for the review pass the harness already runs and for authoring
  plans when a feature genuinely needs the plans method. Name the model in every
  delegation. Debugging is always delegated — a failing test or gate goes to a delegate
  with the failure output, never re-run by the coordinator to inspect it. The coordinator's
  written output per feature is the manifest's opening paragraph, the rulings in
  `NOTES.md`, the delegate briefs and the final report; consumer-side work stays in child
  sessions, on Sonnet unless the brief says why not. `harness/EXPERIMENTS.md`'s "plans wins
  above about a thousand lines" is about Opus-versus-Opus cost, not the coordinator's
  context.
  On the cloud profile the rule runs per session: an orchestrator briefs and an implementer
  builds one feature on one branch (`../LIFECYCLE.md` → "Orchestrator and implementer
  sessions"), briefed from `../templates/plans/ORCHESTRATOR_BRIEF.md`; inside the
  implementer, Sonnet builds and Opus reviews. The orchestrator itself is started from
  `../templates/plans/ORCHESTRATOR_SESSION_BRIEF.md`, and its record is its role: once its
  session id is an orchestration record's `session`, `feature-start.sh`, the four runners
  and `feature-close.sh` refuse in it and the hook denies them and an `Agent` delegate
  whose prompt opens `feature: ` (`../hooks/orchestrator_role.py` holds the one rule, over
  the record locations in `../hooks/shared_rules.py`;
  `plan-runner-roots.sh` reads it).

## Tests

**There is no test *runner* here** — no pytest, no framework, nothing to register a test
with. What `self/gate.sh` runs is:

- `bash -n <script>` parses every shell script, `harness/*.sh`, `harness/methods/*/*.sh`
  and `harness/tests/*.sh` included.
- `shellcheck` if it happens to be installed; it is not a dependency and `self/gate.sh`
  skips it when absent.
- `python3 -m py_compile analysis/*.py`, `harness/scorecard.py`, `harness/reading_metrics.py`,
  `check-readme-index.py`, and `hooks/{policy.py,
  env_profile.py,wire-settings.py,allow-repo-commands.sh,brief_header.py,shared_rules.py}` — the hook keeps a `.sh` name
  and is Python.
- `python3 -B check-readme-index.py --root <root> --ignore self/readme-index-ignore` —
  blocking: every tracked folder's `README.md` names each tracked file and direct
  subfolder in it. `self/tests/readme-index.sh` tests the checker itself.
- `python3 -B hooks/wire-settings.py --self --repo <root> --check` — the tracked,
  generated `.claude/settings.json` exists and is byte for byte what the constants
  generate; a failure names the command that regenerates it (in a vendored copy, the fix
  upstream).
- `self/tests/*.sh` — plain bash scripts the gate `record`s directly, each exiting
  non-zero on a failed assertion. They stand up a throwaway checkout in a `mktemp -d`
  with a stub `claude` and a stub gate, so they assert runner *behaviour* without calling
  a model or the network. See `self/tests/README.md`.
- `harness/tests/scorecard-arms.sh`, `harness/tests/scorecard-programs.sh`,
  `harness/tests/scorecard-accept.sh`,
  `harness/tests/arm-base.sh`, `harness/tests/arm-spec.sh`, `harness/tests/reading-metrics.sh`,
  `harness/tests/long-runs.sh` and
  `harness/tests/smoke.sh` — the experiment harness's own tests, recorded the same way
  (offline; they need `jq`, `git` and `python3`). The
  smoke test drives a whole run against a throwaway repo and takes about 50 seconds.
  See `harness/tests/README.md`.
- Everything else is an interactive plan under `self/features/<slug>/interactive/`.

**A new runner contract belongs in `self/tests/`, not in a verify brief.** A check
re-performed by a verify executor each batch pays a high-rate model to relearn the same
thing; the same assertion as a bash script runs free forever (`AGENT_PLANS.md` → "A check
that will still matter next batch is a test, not a check"). What genuinely cannot be
scripted — a `git subtree` cycle, a real batch end to end — is what a verify plan should
say to run by hand, along with what "passing" looks like.

## Conventions and gotchas

- **bash 3.2.** The system bash on macOS, and what these scripts must run under. No
  associative arrays, no `${var^^}`. Expanding a possibly-empty array under `set -u`
  needs `${a[@]+"${a[@]}"}` — the naive `"${a[@]}"` aborts the run. See
  `plan-runner-lib.sh`'s `CLAUDE_BUDGET_ARGS` call site.
- **`set -uo pipefail`, deliberately no `set -e`.** The runners route failures through
  explicit exit codes (`finalize_plan`), so an `&&` short-circuit that leaves a non-zero
  status behind is a real hazard where `set -e` would have caught it. Use
  `if …; then …; fi` over `cond && cmd` for anything whose status is not being checked.
- **Surviving SIGPIPE means redirecting *and* flushing.** The runners trap SIGPIPE so a
  consumer that stops reading their stdout cannot fail a plan (`../RUNNER.md` →
  "Capturing the stream"), and `run-batch.sh` installs the same handler above its own
  first write — it is a separate process that sources only `plan-runner-roots.sh`, so
  the trap in `run_all` never covered it and a closed consumer killed the batch (not the
  plan) at its next banner. A trap alone is not enough: the bytes of the write that failed
  stay in bash's stdio buffer, and every later `$(…)` that runs a function or a list, and
  every `<(…)`, inherits the dirty buffer and flushes it into its own stdout — which is
  that substitution's pipe. The observed result was `$(wc -c < f)` returning the byte
  count plus the text of the failed echo, and `<(list_plans …)` handing `run_all` a
  "=== Finished: … ===" line as the next plan to run. The handler is therefore
  `exec >/dev/null; printf "\n"`: point stdout somewhere that cannot break, then make one
  successful write to clear the buffer. A zero-byte write does not clear it. Use a
  *handler*, never `trap '' PIPE` — an ignored disposition is inherited through `exec` and
  would change SIGPIPE for `claude`, `jq`, `git`, `gh` and a consuming repo's own
  `plans/gate.sh`, while a handled one is reset to default in children.
- **`claude` writes `.stream.jsonl` itself** — its stdout is redirected to the file and it
  runs as a background job, so nothing that reads the stream can truncate it. A plan that
  needs the events live reads the file, it does not insert itself into a pipe in front of
  it, and nothing writes a sentinel line into that file: `write_usage_sidecar` and
  `stream_shows_usage_limit` parse it. Two things that file's readers must respect:
  `claude`'s **stderr is merged into it** (`2>&1`), so anything asking "did this stream
  reach a `result` event?" parses with `fromjson?` and skips the lines that are not JSON —
  there is one copy of that expression (`STREAM_EVENTS_JQ`) and both readers splice it in;
  and `mktemp -d` is always given an **explicit template under `$TMPDIR`**, because a bare
  `mktemp -d` on macOS asks the OS for the per-user temp directory and ignores `$TMPDIR`
  entirely, which makes anything built on it unconfigurable and untestable.
- **`jq` and `claude` are hard dependencies**, verified by `require_tools` at startup
  (exit 127). Both `jq` call sites suppress stderr, which is exactly why the startup
  check exists: a missing `jq` would otherwise produce an empty progress log, no
  terminal output, and every plan still filed as complete.
- **Model suffix.** A plan file is `NN-description-MODEL.md` with `MODEL` one of
  `haiku`, `sonnet`, `opus`, `fable`; `extract_model` parses the trailing segment and warns-and-
  defaults to `sonnet` otherwise. The suffix reaches `claude --model` unchanged — each is
  a CLI alias, so nothing maps it to a full id. The same four are spelled in
  `check-plans.sh`'s `MODEL_RE` and `analysis/manifest.py`'s `PLAN_STEM_RE`; a fifth
  model is added to all three. Interactive plans carry no model suffix.
- **The analysis scripts import each other bare** — `from pricing import compute_cost`,
  `from roots import …`. That works because Python puts the *script's own directory* on
  `sys.path`; there is no package, no `__init__.py`, no install step. A new shared module
  goes in `analysis/` and is imported the same way. The exceptions are two modules in
  `hooks/`: `brief_header.py`, the delegate-brief header's one definition, and
  `shared_rules.py`, the record roots, fence keys, ledger name, slug pattern and refusal
  texts the hook shares with `analysis/` and `orchestration-start.sh`. The hook may not
  import `analysis/`, so `capture_planning.py` appends `<its dir>/../hooks` to `sys.path`
  and imports the first, `roots.py` the second (`manifest.py`, `routing.py` and the other
  analysis modules take it from `roots`) — and every test sandbox that copies
  `capture_planning.py` copies `hooks/brief_header.py` beside it, and one that copies
  `roots.py` or `orchestration-start.sh` copies `hooks/shared_rules.py` (`tests/README.md`),
  and one that runs `orchestration-start.sh --self` copies `analysis/roots.py` beside it: the
  start asks `roots.py self-write <slug>` and refuses when it cannot (consumer-record-guard).
  A rule shared with the hook is added to `shared_rules.py`, never restated.
- **Artifact root vs session root.** The two are the same in an ordinary run and diverge
  under `--self`: artifacts are written under `agentTooling/`, but planning transcripts
  are recorded against the enclosing git toplevel. Anything reading
  `~/.claude/projects/` needs the session root; anything writing a feature artifact
  needs the artifact root. See `analysis/README.md` → "Where to run them".
  **The third fact is corpus identity, and it is declared, not derived**:
  `roots.SELF_CORPUS_IDENTITY` (`https://github.com/ssdesai/agentTooling.git`, the same
  string as `update.sh`'s `DEFAULT_REMOTE`) is who `self/features` belongs to, and
  `capture_planning.corpus_identity(features_dir)` is the one rule that answers it —
  the declared constant for this corpus, `repo_identity(features_dir.parents[1])` for a
  consuming repo's. Neither root can be asked: a vendored `agentTooling/` has no `.git`,
  so `git` there answers with the consumer's origin and files agentTooling's features
  under the consumer. Which repo a *checkout* is — the origin of a directory on disk,
  which is what `repo_identity` answers and what its `checkout_dir` parameter is named
  for — is a different question from which corpus a *feature* belongs to, and
  `corpus_identity` is the only thing that asks it: a `--self` session in a vendored
  checkout really did run in the consumer's repo while the feature it was building
  belongs to agentTooling.
- **Manifest `branches` are the enclosing repo's branch names** when agentTooling is
  vendored as a subtree, because that is what a session's `gitBranch` reports. A self
  feature's manifest naming `browseImages` is correct, not a mistake.
- **`git subtree` needs a clean working tree** for add, pull and push — including for
  changes unrelated to the prefix. Push, then pull straight back to record the split, or
  the next push is rejected. `../README.md` → "Updating" has the full explanation.
- **Plan numbers are per feature, from `01`, here as everywhere** —
  `AGENT_PLANS.md` → "Plan file format" is the general rule, and nothing in `list_plans`
  compares numbers across features. This corpus ran one shared sequence across every
  feature instead until `lifecycle-records-and-numbering` retired it on 2026-09-17: two
  features started from the same base both saw the same highest number and both got
  highest-plus-one, because the sequence assumed only one feature would ever be
  mid-start. Features issued before the retirement keep the numbers they were issued —
  `plan-analytics` is `48`–`58`, `agenttooling-self-host` `59`–`64`, `test-first-levels`
  `65`–`70`, and so on through the rest of `self/features/README.md`'s list — as history,
  not as a convention to continue: the ranges quoted there were issued under the retired
  sequence, and a new feature starts at `01` regardless of what the highest number
  anywhere else in the corpus happens to be. Because two features can now both hold, say,
  a `01-review-opus`, qualify a cross-feature reference with the slug
  (`AGENT_PLANS.md` already says this for a consuming repo).
- A file named `NN-gate.md` in `auto/incomplete/` is a level sentinel, never executed;
  `run-plans.sh` exits 64 (`LEVEL_PAUSE_RC`) at one when a verify plan numbered ≤ `NN` is queued and the gate is not green. 64 is reserved: `finalize_plan` and `run_level_gate` remap a child that exits 64 to 1.
