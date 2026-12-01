# agentTooling

Shared Claude Code conventions and a delegated-plan execution harness, vendored
into each repo with `git subtree` so fixes are made once and pulled everywhere.

## Contents

Read by category. A consuming repo sees all of this under `agentTooling/`; the runners
and the two lifecycle scripts are invoked from that repo's root as
`./agentTooling/<script>`.

### Start here

| File | What it is |
|---|---|
| `LIFECYCLE.md` | The six steps a feature runs through — route, start, brief, build, review and PR (which captures the cost on the branch), merge — plus propagating this directory's own changes to the consuming repos, each naming the script that does it or the doc that governs it, plus the naming rule every step derives from (slug `S` → branch `S`, worktree `<repo>/.worktrees/S`, inside the primary and kept out of git) and the three rules the rest assumes: a session is billed to the branch of the directory it was launched in, agents never create branches or worktrees, and the manifest's fence belongs to the scripts. Read first; everything below is one step of it. |

### Building a feature

Three methods, one rule for where the work happens (`ORCHESTRATION.md`, and the
`AGENT_*` doc for the method). Every feature, whichever method, ends in the same review
pass and the same PR hook.

| File | What it is |
|---|---|
| `ORCHESTRATION.md` | How to run the tier above the runners — a coordinator session automating the human who would run `run-batch.sh`, across repos or across interleaving features in one repo. The architect plans; the coordinator runs. Names the two coordinator shapes: one feature is coordinated from inside its worktree, a wave by one coordinator that pins each delegate with `analysis/manifest.py pin-subagent`, or — from a Claude Code cloud container — spawns one cloud child session per feature with its branch assigned up front (`outcome_branch`, `claude/<slug>`), a self-contained brief, and the parent as an unpinned router checking children with `get_session`/`list_events` ("Cloud sessions"). Read before delegating feature work to subagents. |
| `AGENT_DIRECT.md` | The other way to build a feature: one opus implementer, acceptance tests first, gate to green, commit, then an independent review pass whose verdict ends the round — clean, `feature-close.sh` opens the PR; escalated, the rework is round 2. When it beats the plan workflow (measured: under roughly a thousand lines of diff, or when the hour matters), what its brief carries, the procedure it follows, and how a dead implementer is replaced from its checkpoint rather than resumed. |
| `AGENT_PLANS.md` | How to author plans for the delegated-execution workflow. Overrides parts of `CONVENTIONS.md` during plan generation (see its "Precedence" section). |
| `RUNNER.md` | How execution works — the queue state machine, resume semantics, progress and event logs, and the build/verify/review/interactive split. Read when authoring plans or debugging a failed run. |

**The runners, and the scripts that bracket them.** Three passes, one per queue under a
feature, plus the sequencer that runs them in order; the direct method uses only the
review pass. `feature-start.sh`, `feature-close.sh`, `feature-capture.sh` and
`stamp-timing.sh` drain no queue — they open a feature, close it, record its cost on the
branch, and stamp a build that has no runner; `forge.sh` is the adapter `pr.sh` reaches
the forge through, and `env-profile.sh` the detector that says whether all of this is
running on a laptop or in a Claude Code cloud container. A feature is a sequence of **rounds** (build
→ gate → verify → review) and the two bracketing scripts are the only ways in and out.

