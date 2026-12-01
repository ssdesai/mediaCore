# Lifecycle

The steps a feature runs through, from an instruction to a costed merge, and the
script or doc that governs each. This file says *when* to run *what*. It does not
restate the constraints the scripts already refuse on — a rule written in two places
drifts in one of them.

Everything derives from the slug. For a feature with slug `S` in a repo whose primary
checkout is `R`:

    slug      ^[a-z0-9]+(-[a-z0-9]+)*$     kebab-case, no slash, no owner prefix
    branch    S
    worktree  R/.worktrees/S               inside the primary checkout, kept out of git

That is the **local** layout. **Which one applies is decided for you, never chosen**: the
same command, `./agentTooling/feature-start.sh <slug>`, asks `env-profile.sh` (which asks
the one detector, `hooks/env_profile.py`, the hook's too) and prints a
`profile` line saying which it took. There are no separate cloud commands.

| | local | Claude Code cloud container (`CLAUDE_CODE_REMOTE=true`) |
|---|---|---|
| start from | the primary checkout, on `main` | the container's checkout, on the session's assigned `claude/…` branch |
| the feature's branch | `S`, created by the start | the assigned branch — no other branch is created or pushed |
| the feature's checkout | `R/.worktrees/S` | the container itself; no worktree |
| features per checkout | any number, one worktree each | one; a second feature is a second session |
| the PR | from `S` | from the assigned branch |

So a cloud session told to develop only on its assigned branch and push no other is
**already** running the standard flow: it runs the start where it stands, and the start
refuses rather than make a second branch. It does not check out `main` or make `S`.

The branch is written once, by `feature-start.sh`, into the manifest's `branches` — and
every later script reads it from there (`branches[0]`, `manifest_branch` in
`plan-runner-roots.sh`), never from the slug. Locally the two are the same, `S`; in a
Claude Code cloud container the feature runs on the session's assigned `claude/…` branch,
the only one it may push (`self/DESIGN-2026-10-05-cloud-execution.md` §2). Where the steps
below say "the branch", that is `branches[0]`, which is `S` for a local feature.

Locally, the primary checkout stays on `main`, and nothing is built in it: features are started
there, and a coordinator launched there may reach the worktree (rule 1 says how such a
session is claimed). The worktree sits inside `R` precisely so that a session launched in
`R` reaches it with no access outside its own folder. `feature-start.sh` keeps
`.worktrees/` out of git by appending `/.worktrees/` once to the common git dir's
`info/exclude`, which no repo tracks — so the primary's `git status` stays clean, and
nothing needs committing in a consuming repo. A feature started before this layout keeps
its sibling worktree `R-S`; the cost capture keeps `R-S` claimable for good, so a
`--recapture` of such a feature finds every session it found before.

## 1. Route

Decide the method first, from the size of the diff the spec implies: under roughly a
thousand lines, **direct** — one opus implementer, `AGENT_DIRECT.md`; above it,
**plans** — an architect and the runners, `AGENT_PLANS.md`; when the coordinator is
going to type it itself, **hand**. The measurements behind that threshold, and the
cases that override it either way, are in `AGENT_DIRECT.md` → "When it is the right
choice". The answer becomes `--method` in the next step and the manifest's `method`
field, which is what tells `analysis/report.py` whether `planning.json` holds planning
or the build.

The threshold is amended by an owner's rule (2026-10-30): **the coordinator's context is
for deciding and briefing; building, testing, debugging and drafting go to the cheapest
model that can do them, and the method is chosen by that, not by diff size.** So the
default is `--method direct` on Sonnet, with the session as coordinator; `--method hand`
only when the brief would be longer than the diff and the diff is under about fifty lines.
Sonnet does implementation, test writing, debugging and doc drafting from the rulings;
Haiku does mechanical edits that need no judgement (renames, field-list updates, applying a
review's "fix" lines); Opus is for the review pass the harness already runs and for
authoring plans when a feature genuinely needs the plans method. Every delegation names its
model explicitly. Debugging is always delegated: a failing test or gate goes to a delegate
with the failure output, and the coordinator never re-runs it to inspect it. The
coordinator's written output per feature is the manifest's opening paragraph, the rulings
in `NOTES.md`, the delegate briefs and the final report; consumer-side work stays in child
sessions, on Sonnet unless the brief says why not. `harness/EXPERIMENTS.md`'s "plans wins
above about a thousand lines" is a rule about Opus-versus-Opus cost and says nothing about
the coordinator's context.

## 2. Start

    ./agentTooling/feature-start.sh [--self] <slug> [--method direct|plans|hand] [--base <branch>] [--branch <name>] [--owner-brief <file>] [--open]

From the primary checkout, once per feature. **`--owner-brief <file>`** copies the owner's
request, written to that file before the start, byte for byte into the feature directory as
`OWNER_BRIEF.md`, and the `S: start` commit carries it; a path that is missing, not a regular
file, unreadable or whitespace-only is refused before anything is written — and so is a brief
with no valid `## Scope` section, which says which of its items this feature owns (the
refusal names the missing list, the item in no list or in two, or the id the brief does not
define). It is what every
review of the feature is judged against (step 5 → "The owner's brief and the conformance
check"). An orchestrated feature must supply it at start: `--orchestration <slug>` without
`--owner-brief` is refused before anything is written, naming the flag
(`self/features/orchestration-classifier-gaps/`). A feature started with no `--orchestration`
may still have the same file added later, before the review, as an ordinary commit on the
branch. It prunes the feature worktrees whose
branches have merged into `origin/main` — the whole of post-merge teardown, and nothing
is committed or pushed by it — creates branch `S` and worktree
`R/.worktrees/S`, runs `plans/worktree-setup.sh` and the repo's gate inside the new worktree, writes the
feature directory — the manifest with its fence filled, and a review-brief stub carrying
`@@TODO@@` (under `--method hand`, a brief complete for a hand build instead; step 3) —
and commits it as `S: start`. Under `--self` the setup hook is
`self/worktree-setup.sh`, which generates nothing: agentTooling's own permission policy,
`.claude/settings.json`, is tracked (generated by `hooks/wire-settings.py --self`, held to
it byte for byte by the gate — `hooks/README.md`), so the new worktree has it from its
checkout, as a fresh clone does.

**In a cloud container the start commit is pushed.** A container is reclaimed with whatever
it never pushed, so under the `cloud` profile the start pushes `branches[0]` to `origin`
right after `S: start` (`  push      <branch> -> origin`) — the same function the capture pushes
with, `plan-runner-roots.sh`'s `push_feature_branch`. Advisory: a failed push is one
`  warn` line and the start's exit status is what it was; the next checkpoint, or the close,
pushes the whole branch again. A repository with no `origin` prints nothing. Locally the
start pushes nothing and prints nothing new.

**Start before you edit.** A session asked to change something runs this first and then
edits inside the worktree; nothing is written in the primary to be moved across later.

**A primary behind `origin/main` is updated, not started from.** The script runs from the
primary's copy of this directory but branches from `origin/<base>`, so a stale primary
would have old code write into a new branch. When `main` lags `origin/main` the script
fast-forwards it, starts nothing, and exits 3 with the command to run again — the rerun
is the new code. A primary off `main`, diverged, or with a local change in the way is
refused untouched.

**A start that stops half-way is taken over by the next one.** Between its
`git worktree add -b` and its `S: start` commit a start holds a lock carrying its PID
(`feature-start.lock` in the worktree's own admin dir, `.git/worktrees/<name>/`). A hook
or gate refusal in that stretch — a flaky base gate is the common one — leaves the
worktree **for inspection** and leaves the lock, a `refused=` line appended saying why; an
interrupt leaves the lock as written. Re-running the same start **takes that half-start
over** — removes it and starts afresh from the current base — when the branch is still at
the commit it was created from, the worktree is clean, and the earlier start is provably
dead: its lock names a PID that no longer exists, or there is no lock (a half-start from
before the lock). A lock naming a live PID is a concurrent start of the same slug and is
refused, naming it; a dirty or moved one is somebody's work and is refused as before. The
prune reads the same lock, so any later start of any slug removes a clean half-start
whose lock is dead, while a live or missing lock keeps it — among branches cut from
`origin/main`; a half-start off a stacked `--base` is left to a re-run of its own slug. Inspect a refused start
before the next start runs, or commit or leave a file in it to keep it. Nobody deletes a
branch by hand: the prune and the takeover are the only places a ref goes.

**The session that runs it is a router, and a router is never pinned.** Its spend is
routing overhead, a category of its own: it opens several features and belongs to none of
them, so pinning it would bill one transcript to every feature it started. What goes into
the `S: start` commit instead — unless `--pin` (below) — is the **routing record**, written inside the feature
directory the commit already carries — `plans/features/S/routing.json` (`self/features/`
under `--self`) — derived from that session's own transcript by `analysis/routing.py`: the
link from router to feature, in git before the transcript can expire, and what
`report.py --all` reports the overhead from. A record of a link lives in the feature it
links, so a router that opens three features leaves three copies and no two features ever
write one path; the Routing table keeps the copy with the latest `captured_at`
(`analysis/README.md` → `routing.py`). Coordinate the feature from
a session launched **inside the worktree**, where rule 1 claims it by branch with no pin:
`--open` launches one through the repo-owned `plans/open-session.sh`. A router that builds
the feature itself instead is refused at the close until it is pinned (step 6), so a
session that will do the work should say so up front with `--pin`.

**In a Claude Code cloud container the container is the worktree**
(`self/DESIGN-2026-10-05-cloud-execution.md` §2, §3). The start asks `env-profile.sh`
where it is running — it prints one `profile` line naming `local` or `cloud` and what
decided it, and records it in the fence's `profile` — and under `cloud` it changes only
the layout: no `.worktrees/S`, the primary itself is the checkout, on the session's
assigned branch (`--branch <name>`, or the branch the session is on when that is not the
base — on the base or a detached HEAD with neither it refuses, naming the flag and the
conventional `--branch claude/<slug>` (`ORCHESTRATION.md` → "Cloud sessions"); a new `--branch` is cut off
`origin/<base>` by the start, never by an agent). Before writing anything it refuses a
second feature in the container (one branch, one feature), a branch carrying commits not
on `origin/<base>` (a squash-merged feature's branch too: the next feature is a new branch,
`ORCHESTRATION.md` → "Cloud sessions"), and a dirty tree; "the primary is on `main`" becomes "the checkout
contains `origin/<base>`", with the same fast-forward and exit 3 when it is strictly
behind. A refused cloud start leaves a lock in `.git/`; re-running it resumes at the setup
hook and deletes nothing, so a fix made by hand survives, and the `<slug>: start` commit
carries the feature directory only — whatever else is staged or modified stays as it was.
The tree must not change while the start's hook and gate run, resumed or not: the start
compares `git status --porcelain` before them with after (outside the feature directory
and the gate report) and refuses a difference, because the gate judged a tree that no
longer exists; commit those changes with a `<slug>:` subject or edit them back, then run it
again. So run the start in the background and wait for its exit notification before
touching the tree. Before the setup hook and the
gate, a consuming repo's cloud start waits for the setup `session-start.sh` began in the
background — `plans/cloud-setup.sh --wait`, template-version 3 — and says so in one line,
so a start run as the session's first command never gates a half-installed toolchain
(`self/features/hand-start-friction/`). The session that runs a cloud
start is the **coordinator**, not a router: no routing record, and the
window's `from` is its own first transcript instant (one warning, naming
`manifest.py set-window-from`, when its transcript cannot be read). That holds whether it
started on the feature's branch or had none and cut it with `--branch` from the base or a
detached HEAD: a container holds one feature, so its session routes to no other. The start
also **pins** that session in the manifest's `sessions` (through `manifest.py init
--session`), so the capture prices it with no hand step whatever branch its transcript
records: a cloud implementer whose every line carries `gitBranch: HEAD` matched no
`branches` entry, and its cost was lost once the container was archived
(`self/features/start-light-path`, item 1). It pins only a session whose transcript it
finds beginning in this checkout and that no orchestration record names
(`coordinator_check.py --pinnable`): a session coordinating from somewhere else gets the
advisory line instead and no pin, so one owner per session holds. "Beginning" is read from
every copy of the session merged, earliest first (`routing.load_session_lines`), and so is
`from`: a container that restarts brings its session back in `/home/user`, whose later
lines land in a second copy under that directory's project — listed before the
checkout's — with no branch, and judged by that copy alone the implementer looked like a
coordinator from elsewhere and went unpinned (`self/features/cloud-claim-moved-cwd`). The
capture prices a pinned session's every copy as one wherever it sits. Without a pin — no
session id, no transcript yet — the branch route still claims the lines that carry the
branch, its opening stretch included, since the capture matches a session by any line's
branch and selects it by its first instant (`self/features/cloud-branch-window-from`).
The prune runs as everywhere and finds nothing; `--open` runs
`open-session.sh`, which says the session is already in the checkout.

**The base gate takes a while, and says so.** The start runs the repo's gate before it
writes anything, and prints the gate's own lines as they come, each behind `gate` and the
time since the gate began (`+MM:SS`): a check's name when it starts (`run`) and its result
and duration when it ends (`ok … (Ns)`), then the total on the `all checks passed` line.
agentTooling's own gate (`./self/gate.sh`) runs its checks **4 at a time** and takes
**about 6 minutes** in a 4-core Claude Code cloud container; run one at a time
(`GATE_JOBS=1`) it took about 21 there, and 32 to 40 before `self/features/gate-speed/`
ran the hook tests through a forked driver (`self/features/parallel-gate/NOTES.md` has the
timings). Its lines still come in label order, so with several checks running a `run`
line names the earliest one not yet finished, and the checks after it may already be done.
No single check runs much past three minutes under that load: the longest are the
harness smoke test, `self/tests/feature-lifecycle.sh` and `self/tests/security-audit.sh`,
which the gate starts first. So a `run` line with no `ok` after it for five minutes is
worth a look. Allow a start 15 minutes before treating it as stuck, and then look at which
check its last `run` line names before stopping it. `GATE_JOBS=<n>` sets how many run at
once; 1 is the sequential gate. A consuming repo's gate prints whatever its `plans/gate.sh`
prints, shown the same way; the template gate runs its checks one at a time.

### A backlog-only change

A change to the repo's BACKLOG file and nothing else (`plans/BACKLOG.md`, or
`self/BACKLOG.md` for agentTooling) has a light path with no feature record:

    ./agentTooling/feature-start.sh <slug> --backlog [--branch claude/<slug>]
    # edit plans/BACKLOG.md, commit it on the branch
    ./agentTooling/feature-close.sh <slug> --backlog

The start cuts the branch exactly as an ordinary start does — the same slug pattern, the
same `--branch` rule in the cloud (a cloud session refuses `git checkout -b`, so this is how
it cuts one), the same cloud refusals, the same worktree locally — and writes nothing else:
no feature directory, manifest, review plan or routing record, no start commit, and no gate.
It refuses a slug that already has a feature record and every flag that would shape one
(`--method`, `--base`, `--pin`, `--session`, `--orchestration`, `--owner-brief`, `--open`).
The close refuses a dirty tree, an existing feature record for the slug, and any diff
against `origin/main` that touches another file or leaves the BACKLOG anything but a regular
file, naming the files and the ordinary start as the remedy; otherwise `pr.sh` pushes the
branch and opens the PR into `main` from inside the close, so it needs no own-branch push
approval in a cloud container. No review round, no capture, no merge request: a person reads
the PR. Anything more than the BACKLOG is an ordinary feature. Filing a clean round's
non-blocking findings on a feature's own branch is not this path: that is the
`<slug>: backlog` commit the ordinary close accepts (step 6).

**A restarted container is off its feature's branch.** When the platform reclaims an idle
session's container and a new message wakes it, the session comes back in a NEW container
cloned on `main`, while the feature's branch and its committed manifest are still on
origin. That session cannot switch to the branch: the cloud refusal still holds, and the
hook's reason says the container is off `<branch>` and names the remedy — a fresh session
launched on `<branch>`, or the human checking it out in this container — never "commit on
`main`" (`session-start.sh` prints the same on `main`; `self/features/cloud-off-branch-remedy/`).

**A cached clone comes up detached at its branch's tip.** A session created to continue a
feature's branch (`source_revision` and `outcome_branch` both the branch) can instead come
up with HEAD **detached exactly at `origin/<branch>`**, the local `<branch>` a stale
ancestor left by an earlier session's cached clone. A fresh session reproduces it, so the
remedy above does not cure it. This one the session fixes itself, because nothing moves:
`attach-branch.sh [--self] <branch>` checks that HEAD is detached, that a tracked manifest
names `<branch>` as `branches[0]`, that `origin/<branch>` IS HEAD's commit and that the
local ref is absent or an ancestor of HEAD, then points the branch at HEAD and checks it
out — the working tree does not change. Every other case it refuses untouched. `git
checkout -B` and its kin stay refused, and on a detached HEAD so does a plain checkout
that would land on the stale commit; the hook's reason and `session-start.sh` both name
the command (`self/features/detached-at-branch-tip-attach/`).

`--base` is for a feature stacked on one that has not merged; `--no-gate`, `--pin` (the
opt-in for the rare case where the starting session really is this feature's coordinator)
and `--session <id>` are for the cases that need them, and `--no-pin` is still accepted
and does nothing. The fence records the base gate as `gate: "green"`, or `"skipped"`
under `--no-gate` or with no gate script, so a feature started on an unverified base says
so; the start runs that gate with `GATE_RESUME=1`, so re-running a refused start on the
same tree re-runs only the checks that had not passed. **A pinned session is never also a router**: under `--pin` no routing
record is written — the pin is the link, and one owner per session is the rule — and
`report.py` skips any record already on disk whose session some manifest pins, so its
cost is never on both sides of the Routing table's fraction. Read the "Next" lines it prints:
they are steps 3 to 7 below with the paths filled in.

## 3. Brief

Two things before any delegate is spawned. **Replace the `@@TODO@@` stub** in
`review/incomplete/NN-review-opus.md` — the start's last lines name that file and the two
sections to write, and the orchestrator brief tells the implementer to do it before the
build, so `run-review.sh`'s refusal of an unfilled stub is never reached by surprise — with a real review brief, written from the spec
and never from a builder's report — `AGENT_PLANS.md` → "Review plans" says what it must
hold. Under `--method hand` there is no stub: the start writes a brief complete for a hand
build, whose spec is the manifest's opening paragraph, so for a hand build that paragraph
is the brief's half to write before the build, and the feature's own contracts are added
to the brief's list (`self/features/hand-start-friction/NOTES.md`). **Fill the manifest's prose**: the goal, the plan table, what was deliberately
excluded. `check-plans.sh [--self] <slug>` says whether the stub was replaced and the fence and plan files are well-formed, and `run-batch.sh` runs it before spending anything. The router may write both itself, from the primary checkout by the worktree's path: a write under the feature's `review/` or to its manifest `README.md` is **not building**, so the close's unpinned-builder check (step 6) does not count it. Then launch the coordinator session — inside the worktree, or in the primary checkout
under the pin step 2 wrote for it (rule 1) — and write the delegate's
brief per `ORCHESTRATION.md` → Rules, or `AGENT_DIRECT.md` → "The brief" for a direct
implementer.

## 4. Build

**Direct**: one opus implementer follows `AGENT_DIRECT.md` → "The procedure" —
acceptance tests first, `CHECKPOINT.md` and `NOTES.md` kept current as it goes, gate to
green, commit. **Plans**: the architect authors into `auto/`, `verify/` and `review/`
per `AGENT_PLANS.md`, then `./agentTooling/run-batch.sh <slug>` drains them
(`RUNNER.md`). `run-batch.sh` lints the corpus first (`check-plans.sh`) and stops on a failure. **Hand**: the coordinator builds it itself and writes `NOTES.md` as it
goes. Whichever it is, the work happens in the worktree. A delegate spawned by a
coordinator launched inside the worktree inherits its branch and is claimed with it; one
spawned from anywhere else — a coordinator in the primary checkout included — is pinned
in the manifest's `subagents` while its transcript still exists, with
`analysis/manifest.py [--self] S pin-subagent <agent-id>` (the id `capture_planning.py
--list-subagents --unclaimed` prints, or the Agent tool returned). The manifest is a cost
record, so the pin rides the capture's commit. **A delegate whose brief opens with
`feature: <repo>/S` needs no hand pin**: the capture writes that pin itself, through the
same command, and says so (`analysis/README.md` → "The brief header";
`self/features/delegate-cost-claims/`) — which is why every brief opens with that line
(`CONVENTIONS.md` → "Delegate briefs"), and why the hook sends back an `Agent` call whose
brief does not.

## Orchestrator and implementer sessions

On the cloud profile the work divides between two kinds of session, one branch each.

- **The orchestrator** decides the backlog, writes one brief per feature, spawns one
  implementer session per feature, watches them, forwards anything they need to the
  repository owner, and reports. It never runs `feature-start.sh`, never builds, and
  commits nothing except its own orchestration record (defined by the feature
  `orchestration-records`).
- **The implementer** takes one feature from `feature-start.sh` to `feature-close.sh` on
  its assigned branch and ends when the PR is open. Inside it the cost rule in
  `self/PROJECT_FACTS.md` applies: Sonnet builds, Opus reviews.
- **Consequence.** One session holds one branch holds one feature; a second feature is a
  new session, and a start refuses a branch whose manifest is tracked, merged or not. The
  assigned branch is the feature's branch, as the slug branch is locally, so cost
  attribution by branch needs no windows, pins or shared-session splitting.
- **The branch is named in the brief.** A session the orchestrator creates has no
  assigned branch and comes up on a detached HEAD at `origin/main`, so the brief names the
  branch outright as `--branch claude/<slug>`, which the start cuts off `origin/main`; the
  start refuses a detached HEAD without it. The brief is filled in from a template, never
  rewritten from memory: `plans/ORCHESTRATOR_BRIEF.md` in a consuming repo,
  `templates/plans/ORCHESTRATOR_BRIEF.md` in agentTooling itself.
- **The role is the record, and it is enforced.** Once a session's id is the `session` of an
  orchestration record, that session is an orchestrator and builds nothing:
  `feature-start.sh`, `run-plans.sh`, `run-verify.sh`, `run-review.sh`, `run-batch.sh` and
  `feature-close.sh` refuse in it, before any write, naming the record; and the hook denies
  the same commands, and an `Agent` delegate whose prompt opens `feature: ` (an implementer
  brief), with the same reason. The remedy is a child session — `create_session`, briefed
  from `ORCHESTRATOR_BRIEF.md` — never a feature built here. The reverse holds too:
  `orchestration-start.sh` refuses in a checkout that already holds a feature on its branch
  or its session, since a coordinator cannot become an orchestrator mid-feature. The
  orchestrator session is itself started from a template:
  `plans/ORCHESTRATOR_SESSION_BRIEF.md` in a consuming repo,
  `templates/plans/ORCHESTRATOR_SESSION_BRIEF.md` in agentTooling itself.

## 5. Review

    ./agentTooling/run-review.sh [--self] <slug>

The pass every method ends in, and the one thing that is never the builder's: an
independent executor reads the diff against the manifest's `base` and writes its verdict
to `plans/review-report.md`, whose **first line** is `Verdict: clean` or
`Verdict: escalated` (`AGENT_PLANS.md` → "Review plans"). Local findings are fixed in the
pass; structural ones are escalated. That file is ignored and never committed — it is
rewritten every round and is the close's PR body — so the runner copies each round's
verdict to `plans/features/S/review-report.md`, which the round commit carries. A repo that
committed `plans/review-report.md` before its ignore line arrived has it untracked by that
same commit, or by `sync-plans.sh` if a propagation pull runs first; until then every round
re-commits it and two features reviewed at once conflict on it.

**A feature is a sequence of rounds, and the review ends one.** A round is build → gate →
verify → review. The runner commits what the pass left, as `S: review round N` and only
when on a branch that is not this feature's base, stamps the round's `plan_end` with
`verdict=` and `head=` — the sha of that commit, the tree the verdict judged — commits
those stamps on their own as `S: review stamps` (`timing.jsonl` alone; the stamp names
the pass commit's sha, so it cannot ride it), and stops. The round therefore ends on a
clean tree, and a coordinator that pauses before the close leaves nothing dirty. A pass
that ran no review plan — an empty queue, an old report on disk — judged nothing: it
records no verdict and commits nothing under `S: review round N`.

**A round is the commit its pass recorded, never a subject.** A subject is a string anyone
can type, so an `S: review round N` commit counts as round N only when a review plan's
`plan_end` in `S/timing.jsonl` names it as its `head` under `round` N (or under no round, a
line stamped before lines carried one) — the line the runner writes right after making the
commit (`self/features/round-integrity/`). Every reader of a
round goes through that binding (`round_commits_recorded`, `round_commit`,
`plan-runner-roots.sh`): the escalated-audit-round count, the carry-forward's earlier rounds
and the round budget's previous round. And the close refuses, before it writes anything, a
branch whose judged head reaches an `S: review round N` commit no pass recorded, or two
under one round number — by hand, on a merged side branch, or a reused number — naming each
(`round_commit_problems`): such a history is the owner's to rule on, since no rework round
can take the commit out of it.
It opens no PR and runs no capture: those are step 6, and putting them behind the verdict
is what stops a rework happening behind a PR body and a frozen record that describe the
tree before it.

**In a cloud container the round is pushed.** Under the `cloud` profile the runner pushes
`branches[0]` to `origin` once, after the stamps commit, when the checkout is on that branch
(and it is neither the base nor a detached HEAD): the round commit and the stamps commit are
made back to back, so one push leaves `origin/<branch>` at the local head, and it carries
every commit an executor made before it. Advisory, as at the start: one `  warn` line on a
failure, the exit status unchanged, nothing printed with no `origin`; local runs push
nothing. `run-plans.sh` and `run-verify.sh` commit nothing themselves and do not push — the
round's push is the checkpoint (whether to push after each plan is an open question,
`self/BACKLOG.md`). **While a pass is running** the tree is not clean — the executor edits
tracked files as it fixes local findings, and the runner moves the brief through
`review/` and appends to `timing.jsonl` — and none of that is committed mid-pass, since a
commit would race the executor and split one round across commits the close's head check
does not accept. A Stop hook that fires during a background review therefore sees a dirty
tree; the answer is that the runner commits and pushes at the end of the round.

- **Clean** → step 6, which the runner names. Run it straight away, without asking first:
  the PR the close opens is the expected outcome of a clean round, and the repository
  owner has said so as a standing rule. `run-batch.sh` already does exactly this.
- **Escalated**, or a report whose first line carries no verdict the harness can read
  (which is treated as escalated — fail closed) → **nothing after the review runs.** The
  runner copies the report to `plans/features/S/escalations/<review-stem>.md`; that file
  is the rework brief. Route the rework like a build — direct, plans or by hand, at a
  cheaper model where the findings are precise — then queue the re-review as
  `review/incomplete/NN-review-<model>.md` and run the pass again: the runner adds every
  review-queue stem `plans[]` lacks — the review's, the audit's, the conformance check's —
  itself, before the pass and again before the round commit, whatever dropped it (a
  `manifest.py set-plans`, which replaces the list, included), so each is priced. Queuing that brief is the router's
  write, like step 3's, and not building. That is round N+1, and **every stamp
  carries its round**, which is what the report's Rounds table is built from.

`run-batch.sh` ends a round the same way: clean, it calls the close, so the unattended
path still ends in a PR; escalated, it names the brief and exits non-zero.

### The security audit

**A feature that changes the hook gets a second, adversarial review.** When the diff
against the manifest's `base` touches an audit path — `hooks/`, `.claude/`, and the files that
enforce the role and this audit (every script that calls `refuse_orchestrator_session` —
`feature-start.sh`, `run-plans.sh`, `run-verify.sh`, `run-review.sh`, `run-batch.sh`,
`feature-close.sh` — and `plan-runner-roots.sh`, `plan-runner-lib.sh`, `stamp-timing.sh`,
`self/gate.sh`, `orchestration-start.sh`, `session-start.sh`, `templates/SECURITY_AUDIT.md`,
`conformance.py` (the close refuses on what it prints and `pr.sh` marks the PR on it);
and every file the orchestrator allowlist executes with what it imports —
`orchestration-capture.sh` and `analysis/` whole), each under `agentTooling/` in a consuming repo, so a subtree pull that
changes them counts too (`plan-runner-roots.sh`'s `audit_paths`; read with renames off and
names unquoted, against the manifest's base and the default branch's merge-base both) — `run-review.sh` renders `review/incomplete/NN-audit-opus.md` beside the
round's `NN-review-<model>.md` (same NN, so it sorts and runs first in the one pass) from
`templates/SECURITY_AUDIT.md`, and adds its stem to `plans[]`. The model is pinned and the body
is the template's: a queued audit that is anything else is refused, in `inprogress/` as in
`incomplete/`. A hook change's review is never run without its audit before it, and a re-run
needs no hand move to keep that: beside a review resumed from `inprogress/` the audit is queued
in `inprogress/`, where it sorts first, and an audit of the same NN that already finished in
this round (a runner that died between the audit and the review) is reused while it still
holds — its `check_end` stamp names this `HEAD` and base, the audit-path tree is the one it
attacked and its report is the one it wrote — and is otherwise re-queued, re-rendered, to run
again ("A pass that died partway resumes by itself", at the end of "The owner's brief and
the conformance check" below). A symlink at an audit path refuses the pass (and the close), since the hook would
then run something no diff of those paths shows. The audit is not the
review: it attacks a throwaway copy of the changed rules with concrete inputs — wrappers,
quoting, globs, edge values of every new pattern, edits to the files a rule trusts — tables
each as allowed, asked or denied, edits nothing in the repository, and writes its own verdict
to `S/audit-report.md`, committed with the round. The runner fingerprints the audit paths the
moment the audit finishes and again at the stamp (path, content and executable bit): if anything changed them in between (the
review's own fixes included), the audit is stamped `stale`, never clean. Otherwise it is
stamped as an `audit_end` line with `verdict=` and the same `head=` the review's `plan_end`
gets. A verdict that is not clean leaves `escalations/NN-audit-<model>.md` as the rework brief,
and the round is a rework even when the review itself came back clean. It is no round of its
own: the review's verdict is still the round's.

`feature-close.sh` refuses a hook change unless the latest audit is the pinned model, its
stamp — read from the first `S: review stamps` commit after the judged head, never the working
tree — is clean **on the head the review judged**, the plan that completed in that head's tree
is the template as rendered, and that head carries a committed `S/audit-report.md` opening
`Verdict: clean`, last written by an `S: review round N` commit — a stamp alone is not an
audit. The one exception is the cap below: an audit that is still `escalated` after
`AUDIT_ESCALATED_ROUND_CAP` (2) escalated audit rounds no longer refuses the close, which then
goes on with the blocking findings open. A `S: cost records` or `S: PR` commit may carry none of that evidence. Whatever the diff, it also refuses a commit after the judged
head that touches an audit path (the `S: cost records` and `S: PR` subjects only ever carry
cost records, files under the features directory), a manifest `base` that differs from the judged head's,
and an empty `base...HEAD` diff. A queue holding an audit with no review after it is refused
by `run-review.sh`. A feature that touches no audit path is otherwise unaffected.
(`self/features/hook-role-hardening/`; `self/tests/security-audit.sh`.)

**What escalates a round (the owner's ruling, 2026-11-16, amended by `self/features/audit-blocks-only-new/`; `self/features/audit-blocking-classes/`).**
Every finding in the report is classed `blocking` or `non-blocking`. **Blocking** is only a
regression — the head is more permissive than the base for the same input (a deny or an ask
that becomes an allow, or a deny that becomes an ask), including a silent allow the head
introduces. **Everything else is non-blocking** (pre-existing, prompt-only, or a
pre-existing silent allow, which the base allows too): it is listed under `## Non-blocking
findings` (a pre-existing silent allow flagged as one, with what the rule should do),
filed by the coordinator of the feature that sees it in its BACKLOG before the close, and
never escalates the round. Filing comes after the clean verdict and is no new round: one
commit touching only the BACKLOG file (`self/BACKLOG.md` under `--self`, `plans/BACKLOG.md`
in a consuming repo), left a regular file, under the subject `S: backlog`, which the close
accepts after the judged head (step 6). The BACKLOG is no audit path and nothing executes
it, so that commit changes nothing the review or the audit judged
(`self/features/close-after-filing/`). The
evidence is the base's result for the same input, from the base's hook in a second throwaway
copy (`git archive <base>`); a finding that cannot be classed with that evidence counts as
blocking. `Verdict: clean` means no blocking finding. The close adds one check after the
unchanged ones above: a clean report whose `## Findings` section holds anything not classed
`non-blocking` in its first column — a `blocking` row, any other first cell, any other line,
or no such section — is refused (`plan-runner-roots.sh`'s `audit_report_unclassed`; fail
closed), the rework being the next round briefed from the audit report.

**Pre-existing capability (non-blocking; `self/features/audit-stopping-rule/`).** The
regression rule compares what an adversary can DO on the head and on the base, and a new
spelling of something they could already do is not a regression. So an input that is more
permissive on the head only together with a precondition the changed rule does not police —
a write inside `.git/` (`refs/replace`, `info/grafts`, `info/exclude`, `config`), a local or
global git config value, an edit to a harness file the diff does not touch — is
`non-blocking`, flagged `pre-existing capability`, WHEN the auditor shows that the same
precondition already gets the same outcome on the base by any input: the evidence cell names
that base command and its result, and the finding says what would close the capability.
Without the base run it stays `blocking`, fail closed. The audit is also told to re-run each
earlier blocking finding (`escalations/NN-audit-*.md`) first and say fixed or not, before
looking for new ones.

**The bar a finding has to clear (the owner's ruling, 2026-11-23; `self/features/audit-bar/`).**
In `conformance-carry-forward` three audit rounds each found a new class of crafted text in
the conformance reviewer's own report, 47 blocking findings in all, none of which let anyone
do what they could not do on the base: the per-input regression rule never asked who could
write the input. Three rules, all in the template, bound that, and each fails closed.
*The writer rule:* every finding names its writer — the least privileged party who can make
the input exist (the policed session, the implementer, a reviewer the harness launched, the
owner, anyone with a shell in the checkout; a party who can get it written for them counts) —
and a finding whose writer already gets the same outcome on the base, by an input that is
theirs to write just as much, is `non-blocking`, flagged `pre-existing capability`, with that
base run as evidence. It never clears a command the policed session writes that the base
denied and the head allows. *The superset rule:* an input the head accepts that the base
refused only by accident (a crash, a missing file, an unrelated error, no rule naming the
condition) is `non-blocking`, flagged `stricter overall`, when the audit's table shows the
head refusing a superset of what the base refused for a reason — a `roots.py` replaced by a
stub printing `ok` is the case it was written for. That one is applied, not judged: the audit
writes the input's family as a table and `audit_superset.py` prints each row's class
(`non-blocking` only for an accidental refusal in a family where the base refused something
for a reason and the head is no more permissive for any such row; a table it cannot read
leaves the finding `blocking`). *One discovery round:* the first audit of a
feature hunts freely; a later one — an earlier audit finished, clean or escalated, which the
committed `S/audit-report.md` shows (a round whose review escalated after a clean audit has
spent the discovery round too) — re-runs each earlier blocking finding and attacks the fix's
own diff, everything changed since the tree that earlier audit attacked, and a new finding blocks only when
this head is more permissive for it than the prior round's head was. One the discovery round
could have met — the prior round's head gives the same result — is `non-blocking`, flagged
`late discovery`, and filed in the BACKLOG, so a fixed round is not followed by a fresh hunt.
The flags are words in a `non-blocking` row, never a class of their own: the close reads the
first cell only (`self/tests/audit-bar.sh`). The hunt across the whole surface that this takes
out of a feature's rounds is the periodic full-surface audit, which is filed in
`self/BACKLOG.md` and not built.

**A cap on escalated audit rounds, and what it lets through.** The audit cannot be argued
with round after round: a rule relaxed on purpose has unboundedly many "more permissive"
inputs, so the bound is mechanical. `audit_escalated_rounds` (`plan-runner-roots.sh`) counts
the round commits reachable from the judged head that a pass recorded (a round is the commit
its pass recorded, above — a hand-made `S: review round N` is never counted), one per round
number, that changed `S/audit-report.md`, and whose copy of it opens `Verdict: escalated` —
the report read from git (a round whose audit was stamped `stale` counts when its report said
escalated, and one whose report said clean does not). At `AUDIT_ESCALATED_ROUND_CAP` (2) of them **the close goes
on with the blocking findings open**: `feature-close.sh` stops refusing an audit whose stamp is
exactly `escalated` — `stale`, an unreadable stamp and anything else are refused as ever, and
so is `escalated` below the cap, the refusal now naming the count and the cap. Every other
check holds unchanged (the stamp's head is the judged head, the pinned model, the plan is the
template as rendered, the committed report was last written by an `S: review round N` commit)
except that on this path that report must open `Verdict: escalated`, and the `## Findings`
rule for a clean report is not run. It also needs a `pr.sh` of template-version 8 or newer and
`conformance.py` beside the script — an older `pr.sh` would open the PR unmarked — and says
which is missing. The close then prints one `  audit     …` line, writes the report's
`## Findings` section (heading excluded) to a temp file and exports its path to `pr.sh` as
`AUDIT_OPEN_FINDINGS` (unset first, so nothing in the caller's environment stands in for it).
`conformance.py pr-body` then writes each finding into the PR's `## Needs your decision`
section as one line tagged `audit finding` — a row of the findings table as its header's
`name: cell` pairs, saying the audit round cap was reached and the owner rules on it at the
merge — so `pr.sh`, unchanged,
reads a non-empty section and titles the PR `[deviations] <slug>`, which an orchestrator never
merges without the owner's word — and which the harness does not merge either: the close
never asks the forge to merge a PR that waits for the owner, so past the cap no
`--merge-request` is sent whatever `PR_AUTO_MERGE` says, and the close's `skip` line names
the open audit findings as the reason (step 6, item 4). No back-out round is needed and the coordinator does not stop
to ask: the owner rules at the merge, the findings travel with the PR, and any the owner
accepts go to the BACKLOG (`self/BACKLOG.md` under `--self`, `plans/BACKLOG.md` in a consuming
repo) then. `run-review.sh` says so at the end of the pass that reaches the cap (the close as
the next step, the PR carrying the findings open and marked) and, below it, adds the count to
the rework line. The non-blocking findings are unchanged: filed in an `S: backlog` commit after
a clean verdict, never a reason to stop. The review is told an audit ran beside it: when an
audit is queued in the pass, its prompt gains a paragraph naming `audit_paths` as already
judged, so that an edit there — a comment, whitespace or a README under `hooks/` or
`analysis/` included, which stamps the audit `stale` and costs a round — is made only for a
fix it would otherwise escalate and is otherwise listed as a suggestion in its report.

### The owner's brief and the conformance check

**A review can no longer be clean while the PR does something other than what the owner
asked** (the repository owner's ruling, 2026-11-19; `self/features/brief-conformance-checks/`;
`self/tests/brief-conformance.sh`) — **and a feature is judged on the items it owns, with the
owner's later rulings on record** (`self/features/owner-brief-scope/`;
`self/tests/owner-brief-scope.sh`). Six rules, each mechanical, each skipped only as the
Rollout paragraph says:

1. **The owner's request is the review's yardstick.** A feature may carry the owner's request
   verbatim as `S/OWNER_BRIEF.md` — supplied at the start (`feature-start.sh --owner-brief
   <file>`, step 2; required with `--orchestration`) or, for a feature started with no
   `--orchestration`, committed before the review. When it exists,
   `run-review.sh` puts it into every review plan's prompt word for word, with its item list
   (every heading starting with a number and `.` or `)` is an item with that number; with no
   such heading, every top-level numbered list item — `1.` or `1)` at column 0, outside a
   fence (one CommonMark reads: three or more backticks or tildes at most three spaces in,
   closed only by the same character at least as long, in every parser of `conformance.py`;
   `self/features/conformance-parser-hardening/`, item 1) — is, numbered **by position** as a renderer numbers it (the list's first number,
   then one more each, so a list written `1.` / `1.` is items 1 and 2), titled by its opening
   bold span or else its line; headings win when both
   exist; a brief with neither is one item, `1`; two items that still share an id — two
   lists, two headings with one number — refuse the brief, at the start, the review and the
   close — `conformance.py items`), and tells the reviewer the work is
   judged against it and not against the implementer's restatement: the review brief may add
   contracts and may not narrow it. The orchestrator writes or supplies it
   (`ORCHESTRATION.md` → "Rules"; `templates/plans/ORCHESTRATOR_BRIEF.md`'s "Owner's request
   (verbatim)").
2. **The acceptance table.** The review report carries a fixed `## Acceptance` section: a
   table `Item | Evidence | Result`, one row per owner item to judge (its Item cell the id, or
   the id and the item's title; rule 5) and per acceptance
   line of the review brief (its Item cell opening with a word, never a number — a row that
   opens with a number is read as the owner item of that number), Evidence a test name or
   `file:line`, Result exactly `done`,
   `partial` or `not done`. `pr.sh` (template-version 8) puts it at the top of the PR body. A
   report whose table is missing, has a row that is not `done` (any other value reads as not
   done) or leaves an owner item without a row **cannot be closed as clean**: the close
   refuses, naming the row.
3. **The independent conformance check.** With an owner brief and a review queued,
   `run-review.sh` queues a third kind of review plan, `NN-conformance-<model>.md` — the
   review's NN and model ("the review's tier"), in `plans[]` so its cost is recorded like any
   pass — which sorts between the audit and the review, so the review stays last and holds the
   `plan_end` the pass stamps; it is no round (`completed_review_count`, `latest_review_plan`
   and the audit's queueing skip it). It is a fresh `claude -p` given **only** the fixed
   instructions, the item list, `OWNER_BRIEF.md`, the feature's `rulings.md` as git holds it
   when there is one (rule 6: a record that takes no item out of the judging — and never
   NOTES.md, which the implementer writes) and the diff against the base with the
   lifecycle's bookkeeping in the feature's own directory left out — the one list
   `CONFORMANCE_BOOKKEEPING` in `plan-runner-roots.sh`: the manifest `README.md` and the
   other cost records (`planning.json`, `report.*`, `routing.json`, `timing.jsonl`), the plan
   queues `auto/`, `verify/`, `review/` and `interactive/` with their sidecars and streams,
   `escalations/`, `review-report.md`, `audit-report.md`, `conformance-report.md`,
   `OWNER_BRIEF.md`, `rulings.md`, `NOTES.md`, `CHECKPOINT.md` and a `gate-report*.txt`
   (`self/features/conformance-feature-deliverables/NOTES.md` says why each). Every other file
   there — a measurement's `FINDINGS.md`, an audit, a `prototype/` — is the feature's own
   deliverable and is in the diff and its `--stat`, among the feature's own files, so a
   feature whose whole deliverable lives in its folder can pass the check; a feature with
   only bookkeeping there gets the diff it always did. The check never sees its own earlier
   reports or a review plan, so it cannot grade itself. All of it is
   enforced by the launch, not asked of the model: the
   plan body is never put in the prompt, the executor runs with `--tools ""` and the prompt
   on stdin (a per-plan hook in `plan-runner-lib.sh`; every other plan launches as before),
   so NOTES.md, the review brief and any transcript are out of its reach (it still gets the
   repo's own `CLAUDE.md`, which is project instructions, not the implementer's account).
   A diff longer than `run-review.sh`'s `CONFORMANCE_DIFF_MAX_BYTES` — a context-window
   circuit breaker, sized in its comment from the executor's window — is cut there: the
   prompt says so, the `--stat` still lists every changed file, and an item it cannot verify
   from the part it was given is `partial`. In a consuming repo the vendored `agentTooling/`
   tree comes **last** in that diff, after the feature's own files, under the one cap and
   with a line saying so, so a large subtree pull merged into a feature cannot fill the cut
   before the files the owner's items are about; a pull feature (`pull-agenttooling-pr<N>`,
   whose subject is the vendored tree) and `--self` (no vendored tree) keep one diff in path
   order (`self/features/review-runner-resume/`, item 4). Its answer — per item `done` / `partial` /
   `not done` with evidence, and `## Out of scope` listing every changed file it cannot tie
   to an item — is written by the **runner** to
   `S/conformance-report.md` (any earlier copy is deleted before the pass), committed with
   the round. The close refuses unless it agrees with the review's table: an owner item the
   conformance table does not mark `done` is refused as "review says X, conformance says Y".
   **A done does not regress on unchanged evidence** (`self/features/conformance-carry-forward/`).
   Each round's check is a fresh model run that sees the brief and the whole diff and no
   earlier verdict, and every rework round changes the diff it reads, so an item near the
   done/partial line could read `done` one round and `partial` the next with nothing under
   it changed — and each flip cost a round. The close therefore carries an item forward as
   `done`, with a `carried` line instead of a refusal, when all of these hold:

   - the review marks it `done` now;
   - the newest earlier round whose committed conformance report marked it `done` named, in
     its evidence, a file tracked at the judged head;
   - no evidence for the item, from that round through this one, is about a path changed
     since the tree that round judged. That tree is the parent of its `S: review round K`
     commit — the one its pass recorded — found on the judged head's first-parent line, so the round's own fixes count as
     changes. The changes come from `git diff -z --no-renames`, the feature directory's
     bookkeeping left out exactly as the check's diff leaves it out
     (`CONFORMANCE_BOOKKEEPING`), so a change to a `FINDINGS.md` there counts. A change to
     that bookkeeping counts nowhere, so it anchors nothing either: the tracked list leaves
     it out the same way, and evidence that names it — the entry's path, or a tail of it
     standing alone (`NOTES.md`, `<slug>/NOTES.md`, `escalations/…`, a bare `README.md`,
     where `hooks/README.md` is another file) — carries nothing
     (`self/features/conformance-parser-hardening/`, item 4).

   "About" is matched against the raw evidence text and is deliberately broad: the path in
   any spelling, its file name, its module stem, or a folder holding it. Text and paths are
   compared in NFC, and `<folder>/.` reads as `<folder>/`. A false match only refuses the
   carry. Evidence holding a glob or brace character (`*?[{`) carries nothing at all (the
   owner's ruling, 2026-11-21: matching every pattern spelling kept opening new gaps), and so
   does any evidence that is not plain text, since it can render as a name it does not
   spell: a backslash, `&`, `<` or `>`, a code span opened or closed mid-name, or a character
   outside printable ASCII that is not a cased letter, a dash, a curly quote or a maths sign
   (so every combining mark, invisible character and caseless script). The anchor is read
   narrowly, the other way round: a tracked file's path or file name, delimited on both
   sides. Only whitespace or an opening bracket or quote may precede it, and only closing
   punctuation or a `:line` suffix may follow, so `docs/other.md.bak`, `docs/other.md~`,
   `old.README.md` and `/tmp/x/README.md` name no tracked file.
   Everything else stands as a disagreement: a changed file, a downgrade citing a changed
   file, an anchor that is no tracked file (an identifier like `module.NAME`), an item never
   `done`, a first round. A carried item does not mark or hold the PR; the close's `conform`
   line counts the carries and the PR's `## Deviations from the brief` notes list each one
   (`conformance.py check-close --carried-out`, read back by `pr-body` through
   `CONFORMANCE_CARRIED`). A genuinely new gap in an untouched item is not caught by the
   conformance check then; the review's own table still has to say `done`, every round.
   What the carry trusts is what the close already trusts: the round commits their passes
   recorded in `timing.jsonl`, and the reports those commits carry.
4. **Deviations, and what needs the owner's decision.** The report carries a fixed
   `## Deviations from the brief` section — a different reading, an omission, an out-of-scope
   edit — and an empty one is written `None`. The review opens each line of it with its
   class (the owner's ruling of 2026-11-21, `self/features/owner-decisions-section/`):
   **`[decide]`** when the work does something observably different from the brief's words,
   or adds behaviour the brief did not ask for, and no recorded ruling covers it;
   **`[note]`** for anything else. The section is not for what `rulings.md` records (the
   harness lists every ruling itself), BACKLOG entries, test ids and fixtures, or cosmetic
   edits. A line with neither tag, or with any other, reads as `[decide]`, and **every
   line is classed on its own**: each non-blank line of every section of that name, by its
   own text once its indentation, `>` markers and bullet markers are taken off — nested,
   wrapped, quoted or in a code fence. No line takes the class of the line above it, so the
   wrapped second line of a `[note]` holds unless it opens `[note]` itself (the prompt asks
   for one deviation per line, unwrapped). Only a line of markup alone (a bare fence
   delimiter, a `---` rule) is not classed: it says nothing and hides nothing.

   The **PR body** then carries, after the acceptance table, a `## Needs your decision`
   section that `conformance.py pr-body` **composes from inputs and never copies from the
   report** (a section of that name the report wrote is re-headed and decides nothing). It
   reads `None`, or holds one line per thing the owner has to decide, tagged by kind:
   `audit finding` (each finding open at the audit round cap, "The security audit"),
   `ruling` (each `rulings.md` row, rule 6) and `reviewer: decide` (each `[decide]` or
   untagged line of the review's deviations sections, and a deviations section that is
   missing — beside an acceptance table, or on a feature with an owner brief). `## Deviations
   from the brief` stays below it as **notes**: the review's section as written, and the
   conformance check's out-of-scope files, without the repo's BACKLOG file, which the
   lifecycle requires of every feature (the check's prompt says not to list it, and
   `CONFORMANCE_BACKLOG_PATH`, exported by the runner and the close, drops it if it does).
   Every cell, finding and line the section renders has `<` escaped, so HTML in none of them
   can hide the section or what follows it. The acceptance section above it reaches the body
   as its heading and its table rows alone (`self/features/conformance-parser-hardening/`,
   item 2), so a heading the section parser does not read as one — indented, setext, an
   `<h2>` — cannot draw a look-alike `Needs your decision` above the harness's; in the rows a
   `<` outside a code span is escaped, and every `<` when they form no table. And a `<!--`
   is escaped in every part of the report the body carries — the acceptance rows, the
   deviations notes, the verdict and every other section, inside a code span too — so no
   comment opener hides what follows it.

   **Only the "Needs your decision" section marks and holds a PR.** Not `None`, it **does not
   block the close**: `pr.sh` titles the PR
   `[deviations] <slug>` (a title prefix, because a label must already exist on the repository
   and a title is set by the same REST call in both profiles; `forge.sh pr-edit` takes the
   title so a re-close sets or clears it), and an orchestrator never merges such a PR without
   the owner's typed word (`ORCHESTRATION.md` → "Rules"). Nor does the harness: the close never asks
   the forge to merge a PR that waits for the owner, and the question "does it wait" is the
   question "is it marked", answered by one function of `conformance.py` — asked by `pr.sh`
   through `deviations` for the title and by the close through `hold` for the merge request
   (step 6, item 4). A PR whose section reads `None` is unmarked and unheld whatever its
   notes say: `[note]` lines and out-of-scope files hold nothing. This reverses the
   2026-11-19 rule that any non-empty deviations section waits for the owner. The
   deviations section is asked of every report, owner
   brief or not, and a `[decide]` or untagged line marks the PR either way; a report with
   **no** deviations section and no acceptance table
   is marked only when the feature has an owner brief (R17: `feature-close.sh` exports
   `CONFORMANCE_REPORT` only then, and `pr.sh` passes `conformance.py deviations
   --owner-brief-present` only when it is set), so a no-brief report that omits it keeps the
   plain slug as its title.
5. **Scope: a feature is judged on the items it owns.** An owner brief ends with a `## Scope`
   section (a heading at any level whose text is `Scope`; a parenthesis may follow) of three
   top-level bullets (indented at most three spaces, where a renderer still shows them at
   the top level), each exactly once, naming items by id:

       ## Scope

       - **Owned:** 1, 2.
       - **Not owed:** 3 — the measurement is the metrics feature's.
       - **Process:** 4.

   The labels are `Owned`, `Not owed` and `Process` (or `Process items`), in any case, bold or
   not. A bullet's text is split at commas, semicolons, dashes, the word `and` and sentence
   ends, and every piece that is a **bare number** is an id — anything else is prose, so a
   gloss goes after a dash and `none` writes an empty list. Every item sits in exactly one
   list and at least one is owned; an item in no list, in two, an id the brief does not
   define, a missing or repeated list, or two Scope sections is a refusal naming it
   (`conformance.py scope`, the one parser) — and so is a line of the section that carries
   one of the labels and a colon without being such a bullet (a numbered `1. **Owned:** …`,
   a plain paragraph, a nested or quoted bullet): it would render as a list the parser never
   read. That rule fails closed (`self/features/conformance-parser-hardening/`, item 3): a
   line is read in NFKC and case-folded, with its invisible format characters, HTML tags,
   task markers, emphasis marks, code quotes, table pipes, heading `#`s and backslashes taken
   off, and any label word in what is left with a colon-like character after it (`:`, a
   fullwidth `：`, a ratio `∶` …) refuses — so `**Owned**：2.`, `<b>Owned:</b> 2.`, a
   zero-width space inside the label, `- *Owned:* 2.`, a table row, a task item and `\- …`
   all refuse, and so does the heading that ends the section (`### Owned: 2`). A fourth bullet, `Round budget`, is optional ("The round budget" below). A brief with no numbered item is one item, the
   whole request, owned without being named — its three bullets are prose. Better still, the
   brief holds **only the passages this feature owns**: a whole design brief handed to one
   feature is what the section exists to survive, not what to write. **Only owned items are
   judged**: a not-owed or process item is put to neither the review nor the conformance
   check as an item to judge (both prompts list it as not judged), needs no row in either
   table, and is never a reason the close refuses — in the review's table that covers the
   item's **own row** only, a first cell that is its id alone or its id and title: the table
   also holds the review brief's acceptance lines, and one that merely opens with the same
   number (`3. plan line: gate green`) is refused like any row that is not done.
   `feature-start.sh --owner-brief` refuses a
   brief without a valid section, before anything is written. The brief is still immutable
   after the start (step 6): a scope that changes later is a ruling, next.
6. **Owner rulings: `S/rulings.md`.** What the owner rules on an item after the start — not
   owed after all, split out to another feature, accepted as it stands — is recorded by the
   feature's **coordinator**, in the owner's words, never by an implementer delegate or a
   review pass:

       ## Rulings

       | Item | Ruling | Reason | Ruled by |
       |---|---|---|---|
       | 2 | not owed | "split it out, ship 1 and 3" — moved to feature X | the owner, 2026-11-21, typed in this session |

   One row per item; a row with an empty ruling, reason or ruled-by cell, an item ruled
   twice, an id the brief does not define or a file with no such table is refused
   (`conformance.py rulings`). It is committed **alone, under `S: rulings`** — the one other
   coordinator commit the close accepts after the judged head, so a ruling made after a
   refusal needs **no new round**.

   **A ruling stops the close refusing on the item, and nothing else** (the owner's ruling,
   2026-11-21, "Visible + ask rule"; security audit 01 of `owner-brief-scope`, finding A: a
   build could type the subject `S: rulings` and waive its own item unjudged). Three things
   follow, and none of them trusts the file:

   - **A ruled item is judged like any owned item.** Every round puts it to the review and
     to the conformance check as an item to judge and both report what they find, `partial`
     and `not done` included. The file is handed to both — from git at `HEAD`, never the
     working tree — as a record that takes no item out of the judging; the review alone is
     told that such a row, by itself, is no reason to escalate, since its verdict is what
     the close refuses on. The close then holds the item to `done` in neither table.
   - **A ruling is never silent.** Every row travels to the PR's `## Needs your decision`
     section as one line tagged `ruling`: **what the conformance check and the review
     actually answered for the item**, then the **provenance of the commit that last wrote
     `rulings.md`** — short sha, subject, author, its `Claude-Session` trailer or that it
     has none, labelled self-reported, since a commit says of itself whatever its writer
     typed — and only then the ruling, its reason and who ruled, each with `<` escaped, so
     no cell can hide what stands before it or after it — so the PR is titled
     `[deviations] S` and waits for the owner's word at the merge (`OWNER_RULINGS` and
     `OWNER_RULINGS_PROVENANCE`, read by `conformance.py pr-body`). **Waits is enforced, not
     asked for:** a close that went on past a ruling sends no merge request, `PR_AUTO_MERGE=1`
     or not, and says so in one `skip` line naming the ruled items (step 6, item 4) — the close
     never asks the forge to merge a PR that waits for the owner. What that does not stop is
     a session or a person merging the marked PR by hand; the harness only guarantees it
     never does so itself. The close reads the file
     whoever wrote it last and does not ask for a `S: rulings` commit: a subject is a string
     anyone can type, so a ruling a build commit wrote is listed as exactly that —
     `commit abc1234 'S: the work' by …` beside "Conformance check: `partial`" — on the PR's
     first screen.
   - **Writing the file is a permission ask.** `hooks/wire-settings.py` writes an `Edit` ask
     rule on it into `.claude/settings.json`, in a consuming repo
     (`Edit(**/plans/features/*/rulings.md)`) and under `--self`
     (`Edit(**/self/features/*/rulings.md)`): a headless executor — every build, verify and
     review pass — cannot answer an ask and is refused, and an attended session, a delegate
     included, is prompted, so the human approves the ruling as it is recorded.

   - **A Bash line that names the file is handed to the human too.** An Edit rule covers no
     subprocess, so the PreToolUse hook answers a line that names `S/rulings.md` and is not
     an approved read of it — `cp`, `mv`, `tee`, a redirect, `sed -i`, `git restore`, the
     feature's directory as a copy's destination — with `ask`, which `acceptEdits` cannot
     answer for the human, and with `deny` under a headless runner (`hooks/README.md` → "The
     contract", G8; "Editable inputs").

   What that leaves, stated rather than hidden (`hooks/README.md` → "The contract",
   best-effort, and "The deny rules"): under `bypassPermissions` an ask does not fire, and a
   **shell-side write that does not name the file** — a path built at run time, a script
   that writes it, `git apply <patch>` — and the `git commit` that records it are seen by no
   rule. That residual risk is accepted by the owner; the PR listing is what makes such a
   ruling visible before the merge.

**Rollout.** A brief with no Scope section that reaches `run-review.sh` or the close another
way — committed after the start, or a feature in flight when the section arrived — is judged
whole, every item owned, as before, with one `note` line from each; an invalid section is
refused by both. A feature with no `OWNER_BRIEF.md` degrades items 1–3 to what the harness did
before: no owner section in the review prompt, no acceptance section asked for (only the
deviations section), no conformance plan — and a `NN-conformance-<model>` plan queued
anyway is refused as one the feature does not owe (`run-review.sh`, before the audit is
paired: delete it) — no acceptance table
required, one `note` line from `run-review.sh` and one from the close — so no consuming repo
breaks on its next `subtree pull`. A seeded `pr.sh` older than 8 ignores `CONFORMANCE_SCRIPT`
and `CONFORMANCE_REPORT`; its body is the report and its title the slug (`README.md` →
"Adopting pr.sh version 8") — and where the review wrote a `[decide]` or untagged deviation the close holds that
unmarked PR all the same, sending no merge request (step 6, item 4). An orchestrated feature
cannot reach this path from its start: `feature-start.sh --orchestration` refuses a start with
no `--owner-brief` (`self/features/orchestration-classifier-gaps/`).

**A pass that died partway resumes by itself** (`self/features/review-runner-resume/`, item
6). A runner can die between the checks and the review — the account's usage limit, a
reclaimed container — leaving the review in `review/inprogress/` and its audit or conformance
check, same NN, in `review/complete/`. Run the pass again, plain; never move a plan by hand.
Each audit or conformance plan that finishes cleanly leaves a `check_end` stamp in
`timing.jsonl` — the `HEAD` and the diff base's commit it judged, and for the audit the
audit-path tree's and its report's fingerprints — and the next pass reuses a finished check of
the queued review's NN while that stamp still matches: the same `HEAD` and base, for the
conformance check a stream that still holds its answer (the runner writes
`conformance-report.md` from it, committed by the round, as from a fresh one), for the audit
the same tree and report (its `audit_end` is stamped from them; an edit after it is still
`stale`). Anything else — a moved `HEAD`, a newer base, an edited hook, a lost stream, a
check finished before the stamp existed — re-queues it, sidecars and all, in `inprogress/`,
where it sorts before the review and runs first; a check that never ran beside a resumed
review is queued there too. The guarantees hold: a hook change's review never runs without its
audit before it, a review with an owner brief never runs without its conformance check before
it, and the review is the pass's last plan.


### The round budget

**A brief can pre-approve a small number of docs-only or merge-only rounds past a cap, and
the harness — not the coordinator — decides whether a round is one**
(`self/features/conformance-carry-forward/`; `self/tests/brief-conformance.sh` G1,
`self/tests/owner-brief-scope.sh` U4). A two-line README gap, or a base that moved, used to
cost a full round and, past whatever limit the owner had set, a stop to ask. The owner brief's
Scope section may now carry a fourth bullet:

    - **Round budget:** cap 3, extra 2.

Its two numbers, in that order, are the **cap** — the last round that needs nothing — and
the **extra** rounds past it the owner approves in advance (at most 3: "a small budget"; any
other count of numbers, a cap below 1 or above 20, or a larger extra refuses the brief at the start, as
every Scope error does — `conformance.py round-budget` prints the pair). A brief without the
bullet has no cap and nothing below applies: every round runs, as before.

Before a pass — before anything is queued or run — `run-review.sh` works out the round the
pass would be (`next_round`). At or under the cap it says nothing. Past the cap it runs only
when the round is one of the `extra` after the cap **and** everything since the previous
round's commit (`S: review round N-1` as its pass recorded it, on HEAD's first-parent line;
a round commit no pass recorded, or two under one number, leaves the round uncovered) is
docs-only or merge-only, decided commit by commit from git (`round_rework_uncovered`,
`plan-runner-roots.sh`):

- a one-parent commit is **docs-only** when every path it changes is the feature's own
  bookkeeping (`CONFORMANCE_BOOKKEEPING`, which no check's diff reads), or — left a regular
  non-executable file or deleted — a file named `README.md`, the repo's BACKLOG file, or a
  `.md` or `.txt` document in the feature's own directory. Any other file there — a
  `prototype/x.py`, a deliverable the conformance diff reads — is code, and a rework of it is
  not docs-only (`self/features/round-integrity/`);
- a two-parent commit is **merge-only** when its second parent is on the feature's base
  (`origin/<base>`, fetched as the review fetches it) and its tree is exactly what
  `git merge-tree --write-tree` makes of its two parents — a conflict resolved by hand, or a
  change slipped into the merge, is not;
- the working tree must not differ from HEAD in any other path, tracked or untracked.

A covered round prints one `round budget` line and runs with no approval. Anything else is
refused (exit 1, nothing queued or run), naming the commit and path or the spent budget. A
round past the cap that the budget does not cover is the owner's to allow: the coordinator
asks, and runs the pass again with the owner's words in `ROUND_OWNER_APPROVAL`, which the
pass prints and stamps as a `round_past_cap` line in `S/timing.jsonl` — self-reported, like a
ruling: the harness cannot tell who typed them. The classifier fails closed: a previous round
commit it cannot find, a commit it cannot read, or a git without `merge-tree --write-tree`
leaves the round uncovered. It bounds review rounds only; the security audit's own cap is
"The security audit" above, unchanged, and a docs-only round still runs every check a round
runs.

## 6. Close

    <worktree>/agentTooling/feature-close.sh [--self] <slug> [--no-push] [--allow-unclaimed "<reason>"]

The only way out of a feature, and the counterpart of `feature-start.sh`: the two bracket
a feature and nothing between them opens a PR or freezes a record. Run from the feature's
worktree, on its branch, by the coordinator or by `run-batch.sh`. No model is involved.

**It refuses unless this is the tree a clean review judged**, before anything is written —
so a refusal leaves the worktree as it was, and comes before a PR rather than after one.
It refuses a checkout that is not on the manifest's branch — `branches[0]`, which is `S`
for a local feature (the post-merge repair path is
`feature-capture.sh` from the primary, step 7), a feature no review has finished, a latest
review whose verdict is not clean (naming the escalations file and the round that would
follow), a `HEAD` that is not the stamped `head` with any commit since carrying a subject
other than the harness's own (`S: cost records`, `S: PR`, and `S: review stamps` when it
touches the feature's `timing.jsonl` and nothing else) or the coordinator's filing of the
round's non-blocking findings (`S: backlog`, a single-parent commit touching only the
repo's BACKLOG file and leaving it a regular file — the refusal names this path) or of an
owner ruling (`S: rulings`, on the same terms, touching only `S/rulings.md`), and a worktree holding a dirty
path that is not one of the harness's records — **the same reader the capture refuses on**
(`stray_paths`, `plan-runner-roots.sh`), so a half-written file inside the feature
directory is named here, before the PR, rather than by the capture after one is open.
It refuses a judged head that reaches an `S: review round N` commit no review pass recorded,
or two under one round number, naming each (step 5 → "A round is the commit its pass
recorded, never a subject").
It refuses a feature whose own README (`plans/features/S/README.md`) still matches
`templates/plans/features/TEMPLATE.md` — the title and goal paragraph, a plan-table row or
the exclusions bullet still carrying a `<placeholder>`, or a section word for word the
template's (the level and contract sections are deleted, not left) — printing each
section to fill (`analysis/manifest.py [--self] S check-prose`, the same check by hand).
A `--method hand` pull fills the same prose: its goal and its one review row. It also refuses a feature **its unpinned router built**: the session that ran the start
without `--pin`, recorded in `routing.json`, whose transcript shows it building in this
worktree (`analysis/routing.py --unpinned-builder`). **Building is work in the worktree
other than the router's own writes**: a `cwd` at or under it, or an Edit, Write or
NotebookEdit aimed under it — except one at or under the feature's `review/` or exactly
its manifest `README.md` there, which are steps 3 and 5. That session built the feature,
and unpinned, its build would be counted as routing overhead and left out of the total
this close freezes. The refusal names the transcript line that made it a builder (`cwd
<path>` or `<Tool> <path>`) and the remedy, `analysis/manifest.py [--self] S
pin-session <id>`. The manifest is a cost record, so the re-run passes and the capture
commits the pin. A router that builds should have been started with `--pin`; a router
that only routes — writing the briefs and the manifest's prose, never `cd`-ing in, with
a coordinator launched in the worktree — is never refused.

**It refuses a build no session or delegate claims while something was met in its window**
(`self/features/delegate-cost-claims/`), because the capture runs after the PR and would
otherwise freeze that build at `$0` with one warning. `analysis/capture_planning.py
--claim-check <slug>` runs the capture's own selection, writing nothing; a delegate whose
brief names the feature counts, since the capture will pin it. When nothing is claimed but
an excluded session on the branch, an unclaimed session, or an unclaimed delegate whose
brief names this feature or carries no header started in the window (one naming another
feature, or `feature: none — …`, is not this build), the close stops, printing each id with
the exact `manifest.py [--self] <slug> pin-session` / `pin-subagent` command. Pin the one
that built it and re-run; if none of them did, `--allow-unclaimed "<reason>"` lets the close
through and records the reason in the manifest's `allow_unclaimed` (`manifest.py
allow-unclaimed`), which the capture copies into `planning.json` and the report prints.
Nothing claimed and nothing met is the capture's own `$0` refusal, as before; a claimed build
passes untouched.

**In a cloud container it refuses a close whose own session is the unclaimed implementer**
(`self/features/cloud-claim-moved-cwd/`). For a feature whose fence says `profile: "cloud"`,
the same check is asked about `$CLAUDE_CODE_SESSION_ID` (`--claim-check <slug>
--own-session <id> <checkout>`): when that session began in the feature's checkout and no
orchestration record names it — the start's own pin test — and the capture would claim no
copy of its transcript, the close stops before its PR, naming the one command, `manifest.py
[--self] <slug> pin-session <id>`, whatever else is claimed. `--allow-unclaimed` does not
pass it: an implementer's session is the feature's by construction. A session that began
elsewhere — a coordinator, an orchestrator — is not asked about. Nor does a copy of the
closing session's own transcript that cannot be read pass, claimed or not: the close names
the file (exit 7) — make it readable, or, if it cannot be recovered, move it out of
`~/.claude/projects/`, knowingly losing its cost.

**In either profile it refuses over a transcript this feature could claim that cannot be
read** (`self/features/capture-unreadable-transcripts/`): bytes that are not UTF-8, a
directory where the file was — any file in this repo's own project directories, a copy of a
session the feature claims or pins (or one of that session's delegates) under any project
directory, a delegate it claims or pins, or a delegate whose brief header — read with every
bad byte replaced, since one bad byte past the first line leaves it intact — names the
feature. The capture would skip it with a warning and price
the build without it, so the claim check names each file and exits 8, claimed or not, and the
close stops with the same remedy as exit 7: make it readable, or move it out of
`~/.claude/projects/` and lose its cost knowingly. `--allow-unclaimed` does not pass it — its
reason says why a build is unclaimed, not why a file went unread. An unreadable file
anywhere else — another repo's delegate, met by the capture's scan of every project
directory for briefs naming the feature, whose header names another feature or none, or
cannot be read at all — is a `WARN:` line and the close goes on: one bad file elsewhere blocks no
close.

**It refuses a review the owner's brief does not clear** (step 5 → "The owner's brief and the
conformance check"). When the judged head's tree carries `S/OWNER_BRIEF.md` — read from git
at that head, like the audit, never the working tree, and before anything is written — it
refuses: a review report (the archived `S/review-report.md`) with no `## Acceptance` table, a
row that is not `done` (naming the row), an owner item with no row, or no `## Deviations from
the brief` section; no conformance plan with the review's NN and model in `review/complete/`;
no `S/conformance-report.md`, or one last written by anything but that round's `S: review
round N` commit (a report no review round committed is no evidence; a `S: cost records` or
`S: PR` commit may not carry it, nor change `OWNER_BRIEF.md` or `rulings.md`); an owned item the conformance
check does not mark `done` ("review says X, conformance says Y"); and an `OWNER_BRIEF.md`
that differs from the copy the `S: start` commit carried, or that `conformance.py` refuses
(two items with one id, an invalid Scope). Only **owned** items are held to any of it — an
item the brief's Scope lists as not owed or process is not — and the close does not refuse
on an owned item a ruling names: `S/rulings.md`, read from git at `HEAD`, whoever wrote it
last (a ruling with no reason, or on an id the brief does not define, is refused). In the
review's table only such an item's own row is passed over — its id alone, or its id and
title; any other row that is not `done` refuses, whatever number it opens with. The refusal
on an item names that way past it, which needs no new round.
With rulings on record the close goes on through the PR, the capture and the records commit
like any other — the cost records ride the feature's own PR — and every ruled item is listed
in the PR's `## Needs your decision` section with the conformance check's and the review's
own answer for it and the commit that last wrote the file (rule 6), which marks the title; a seeded `pr.sh` older than 8 could
not list them, so the close refuses there instead. Without an owner brief it prints
one `note` and requires nothing. It exports `CONFORMANCE_SCRIPT` and, with an owner brief,
`CONFORMANCE_REPORT` to `pr.sh`, which composes the body and marks the title (step 1 below).

**It refuses a hook change whose security audit is not clean — until the round cap**
(step 5 → "The security audit"): below `AUDIT_ESCALATED_ROUND_CAP` escalated audit rounds
the refusal names the count and the cap; at it, an audit still `escalated` lets the close go
on, and it exports `AUDIT_OPEN_FINDINGS` (the report's findings, in a temp file) to `pr.sh`.

The round it names in its banner, its refusals and its `pr_opened` stamp is the one the
closing review stamped on its own `plan_end`; the count of completed reviews is only the
fallback for a `timing.jsonl` written before every line carried its round.

Then, in exactly this order — **the order is the point**:

1. **PR.** The body is the review's report as the executor wrote it, then the Rounds table
   `analysis/report.py --rounds-md` renders — from template-version 8 recomposed by
   `conformance.py pr-body` with `## Acceptance` first, `## Needs your decision` second and
   `## Deviations from the brief` (the notes) third, and the title `[deviations] <slug>` when
   the decisions section is not `None` — which, when the
   audit round cap let the close go on, it never is: the section lists the audit's open
   findings (`AUDIT_OPEN_FINDINGS`, read by `conformance.py pr-body`; `pr.sh` itself
   is unchanged). `plans/pr.sh` pushes the branch and opens the
   PR against the manifest's `base` — from template-version 5 through
   `agentTooling/forge.sh` (`pr-find`, else `pr-open`, over `gh api` REST), whose path the
   close exports as `FORGE_SCRIPT` — or, finding it already open, **rewrites its body**
   (`forge.sh pr-edit`, from template-version 7), or skips where there is no forge CLI at
   all. The body is set on every close, not once: a round-2 close leaves the PR carrying
   round 2's report, where a copy at 6 left round 1's. A forge that is there and refuses
   is a non-zero exit, never a skip — the refresh included, when the PR is open and only
   its body is stale, which the close's warning says instead of "open the PR by hand".
2. **`pr_opened`**, stamped with that call's rc and url — the url read only from
   `pr.sh`'s lines beginning `  pr `, never from a git message that names the remote.
   `rc=0` with no url is now only a deliberate skip — no `pr.sh` seeded, or no forge CLI
   installed — never a forge that was there and refused.
3. **Capture** — `feature-capture.sh` below, which commits the cost records on the branch (the
   `pr_opened` stamp rides that commit) and pushes. Advisory towards the PR: a refusal is
   printed with the command that re-runs it.
4. **The merge request, last.** `plans/pr.sh --merge-request S` asks the forge to merge
   under `PR_AUTO_MERGE` — and only now that the capture has pushed, which is what closes
   the race the request used to run into. A refused capture skips it and the close says
   so; a seeded `pr.sh` older than `template-version: 4` has no such entry point, and the
   close says that once and skips it.

   **The close never asks the forge to merge a PR that waits for the owner**
   (`self/features/held-pr-no-merge-request/`). A PR waits when its `## Needs your decision`
   section is not `None` (`self/features/owner-decisions-section/`) — an owner ruling is
   listed there (rule 6 of the owner's brief), the audit's
   findings are open at the round cap ("The security audit"), or the review classed a
   deviation `[decide]`, left one untagged, or wrote no deviations section (rule 4) — which
   is exactly when `pr.sh`
   titles it `[deviations]`. A PR with notes only — `[note]` lines, the conformance check's
   out-of-scope files — does not wait: it is unmarked, and under `PR_AUTO_MERGE=1` the
   merge is requested. For such a PR the close calls `pr.sh --merge-request` not at
   all and prints one line instead, `  skip      the merge was NOT requested: this PR waits
   for the owner's decision (<why>) …`, where `<why>` is one or more of `ruled items`,
   `open audit findings` and `the review's deviations`. So **`PR_AUTO_MERGE=1` merges only
   unmarked PRs**. How the close knows:
   - **One decision, made by the close.** Before it runs `pr.sh` it asks `conformance.py
     hold <body> [--conformance <report>]`, with the body, the conformance report and the
     `OWNER_RULINGS` / `AUDIT_OPEN_FINDINGS` variables it is about to hand `pr.sh`. `hold`
     composes the body `pr-body` composes and reads it with the function `deviations` reads
     it with (`mark_state`), so "marked" and "held" cannot disagree. Nothing is read back
     from the forge: a title someone edited there changes nothing.
   - **Whatever `pr.sh` the repo carries.** The hold is the close's, not the hook's: a
     seeded `pr.sh` older than template-version 8, which marks nothing, or a customised one
     is held all the same, and needs no edit — the template is unchanged and its version
     is not bumped. And because a copy older than template-version 4, or a customised one,
     asks for the merge on its **open** path, the close opens a held or undecided PR with
     `PR_AUTO_MERGE` taken out of that one call's environment; an unheld PR is opened as
     before.
   - **It fails closed.** No `conformance.py` beside the script, a `hold` that fails or one
     that prints nothing is read as a PR that waits: no merge request, and a `skip` line
     saying the close could not decide.

   **The residual, stated plainly:** a session or a person can still merge a marked PR by
   hand — on the forge, with `gh pr merge`, through a tool — and nothing here prevents it.
   The harness only guarantees that it never does so itself; that an orchestrator does not
   is still `ORCHESTRATION.md` → "Rules".

Re-runnable: a second run finds the PR already open, rewrites its body from the current
report, and the capture merges into its record, carrying forward the rows it cannot reach,
and ends at the same place.

    <worktree>/agentTooling/feature-capture.sh [--self] <slug> [--no-push]

From the worktree, on the branch, by the close or by hand. No model is involved. It stamps
`session_window.to`, recovers from
their session transcripts the attempts the CLI never priced (`recover_attempts.py --for
<slug>`, reported and never fatal — a plan that ran but whose stream carried no `result`
event is otherwise recorded at `$0`), captures and reports the cost, prints every session
and subagent the capture claimed — id, how it was selected, where it was launched, cost —
refreshes `S`'s own routing record (never another feature's copy of the same router's),
pins before its capture every unclaimed delegate whose brief opens `feature: <repo>/S`
(never one another feature pins, one it excludes, or an ambiguous brief), warns about any
delegate whose brief names `S` and that no route claims, commits exactly the cost records as
`S: cost records`, and pushes the branch (`branches[0]`). Never `main`. It refuses first when anything else is
dirty in the worktree — including a **sibling feature's** record dirtied before this run,
which is somebody else's work until the annotation step makes it this run's; after that
step the same check admits exactly the slugs the annotation returned — and a capture that
refuses rolls its stamp and recovered sidecars back, so the run can be repeated. **A
second run replaces the first**: scope that grows
before the merge is another round — the rework, a re-review brief queued in
`review/incomplete/` with its stem added to `plans`, `run-review.sh` again, and the close
again, which pushes to the PR already open and rewrites its body with that round's
report — and the capture that round ends with
rewrites the record.

**`to` is stamped from evidence, and before the capture, and until the merge it is
provisional.** The bound is one second past the last instant of the sessions this
feature's `branches` and `session_window` select and of their subagents
(`capture_planning.py --last-branch-instant <slug>`, which consults no pin); with no such
session it falls back to the capture's own clock and says so in one line. Before the
merge it moves **either way** (`manifest.py set-window-to --replace`), so a re-run after
more work moves it later — which holds because the on-branch run reads its evidence with
`--ignore-to`: the `to` an earlier capture stamped does not fence the sessions that begin
after it (a later round's runner, a rework's parent), only `from`, branch, cwd and
exclusions do, up to the `from` of a later feature sharing the branch name. After the
merge the evidence reads the window as written and the bound only ever tightens. Before
the capture, because the capture splits a session several features claim by the windows
they hold it with, so a bound written afterwards freezes this feature's own record
against a window that is still open. A stamp that fails for any
reason — a fence with no `to` key, a bound that will not parse, one that would empty the
window — refuses the capture, since carrying on would record a feature with an open
window.

The frozen record covers the work up to the last capture: the coordinator's reading of the
PR and the merge click are not in it, by design.

## 7. Merge

On the forge, by the human, once the PR reads right — or by the forge itself, where the
close's merge request asked for it (step 6, `PR_AUTO_MERGE`), which it never does for a PR
that waits for the owner: a `[deviations]` PR is merged by hand, on the owner's word.
**Nothing runs after it**:
the merge is the freeze, and the next `feature-start.sh` prunes the merged worktree and
its local branch (step 2).

`feature-capture.sh` still runs from the primary after a merge, for two cases, and there
it **writes locally, commits nothing and pushes nothing** — a repair goes through a PR of
its own, which the human opens:

- **A feature merged under the old flow and never closed** — consuming repos have them.
  A plain run captures it.
- **`--recapture`**, the repair path for a merged record at the wrong number. Under it the
  stamp is `manifest.py set-window-to --tighten`, which replaces a bound already written
  only with an **earlier** one and refuses a later one, so a repair can narrow a window
  and no path can ever widen it; that one refusal warns and the capture carries on.

Neither needs the branch: a forge with delete-on-merge takes it, so with no branch left the
capture proceeds on the ancestry the branch was only ever evidence *for* — the feature's
manifest tracked in the checkout, and its `<slug>: start` commit in its history. Both,
never either; a slug that was never started refuses `nothing to capture`. A branch that is
still there but not merged is refused with the worktree copy to run instead.

`feature-close.sh` has no part here: it runs from the worktree, on the branch, before the
merge (step 6), and refuses from anywhere else — naming this capture for the repair.

## Propagate

Not a step of a feature in *this* directory — a feature of its own in each consuming
repo. A change here ships to every consuming repo on its next pull, and **each pull is a
`--method hand` feature in that repo**, so the session that performs it is routed and its
cost lands in that feature's record rather than in every capture's unclaimed residue. For
agentTooling PR `N` merged, in each consuming repo `R`:

1. **Start** — from `R`'s primary checkout,
   `./agentTooling/feature-start.sh pull-agenttooling-pr<N> --method hand` (step 2). The
   slug is always `pull-agenttooling-pr<N>`, `N` the agentTooling PR being propagated; a
   pull of several merged PRs at once is named for the newest. Add `--pin` when the
   session running the start will also run the pull (below).
2. **Pull** — `R/.worktrees/pull-agenttooling-pr<N>/agentTooling/update.sh`, the
   worktree's copy, by absolute path; in a Claude Code cloud container, where the
   container is the worktree and the start ran on the session's assigned `claude/…`
   branch, `R/agentTooling/update.sh`. It pulls onto the feature's branch and runs the
   freshly pulled `sync-plans.sh` (`README.md` → "Updating"); it creates no branch, and it
   refuses `main`, a detached HEAD and any branch no start wrote a manifest for, since a
   pull there is spend no feature counts. A branch is a started feature's when
   `plans/features/<branch>/README.md` exists (local: the branch is the slug) or, failing
   that, when exactly one tracked manifest's `branches[0]` is the branch (cloud:
   `plans/features/pull-agenttooling-pr<N>/README.md` naming `claude/…`); two such
   manifests are refused, naming both. (A copy vendored before `cloud-pull-fixes` has no
   cloud path and refuses that branch: the one pull that brings it in, from a cloud
   container, is the same two steps by hand — `git subtree pull --prefix=agentTooling
   <remote> main --squash`, then `agentTooling/sync-plans.sh`.) **In a cloud container,
   attach agentTooling to the session before the pull**: the session's git proxy serves
   only the repositories attached to it, so a session opened on `R` alone fails the
   subtree fetch from `https://github.com/ssdesai/agentTooling` to authenticate (`could
   not read Username`). Run the `add_repo` tool (claude-code-remote MCP) for
   `ssdesai/agentTooling` with read access, then the pull; on 2026-10-26 three of four
   cloud pulls of PR 90 rediscovered this. `update.sh` says so itself — one `remedy` line
   after git's error when such a fetch fails under the cloud profile. **A cloud child
   session cannot attach agentTooling by itself** (2026-11-19, the pulls of PR 169): its
   `add_repo` call is refused by the session's auto-mode permission check, even with the
   owner's OK relayed by the parent in a message. It goes through only when the owner types
   the OK in the child's own session, or when the owner has a permission rule allowing
   `mcp__claude-code-remote__add_repo`. So a parent that creates pull children tells the
   owner up front: approve `add_repo` in each child's session in the Claude app, or add that
   permission rule once before the round. `update.sh`'s `pull` line names the branch and the feature;
   its `split` line is the agentTooling sha pulled. Commit what the sync wrote, and any
   hand-merge its `DRIFT` lines ask for, on the branch. A pull that changes an audit path
   gets the security audit (below) under the same blocking / non-blocking ruling, its base
   being the vendored agentTooling version the pull replaces.

   **The trailer chain.** Before it pulls, `update.sh` prints a `chain` line: the base
   `git subtree pull --squash` will merge from is the newest commit reachable from `HEAD`
   whose message carries `git-subtree-dir: agentTooling` and a `git-subtree-split:`, and
   a forge **squash-merge** of a propagation PR keeps that commit only as text copied into
   its body — one body without the text (on 2026-10-27, mediaCore's hand-resolved pr92)
   leaves the base pulls behind the vendored tree, and every later pull conflicts on files
   upstream changed since, with no local edit anywhere. `broken` means exactly that, and
   `update.sh` repairs it before pulling: it **re-anchors** the base at the upstream
   commit whose tree `agentTooling/` already is (an `anchor` line, one no-change merge
   commit), so a repo left broken by any earlier round is repaired by its next pull with
   no step by hand. `fragile` is a squash-merging repo whose pulls still work from the
   copied text; `edited`, local edits under the prefix, re-anchored only by hand with
   `--base <sha>`. `update.sh --check` prints the same line, writes nothing, and exits 1
   on `broken` or `none`; a round runs it in each repo before the pull when it wants to know.

   **When the pull conflicts**, `update.sh` exits 1 with the merge still in progress and
   prints `conflict` (the files) and `resolve` lines. With no local edits under
   `agentTooling/` — the case `edited` would have named — take upstream's whole tree:
   `git rm -r -q -- agentTooling`, `git read-tree --prefix=agentTooling/ -u MERGE_HEAD`,
   `git commit`, then `agentTooling/sync-plans.sh`. (A per-file `git checkout --theirs`
   fails on a file upstream deleted, and a `git add` after it commits conflict markers.)
   Commit **that merge**: its second parent is the squash
   commit carrying the trailers. Never `git merge --abort` and copy files across in a
   fresh commit. The merge commit itself carries no trailer even on a clean pull; that is
   normal, not the defect. **One-time:** the pull that first brings the chain check in
   runs the repo's older `update.sh`, which has none, so in a repo already `broken` that
   one pull may still conflict; resolve it exactly this way, and every pull after it is
   checked and repaired by itself.
3. **Prose** — the manifest above the fence names the agentTooling PR and the `split`
   sha pulled, the goal is "propagate agentTooling PR `N`", and the plan table has the
   one review row (step 3).
4. **Claim the session that did it.** Every pin below is run as the worktree's copy,
   `R/.worktrees/pull-agenttooling-pr<N>/agentTooling/analysis/manifest.py`, by absolute
   path: `manifest.py` edits the manifest in the checkout its own copy sits in, and the
   manifest exists only on the feature's branch — the primary's copy, on `main`, finds
   none. Which session depends on who ran the pull:
   - the session that ran the start ran the pull too — started with `--pin`, or pinned
     afterwards with `analysis/manifest.py pull-agenttooling-pr<N> pin-session <id>`.
     Unpinned, it is a router, and a router that runs `update.sh` by absolute path never
     `cd`s into the worktree, so the close's unpinned-builder check does not see it and
     its pull would be counted as routing overhead;
   - a session launched inside the worktree (`--open`) — claimed by branch, no pin;
   - a delegate, for a round across several repos run by one coordinator
     (`ORCHESTRATION.md` → "Coordinator shapes") — its brief opens
     `feature: <repo>/pull-agenttooling-pr<N>`, and the coordinator pins it in that repo
     with `analysis/manifest.py pull-agenttooling-pr<N> pin-subagent <id>` as it spawns
     it. The coordinator is the router, unpinned, and runs each review and close by the
     worktree copy's absolute path;
   - a **cloud child session**, for a round run by a coordinator in a Claude Code cloud
     container (`ORCHESTRATION.md` → "Cloud sessions") — created with `create_session`
     and `outcome_branch: claude/pull-agenttooling-pr<N>`, and an explicit `model` — a
     pull's shape is decided, so `sonnet`, and `opus` only when it needs judgment, never
     the parent's tier by default (`ORCHESTRATION.md` → "Cloud sessions") — its brief self-contained. The
     child runs steps 1 to 6 in its own container with
     `--branch claude/pull-agenttooling-pr<N>`, and is that feature's coordinator, which the
     start pins itself (step 2). The start is run by the copy vendored BEFORE the pull, so a
     repo whose copy predates that pin is started without it: the close, run by the pulled
     copy, then refuses while the child's own session is unclaimed and names the
     `pin-session` that fixes it (step 6; humanNetworkMap's `pull-agenttooling-pr192` closed
     at $0 before it did, `self/features/cloud-claim-moved-cwd`). The parent is the router: it pins nothing in the child's repo, checks
     on the child with `get_session` and `list_events`, and archives it once its PR is
     open. It can merge a consumer's propagation PR (step 7) only if that repo is in its
     own GitHub scope: a parent whose session holds agentTooling alone cannot, and hands
     the merge to the owner as the hand-off block of `ORCHESTRATION.md` → "Cloud sessions".
5. **Review** — yes, every pull: write the brief (what was pulled, that the prefix diff
   is the upstream range and nothing else, that `sync-plans.sh --check` is clean and the
   gate green) and run `run-review.sh` (step 5). The close refuses without a clean one,
   and on 2026-09-26 it cost about a dollar per pull — less than one bad hand-merge of a
   repo-owned script found after the merge.
6. **Close** — `feature-close.sh pull-agenttooling-pr<N>` from the worktree (step 6),
   which captures the pull's cost on the branch and opens the PR.
7. **Merge** — by the human (step 7), **with a merge commit, never "Squash and merge"**:
   a squash-merge drops the squash commit that names the next pull's base, so the chain
   then rests on whatever text the squash body kept (step 2 → "The trailer chain").
   `forge.sh auto-merge` already asks for a merge commit; this is for a merge made by hand
   in the forge's UI.

After a round done this way, `feature-capture.sh`'s residue lists none of the round's
sessions or delegates, and each consuming repo's `report.py pull-agenttooling-pr<N>`
shows what its pull cost.

What a pull ships is the tracked tree, and since `self-cloud-bootstrap` that includes
agentTooling's own permission policy: a pull SHIPS `agentTooling/.claude/settings.json`
into each consuming repo. Only a session launched inside `agentTooling/` loads it — one
launched at the consuming repo's root reads its own root file and never a nested one — and
there `${CLAUDE_PROJECT_DIR}` is `agentTooling/`, where every path it names exists, so such
a session (a `--self` executor's, whose cwd is that directory) gets the self policy rather
than none. Its hook command is guarded besides: a silent no-op wherever
`${CLAUDE_PROJECT_DIR}/hooks/allow-repo-commands.sh` does not exist. The consuming repo's
own wiring at its root is untouched. A primary that held the old untracked file takes the
tracked one on the fast-forward; git overwrites an ignored file there with no migration.

**There is no weekly cost sweep any more.** Every step of it either belongs to a feature's
own capture (step 6) or is a repair somebody reaches for with a reason:

- the rate history's age, its diff against LiteLLM (`analysis/refresh_rates.py --check`,
  which writes nothing — a moved price is a `WARN`, a model the history lacks only a
  `note`, since `pricing.py` prices it live already), whether any model the corpus uses carries a tiered rate
  (`refresh_rates.py --tiers`, one line) and the corpus-wide sessions and delegates nobody has claimed are
  printed by `feature-capture.sh`, after its report and before its commit — informational,
  never a refusal;
- the frozen-record annotation (`sessions[].also_claimed_by`) runs at capture too, from
  the claims ledger, so a feature frozen before another claimed the session they share
  comes to say so without any transcript being re-read;
- the recovery of attempts the CLI never priced runs at capture, scoped to that feature,
  while its transcripts still exist;
- what is left — `backfill_usage.py`, a corpus-wide `recover_attempts.py`,
  `capture_planning.py --all`, `--recapture` — is in
  `analysis/README.md` → "Repair tools", each with the one reason you would run it.

## The three rules

1. **A session is billed to the branch of the directory it was launched in**, at every
   message, whatever it `cd`s into afterwards. A coordinator launched inside the worktree
   is on the feature's branch (`S`, or the assigned `claude/…` branch the manifest names
   in a cloud container) and is claimed by it, with no pin. One launched anywhere else — the
   primary checkout, on `main`, which reaches the worktree because the worktree sits
   inside it, or wherever a session began before the feature existed — is claimed only
   by pinning its id in the manifest's `sessions`, and its delegates only by pinning
   theirs in `subagents` — `manifest.py pin-session` and `pin-subagent`, never a hand
   edit (rule 3), the capture writing a delegate's pin itself when its brief opens
   `feature: <repo>/<slug>` for the feature (step 4); `unpin-session` and `unpin-subagent` take a pin out the same way. Never by widening `branches`. **A pin is now the exception**:
   `feature-start.sh` pins nothing unless asked (`--pin`), because the session that
   starts a feature is a router whose spend is its own category (step 2), and the
   coordinator belongs in the worktree where no pin is needed. The one pin it writes
   unasked is in a cloud container, where the session that runs the start is the
   coordinator and its transcript can record `gitBranch: HEAD` throughout: there the start
   pins that session itself when its transcript begins in the checkout (step 2,
   `self/features/start-light-path`; every copy read, `self/features/cloud-claim-moved-cwd`),
   and the close refuses while it stays unclaimed (step 6).
2. **Agents never create branches or worktrees.** No `git worktree add`, no
   `git checkout -b`, no `git branch`. `feature-start.sh` is the only way in — run from
   the primary checkout by the human or a router session, or in a cloud container by its
   session, where the start itself does any `checkout -b` — and `feature-close.sh` the
   only way out, run from the worktree on the branch, after which merging the PR is the
   last step and the next `feature-start.sh` prunes the worktree and the branch. The
   experiment harness is the one other way in for its own cells: `harness/run.sh`'s setup
   adds a cell's worktree and `--reset` moves a killed one aside, git the harness runs under
   one approved `run.sh` invocation (`harness/README.md` → "Resetting a killed cell").
   Where `hooks/allow-repo-commands.sh`
   is wired, those commands are **denied** rather than prompted for — along with
   `push --force`, `reset --hard`, `clean`, `stash`, `rebase`, `switch -c` and the rest
   of the ref-moving set — and the denial's reason is this rule (`hooks/README.md` →
   "The git shape"). A branch that `main` has moved past — a sibling's PR landed first —
   is brought up to date with `feature-sync.sh [--self] <slug>`, never with those shapes:
   it fetches `origin <base>` and merges it in an ordinary merge commit, refuses a dirty
   tree or a checkout off the started branch, and on a conflict leaves the merge in
   progress with the files named. The merge lands after any review's judged head, so it
   is a new round: the gate again, and a review scoped to the merge (step 5). The reason
   is chosen by profile (`hooks/env_profile.py`, the one module that decides it): locally it names the primary checkout and the worktree; in a
   cloud container it names the assigned branch, and the started feature and its close.
   In the cloud two more shapes are denied there that locally only prompt — switching to
   any branch other than the current one (`git switch main`, `git checkout main`, a
   commit, `--detach`), and a push whose target is not the current branch
   (`git push origin x`, `HEAD:x`, `--all`, `--mirror`, `--tags`, any deletion).
   And in **both** profiles **agents never push `main`**: a push whose destination is
   `main` — `origin main`, `-u origin main`, `HEAD:main`, `x:main`, `+main`,
   `refs/heads/main`, `--repo origin main`, a deletion (`:main`, `--delete origin main`) —
   is denied; locally its reason says work reaches `main` only through the PR
   `feature-close.sh` opens (step 6) and a human merges (step 7). Locally it is read from
   the command's words, so a bare `git push` while on `main` still prompts there; in the
   cloud that is refused too. Plain `git push`, and `git push -u origin <branch>` on any
   branch but `main`, prompt in the local profile. In a cloud container, where an unpushed
   commit is lost with the container, the hook **approves silently** one push: `git push
   [-u | --set-upstream] origin <branch>` (also behind `git -C <path inside the root>`)
   when `<branch>` is the current branch **and** a tracked manifest's `branches[0]` — the
   started feature's own branch. Any other spelling (`+<branch>`, `HEAD`, a refspec, an
   extra flag, another remote) or a branch no manifest names keeps its answer, and the
   denials above are decided first. The lifecycle scripts push that branch themselves
   at their checkpoints (steps 2 and 5), so the approval is for a hand push in between.
3. **The manifest's fence is written by the scripts, its prose by whoever authors the
   feature.** `feature-start.sh` fills the fence — with `sessions` empty, since it pins
   nothing by default — `feature-capture.sh` stamps `to`, which is provisional until the
   merge freezes it, and `analysis/manifest.py` is what edits it in between. An executor may correct the
   prose above it — a plan table that drifted, an exclusion that turned out wrong — and
   never the fence.

## Orchestration records

An orchestrator session spawns one implementer session per feature and builds nothing, so
the cost of a group of features is the orchestrator's own transcript (overhead) plus each
feature's. The **orchestration record** is `<slug>/` under `plans/orchestrations/` in a
consuming repo, `self/orchestrations/` for agentTooling's own work (`--self`): it lives in the
repo that ran it, as a feature does, never inside the vendored `agentTooling/` — a record
there is a local edit to code that ships to every repo, and its features' `report` paths
(`plans/features/<f>/report.json`) resolve against the record's own repo root, so a record in
the subtree prices them as missing. The orchestrator
writes it — `orchestration-start.sh [--self] <slug>` at the start (in the cloud with
`--branch claude/<slug>` from a detached HEAD or `main`: the start cuts that branch and
commits the record on it, `ORCHESTRATION.md` → "Cloud sessions"), `manifest.py [--self]
--orchestration <slug> add-feature …` for each feature it spawns (each started with
`feature-start.sh --orchestration <slug>`, which writes the manifest's optional
`orchestration` key), and `set-window-to now` at the end — and commits nothing else, pushing
the record on its assigned branch as a records-only PR. It is captured once, when the
orchestrator is done: `orchestration-capture.sh [--self] <slug>` prices its transcript into
`planning.json` — every file under `~/.claude/projects/` carrying the session id, merged with
each line once, so a session whose working directory moved mid-run (two files, one per
project directory) is priced whole, and a warning names each file priced — then `report.py [--self] --orchestration <slug>` writes the group report.
A record a consuming repo already has at the old place, `agentTooling/self/orchestrations/
<slug>`, is refused by every record tool when it is **stranded** — some fence lists a feature
of the consuming repo and no fence an agentTooling one — and the tool prints the move
(`git mv agentTooling/self/orchestrations/<slug> plans/orchestrations/<slug>`); it is never
read in place. Every fence of the record is read and their `features[].repo` taken together,
each name normalized (last path segment, `.git` dropped, whitespace stripped, case-folded), so
` consumer`, `consumer.git` and an origin url of it are the consuming repo. A record listing
both repos is **ambiguous** and a start of its slug is refused without the move; one whose
fences cannot be read as a record's (none, one that does not parse, a `features` that is no
list of objects each with a string `repo`) **cannot be classified**, and a start of its slug is
refused naming the file (`self/features/orchestration-classifier-gaps/`). A record there that
lists no feature of the consuming repo is agentTooling's own,
shipped with the subtree: it is never moved, the tools say so and name `--self`, and a
consumer's start of the same slug is not blocked by it. Without `--self` in agentTooling's own
checkout there is no consuming repo, so every record tool refuses, naming `--self`
(`self/features/orchestration-records-in-repo/`). The converse holds for writes: **with
`--self` in a copy vendored in a consuming repo, every tool that writes a record or a file
beside one refuses before writing** — `orchestration-start.sh --self` (either kind),
`manifest.py --self --orchestration … add-feature|set-feature|set-window-to`,
`orchestration-capture.sh --self` and `report.py --self --orchestration` — naming
`plans/orchestrations/<slug>/` and saying to run without `--self` (an agentTooling feature is
listed there with `repo=agentTooling`), because a file under the vendored
`self/orchestrations/` is a local edit to code every repo receives, which is how the stranded
records got there. Reading a shipped record with `--self` (`manifest.py … get`, the role
hook) is unaffected, and agentTooling's own checkout writes there as before; the decision is
`analysis/roots.py`'s `record_write_refusal` (`self/features/consumer-record-guard/`). The record carries the
agentTooling commit the orchestrator ran under, so an experiment comparing two versions at
the orchestrator level reads the same file.

The record is also the orchestrator's **role**: its fence's `session` is what makes the
session an orchestrator, so from `orchestration-start.sh` on the lifecycle scripts refuse to
build in it and the hook names the remedy early — a feature goes to a child session, briefed
from `ORCHESTRATOR_BRIEF.md`. The one rule is `hooks/orchestrator_role.py`, which the scripts
reach through `plan-runner-roots.sh` and the hook imports; it reads both places a record can
be — `plans/orchestrations/` (from a vendored copy only) and the vendored `self/orchestrations/` —
so a legacy record keeps its role until it is moved. `orchestration-capture.sh` and
`manifest.py --orchestration` are not guarded: they are the record's own tools. The session
itself is started from `ORCHESTRATOR_SESSION_BRIEF.md` (`plans/` in a consumer,
`templates/plans/` in agentTooling).

**A coordinator record is the same file for a different session, and is no role.** A
session that coordinates several features by delegating each to an Agent subagent
(`ORCHESTRATION.md` → "Coordinator shapes") is claimed by no feature: its delegates are
claimed by their brief headers, but its own transcript records the branch of wherever it was
launched. `orchestration-start.sh [--self] <slug> --coordinator` records it — live, or afterwards
from any session with `--session <id>`; `from` defaults to its first transcript instant —
with `"kind": "coordinator"` in the fence. That kind is **not** the orchestrator role: a
delegate's hook payload carries its parent's `session_id`, and its shell inherits the
parent's `$CLAUDE_CODE_SESSION_ID`, so a role would refuse every start, build and close its
delegates run; `hooks/orchestrator_role.py` skips it, and the reverse guard does not apply.
The skip is earned by shape, since the record is a file its own session can edit: a
`coordinator` record whose `features[]` carries a `session` or `branch` (the orchestrator's
`add-feature` shape, which `manifest.py --orchestration` refuses to write into a coordinator
record) is still a role, and every fence of a record is read, so an appended fence cannot
shadow the one the start wrote. The start also appends `<session> <slug>` to a ledger in the
git directory (`.git/agenttooling-orchestrators`), which the Edit tool cannot write, so a
record rewritten in place or deleted does not drop the role; nor does it in any clone once the
record is committed, since the role also reads each record as first committed — in both places
a record can be. A consuming repo's settings ask before any Edit under `plans/orchestrations/`
or `agentTooling/self/orchestrations/` (`hooks/wire-settings.py`); `orchestration-start.sh`
refuses a session id outside `^[A-Za-z0-9_][A-Za-z0-9_-]*$` (at most 128 characters), which it writes into the fence unescaped
(`self/features/hook-role-hardening/`).
`orchestration-capture.sh` prices the coordinator's own transcript and its own `feature:
none` delegates that no feature claims — never a delegate a feature claims or that names a
feature — and `report.py --orchestration <slug> [--checkout <repo>=<path> …]` sets that line
beside every feature it ran, in any repository (`self/features/coordinator-cost-records/`).