| File | What it is |
|---|---|
| `run-plans.sh` | Build runner. Drains `plans/features/<slug>/auto/incomplete/` unattended with **Bash disabled**, so a build plan can only edit files. Takes the slug as its first argument; with none, infers it from the single feature that has queued work and errors if two do. A plan named `NN-gate.md` is a level sentinel: the runner runs `plans/gate.sh NN` in its place and exits 64 (`LEVEL_PAUSE_RC`) instead of continuing when a verify plan numbered ≤ NN is queued and the level's gate is not green; a green gate files the level-verify as skipped and continues. Refuses, before any write, in an orchestrator session (one whose id is an orchestration record's `session`: `refuse_orchestrator_session`, `plan-runner-roots.sh`; `self/tests/orchestrator-role.sh`). |
| `run-verify.sh` | Verify runner. Drains `plans/features/<slug>/verify/incomplete/` with **Bash enabled**, so a post-build pass can probe what a script can't express — cross-layer invariants, security boundaries, adversarial inputs. Mechanical checks belong to `plans/gate.sh`; world-building belongs in a test; fixes here stay local. Capped per plan: the final verify by `VERIFY_BUDGET_USD` (`$3.00`), a level-verify (`NN-level-*`, or any plan under `--up-to`) by `LEVEL_VERIFY_BUDGET_USD` (`$6.00`), a synthesized `NN-escalation-*` by `ESCALATION_BUDGET_USD` (`$8.00`); exceeding a cap routes the plan to `failed/`. A level-verify's prompt carries the tier-1 rule (fix the tree, never a contract; write `escalations/NN.md` instead); an escalation gets its own preamble and may edit queued plans. `--up-to NN` (after `--self`) drains only verify plans numbered ≤ NN. Refuses in an orchestrator session, before any write (`refuse_orchestrator_session`). |
| `run-review.sh` | Review runner, and the end of a **round**. Drains `plans/features/<slug>/review/incomplete/` after verify, reading the **diff** rather than running the work — the defects that stay green: an invariant with no test, a contract broken on one side, a field list that drifted from its shape. Same tool scope and same fix policy as verify (local fixes, structural escalations). Before each review plan it fetches the manifest's `base` from `origin` — best-effort: a failed fetch warns on stderr and the pass carries on, exit code untouched — and tells the executor to diff `origin/<base>...HEAD`, the local `<base>` only when there is no `origin/<base>` (and the prompt says so), because a local `<base>` older than the feature's branch point puts already-merged commits in the review and the PR body written from it (`self/tests/review-base.sh`). The executor writes its verdict to `plans/review-report.md`, whose **first line** is `Verdict: clean` or `Verdict: escalated` (`VERDICT_PREFIX` and friends, `plan-runner-roots.sh`); the runner reads that line, commits the pass's own output as `<slug>: review round N` — only when on a branch that is not the feature's `base`, which it reads from the manifest — stamps that round's `plan_end` with `verdict=` and `head=` (the sha of that commit: the tree the verdict judged), then `pass_end`, commits those stamps on their own as `<slug>: review stamps` (`timing.jsonl` alone, which `feature-close.sh` accepts after the judged head), and — under the `cloud` profile only, when the checkout is on the manifest's `branches[0]` — pushes that branch once (`push_round`, through `plan-runner-roots.sh`'s `checkpoint_push`: advisory, one `  warn` line on a failure, nothing with no `origin`; `self/tests/cloud-checkpoint-push.sh`), and **stops**. It opens no PR and runs no capture: those belong to `feature-close.sh`, which the pass names, and holding them behind the verdict is what stops a rework happening behind a PR body that describes the tree before it. A first line it cannot read is `unreadable` and is treated exactly like escalated — fail closed. On escalated or unreadable it copies the report to `plans/features/<slug>/escalations/<review-stem>.md` — the rework brief, in the directory the tier ladder already writes into — and prints the next round's steps (brief the rework, queue the re-review, run the pass, which adds its stem to `plans[]`). Every round, whatever the verdict, it also copies the report to `plans/features/<slug>/review-report.md` (`ARCHIVED_REPORT_NAME`), which the round commit carries: the verdict's committed record, since the live report is ignored. Before that commit it untracks a `plans/review-report.md` the repo committed before its ignore line arrived (`git rm --cached`, printed `untracked …`; the file stays for the close's PR body) — only when the ignore now covers it, else it says to run `sync-plans.sh` — because a tracked one is re-committed by every round's `git add -A` and conflicts between concurrent features (`self/tests/review-report-untrack.sh`). Defaults to `opus`; capped by `--max-budget-usd` (default `$7.00`, override `REVIEW_BUDGET_USD`). A cap that fires after the report was written still records the verdict, with a banner in the report. Optional per feature — an empty queue is a clean no-op. Refuses in an orchestrator session, before any write (`refuse_orchestrator_session`). With a feature's `OWNER_BRIEF.md` it gives the review the owner's request word for word, asks for the `## Acceptance` and `## Deviations from the brief` sections — each deviation line opened `[decide]` or `[note]`, of which only `[decide]` (and a line with no tag) reaches the PR's `## Needs your decision` section and holds it — and queues a third plan kind, `NN-conformance-<model>` (before the review, no round of its own): a `claude -p` launched with no tools and a prompt of only the owner brief, its item list and the diff without the feature's directory, whose answer the runner writes to `conformance-report.md`. **Before anything is queued it checks the brief's round budget** (`check_round_budget`; `LIFECYCLE.md` → "The round budget"): when the owner brief's Scope declares `Round budget: cap N, extra M` and the pass would be a round past N, it runs only when the round is one of the M after the cap and everything since the previous round's commit is docs-only or a clean merge of the base (`round_rework_uncovered`, `plan-runner-roots.sh`), printing one `round budget` line; any other round past the cap is refused, exit 1, nothing run, unless `ROUND_OWNER_APPROVAL` carries the owner's go-ahead, which the pass prints and stamps as a `round_past_cap` line in `timing.jsonl`. It runs `conformance.py` as `python3 -I -B`. **Every review-queue stem is priced** (`reconcile_review_plans`, `self/features/review-runner-resume/` item 2): before the pass and again before the round commit it adds to the manifest's `plans[]`, once, every stem the review queue holds in any state that the list lacks — the audit's and the conformance check's included, whatever dropped them, a `manifest.py set-plans` that replaced the list among them. In a consuming repo the conformance diff carries the vendored `agentTooling/` tree **last**, after the feature's own files, under the one cap and with a line saying so; a `pull-agenttooling-pr<N>` feature and `--self` keep one diff in path order (`conformance_diff`, item 4). **A pass that died partway resumes by itself** (item 6): each audit or conformance plan that finishes cleanly stamps `check_end` in `timing.jsonl` (`head`, `base`, and for the audit `tree` and `report` fingerprints); a re-run finds a finished check of the queued review's NN in `review/complete/` and reuses it while that stamp still matches (`finished_check_valid`: the same `HEAD` and base, a stream holding the conformance answer, the audit's tree and report unchanged), writing the conformance report from its stream and stamping the audit's `audit_end` as a fresh run would; otherwise it moves the check and its sidecars to `review/inprogress/` (`requeue_finished_check`), where it sorts before the review and runs again, and a check that never ran beside a review resumed from `inprogress/` is queued there too — where the runner used to refuse and ask for a hand move. Without an owner brief: one `note` line, a review asked only for `## Deviations from the brief` (no acceptance table), and nothing queued. A queued `NN-conformance-<model>` plan the feature does not owe — no owner brief, no review beside it, or a stem other than `<review NN>-conformance-<review model>` — is refused before anything runs (`refuse_unowed_conformance_plans`, ahead of the audit's pairing): delete it. When a security audit is queued in the pass the review prompt gains a paragraph naming `audit_paths` as already judged (`REVIEW_AUDIT_NOTE`: an edit there stamps the audit stale and costs a round), and a clean review beside an escalated audit ends with the count of escalated audit rounds — below `AUDIT_ESCALATED_ROUND_CAP` the rework, at it the close with the findings open (`self/features/audit-stopping-rule/`). **Scope and rulings** (`self/features/owner-brief-scope/`): before the pass it refuses an owner brief `conformance.py scope` refuses (two items with one id, an invalid `## Scope` section) and prints one `note` for a brief with no Scope, which is judged whole; both prompts list only the items to judge — every owned one, whether or not a ruling names it — and name the rest as not judged (`not owed`, `process`); a feature's `rulings.md` (`OWNER_RULINGS_NAME`) is handed to both verbatim, read from git at `HEAD` and never the working tree, as a record that takes no item out of the judging — the pass refuses nothing over it, and prints one `note` for what `HEAD` holds and one when the working copy differs. `self/tests/brief-conformance.sh`, `self/tests/owner-brief-scope.sh`, `self/tests/security-audit.sh`. |
| `run-batch.sh` | Runs the build pass, then, for each level boundary that paused it, climbs the red-gate tier ladder (level-verify → re-gate → synthesized opus escalation → re-gate → stop; `RUNNER.md` → "Red gates") and resumes the build; then the final gate, verify and review passes, each gated on the one before it. **Then it ends the round the review decided**, reading the verdict with the same two readers the close uses (`latest_review_plan`, `review_plan_end`): clean → it calls `feature-close.sh`, so the unattended path still ends in a PR with the cost record on the branch; escalated or unreadable → it prints the rework brief's path and exits 1. A re-run with an explicit slug settles an unsettled level before building on it. The corpus lint (`check-plans.sh`) runs once per batch on whichever slug the run is about — the explicit one before the build pass, an inferred one as soon as the build pass has resolved it, and a FAIL stops the batch there. Refuses in an orchestrator session, before its first temporary file (`refuse_orchestrator_session`). |
| `check-plans.sh` | Lints one feature's manifest fence and plan files before a paid run — fourteen `ok`/`FAIL` checks, exit 1 on any. Check 7 covers the whole `session_window`: both bounds carry a zone, and `to` is null (in flight) or an instant strictly after `from`, compared as instants rather than as text. A fence key no check is about — `profile` and `gate` among them — passes untouched. `run-batch.sh` runs it once per batch — before the build pass when the slug is explicit, and otherwise as soon as the build pass has resolved it. |
| `run-escalation-plan.sh` | Writes the tier-2 `NN-escalation-opus.md` brief into a feature's `verify/incomplete/` (from `write_escalation_plan` in the lib) and refuses to write a second one for the same level. Called by `run-batch.sh`; by hand, how to re-arm tier 2 after editing `escalations/NN.md`. |
| `feature-start.sh` | Opens a feature: `feature-start.sh [--self] <slug>`, plus `--backlog` (the light path for a change to the BACKLOG file alone: cuts the branch as a start does and writes no feature record, runs no gate; closed by `feature-close.sh --backlog` — `LIFECYCLE.md` → "A backlog-only change"), `--method` (`direct`, `plans` or `hand`), `--base <branch>`, `--branch <name>` (cloud only), `--no-gate`, `--pin`, `--session <id>`, `--orchestration <slug>` (writes the fence's optional `orchestration` key; the slug's shape is all that is checked), `--owner-brief <file>` (the owner's request, copied byte for byte into the feature directory as `OWNER_BRIEF.md` and carried by the `<slug>: start` commit; a path that is missing, not a regular file, unreadable or empty is refused before anything is written, and so is a brief with no valid `## Scope` section — owned / not owed / process, each naming items by id, read by `conformance.py scope`; `self/tests/owner-brief-scope.sh` S1 — `LIFECYCLE.md` → "The owner's brief and the conformance check"), `--open`. It first prints one `profile` line — `local` or `cloud` and the variable that decided it, from `env-profile.sh`, which it sources and never second-guesses — and records the profile in the fence (`manifest.py init --profile`), and beside it `gate`: `green` when its base gate ran and was green, `skipped` under `--no-gate` or with no gate script (`manifest.py init --gate`; `self/DESIGN-2026-10-05-cloud-execution.md` §7). It runs that gate with `GATE_RESUME=1`, as the runners do (§8), so a re-run of a refused start on the same tree skips the checks that already passed. **Under `cloud` the container is the worktree** (`self/DESIGN-2026-10-05-cloud-execution.md` §2): the checkout is the primary itself, on the session's assigned branch (`--branch`, else the branch it is on when that is not the base; on the base or a detached HEAD with neither it refuses naming `--branch` and the conventional `--branch claude/<slug>`, and a new `--branch` is cut off `origin/<base>` by the start); it refuses a second feature in the container (a `<x>: start` commit past `origin/<base>`, or a tracked manifest naming the branch, merged or not — one session holds one branch holds one feature), a branch carrying commits not on `origin/<base>`, a dirty tree, and an existing `--branch` that is not checked out; a checkout strictly behind `origin/<base>` is fast-forwarded and the run exits 3 with the rerun command; the local `<base>` branch, which nothing checks out there, is then fast-forwarded to `origin/<base>` (`git fetch origin <base>:<base>`, a `warn` and never a refusal when it cannot be), because a `<base>...HEAD` diff against a stale clone's `<base>` would carry already-merged commits (the review itself diffs a freshly fetched `origin/<base>`, `run-review.sh`, and the review stub the start writes says to); its lock is the primary's `.git/feature-start.lock` with `slug=`, `branch=` and `launched_on=` too, and a re-run of a refused start on that branch resumes at the setup hook, deleting nothing and keeping an uncommitted manifest and stub. Before the setup hook and the gate, a consuming repo's cloud start **waits for the setup `session-start.sh` began** — `plans/cloud-setup.sh --wait`, the template-version 3 contract — with one `setup` line saying how long, and refuses when that exits non-zero; a copy carrying no `--wait` gets one line saying the start cannot wait for it (`self/features/hand-start-friction/`). **Router or coordinator is derived** (§3): the session is the coordinator when the branch the primary was on as the start began is the feature's branch, and under `cloud` always — on its assigned branch or one it cut with `--branch` from the base or a detached HEAD, since a container holds one feature (`self/features/cloud-branch-window-from`) — and then no routing record is written, nothing is pinned, and `from` is that session's first transcript instant (`manifest.py session-start`, truncated to the millisecond, so `set-window-from` accepts it exactly; the clock and one `warn` naming `set-window-from` when it cannot be read). Everything below is the **local** layout, unchanged. Run from the primary checkout, and the only sanctioned way to create a feature branch or worktree — branch `<slug>`, worktree `<repo>/.worktrees/<slug>` inside the primary, so a session launched in the primary reaches it with no access outside its folder. It keeps `.worktrees/` out of git by appending `/.worktrees/` to the common git dir's `info/exclude` — once, idempotently, and nothing tracked changes — so the primary's `git status` stays clean. After fetching, a primary whose `main` is **behind `origin/main`** is fast-forwarded and the run stops with exit 3 and the command to run again — the process that ran was the old copy, which must not write into a branch carrying the new one; a primary off `main`, diverged, or with a local change in the fast-forward's way is refused untouched. It then **prunes the features that have merged** (every worktree under `.worktrees/` whose branch is an ancestor of `origin/main` **and has moved since it was created** — its tip is not the commit its reflog's `branch: Created from` entry records, so a concurrent start's brand-new branch, which has no commits yet and is trivially an ancestor, is never taken for merged; one whose reflog no longer holds that entry (none at all, or gc-expired) is kept with a line saying so — is removed and its local branch deleted with `git branch -D` — ancestry against `origin/main` is the check, and `-d` would re-decide it against the primary's own `HEAD`, which lags whenever the PR merged on the forge and nobody pulled; a dirty one is left with a line saying so, an unmerged one is never touched, and nothing is committed or pushed; the one unmoved branch it does take is another start's **abandoned half-start** whose start lock names a dead PID, while a live lock or none keeps it), runs the repo-owned `plans/worktree-setup.sh` and the gate inside the new worktree, and writes and commits the feature directory there: the manifest with its fence filled, a review-brief stub carrying `@@TODO@@` that `run-review.sh` refuses to run (its "The diff" section says to fetch and diff `origin/<base>...HEAD`, the local `<base>` only with no `origin`) — or, under `--method hand`, a brief **complete for a hand build** that carries no marker: its spec is the manifest's opening paragraph, its contracts the standard hand-build checks, and its "Next" line asks for the paragraph and the feature's own contracts (`self/features/hand-start-friction/NOTES.md`, the ruling) — and the **routing record** for the session that ran it (`plans/features/<slug>/routing.json`, `self/features/` under `--self`, written by `analysis/routing.py` from that session's transcript — inside the feature it links, so no two features ever write one path and the one `git add` carries it). **It pins nothing by default** — the session that starts a feature is a *router*, its spend is routing overhead rather than any feature's, and `--pin` is the opt-in for the rare case where it really is this feature's coordinator (`--no-pin` is still accepted and does nothing). `--open` runs the repo-owned `plans/open-session.sh` with the worktree path, which is how the coordinator session is launched inside the worktree. Under the `cloud` profile the start pushes `branches[0]` to `origin` right after the `S: start` commit (`checkpoint_push`, advisory: one `  warn` line on a failure and the exit status unchanged; `self/tests/cloud-start.sh` A1i, P1e). From `git worktree add -b` to the `S: start` commit it holds a **start lock**, `pid=`/`started=` lines in `feature-start.lock` inside the new worktree's admin dir (`git rev-parse --absolute-git-dir` there, `.git/worktrees/<name>/`), removed after the commit; a refusal in that stretch leaves the worktree for inspection and the lock with a `refused=<reason>` line, and an interrupt leaves the lock as written. Refuses a slug that is not kebab-case, an existing branch or worktree, a base whose gate is not green, and being run from a worktree's copy — except that an existing branch and worktree that are this slug's own **half-start** are taken over (removed, then started afresh from the current base, with a `takeover` line) when the branch is still at its `branch: Created from` commit, the worktree is clean, and the earlier start is provably dead: its lock's PID is gone from `ps`, or there is no lock (the pre-lock shape). A live PID is a concurrent start and is refused, naming it. The prune and the takeover are the only places a ref is deleted. Depends on `$CLAUDE_CODE_SESSION_ID` (or `--session`) to name the router, and on that session's transcript being under `~/.claude/projects/`; a missing transcript costs the record its figures and never the start. Refuses first of all in an orchestrator session — the id `--session` or `$CLAUDE_CODE_SESSION_ID` names is an orchestration record's `session` — before the exclude-file write, the fetch and the lock (`refuse_orchestrator_session`; `self/tests/orchestrator-role.sh`). Under `cloud`, when that session's transcript was launched outside this checkout and no orchestration record names it — a delegate starting a feature for a wave coordinator, whose session id it shares — it prints `warn` lines from `analysis/coordinator_check.py` naming `orchestration-start.sh <slug> --coordinator --session <id>`, and, when that directory is in no git checkout, that the session ran under no repository's hooks; advisory, the exit status unchanged (`self/tests/cloud-start.sh` W1). `LIFECYCLE.md` → step 2. |
| `feature-capture.sh` | Records a feature's cost **on its branch, before the merge**: `feature-capture.sh [--self] <slug> [--recapture] [--no-push]`. Called by `feature-close.sh` after `pr.sh`, and re-runnable by hand from the worktree; no model is involved, and the merge is the freeze. Which run it is follows from where it runs. **On the branch** (the checkout this copy lives in has the feature's branch checked out — the manifest's `branches[0]`, read by `manifest_branch` in `plan-runner-roots.sh`: `<slug>` in the feature's worktree, the assigned `claude/…` branch in a cloud container, and the slug again when the fence's list is empty or missing): it refuses first if anything but cost records is dirty (`stray_paths`, `plan-runner-roots.sh`, which `feature-close.sh` calls before its PR too); stamps `session_window.to` from evidence — one second past the last instant of the sessions this feature's branches and window select, and of their subagents — with `manifest.py set-window-to --replace`, since before the merge the bound moves either way (the evidence is read with `capture_planning.py --last-branch-instant --ignore-to`, so the `to` an earlier capture stamped does not fence the sessions that began after it — up to the `from` of a later feature sharing the branch name); recovers unpriced attempts (`recover_attempts.py --for`); captures (`--recapture` once a record exists, so a second run replaces the first — **merging into it**: a row whose transcript this container cannot reach, an earlier round's in a cloud feature, is kept from the committed record marked `carried_from`, never refused) and reports; prints what `planning.json` claims; **annotates** every other already-captured record in this corpus whose `sessions[].also_claimed_by` the claims ledger has changed (`capture_planning.py --annotate-frozen`, a ledger read that opens no transcript and moves no figure) and re-renders each of those features' reports; refreshes this feature's own routing record and no other feature's copy of it (`routing.py --refresh-for`, silent when the feature has none); the capture having first **auto-claimed** every unclaimed delegate whose brief opens `feature: <repo>/<slug>` (pinned through `manifest.py pin-subagent`, said so, the manifest riding the commit; `analysis/README.md` → "The brief header"), **warns** — never refuses — about a delegate whose brief names `<repo>/<slug>` and that no route claims, printing the `analysis/manifest.py pin-subagent` command that pins it; prints the **residue** — the rate history's `checked` date and staleness and `analysis/refresh_rates.py --check`'s diff against LiteLLM (news only: the capture never writes the history, which ships through the subtree; a moved price is a `WARN`, a model the history lacks only a `note`, since `pricing.py` prices it live), one `tiers` line from `refresh_rates.py --tiers` (whether any model the corpus uses carries an above-200k rate, which nothing prices yet), and the corpus-wide sessions and delegates (routers excluded) no feature claims, over the last `RESIDUE_LOOKBACK_DAYS`, which is where the retired weekly sweep's last step went and is never a refusal; commits `COST_FILES` (the routing record among them), the queue/state usage sidecars and each annotated feature's `planning.json`/`report.*` as `<slug>: cost records`; and pushes that branch — `branches[0]`, never `main`. **The stray check is strict before the annotation and admits the annotated slugs after it**: the run that opens refusing a sibling's `report.md` — a record it did not write, which would otherwise be neither refused nor committed and ride the push as dirt — re-runs the same reader before the commit with exactly the slugs `--annotate-frozen` returned, whose three `ANNOTATION_FILES` are cost records this run wrote, and nothing else under another feature's directory. **After the merge** (anywhere else, typically the primary on `main`): for a feature merged under the old flow and never closed, or to repair one with `--recapture` (the evidence reads the window as written, and `--tighten`: a bound only ever moves earlier, and the widen refusal, `manifest.py`'s exit 3 alone, warns and carries on) — it looks for `branches[0]` as the manifest checked out there names it, locally and then as `origin/<branch>`, refuses one that is not merged, proceeds with no branch left only on the manifest being tracked there and its `<slug>: start` commit in history, and **writes locally, commits nothing, pushes nothing**. A capture that refuses restores the stamp and any recovered sidecar from a snapshot taken before either was written. Depends on `roots.session_root` resolving a worktree's copy to the primary checkout, so the worktree copy selects what the primary's would. `LIFECYCLE.md` → steps 5 and 6. |
| `orchestration-start.sh` | Opens an orchestration record: `orchestration-start.sh [--self] <slug> [--session <id>]`. An orchestrator session spawns one implementer session per feature and builds nothing; this writes `plans/orchestrations/<slug>/README.md` in the consuming repo (`self/orchestrations/<slug>/README.md` under `--self`, agentTooling's own; a record lives in the repo that ran it, `self/features/orchestration-records-in-repo/`, and a slug found only at the old vendored `agentTooling/self/orchestrations/<slug>` is refused with the `git mv` that moves it; `--self` from a copy vendored in a consuming repo is refused before any write, naming `plans/orchestrations/<slug>/` — `analysis/roots.py`'s `record_write_refusal`, asked as `roots.py self-write <slug>`, which every record writer shares, `self/features/consumer-record-guard/`) — a prose paragraph and a JSON fence `{ slug, session, agent_tooling, session_window{from,to}, features[] }`, `session` as `feature-start.sh` learns it (`--session`, else `$CLAUDE_CODE_SESSION_ID`), `agent_tooling` the checkout's full `git rev-parse HEAD` (null for a vendored copy, which has no `.git`), `from` now, `features` empty. Refuses a bad slug, an existing record and a run with no session id; commits nothing. `analysis/manifest.py --orchestration <slug> add-feature …` fills `features`; `LIFECYCLE.md` → "Orchestration records". The record **is** the orchestrator's role: the lifecycle scripts refuse in a session whose id is its `session` and the hook names the remedy. The reverse guard: it refuses, naming the manifest, when a tracked feature manifest here has this branch as `branches[0]` or this session in `sessions` — a coordinator cannot become an orchestrator mid-feature (sources `plan-runner-roots.sh`; `self/tests/orchestrator-role.sh`). **`--coordinator`** writes a **coordinator record** instead (`self/features/coordinator-cost-records/`): the fence gains `"kind": "coordinator"` after `slug`, which is a cost record and **no role** — `hooks/orchestrator_role.py` skips it, since a coordinator's Agent delegates share its session id — `from` defaults to the session's first transcript instant (`manifest.py session-start`), and the reverse guard does not apply, so a coordinator can be registered live or retroactively (`--session <id>`). `--from <instant>` sets `from` in either kind (`self/tests/coordinator-records.sh`). |
| `orchestration-capture.sh` | Prices the orchestrator's own transcript into `planning.json` beside the record (`plans/orchestrations/<slug>/`, or `self/orchestrations/<slug>/` under `--self` — refused from a copy vendored in a consuming repo, `self/features/consumer-record-guard/`): `orchestration-capture.sh [--self] <slug>` runs `analysis/orchestration_capture.py`, which prices the record's session id (and its subagents — for a coordinator record only its own `feature: none` delegates no feature claims, the rest listed in `subagents_not_priced`) inside its window — `to` null meaning now — through `capture_planning.price_session_in_window`, across every project directory under `~/.claude/projects`. Stamps, commits and pushes nothing. The group report is `python3 analysis/report.py [--self] --orchestration <slug> [--checkout <repo>=<path> …]`; a feature's `report` path resolves from the record's own repo root. |
| `feature-close.sh` | Closes a feature: `feature-close.sh [--self] <slug> [--no-push] [--allow-unclaimed "<reason>"]`, from the feature's worktree, on its branch, by the coordinator or by `run-batch.sh`. With `--backlog` instead it closes a `feature-start.sh --backlog` branch: it opens the PR (through `pr.sh`, which pushes) only when the diff against `origin/main` touches the BACKLOG file alone, refusing anything else, a dirty tree or an existing feature record — no review, capture or merge request. The **only way out**, and the counterpart of `feature-start.sh`. It refuses first, before anything is written, so a refusal costs nothing and comes before a PR rather than after one: a feature README whose prose still matches its template (`manifest.py check-prose` names the sections to fill), a checkout not on the manifest's `branches[0]` (`manifest_branch`, `plan-runner-roots.sh` — the slug for a local feature, the assigned `claude/…` branch in a cloud container; the post-merge repair path is `feature-capture.sh` from the primary), a feature no review has finished (naming `run-review.sh`), a latest review whose `plan_end` verdict is not `clean` (naming the escalations file and the round that would follow), a `HEAD` that is neither the stamped `head` nor that sha followed only by the harness's own subjects (`<slug>: cost records`, `<slug>: PR`, and `<slug>: review stamps` when that commit touches the feature's `timing.jsonl` and nothing else) or the coordinator's `<slug>: backlog`, a single-parent commit touching only the repo's BACKLOG file (`plans/BACKLOG.md`, `self/BACKLOG.md` under `--self`; `BACKLOG_LABEL`, `plan-runner-roots.sh`) and leaving it a regular file, which is how a clean round's non-blocking findings are filed — anything else is a change no review read, and that is a new round, and the refusal names the `<slug>: backlog` path, and a dirty path that is not one of the harness's records — **the capture's own reader** (`stray_paths` with no sibling slug admitted, `plan-runner-roots.sh`), so exactly what step 3 would refuse after the PR is refused here before it — and a feature its **unpinned router built**. That is the session `feature-start.sh` recorded in `routing.json`, which no manifest pins and whose transcript shows it building in this worktree (`analysis/routing.py --unpinned-builder`) — a `cwd` there or a write there, other than its own writes to the feature's `review/` and manifest `README.md` (LIFECYCLE steps 3 and 5). Unpinned, its build is routing overhead and the feature's total is short by all of it, so the refusal names the transcript line that made it a builder and `analysis/manifest.py pin-session <id>`. The pinned manifest is a cost record, so the re-run passes and the capture commits it. It also refuses **a build no session or delegate claims while something was met in its window** — `analysis/capture_planning.py --claim-check <slug>`, the capture's own selection run read-only, exit 5 — printing each excluded session on the branch, unclaimed session and unclaimed delegate briefed for the feature or for none with its exact `manifest.py pin-session`/`pin-subagent` command, unless `--allow-unclaimed "<reason>"` was given, which `manifest.py allow-unclaimed` records in the fence and the capture carries into `planning.json` (`self/features/delegate-cost-claims/`). For a feature whose fence says `profile: "cloud"` the same check is asked about the session running the close (`--claim-check <slug> --own-session <id> <checkout>`, exit 6): when that session began in the checkout and no orchestration record names it — the feature's implementer — and no copy of its transcript is claimed, the close refuses naming `manifest.py pin-session <id>`, which `--allow-unclaimed` does not pass (`self/features/cloud-claim-moved-cwd/`). The round it prints and stamps is the one the closing review's `plan_end` recorded, with `completed_review_count` only as the fallback for a `timing.jsonl` written before rounds existed — a review capped after writing its report sits in `review/failed/` and counts toward no round. Then, in an order that is the point: commit any review-pass stamps `run-review.sh` could not commit itself as `<slug>: PR` (a fallback — the runner normally commits them as `<slug>: review stamps` — which keeps `pr.sh`'s fallback commit the no-op it now is) → the repo-owned `plans/pr.sh <slug> <body>`, with the review's report and `analysis/report.py --rounds-md`'s Rounds table as that body — which opens the PR, or from template-version 7 rewrites the body of the one an earlier round opened (`forge.sh pr-edit`), so a re-close never leaves round 1's report on the PR; a non-zero rc with a url is that refresh refused, and the close then warns that the PR is open with a stale body rather than to open it by hand — and `FEATURE_BASE` (the manifest's `base`) and `FORGE_SCRIPT` (the `forge.sh` beside it) exported → the `pr_opened` stamp with its rc and url → `feature-capture.sh`, which commits the cost records on the branch (the stamp rides that commit) and pushes → `plans/pr.sh --merge-request <slug>` **last**, which asks the forge to merge under `PR_AUTO_MERGE` only now that the record is pushed. That ordering is the whole of the `PR_AUTO_MERGE` race it replaces. A refused capture is printed with the command that re-runs it, skips the merge request, and exits 1; a seeded `pr.sh` below `template-version: 4` has no `--merge-request` entry point, which it says once and skips. **The close never asks the forge to merge a PR that waits for the owner** (`self/features/held-pr-no-merge-request/`): one whose `## Needs your decision` section is not `None` — it lists the audit's open findings, ruled items or a deviation the reviewer classed `[decide]` or did not class; the PRs `pr.sh` titles `[deviations]` (`self/features/owner-decisions-section/`) — is sent no merge request, while a PR with notes only (`[note]` lines, out-of-scope files) is not held, and the close prints one `skip` line saying the PR waits for the owner's decision and why, so `PR_AUTO_MERGE=1` merges only unmarked PRs. The close decides that itself, before it runs `pr.sh`, with `conformance.py hold` over the body, the conformance report and the `OWNER_RULINGS` / `AUDIT_OPEN_FINDINGS` it hands `pr.sh` — the function the title mark comes from, never the title read back from the forge — whatever version of `pr.sh` the repo carries (a held PR is also opened with `PR_AUTO_MERGE` out of that call's environment, for a copy that asks on its open path), and with no answer (no `conformance.py` beside it, a failed call) it sends none: it fails closed. A session or a person can still merge a marked PR by hand; the harness only guarantees it never does so itself. Re-runnable: a second run finds the PR open, refreshes its body, and the capture merges into its record, carrying forward the rows it cannot reach. Depends on the review runner's `plan_end` stamp carrying `verdict` and `head`, on the manifest fence's `branches[0]`, and on `pr.sh` printing the PR url on stdout — on a line beginning `  pr `, the only lines the close reads a url from, so a refused push naming the remote's url is never stamped as a PR — and exiting non-zero when it opened nothing it meant to (from template-version 5 there is no exit-0 skip for an unauthenticated forge, so `pr_opened rc=0` with no url means only a deliberate skip — no `pr.sh` seeded, or no forge CLI installed). Refuses in an orchestrator session, after the argument loop and before anything is read (`refuse_orchestrator_session`). When the judged tree carries `OWNER_BRIEF.md` it also refuses — before anything is written, from git at the judged head — a review whose `## Acceptance` table is missing, has a row that is not `done` or omits an owner item, a missing deviations section, no conformance check or report (or one no review round committed), and any owner item the conformance check does not mark `done` — unless an earlier round's check marked it `done` on evidence that has not changed since — the feature directory's bookkeeping, which no change list carries, anchors nothing and is named to the helper so evidence citing it carries nothing (`--bookkeeping`) — which is carried forward with a `carried` line and listed in the PR's notes (`CONFORMANCE_CARRIED`; `LIFECYCLE.md` → "The owner's brief and the conformance check", rule 3); it runs the helper as `python3 -I -B`, so a module planted beside it is not imported in place of the stdlib's; it exports `CONFORMANCE_SCRIPT` and `CONFORMANCE_REPORT` to `pr.sh`. Without an owner brief it prints one `note` and requires nothing. A security audit still `escalated` after `AUDIT_ESCALATED_ROUND_CAP` escalated audit rounds no longer refuses it: it goes on with the blocking findings open, needing a template-version 8 `pr.sh` and `conformance.py`, and exports the report's `## Findings` text to `pr.sh` as `AUDIT_OPEN_FINDINGS` (`self/features/audit-stopping-rule/`; `self/tests/security-audit.sh`). **Scope and rulings** (`self/features/owner-brief-scope/`; `self/tests/owner-brief-scope.sh`): only the items the brief's `## Scope` lists as owned are held to `done` (a brief with no Scope is judged whole, with one `note`), and the close does not refuse on an owned item a ruling names — `<feature>/rulings.md`, read from git at `HEAD` whoever wrote it last (a `<slug>: rulings` commit touching nothing else is the one more coordinator commit accepted after the judged head, beside `<slug>: backlog`; a `cost records` or `PR` commit may not carry the file). The close then goes on through the PR, the capture and the records commit as usual, exporting the rulings to `pr.sh` as `OWNER_RULINGS` and the commit that last wrote them as `OWNER_RULINGS_PROVENANCE`, so every ruled item is listed in the PR's deviations section with the conformance check's own answer and that provenance, and the title is marked; it needs a template-version 8 `pr.sh` for that and refuses without one. `LIFECYCLE.md` → step 6. |
| `audit_superset.py` | The **superset rule of the audit bar**, applied mechanically (`self/features/audit-bar/`; `LIFECYCLE.md` → "The security audit", "The bar a finding has to clear"): `audit_superset.py <family.tsv>` reads a security audit's table of one input family — rows `<input> <head result> <base result> <base refusal>`, tab-separated, results `allow`/`ask`/`deny`, refusal `reason`/`accident`/`none` — and prints `<class><TAB><input>` per row: `no-regression`, `non-blocking` (the head is more permissive, the base refused by accident, and the family holds at least one row the base refused for a reason with none of those more permissive on the head) or `blocking`. Exit 2 and nothing on stdout for a table it cannot read, so the finding stays blocking. Run by the audit from its throwaway copy of the head (`templates/SECURITY_AUDIT.md`); the close never calls it, so it is no audit path. `self/tests/audit-bar.sh` S1–S4. |
| `conformance.py` | The **brief-conformance helper** (`self/features/brief-conformance-checks/`; `LIFECYCLE.md` → "The owner's brief and the conformance check"): one parser for the three report shapes the owner's-brief checks read, **executed, never imported**, by `run-review.sh`, `feature-close.sh` and `pr.sh` (template-version 8, through `CONFORMANCE_SCRIPT`). Subcommands: `items <owner-brief>` (one `<id><TAB><title>` per item **to judge**. The items: every heading starting with a number and `.` or `)`; with none, every top-level numbered list item, numbered by position as a renderer numbers it and titled by its opening bold span; headings win; nothing inside a code fence counts, a fence being one CommonMark reads — at most three spaces in, closed only by the same character at least as long — in every parser here (`self/features/conformance-parser-hardening/`, item 1); else one item `1`; two items with one id refuse the brief. To judge: the ones the Scope lists as owned — all of them with no Scope section; a ruling takes none out), `scope <owner-brief>` (one `<id><TAB><class><TAB><title>` per item, class `owned`, `not owed` or `process`, from the brief's `Scope` section: three top-level bullets, indented at most three spaces, labelled `Owned`, `Not owed`, `Process`, each once, naming items by id as bare numbers set off by commas, semicolons, dashes, `and` or a sentence end; a line of the section, or the heading that ends it, carrying one of the labels and a colon-like character without being such a bullet — numbered, a paragraph, nested, quoted, and read fail-closed in NFKC with format characters, HTML tags, task markers, emphasis, code quotes, table pipes, `#`s and backslashes taken off (`self/features/conformance-parser-hardening/`, item 3) — refuses the brief; every item in exactly one list, one at least owned; exit 5 with every item `owned` when the brief has no Scope section), `round-budget <owner-brief>` (`<cap><TAB><extra>` when the Scope carries the optional fourth bullet `- **Round budget:** cap N, extra M.` — its two numbers; nothing when it declares none; any other count of numbers, a cap below 1 or above 20, or more than 3 extra rounds refuses the brief, in `scope` and `items` too), `rulings <rulings-file>` (the rows `{ id, ruling, reason, ruled by }` of the table under `## Rulings`, header `| Item | Ruling | Reason | Ruled by |`; a missing table, an empty cell or an item ruled twice refuses the file), `table <report> <heading>` (the rows `<id>`, result, evidence of an `Item | Evidence | Result` table, a result outside `done` / `partial` / `not done` read as unknown and so not done), `check-close --owner-brief <f> --review <f> --conformance <f> [--rulings <f>] [--tracked <f> [--bookkeeping <f>] --round <report> <changed> …] [--carried-out <f>]` (one problem per line — a row that is not done, a missing section, an item to judge with no row, a "review says X, conformance says Y" disagreement, a rulings file `rulings` would refuse or that names an id the brief does not define — exit 1. With the paths tracked at the judged head and, newest first, each earlier round's conformance report with the paths changed since that round judged its tree, an item is **carried forward** with a `carried` line on stderr — and one line in the `--carried-out` file, which `pr-body` lists in the notes through `CONFORMANCE_CARRIED` — when three things hold: the review calls it `done`; the newest earlier round that marked it `done` named a tracked file; and no evidence for it since then is about a changed path — the path, file name, module stem or folder, matched as text in NFC; evidence holding a glob or brace character, or anything that is not plain text (a backslash, `&`, `<`, `>`, a code span split mid-name, a character outside printable ASCII that is not a cased letter, dash, curly quote or maths sign), carries nothing, and the anchor is a tracked file's path or file name delimited on both sides, never part of a longer name or under a prefix; evidence naming an entry of `--bookkeeping` — the feature directory's `CONFORMANCE_BOOKKEEPING`, which the close leaves out of `--tracked` and every changed list — whole or by a tail standing alone (`NOTES.md`, a bare `README.md`), carries nothing (`self/features/conformance-parser-hardening/`, item 4) (`self/features/conformance-carry-forward/`; `feature-close.sh` passes them from the `S: review round K` commits, `--round` without `--tracked` is exit 2); an item that is not owed, process or ruled is no reason to refuse whatever either table says of it, which in the review's table covers only that item's **own row**, a first cell that is its id alone or its id and title: a row of the review's own that merely opens with the number, `3. plan line`, is refused like any row not done), `pr-body <report> [--conformance <f>]` (`## Acceptance` first when the report has one, then the `## Needs your decision` section it composes — `None`, or one tagged line per thing the owner has to decide — then `## Deviations from the brief` as notes with the out-of-scope files appended, then the rest in order, the text before the report's first heading under `## Review verdict`; the acceptance section is its heading and table rows alone, a `<` outside a code span escaped in them, so no look-alike decisions heading can stand above the harness's, and every `<!--` the report wrote is escaped wherever the body carries it — `self/features/conformance-parser-hardening/`, item 2), `deviations <body> [--owner-brief-present]` (`none` or `non-empty`: whether the body's decisions section holds anything; for a body with no such section, the reviewer's lines of that text decide, where a missing deviations section is non-empty beside an acceptance table or with the flag), `hold <report> [--conformance <f>]` (whether the PR for that report **waits for the owner**: `none`, or one line per reason — `open audit findings`, `ruled items`, `the review's deviations` (a `reviewer: decide` line), one for each kind of line in the decisions section; it composes the body `pr-body` composes from the same arguments and environment and reads it with `mark_state`, the function `deviations` prints, told of an owner brief exactly when `--conformance` is given, so the mark `pr.sh` puts on the title and the hold `feature-close.sh` puts on the merge request are one decision; any failure prints nothing, which the close reads as held — `self/features/held-pr-no-merge-request/`), `summary --owner-brief <f> --conformance <f>`. Exit codes: 0, 1 problems, 2 usage or an unreadable file, 3 no table, 4 a refused owner brief or rulings file (reasons on stderr), 5 `scope` on a brief with no Scope section. Pure standard library; an **audit path** (`plan-runner-roots.sh` → `AUDIT_TOOLING_PATHS`), because the close refuses on what it prints. **Only the "Needs your decision" section marks and holds a PR** (`self/features/owner-decisions-section/`): `pr-body` composes it from inputs, never from the report, as one line per thing the owner has to decide — `audit finding`, from the environment variable `AUDIT_OPEN_FINDINGS` (a file: the security audit's open findings, exported by the close once the audit round cap is reached; `self/features/audit-stopping-rule/`), one line per finding, a table row as its header's `name: cell` pairs; `ruling`, from `OWNER_RULINGS` (a file: the feature's `rulings.md` as git holds it, exported by the close when it has rows), one line per row — what the conformance check **actually answered** for the item (from `--conformance`: the result, `no row`, or that no report was given), what the review's acceptance table answered, the provenance of the commit that last wrote the file, the text of `OWNER_RULINGS_PROVENANCE` (short sha, subject, author, `Claude-Session` trailer; exported by the close) labelled self-reported, and only then its ruling, reason and who ruled (`self/features/owner-brief-scope/`); `reviewer: decide`, each line of every deviations section of the review that does not itself open `[note]` (one that opens `[decide]`, with no tag, or with any other — classed line by line, so a line nested, wrapped, quoted or fenced under a `[note]` holds unless it opens `[note]` too; only a line of markup alone, a bare fence delimiter or a rule, is not classed) and a missing deviations section. Everything it renders has `<` escaped. `[note]` lines and the out-of-scope files are notes and hold nothing; the listing leaves out the BACKLOG file `CONFORMANCE_BACKLOG_PATH` names (exported by `run-review.sh` and the close). `self/tests/brief-conformance.sh`, `self/tests/owner-brief-scope.sh`, `self/tests/held-pr-no-merge-request.sh`, `self/tests/owner-decisions-section.sh`. |
| `forge.sh` | The **forge adapter**, and the only code here that talks to the forge (`self/DESIGN-2026-10-05-cloud-execution.md` §5): `forge.sh pr-find <head>` prints the `html_url` of the open PR whose head is `<head>`, or nothing; `forge.sh pr-open <head> <base> <title> <body-file>` opens one and prints its `html_url`; `forge.sh pr-edit <pr-url> <body-file> [title]` replaces that PR's body with the file's bytes — and its title, when a third word is given (template-version 8's `[deviations] <slug>` mark) — and prints its `html_url` — what `pr.sh` calls from template-version 7 when it finds the PR an earlier round's close opened, so every re-close leaves the PR carrying the current round's review report; `forge.sh auto-merge <pr-url>` asks the forge to merge that PR when its checks pass and prints the url; `forge.sh reachable` prints `reachable <o>/<r>` when the forge answers. It is an **adapter** (design §1): it sources `env-profile.sh`, refuses a profile that is neither `local` nor `cloud` before any call, and only the last two verbs differ by profile — `auto-merge` is `gh pr merge <url> --auto --merge --delete-branch` locally and the cloud proxy's `PUT /repos/{o}/{r}/pulls/{n}/ccr/auto_merge` with `-f merge_method=merge` in a container (a merge commit, never a squash, in both; the number is the url's last path segment and must be digits, else it fails before any call; the cloud body field is unverified against the live route — `self/features/execution-profiles/NOTES.md` ruling 19), and `reachable` is `gh auth status` locally and `gh api repos/{o}/{r}` in a container, never `auth status` there. Find, open and edit are GitHub over **`gh api` REST only** everywhere — `GET /repos/{o}/{r}/pulls` with `head={o}:<head>` and `state=open`, `POST /repos/{o}/{r}/pulls` with head, base, title and the body read by gh from the file (`-F body=@<file>`), `PATCH /repos/{o}/{r}/pulls/{n}` with the body the same way (the number is the url's last path segment, digits or it fails before any call), responses parsed by gh's `--jq` — and never `gh pr …`, `gh auth status` or GraphQL, which is what makes the one path work both on a laptop and behind a Claude Code cloud container's proxy (which refuses GraphQL and fails the auth probe while REST works). Called by a repo's `pr.sh` — find and open from template-version 5, the merge request's `pr-find` then `auto-merge` from 6, the body refresh's `pr-edit` from 7 — which `feature-close.sh` hands its path as `FORGE_SCRIPT`; a non-GitHub repo keeps its own forge code in `pr.sh` and never calls it. Exit codes: 0 success (only `pr-find` may print nothing), 1 failure with one line on stderr (a bad profile, an origin naming no repository, `gh` missing, a call that failed, a response with no url, a missing body file, a PR url with no number), 2 usage. `self/tests/pr-body-refresh.sh` drives `pr-edit`. **Depends on** (none of it visible at a call site): `env-profile.sh` beside it; the `remote.origin.url` **as configured** in the checkout holding this copy (read raw — `insteadOf` is transport, not identity; https with or without `.git`, `ssh://` and scp-style `git@host:o/r` give the same `{o}/{r}`, the last two path segments; a local path, `file://` or no origin is refused before any call), and `gh` on PATH with credentials that reach the REST API — a token locally, the proxy's injected credentials in a container — against gh's own host (`GH_HOST`, default github.com). |
| `env-profile.sh` | The **profile detector and the checkout-layout adapter** (`self/DESIGN-2026-10-05-cloud-execution.md` §1, §2), sourced by `feature-start.sh` and `forge.sh` beside `plan-runner-roots.sh`, and by `update.sh` only after a failed pull whose stderr reads as an authentication failure (its cloud `remedy` line). **The lifecycle never asks where it is running**: this is the shell's one way in to the detector — the rule itself lives in `hooks/env_profile.py`, which this file runs ONCE when sourced (one `python3 -B` call, two lines back: the profile and its decider) and the `PreToolUse` hook imports in-process — and `self/profile-confinement.sh` (a blocking `self/gate.sh` check) fails when either variable appears in any tracked non-prose file other than that module, this file (which exports the answer under `AGENTTOOLING_PROFILE`), the adapters (`forge.sh`, both `open-session.sh` copies) and `self/tests/`. Requires `hooks/env_profile.py` beside it (`<this dir>/hooks/`); without it — or without python3 — the profile is empty, a warning names the module, `PROFILE_DECIDED_BY` is `undetected` and `profile_check` refuses; the same under a caller's `set -e`, which sourcing it must never end silently (`plans/gate.sh` sources it that way, through `plans/environment.sh`). Detection: an explicit `AGENTTOOLING_PROFILE` wins (a value other than `local`/`cloud` fails `profile_check`, never falls back); else `CLAUDE_CODE_REMOTE=true` is `cloud`; else `local`. `AGENTTOOLING_PROFILE` is then exported, so an adapter run by the caller reads the decided value, and `PROFILE_DECIDED_BY` says which variable decided (`AGENTTOOLING_PROFILE`, `CLAUDE_CODE_REMOTE`, `default`). Functions: `profile_name`, `profile_describe` (the start's `profile` line), `profile_is_cloud`, `profile_check`; and the layout — `layout_init <primary> <worktrees-dir> <base> [<branch>]` first (it also records the branch the primary is on, `layout_launch_branch`), then `feature_checkout <slug>` (`<primary>/.worktrees/<slug>` locally, the primary in the cloud), `feature_branch <slug>` (the slug locally; in the cloud the `--branch` value, else the launch branch when it is not the base, else status 1) and `create_checkout <slug> <start-point>` (`git worktree add -q … -b <slug>` locally — the call the start always made; in the cloud nothing when already on the branch, else `git checkout -q -b <branch> <start-point>`). `self/tests/env-profile.sh` drives every case. |
| `session-start.sh` | The **`SessionStart` hook** every repo runs — `session-start.sh [--self]`, wired by `hooks/wire-settings.py` (`${CLAUDE_PROJECT_DIR}/agentTooling/session-start.sh` in a consuming repo, the guarded `--self` spelling in this checkout's tracked settings). agentTooling's own rather than seeded, so a change reaches every repo on its next `subtree pull`; the repo's own part is the seeded `plans/cloud-setup.sh` it CALLS, as `feature-start.sh` calls `plans/worktree-setup.sh`. First the **orientation**, in every profile, each line prefixed `agentTooling`: the profile and its decider (`profile_describe`) and the branch; then the one command that comes next — the feature started on this branch and its `feature-close.sh` when a **tracked** manifest's `branches[0]` is this branch (`manifest_branch`, after a `git grep` narrows the manifests to those mentioning it); else, in the cloud, `feature-start.sh <slug>` run **here**, on this branch, with no worktree and no other branch made — `--branch <name>` on `main` — and locally the primary checkout's start, or that no feature names this branch. Then, **in the cloud only and never under `--self`**, the repo's `plans/cloud-setup.sh` through `bash`, whose exit code is the hook's; absent, one line naming `sync-plans.sh`. In the cloud on `main` or a detached HEAD it adds one fixed line for a restarted container: a session continuing a feature started on another branch is off it, a fresh session on that branch is the fix, never commit or push `main` — except on a detached HEAD exactly at a started feature's `origin/<branch>` with the local branch absent or behind (`attachable_branches`: a cached clone re-checked-out detached, which a fresh session reproduces), where one line naming `attach-branch.sh [--self] <branch>` is printed instead of the start and restart lines. Read-only, no network, a few lines, since it runs on every start, resume and compaction. Depends on `env-profile.sh` and `plan-runner-roots.sh` (`resolve_roots`, `attachable_branches`, and `started_features_on` over `manifest_branch` — the same lookup `update.sh`'s cloud fallback makes) beside it; spells no profile variable. `self/tests/session-start.sh`. |
| `attach-branch.sh` | Re-attaches a cloud container's **detached HEAD** to its feature's branch, moving nothing: `attach-branch.sh [--self] [<branch>]` (`self/features/detached-at-branch-tip-attach/`). The shape: a session launched to continue a branch comes up detached exactly at `origin/<branch>`, the local `<branch>` a stale ancestor from a cached clone — the hook refuses `git checkout -B`, a plain checkout would land on the stale commit, and a fresh session reproduces it. It acts only when `plan-runner-roots.sh`'s `attachable_branches` holds — HEAD detached, `<branch>` a tracked manifest's `branches[0]`, `origin/<branch>` IS HEAD's commit, the local ref absent or an ancestor of HEAD — and then `git update-ref` (compare-and-swap on the old value) points the branch at HEAD, checks it out (the same commit: the working tree and any local edit stay), and sets its upstream. No `<branch>` takes the only candidate. A branch checked out in another worktree is refused before the `update-ref`, which is plumbing and would move it under that worktree. Cloud only; already on a started feature's branch is exit 0; every other case is refused untouched with the failing condition named (exit 1; usage 2). It moves a ref, so it is not on the hook's read-only entry-point list and prompts like `feature-start.sh`; the hook's cloud refusals on that shape name it. Depends on `plan-runner-roots.sh` and `env-profile.sh` beside it. `self/tests/attach-branch.sh`. |
| `feature-sync.sh` | Brings a started feature's branch up to date with its base: `feature-sync.sh [--self] <slug>` (`self/features/branch-sync-and-fanout-docs/`). For the feature whose PR lands after a sibling's has moved `main`: the hook denies the quick shapes (`reset --hard`, `checkout -B`, a rebase, a force-push; `LIFECYCLE.md` rule 2), and this is the sanctioned one. It fetches `origin <base>` (the fence's `base`, `main` when absent) and merges it with an ordinary merge commit, `--no-ff`, subject `<slug>: merge origin/<base>`; it never rebases, resets or pushes. Refused untouched (exit 1): a dirty tree (tracked or untracked), a merge already in progress, a checkout not on the slug's `branches[0]` (`manifest_branch`) or whose manifest is not tracked (`started_features_on`), an orchestrator's session (`refuse_orchestrator_session`), a base that cannot be fetched. Already up to date is exit 0 with nothing done. On a conflict (exit 3) the merge is left in progress, every conflicted file is named, and the next commands are printed (resolve, `git add`, `git commit`; or `git merge --abort`). On success it says what comes next: renumber colliding migration or test ids and keep every sibling's fields, re-run the gate, review the merge as a new round, push. It moves a ref, so it is not on the hook's read-only entry-point list and prompts. Depends on `plan-runner-roots.sh` beside it. `self/tests/feature-sync.sh`. |
| `stamp-timing.sh` | Appends one wall-clock line to a feature's `timing.jsonl` by hand: `stamp-timing.sh [--self] <slug> <event> [key=value ...]`. The runners stamp their own boundaries; this is for the one build that has no runner — a **direct** feature's implementer stamping `checkpoint status=<status>` at each checkpoint milestone (`AGENT_DIRECT.md`), which is what lets `analysis/report.py` split its single transcript span into tests, build and gate. An unknown feature, a missing event or a detail that is not `key=value` is an error, never a silently dropped stamp. |
| `plan-runner-lib.sh` | The queue/resume/logging/routing machinery all three runners source. Single source of truth for the subtle parts — the file-first stream capture (`claude` writes `.stream.jsonl` itself; `follow_stream` feeds the FIFO and the display from it), the SIGPIPE trap that keeps a closed consumer from failing a plan, the FIFO-PID wait race, usage-limit detection, stream finalization, and the per-attempt accumulation that keeps a resumed plan's earlier runs from being re-billed as planning cost. Not run directly. `QUEUE` is only ever used to build paths, which is why a new queue costs a wrapper script and no change here. Also owns sentinel handling (`is_gate_sentinel`, `level_verify_queued`, `run_level_gate`) and the `PLAN_MAX_NN` bound on `list_plans`. |
| `plan-runner-roots.sh` | Resolves normal vs `--self` roots (`REPO_DIR`, `FEATURES_DIR`, gate script, PR hook, review-report path, and `BACKLOG_LABEL` — which `backlog_path_from_top` prints from the git toplevel, the value `run-review.sh` and `feature-close.sh` export as `CONFORMANCE_BACKLOG_PATH` (`CONFORMANCE_BACKLOG_ENV`) so `conformance.py` leaves the BACKLOG file out of the out-of-scope notes) for all the runners, decides whether a round past an owner brief's cap is covered by its budget (`round_commit`, `round_docs_path`, `round_rework_uncovered`: every first-parent commit since the previous round's is docs-only — `README.md` files, the BACKLOG, the feature's own records, each a regular non-executable file — or a clean merge of the base, read from git alone; `LIFECYCLE.md` → "The round budget"), holds the one place the lifecycle runs `git push` (`PUSH_REMOTE`, `push_feature_branch <checkout> <branch>` returning 0 / `PUSH_RC_NO_REMOTE` / `PUSH_RC_FAILED` — `feature-capture.sh` calls it and refuses on a failure — and `checkpoint_push`, the advisory wrapper the cloud start and review round call: one line pushed, one `  warn` failed, nothing with no `origin`, status 0, `GIT_TERMINAL_PROMPT=0`; no retry), holds `GATE_RESUME_ON` — the `GATE_RESUME` value every gate the harness runs is handed (`run_level_gate`, `run-batch.sh`'s final gate and regate, `feature-start.sh`'s base gate), so a gate that resumes skips what already passed on the same tree — and holds what the runners, `run-batch.sh`, `feature-close.sh`, `feature-capture.sh` and `stamp-timing.sh` must agree on: `stamp_timing` (one `timing.jsonl` line per event, every detail a string, every line carrying its `round`); the verdict vocabulary and its reader (`VERDICT_PREFIX`, `VERDICT_CLEAN`, `VERDICT_ESCALATED`, `VERDICT_UNREADABLE`, `report_verdict` — the report's **first line** and nothing else, its case folded and its space and `\r` trimmed before the prefix is matched); the round arithmetic (`completed_review_count`, `next_round`, `TIMING_ROUND` fixed once per pass); the readers of a round's outcome (`latest_review_plan` over `review/complete/` and `review/failed/`, highest by the stem's **leading number** and not lexically, since a feature whose own numbering crosses 99 holds stems of two widths until its filenames are re-padded; `review_plan_end <slug> <stem> verdict\|head\|round`); the manifest fence's readers, `manifest_field <readme> <key>` (the last json fence, through jq) and **`manifest_branch <readme> <slug>`, the one reader of a feature's branch** — the fence's `branches[0]`, falling back to the slug when the list is missing, empty or not a list or the manifest is absent — which `feature-close.sh` and `feature-capture.sh` both use, so neither derives a branch from the slug; **`started_features_on <repo-dir> <features-label> <branch>`**, every TRACKED manifest whose `manifest_branch` is the branch, merged or not (one session holds one branch holds one feature), one slug a line — the answer to "which feature is started here" for `session-start.sh`'s orientation (its first line) and `update.sh`'s cloud fallback (exactly one, or refused); **`attachable_branches <repo-dir> <features-label>`**, on a detached HEAD every started feature's branch whose `origin/<branch>` IS HEAD's commit and whose local ref is absent or an ancestor of HEAD (`ATTACH_REMOTE`), for `attach-branch.sh` and `session-start.sh`; **`feature_repo_name <checkout>`**, the repo half of `feature: <repo>/<slug>` — the origin URL's repository name without `.git`, else the directory, `agentTooling` under `SELF_MODE` (`SELF_REPO_DISPLAY_NAME`, which is `analysis`'s `repo_display_name(roots.SELF_CORPUS_IDENTITY)`; `self/tests/claimant-case.sh` C7) — which `feature-start.sh`'s brief-header line and `feature-capture.sh`'s `--for` both use; and **the one reader of which dirty paths are the harness's own records** — `COST_FILES` (the feature's `routing.json` among them), the per-plan sidecar constants, `ANNOTATION_FILES`, `is_cost_usage_path`, and `stray_paths <status output> <admitted sibling slugs>` over the three path labels `stray_labels <slug> <checkout>` sets (`FEATURE_REL`, `FEATURES_REL`, `STRAY_SLUG`). Its two callers are `feature-capture.sh`, which admits `NO_SIBLINGS` before its annotation step and exactly the slugs `--annotate-frozen` returned after it, and `feature-close.sh`, which admits none because it annotates nothing. One copy of each, because a runner and the close disagreeing about a verdict is how an unreviewed tree gets merged, and a close looser than the capture is a file refused after the PR is open instead of before it. `stray_paths`' RETURN CODE, not just its stdout, is the contract: 0 means the three labels were set and its list is complete, `STRAY_UNJUDGED_RC` means `stray_labels` was never called and it judged nothing — so every caller must be `if ! STRAY="$(stray_paths …)"; then refuse …; fi`, which also refuses on any other way the command substitution's subshell can die (`set -u` on a missing label used to kill only that subshell and read back as "nothing is stray"). Sourced, never run directly; `self/tests/verdict-readers.sh` calls the round readers and `stray_paths`/`stray_labels` directly. Also the orchestrator-role reader, `orchestrator_record_for_session <id>` and `refuse_orchestrator_session <id>` (prints `  refused  <reason>` and exits 1; one line in each script that builds), which run `hooks/orchestrator_role.py` beside it — the one rule, which the hook imports too; absent, there is no record and nothing is refused (`self/tests/orchestrator-role.sh`). It also holds the audit round cap (`AUDIT_ESCALATED_ROUND_CAP`), `audit_escalated_rounds` — the commits reachable from a head that are `<slug>: review round N`, changed `audit-report.md` and whose copy opens `Verdict: escalated`, read from git only — and `audit_findings_section` (`self/features/audit-stopping-rule/`; `self/tests/security-audit.sh`). It also holds the names the owner's-brief checks share across the start, the review runner and the close: `OWNER_BRIEF_NAME`, `CONFORMANCE_SCRIPT_NAME`, `CONFORMANCE_NO_SCOPE_RC` (mirrors `conformance.py`'s exit 5), `OWNER_RULINGS_NAME` (`rulings.md`), `RULINGS_COMMIT_SUFFIX` (`: rulings`) and `SCOPE_CLASS_OWNED`, the class `conformance.py scope` prints for an item to judge (`self/features/owner-brief-scope/`). |

### Costing

| File | What it is |
|---|---|
| `analysis/` | Stdlib-only Python scripts pricing and reporting what a feature cost to plan and build — the dated rate history (`rates_history.json`, appended to from LiteLLM's price list by `refresh_rates.py`; a model it does not hold yet is priced from that list live, as `litellm-live`, and named in the warnings), planning-session capture, the claims ledger, the routing record, and the cross-feature cost report (`report.py --all`, which first writes the report of every feature that has a `planning.json` and no `report.json`). `feature-capture.sh` runs them for one feature on its branch; there is **no weekly sweep** — what is left of one is `analysis/README.md` → "Repair tools" (`backfill_usage.py`, a corpus-wide `recover_attempts.py`, `capture_planning.py --all`, `--recapture`), each with the one reason to reach for it. A capture **merges into the `planning.json` it finds**: rows it cannot reach — an earlier round's container, an expired transcript — are kept from the committed record, each marked `carried_from` with its original capture date, and only `--force` rebuilds from what one scan reaches. See `analysis/README.md`. |

### Experiments

| File | What it is |
|---|---|
| `harness/` | The experiment harness that runs one: it builds a frozen fixture several ways, reviews and reworks every tree from the same brief, scores each run and appends it to a ledger. `harness/run.sh <experiment-dir>` from the consuming repo root, `--dry-run` first; `new-fixture.sh` / `check-fixture.sh` / `new-experiment.sh` / `publish.sh` scaffold, validate, and publish around it. Isolation between arms is structural rather than a rule — no stage reads across worktrees, and the review brief exists before any method runs. An experiment runs from, and lives on, the repository it measures: fixtures, programs and experiments live in the consuming repo under `plans/experiments/`, pin that repo's own commits, build in worktrees of its own checkout, and are driven by its own vendored `harness/` (a fixture naming another repository is refused); only an arm's pinned agentTooling and a spec living in another repository (`spec.url`) are read from elsewhere, read-only, resolved by URL on whichever machine runs them (a laptop or a Claude Code cloud container). An experiment may name the agentTooling version each arm runs under (`agent_tooling`), which the setup stage pins into the arm's worktree. An experiment may also name **programs** (`programs`): an orchestrator session running an ordered list of features, one implementer per feature, compared as one feature set. See `harness/README.md`; `harness/SPEC.md` is the design record. |
| `harness/EXPERIMENTS.md` | How to A/B a doctrine or runner change against the version before it — arms as pinned worktrees, a checklist written first, a behaviour score script through real routes, `report.py` for cost, and what counts as noise. `templates/experiment/CHECKLIST.md` is the skeleton. |

### Installing into a consuming repo, and keeping it current

| File | What it is |
|---|---|
| `CONVENTIONS.md` | Repo-agnostic working conventions — file access, the shell command shape (the hook's rewrite table, with the reasoning in `hooks/README.md`), the delegate-brief header (`feature: <repo>/<slug>` or `feature: none — <reason>` first, which cost attribution claims a delegate by), the README index and its two required entry shapes, debugging, named constants, and the pointer to `plans/PROJECT_FACTS.md` before authoring plans. Imported by each repo's root `CLAUDE.md`, and loaded once per session even where `CLAUDE.md` here imports it again: Claude Code loads an already-loaded import once (`self/features/claude-md-chain/NOTES.md`). |
| `check-readme-index.py` | The read-only README-index checker: for every tracked folder with a `README.md`, each tracked file and direct subfolder the README never names, one line each; exit 1 if any (`--report-only`: exit 0), 2 on an error. `--ignore <file>` takes the repo-owned ignore list; a generated README is checked together with the repo-owned file its header names. Run with `python3 -B`. agentTooling's own gate runs it blocking; a consuming repo opts in ("Adopting the README-index check"). Its docstring is the one statement of the recognition rule and the ignore format. |
| `sync-plans.sh` | Writes the generated `plans/` stubs (`README.md`, `interactive/README.md`, `features/README.md`, `features/TEMPLATE.md`, `.gitignore`, `ORCHESTRATOR_BRIEF.md`, `ORCHESTRATOR_SESSION_BRIEF.md`) from `templates/`, and seeds the eight repo-owned files (`PROJECT_FACTS.md`, `BACKLOG.md`, `gate.sh`, `pr.sh`, `worktree-setup.sh`, `open-session.sh`, and the two environment adapters of `self/DESIGN-2026-10-05-cloud-execution.md` §7 — `environment.sh`, seeded without the executable bit since it is sourced, and `cloud-setup.sh`) only when absent. Run at install and after every `subtree pull`. Never overwrites those eight. A stub that differs from its template is told apart (`stub_origin`) by whether it is byte-identical to a template version the repo has committed — an upstream change, `STALE` then `synced … (template changed upstream)` — or matches none — a hand edit, `EDITED` under `--check` and `OVERWROTE` on the write path, each an item, with the lines the overwrite drops printed behind `| `; with no git or a shallow clone it cannot tell, says why, and reports the dropped lines anyway. Depends on the consuming repo's own git history holding every vendored `<prefix>/templates/plans/` version (each `subtree pull` commits one) and on this directory sitting inside that repo's checkout. Its write path also runs `analysis/routing.py --migrate`, which empties the old `plans/routing/` into the feature each record names (`plans/features/<slug>/routing.json`) and prints one line per move for the human to commit — idempotent, silent once the directory is gone, and never a failure; `--check` writes nothing, so it does not run it. After writing the stubs it untracks every file under `plans/` that the just-written `plans/.gitignore` ignores yet git tracks (`untrack_ignored`: `git rm --cached`, one `UNTRACKED plans/<path>` line each, the file left on disk and the untrack staged for the human to commit; under `--check` each is a `TRACKED` item) — a pattern never untracks a committed file, and a `plans/review-report.md` committed before its ignore line arrived otherwise rides every review round and conflicts between concurrent features. Only `plans/.gitignore`'s own patterns count (`git check-ignore -v`'s source), never the root `.gitignore`'s; `run-review.sh` does the same for the report in its own commit, whichever runs first (`self/tests/review-report-untrack.sh`). Also merges the `PreToolUse` hook entry for `hooks/allow-repo-commands.sh`, the `SessionStart` entry running `plans/cloud-setup.sh` (no guard in the entry — the script exits at once outside the cloud profile — and none under `--self`), the `Edit` and `Bash` deny rules and the `Edit` ask rules (the whole vendored tree `agentTooling/**`, `plans/orchestrations/**`, and a feature's owner rulings `plans/features/*/rulings.md`) from `hooks/wire-settings.py` into the repo's `.claude/settings.json` — each appended when absent, left alone when present, never copied over, and nothing the repo had is removed but a rule the helper itself once wrote and has retired — the `Bash(git stash:*)` deny the policy table dropped, and the `Edit(**/agentTooling/hooks/**)` deny its ask rule replaced, which beat the ask wherever both stood, and the two narrow vendored ask rules (`agentTooling/hooks/**`, `agentTooling/self/orchestrations/**`) the tree-wide one subsumes — and never an allow rule. It also merges the OS **`sandbox` block** (`hooks/README.md` → "The sandbox block"): `enabled` (the `SANDBOX_ENABLED` switch, off today), `failIfUnavailable` and `allowUnsandboxedCommands: false` are set back wherever they stand — they govern interactive sessions too — while `denyRead` and `allowedDomains` are unioned into the repo's own. `--check` reports without writing: stale stubs, repo-owned scripts behind the template's `template-version` or `missing` (a deleted `environment.sh` or `cloud-setup.sh` among them, reported as `BACKLOG.md` is), an unfilled `PROJECT_FACTS.md`, a missing `BACKLOG.md`, an unwired hook or SessionStart entry, a missing deny or ask rule, counted by kind, a retired rule still present, or a sandbox block whose owned settings differ from the generator's or that is missing entries. The generated stubs now include `ORCHESTRATOR_SESSION_BRIEF.md`, the orchestrator session's own brief. |
| `update.sh` | From a consuming repo, run as the copy inside a `pull-agenttooling-pr<N>` feature's worktree — in a Claude Code cloud container, the checkout's own copy, since the container is the worktree (`LIFECYCLE.md` → "Propagate"): refuse the source checkout, refuse unless the checkout is on a started feature's branch — a detached HEAD and `main` are refused naming `feature-start.sh … --method hand`, and a branch `B` is a feature's when `plans/features/B/README.md` exists or, failing that, when exactly one **tracked** manifest, not already on `origin/main`, whose `branches[0]` is `B` (the cloud layout, where `B` is the session's `claude/…` branch; `plan-runner-roots.sh`'s `started_features_on`, sourced only on that path, before the pull); none is refused naming the path it looked for, two or more naming every slug — refuse on a dirty tree, fetch and check the **trailer chain** — the base `git subtree pull --squash` will merge from (`latest_squash`, a replay of git subtree's `find_latest_squash`) against the vendored tree, one `chain` line: `intact`, `fragile` (the base a mainline commit holding trailers a forge squash-merge copied), `broken` (`agentTooling/` is a newer upstream commit's tree than the recorded split — **re-anchored** there before the pull: a parentless squash commit with the trailers in a closing block, joined by a no-change `ours` merge whose message carries none; an `anchor` line), `edited` (local edits; `--base <sha>` re-anchors by hand) or `none` (`self/features/subtree-pull-keeps-base/`) — `git subtree pull --squash` onto that branch (the `pull` line names the branch and the feature; a pull stopped on conflicts leaves the merge in progress and prints `conflict` and `resolve` lines: replace the prefix with `MERGE_HEAD`'s tree by `git rm -r` and `git read-tree --prefix=… -u MERGE_HEAD`, and commit that merge; after an anchor, the base lookup is re-run and the pull refused if it does not land on the new squash commit), print the upstream sha the squash commit records (`git-subtree-split:`) on a `split` line for the manifest prose, then run the freshly pulled `sync-plans.sh`. A failed pull whose stderr reads as a failed authentication (`AUTH_FAILURE_RE`: `could not read Username`, `Authentication failed`, an HTTP 401/403, `Repository not found`) under the **cloud** profile adds one `remedy` line after git's error: the session's git proxy serves only attached repositories, so attach the remote's `owner/repo` with `add_repo` (claude-code-remote MCP, read access) and rerun. `update.sh --check` runs only the fetch and the `chain` line, skips the branch and dirty-tree refusals, writes nothing else, and exits 1 on `broken` or `none`. Creates no branch or worktree itself. Depends on a consuming repo's features living at `plans/features/` (`sync-plans.sh`'s `PLANS_DIR`), on `plan-runner-roots.sh` beside it for the cloud path (absent, that path refuses), on `env-profile.sh` beside it for the remedy (absent, no remedy line; sourced only after a failed fetch or pull), and on `git subtree`'s base lookup staying `find_latest_squash`'s (newest commit reachable from `HEAD` whose message has `git-subtree-dir: <prefix>` and a `git-subtree-split:`; a `git-subtree-mainline:` line sends it to the second parent). `self/tests/propagation-pull.sh`, `self/tests/update-cloud-branch.sh`, `self/tests/subtree-chain.sh`. |
| `hooks/` | Claude Code hook scripts. `allow-repo-commands.sh` is a `PreToolUse` hook approving repo-confined read and test Bash commands and the harness's own read-only entry points (`gate.sh`, `check-plans.sh`, `bash -n`, `shellcheck`, `py_compile`, `report.py`, a listing `capture_planning.py`, `manifest.py get`) included — each only when the word carries a directory component, since bash resolves a bare name along `$PATH` — and answering one of three verdicts for everything else: **REWRITE** — a command it could not read, denied with the rewrite as the reason so the model corrects itself rather than the human approving it — or **ASK** — a command it read and cannot vouch for, where it prints nothing and the human decides. Two shapes it reads perfectly well, on a line in the simple-line grammar, are denied outright with a reason each, behind an environment prefix or a wrapper too: a chained `cd`, naming the rewrite; a git command that moves a ref or rewrites history, naming `LIFECYCLE.md` rule 2 and both `feature-start.sh` (the way in) and `feature-close.sh` (the way out, from the worktree, before the merge) — that reason chosen by profile, the local layout's locally and, in a Claude Code cloud container, one naming the assigned branch and the started feature and its close, where the hook also refuses switching to another branch and a push whose target is not the current branch, and **approves** — the one write it ever approves — a plain `git push [-u] origin <branch>` of the started feature's own branch, run from the project root with no `-C` or other global option, the current branch and a tracked manifest's `branches[0]`, against the root checkout's own git directory (found by walking the filesystem) and a config that redirects and executes nothing (`own_push_allowed`, cloud only, fail-closed; `self/features/cloud-checkpoint-push/`, `self/features/own-push-real-gitdir/`) — plus, in both profiles, a push to `main` (`origin main`, `HEAD:main`, `--repo origin main`, a deletion of it, …), locally read from the command's words alone with its own reason (agents never push `main`; work reaches it through the PR `feature-close.sh` opens) (the profile from `env_profile.py`, the one detector, imported in-process; the branch read with `git` only on that cloud path; `self/tests/hook-cloud-profile.sh`). A line outside the grammar is read by no finer reader: one that names git is denied whole, every time, with a reason that says what put it outside and how to write it inside, and any other gets the rewrite reasons below or a prompt (`hooks/README.md` → "The contract" is the one statement of what the hook guarantees, held to its gate tests by `self/tests/hook-readme-contract.sh`). The REWRITE class is a heredoc into an interpreter, code as a string, a pipe into one, a program or a path decided at run time, a one-line compound (write the script to the scratchpad and run it by name); a line that does not tokenize, naming the quote; and, since 2026-09-18, a `$NAME` the shell expands, a `~`, a brace group the expansion refuses, a `..` path component, a bare or relative `cd`, a line break outside a quote or a heredoc, and a sequence mixing approved reads with one write — one write per Bash call, nothing else on the line (`CONVENTIONS.md` § Shell commands); and, since 2026-10-05, a `sleep` anywhere on the line — nobody polls: run it in the background and wait for the notification (`ORCHESTRATION.md`). After two such commands in one session it returns `ask` instead, keyed on the payload's `session_id` and `agent_id`; under `AGENTTOOLING_HEADLESS`, which `plan-runner-lib.sh` exports into every `claude -p` beside a per-pass `AGENTTOOLING_SCRATCH` directory it approves scripts from (with arguments, each confined to the project root or that directory; and `--add-dir` for it, since `acceptEdits` reaches the working directory only), it prints nothing there. Reads and tests only; writes still prompt, and every bypass the audit found is a case in `self/tests/allow-repo-commands.sh`, with the counter, the escalation and the scratch entry point in `self/tests/hook-escalation.sh`. `policy.py` is the git policy as data — the table the hook's deny reads and `bash_deny_rules()` renders the prefix rules from, so the two halves cannot drift (`self/tests/policy-table.sh`), plus the two cloud-only entries and the both-profile push-to-`main` entry (`GIT_PROTECTED_BRANCH`, `GIT_HOOK_ONLY`), which are hook-only and render no rule. In the cloud, a refused switch from `main` or a detached HEAD to a branch a manifest records as `branches[0]` — a restarted container, cloned on `main` — gets the off-branch reason: a fresh session on that branch, or the human checking it out, never "push only `main`" (`self/features/cloud-off-branch-remedy/`); on a detached HEAD a switch that would move the working tree off HEAD's commit is refused too, and when HEAD is exactly a started feature's `origin/<branch>` with the local branch absent or behind, every cloud refusal names `attach-branch.sh <branch>` instead (`self/features/detached-at-branch-tip-attach/`). `env_profile.py` is the profile detector — `detect()` returns the profile and what decided it — the one place either profile variable is spelled in code. `wire-settings.py` merges the hook entry, the `SessionStart` entry for `plans/cloud-setup.sh`, plus `Edit` deny rules for `.git/`, `.claude/`, the virtualenvs and `node_modules/`, an `Edit` **ask** rule for the whole vendored tree, `agentTooling/**` (the orchestrator allowlist runs its entry points unprompted, so an Edit to any is code that then runs; an attended session is prompted, a headless executor refused; `subtree pull` writes through git and is not seen), and one for the repo's own `plans/orchestrations/`, the `Bash` prefix deny rules, and the OS `sandbox` block (`enabled` from its `SANDBOX_ENABLED` switch, **off today** because a repo-level `allowRead` cannot re-open the Playwright cache under the user's read block; fail-closed, no unsandboxed retry, secret `denyRead`, a network allowlist — once on, the boundary under every Bash subprocess a runner auto-approves), into the repo's `.claude/settings.json`, removing only what it once wrote and has retired: the `Bash(git stash:*)` deny, which denied the read-only `git stash list`, and the `Edit(**/agentTooling/hooks/**)` deny its ask rule replaced, which beat the ask wherever both stood (`RETIRED_EDIT_DENY_RULES`), and the two narrow vendored asks the tree-wide rule subsumes (`RETIRED_EDIT_ASK_RULES`); `sync-plans.sh` calls it, and `--self` **generates** agentTooling's own, the tracked `.claude/settings.json` here, its hook command guarded to a no-op where `hooks/allow-repo-commands.sh` is absent, where `--check` is byte-for-byte (`self/gate.sh` records it). The hook is wired twice — a `Bash` and an `Agent` matcher (`HOOK_MATCHERS`) — and `orchestrator_role.py` is the orchestrator-role rule it imports and `plan-runner-roots.sh` reads (the record roots, fence keys, ledger name, slug pattern and refusal texts it shares with `analysis/` and `orchestration-start.sh` have one definition, `shared_rules.py`, which `analysis/roots.py` imports by path and `orchestration-start.sh` reads through its CLI; `self/tests/shared-rules.sh`): in a session whose id is an orchestration record's `session` (an orchestrator's — a coordinator record, `"kind": "coordinator"`, is no role), a Bash command running `feature-start.sh`, `run-plans.sh`, `run-verify.sh`, `run-review.sh`, `run-batch.sh` or `feature-close.sh`, and an `Agent` call whose prompt opens with a `feature: <repo>/<slug>` header (`brief_header.parse`; `feature: none — <reason>` is not one), are denied with one reason naming the remedy, a session of its own (`self/tests/hook-orchestrator-role.sh`). `brief_header.py` is the delegate-brief header's one definition, which the hook and `analysis/capture_planning.py` both read: an `Agent` call from any session whose prompt's first non-empty line is not `feature: <repo>/<slug>` or `feature: none — <reason>` is sent back naming that line (`self/tests/hook-brief-header.sh`). `simple_line.py` is the reader of the simple-line grammar (`self/DESIGN-2026-11-19-hook-allowlist.md` §1): `simple_line(text)` returns a line's commands or nothing; `command_allowed` approves only from what it returns and the deny side judges only what it returns, and it is held against bash and zsh themselves by `self/tests/hook-grammar-differential.sh`. See `hooks/README.md`. |
| `templates/` | Source for the generated `plans/` stubs, plus the `PROJECT_FACTS.md`, `BACKLOG.md`, `gate.sh`, `pr.sh`, `worktree-setup.sh`, `open-session.sh`, `environment.sh` and `cloud-setup.sh` skeletons. Edited here, never in the consuming repo. All eight are seeded once and then repo-owned, and the six scripts each carry a `# template-version:` line recorded with its content hash in `templates/plans/TEMPLATE_VERSIONS` — the hash of the whole file but that line, **comments included**, so no edit is free of a bump (`self/tests/template-versions.sh` keeps the two honest, blocking; `self/tests/template-version-bump.sh` shows it failing on an unbumped comment edit; `pr.sh` is at 7 — `forge.sh` for the GitHub part of opening since 5, no `gh auth status` skip, since 6 the merge request through `forge.sh auto-merge`, and since 7 an already-open PR's body refreshed through `forge.sh pr-edit` on every re-close — at or past the 4 whose `--merge-request` entry point `feature-close.sh` needs). `open-session.sh` (at 4) is what `feature-start.sh --open` runs to put a coordinator session inside the new worktree; its seeded body opens a Terminal.app window — under the cloud profile it says the session is already in the checkout and opens nothing — and swapping that for a tmux window or an editor is exactly why it is repo-owned. `gate.sh` is at 3 — it sources `environment.sh` and is **resumable**: each check's result is recorded under `plans/gate-state/<tree-sha>/`, and under `GATE_RESUME=1` (the runners and `feature-start.sh` set it) a check that already passed on the same tree is skipped (`self/DESIGN-2026-10-05-cloud-execution.md` §8) — and `worktree-setup.sh` at 2 sources `environment.sh` too. `environment.sh` (1) holds the facts that differ between a laptop and a cloud container, sourced, never run; `cloud-setup.sh` (3 — `setup_in_background` for a slow step and the `--wait` contract `feature-start.sh` waits on, see "Adopting cloud-setup.sh version 3"; 2 was a header-only bump) is the once-per-container step a `SessionStart` hook runs, a no-op outside the cloud profile (design §7; `templates/README.md`, which also says when the cloud environment's own setup script is the better place). The generated stubs' headers say they are overwritten on every pull, and the five folder stubs' headers name `PROJECT_FACTS.md` → "This repo's `plans/` contents" as the home of a repo's own entries for their folders (see "Adopting the repo-owned plans/ contents"). The generated stubs include `ORCHESTRATOR_BRIEF.md` (an implementer session's brief) and `ORCHESTRATOR_SESSION_BRIEF.md` (the orchestrator's own: it opens the record and builds nothing). |

### Self-hosting

| File | What it is |
|---|---|
| `self/` | agentTooling's own plan corpus — features, `PROJECT_FACTS.md`, `gate.sh`, `pr.sh`, and the behavioural checks in `self/tests/` — drained by `--self`. See `self/README.md`. |
| `.claude/settings.json` | This checkout's own permission policy — the `PreToolUse` hook entry, the `Edit` and `Bash` deny rules, the `hooks/` ask rule and the `sandbox` block — **tracked** and **generated** by `hooks/wire-settings.py --self --write`, never by hand, and kept honest by a blocking `self/gate.sh` check that fails on a missing file and compares a present one byte for byte with a fresh write, so an added rule fails it as surely as a missing one. Tracked so a fresh clone — every new cloud container — has the hook and the deny rules from its first tool call (`self/features/self-cloud-bootstrap/`: a policy a `SessionStart` hook wrote at startup raced that call). After a change to the policy constants, regenerate it with `python3 -B hooks/wire-settings.py --self --repo <root> --write` and commit it. It ships with the subtree, where only a session launched inside `agentTooling/` loads it — and every path it names exists there; its hook command is guarded to a silent no-op wherever `${CLAUDE_PROJECT_DIR}/hooks/allow-repo-commands.sh` is absent. A consuming repo's own copy lives at *its* root and is written by `sync-plans.sh`. `.claude/settings.local.json` beside it is git-ignored: Claude Code's own per-user file of "don't ask again" grants, never generated. |

Requires `claude` and `jq` on `PATH`. The runners check both at startup and exit 127
if either is missing — `jq` in particular would otherwise fail silently, since both of
its call sites suppress stderr, leaving an empty progress log and no terminal output
while plans still got filed as complete.

## Installing into a repo

**Mount at `agentTooling/`, exactly one level below the repo root.** The runners derive
`REPO_DIR` as `$SCRIPT_DIR/..` and the plan queue as
`$REPO_DIR/plans/features/<slug>/{auto,verify,review}`. Mounting deeper
(`tooling/agentTooling/`) silently resolves `REPO_DIR` to the wrong directory — `claude`
then runs from a subdirectory and the queue is never found. The scripts under
`analysis/` inherit the same constraint one level deeper (`parents[2]` from the script
file); see `analysis/README.md` → Where to run them.

```bash
git subtree add --prefix=agentTooling https://github.com/ssdesai/agentTooling.git main --squash
```

Then, in the consuming repo:

**1. Import the conventions from the root `CLAUDE.md`.** Keep that file thin — the
import plus whatever is genuinely project-specific:

```markdown
@agentTooling/CONVENTIONS.md

## Project-specific examples

[real field lists and file paths for README Rules 1 and 2, build/test commands]
```

Relative imports resolve against the file containing them, so `@agentTooling/CONVENTIONS.md`
is correct from a root `CLAUDE.md`. Paths in backticks are not imported, so
`` `@agentTooling/CONVENTIONS.md` `` stays literal text when you want to mention it.
Nothing about plan authoring, branch naming or the lifecycle belongs in that file:
`CONVENTIONS.md` already points at `plans/PROJECT_FACTS.md`, and `feature-start.sh`
refuses a bad branch name itself. The root file is loaded into every session, so a CLI
reference or a project changelog there is paid for on every task; those live in the
README or the spec.

**2. Nothing to do — `sync-plans.sh` writes `plans/.gitignore`** in step 3, covering the
per-level gate reports, the runners' raw event streams, the resumable gate's records and
the batch's live review verdict (`gate-report*.txt`, `**/*.stream.jsonl`, `**/*.logfifo`,
`/gate-state/`, `/review-report.md`).
This used to be a hand-maintained block in the repo's root `.gitignore`; equivalent
root-level patterns from an earlier install are harmless and can go.

**3. Create `plans/`:**

```bash
./agentTooling/sync-plans.sh
```

The first run ends `plans/ needs attention: 1 item(s).` and exits 1 — the freshly seeded
`plans/PROJECT_FACTS.md` is still the skeleton. That is the report doing its job, not a
failure; filling the file makes the run exit 0.

That creates `features/`, `interactive/`, writes their README/template stubs, and seeds
`plans/PROJECT_FACTS.md`, `plans/BACKLOG.md`, `plans/gate.sh`, `plans/pr.sh`,
`plans/worktree-setup.sh`, `plans/open-session.sh`, `plans/environment.sh` and
`plans/cloud-setup.sh` from the skeletons, and wires agentTooling's `session-start.sh` as
a `SessionStart` hook in `.claude/settings.json` beside the `PreToolUse` one — it prints
the session's orientation (profile, branch, the command that comes next) and then, in a
cloud container, runs `plans/cloud-setup.sh`. The last two seeded files
are for running in a Claude Code cloud container as well as on a laptop
(`templates/README.md`): `environment.sh` holds the facts that differ (a DB connection, a
browser path), `cloud-setup.sh` starts what a fresh container lacks, and both are no-ops
until filled in. `BACKLOG.md` ships empty and stays that
way until a feature leaves something behind — an exclusion that is real work, a review
escalation not taken, a defect found and not fixed (`AGENT_PLANS.md` → "The feature
manifest"). `pr.sh` opens the PR when `feature-close.sh` closes a clean round, from the
feature's own branch against the base its manifest records (`main` unless the feature was
stacked), and — called again as `pr.sh --merge-request <slug>`, after the cost record has
been pushed — asks the forge to merge under `PR_AUTO_MERGE`; the two entry points arrived
at `template-version: 4`, 5 hands the GitHub part of opening to `agentTooling/forge.sh`
(`gh api` REST only, so it works in a Claude Code cloud container too), and 6 the merge
request as well (`forge.sh auto-merge`, which asks the way each place allows). Check its forge
CLI (`gh` by default) before relying on it; it is repo-owned precisely so a non-GitHub
repo can swap that out, keeping its own forge code and never calling `forge.sh`. `worktree-setup.sh` ships as a no-op skeleton and is
where this repo's per-worktree setup goes — a venv, `npm install`, a dev port —
because `feature-start.sh` runs it inside every new feature worktree
(`LIFECYCLE.md`). `open-session.sh` is the other repo-owned hook that script runs — with
`--open`, and with the worktree path as its only argument — to launch the coordinator
session inside the worktree; it ships opening a Terminal.app window running `claude`, and
is the one file in this subtree where a `cd <path> && <command>` string is allowed,
because it is text for a human terminal rather than a Bash tool call. A feature's own queue state
directories (`incomplete/`, `inprogress/`, `complete/`, `failed/`, under
`features/<slug>/auto/`, `.../verify/` and `.../review/`) are not created here — git
doesn't track empty directories, and the runners make them on first use.

Sync rather than a one-time copy because the stubs are pointers *into this directory*.
Rename the subtree prefix or restructure the queue, and every hand-copied stub in every
repo silently goes stale. Re-running the script is the fix; it overwrites the six
generated stubs unconditionally, which is safe because none of them contain
repo-specific content — and never touches the eight repo-owned files, which is why a
`BACKLOG.md` entry or a filled `PROJECT_FACTS.md` survives every pull.

**4. Fill in `plans/PROJECT_FACTS.md`.** It ships as a list of prompts. It holds the
repo-specific facts that plans must pin — where generated types live, API route
templates, the test command, naming gotchas — so a plan author copies from one place
instead of rediscovering them per batch. This is `AGENT_PLANS.md` → "Pin the facts
executors would otherwise hunt for" applied to the repo as a whole. The README stubs
need no editing; they point at `RUNNER.md` for the execution model, which is why that
model is documented once rather than restated per repo.

You're ready: author plans per `AGENT_PLANS.md` into
`plans/features/<slug>/auto/incomplete/`, then run the batch.

## What stays in the consuming repo

Everything under `plans/` — `features/`, `interactive/`, the plan corpus and
its execution history, `PROJECT_FACTS.md` and `BACKLOG.md` — but not the generated
stubs (`plans/README.md`, `interactive/README.md`, `features/README.md`,
`features/TEMPLATE.md`, `.gitignore`, `ORCHESTRATOR_BRIEF.md`, `ORCHESTRATOR_SESSION_BRIEF.md`), which `sync-plans.sh` rewrites from `templates/`
and which a repo never edits; its own entries for those folders live in
`PROJECT_FACTS.md`. Only the shared
machinery and doctrine live here. There are two separate corpora: everything under the
consuming repo's `plans/` is that repo's own, and everything under `agentTooling/self/`
is the harness's own and ships with the subtree.

## Running

From the consuming repo's root:

```bash
./agentTooling/run-batch.sh      # build, verify, review — and the close on a clean round
./agentTooling/run-plans.sh      # build pass only
./agentTooling/run-verify.sh     # verify pass only
./agentTooling/run-review.sh     # review pass only: the round's verdict, and nothing after it
./agentTooling/feature-close.sh <slug>   # PR, capture, merge request — from the worktree
./agentTooling/run-batch.sh --self <slug>    # build + verify + review + close, on agentTooling itself
./agentTooling/run-verify.sh --up-to 05 <slug>   # only the level-verify plans numbered ≤ 05
```

`--self` goes first, before the optional slug. See `RUNNER.md` → "Self-hosted mode".

All three runners are resumable: an interrupted plan is left in `inprogress/` and picked
up on the next run. See `RUNNER.md` for the full execution model — state folders,
resume phases, what the progress and `.stream.jsonl` logs contain, and how to read a
failure.

## Updating

Pull the latest into a repo — as a feature of its own there, so the pull's cost has a
record (`LIFECYCLE.md` → "Propagate" has the whole recipe):

```bash
./agentTooling/feature-start.sh pull-agenttooling-pr<N> --method hand
<repo>/.worktrees/pull-agenttooling-pr<N>/agentTooling/update.sh
```

In a Claude Code cloud container the container is the worktree: run the start on the
session's assigned branch and then `<repo>/agentTooling/update.sh` itself. **First attach
`ssdesai/agentTooling` to the session** — the `add_repo` tool (claude-code-remote MCP),
read access. The container's git proxy serves only the repositories attached to the
session, so a session opened on the consuming repo alone fails the subtree fetch to
authenticate; `update.sh` then prints one `remedy` line naming the repo to attach, and
the rerun after attaching it pulls. A **child session** a parent created for the pull
cannot attach it by itself: the session's auto-mode permission check refuses the child's
`add_repo` call, even with the owner's OK relayed by the parent. It goes through only when
the owner types the OK in the child's own session, or has a permission rule for
`mcp__claude-code-remote__add_repo`; the parent says so to the owner before the round.
The parent can merge a consumer's propagation PR only if that repo is in its own GitHub
scope (`LIFECYCLE.md` → "Propagate").

`update.sh` runs `git subtree pull --squash` onto the feature's branch and then the
freshly pulled `sync-plans.sh`. It refuses `main`, a detached HEAD and any branch no
`feature-start.sh` wrote a manifest for: one at `plans/features/<branch>/README.md`
(the local layout, branch = slug), or else exactly one **tracked** manifest whose fence's
`branches[0]` is the branch (the cloud layout, `plans/features/pull-agenttooling-pr<N>/`
naming `claude/…`). Two such manifests on one branch are refused, naming both. The
`pull` line names the branch and the feature.

**Merge a propagation PR with a merge commit — never "Squash and merge".** The base a
`subtree pull --squash` merges from is the newest commit on the branch whose message
carries `git-subtree-dir: agentTooling` and a `git-subtree-split:` — the squash commit
each pull makes, the merge's second parent. A squash-merge drops that commit and keeps
its trailers only if the squash body happens to copy its message; one body that doesn't
leaves the base behind, and every pull after conflicts on files nobody edited
(mediaCore, vinylCatalogue and musicMap in the pr97 round, 2026-10-27). `update.sh`
prints a `chain` line before it pulls and repairs a `broken` chain itself, re-anchoring
the base at the upstream commit `agentTooling/` already matches. **One-time, for a repo
already broken:** the pull that first brings this check in runs the repo's older
`update.sh`, which has none, so that one pull may still conflict. Resolve it as below, and
every pull after it is checked and repaired by itself. `update.sh --check`
reports the chain without pulling (exit 1 on `broken` or `none`). When a pull does conflict, with
no local edits under `agentTooling/`, take upstream's whole tree — `git rm -r -q --
agentTooling`, `git read-tree --prefix=agentTooling/ -u MERGE_HEAD`, `git commit` —
committing the merge that is in progress, never a fresh commit after `git merge --abort`
(`LIFECYCLE.md` → "Propagate"). A per-file `git checkout --theirs` fails on a file
upstream deleted.

**Always run `sync-plans.sh` after a pull.** The pull updates this directory; it does
not touch the generated stubs in `plans/`, which point back here. Skipping it leaves
them pointing at whatever the layout used to be — and a stale pointer fails silently,
since nothing validates that a README's paths still resolve.

**Feature worktrees live inside the checkout**, at `.worktrees/<slug>` (`LIFECYCLE.md`),
kept out of git by an entry `feature-start.sh` appends to `.git/info/exclude` — nothing
to commit, and nothing a pull can conflict with. Anything that walks the checkout will
see them, though: scope a linter or test runner to the repo's own directories rather than
to `.`, and know that `git clean -fdx` skips a live worktree as a nested repository while
`git clean -ffdx` — two `-f`s — deletes it. A feature started before this layout keeps
its sibling `<repo>-<slug>`.

`sync-plans.sh` ends with a report on the repo-owned files. `sync-plans.sh --check` gives the same report without writing. A `DRIFT` line names a script whose `template-version` is behind the template's and points at the hand-merge sections below.

**Run `sync-plans.sh --check` before the sync, and read any `EDITED` line.** The
generated stubs are overwritten on every sync; `EDITED` means one holds lines no template
version ever had — a hand edit — and prints them. Move them into `plans/PROJECT_FACTS.md`
→ "This repo's `plans/` contents" before syncing. A sync that overwrites one anyway says
`OVERWROTE`, prints the same lines, and ends `needs attention`; `git diff` still has them
if they were committed. A plain `STALE` line is an older template's unedited copy, and the
sync loses nothing.

Push a fix made in a consuming repo back upstream, then pull it straight back:

```bash
git subtree push --prefix=agentTooling https://github.com/ssdesai/agentTooling.git main
git subtree pull --prefix=agentTooling https://github.com/ssdesai/agentTooling.git main --squash
```

**The pull after a push is not redundant.** `subtree push` sends commits upstream but
writes nothing locally, so the repo's recorded split — the `git-subtree-split:` trailer
naming the upstream commit this directory last matched — stays where it was before the
push. The pull records the new one. It changes no files, since the content is already
what you just pushed.

Skip it and the *next* push fails, because subtree rebuilds the branch it pushes from
the recorded split. From a stale one, that branch omits everything upstream gained since
— so the tip it offers is behind the remote and git rejects it:

```
error: failed to push some refs
hint: Updates were rejected because a pushed branch tip is behind its remote counterpart.
```

The hint is misleading here: `git pull` is not the fix, and neither is force-pushing —
the content is already in sync, only the pointer is stale. Run the `subtree pull` above
to record the current split, then push again.

A squash merge is the usual way this pointer gets left behind. It preserves the trailers
from the commits it flattens, so pulls keep working, but the split it records is whatever
the branch last pulled — not what a `subtree push` from that branch sent upstream
afterward.

Use `--squash` consistently. Mixing squashed and unsquashed pulls on the same
prefix produces conflicts that are tedious to unpick.

**All three subtree commands require a clean working tree** and abort with
`fatal: working tree has modifications. Cannot add.` otherwise — including for changes
in files that have nothing to do with this prefix. Commit or stash first. A tracked
`.DS_Store` is a common culprit on macOS.

**Renaming the prefix** is not a `git mv`: subtree records the directory in a
`git-subtree-dir:` trailer on its commits, and a moved directory leaves that trailer
pointing at the old path, so the next pull can't find its baseline. Remove the
directory, commit, then `subtree add` at the new prefix.

### Adopting feature-branch PRs

A repo whose `plans/pr.sh` still cuts a `review/<slug>` branch of its own opens the PR
from the wrong head: the whole feature already ran on its own branch, in the worktree
`feature-start.sh` made (`LIFECYCLE.md`). `sync-plans.sh` cannot fix it — `pr.sh` is
repo-owned and never overwritten — so hand-merge these two edits from
`templates/plans/pr.sh`:

1. Delete the branch step. The head is `git rev-parse --abbrev-ref HEAD`, whatever it
   is; nothing here creates a branch, and `BRANCH_PREFIX` and `REVIEW_BRANCH` go with it.
2. Read the base as `BASE_BRANCH="${FEATURE_BASE:-${BASE_BRANCH:-$FALLBACK_BASE}}"` and
   refuse when the current branch *is* that base, since there is then no feature branch
   to open a PR from — `feature-close.sh` exports `FEATURE_BASE` from the manifest's
   `base`, so a stacked feature targets the one beneath it and the forge retargets that
   PR when it merges.

`sync-plans.sh --check` reports the un-merged copy as `DRIFT plans/pr.sh (template-version 0 < 3; …)`; after merging these and the edit in the next section, add the line `# template-version: 3` directly after the script's `set -…` line so the check goes quiet.

### Adopting capture on the branch

`feature-capture.sh` runs right after `plans/pr.sh` on a clean round, so the cost records
are a second commit on the feature branch and there is nothing to run after the merge
(`LIFECYCLE.md` → steps 5 and 6). Version 3 is where that landed, with `run-review.sh`
calling both; the section below moves them to `feature-close.sh`, which is what calls
them now. A `plans/pr.sh` at template-version 2 keeps working unchanged — it still commits
the pass's work, pushes and opens the PR, and the capture commits after it. Version 3 adds
one opt-in, which is the only hand-merge:

1. Above the repo-specific section, `AUTO_MERGE="${PR_AUTO_MERGE:-0}"`.
2. In it, `AUTO_MERGE_ON`, `AUTO_MERGE_ARGS=(--auto --merge --delete-branch)` (a merge commit, never a squash — the prune and the post-merge capture test ancestry) and the
   `auto_merge` function from `templates/plans/pr.sh`, called after the "already open"
   line and after the PR is created. `PR_AUTO_MERGE=1` then asks the forge to merge once
   the PR's requirements pass; unset, nothing changes. Turn it on only where the base
   requires a status check — otherwise the forge may merge before the capture's commit is
   pushed.

`sync-plans.sh --check` reports a version-2 copy as `DRIFT plans/pr.sh (template-version 2 < 3; …)`; after merging, change its `# template-version:` line to `3`. A feature that merged before this pull and was never closed is captured from the primary with `feature-capture.sh`, where it writes locally and commits nothing.

### Adopting rounds and the close

`run-review.sh` no longer opens the PR or captures: it records the round's verdict — the
first line of `plans/review-report.md`, `Verdict: clean` or `Verdict: escalated` — commits
its pass as `<slug>: review round N` and its stamps as `<slug>: review stamps`, and stops. `feature-close.sh` does the rest, in an
order that matters (`LIFECYCLE.md` → step 6), and refuses any tree a clean review has not
judged. Nothing in a consuming repo has to change for that; the one hand-merge is
`plans/pr.sh`, from version 3 to **4**:

1. Above the repo-specific section, accept the second entry point:
   `MERGE_REQUEST=0` and `if [[ "${1:-}" == "--merge-request" ]]; then MERGE_REQUEST=1; shift; fi`
   before `SLUG=`.
2. In it, delete both `auto_merge` calls from the open path (after the "already open" line
   and after the PR is created) and add, right after `current_branch` is resolved,
   `if (( MERGE_REQUEST )); then auto_merge; exit 0; fi`. Give `auto_merge`'s off-branch a
   line saying no merge was requested, since it is now the only caller's whole output.

`PR_AUTO_MERGE=1` then means "merge once the PR's requirements pass", asked for by the
close *after* the cost commit is pushed — which is why the flag no longer needs a required
status check to be safe. It is never asked for a PR that waits for the owner — a
`[deviations]` PR — whatever version of `pr.sh` the repo carries (`LIFECYCLE.md` → "6.
Close", item 4); the hold is `feature-close.sh`'s, and a seeded `pr.sh` needs no edit for it. A copy left at 3 keeps working: the close says once that it found
no `--merge-request` entry point and skips the request, and `sync-plans.sh --check`
reports the drift as `DRIFT plans/pr.sh (template-version 3 < 4; …)`.

### Adopting the forge adapter

`plans/pr.sh` at 4 opens the PR with `gh pr view` / `gh pr create` after probing `gh auth
status`, and where that probe fails it prints `skip` and exits 0 before any push — so the
close stamps `pr_opened rc=0` with no url, a success on the record for a PR that was never
opened. In a Claude Code cloud container it always fails: the proxy's placeholder token
fails `auth status`, and `gh pr` is GraphQL, which the proxy refuses. Version **5** hands
the GitHub part to `agentTooling/forge.sh`, which uses `gh api` REST only and works in
both places. `pr.sh` is repo-owned and never overwritten, so a customised copy takes these
edits by hand from `templates/plans/pr.sh` (a copy nobody customised can simply be
replaced by the template):

1. Delete the `"$FORGE_CLI" auth status` block. Keep the `command -v "$FORGE_CLI"` skip —
   a repo with no forge CLI at all still skips with exit 0 — but nothing else may skip:
   a forge that is there and refuses is a non-zero exit.
2. In the repo-specific section add `FORGE_SCRIPT_FALLBACKS=(./agentTooling/forge.sh
   ./forge.sh)` and the `forge_script` function, and, after the base-branch refusal and
   before the commit, resolve `FORGE="$(forge_script)"`, failing with exit 1 when it is
   empty or not executable. `feature-close.sh` exports `FORGE_SCRIPT` beside
   `FEATURE_BASE`; the fallbacks are for running `pr.sh` by hand from the repo root.
3. Replace `gh pr view` with `"$FORGE" pr-find "$current_branch"` — a failure exits 1
   rather than reading as "nothing open" — and `gh pr create` with `"$FORGE" pr-open
   "$current_branch" "$BASE_BRANCH" "$SLUG" <body-file>`, writing the no-report fallback
   body to a temporary file, since `pr-open` reads the body from one. Print the url it
   returns, as before.

At 5 the `--merge-request` entry point was unchanged (`gh pr merge --auto`). **A repo on
another forge** keeps its own code in place of step 3 and never calls `forge.sh`; it
needs only step 1, so that a refusal is a failure rather than a skip, and the version
line. A copy left at 4 keeps working exactly as it did locally — the close only exports
a variable it never reads — and `sync-plans.sh --check` reports
`DRIFT plans/pr.sh (template-version 4 < 7; …)`; after merging, change its
`# template-version:` line to `7` once the steps below — and in "Adopting pr.sh version
7" — are in too.

**Version 6 sends the merge request through the adapter as well**
(`self/features/execution-profiles`). At 5 `auto_merge` ran `gh pr merge <branch> --auto
--merge --delete-branch` itself, which is GraphQL: under `PR_AUTO_MERGE=1` in a cloud
container the proxy refused it and the merge was left to a human. `forge.sh auto-merge
<pr-url>` asks the way each place allows — `gh pr merge <url> --auto --merge
--delete-branch` on a laptop, the proxy's `PUT /repos/{o}/{r}/pulls/{n}/ccr/auto_merge`
with `merge_method=merge` in a container (`env-profile.sh` decides which). The hand-merge
from 5:

4. In `auto_merge`, after the `AUTO_MERGE_ON` test, resolve the adapter with
   `forge_script` (warn and return 0 when there is none), find the open PR with
   `pr_url="$("$forge" pr-find "$current_branch")"` (warn and return 0 when that fails or
   prints nothing), and replace the `"$FORGE_CLI" pr merge …` call with
   `"$forge" auto-merge "$pr_url"`, keeping the merge/warn lines. Delete
   `AUTO_MERGE_ARGS` — the flags, a merge commit and never a squash, now live in
   `forge.sh`.

Everything else is unchanged and the step stays advisory: a refusal is a warning and the
PR waits for a human. A repo on another forge keeps its own merge call and needs only the
version line. A copy left at 5 opens PRs exactly as before and keeps its old merge call;
`sync-plans.sh --check` reports `DRIFT plans/pr.sh (template-version 5 < 7; …)`, and after
merging this and the next section its `# template-version:` line reads `7`.

`plans/open-session.sh` moved to **4** in the same feature: under the cloud profile it
prints that the session is already in the feature's checkout and exits 0 without opening
anything — in a container the session that ran the start is already there. A customised
copy takes the `CLOUD_PROFILE` block right after `WORKTREE=` from
`templates/plans/open-session.sh` (it reads `AGENTTOOLING_PROFILE`, which the start
exports) and its version line `4`; `--check` reports `DRIFT … (template-version 3 < 4; …)`
until it does.

### Adopting pr.sh version 7

`self/features/pr-body-refresh/`. A feature is a sequence of rounds and every round's
clean close runs `plans/pr.sh <slug> <body-file>` with that round's review report as the
body — but at 6 the open path, finding the PR a previous round opened, printed
`already open: <url>` and exited 0 without ever reading the body file. So round 1 set the
body and every later close left it describing a tree two rounds old (agentTooling PRs 92
and 94). `pr.sh` predates rounds: "already open" was a re-run safety check, never a
second-round path. Version **7** refreshes the body on every re-close through a new
adapter verb, `forge.sh pr-edit <pr-url> <body-file>` (`PATCH /repos/{o}/{r}/pulls/{n}`,
`gh api` REST in both profiles). The next `update.sh` pull seeds nothing — `pr.sh` is
repo-owned — and `sync-plans.sh --check` reports `DRIFT plans/pr.sh (template-version 6 <
7; …)`. A copy nobody customised can be replaced by the template; a customised one takes
this edit by hand from `templates/plans/pr.sh`:

1. Move the `body_file` block (the report, or the fallback written to a temporary file)
   up, from after the "already open" test to just before it, and replace that test's body
   with: `"$FORGE" pr-edit "$existing" "$body_file" >/dev/null` — when it is refused,
   `echo "  pr      already open, body NOT refreshed: $existing"`, a `fail` line and
   `exit 1` — then `echo "  pr      already open, body refreshed: $existing"` and
   `exit 0`. Update the contract comment's `exit 0` line to say an already-open PR has its
   body refreshed, and its `stdout` line to say the url goes on a line beginning `  pr `.

**The close now reads the PR url only from lines beginning `  pr `** — every template
version prints it there — because `pr.sh` runs `git push … 2>&1` and a refused push names
the remote's url, which in a cloud container is an http proxy url. A customised `pr.sh`
that prints its url anywhere else keeps working but stamps `pr_opened` with no url; move
it onto a `  pr ` line. A refused refresh is a failure, not a skip: the close stamps
`pr_opened` with that rc and the url from the `  pr ` line, and warns that the PR is open
with a stale body rather than telling anyone to open it by hand. **A repo on another forge** makes the same change with its own CLI's call
for editing a PR's description, and the version line. A copy left
at 6 keeps working exactly as before, stale bodies included; after merging, its
`# template-version:` line reads `7`.

### Adopting pr.sh version 8

`self/features/brief-conformance-checks/`. Version **8** composes the PR body and marks the
title through `conformance.py` (`agentTooling/conformance.py`, which `feature-close.sh`
exports as `CONFORMANCE_SCRIPT`, with the conformance check's report as
`CONFORMANCE_REPORT` when the feature has an owner brief): `## Acceptance` first, then the
`## Needs your decision` section `conformance.py` composes, then `## Deviations from the
brief` as notes; a decisions section that is not `None` — an open audit finding, a ruling,
a deviation the reviewer classed `[decide]` or left untagged, or a report with no deviations
section, which holds beside an acceptance table or when `CONFORMANCE_REPORT` is set, i.e.
the feature has an owner brief, passed to `conformance.py deviations` as
`--owner-brief-present` — titling the PR
`[deviations] <slug>`. What stands in that section
changed with `self/features/owner-decisions-section/` and the script did not: a seeded
version-8 copy needs no edit and the version is not bumped. The title is passed on `pr-edit` too
so a re-close sets or clears the mark. **A copy left at 7 keeps working exactly as before**:
it ignores both variables, the body is the review's report and the title the slug, which is
the rollout (`LIFECYCLE.md` → "The owner's brief and the conformance check"); `--check`
reports `DRIFT plans/pr.sh (template-version 7 < 8; …)`. A customised copy takes the
`PR_TITLE` / `title_args` block from `templates/plans/pr.sh` — it runs just before the
"already open" test — passes `${title_args[@]+"${title_args[@]}"}` after the body file on
`pr-edit` and `"$PR_TITLE"` in place of `"$SLUG"` on `pr-open`, and bumps its version line
to `8`. `forge.sh pr-edit` takes the optional title and, without one, is unchanged.

### Adopting pr.sh version 9

`self/features/pr-sh-v9/`. Version **9** changes no behaviour a consumer relies on; it
closes two hazards and rewords what version 8's comments said marks a PR. `--check`
reports `DRIFT plans/pr.sh (template-version 8 < 9; …)`. **A copy older than 8 adopts 8
first** (above): the `-I` below is on the calls version 8 added. A copy nobody customised
can be replaced by the template; a customised one takes, from `templates/plans/pr.sh`:

1. **`-I` on the helper.** The constant `CONFORMANCE_PYTHON=(python3 -I -B)`, and both
   `python3 -B "$CONFORMANCE_SCRIPT" …` calls (`pr-body`, `deviations`) become
   `"${CONFORMANCE_PYTHON[@]}" "$CONFORMANCE_SCRIPT" …`. Without `-I`, a `re.py` committed
   beside `conformance.py` replaces the standard library's and can empty the PR body or
   unmark the title (the close's own hold already runs isolated and is not affected).
2. **The push's refspec written out.** The constant `PUSH_HEADS_PREFIX="refs/heads/"`, and
   `git push -q -u origin "$current_branch"` becomes `git push -q -u origin
   "$PUSH_HEADS_PREFIX$current_branch:$PUSH_HEADS_PREFIX$current_branch"`. A bare name
   beginning `+` — `git check-ref-format --branch` accepts `+main` — is the force push of
   the branch after it; written out, it pushes itself. Upstream tracking is set as before.
3. **The wording.** The `mark` line now reads `the PR's Needs your decision section is not
   None — …`, and the `CONFORMANCE_SCRIPT` contract paragraph, the comment above the
   `PR_TITLE` block and the comments on `DEVIATIONS_NONE_WORD` and `OWNER_BRIEF_FLAG` name
   that section, which `conformance.py` composes, as what marks the title. The header says
   any edit, comments included, is a bump.

Then the version line reads `9`. A copy left at 8 keeps working exactly as before.

### Adopting levels and tiered gates

A repo whose `plans/gate.sh` predates level sentinels needs these once. `sync-plans.sh`
cannot do it: the gate is repo-owned and never overwritten, and a gate that ignores the
level contract fails silently — sentinels still run, but every level reads as unlabelled
and a skipped check reads as a pass.

1. `sync-plans.sh` as always.
2. Hand-merge the gate edits from `templates/plans/gate.sh` into `plans/gate.sh`: accept
   `$1` as a level label, copy the report to `gate-report.<label>.txt`, add `record_skip`
   and the SKIPPED verdict, honour `GATE_DEFERRED` in `_record`, and turn
   `GATE_EXPECTED_RED` into test-runner ignore flags.
3. Nothing to do for the gitignore — `sync-plans.sh` writes `plans/.gitignore`, whose
   `gate-report*.txt` already covers the per-level reports; a root-level
   `plans/gate-report.txt` from an earlier install is harmless and can go.
4. Author the next feature in the shape `AGENT_PLANS.md` → "Levels" describes, giving each
   sentinel its `expected-red:` / `defer:` lines.

`sync-plans.sh --check` reports the un-merged copy as `DRIFT plans/gate.sh (template-version 0 < 2; …)`; after merging, add the line `# template-version: 2` directly after the script's `set -…` line so the check goes quiet.

### Adopting the environment adapters and the resumable gate

`self/features/execution-profiles` (`self/DESIGN-2026-10-05-cloud-execution.md` §7, §8)
makes a repo's gate pass in a Claude Code cloud container by fixing the environment rather
than excusing the checks, and makes a gate killed with its container cheap to re-run.
Three parts, the first automatic:

1. **`sync-plans.sh`** seeds `plans/environment.sh` (sourced, not executable) and
   `plans/cloud-setup.sh`, and wires the `SessionStart` entry for `session-start.sh`,
   which runs the latter in the cloud, into `.claude/settings.json` — commit all three. Until then `--check` reports the two files
   `missing`, exactly as it does a deleted `BACKLOG.md`. Both are no-ops as seeded: fill
   in `environment.sh` with this repo's facts (the DB connection, `PLAYWRIGHT_BROWSERS_PATH`
   and `PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1` in the cloud) and `cloud-setup.sh` with what a
   fresh container must start (Postgres, a role) — or do the latter in the cloud
   environment's own setup script instead (`templates/README.md` says when). A repo-owned
   script that told a cloud user to `brew services start` reads `environment.sh` instead.
2. **`plans/gate.sh` from 2 to 3**, by hand from `templates/plans/gate.sh` (a copy nobody
   customised beyond its REPO-SPECIFIC sections can take the template's fixed parts
   wholesale):
   - after `cd "$REPO_DIR"`, source `plans/environment.sh` when present
     (`ENVIRONMENT_FILE`);
   - add the resume constants (`GATE_RESUME` … `GATE_STATE_DIR`, including
     `GATE_FEATURES_DIR="plans/features"` in `GATE_TREE_EXCLUDES`, which keeps the runners'
     records out of the tree sha so a runner-started gate resumes) beside `REPORT`, the
     functions `gate_tree_sha`, `gate_state_init`, `gate_state_file`,
     `gate_state_reusable` and `_section` above `_record`, and the one call
     `gate_state_init` just above the REPO-SPECIFIC checks;
   - in `_record`, after the `GATE_DEFERRED` block: look the label's state file up, and
     when `gate_state_reusable` says so append its section (past the two header lines)
     to the report, count it, print `ok … (resumed …)` and return 0; otherwise run the
     check as before, append its section with `_section`, and write
     `rc=<rc>`/`cmd=<command line>`/the section to the state file through a `.tmp` and a
     `mv`.
   The runners and `feature-start.sh` set `GATE_RESUME=1` whatever the version, and a
   copy left at 2 ignores it and runs everything, as before. `plans/.gitignore` (generated)
   now ignores `/gate-state/`, so the records never dirty the tree. Keep every check
   going through `record`/`record_info` or it does not resume.
3. **`plans/worktree-setup.sh` from 1 to 2**: source `plans/environment.sh` when present
   (`ENVIRONMENT_FILE`, beside the script) before this repo's own steps, so an `npm
   install` there sees the browser path.

`sync-plans.sh --check` reports the un-merged copies as `DRIFT plans/gate.sh
(template-version 2 < 3; …)` and `DRIFT plans/worktree-setup.sh (template-version 1 < 2;
…)`; after merging, change each `# template-version:` line to match.

### Adopting gate.sh version 4

`self/features/gate-readable-failures`. Two defects of a seeded gate at version 3: a
failing section kept only its last `OUTPUT_TAIL_LINES` lines, so a suite that printed its
failures and then forty more lines left a report naming none of them; and a gate stopped
partway left its running check, that check's children and whatever they held behind, so
the next run could report failures that were only the stopped run's leftovers.
`plans/gate.sh` **from 3 to 4**, by hand from `templates/plans/gate.sh` (a copy nobody
customised beyond its REPO-SPECIFIC sections can take the template's fixed parts
wholesale):

- beside the resume constants, add `FAILURE_MARKERS`, `FAILURE_LINES_MAX`,
  `FAILURE_MARKERS_SHOWN_SEPARATOR` and the interruption constants and state
  (`GATE_INTERRUPT_SIGNALS` … `GATE_VERDICT_WRITTEN`). **Set `FAILURE_MARKERS` to what
  this repo's own runners print on a failing test** — fixed strings, matched anywhere in
  a line: `("FAILED" "ERROR")` for pytest, say. `("FAIL")` is only the default;
- after `cd "$REPO_DIR"`, add `gate_report_header`, `gate_stop_group`,
  `gate_orphan_guard`, `gate_end_guard`, `gate_stop_check`, `gate_interrupted`,
  the three counters (`any_failed`, `check_count`, `skip_count`, moved up from below the
  report header) and the loop that traps `GATE_INTERRUPT_SIGNALS`; where the report was
  started with `: > "$REPORT"` and four `echo`s, write `gate_report_header > "$REPORT"` and
  set `GATE_REPORT_STARTED=1`;
- above that line, add the third REPO-SPECIFIC block, **the reset**, and fill it in: what
  this repo's checks leave outside themselves — a test database, a server on a port,
  fixture or lock files — put back to pristine at the start of every gate. The block's
  comment says what belongs there and what does not. This is the half no template can
  write, and the one that covers a run killed too hard for any trap to fire;
- `gate_tree_sha` takes its temporary directory as an argument and no longer makes or
  removes it; `gate_state_init` checks for git, makes the directory into `GATE_INDEX_TMP`,
  removes it after the call, and sweeps `*.tmp` records out of the tree's state directory;
- replace `_section` with the template's `_failure_lines`, `_section` and `gate_run_check`;
  in `_record`, the line `out="$("$@" 2>&1)"` becomes the template's
  `GATE_CHECK_LABEL` … `gate_run_check "$@"` … lines, and the state file is written
  through `GATE_STATE_TMP`;
- set `GATE_VERDICT_WRITTEN=1` just before the final `# VERDICT` is appended, and change
  the `# template-version:` line to `4`.

What changes in the report: a **failing** section gains, between `exit: <n>` and its tail,
a line `failure lines: <N> output line(s) above the last 40 hold '<marker>', in output
order`, those lines (at most `FAILURE_LINES_MAX`, then `... <K> more failure line(s) left
out`), and `last 40 lines of output:` — only when such a line exists above the tail, so a
short failing output and every passing section are byte-for-byte what they were. An
**interrupted** run's report ends `# VERDICT` / `INTERRUPTED by SIG<name> — …`, with a
`## <label>` section saying `INTERRUPTED: …` for the check that was running, and the gate
dies of the signal it was sent — so the runners and `feature-start.sh`, which read the
line under `# VERDICT` and the exit status, stop exactly as they do for an unusable
environment (their message says "unusable environment (exit 130)" or `143`). A copy left
at 3 keeps working as it did. Checks now run as a background job in a process group of
their own, with the gate's stdin and default signal dispositions, and a small guard
beside each one stops it if the gate itself is killed with SIGKILL; a check that reads from
the terminal, which used to wait for typing, is stopped by the terminal instead — give
such a check its input from a file.

`sync-plans.sh --check` reports the un-merged copy as `DRIFT plans/gate.sh
(template-version 3 < 4; …)`.

### Adopting cloud-setup.sh version 2

A **header-only** bump (`self/features/cloud-pull-fixes/`): PR 85 reworded
`templates/plans/cloud-setup.sh`'s header — it is run by `agentTooling/session-start.sh`
after the orientation, not wired as the `SessionStart` hook itself — without bumping it,
so every seeded copy read `in-sync`. `sync-plans.sh --check` now reports
`DRIFT plans/cloud-setup.sh (template-version 1 < 2; …)` in every repo still at 1. The
hand-merge touches no code: replace the header comment above `REPO_DIR=` with the
template's, keeping anything this repo wrote below `REPO-SPECIFIC`, and change the
`# template-version:` line to `2`. A copy that already carries the new header (a repo that
merged it by hand after PR 85) changes the version line alone.

From this version on, **every** template edit is a bump — comments too: the hash in
`templates/plans/TEMPLATE_VERSIONS` covers the whole file but its version line, and
`self/tests/template-versions.sh` refuses an edit that left the stamp behind.

### Adopting cloud-setup.sh version 3

`self/features/hand-start-friction/`. A repo whose `plans/cloud-setup.sh` starts a slow
step in the background (a venv, an `npm install`) raced the first `feature-start.sh` of
the session: the base gate ran with the install unfinished and refused, and the start's
setup hook fought the setup for the same `.venv`. Version 3 adds two things above
`REPO-SPECIFIC`: `setup_in_background <command>`, which detaches a step at most once at a
time and records its pid, exit code and log in the clone's own git dir; and
`plans/cloud-setup.sh --wait`, which blocks until that step is done and exits non-zero
when it failed. `feature-start.sh` runs `--wait` in the cloud before its hook and its gate
whenever the copy carries the flag. The hand-merge: take the template's header and
everything from `REPO_DIR=` down to `REPO-SPECIFIC`, then route each backgrounded step of
this repo's own through `setup_in_background` (a function holding the whole sequence, as
the template's commented example does) rather than a bare `&` or `nohup`, and change the
`# template-version:` line to `3`. A repo that backgrounds nothing changes the same lines
and has nothing to route; `--wait` then returns at once. Until merged, the start prints
one line saying it cannot wait for the copy, and goes on as before.

### Adopting the repo-owned plans/ contents

`self/features/generated-readme-repo-owned/`. The generated `plans/README.md`,
`interactive/README.md` and `features/README.md` now say in their headers that they are
overwritten on every pull and that a repo's own entries for their folders belong in
`PROJECT_FACTS.md` → "This repo's `plans/` contents". The headers arrive with the sync;
the section does not, since `PROJECT_FACTS.md` is seeded once and never touched again
(and carries no `template-version`, so nothing reports it missing). Once per repo, by hand:

1. **Before the sync**, run `sync-plans.sh --check`. Each `EDITED` line is a generated
   stub holding lines no template version had, printed beneath it; a sync already run
   says `OVERWROTE` with the same lines, and `git diff plans/` still has them.
2. Append the template's last section — from `## This repo's \`plans/\` contents` to the
   end of `agentTooling/templates/plans/PROJECT_FACTS.md` — to `plans/PROJECT_FACTS.md`,
   and replace its prompts with those lines, plus any entry an earlier sync already lost
   (humanNetworkMap: the `taxonomy-migration/` entry the PR-90 pull moved to its root
   README).
3. Run `sync-plans.sh`, and commit the stubs and `PROJECT_FACTS.md` together.

### Adopting the README-index check

`self/features/readme-index-check/`. Nothing changes on a pull: the seeded `plans/gate.sh`
is repo-owned and the template does not call the checker, so no consumer's gate turns red.
Adoption is opt-in, by hand, once. (The template is unchanged because a commented gate
example there would need a `template-version` bump, and every consumer's
`sync-plans.sh --check` would then report drift for a no-op.)

1. Create `plans/readme-index-ignore` with starter lines like these, and list the file in
   `plans/PROJECT_FACTS.md` → "This repo's `plans/` contents" (its folder's README is
   generated):

   ```
   # The vendored subtree is checked by agentTooling's own gate, upstream.
   agentTooling/
   # A feature directory is its manifest and plan queues, not a folder index.
   plans/features/*/
   ```

2. In `plans/gate.sh`'s REPO-SPECIFIC checks block, add:

   ```bash
   record "readme index" python3 -B "$REPO_DIR/agentTooling/check-readme-index.py" --root "$REPO_DIR" --ignore "$REPO_DIR/plans/readme-index-ignore" --report-only
   ```

   Report-only lists every missing entry in `gate-report.txt` and never fails the gate.
3. Add the README lines it lists (an ignore entry only for a genuine record or fixture
   directory, with its reason), then drop `--report-only`: the check is blocking from then on.

The `plans/` stubs are generated and never edited; the check reads each together with the
repo-owned file its header names (`PROJECT_FACTS.md`), which is where the repo's own
entries for those folders already belong.

Two limits: it reads `git ls-files`, so a new file is checked once it is staged; and it
checks that an entry exists, not that it is true.

**The companion test, per repo, not shipped here.** The field lists README Rule 1
requires (`CONVENTIONS.md` → "Required README content") are where an entry most often
goes untrue, and no repo-agnostic checker can read a schema. Each repo can hold its own
with a test in its own gate that, for every Rule 1 entry, compares the README's field list
with the fields of the type or schema it describes, failing when either side changes
alone. musicMap's `types.conformance.ts` is the model: it ties each README Rule 1 field
list to the TypeScript type it describes, so the repo's typecheck fails on drift. A Python
repo writes the same as a test comparing the list with the model's fields.
