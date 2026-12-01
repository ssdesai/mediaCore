# self/tests

Behavioural checks for the harness, run by `../gate.sh`. Each is a plain bash script that
exits non-zero on a failed assertion and prints one `ok`/`FAIL` line per check; none
calls a model or the network. `../PROJECT_FACTS.md` → Tests says there is no test
*runner* here — that is still true; these are scripts the gate `record`s directly.

**The gate runs these `GATE_JOBS` at a time** (4 by default; `../features/parallel-gate/`),
so a test here may be running beside any other. Each builds its world in its own
`mktemp -d`, and the gate runs each with a `TMPDIR` of its own (a directory it removes
when the check ends), so even a fixed name under `$TMPDIR` — the hook's escalation state,
`agenttooling-hook-state/` — is the test's alone. What a test must not do is write a fixed
path outside `$TMPDIR` and its own `mktemp -d` (the real checkout, `$HOME`, a port, a
lock): a test that has to is added to `GATE_SOLO_LABELS` in `../gate.sh`, with the reason,
and runs alone. None does today. `python3` run without `-B` still writes `__pycache__/`
into the checkout, which is safe concurrently (CPython writes a `.pyc` to a temporary name
and renames it into place).

**No test reads or writes the real `~/.claude`.** The seam is `$HOME`: every script here
that touches a transcript or the claims ledger exports `HOME` to its own `mktemp -d`
before calling a script under `analysis/`, and `Path.home()` — which resolves the
`~/.claude/projects/` glob, `routing.find_transcript` and `claims_ledger_path()` alike —
follows it. That now includes every script that runs `feature-start.sh`
(`feature-lifecycle.sh`, `plan-numbering.sh`), because a start derives its routing record
from the running session's transcript.

**Every sandbox that copies `capture_planning.py`, `report.py` or `manifest.py` copies
`routing.py` too.** All three import it — the first for the router predicate, the second
for the Routing table, the third for `set-window-from`'s transcript lookup — and a
missing copy is an `ImportError` in every capture rather than one failed assertion. There is no
narrower override, deliberately: one that moved the ledger alone would let a test write
the ledger under `mktemp -d` while still reading the machine's own transcripts.

**Every sandbox that copies `pricing.py` copies `rates_history.json` and
`litellm_prices.py` too**, for the same reason: `pricing.py` loads the history from its
own directory and imports `litellm_prices` at import, so a missing copy is an import
error in every script that prices anything. **And every one exports
`RATES_LIVE_LOOKUP=off`**, beside that copy: `pricing.py` prices a model the history
lacks by fetching LiteLLM's list (`analysis/README.md` → `pricing.py`, "The live
fallback"), and off is what keeps an unknown fixture model `(None, None)` and the run
offline when a test is run by hand; `../gate.sh` exports it as well. Only
`rates-history.sh` L turns it back on, per call, pointed at a local file. **Every sandbox that runs
`feature-capture.sh` also copies `refresh_rates.py` and exports `RATES_CHECK_SOURCE`** to
`fixtures/pricing/litellm-sample.json`: the capture's residue runs `refresh_rates.py
--check`, and without that seam it would fetch LiteLLM over the network
(`feature-lifecycle.sh`, `recover-at-close.sh`).

**Every sandbox that copies `capture_planning.py` copies `hooks/brief_header.py` to
`<sandbox>/hooks/` too.** The capture reads the brief header from that one definition,
found at `<its own dir>/../hooks/` (`analysis/README.md` → "The brief header"), and a
missing copy is an `ImportError` in every capture (`self/features/delegate-cost-claims/`).

**Every sandbox that copies `feature-start.sh` or `forge.sh` copies `env-profile.sh`
too, and forces the profile** (`self/DESIGN-2026-10-05-cloud-execution.md` §1). Both
source the detector, so a missing copy fails every start and every forge call; and a
Claude Code cloud container sets `CLAUDE_CODE_REMOTE=true`, which would send an unforced
start down the cloud layout. So `feature-lifecycle.sh`, `start-takeover.sh`,
`plan-numbering.sh` and `recover-at-close.sh` export `AGENTTOOLING_PROFILE=local`, and the
phases that test the cloud (`feature-lifecycle.sh` P3 and CB, `cloud-start.sh`,
`env-profile.sh`, `open-session.sh` O6) set `cloud` per call — never the machine's own
value. The tests are on `self/profile-confinement.sh`'s allowlist for exactly this.
**And `env-profile.sh` no longer decides alone**: it runs `hooks/env_profile.py` from its
own directory's `hooks/` (`self/features/review-base-and-cloud-hook/`), so every sandbox
that copies `env-profile.sh` copies the module beside it, at `<dir>/hooks/env_profile.py`
(`cloud-start.sh`, `feature-lifecycle.sh` both copies, `plan-numbering.sh`,
`recover-at-close.sh`, `session-start.sh`, `start-takeover.sh`, `env-profile.sh`'s forge
checkout; `sync-check.sh` copies all of `hooks/`) — without it the profile is empty and
every start refuses.

**Every test that runs the hook pins the profile** — `AGENTTOOLING_PROFILE` set,
`CLAUDE_CODE_REMOTE` cleared — because the hook now reads the profile (through
`hooks/env_profile.py`) and a cloud container would otherwise test the cloud silently:
`allow-repo-commands.sh` runs every case under both profiles, `hook-cloud-profile.sh` pins
per call, and `hook-escalation.sh`, `self-settings.sh` (section F)
and `propagation-pull.sh` (P5) pin `local`. Every sandbox that copies the hook's files
(`feature-lifecycle.sh`, `self-settings.sh`) copies `env_profile.py` with them.

**The four big hook tests run each case through `hook_driver.py`, not a fresh `python3`**
(`../features/gate-speed/`): `allow-repo-commands.sh`, `hook-orchestrator-role.sh`,
`hook-cloud-profile.sh` and `hook-editable-inputs.sh`. A hook call was about 77 ms, of which
about 70 ms was start-up — the interpreter, compiling the 5,700-line hook, its module-level
tables and sibling imports — and about 6,500 calls made those four tests about 17 minutes of
the gate; through the driver they take about 100 seconds. Every case is still checked with
the same expected verdict and reason, and each in its own process. Each of the four ends
with an `E2E` group that runs cases both ways — the driver and the real hook process, the
JSON on stdin as Claude Code sends it — and fails if the two print anything different.
`HOOK_DRIVER=process` in the environment runs every case the old way, as a real process.
A new hook test that makes more than a handful of calls uses the driver and adds its own
`E2E` group.

**A pipe into a quiet `grep` is written `| grep >/dev/null -F x`, never `| grep -qF x`.**
Every test here runs under `pipefail`, and `grep -q` exits at the first match: the command
feeding it, still writing, takes SIGPIPE, and the pipeline fails on the upstream exit
status even though grep matched. That was `owner-brief-scope.sh` W1e's now-and-then failure. A
`grep` that sends its output to `/dev/null` reads to EOF, so it exits with the same status
`-q` gives and the command upstream is never cut off. The redirect goes straight after
`grep` so that no argument has to be found to place it (`../features/gate-speed/NOTES.md`
lists the 173 occurrences this replaced). A `grep -q` that reads a file, not a pipe, is
fine as it is.

- `hook_driver.py` — not a test: the module the four hook tests above call through.
  `run(hook, stdin_text, env, cwd=None)` returns what `subprocess.run([hook],
  input=stdin_text, capture_output=True, text=True, env=env, cwd=cwd)` would (a
  `CompletedProcess`). It starts one server per hook file, which loads the hook once
  (`exec` of its compiled source under a module name that is not `__main__`, `sys.argv` and
  `sys.path[0]` set as `python3 <hook>` sets them), and answers each case from a `fork()`ed
  child that takes the case's environment whole, its cwd, the payload on fd 0 and fresh
  files on fds 1 and 2, calls the hook's `main()`, and exits with the interpreter's code (0,
  a `SystemExit`'s, 1 and the traceback for an uncaught exception, 120 for a failed stdout
  flush). The server is keyed by the hook's path, the `(name, size, mtime, inode)` of every
  file in its directory (a test that edits or removes a sibling gets a fresh load) and the
  case's `PYTHON*` variables, which it is started with. It falls back to the real process
  under `HOOK_DRIVER=process`, when `python3` on the case's `PATH` is not this interpreter,
  when the file is not executable or does not start `#!/usr/bin/env python3`, and when the
  hook fails to load. `parity(hook, stdin_text, env, cwd=None)` runs one case both ways
  and returns None when the exit code and stdout agree, else a line saying how they differ
  (the `E2E` groups). Depends on every environment, cwd and file read in `hooks/` being
  inside a function (true of the hook and its siblings when this was written), so the
  start-up the server does once reads nothing a case sets; a hook that read its environment
  at import would be loaded with the test's environment rather than the case's, and the
  `E2E` groups are what would show it.
- `level-sentinel.sh` — copies the runner scripts into a `mktemp -d` checkout with a stub
  `claude` (exit code from `CLAUDE_STUB_RC`) and a stub `self/gate.sh` (verdict from
  `GATE_STUB_VERDICT`), then asserts the level-sentinel contract `run-batch.sh` depends
  on: a sentinel is filed with no sidecars and the gate runs labelled; a red gate with a
  queued level-verify exits `LEVEL_PAUSE_RC` (64); a green gate files the level-verify as
  skipped and continues (D3); `run-verify.sh --up-to 08` drains `08` and not `09`; a
  `claude` exiting 64 is a failure, not a pause; `run-batch.sh` resolves the pausing
  sentinel's number and finishes; and the `LEVEL_PAUSE_NN_OUT` handshake — `run-plans.sh`
  writes the pausing sentinel's `NN` to that file, `run-batch.sh` reads it in preference
  to re-deriving the number from a sort over `auto/complete/` (asserted with that
  directory empty, so the sort has nothing to offer), and a pause that reports no number
  at all stops the batch with a message instead of running `run-verify.sh --up-to ""`.
  Its last phase replaces `run-plans.sh` and `run-verify.sh` in the throwaway checkout
  with stubs, since what is under test there is the batch's own resolution rather than
  the runners' behaviour; it is last for that reason. Depends on `plan-runner-roots.sh`
  defining `LEVEL_PAUSE_RC` and on the stub gate honouring the label contract
  (`gate-report.<label>.txt`) the real template implements.
- `tiered-gates.sh` — same scaffolding, with the stub gate's verdict read from a file the
  stub `claude` can flip green (`CLAUDE_STUB_FIX_AT=tier1|tier2`, recognised from the
  prompt's preamble) and every `claude` call's flags logged. Asserts the tier ladder
  `run-batch.sh` → `settle_level` implements: tier 1 green → no escalation, build resumes;
  tier 1 red → `NN-escalation-opus` synthesized, run on opus under `ESCALATION_BUDGET_USD`
  with the escalation preamble; red after both → exit 1, next level not built, and a
  re-run neither re-escalates nor rebuilds; a resumed batch settles a crossed level before
  its build pass, **including when `auto/incomplete/` is empty** — the ladder is owed to
  the level, not to the queue behind it, and without it a batch killed during its last
  level's level-verify reports that level's failure only at the final gate, with no tier
  in between — and a settled level is not re-settled on a re-run; `run-review.sh` stamps
  the round's `verdict` (read from the report's first line) when the cap fires *after* the
  report was written and nothing at all when it fires before — the cap banner in both the
  live report and the feature's archived `review-report.md`, appended before the copy is
  taken — and opens no PR either way,
  that being `feature-close.sh`'s; a sentinel's `expected-red:`/`defer:` lines reach
  the gate at that level only and make it green without a tier. It also copies
  `check-plans.sh` into the sandbox, so the corpus lint really runs at the head of every
  `run-batch.sh` call here rather than being skipped by that script's `-x` guard: two
  assertions pin `check-plans: 14 checks, 0 failed` in the batch output, one on the first
  build and one on the re-run that has a synthesized `NN-escalation-opus` on disk — the
  resume the lint used to block. That is why this test's fixture manifest is a real
  fenced JSON manifest declaring the stems each phase writes, with a non-empty `branches`
  and a body naming the slug in every queued plan. Depends on `run-escalation-plan.sh`,
  `run-verify.sh`'s `budget_for_plan` hook and `level_expectations` in
  `plan-runner-roots.sh`.
- `feature-lifecycle.sh` — stands up a throwaway agentTooling checkout that is a real git
  repo with a bare `origin` beside it, copies in the real `feature-start.sh`,
  `feature-capture.sh`, `feature-close.sh`, all four runners (`run-plans.sh`,
  `run-verify.sh`, `run-review.sh`, `run-batch.sh`), `stamp-timing.sh`, `forge.sh`,
  `plan-runner-{lib,roots}.sh`, `conformance.py` (without it the close cannot decide
  whether a PR waits for the owner and requests no merge — `held-pr-no-merge-request.sh`),
  `self/pr.sh`, `templates/plans/pr.sh` (outside the repo,
  as a consumer's copy) and `analysis/*.py` including `recover_attempts.py`, adds a stub
  gate, a stub setup hook and stub `claude`/`gh` on `PATH`, and drives the whole loop
  with `--self` — start a feature, refuse its stub brief, capture its cost on the branch,
  review it (which records the round's verdict and stops), close it (PR, stamp, capture,
  merge request), merge it, watch the next start prune
  it — synthesizing under a redirected `$HOME` the transcripts the captures read. The
  fixture's `templates/plans/features/TEMPLATE.md` carries real prose above the real fence
  (every close here would otherwise be refused for a README still matching its template);
  phase RP restores the real template in one worktree and asserts the refusal, naming the
  section, before any PR call, and S1n3 that the start's last lines name the review brief
  to fill and its sections; S2d2 and S6j that the refusal from a worktree's copy names the
  primary checkout's own `feature-start.sh` (standalone, and `agentTooling/feature-start.sh`
  vendored), never the worktree path under the common root. The stub
  `claude` writes the review report for the runner to read back
  (`CLAUDE_REPORT_OUT`, and `CLAUDE_REPORT_FIRST_LINE` for the verdict under test), and
  the stub `gh` remembers per branch that a PR was created — so a second close finds it
  already open the way a forge would — and records the ORIGIN branch's head at the moment
  of a `pr merge` (`GH_MERGE_HEAD_OUT`), which is how the close's ordering is asserted
  rather than assumed. The stub `gh` also answers the two REST calls `forge.sh` makes
  (`gh api -X GET|POST repos/<o>/<r>/pulls`), fails every REST call with `GH_API_RC` when
  that is non-zero, answers a POST with no url under `GH_API_NO_URL`, writes the body a
  POST sent to `GH_BODY_OUT`, and keeps **two logs**:
  `GH_ARGV_LOG`, every argv verbatim — what the forge-adapter checks read for "no `gh pr`,
  no `gh auth status`" — and `GH_LOG`, the forge-*event* log every older check reads, where
  a `gh pr …` call is its argv and a REST call is the `pr` verb it amounts to (`pr view
  <head>`, `pr create --base B --head H --title T`), so "a PR was opened against base B"
  reads the same whichever spelling opened it. The fixture's origin URL is a GitHub one
  (`FORGE_URL`), routed to the bare repo by `url.<bare>.insteadOf`: forge.sh parses
  `repos/<o>/<r>` from the configured URL while every push and fetch stays on disk, and
  `git remote get-url` — which applies `insteadOf` — still answers the bare path. Every
  capture is run from `$TMP`, outside every checkout, so nothing cwd-relative inside the
  script could reach the repo running the test. The rule under test
  (`../../LIFECYCLE.md`): for slug `S` and primary checkout `R`, branch `S`, worktree
  `R/.worktrees/S` inside the primary, every session a feature costs is either launched in
  that worktree or pinned by id, and the cost record is written on `S` before the merge. Its `project_dir` helper mangles `.` as well as `/`, as Claude Code does,
  which is what files a nested worktree's transcripts under `…-R--worktrees-S`. Asserts
  that `feature-start.sh` creates the branch and worktree off `origin/main` at
  `R/.worktrees/S` (nothing at the legacy `R-S`), leaving the primary on `main` and
  clean — `git status --porcelain` empty with the worktree nested in it, because the
  common git dir's `info/exclude` now carries `/.worktrees/` exactly once, still exactly
  once after seven more starts, every entry it already held (an unterminated last line
  included) intact, and nothing tracked touched — writes the manifest (`branches [S]`, `base main`, a `Z`
  `from`, `to` null, and **no pin**: the session that runs a start is a router, never a
  claimant) and a
  `@@TODO@@` review stub numbered `01`, whatever another feature's corpus holds
  (`plan-numbering.sh` is the rule's own test) — except under `--method hand`, whose
  brief is complete for a hand build (no line-start marker, the manifest named as its
  spec, the diff against `origin/main`, the gate) with a "Next" line saying so (S3d2–S3d4),
  and which T3 then runs as written plus one appended line — commits `S: start` with
  the routing record for that router inside the feature directory
  (`self/features/S/routing.json`, naming S in `features_started` and the router as its
  `session_id`, with nothing written beside the corpus at `self/routing/`),
  names the worktree in its "Next" block without teaching
  a chained `cd`, and
  refuses a bad slug, an existing branch, a worktree path already taken and a worktree's
  copy while creating nothing; that `--pin` restores the pin and writes **no** routing
  record, in the tree or in the `S: start` commit (S3a3–S3a4: a pinned session is never
  also a router), `--no-pin` is an accepted
  no-op and `--session` names the router with or without it; that a start **prunes** every
  worktree under `.worktrees/` whose branch is an ancestor of `origin/main` and whose tree
  is clean, deleting that branch with `git branch -D`, while a dirty merged one, an
  unmerged one, and a concurrent start's brand-new branch with no commits yet (S4g2 — an
  ancestor that has merged nothing — and S4g3, the same after `origin/main` moves past
  it) survive, as does a merged branch whose reflog no longer records its creation
  (first entry expired, or no reflog at all), each named on a `kept` line (S4g4–S4g6);
  and the bare remote's refs are untouched — including the case a
  second clone builds, where the merge happened on `origin/main` and this checkout's own
  `main` lags, which is where `git branch -d` refuses and leaves a removed worktree
  whose branch the output claimed was gone. There the first start only fast-forwards
  `main`, starts and prunes nothing, and exits 3 with the rerun command; the rerun
  prunes. A diverged `main`, a primary behind while off `main`, and a fast-forward git
  itself refuses (an untracked file in its way) are refused with nothing moved or started
  (S4h–S4n). It also asserts that `--open` runs the repo's
  `open-session.sh` with the worktree path as its only argument (a recording stub — the
  seeded script talks to Terminal.app, and `open-session.sh` in this directory is what
  runs its body) and that both copies of that script pass the path through **both**
  escaping layers before it reaches the string they hand to Terminal.app — `S5d` the shell
  quoting, `S5e` the AppleScript escaping, `S5f` that the bare single-quoted `$WORKTREE`
  of template-version 2 is gone; and that a
  `--self` start from an agentTooling **vendored** one directory inside the primary
  commits the feature directory with `agentTooling/self/features/<slug>/routing.json`
  inside it, and names that prefixed path in its output, writes no nested
  `agentTooling/.claude/settings.local.json` (`S6h`), and leaves the shipped, tracked
  `agentTooling/.claude/settings.json` byte for byte the generator's (`S6i`) — a
  second, smaller scaffold built from `$AT`'s first commit with `git archive`, since the
  main one is a standalone checkout by construction. The sandbox copies the real
  `hooks/{policy.py,wire-settings.py,allow-repo-commands.sh}`, commits the generator's
  `.claude/settings.json` as the real checkout does and ignores
  `.claude/settings.local.json`, so **S1v** can assert the start writes nothing under the
  primary's `.claude/` and prints no `settings` line, the tracked file byte for byte the
  generator's in the primary and the new worktree (`self/features/self-cloud-bootstrap/`
  removed the start's regenerate-when-missing block). Most features it later **merges** are
  started with no session id (`start_unrouted`), which is simply the cheaper fixture; the
  routed case, two features one router starts from one `main`, is **MR** below. The first **S1** step
  also asserts the printed "Next" names `feature-close.sh --self S` as what opens the PR
  and still ends at the merge — the two steps after a clean verdict, in the start's own
  last lines.
  **T1**: `run-review.sh` files a brief still carrying `@@TODO@@` to `failed/` without
  calling `claude` or the PR hook, its refusal naming the file as queued and as filed and
  the three things a brief holds (T1c2). **C1** (`capture-on-branch`, design §3.2): after a
  commit of work, `feature-capture.sh` run from the worktree commits `S: cost records`
  over it and pushes the BRANCH — the bare remote's `S` carries `planning.json`,
  `report.*`, `timing.jsonl` and the manifest with `to` exactly one second past the
  session's instant, the remote's `main` ref is unchanged, the worktree is clean and
  present, the worktree session is claimed by branch with its `cwd`; a delegate of a
  coordinator on `main` whose brief names `S` and that no route claims is **auto-claimed**
  — the capture says so, claims it as `pinned` and pushes the pin in its cost commit (C1i,
  C1i1, `../features/delegate-cost-claims/`) — while one whose brief names `S` and then
  `S-two` further down is ambiguous, left with that reason, and is the **warning** line
  naming its id, the `"subagents"` pin and the command that writes it,
  `manifest.py --self S pin-subagent <id>` (C1i2), and a sibling briefed for `S-two` is never
  **warned** about (it is named once, in the residue, which is the corpus's listing and not
  this feature's); the router's routing record, refreshed from the router transcript
  planted for it, gains a cost and rides the commit. **C3**, the residue the retired weekly
  sweep used to print (design §3.5): the capture's output carries a `=== residue ===`
  section, after `what planning.json claims` and before `=== commit ===`, holding the rate
  table's verified date, the `main` session no feature claims and the unclaimed delegates —
  and NOT the router that started `S`, whose spend is routing overhead rather than an
  unclaimed remainder — while the capture still exits 0. **C2**: a later line in the session and a second
  capture move `to` LATER, rewrite `planning.json` in a second cost commit, and meet no
  refusal or already-captured skip; before that capture C1's warned-about (ambiguous)
  delegate is pinned with the worktree copy's `manifest.py pin-subagent`, and the capture claims it as
  `pinned` under the coordinator on `main`, stops warning about it, and pushes the pin in
  its cost commit (C2f–C2i, `../features/manifest-pin-subagent/`). **N1**: a feature no routing record names captures
  with no word about routing. **V1**, a clean round
  (`../DESIGN-2026-09-17-close-and-review-rounds.md` §3 and §9): with a review edit in the
  tree, the pass commits `S: review round 1` carrying that edit, stamps a `plan_end` with
  `verdict=clean`, `head=` the sha of that very commit and `round=1`, writes exactly one
  `plan_end` and one `pass_end` (the held stamp is flushed once, and the EXIT trap adds
  none), opens no PR, pushes nothing, adds no cost commit, commits the stamps on their own
  as `S: review stamps` touching `timing.jsonl` alone so the round ends on a clean tree
  (V1h–V1i, `../features/rates-haiku-live-warning/`), and names
  `feature-close.sh --self S` as the next step.
  **UB** (`../features/delegate-cost-claims/`): that feature's build is claimed by
  nothing while C1's coordinator, an unclaimed `main` session, started in its window, so
  the close refuses before any PR call with nothing written, naming that session's exact
  `manifest.py --self <slug> pin-session <id>` and `--allow-unclaimed`; UBa2 holds
  `feature-close.sh`'s `CLAIM_CHECK_UNCLAIMED_RC` equal to `capture_planning.py`'s
  `CLAIM_CHECK_UNCLAIMED_EXIT`; and `--allow-unclaimed "<reason>"` lets it through, writing
  the reason to the fence's `allow_unclaimed` (UBe).
  **UO** (`../features/cloud-claim-moved-cwd/`; beside UC, the fixture copying
  `coordinator_check.py` for it): a feature whose fence says `profile: "cloud"`, closed by
  a session that began in its checkout with every line `HEAD` and no pin, is refused before
  any forge call naming `manifest.py --self <slug> pin-session <id>` (UOa–b), on
  `CLAIM_CHECK_OWN_UNCLAIMED_RC` equal to `capture_planning.py`'s
  `CLAIM_CHECK_OWN_UNCLAIMED_EXIT` (UOc); `--allow-unclaimed` does not pass it and records
  nothing (UOd); a closing session that began elsewhere draws no such refusal (UOe); pinned
  but with a second copy of its transcript that is not UTF-8, the close refuses naming that
  file, `--allow-unclaimed` or not, on `CLAIM_CHECK_OWN_UNREADABLE_RC` equal to
  `CLAIM_CHECK_OWN_UNREADABLE_EXIT` (UOh); pinned,
  the close runs through silent about it and the capture selects it `pinned` (UOf–g).
  **UU** (`../features/capture-unreadable-transcripts/`; beside UO): UOh's shape on a fence
  whose profile is `"local"`, no `--own-session` asked — a session claimed by branch whose
  second copy under another project directory is not UTF-8 — is refused before any forge
  call naming that file, `--allow-unclaimed` or not, recording no reason (UUa–b), on
  `CLAIM_CHECK_UNREADABLE_RC` equal to `CLAIM_CHECK_UNREADABLE_EXIT` (UUc); an unreadable
  file of an unclaimed session in the repo's own project directory refuses too (UUe); with
  those gone the same close runs through and opens its PR (UUd) while an unreadable
  delegate transcript under another repo's project directory is named in a `WARN:` line
  only (UUf).
  **T3**: a brief that merely mentions the marker mid-line runs; its feature has
  no session, so — let through by UB's `--allow-unclaimed` — the CLOSE's capture refuses — the close exits non-zero with the
  `feature-capture.sh --self <slug>` re-run command, the PR is open all the same, no merge
  is ever requested (the record is not pushed, which is the whole reason for the order),
  and `to` is rolled back to null.
  **T4**, where the forge refuses: with every REST call failing (`GH_API_RC=1`), the review
  pass makes no forge call at all and commits its own round, then the close's `pr.sh`
  exits non-zero and opens nothing — no `skip`, the `gh auth status` probe that made one
  being the defect cloud-close removed — `pr_opened` carries that rc and **no url**
  (T4g), nothing probed `auth status` or called `gh pr` (T4h), and the capture still
  commits `<slug>: cost records` over the round's commit, leaving a clean worktree with no
  "capture exited" line. **T5**: with its brief written into the feature's
  `review/incomplete/` on the primary first (asserted present, and the write silent on
  stderr), the review runner invoked from the primary on `main` commits nothing, says it is on the feature's base and left the output uncommitted, leaves the
  primary's work in progress where it was, and touches no forge and no capture.
  **P1**: `pr.sh` honours `FEATURE_BASE`, refuses on the base branch, and both copies carry
  identical logic below their REPO-SPECIFIC line and never `checkout -b`; with
  `FORGE_SCRIPT` naming no adapter it exits non-zero having committed nothing and asked
  the forge nothing (P1f–P1g). **P2**,
  `PR_AUTO_MERGE` behind the second entry point: the OPEN path makes no `pr merge` call
  even with it set, `--merge-request` with it set makes exactly one `pr merge … --auto`
  asking for `--merge` and never `--squash` (the prune and the post-merge capture both
  decide "merged" by ancestry, which a squash merge never gives) and opens no PR of its
  own, `--merge-request` with it unset exits 0 saying nothing was requested, `self/pr.sh`
  makes no call even with it set, and both copies read `template-version 7` (the body
  refreshed through `forge.sh pr-edit`, at or past the 4 the merge request needs).
  **P3**, that merge request per profile (`../features/execution-profiles/`): under
  `AGENTTOOLING_PROFILE=cloud` it exits 0 and logs exactly one `ccr auto_merge
  repos/<o>/<r>/pulls/1/ccr/auto_merge merge_method=merge` (the stub `gh` logs the PUT that
  way) with no `gh pr`, `auth status` or squash anywhere in the argv log; under `local` it is
  `pr merge https://example.invalid/pr/1 --auto --merge --delete-branch`, the url `pr-find`
  found; and a forge whose `pr-find` fails (`GH_API_RC=1`) is a warning, exit 0, with no
  merge call. The stub's `pr merge` resolves a url to the branch checked out in its cwd,
  since every PR it opens shares one url, so X2's origin-head record still names the
  feature's branch.
  **X1**, the close's refusals, each asserted to come before any `pr create`: from the
  primary (not on the feature's branch), on a feature no review has finished (naming
  `run-review.sh`), after a commit whose subject is not the harness's own follows the
  judged head (naming its short sha), and after a commit under the `S: review stamps`
  subject that touches more than `timing.jsonl` (X1f, naming its sha). **X4** is the fourth, and the one that used to be the
  capture's alone: an untracked `NOTES.md.tmp` inside the feature directory is not a cost
  record, so the close names that path, the forge stub's log is empty (not merely free of
  `pr create` — nothing was called at all), the refusal says nothing was written and no PR
  was opened, and the same close exits 0 once the file is gone, which is what keeps the
  assertion from passing for some other reason.
  **V2**, an escalated round: the pass still exits 0, `plan_end` carries
  `verdict=escalated` and `round=1`, the report is copied byte for byte to
  `escalations/<stem>.md` and rides the `review round 1` commit, no PR and no capture run
  and the branch is never pushed, the output names the brief and the next round's steps
  (`set-plans` included), and the close refuses naming that file. **V3**: a report whose
  first line carries no verdict stamps `verdict=unreadable`, says so, writes the brief and
  is refused by the close exactly like an escalated one — fail closed.
  **RD**, rounds across a rework: round 1 escalates, a by-hand
  `stamp-timing.sh … checkpoint` during the rework reads `round=2` (computed fresh, with
  nobody passing it), a second brief at a cheaper model (`NN+1-review-sonnet.md`) comes
  back clean with `round=2` on its stamps and a `review round 2` commit, and the close then
  succeeds — opening the PR, committing the records, stamping `pr_opened` with `round=2`,
  the round that closed, and requesting no merge because `self/pr.sh` keeps auto-merge off
  whatever the environment says. **X2**, the close's order and the race it closes: with the
  template `pr.sh` committed on the branch and `PR_AUTO_MERGE=1`, `pr create` precedes
  `pr merge`, the cost records are committed and pushed, `pr_opened` carries the PR url and
  rides that commit, **the origin head recorded at the `pr merge` call is already the cost
  commit**, there is exactly one merge request, and the last lines name the PR and the
  merge. **X3**: a second close run exits 0, finds the PR already open and opens no second
  one, and ends with one record, the cost commit on top and a clean worktree; it rewrites
  the open PR's body with exactly one PATCH (X3d, which the stub `gh` logs as `pr edit
  <n>`); and a third close whose PATCH alone is refused (`GH_PATCH_RC`) still exits 0,
  warning that the PR at its url is open with a stale body — never "open the PR by hand" —
  and stamps `pr_opened` rc 1 with that url (X3e–X3f); and a close whose `pr.sh` push is
  refused by a `git` wrapper ahead on `PATH` (`git push …` with no `-C` only, so the
  capture's push goes through), printing `error: failed to push some refs to '<https
  remote>'`, says "open the PR by hand", never "with the PR open at", and stamps
  `pr_opened` rc 1 with no url — the close reads a url only from `pr.sh`'s `  pr ` lines
  (X3g–X3h).
  **X5** is the consuming repo that never hand-merged the version-4 edits: a fixture
  `pr.sh` built from the real template with its `# template-version:` line rewritten to 3,
  committed on the branch, drives the close's skip branch — it names 3 and the 4 it needs,
  the forge log holds exactly one `pr create` and no `pr merge`, the cost records are
  committed all the same, and the close exits 0.
  **RC** is where the close's round comes from: a round-2 review whose budget cap fired
  after it wrote a clean report (the stub's `CLAUDE_STUB_BUDGET_CAP`, with the previous
  round's report removed first so `report_fingerprint` sees this round's as new) is filed
  to `review/failed/`, so `review/complete/` still holds one plan while the `plan_end`
  carries `verdict=clean`, `round=2` and the head it judged — and the close's banner and
  its `pr_opened` stamp both say 2, where the completed count would have said 1. **RF** is
  the fallback beside it: with `round` stripped from every `plan_end`, the same close says
  1, which is that count.
  **RB** is a router that built its feature (`../features/router-built-pin/`). A session
  starts a feature unpinned through `start_as`, so the start writes its routing record.
  The feature is reviewed clean, and then that router's transcript gains a line whose
  `cwd` is the worktree. The phase asserts:
  - the close exits non-zero, naming the router, `pin-session <id>` and the evidence
    (`cwd <worktree>`, the line that made it a builder), with no forge call and the
    worktree's `HEAD` and status unchanged;
  - `manifest.py pin-session` puts the id in the fence's `sessions`, and a second
    `pin-session` of the same id leaves the file byte-identical;
  - the same close then exits 0, and the pin is in the `S: cost records` commit.
  **CB, CC, CD, F and X6** are cloud-close's (`../features/cloud-close/`,
  `../DESIGN-2026-10-05-cloud-execution.md` §2 and §5), the last blocks of the file:
  - **CB**, a close on a manifest whose `branches[0]` is `claude/<slug>` — the cloud
    shape, built by hand: the checkout switched to that branch, the fence rewritten
    (`set_fence_list`), the session transcript carrying it. Its first close runs under
    `AGENTTOOLING_PROFILE=cloud` (execution-profiles; design §5's first assertion), the
    rest under the file's `local`. The close exits 0, POSTs
    `repos/lifecycle-owner/agentTooling/pulls` with that head, base `main`, the slug as
    title and the review report as body (read back from `GH_BODY_OUT`), stamps `pr_opened`
    rc 0 with the url, commits `S: cost records` on `claude/<slug>` and pushes **that**
    branch while nothing named after the slug reaches the origin, and calls neither `gh
    pr` nor `gh auth status`; a re-run finds the PR by `pr-find` and POSTs nothing; and on
    a checkout of the slug-named branch the same close is refused, naming
    `claude/<slug>`, before any forge call (CBj–CBk).
  - **CC**, the capture on that manifest: on the branch it names `claude/<slug>` as its
    mode and pushes it; and, last in the file, after merging it into `main`, removing the
    checkout and deleting both local branches, `--recapture` from the primary finds
    `origin/claude/<slug>` as the merged ref (CCc).
  - **UC**, the cloud shape of an unclaimed build (`../features/delegate-cost-claims/`): on
    `claude/<slug>` under `AGENTTOOLING_PROFILE=cloud`, a coordinator outside any repo
    whose implementer's brief has no header — the close stops before any forge call,
    naming that delegate's `pin-subagent` command (UCa–UCb); with a second delegate briefed
    `feature: agentTooling/<slug>`, the close's check counts it as claimed ("would pin"),
    the PR opens, and the capture pins it itself, the pin riding the cost commit pushed to
    `claude/<slug>`, `planning.json` claiming it as `pinned` and the headless one not at all
    (UCc–UCe).
  - **CD**: a fence whose `branches` is `[]` reads as the slug — on-branch mode on `S`.
  - **F**, `forge.sh` on its own, copied to the root of throwaway checkouts: https with
    and without `.git`, `ssh://` and scp-style origins (with and without `.git`) all ask
    for the same `repos/<o>/<r>/pulls` (F1); a local-path origin and no origin are
    refused non-zero with no forge call (F1e–F1f); `pr-find` prints nothing on a miss
    (asking `head=<o>:<branch>`, `state=open`) and the url on a hit (F2); `pr-open` POSTs
    head, base and a title with spaces and `$(…)` in it, and sends the body file's bytes
    with quotes, `$(…)` and backticks unexpanded (F3); `GH_API_RC` fails both verbs
    non-zero with no url, a missing body file fails before any POST, and a POST answered
    with no `html_url` (`GH_API_NO_URL`) fails `pr-open` non-zero (F4); no verb, an
    unknown one and too few arguments exit 2 (F5); and none of those calls was `gh pr`,
    `gh auth status` or GraphQL (F6).
  - **X6**, a consuming repo still at template-version 4: `fixtures/pr-v4.sh` committed as
    the feature's `pr.sh` is driven by the close exactly as before — `gh pr create` against
    `main`, the url stamped with rc 0, the merge requested once, the records committed.
  **B1/B2**, `run-batch.sh` ending a round: over empty build and verify queues (a clean
  no-op) a clean review makes it call the close — `pr create` seen, the record written and
  committed — and say so, while an escalated one exits 1 with no PR, no record, and the
  rework brief's path printed. **M1**: merging `S` into the remote's `main` and starting another feature
  prunes `S`'s worktree and local branch and pushes nothing. **MR** is the merge the
  routing record used to break (`../DESIGN-2026-09-18-ledger-and-routing.md` §1): one
  router session starts two features off the same `main`, the second **before** the first
  merges — so the two records differ in `features_started` and `captured_at`, which is
  what made them a conflict — and both merge in turn with no conflict and no unmerged
  path, `main` carries a `routing.json` inside each feature directory, and
  `report.py --all`'s Routing table holds exactly one row for that router naming both
  slugs. Started after the first merges it would assert nothing: `main` would already
  carry the file. RED before the record moved, with the second merge exiting 1. **R1**: `--recapture` from
  the primary after the merge, with a later instant in the evidence, refuses to widen
  (manifest `to` unchanged, "never widened"), commits nothing and leaves the remote's refs
  byte-identical; with a hand-written later bound it tightens onto the evidence
  (`old -> new`), writes locally, commits nothing, pushes nothing, and says to open a PR.
  **L1**: a feature in the legacy sibling layout `R-S` (moved there by
  `git worktree move`), merged and never captured, captures from the primary — its
  session claimed by branch with its `cwd`, `to` stamped, nothing committed or pushed.
  **C3a2**: the residue also carries `refresh_rates.py --check`'s result against
  `fixtures/pricing/litellm-sample.json` (`RATES_CHECK_SOURCE`), which differs from the
  seeded history with a moved price — a `rates` line naming `claude-opus-5-5` and a
  `WARN` naming `refresh_rates.py` — while the capture still exits 0. (A diff of only new
  models prints a `note` instead; its exit code is asserted by `rates-history.sh` H11.) **C3a3**: and exactly one
  `tiers` line, in one of the two summary wordings `refresh_rates.py --tiers` ends on.
  **C4**: with the sandbox's own `analysis/rates_history.json` rewritten to an ancient
  `checked` (restored immediately after), a capture warns in its residue that the
  rate history is stale and still exits 0 — every figure depends on that history, and one
  nobody re-checked is not a reason to leave a feature uncaptured.
  Its **W** phases are where `session_window.to` comes from
  (`self/features/claim-window-precision/README.md`, item 1). The fixture moves the
  feature's `from` back to a fixed instant with `set_bound` — a local helper that rewrites
  one bound inside the manifest's last fence, by hand because two of the shapes it needs
  are exactly what `manifest.py` refuses to write — and plants a branch session running
  `12:00:00.700` to `12:45` at a fixed date hours earlier plus, under it, a delegate that
  ran on to `13:00:00.700`. That fixture is what lets **W1** assert one exact `to`
  (`13:00:01Z`) carrying three separate facts: it is the DELEGATE's last instant +1s, not
  the parent's, so the subagent walk in `last_branch_instant` cannot be deleted silently;
  it is at second resolution though the evidence carried milliseconds, so the
  `replace(microsecond=0)` truncation cannot be dropped silently (an untruncated
  `13:00:01.700000Z` parses everywhere and would fail nothing else); and it carries a date
  a bound stamped at capture time could never equal. W1 also asserts that both the session
  and the delegate are still captured under the now-exclusive bound. **W7**: on the branch
  a hand-written `to` LATER than the evidence is moved EARLIER onto it — before the merge
  the bound moves either way (C2 is the other way). **W8** is the later direction after a
  capture (SPEC "Round 4"): a second branch session that BEGINS after the stamped `to`
  (`14:00`–`14:30:00.700`) is evidence on a re-capture on the branch, which moves `to` to
  `14:30:01Z`, printing `old -> new`, and prices that session too (W8a–b) — red before
  `feature-capture.sh` passed `--ignore-to`, when the stamped `to` fenced its own
  evidence; `--last-branch-instant --ignore-to` stops that open bound at the `from`
  (`13:30`) of an untracked successor manifest sharing the branch, removed straight after
  (W8c); the late session is then disowned by a hand-written `exclude_sessions` (a local
  `set_excluded`; deleting its transcript would make the re-capture refuse a priced session
  gone missing) and the branch capture is back on the W1 evidence (W8d); after the merge,
  with the exclusion lifted, a post-merge `--recapture` leaves the merged `to` alone and
  prints neither `never widened` nor the later bound — it never even offers it (W8e–g).
  The session is excluded again before W3, whose bounds are the W1 evidence. **W2** gives a feature nothing but a
  pinned session off the branch and in another checkout: no branch-selected session, so
  the capture falls back to its own clock and prints the `no branch session` line.
  **W5**: a capture over a fence with no `to` key at all (so `set-window-to` fails for a
  reason that is not a refused widen) must refuse, name what `set-window-to` printed
  rather than a widen it never attempted, write no `planning.json` and commit nothing,
  leaving the worktree clean. Its feature is given a real branch session on purpose —
  without one the capture would refuse anyway and the assertion would pass whatever the
  stamp did. After the window feature merges: **W3** moves its bound later by hand and
  pins that `--recapture` from the primary tightens it back onto the evidence, printing
  `old -> new`. **W4** is the refusals, and their exit codes: `set-window-to --tighten`
  with a LATER instant must leave the fence byte-identical, name both bounds, and exit
  **3**, the widen refusal's own code — the exit code matters because the capture
  continues past that one and only that one, and asserting merely "non-zero" would pass
  vacuously under an unimplemented `--tighten`, where argparse exits 2; the bound it
  already carries is asserted to be a no-op rather than a refusal; and a bound at or
  before the fence's `from` — an empty window, which every other feature's split would
  then drop — is refused as a plain exit 1, naming both, with the primary left clean by
  all four. **W6** is the reason the exit code is asserted at all: the tolerated code is
  written down twice, `WIDEN_REFUSED_EXIT` in `manifest.py` and `WIDEN_REFUSED_RC` in
  `feature-capture.sh`, since bash cannot import it, so a drift between them would turn
  every declined widen into a refused capture. It moves the bound to `12:30` by hand —
  between the session's first line and its last, the one shape from which the evidence
  widens rather than tightens, which is why the W1 fixture carries that middle `12:45`
  line — and asserts the `--recapture` warns, captures anyway and leaves the published
  bound where it found it. **A1**, the frozen-record annotation at capture (design §3.5):
  two features pin the same session, the first is captured and merged so the second's
  branch carries its frozen record, and capturing the second writes `also_claimed_by` onto
  that record — every other byte of it identical, asserted over the whole record with the
  key stripped — regenerates the first feature's `report.json`, names the record it
  annotated in its output, and commits both with its own cost records, leaving the
  worktree clean. **A2** is the other side of that admission, and the reason it is an
  argument rather than a rule: the same sibling's `report.md` dirtied by hand *before* the
  run — nothing the annotation touched — refuses the capture by name and leaves that one
  path as the only dirt, where it used to be neither refused nor committed and the branch
  was pushed dirty. No model, no network. A missing script fails its own
  assertions loudly rather than aborting the run, the convention `cost-recovery.sh` uses.
  Depends on `plan-runner-lib.sh` refusing the `@@TODO@@` marker and writing `pass_end`
  once (`stamp_pass_end`), on `run-review.sh` committing the pass under pr.sh's own subject
  and then running `feature-capture.sh` after `pr.sh` and the two stamps, and on its
  `capped_after_report` branch stamping a verdict from a report it can prove this pass
  wrote, on `feature-start.sh` writing the `info/exclude` entry, numbering the review stub
  `01` and printing the close and then the merge as its last steps, on `feature-close.sh`
  reading its round from that stamp and refusing on `stray_paths` with no sibling admitted,
  on `plan-runner-roots.sh` owning that reader and `stray_labels`, on `feature-capture.sh`
  choosing its mode from the checked-out
  branch and printing its `=== residue ===`, `=== annotate ===` and `=== commit ===`
  banners, on `capture_planning.py`'s `--list-subagents --unclaimed --for`,
  `--list-sessions --unclaimed` (router exclusion included), `--annotate-frozen`, its zero
  refusal and its `--last-branch-instant` (including the subagent walk and the whole-second
  truncation), on `routing.py --refresh-for`, on `pricing.RATES_VERIFIED` being the
  `checked` of the `rates_history.json` beside `pricing.py`, which the fixture can rewrite,
  on `refresh_rates.py --check` honouring `--source` (fed through `RATES_CHECK_SOURCE`), and on `analysis/manifest.py`'s `init`,
  `get`, `claimed` and `set-window-to [--tighten|--replace]`.
- `verdict-readers.sh` — the only test here that calls `plan-runner-roots.sh`'s round
  readers, and (since round 2) its stray-records reader, **directly**: it sources the file,
  points `FEATURES_DIR` at a `mktemp -d` corpus of its own for the round readers, and sets
  `REPO_DIR`/`FEATURES_LABEL` by hand for the stray phase — the globals
  `report_verdict`, `latest_review_plan`, `completed_review_count`, `next_round`,
  `stray_paths` and `stray_labels` read (a whole fake checkout for `resolve_roots` to find
  would buy nothing else). Everywhere else these run through a lifecycle, where the
  report's first line is always one of two exact strings, every stem is one width, and
  every caller of `stray_paths` calls `stray_labels` first, so four rules they implement
  are otherwise unasserted and a "simplification" could delete any of them silently.
  Asserts: `Verdict: clean` and `Verdict: escalated` read as
  themselves; a report whose FIRST LINE is prose reads `unreadable` though its body says
  `Verdict: clean` — the defect a `grep` would ship, since a real report says both words
  all through its prose; `  VERDICT:  CLEAN ` with a trailing `\r` reads `clean`, the case
  folded and the space trimmed *before* the prefix is matched; an unknown verdict word and
  a missing file read `unreadable`; with `98-review-opus.md` and `101-review-sonnet.md`
  both in `review/complete/`, `latest_review_plan` returns `101-review-sonnet` (lexically
  the 98 would win, which would hand the close the earlier round's verdict); a stem in
  `review/failed/` — a review capped after writing its report — is returned by
  `latest_review_plan` and is *not* counted by `completed_review_count`, with `next_round`
  the count plus one; an `08` stem neither wins nor aborts the reader on octal (`10#`); a
  `.progress.md` beside a plan is neither read nor counted; and an unknown slug is empty
  rather than an error. Its **stray reader** phase (round 2's escalation,
  `self/features/lifecycle-records-and-numbering/escalations/01-review-opus.md`) asserts
  that `stray_paths`, called with no prior `stray_labels` call so
  `FEATURE_REL`/`FEATURES_REL`/`STRAY_SLUG` are genuinely unset, returns
  non-zero and names `stray_labels` on stderr — RED against the pre-round-2 reader, which
  instead let `set -u` kill the command substitution's subshell with an "unbound variable"
  message naming no function at all; that after `stray_labels x <checkout>` derives the
  labels for a `--self`-shaped checkout, the identical input returns 0 and reports the
  path as stray (it is nobody's cost record); that a `planning.json` path under the
  same feature directory returns 0 and reports nothing; and (**S7/S8**) that this
  feature's own `routing.json` is a cost record like the rest while a sibling's copy of
  the same router's record is stray — the routing record is a `COST_FILES` entry inside
  the feature it links now, and `ROUTING_REL`, the fourth label, is gone with the
  directory it named. No model, no network, no git. RED
  until `report_verdict` folded and
  trimmed the line before matching it (`self/features/lifecycle-records-and-numbering/README.md`,
  slice A2), and, for the stray phase, until `stray_paths` checked its four globals before
  its loop instead of trusting `set -u` (round 2).
- `capture-from-worktree.sh` — a real git repo `R` with the analysis scripts committed in
  it and a real `git worktree add R/.worktrees/S` (plus a second worktree for another
  feature), so the worktree carries its own copy of `capture_planning.py`, and under a
  redirected `$HOME` four transcripts: one launched in the worktree on `S` with a
  delegate, one in `R` on `main` unpinned, one in `R` on `main` pinned in the manifest's
  `sessions`, and one launched in the other feature's worktree on `S`. Asserts
  (`self/DESIGN-2026-09-16-lifecycle-restructure.md` §3.2, §4) that `roots.session_root`
  from the worktree's copy is `R`, not the worktree; that a capture run from the worktree's
  copy exits 0 and writes `planning.json` into the worktree's corpus and none into `R`'s;
  that it claims the worktree session by branch with its `cwd` and its delegate with it,
  the pinned primary session as `pinned`, and neither the unpinned `main` session nor the
  other worktree's; that `--last-branch-instant` from the worktree's copy is the delegate's
  last instant + 1s; and that `--list-sessions` from it lists the sessions filed under `R`'s
  own project directory as well as the worktree's. F1 and F7 were RED until
  `session_root` followed a worktree's `.git` file to its primary (`worktree_primary`).
  F8–F9 are the yield rule's manifest scan from the worktree's copy
  (`../features/unpin-and-yield/`): a pin on the worktree delegate in the other worktree's
  `plans/features` — the other corpus — yields nothing (F9), and one in its
  `self/features` yields the delegate to `agentTooling/other-feat`, out of `subagents[]`,
  on a recapture the frozen guard does not refuse (F8). RED until `corpus_copies`.
  Copies `routing.py` with `capture_planning.py`, per the rule above. No model, no network.
- `routing-record.sh` — `session-share.sh`'s scaffolding (copies of
  `analysis/{pricing,roots,transcript,capture_planning,report,routing}.py` in a throwaway
  agentTooling checkout with a bare `mkdir .git`, transcripts under a redirected `$HOME`)
  asserting the routing record (`self/DESIGN-2026-09-16-lifecycle-restructure.md` §3.4,
  `self/DESIGN-2026-09-18-ledger-and-routing.md` §1).
  A router transcript carrying two `feature-start.sh <slug>` Bash tool calls — built with
  `bash_tool_line` from `fixtures/transcripts/build-transcript.sh` — yields both slugs
  with the instants of their own calls, unioned with the slug being started now (whose
  `at` is null, its call not yet flushed), plus `launched_in`/`git_branch` from the
  transcript's `cwd`/`gitBranch`, its first and last instants, their span, and its cost
  through `pricing.compute_cost` — written to `self/features/<slug>/routing.json`, the
  directory of the feature being started, with nothing at the legacy `self/routing/`;
  `captured_at` equals `ended_at`, because it is the
  content's as-of instant rather than the wall clock, which is what makes a second write
  **byte-identical** and is what latest-wins ranks by. A session with no
  transcript still writes a record (current slug, null figures, a warning on stderr) and
  never refuses. Router detection is pinned from all three sides: `--list-sessions
  --unclaimed` drops the two routers and keeps a `main` session with no such call, a
  session on a feature branch that has one, one launched in a worktree, and one whose only
  mention of the script is `grep -n x feature-start.sh hooks` — naming the file is not
  running it, though `hooks` would pass the slug pattern — while a call at command position
  behind `&&` and `bash` still counts as a router, and a plain
  `--list-sessions` keeps them all. **R4i and R10 pin that the slug is on the start's own
  line** (`self/DESIGN-2026-09-18-minutes-slug-and-quoting.md` §2). R10 calls
  `routing.slug_of_start_command` directly, because which LINE a slug came from is
  invisible from any record but by its absence: a start with no slug on its line yields
  `None` rather than the next line's first word, a `\`-continued start yields its slug, a
  `--base x` before the slug does not become one, and a non-start line is never read for a
  slug at all. R4i is the same rule from the outside — a `main` session in the primary
  whose only `feature-start.sh` call carries no slug started no feature, so it is **not** a
  router and stays in the unclaimed listing, where before it was a router that had opened a
  feature called `ls`. Its fixture passes `\n` as a JSON escape through `bash_tool_line`,
  so the command really is two lines. And `report.py --all` renders the Routing table with
  each started slug beside its frozen total and the routing fraction — **one row** for the
  router whose record three feature directories hold — while
  `report.py <slug>` prints `routed by` with the other slugs for a routed feature, read
  from that feature's own copy, and nothing extra for an unrouted one. **R6** is the
  capture's refresh, `routing.py
  --refresh-for <slug>`: after the router's transcript grows a later start, that slug's
  record is rewritten (the new slug present, `ended_at` moved) and its path
  printed, the slug the transcript never carried is kept with its null `at`, a second
  refresh is byte-identical, a slug with no record prints nothing, and a record whose
  transcript is gone is left byte-identical with a warning naming the session.
  **R7** is the point of the location: that refresh leaves the other two features' copies
  of the same router's record byte-identical, with a third assertion that the refreshed
  copy really did change so the first two cannot pass vacuously. **R8** is
  `load_records`, called directly because what it decides is invisible from any renderer
  but by its absence: one record per `session_id`, the copy with the latest `captured_at`,
  and on an equal `captured_at` the copy naming more features (a hand-written copy holding
  none is the loser). **R9** is `--migrate`: a legacy record naming two slugs lands in both
  feature directories and its file is deleted, one printed line per move; a target already
  holding a record captured as late or later is skipped rather than overwritten and its
  legacy file still goes; a slug with no feature directory is skipped and no directory is
  created for it; a record no slug of which has a directory is KEPT, since deleting it
  would destroy its only copy; an emptied legacy directory is removed; and a second run
  over a corpus with none exits 0, prints nothing and changes no byte under the features
  root (asserted with `diff -r` over a copy). **R11** is one owner per session
  (`../features/shell-write-rewrite/` part 2): a hand-written record for a third router,
  pinned in the `sessions` of a *different* feature's manifest, has no row in the Routing
  table, leaves the `routing overhead $X` figure exactly what it was before the record
  existed (so the fraction counts only the unpinned routers), is named in one `--all` line
  with the pinning slug, drops the pinned-out feature's "routed by" line while an unpinned
  router's stays, and is byte-identical afterwards; both features' `report.json` totals
  are their own, and `load_records` still returns the record — the skip is the readers'.
  **R12** is `routing.py --unpinned-builder`, the predicate `feature-close.sh` refuses on
  (`../features/router-built-pin/`). Each case is a hand-written feature whose routing
  record names its own router, launched in the primary, with a `tool_line` helper that
  writes one `tool_use` block. **Building is work in the worktree other than the
  router's own writes** (`../features/router-brief-writes/`): a write at or under the
  feature's `review/` there, or exactly its manifest `README.md`, does not count. A
  builder prints one line, `<session-id><TAB><evidence>`, exit 0, the evidence being the
  first transcript line that made it one — asserted verbatim in every builder case:
  - a router whose `cwd` moved into `.worktrees/<slug>` (`cwd <path>`), one that stayed
    in the primary but `Edit`ed a worktree file (`Edit <path>`), and one whose
    `NotebookEdit` landed there;
  - the near misses the carve-out must not reach, each a `Write` under the worktree:
    `review-old/x.md`, `README.md.bak`, the `review/` of `<slug>-two` (a feature
    directory sharing the slug's prefix), another feature's `review/`,
    `auto/incomplete/x.md`, and `review/../../../../analysis/x.py` (compared normalized);
  - a router that wrote a brief and then whose `cwd` entered the worktree — the `cwd` rule
    is untouched, and the `cwd` is the evidence;
  - in a consumer checkout with agentTooling vendored, a `--self` write to the standalone
    layout's `self/features/<slug>/review/` — the feature directory is derived from where
    the corpus sits in its checkout, so that path is not it.

  Nothing is printed, still exit 0, for:
  - a router that only started the feature, `Read` a worktree file and `Write`d in the
    primary;
  - one whose only write was the round-1 brief `review/incomplete/01-review-opus.md`, one
    that `Edit`ed a re-review brief `review/incomplete/02-review-sonnet.md`, and one that
    `Edit`ed the manifest `README.md`;
  - in the vendored consumer checkout, a `--self` brief write under
    `agentTooling/self/features/<slug>/review/`, and an ordinary (no `--self`) `Edit` to
    `plans/features/<slug>/README.md`;
  - one that worked in `.worktrees/<slug>-two`, since containment is by path component;
  - one pinned in another feature's `sessions`;
  - one whose transcript is gone;
  - a feature with no routing record.

  Depends on `analysis/routing.py` and on
  `capture_planning.py` importing `is_router_lines` from it; RED until both landed, and
  R1/R6–R9 RED again until the record moved inside the feature.
  No model, no network.
- `worktree-claims.sh` — `capture-guard.sh`'s scaffolding (copies of
  `analysis/{pricing,roots,transcript,capture_planning}.py` in a throwaway checkout, a
  bare `mkdir .git`, transcripts under a redirected `$HOME`), asserting which launch
  directories feature `S` claims a session from now that worktrees are nested in the
  primary `R` (`self/features/in-repo-worktrees/README.md`). Its `mktemp -d` template is
  `wt.claims.XXXXXX` on purpose: the dots put a `.` in `R`'s own path, so every project
  dir is named with `/` and `.` both mangled to `-`, as Claude Code names them, and W0
  checks that premise and the `…-R--worktrees-S` name of the nested one. One manifest
  and six sessions on `S`'s branch, all in the window: launched in `R`, in
  `R/.worktrees/S` (with a delegate under it), in the legacy sibling `R-S`, and — later
  than those — in `R/.worktrees/<other>` and in the prefix-sharing `R/.worktrees/S-two`
  and `R-S-two`. Asserts that capture selects the first three by branch with their
  `cwd`s (W1) and none of the other three, although each sits under `R` or starts with
  one of `S`'s own worktree paths, naming the other worktree's directory in the warning
  (W2; W2d–e are the prefix cases, which a bare `startswith(root)` in
  `path_at_or_under` fails, verified by weakening it); that the delegate filed under the nested project dir
  is priced with its parent (W3); that `--last-branch-instant` is the delegate's last
  instant + 1s rather than the other worktree's later one (W4); and that
  `--list-sessions` and `--list-subagents` find what is filed under the nested and
  legacy project dirs (W5). W1c-d, W2 and W4 were RED until `capture_planning.py`
  fenced `R/.worktrees` (`claim_roots`, `cwd_claimable`); everything was RED until
  `transcript_dir_name` mangled `.`. Depends on `session_line`/`subagent_line`/
  `subagent_prompt_line` from `fixtures/transcripts/build-transcript.sh`. The legacy half
  of the rule is also `capture-guard.sh` phase 15. No model, no network.
- `harness-claim-root.sh` — `worktree-claims.sh`'s scaffolding, asserting the fourth claim
  root: the experiment harness runs every session of a feature with cwd
  `<primary>-<Branch>` (camelCase, `harness_worktree_path`), which `claim_roots` now admits
  for each entry of the manifest's `branches`. One manifest naming `exportStoreDirectAfter2`
  and three sessions on that branch: launched in `<primary>-exportStoreDirectAfter2`
  (selected by branch, cwd recorded, priced — H1), in `<primary>-otherBranch` (not claimed,
  the warning names the directory and lists the harness tree among the roots — H2) and in
  `<primary>-exportStoreDirectAfter2Extra` (not claimed, whole-component matching — H4);
  `--last-branch-instant`, the second call site, bounded by the harness-tree session alone
  (H5); and `claim_roots` itself, which with empty
  `branches` returns the three roots it always had and with one branch adds exactly
  `<primary>-<branch>` (H3). Depends on `session_line` from
  `fixtures/transcripts/build-transcript.sh`. No model, no network.
- `harness-driver-measures.sh` — "measuring is the driver's, building is the arm's"
  (`self/features/harness-driver-measures/`), offline: a stub `gh` on PATH, throwaway git
  repos, transcripts under a redirected `$HOME`. T1 sources `harness/lib.sh` and asserts
  `harness_fill_template` and `harness_replace_literal` are literal under bash 5.2's
  `patsub_replacement` on and off for a value holding `&`, `\&`, `\\`, `/`, `@@OTHER@@` and
  newlines (the premise, that `${t//pat/$v}` expands `&` on this bash, is asserted too),
  and that no `${x//pat/$var}` with a variable replacement remains in `harness/`'s code;
  T2 `harness_resolve_commit` fetches a prep commit by sha once, creates no ref, and
  still fails for a sha no remote has or a name that is not a sha; T3 `harness_pr_url` /
  `harness_pr_open` ask the *driver's* `forge.sh` about the arm checkout's origin
  (`FORGE_CHECKOUT`; stub `gh` sees `repos/acme/widget/pulls`) when the arm has no
  `forge.sh`, and `HARNESS_FORGE_BIN` still overrides; T4 an arm whose vendored rates lack
  `claude-sonnet-5-5` prices the session at $0 with its own copy and at the driver's rates
  with `--arm-root` (the arm's `plans/features/` written, the driver's repo untouched),
  and `--arm-root` with `--self` or naming no directory is exit 2; T5 the corpus's oldest
  feature directory (`agenttooling-self-host`, August) goes through the driver's capture
  and report without a traceback. The end-to-end half — the harness opening the PR a built
  branch lacks, and `check-fixture.sh` fetching an unfetched base — is `harness/tests/smoke.sh`.
  Depends on `session_line` from `fixtures/transcripts/build-transcript.sh`. No model, no
  network.
- `resolve-commit.sh` — `harness_resolve_commit`'s fallbacks
  (`self/features/lifecycle-loose-ends/`, item 3), against a local bare repo made as strict
  as git allows (no any-sha or reachable-sha wants, protocol v0 on the clone). A commit
  older than a shallow clone's depth is found by the `--unshallow` step (R1); a commit on
  `refs/pull/10/head` that is not the PR's tip is found by the pull-heads step, listed with
  `ls-remote` and fetched by exact name into `FETCH_HEAD` since a glob refspec needs a
  destination, and a full clone tries no `--unshallow` (R2); a sha nothing has fails
  printing nothing on stdout and a stderr line naming the sha and every step tried (R3); a
  local ref costs no fetch and a branch name is never fetched (R4); every created ref is
  checked absent — local branches and tags unchanged (a tag sits in the history the deepen
  brings, so a deepen that followed tags would create it), no `refs/pull` (R1d, R2c). R5 greps that
  `harness_pin_agent_tooling`, `new-experiment.sh`'s arm ref and `check-fixture.sh` go
  through the resolver; R6 runs `check-fixture.sh`'s `warn_if_pr_only` for each step (a
  warning only for the pull step). Depends on `harness/lib.sh`'s `RESOLVE_*` constants and
  `HARNESS_RESOLVED_*` variables. No model, no network.
- `feature-readme-check.sh` — `manifest.py check-prose`, what `feature-close.sh` refuses on
  (`self/features/lifecycle-loose-ends/`, item 2), against a throwaway copy of `analysis/`
  and the real `templates/plans/features/TEMPLATE.md`. A README as `init` wrote it is
  refused naming the title and opening paragraph and each of Plans, Levels, Contracts
  across levels, Deliberately excluded (P1); a filled one with the level sections deleted
  passes (P2); a `--method hand` pull's (goal paragraph, one review row, no exclusions)
  passes (P3); each placeholder alone — title, paragraph, a `<one line>` row, the exclusions
  bullet, a Levels section left in — is refused (P4); prose mentioning `<name>` passes (P5);
  a slug with no README exits 1 and writes nothing (P6). The close's own refusal, before any
  PR call, is `feature-lifecycle.sh` phase RP. No model, no network.
- `check-plans.sh` — copies the real `check-plans.sh` and `plan-runner-roots.sh` into a
  throwaway checkout (a missing `check-plans.sh` is tolerated — RED until it lands, the
  `cost-recovery.sh` convention) and drives it against synthesized feature manifests and
  plan-directory trees under `$TMP/plans/features` (the ordinary corpus) and
  `$TMP/agentTooling/self/features` (the `--self` one). Asserts the usage contract (exit
  2 on no slug, an unknown flag, or an extra argument); that a well-formed feature prints
  exactly 14 `  ok    ` lines, no `  FAIL  ` line, and ends `check-plans: 14 checks, 0
  failed`, and that one whose fence carries `"profile": "cloud"` (with a `claude/…`
  branch, a `base` and `method` direct) passes the same 14 (2e — the key is accepted, no
  check is about it), as does one carrying `"gate": "skipped"` (2f, the same for the
  start's `gate` key); and, one at a time, each of the fourteen ordered checks — feature directory
  exists, manifest present, fence parses, fence slug matches directory, method known,
  branches non-empty, `window bounds carry a zone and to follows from` (a naive bound
  FAILs; an offset one passes; a `to` at or before `from` FAILs naming both bounds, since
  an empty window owns nothing; a null `to` is in flight and passes; and two bounds in
  different zones are compared as instants, which a string comparison gets backwards — as
  are a millisecond `from` and a whole-second `to`, 7g/7h, the shape
  `manifest.py session-start` writes since issue #82),
  plan filenames well-formed, plan
  numbers padded alike, no `@@TODO@@` stubs queued, every plan file listed in `plans[]`,
  every `plans[]` entry has a file, every queued plan names the feature, plans method has
  a queue — FAILing on the input built to trip it, naming the offending path or stem in
  the detail where the contract specifies one, and passing otherwise; a missing feature
  directory still ends with a `check-plans: ` summary line. Pins both halves of the
  escalation exemption (`11b`/`11c`): a `verify/complete/NN-escalation-MODEL.md` absent
  from `plans[]` still prints `ok    every plan file listed in plans[]` — it is
  synthesized at runtime and no manifest can list it — while the same filename under
  `auto/` FAILs check 8, the way an `NN-gate.md` outside `auto/` does (`8b`). Pins the
  model suffix (`8d`/`8e`, `../features/fable-plan-model/`): a `NN-review-fable.md` is
  well-formed and the feature exits 0, while an unknown suffix (`NN-review-gpt.md`)
  FAILs check 8 naming the file. Also
  asserts the batch stop:
  `run-batch.sh` spends no `claude` call on a feature whose corpus fails check 8
  (malformed filenames) and does spend one on a well-formed feature — copying in
  `run-batch.sh`, the other runners and a stub `claude` (logging its args to
  `$TMP/claude.log`) for that last phase only. No model, no network. Depends on
  `plan-runner-roots.sh`'s `resolve_roots` and `manifest_field`, and — for check 10 — on
  `plan-runner-lib.sh`'s refusal rule (`grep -q '^@@TODO@@'`, any line) matching the
  lint's, since the lint exists to predict that refusal: the `10c` fixture is the stub
  `feature-start.sh` really writes, marker on line 3 under a title.
- `model-suffix.sh` — the plan-filename model suffix (`../features/fable-plan-model/`):
  `haiku`, `sonnet`, `opus` and `fable`, spelled in three places — `check-plans.sh`'s
  `MODEL_RE` (pinned by `check-plans.sh` `8d`/`8e` above), `plan-runner-lib.sh`'s
  `extract_model` and `analysis/manifest.py`'s `PLAN_STEM_RE` — and this test covers the
  other two. Copies `plan-runner-lib.sh` and `manifest.py` with what it imports
  (`routing.py`, `pricing.py`, `roots.py`, `transcript.py`, `rates_history.json`,
  `litellm_prices.py`) into a `mktemp -d` with `RATES_LIVE_LOOKUP=off` and `$HOME`
  redirected. Asserts `extract_model` passes each of the four through unchanged with no
  `WARN` (M1) — the suffix is the alias `claude --model` is given — and falls back to
  `sonnet` with a `WARN` for an unknown suffix or none (M2); `manifest.py set-plans`
  accepts `01-review-fable` (M3) and refuses `02-review-gpt`, naming it and leaving
  `plans[]` alone (M4); and `pricing.compute_cost` prices `claude-fable-5-1` — the id a
  `--model fable` transcript carries — from the history, not live, at its rates (M5).
  Depends on `plan-runner-lib.sh` sourcing with only `PLAN_KIND` set. No model, no network.
- `cost-recovery.sh` — copies `analysis/pricing.py`, `analysis/rates_history.json`, `analysis/roots.py`,
  `analysis/report.py`, `analysis/transcript.py` and `analysis/recover_attempts.py` into a
  throwaway checkout, synthesizes a `self/features/` corpus of `usage.json` sidecars (and,
  for the report.py-level assertions, minimal feature dirs with a manifest `README.md` and
  `planning.json`) and, under a redirected `$HOME`, the
  `~/.claude/projects/*/<session_id>.jsonl` transcripts they point at, and asserts the
  killed-attempt-cost-recovery contract: Sonnet 5's dated price change in
  `rates_history.json` (a date before 2026-08-22 prices at the `0000-01-01` entry; that date
  and every later one — 2026-09-01 included, past the old intro window's announced expiry —
  at the `2026-08-22` entry, exactly 2/3 of the first; these asserted a two-sided intro
  `tier` until litellm-pricing made the window an ordinary entry); `recover_attempts.py` fills a killed attempt's
  `recovered_cost_usd` / `recovered_tokens` / `recovered_from` / `recovered_at` /
  `rates_applied` from its transcript without touching `total_cost_usd`; a usage.json's
  top-level `recovered_cost_usd` sums its recovered attempts; the 5m/1h cache-creation
  split prices in the model's `cache_creation_1h` / `cache_creation_5m` ratio from
  `pricing.get_rates` (the
  guard against reading `usage.json`'s flat, unsplit `cache_creation_input_tokens` instead);
  an already-measured attempt and a second run are both no-ops; a missing transcript is
  reported unrecoverable rather than erroring; per-`message.id` dedup bills one API response
  once; a killed attempt on a model absent from the rate history is marked
  `recovered_is_partial` with `unpriced_models` naming it (propagating the models it could
  price rather than refusing the whole attempt), and `report.py` classes such a plan's total
  as partial rather than recovered-and-whole; attempt-level recovery survives
  `write_usage_sidecar` erasing the sidecar's top-level `recovered_cost_usd` (`report.py`
  sums `attempts[]` instead, using the top-level field only as a cross-check that warns
  naming both figures on disagreement); and a level-verify the runner filed as **skipped**
  — `verify/complete/NN-level-*.md` with a `.progress.md` opening `skipped:` and no
  `.usage.json`, by design (`AGENT_PLANS.md` → Levels, D3) — is neither listed under
  `missing_usage_plans` nor allowed to mark the feature's total a lower bound, while a
  plan with no sidecar and no `skipped:` line still is; and `backfill_usage.py` over a
  `.stream.jsonl` holding an `init` event and assistant events but **no** `result` event
  writes the sidecar `write_usage_sidecar` would — `result_event: "missing"`, the
  session id from the first event, null figures, one null attempt — rather than skipping
  the file and leaving the plan in `missing_usage_plans`, which reads as "never ran".
  That last phase runs after the idempotency snapshot, so the sidecar it writes cannot
  disturb it. Builds its fixtures with the shell helpers in
  `fixtures/`. No model, no network. Depends on `analysis/pricing.py`'s
  `get_rates`/`compute_cost`, `analysis/report.py`'s `compute_cost_rollup` and
  `analysis/transcript.py` and `analysis/recover_attempts.py` — a missing copy of the
  latter two is tolerated rather than fatal (the script was authored RED against
  `pricing.py` alone), so every recovery assertion fails loudly instead of the run
  aborting; the `report.py`-level assertions (13-14) were likewise authored RED against
  `self/features/recovered-totals-stay-honest`'s plan 02, which has since landed.
  `record`ed by `../gate.sh` alongside the other two.
- `recover-at-close.sh` — three throwaway checkouts under one `mktemp -d`, a stub `claude`
  whose closing `result` event is suppressed by `CLAUDE_STUB_NO_RESULT`, a stub `gh`, and
  synthesized transcripts under a redirected `$HOME`. Asserts the contract that a review
  which ran to completion is never recorded at `$0` unexplained
  (`self/features/recover-cost-at-close/README.md`): `write_usage_sidecar` writes
  `result_event: "missing"` when the stream held no `result` event and `"seen"` when it
  did — driven through the real `run-plans.sh`, since what is under test is the field a
  real stream produces — while `outcome` still says `complete` (it is the exit code's
  fact, not pricing's), `total_cost_usd` stays null, the plan is still filed to
  `auto/complete/`, and the sidecar still carries the session id from the stream's first
  event; `recover_attempts.py --for <slug>` recovers a **`complete`**-outcome null-cost
  attempt (recovery was never gated on `outcome`, and this is the case its docstring used
  to omit) while leaving every other feature's sidecar byte-identical, refuses an unknown
  slug without writing, and leaves the flagless whole-tree walk — the corpus-wide repair
  run (`../../analysis/README.md` → "Repair tools") — unchanged; and `feature-capture.sh`, run from the feature's worktree on its branch,
  recovers before it captures — with the transcript present the review bucket carries
  real dollars and the rewritten `usage.json` is inside the branch's `<slug>: cost
  records` commit rather than named as a stray (which would refuse the capture), and with
  the transcript gone the capture still exits 0, names the plan as unrecoverable, and
  prints `review $0.0000 (0.0%, unpriced: <stem> — no result event, transcript not
  found)` instead of the bare `review $0.0000 (0.0%)` the defect printed. Each fixture
  starts with `--pin --session planning-<slug>` so its one planning session is claimed by
  id, whatever second the stamp lands in.
  The C phase then runs the repair path for the features whose zero is already committed:
  the feature is merged, its worktree removed and local branch deleted as the prune would,
  and `--recapture` from the primary re-captures, writing locally, committing nothing and
  leaving `session_window.to` where the branch capture put it. It runs on to the state a
  forge with delete-on-merge really leaves — the remote branch deleted from the bare
  origin AND its remote-tracking ref removed — and pins that a plain capture and
  `--recapture` both then proceed on the manifest being tracked on `main` and the
  `<slug>: start` commit being in `main`'s history, committing nothing, while
  `--recapture` for a feature that was never started refuses "nothing to capture".
  Three later phases came out of the review: **D** pins each of `report.py`'s three
  `unpriced_reason` strings by exact text, from a sidecar of that shape — no
  `result_event` at all (which every sidecar on disk still has, so it is the branch the
  documented repair runs), `missing`, and a `killed` attempt the runner harvested — so no
  single return value satisfies them all, and pins `set(QUEUE_COST_BUCKETS) ==
  QUEUE_DIRS` by asserting a drifted copy of `report.py` refuses to import. **E** pins
  the recovery rollback: a capture that refuses *after* recovery rewrote a sidecar leaves
  the worktree clean and the sidecar as it was (restored from the capture's snapshot), and
  the re-run refuses for the same reason rather than for stray dirt this run made. **F**
  pins the narrowed sidecar match at the capture's up-front stray check: a worktree holding
  an untracked `notes/left-behind.usage.json` makes the capture refuse, naming it and
  writing nothing, while one holding `review/complete/99-extra-sonnet.usage.json` is the
  harness's own and rides the cost commit.
  The B4, C9 and D6 assertions carry their own anti-vacuity guards, since argparse reads
  `--for` as an abbreviation of `--force`, the bare-zero line is a *substring* of the
  annotated one, and a guard that is merely true today is not a guard. Builds its sidecars
  with `write_unpriced_usage_json` from `fixtures/` and its transcripts with
  `transcript_line`/`session_line`. No model, no network. Depends on
  `plan-runner-lib.sh`'s `write_usage_sidecar`, `analysis/recover_attempts.py`'s `--for`,
  `analysis/report.py`'s `cost.unpriced_plans[]`, `unpriced_reason` and its
  `QUEUE_COST_BUCKETS` import guard, and `feature-capture.sh`'s recovery step, snapshot
  rollback, post-merge ancestry check and `is_cost_usage_path`; RED until each landed (C,
  E and F again, when they moved from `feature-close.sh` to `feature-capture.sh`).
- `recover-duration.sh` — `recover-at-close.sh`'s phase-B scaffolding on its own:
  `analysis/{pricing,roots,transcript,recover_attempts}.py` in a throwaway checkout, a
  synthesized `self/features/` corpus of `usage.json` sidecars, and
  `~/.claude/projects/*/<session_id>.jsonl` transcripts under a redirected `$HOME`.
  Asserts the lower bound `recover_attempts.py` derives beside the dollars
  (`self/features/recovered-duration-lower-bound/README.md`, item 1): an unpriced attempt
  whose transcript survives gains `recovered_duration_s`, the seconds between the
  transcript's **first and last timestamped lines** — the fixture's last line is a `user`
  line later than any assistant response, so a span taken over
  `iter_billable_messages`'s yields instead of over the transcript fails the assertion —
  while `total_cost_usd` and `duration_ms` both stay null; the sidecar's top-level
  `recovered_duration_s` is the sum over its recovered attempts, as the top-level
  `recovered_cost_usd` beside it already was; a transcript with fewer than two
  timestamped lines writes no duration at all rather than `0.0`, and no top-level key
  either; an attempt whose transcript is gone is left byte-identical and reported
  unrecoverable; an attempt carrying a recovered cost and no duration — every attempt
  recovered before this existed — is skipped by an ordinary run and backfilled by
  `--force`; and an attempt with a measured `duration_ms` is never visited. Depends on
  `recover_attempts.py`'s `recover_attempt` returning the span in its field dict and on
  its top-level merge writing the duration key only when some attempt carries one;
  RED until both landed.
- `capture-guard.sh` — copies `analysis/{pricing,roots,transcript,capture_planning}.py` into
  a throwaway checkout, synthesizes one feature manifest and, under a redirected `$HOME`,
  the `~/.claude/projects/*/<session_id>.jsonl` transcripts capture selects on, and asserts
  `capture_planning.py`'s merge into the committed record (once the frozen-cost
  **refusal**; `../features/capture-merges-committed-record/`): a re-capture whose priced
  session has lost its transcript writes, exit 0, keeping the row marked `carried_from`
  with the prior capture's stamp, the dollar figure preserved and the session named in
  one WARN, never `REFUSING`; `--force` rebuilds from what the scan reaches, zeroing it;
  and the three cases that carry nothing — transcript still present, a session dropped by
  a `session_window` edit while its transcript survives, and a session now claimed by a
  `usage.json` as runner cost — are asserted to carry nothing. Also covers that a
  zero-cost prior capture needs no `--force`. Resolves its `mktemp -d` through
  `pwd -P` because `roots.py` resolves `AGENT_TOOLING_DIR` with `Path.resolve()`: on macOS
  the unresolved `/var/...` fixture path matches no transcript, and every assertion would
  then pass or fail vacuously against an empty scan. Uses `session_line` from
  `fixtures/transcripts/build-transcript.sh`. No model, no network.
  Also pins the two failures found after the guard first shipped: a transcript moved
  into an **orphaned worktree's** project directory (name still contains the repo's
  fragment, so the scan walks it; `cwd` is the worktree, so `repo_match` fails forever)
  must be treated as lost and carried — the filename-glob version vouched for it and
  re-zeroed the feature with exit 0 — and a declared branch matching no transcript must
  be warned about, the failure that silently held five features at `$0.00`.
  Covers the **already-captured skip** in the same file, since it is the guard in front
  of that one: a second run over a feature with a `captured_at` exits 0 leaving
  `planning.json` byte-identical and naming `--recapture`, skips the same way when the
  transcripts are gone (quiet, not a refusal — the cadence crosses a corpus of expired
  features every week), yields to `--recapture` and to `--force`, and under `--all`
  captures only the feature that had none. It also pins that `--all --recapture` over a
  corpus with an expired transcript carries that feature's row and exits 0 with nothing
  refused, the features after it still captured. The helpers say which is which —
  `capture` is the raw invocation, `recapture` adds the flag, and every merge phase goes
  through `recapture` because those assertions are about what the scan does, not about
  whether it runs.
  Its last phase pins `check_empty_window`, the sibling of the unmatched-branch warning:
  a window with `from == to` — and its inverted twin, `from > to` — is warned about even
  though the branch matches and the transcripts are present, while an open-ended window
  and a real interval whose two bounds are written in different zone formats
  (`05:00:00-04:00` .. `13:00:00Z`) are not. That last pair is what pins the check to
  instants rather than strings, and it is the assertion that fails if someone
  "simplifies" it to a lexicographic compare. RED until `check_empty_window` landed.
  Its phase 17 pins the evidenced-zero case: a session excluded by the manifest's
  `exclude_sessions`, or claimed elsewhere by a `usage.json` as a runner session, proves
  the branch name is right when the scan meets it **on one of the manifest's branches**
  — capture writes the $0.00 without `--force` and says `evidenced` on stdout,
  `excluded_session_ids` names the id, and `sessions` stays empty — while a branch no
  transcript carries at all is still refused, asserted right beside it for contrast
  (`17c`). `17d` is what scopes the evidence to the branch rather than to the corpus: an
  excluded session that is present, reachable and runner-excluded but carries branch
  `other`, under a manifest declaring `typo`, must still refuse and write no
  `planning.json`. It is the shape of every repo that has ever run a batch, so were the
  serialized (repo-wide) `excluded_session_ids` the set behind the refusal instead of
  `excluded_on_branch`, a branch typo would read as an evidenced $0.00 everywhere. Phase 18: `--all` skips a feature whose `session_window.to` is still null as in flight and writes nothing, while naming the slug still captures it — a corpus-wide run must not freeze a feature `feature-capture.sh` has not captured. Phase 19: one session id with a short and a long transcript under two project directories is priced once, every copy merged with each line once, with the `session <id> has transcripts in 2 project directories; priced as one session, every copy merged: <path> (<k> lines), …; <s> line(s) held by more than one copy counted once` warning — long copy in the walked directory, long copy only in an unwalked one, and a pinned session found only elsewhere; a session split across the two directories (no line in both) is priced as their sum (19l–m, `../features/capture-split-transcripts/`); and `--last-branch-instant --ignore-to` reads the merged session too, so the stamped `to` lies past its end and a pinned session under it is priced whole; and a subagent filed beside the later copy only (not the walked directory) is both priced and counted by `--last-branch-instant` (19j–k). From `../features/gate-speed/`: a subagent whose transcript is split across the session's two directories is priced as the sum of both stretches, the same total as the whole file in one place, with one `subagents[]` row, and `--last-branch-instant` bounds at its later stretch (19n–o); a copy that is not UTF-8 in the unwalked directory, and an unreadable file in the walked one, are skipped with a `transcript <path> could not be read` warning each, exit 0, the readable copy priced alone (19p–q); from `../features/capture-unreadable-transcripts/`: over those two files plus an unreadable delegate transcript beside the claimed session, `--claim-check` names all three and exits `CLAIM_CHECK_UNREADABLE_EXIT` (19s–t), `--list-sessions` and `--list-subagents` exit 0 naming the unreadable file and listing the readable session and delegate (19u–v), and with the files gone the same check passes, the build claimed (19w); an unreadable delegate transcript under another repo's project directory, of a session the feature does not claim, is one `WARN:` line naming it and the check passes (19x), as is one there whose legible first-line header names another feature (19y2), while one there whose first-line brief header names the feature and whose later line is not UTF-8 (19y), or one the manifest pins with no header readable at all (19z), exits `CLAIM_CHECK_UNREADABLE_EXIT` naming it; and, counted in-process by wrapping `load_transcript_lines`, a single-copy session's file is parsed once by the capture (19r).
- `capture-merge.sh` — `capture-guard.sh`'s scaffolding plus a copy of `report.py`,
  asserting the provenance rules of the merge into the committed record
  (`../features/capture-merges-committed-record/`) over three rounds' coordinators, each
  "in a container of its own" (its transcript removed before the next capture): **A** a
  plain `--recapture` with an unreachable priced session writes, exit 0, nothing saying
  `REFUSING` or `--carry-lost`, the lost row kept with `carried_from` = the capture that
  priced it, the reachable row unstamped, the total the sum of both, the top-level
  `carried_from` set and one WARN naming the id (in `warnings[]` too); **B** a row carried
  once keeps its FIRST stamp through later captures — never re-stamped with a later
  `captured_at`, the regression `carry_lost_entries` used to have — a row lost later is
  stamped with the last capture that priced it from its transcript, the top-level field
  is the earliest stamp, and the WARN names both rows and both dates; **C** the merge
  keeps only what cannot be seen — a reachable session deselected by a narrowed window is
  dropped and one a `usage.json` reclassified as runner cost is dropped though its
  transcript is gone, the other carried rows intact; **D** `--force` rebuilds from what
  the scan reaches alone, no carried row, no top-level key, the carried dollars gone;
  **E** `report.py` prints one `carried` line on stdout and in `report.md` with the row
  count and the capture dates, `report.json` holding `carried{rows, captured_at[]}`, and
  a record with no carried row prints none and has no key; **F** `--carry-lost` is still
  accepted as a no-op alias and its help text says it is deprecated; **G** (round 2) a
  carried PINNED session keeps `selected_by: pinned` on its row and in its claim in the
  session-claims ledger under the fake `$HOME`, beside a re-priced branch session's
  `branch` claim — the old fallback ledgered every carried session as `branch` — and
  **A7** reads the same ledger for phase A's branch-selected carried row. RED until the
  merge landed; A7 and G RED until the carried row's `selected_by` reached
  `session_selected_by`.
- `subagent-capture.sh` — same scaffolding as `capture-guard.sh`, plus the
  `<session_id>/subagents/agent-<id>.jsonl` files beside the parent transcripts (built with
  `subagent_line` / `subagent_prompt_line` from `fixtures/transcripts/build-transcript.sh`).
  Asserts `capture_planning.py`'s subagent attribution: a selected parent's in-window
  subagent is priced and the total rises by exactly `cost_usd.subagents`, with
  `subagents[]` naming it as selected by `"parent"`; one starting after the window's `to`
  is not; a subagent under a parent on `main` — the coordinator case, where the child
  inherits the parent's `gitBranch` and can never be branch-matched — is unpriced until
  the manifest pins its id, then priced as `"pinned"` while the parent stays out of
  `sessions[]`; a pin matching nothing is warned about by id; the merge covers delegates —
  a re-capture whose subagents directory is gone writes, carrying the delegate's row with
  its `carried_from` stamp and the total unchanged, one WARN naming it as `agent-<id>`,
  the ledger still naming this feature for it as `parent`-selected (5c2), and `--force`
  rebuilds without it (phase 5), and a pin is added to a feature whose own sessions have
  expired by a plain recapture, the expired session carried beside the new pin and
  claimed in the ledger's `sessions` section as `branch`-selected (phase 15, which used
  to need `--carry-lost`; the `claim`/`session_claims` ledger readers are defined with
  the helpers for that reason); `--list-subagents` prints every reachable subagent with its
  opening prompt and parent, and `--since` drops earlier ones; a subagent of a runner
  session (parent claimed by a `usage.json`) is not priced even when pinned, and the pin
  is reported unmatched; two manifests pinning one id are warned about, naming the
  other feature; and `--unclaimed --for <repo>/<slug>` keeps exactly the delegates whose
  brief names that feature — a `<slug>-two` one is not among them, one whose
  `<repo>/<slug>` outruns the 26-character pin column is, the agent id prints untruncated
  for `feature-capture.sh` to read, and `--for` without `--unclaimed` or not shaped
  `<repo>/<slug>` is a usage error. RED until the subagent walk landed.
  Its phase **19** is `ledger-and-routing`'s zero-cost pin
  (`../DESIGN-2026-09-18-ledger-and-routing.md` §3): a pinned delegate whose transcript is
  a `subagent_prompt_line` and nothing else — no `assistant` line, so nothing billable —
  is still captured into `subagents[]` as `pinned` (`19a`, the half the design said to
  verify), earns no `priced[]` row (`19b`), and is written to the ledger under this
  feature with `cost_usd` **0** (`19c`, `19d`), after which
  `--list-subagents --unclaimed` stops listing it (`19e`). The listing BEFORE the pin is
  the guard and comes first: a delegate the listing never held would satisfy `19e` on its
  own. RED until the ledger was written from `subagents[]` instead of from the priced
  rows — before that the id was in no feature's claims and every run told the human to
  write the pin that was already in the manifest.
  Its phase **Y** is `unpin-and-yield`'s yield rule (`../features/unpin-and-yield/`, Y0–Y7),
  over one parent on the branch with five delegates, a sibling manifest at
  `.worktrees/sib/self/features/sib/README.md`, a `pinner` feature in the primary corpus and
  ledger claims written as another capture would: the baseline claims them by parent with
  `yielded_agent_ids: []` present (Y0); a delegate the sibling pins and one only a
  `"pinned"` ledger claim of another repo holds both yield on a recapture that is not
  refused as losing them, `yielded_agent_ids` naming each `{agent_id, to}` sorted, the total
  dropping by exactly their cost, one output line each and the yielded id leaving the
  ledger (Y1, Y2); another feature's `"parent"` claim does not yield — the double-claim
  refusal stands (Y3); this feature's own pin still wins (Y4) and `exclude_subagents` still
  lands in `excluded_agent_ids` (Y5); the pinning feature's capture then succeeds and
  claims it as `pinned` (Y6); and when the parent claim came first, the pinner's refusal
  names the other feature and `./feature-capture.sh --self <slug> --recapture`, whose run
  then yields and lets the pinner through (Y7). RED until the yield arm landed.
  Its phase **C** is `cost-capture-collisions`' collision rule (design 2026-10-05 §4),
  last in the file over fresh transcripts and a fresh ledger. A coordinator's transcript
  is written as Claude Code writes one, with `uuid`/`parentUuid` trees (`tree_user`,
  `tree_assistant`, `tree_compact`, local to the file): its own root and a response that
  spawns its implementer (5000 output tokens), then a runner child's root — the review
  runner's real opening, `HEADLESS_PROMPT_MARKER` sentence and all — with a response that
  spawns a delegate of its own (7000), then a `compact_boundary` continuing the
  coordinator's tree through `logicalParentUuid`, then one more coordinator response
  (3000); a usage.json under another feature names the coordinator's id. Each delegate
  gets the `agent-<id>.meta.json` Claude Code writes, naming the `toolUseId` that spawned
  it — except one, whose spawning tree therefore cannot be told. Asserts: the capture
  succeeds (C1); the coordinator is captured, by branch, not excluded (C2), priced at
  its interactive 8000 tokens alone (C3, against `pricing.compute_cost` directly), its
  span its own 09:00–11:05 (C3b); one WARN names the session and the sidecar's path (C4);
  its pinned implementer is captured as pinned under it (C5); the runner tree's delegate
  is never priced (C6); the untold one is priced by its parent and named in a WARN (C7);
  a runner session with a transcript of its own is excluded as before with no collision
  claimed (C8, C8b) and its pinned delegate never priced (C9); a pinned delegate whose
  parent sits in this repo's own directories under ANOTHER feature's worktree — never
  walked — is found and captured (C10, rule 3); and the priced delegates and the total
  are exactly those (C11, C11b). RED on main, which excluded the coordinator whole.
  Round 2 (round 1's review escalation) extends the same fixture with a second project
  directory, `-elsewhere-coordinator`, holding coordinator E — pinned in `sessions`, named
  by a third usage.json, its interactive tree spawning implementer EI and its runner tree
  spawning ER, both pinned with `meta.json`s — so E is reached only by the pinned-session
  fallback. Asserts: the capture succeeds and E is captured as pinned with its collision
  warned (C12, C12b); EI is priced, as pinned, under E, and not reported unmatched (C13,
  C13b); ER is not priced (C14) and a WARN says its pin is ignored (C14b). C13, C13b and
  C14b RED on round 1's code, whose delegate fallback skipped E as runner-only.
- `claims-ledger.sh` — `subagent-capture.sh`'s scaffolding, asserting what the ledger at
  `$HOME/.claude/subagent-claims.json` counts as claimed
  (`self/features/recovered-duration-lower-bound/README.md`, items 2 and 3, plus that
  feature's two review escalations). Four parts.
  **A**: `--list-subagents --unclaimed --for <repo>/<slug>` drops a delegate whose id is
  already in that feature's manifest `subagents` — "unclaimed" used to mean "not claimed
  through a branch", so every close printed its own pinned delegates and told the human
  to pin them — while an unpinned sibling briefed for the same feature is still listed
  with the `Pin each in` advice beside it, and with every delegate pinned the list is
  empty and the advice is gone. A delegate already in the ledger is still dropped, read
  from a **legacy flat** ledger file (agent id → claim, no section keys — the shape on
  every machine today), which is how that half asserts an old ledger still loads. **B**:
  two manifests pinning one session id — the coordinator that spans features. The second
  capture is *not* refused the way a doubly-claimed subagent is, its `planning.json`
  session entry gains `also_claimed_by: ["<repo>/<slug>"]`, the ledger holds both claims
  under that session id as a **list** (a session may have many claimants, a subagent
  exactly one), and re-capturing the first feature annotates it symmetrically. Neither
  manifest declares a `session_window`, so both claims are unbounded and the money is
  split evenly between them: `report.py` renders
  `cost.shared_sessions[{session_id, cost_usd, session_cost_usd, also_claimed_by}]`,
  where `cost_usd` is this feature's own share and `session_cost_usd` the undivided
  session beside it, the two features' shares sum to `session_cost_usd`, and the one
  footnote under the Cost table names the session and the other feature without saying
  it is counted in full — the sentence that was the whole disclosure before the split
  existed. A `planning.json` frozen before the share rule carries `also_claimed_by` but
  none of `share_basis`/`session_cost_usd`/`session_duration_s`, and is still reported
  the old way: `shared_sessions[]` with no `session_cost_usd`, and a footnote that falls
  back to saying the session is counted in full there. Finally the **in-flight
  co-claimant**: `also_claimed_by` stripped while `share_basis` is left in place — the
  shape of a feature that captures while another feature pinning the same session has not
  captured yet, so the split found the co-claimant through its manifest but the ledger
  holds no claim from it. That record still produces a `shared_sessions[]` entry naming
  the co-claimant recovered from `share_basis`, and a footnote, because keying the
  disclosure off the ledger alone prints a halved figure with nothing saying what halved
  it — a silent under-count, worse than the disclosed over-count the split removed, and
  the corpus's normal case rather than a corner. The record is restored from a copy
  immediately afterwards, since part C asserts an exact `2 annotated` count over an
  `--all` run of the whole corpus.
  **C**: the annotate-only path over a record that is already **frozen** — two features
  each captured while the ledger held no claim on their shared coordinator, which is the
  shape the seven closes of 2026-09-07 left behind. One plain `capture_planning.py --all`
  (no `--recapture`, the corpus-wide repair run) leaves each of them naming the other, and it
  does so in a single run because every frozen record is registered in the ledger before
  any is annotated — convergence must not depend on the order the corpus is walked in.
  Everything else in both files is byte-identical (asserted over the whole record with
  `also_claimed_by` stripped, not over a list of fields), the run reports them as
  `annotated`, `report.py` then renders the footnote, and a second `--all` writes
  nothing. The shared session's transcript is **deleted before that run**, which is what
  asserts the path opens none — the reason a frozen record can take it at all. **D**: the
  same-slug corpus preference — a `plans/features/<slug>` pinning a delegate and a
  `self/features/<slug>` of the same name that does not. Under `--self` the delegate is
  still listed as unclaimed (the self corpus owns the query), without `--self` it is not,
  and a slug the queried corpus does not hold at all falls back to the slug alone across
  both. Before it, the other corpus's pin silenced the close's stop-on-unpinned guard (now
  `feature-capture.sh`'s unclaimed-delegate warning) and the delegate was never priced.
  **E** is `cost-capture-collisions`' ledger provenance (design 2026-10-05 §6), over the
  four frozen records B and C leave naming their siblings, with a mention of
  `otherRepo/far` — a repo this machine never captured — added to `one`'s. From an
  EMPTY ledger `--annotate-frozen` prints no slug and every record stays byte-identical
  (E1, E2), the never-seen claimant named exactly once on stderr as `not re-checked`
  beside the record (E3, E3b); the run registered the corpus first, so `seen` holds the
  four siblings and a `registered_at` (E4, E4b), and a second run changes nothing (E5).
  A `seen` entry for `otherRepo` naming `far`, written into the ledger by hand in the
  documented shape, then lets the stale mention go — `one` printed, `otherRepo/far`
  removed, no `not re-checked` line, nothing else in the record moved (E6, E7, E7b). E8–E10
  are the https/ssh identity: `five`'s own claim on its session, seeded under the cloud's
  `https://github.com/ssdesai/agenttooling` and a laptop's
  `git@github.com:ssdesai/agentTooling.git`, is not a co-claimant (`also_claimed_by`
  absent), the session is not split with itself (no `share_basis`, no divided row), and the
  capture's own claim replaces both, written under the declared identity unnormalised
  (E10b). E1–E4, E6 and E8–E10 were RED on main; E7/E7b are guards.
  Depends on `capture_planning.py`'s `load_ledger`/`save_ledger` sectioned shape (`seen`
  included), `manifest_pinned_subagents`, `register_frozen_claims`/`annotate_frozen_record`,
  `normalize_repo_identity`, and `report.py`'s `compute_shared_sessions`; RED until each
  landed. D writes into
  `$TMP/plans/features`, the host repo's corpus, which `all_features_roots()` resolves
  as the sibling of the throwaway agentTooling checkout.
- `session-share.sh` — `claims-ledger.sh`'s arithmetic counterpart: same scaffolding
  (copies of `analysis/{pricing,roots,transcript,capture_planning}.py` into a throwaway
  agentTooling checkout, `mkdir -p "$AT/.git"`, and, under a redirected `$HOME`, the
  `~/.claude/projects/*/<session_id>.jsonl` transcripts capture reads, built with
  `session_line` from `fixtures/transcripts/build-transcript.sh`). Asserts what a session
  claimed by more than one feature is priced and timed by — *concurrent share* rather
  than being counted in full by every claimant. One session
  (`11111111-0000-0000-0000-000000000001`) carries six responses, all input/cache-read/
  cache-creation `0` so cost is proportional to output tokens alone:

  | id | timestamp | output tokens |
  |---|---|---|
  | `r0` | `08:00` | 1000 |
  | `r1` | `10:30` | 2000 |
  | `r2` | `12:30` | 4000 |
  | `r3` | `14:30` | 6000 |
  | `r4` | `16:30` | 12000 |
  | `r5` | `20:30` | 800 |

  Four features (`share-a`..`share-d`) pin that session id in their manifest's
  `sessions`, with `branches` naming a branch no transcript carries — the pin is the only
  route in — and these windows: `share-a` `10:00`-`18:00`, `share-b` `12:00`-`18:00`,
  `share-c` `14:00`-`18:00`, `share-d` `16:00`-`18:00`. A fifth, `share-solo`, pins its own
  session and is claimed by nobody else. Ownership per response is every claimant whose
  window covers its timestamp, with the earliest claimant alone owning anything before
  every window opens and nobody owning anything after every window closes: owned output
  tokens are **a 10000, b 7000, c 5000, d 3000, unclaimed 800**, summing to the session's
  25800; duration, partitioned the same way over `[first line, last line]` = 45000s, is
  **a 22200, b 7800, c 4200, d 1800, unclaimed 9000**. Captures the four in order a, b, c,
  d, then re-captures `share-a` so its record sees the other three claims — a claimant not
  yet captured is still found through its manifest alone. Asserts, in order: (1) the four
  shares plus the unclaimed remainder equal the session's own `cost_usd.total`, to `1e-9`
  — the assertion the whole feature exists for; (2) each feature's `cost_usd.total`
  matches its predicted token-ratio share; (3) the earliest claimant's total strictly
  exceeds what its share would be without the head response, while the other three carry
  none of it; (4) `share_basis` on the earliest claimant's entry names all four claimants
  — itself first with `source: "self"`, the other three `"manifest"` with their own
  manifests' `from`/`to`, asserted as a set rather than an order; (5) `duration_s` is
  apportioned by the same rule (22200/7800/4200/1800), `session_duration_s` is the whole
  45000s span on every entry, the unclaimed span is **read from the record's own
  `unclaimed_duration_s`** and the four apportioned spans plus it sum to 45000 — an
  earlier cut asserted the unclaimed `9000` as a literal, which supplied the missing
  seconds itself instead of catching their absence and so could not see a session leaking
  time, and `started_at`/`ended_at` stay the session's own first and last instants
  throughout — only `duration_s` is apportioned; (6) `share-solo`'s single-claimant entry
  carries none of `share_basis`, `session_cost_usd`, `session_duration_s` or
  `unclaimed_usd`, no `priced[]` row carries `share` or `full_cost_usd`, `duration_s`
  equals `ended_at - started_at`, and `cost_usd.total` is the whole transcript's cost
  (still a pin: the session lies wholly inside the window, so the sole-claimant cut
  removes nothing and the record stays the unshared one);
  (7) a second `r2` line appended at `11:59:59.500`, before `share-b`'s `from` of `12:00`,
  while `r2`'s first line — first in *file* order, which is what `iter_billable_messages_at`
  keys on — stays at `12:30` inside that window: the two lines of one response sit in
  *different* ownership stretches, `{share-a}` and `{share-a, share-b}`. It is still billed
  once and to its first line's owners: assertion (1)'s invariant still holds and `share-a`/
  `share-b`'s totals from (2) are unchanged. Both halves are load-bearing — a walk that
  buckets lines by window and dedups within each bucket bills `r2` once per bucket and
  breaks (1), and one that dates a response by its *last* line hands all 4000 tokens to
  `share-a` and breaks (2). An earlier cut of this phase appended the line at
  `12:00:00.001`, on the same side of every boundary as `12:30` and in the same ownership
  set, where no dedup strategy can differ and all three checks passed vacuously; (8) capture output names the session in an
  unclaimed-remainder warning, `unclaimed_usd` is exactly the `800/25800` share of the
  session cost, and — `8c`, added by `bounded-opening-stretch`'s rework — that warning is
  the pre-existing tail sentence with no head clause in it, this session having no head
  (`share-a`'s eight-hour window puts its bound four hours before `r0`); (9) a sixth feature `share-empty`, pinning the same session with a
  *backwards* window (`09:00`-`03:00`), owns nothing — not the head its early `from` would
  otherwise rank it first for, and not a second of duration — while a-d's totals and the
  sum invariant are unchanged; (10) the same defect from its other side, `share-empty-2`
  (`05:00`-`03:00`, opening before the session's own first response), must not strand the
  head in the unclaimed remainder; (11) its costliest shape — `share-solo-empty` pins
  `share-solo`'s single-claimant session with a backwards window, and `share-solo` must
  stay unshared (no `share_basis`, whole cost, untouched duration) with the offending
  claim named on stdout. An empty claim from another feature is dropped from the claim set
  outright rather than merely refused a share, because `select_parent` branches on
  `len(intervals) <= 1`: counted, it flips a solo session onto the share path and its one
  real owner loses everything past its own `to`. Phases 9 and 10 are the two ways an empty window
  reaches the split — pinning by id skips window matching entirely, so a backwards window
  arrives intact and the head-stretch ranking orders on `from` alone: one shape pays it,
  the other silently underpays the legitimate earliest claimant. Both were caught in the
  verify pass, not the build. Extracts the repeated JSON reads into `field` (a `python3 -c` over
  `json.load`) and `close_enough` (the `1e-9` float comparison) near the top rather than
  repeating a one-liner in every check. Phases 1-5 and 7-8 were RED until
  `capture_planning.py` learns to share a multiply-claimed session — a run against
  today's code is expected to FAIL them, not crash. Phase 6 is GREEN today and must stay
  green: it is the no-change half of the contract, pinning that a session with a single
  claimant is never touched by this feature. Phases 9-10 were RED against the build pass's
  own first cut of `share_owners`, which filtered empty windows out of `in_window` matching
  but not out of the opening-stretch ranking. No model, no network.
  Two later phases are `claim-window-precision`'s. **12** is the size of what phase 6
  leaves unsliced: `share-outside` selects a session of its own by BRANCH (`outsideBranch`
  — it pinned it until `cost-capture-collisions` made a pin that outruns its window a cut,
  phase 21) with 1000 output tokens
  inside its window and 3000 after it, so the dollars past `to` are exactly three quarters
  of the session's cost and a warning that named the whole session, or only the part
  inside, prints a different figure. The figure is read back out of the warning
  numerically (a 4-decimal string compare would fail on a last-place rounding difference)
  and `cost_usd.total` is asserted to exceed it, which is what pins the session as still
  priced whole; `12g` is the other branch of the same sentence, `not counted`, off
  share-a's own capture. **13** tightens `share-d`'s `to` to `16:15` — past its `from` but
  before its only response at `16:30` — through the real `manifest.py set-window-to
  --tighten`, which is why this file also copies `manifest.py` into the sandbox. share-d
  then owns nothing and the sum invariant from (1) still holds; `13c` asserts share-c's
  total ROSE, so a tighten that silently did nothing cannot pass. `16:00` was rejected as
  the tightened bound: it makes share-d's own window empty, and the assertion would then
  be satisfied by the pre-existing empty-claim drop rather than by the moved bound.
  **14** is phase 12's warning where there is nothing to quantify: `share-quiet` selects,
  by branch for phase 12's reason (`quietBranch`), a
  session with one response well inside its window and, half a second past `to`, an
  unbilled `user_line`. The warning fires on the last LINE while the quantity counts
  billable RESPONSES at or after `to`, so the two are out of step and the quantified
  sentence would assert a measurement of nothing. The assertion is the absence of the
  figure — read back with the same `sed` phase 12 uses to read its presence, so a
  formatted `$0.0000` fails rather than passing as "zero is zero anyway" — plus the
  qualitative sentence saying no billable response falls past `to`, and `cost_usd.total`
  still non-zero, the warning being prose either way.
  **15** is `bounded-opening-stretch`'s, on a session and claimants of its own
  (`66666666-0000-0000-0000-000000000006`; `head-a` `10:00`-`11:00`, `head-b`
  `12:00`-`18:00`; responses `r0` `08:00`/1000, `r1` `09:30`/2000, `r2` `10:30`/4000,
  `r3` `13:00`/3000) so that nothing above is re-run or disturbed. The opening-stretch
  fallback pays the earliest claimant only as far back as that claimant's own window is
  long — `head-a`'s hour puts its bound at `09:00`, so `r1` is still its own and `r0`,
  two hours out, is owned by nobody. Asserts `head-a`'s total is `r1 + r2`; that
  `unclaimed_usd` is exactly `r0`'s `1000/10000` share and the two totals plus it equal
  `session_cost_usd`; that `head-b` is unchanged at `r3` alone; that `duration_s` splits
  the same way — `head-a` `09:00`-`11:00` = 7200s, `unclaimed_duration_s` the 3600s
  before the bound plus the 3600s gap between the two windows, the three summing to the
  18000s span; that the unclaimed warning names the head's dollars and seconds APART from
  the rest of the remainder (the figure read back numerically, as `12c` does) and names
  the remedies that reach a head — pin the session, or move the earliest claimant's
  `from` back by hand, `from` having no `set-window-to`; and that an earliest claimant
  whose `to` is still `null` keeps the UNBOUNDED head, a window with no end having no
  length to bound by, which is why `write_manifest` writes a bare JSON `null` for a `to`
  of the literal string `null`. `15a`, `15b` and `15b-sum`, `15d` and `15d-unclaimed`,
  and every `15e` check were RED against the unbounded fallback on `main`, which pays
  `head-a` the `08:00` response and `08:00`-`11:00` of the span; `15c`, `15d-sum`, `15f`
  and `15f-unclaimed` are green on both sides and are the guard, as is phase 3 — an
  eight-hour window still reaches a head response two hours out, which is what stops the
  bound being read as a fixed grace period. `15f-duration*` is that phase's rework
  addition, the seconds side of the in-flight exemption: with `head-a`'s `to` `null`,
  `head-a`'s `duration_s` is 16200 (`08:00`-`10:00` as the unbounded head, `10:00`-`12:00`
  as its own open-ended window, and half of the `12:00`-`13:00` overlap), `head-b`'s is
  1800, and there is no `unclaimed_duration_s` at all. It is the one path where
  `partition_seconds` gets `head_edge = None` and adds no cut point, so it is where the
  dollars and the seconds are least constrained to agree, and `15f` asserted only dollars.
  **16** and **17** are the same feature's rework. **16** is a remainder that is ALL head:
  a session of its own (`77777777-0000-0000-0000-000000000007`; `n0` `08:00`/1000, `n1`
  `10:30`/2000, `n2` `13:00`/3000) with `allhead-a` `10:00`-`11:00` and `allhead-b`
  `11:00`-`14:00` chaining end to end — `in_window` is half-open, so `to == from` leaves
  no gap — and running past the last response, so the only unowned instants are the
  `08:00`-`09:00` before `allhead-a`'s bound. The warning must then drop its "and $0.0000
  (0s) is the rest" clause and its "For the rest" sentence rather than hand the reader the
  `to`-widening remedy for nothing, which no `to` widened forwards could reach anyway.
  `16a`/`16a-usd` assert the fixture's own premise — `unclaimed_duration_s` is 3600 and
  `unclaimed_usd` is `n0`'s `1000/6000` share — without which the two negative greps would
  pass vacuously on any session that simply has no head. **17** pins the bound's INCLUSIVE
  edge (ruling 1 is `min_from - moment <= to - from`): a fresh session again
  (`88888888-0000-0000-0000-000000000008`; `e0` `09:00`/1000, `e1` `10:30`/2000, `e2`
  `13:00`/3000, `edge-a` `10:00`-`11:00`, `edge-b` `11:00`-`18:00`), since a fifth response
  on phase 15's session would re-base every token fraction in `15a`-`15f`. `edge-a`'s hour
  puts its bound at `09:00` exactly, where `e0` sits: its `cost_usd.total` is `e0 + e1`,
  its `duration_s` is 7200 (`[bound, from)` plus its own window), and nothing on the
  session is unclaimed in either currency. `16c` and `16d` were RED against the build
  pass's own warning, which always emitted both halves of the sentence pair; `17a`, `17b`
  and `17c` are red only under a mutation — flip `share_owners`' `moment < bound` to `<=`
  and all three move, while `15a` (the dollars) stays green, which is exactly the gap.
  `8c`, `15f-duration*`, `16a`, `16a-usd`, `16b` and `16e` are guards, green before and
  after. `8c` is the fourth escalation, on phase 1's output: with no head the warning is
  the pre-existing tail sentence and carries no head clause at all — the `elif` branch had
  no reader before it.
  **18**, **19** and **20** are `ledger-and-routing`'s, the open co-claimant
  (`../DESIGN-2026-09-18-ledger-and-routing.md` §2), on a fresh day and two fresh
  sessions so nothing above moves. `open-cap` is captured; `open-co` is in flight
  (`to: null`), pins the same session (`99999999-…-000000000009`; `o0` `10:00`/1000, `o1`
  `12:00`/2000, `o2` `14:00`/3000) and has a **branch session of its own**
  (`aaaaaaaa-…-00000000000a` on `openCoBranch`, last instant `13:00:00`) — which is what
  `write_manifest`'s fifth argument is for, since every other fixture here declares a
  branch no transcript carries and is claimed by pin alone. Its provisional bound is
  therefore `13:00:01Z`, one second past that instant, exactly what its own close would
  stamp. **18** asserts `open_claimants` names it, its `share_basis` entry carries
  `open: true` and that `provisional_to` as its `to`, the capturing feature's own (closed)
  claim carries neither key, and `open-cap`'s share is the bounded `5000/6000` — with
  `18c-guard` asserting it is NOT the `3500/6000` an unbounded open claim would leave it,
  so a bound derived and then ignored fails here. **19** is the drift WARN over
  `--annotate-frozen`: silent while `open-co` is still open, silent once its close stamps
  the same bound, and exactly one line naming the record, both bounds and `--recapture`
  once it stamps a different one (read from a `2>&1` capture, the WARN being on stderr so
  that `feature-capture.sh` can go on reading that pass's stdout as slugs). **20** is the
  reason the bound is derived with the function the close calls: with `open-co` closed at
  that bound, a re-capture of `open-cap` reports the same dollars and the record stops
  naming an open claimant.
  **21** is `cost-capture-collisions`' sole-claimant cut, on a fresh day and two fresh
  sessions (`bbbbbbbb-…-00000000000b`, `cccccccc-…-00000000000c`) of identical shape — `k0`
  `08:00`/1000, `k1` `09:30`/2000, `k2` `10:30`/4000, `k3` `13:00`/3000 — so phase 15's
  arithmetic with one claimant. `cut-pin` pins the first with `10:00`-`11:00`: it is billed
  `k1 + k2` only, 6000/10000 (21a), `unclaimed_usd` is `k0 + k3`, 4000/10000 (21b), and the
  two sum to `session_cost_usd` (21c); `duration_s` is `09:00`-`11:00` = 7200,
  `unclaimed_duration_s` the 3600 before the bound plus the 7200 past `to`, summing to the
  18000s span (21d–21f); `share_basis` is its own claim alone, `self`, with its window
  (21g), and no `priced[]` row is divided (21h); the boundary warning says `not counted
  here` (21i), nothing on stdout says `shared by` or `counted in full` (21j), and the
  unclaimed warning names the head (3600s) apart from the rest (7200s) with the
  `set-window-from` command filled in (21k). `report.py` (copied into this sandbox for
  it) renders the record (21l) with `cost.shared_sessions` empty and no shared-session
  footnote (21m). `cut-open` pins the second with `to: null`: no tail to cut and an
  unbounded head, so nothing is cut — billed whole, no share fields, the whole 18000s
  (21n, 21o). 21a–21k were RED on main, which billed all 10000 and the whole span; 21l–21o
  are guards. Phase 12 is the branch-selected twin, still billed whole. The **no-evidence** half of the rule is phase **15f**, where
  `head-a` is in flight and its `branches` match no transcript: `last_branch_instant`
  finds nothing, the claim is empty, the empty-claim rule drops it naming it as open with
  no evidence (`15f-open-no-evidence`), and `head-b` — which used to be paid a 1800s share
  of `head-a`'s unbounded claim — owns the session whole, which is what `15f-duration-b`
  now reads. `15e-remedy-from` moved with §4: the head's second remedy is the
  `set-window-from` command, filled in, and `15e-remedy-by-hand` pins that the sentence it
  replaced ("back by hand") is gone.
- `session-claims.sh` — `session-share.sh`'s counterpart on the claim-set side: same
  scaffolding, plus a `write_host_manifest` twin of `write_self_manifest` that writes into
  `$TMP/plans/features` (the enclosing repo's own corpus, per `claims-ledger.sh` part D)
  and direct writes/edits of `$FAKE_HOME/.claude/subagent-claims.json`. One session
  (`33333333-0000-0000-0000-000000000003`) with four responses two hours apart from
  `2026-06-02T10:00:00.000Z`, equal output tokens so cost is proportional to them alone;
  `claim-here`, in the self corpus, pins it with window `10:00`-`20:00`. Asserts the three
  sources a claimant is found from and their ranking: (1) a manifest in the OTHER corpus —
  `claim-there`, window `14:00`-`20:00` — is found live, `share_basis` naming
  `<enclosing repo>/claim-there` with source `"manifest"`, claim-here's total three
  quarters of the session cost (it owns the first two responses alone, half of the last
  two); (2) with that manifest gone, a claimant in a THIRD repo this checkout cannot read
  a manifest from at all — `otherRepo/claim-elsewhere` — is found from the ledger's
  `sessions` section instead, same three quarters, source `"ledger"`; (3) a *stale* ledger
  entry for `claim-there` under its own `(repo, slug)` does not duplicate its live,
  current manifest entry — one entry, source `"manifest"`, carrying the manifest's
  current `from` rather than the ledger's old one; (4) a claim with no `window` key at all
  (the shape recorded before this feature existed) is read as unbounded — `from`/`to` both
  null in `share_basis` — splits claim-here's cost exactly in half, and is warned about by
  name; the same claim seeded into a LEGACY FLAT ledger (no `subagents`/`sessions` keys)
  still loads but is never read as a session claim — claim-here's cost reverts to the
  full, unshared figure, no `share_basis` at all; (5) a fifth response appended as the
  parent transcript's OWN sidechain line (`session_line … true`, plan 89's addition),
  inside every claimant's window, is shared the same way: `cost_usd.sidechain` is halved
  on this feature and `cost_usd.total` still equals `main + sidechain`; (6) after a
  capture, the ledger's own `agentTooling/claim-here` entry carries a `window` of
  NORMALIZED instants (python `isoformat`, `+00:00`) rather than the manifest's raw
  strings, asserted by parsing rather than string equality — the shape a third repo's
  capture (assertion 2's scenario) reads; (7) a record frozen with no other claimant, then
  claimed by a manifest and a ledger entry that both appear only after the freeze, is
  ANNOTATED by a plain `--all` (no `--recapture`) rather than recomputed — every field
  byte-identical to the frozen copy but `also_claimed_by` (asserted with
  `same_but_annotation`, `claims-ledger.sh` part C's helper), and the run separately warns
  naming the slug and the session that the frozen figure predates the share rule and
  `--recapture` would rebuild it while the transcript still exists — and goes on warning on
  the SECOND consecutive `--all` (7d-7f), which writes nothing: the annotation converges on
  the first pass and the stale full-count figure does not, so a warning keyed off "did
  this run write" asks for the repair once and then goes quiet for as long as the
  transcript has left, while the `skipping` line still means the run wrote nothing;
  (8) the subagent side
  of the ledger is untouched — a subagent claim-here already claims still refuses a second
  feature's (`claim-twin`'s) capture outright, one check, asserted by reference to
  `subagent-capture.sh`'s own fixture rather than re-derived here; (9) the claimant scan is
  indexed once per capture rather than repeated per selected session — a `python3 - <<'PY'`
  block (the `sys.path` insert of the copied `analysis/` the other tests use) wraps
  `parse_manifest` in a counter, calls `build_claimant_index`, then
  `session_claim_intervals` for three different session ids, and asserts the counter did
  not grow after the index was built. It refuses to pass on an empty corpus (`VACUOUS`
  below two manifests parsed), since a count of zero is trivially stable; what the index
  must not change is any *answer*, and that is asserted by every other check in this file
  and in `session-share.sh` rather than here; (10) the same claim set asked of the
  **vendored** layout, in a second sandbox — assertions 1-9 stand up the standalone shape
  (`$AT` holds the `.git`), where the self corpus's identity comes out right whichever
  rule derives it. Here a consuming repo `vendorHost` holds a real `git init` with a real
  `origin` (not the bare `mkdir .git` the rest of the file uses: an invalid `.git` makes
  the subprocess exit 128 and `repo_identity` fall back to the *vendored* directory's own
  name, `agentTooling`, which is accidentally the right answer — the wrong answer needs a
  `git` that succeeds), `agentTooling/` beneath it with no `.git`, and the transcripts
  filed under the enclosing directory's project path with `cwd` the enclosing directory,
  so `session_root(True)` is the consumer. Four equal responses, `claim-here` and
  `claim-self-twin` both in the self corpus with windows covering the whole transcript:
  the twin appears in `share_basis` as `agentTooling/claim-self-twin` with source
  `manifest` (10a) and nothing in `share_basis` is named for the enclosing repo, the
  capturing feature itself included (10b); a ledger claim on the same feature under the
  declared identity and a *different* window dedupes into that one entry rather than
  becoming a third claimant (10c), keeping the manifest's `from` (10d); `claim-here`'s
  total is therefore half the session, not the 5/12 three claims produce (10e); and the
  ledger row the capture writes for itself carries `repo`
  `https://github.com/ssdesai/agentTooling.git` and `repo_name` `agentTooling` (10f, 10g).
  The fixture's own precondition is checked rather than assumed — `git -C $VHOST remote
  get-url origin` really is `$VENDOR_ORIGIN` (10-pre) — because a `git` that failed there
  would hand the rule the *right* answer by accident and pass the whole phase vacuously.
  10h-10j then put assertion 7's shape into the same layout, which is the only route
  through `register_frozen_claims` and the `--all` loop's `annotate_frozen_record` call:
  the ledger is reseeded to the two rows a SHARED ledger really holds here — `claim-here`'s
  own and a second feature's, both under the declared identity, since the standalone
  checkout's `--self` runs wrote them — and a plain `--all` (no `--recapture`) annotates
  the frozen record rather than recomputing it (10-annotated, `same_but_annotation`
  again), naming `agentTooling/claim-self-twin` in `also_claimed_by` (10h) and nothing
  ending in `/claim-here` (10i), while the ledger keeps exactly ONE `claim-here` row and
  it carries the declared identity (10j). 10i is the defect in that path:
  `other_session_claimants` excludes a feature's own claim by `(repo, slug)`, so a frozen
  `--self` record annotated under the consumer's origin misses its own `agentTooling`
  ledger row and lists ITSELF among its co-claimants.
  1-7 were RED until `capture_planning.py` looked beyond its own corpus and its own
  manifest for a session's claimants, and 10a-10g, 10i and 10j until `corpus_identity`
  declared the self corpus's identity rather than deriving it (10-pre, 10-annotated and
  10h are green either way: they pin the fixture and the branch taken, not the identity); (8) was GREEN throughout — the subagent
  refusal it pins is pre-existing and must stay exactly as it is while the session side
  grows around it. No model, no network.
- `manifest-window.sh` — `analysis/manifest.py set-window-from`, the head's remedy
  (`../DESIGN-2026-09-18-ledger-and-routing.md` §4). A throwaway agentTooling checkout
  holding `analysis/{pricing,roots,transcript,routing,manifest}.py` (`routing` because
  `manifest.py` imports it for the transcript lookup, per the rule at the top of this
  file), one fixture manifest, and under a redirected `$HOME` one session transcript whose
  first and last instants are `09:00` and `11:00` on a fixed date. **`set-window-to`'s own
  cases are not here** — they are `feature-lifecycle.sh`'s W phases, asserted through a
  real capture because that is where a `to` bound comes from. Nothing derives a `from`, so
  this file drives the command straight at a fence and asserts the four answers it can
  give: a bound moved BACK to the session's first instant is applied and echoed
  `old -> new` with `to` untouched (M1); an instant before that first instant is refused,
  naming it (M2); a LATER instant is refused, the message saying this command only moves
  the bound back and that nothing narrows a `from` — `set-window-to` moves `to` (M3); the
  instant already written is a no-op at exit 0 (M4); a session no transcript carries is
  refused rather than waived, the guard being unevaluable (M5); on a feature whose
  `planning.json` carries a `captured_at` the move is applied AND the output names
  `--recapture` (M6); a null `from` is refused, there being no bound to move (M7); and
  `--session` is required, which is argparse's own exit 2 (M8); M9
  (`../features/python-entry-exact/`) holds `allow_abbrev=False` at run time — `manifest.py
  --se` and `--orchestration … --sel` (the sandbox copy, both parsers), `capture_planning.py --forc`/`--al`/
  `--list-sess` and `report.py --orch`/`--rounds` (this checkout's own, under `-B`: the parser
  refuses them before a root is resolved) are each argparse's "unrecognized arguments",
  exit 2. Every refusal asserts the
  manifest is left **byte-identical** beside the exit code, and each expects 1 (or 0)
  rather than merely non-zero — against the branch before the subcommand existed argparse
  exited 2 for all of them, so "non-zero" would have passed vacuously. The fence markers
  in its readers are spelled `chr(96)*3`: three backticks inside a double-quoted shell
  word are a command substitution. No model, no network, no git.
- `manifest-pin-subagent.sh` — `analysis/manifest.py pin-subagent`, the only sanctioned
  writer of a manifest's `subagents[]` (`../features/manifest-pin-subagent/`). Two
  throwaway checkouts under one `mktemp -d` — an agentTooling one for `--self` and a
  consuming repo with `agentTooling/analysis/` vendored and `plans/features/` beside it,
  each with `analysis/{pricing,roots,transcript,routing,manifest,capture_planning}.py`
  plus `rates_history.json` and a bare `mkdir .git` — and under a redirected `$HOME` a
  coordinator on `main` with one delegate briefed for the feature. Its manifests carry an
  example ```json fence above the real one. Asserts: a pin is appended and echoed as
  `subagents = [...]`, and every other byte of the file — prose, the example fence, every
  other key — is unchanged (P1); a repeat is a no-op, exit 0, byte-identical (P2); a
  second id lands after the first (P3); an empty, blank, `agent-`-prefixed, truncated,
  uppercase, `<agent-id>` or session-UUID id is refused with exit **1** and a `refusing:`
  line, the file byte-identical, the `agent-` case naming the prefix to drop (P4); a fence
  with no `subagents` key gains one (P5); the consumer layout, without `--self`, pins and
  re-pins the same way (P6); the delegate — which inherits `main` and no route can reach,
  and whose brief names the feature — is pinned by the capture itself through this same
  command (`../features/delegate-cost-claims/`), so a hand pin after it is the
  already-pinned no-op, and it is claimed as `pinned` under its real parent, its
  coordinator staying out of `sessions[]` (P7);
  `--list-subagents --unclaimed --for` lists it with advice naming `pin-subagent`, and
  drops it once pinned and captured (P8, the pre-pin listing being the guard); and
  `capture_planning.parse_manifest is routing.parse_manifest` (P9). Exit 1 rather than
  non-zero because argparse exited 2 for every call before the subcommand existed. The
  end-to-end half through the real `feature-capture.sh` is `feature-lifecycle.sh` C1i2
  and C2f–C2i. No model, no network, no git.
- `manifest-unpin.sh` — the fence's three removers, `analysis/manifest.py unpin-session`,
  `unpin-subagent` and `unexclude-subagent` (`../features/unpin-and-yield/`).
  `manifest-pin-subagent.sh`'s two checkouts (with `manifest.py` and its imports, no
  `capture_planning.py`), a canonical fence with an example fence above it naming one of
  the ids, and a hand-written one — keys out of order, odd spacing, a multi-line
  `exclude_subagents`. Asserts: each remover takes the id out, echoes the list in its
  twin's shape, and leaves every other line byte-identical (U1, U5); pin-then-unpin is
  byte-identical, and the last id out leaves `[]` (U2, U5d); an id the list does not hold,
  or a fence without the key, is a no-op saying `<key> does not hold <id>` (U3, U5e, U8);
  an empty session id is refused, exit 1 (U4); the agent-id removers refuse exactly
  `pin-subagent`'s cases — empty, blank, `agent-` prefix, truncated, uppercase,
  placeholder, session UUID — exit 1, file byte-identical, the `agent-` refusal word for
  word the pin's (U6); on the hand-written fence only the list's own lines change, collapsed
  to one (U7); on a captured feature each prints the frozen-record note naming
  `captured <at>`, `feature-capture.sh` and `--recapture`, and a no-op or an uncaptured
  feature prints none (U9); the consumer layout works (U10); and a dirty manifest is not
  stray to `plan-runner-roots.sh`'s `stray_paths` (U11, sourcing it as
  `verdict-readers.sh` does). Exit 1 rather than non-zero because argparse exits 2 for an
  unknown subcommand. No model, no network, no git.
- `timestamps-are-utc.sh` — same scaffolding, asserting the UTC convention in
  `analysis/README.md` → "Every instant is UTC": `transcript.utc_date` dates an offset
  timestamp by its UTC day (`2026-07-01T23:00:00-04:00` → `2026-07-02`), a session's start
  is the earliest *instant* rather than the lexicographically smallest string, a
  `session_window` bound with an explicit offset selects exactly what its `Z` equivalent
  selects, an offset-less bound means UTC (what the committed corpus already means), windows
  chained across the two formats raise no false overlap warning, and `pricing.utc_today()`
  is identical under `TZ=Pacific/Kiritimati` and `TZ=Pacific/Midway` — whose local dates
  always differ, since the two offsets span 25 hours, making that a deterministic check that
  it is not `date.today()`. The assertion worth the most: a session at
  `2026-08-21T23:00:00-04:00` is `2026-08-22` UTC and must price at sonnet-5's
  **`2026-08-22`** history entry, 2/3 of the one before, with that `from` recorded in its
  `rates_applied` — the old `timestamp[:10]` slice dated it locally and priced it at the
  earlier entry. Calls `reset_capture` between phases, since the frozen-cost guard would
  otherwise (correctly) refuse a write once a previous phase's transcript is removed, and
  passes `--recapture` on every call, since capture otherwise skips a feature that
  already has a `planning.json` and several phases here re-capture under a changed
  manifest with no reset in between.
  Also covers `check_naive_bounds`: a bound with no zone is warned about by field name
  and value, a `Z`-suffixed or explicit-offset one is not, and a *sibling* manifest's
  naive bound is not — that last one is what keeps the warning actionable rather than a
  standing complaint about every other feature in both corpora.
- `allow-repo-commands.sh` — the hook's decision on one command at a time. The deny side
  reads through `hooks/simple_line.py` (`../features/hook-allowlist-deny/NOTES.md` lists
  every row that feature moved, and the table each came from).
  `GIT_OUTSIDE_GRAMMAR_DENY`: every line outside the grammar that names git is
  denied (the design's 34 moved rows among them, in the `GIT_OUTSIDE_FROM_*` lists, and
  `GIT_OUTSIDE_NEW`), each row asserted to be outside the grammar by the reader
  itself and to name git by the test's own copy of the name test, with a reason that says
  the line is outside, names the rewrites and carries nothing of the lifecycle's, and
  (`GIT_OUTSIDE_CONDITION_CASES`) the reader's name for the condition and the word it
  stopped at. `GIT_GRAMMAR_DENY`: in the grammar the git table judges the words bash runs,
  behind an environment prefix or a wrapper, with a pattern location, an abbreviated long
  option (`--force-w`) or a short cluster (`checkout -qb x`), each row in the grammar and
  denied with the git reason; `GIT_GRAMMAR_NOT_DENIED` is what those readings must not
  sweep up. `OUTSIDE_GRAMMAR_MOVED`, the lines outside the grammar that name no git
  (`CHAINED_CD_OUTSIDE_GRAMMAR`, 23 chained `cd`s; `ASSIGN_OUTSIDE_GRAMMAR`, 15 lines that
  assign a name and use it later on the line; `OTHER_OUTSIDE_GRAMMAR_MOVED`, the rest):
  each row at the verdict the verdict layer gives it, outside the grammar and naming no
  git, each deny with the words of its rewrite, each a deny with words or a prompt with
  none, and the two counts. `OUTSIDE_GRAMMAR_NOT_APPROVED`: one line per condition the
  reader refuses a line for, none approved, and every condition in the reader's
  `CONDITIONS` covered but the two no Bash line reaches (`CONDITIONS_NO_LINE_REACHES`).
  `DENY` holds chained `cd`s in the grammar only. The replay fixture's record of a name
  assigned and used on one line is a `REWRITE`. Depends also on the reader's `simple_line`,
  `refusal`, `CONDITIONS`, `NOT_TEXT` and `OTHER_CHARACTER`. **Every case below runs twice**, once per profile
  (`AGENTTOOLING_PROFILE=local`, then `cloud`, `CLAUDE_CODE_REMOTE` cleared, each pass in
  its own fixture), expecting identical answers: the fixture root is no git repo, so the
  cloud pass reads no branch and the cloud-only denies stay silent, and the git deny's
  reason carries `LIFECYCLE`, rule 2 and both feature scripts under either profile. A pass
  started without the pin fails at once. The cases that differ by profile are
  `hook-cloud-profile.sh`'s. It builds a throwaway project root with a venv symlink, an
  in-repo worktree, the harness's own entry points in both spellings (a consuming repo's
  `plans/gate.sh`, `agentTooling/check-plans.sh`, `agentTooling/analysis/*.py` and this
  checkout's `self/gate.sh`, `./check-plans.sh`, `analysis/*.py` — empty files, since the
  hook judges paths and arguments, not contents) and three symlinks that escape the tree,
  then feeds the real `hooks/allow-repo-commands.sh` the payload Claude Code sends, one
  command at a time. Beside that root it builds a REAL repository (`git init`, one commit,
  a real `git worktree add` under `.worktrees/feat`, a nested `git init` under
  `plans/nested/`) and plants a bare git directory as plain files under `plans/evil/`
  (`HEAD`, `objects/`, `refs/`, a `config` whose `core.fsmonitor` and `diff.external` touch
  markers); a `PLANT_LIVE` check runs git there first and fails unless the markers appear,
  and `PLANTED_GITDIR_CASES` (`../features/hook-planted-gitdir/`) then asserts that every
  read-only git spelling at the plant prompts (`-C`, a cwd in it or under it,
  `--git-dir` attached, separate and relative to a `-C`, `diff --no-index`), as does one in
  the nested repository, while the same reads in the root, its `plans/`, its own `.git`
  and the linked worktree (from the root and as the session's own root) stay approved. The
  exact-shape rows (`../features/python-entry-exact/`) are appended to
  `ENTRY_PROMPT` by `exact_shape_exploits` — the propagation audit's B1 and B2 as found, a
  repeated `--orchestration`/`--self`/listing option in each position, `=` forms, every
  abbreviation of each capture writing mode beside a listing and beside a decoy `--since
  '--list-… x'`, extra and missing words — and every documented `manifest.py … get` and
  listing form is in `ENTRY_ALLOW`. The lines the audits of the earlier deny side found
  (`../features/hook-audit-gaps/NOTES.md` has each round's account) are rows of
  `GIT_OUTSIDE_GRAMMAR_DENY`, held by its one rule: `GIT_AUDIT_DENY` — a brace word in a
  git command, a comment's quote after one, a command after a heredoc's body however the
  operator is spelled, a `$(…)` heredoc bash ends at a run-on line (`EOF)`, `EOF )`,
  `EOFS)`), a terminator, operator, delimiter or substitution opener split by a line
  continuation, a `#` that starts no comment, an odd quote after a body bash has ended, a
  whole-argument heredoc whose delimiter is no bare or fully quoted identifier — which is
  also asserted denied as a table of its own; `UNLEXED_GIT_DENY`, a git command on line 1
  and a later line whose quote never closes (`UNLEXED_GIT_FIRSTS` × `UNLEXED_GIT_TAILS`,
  and the variants beside them); and `BASH_REFUSED_GIT_DENY`, the same line with a `$'…'`
  that escapes a quote (`BASH_REFUSED_GIT_FIRSTS` × `BASH_REFUSED_GIT_TAILS`, and its
  variants). The five rows of those audits that are in the grammar — a force bundled into
  short flags (`-fu`, `-uf`, `-vfq`) and a push after the canonical heredoc word — are in
  `GIT_GRAMMAR_DENY`. `TORN_READING_NOT_DENIED` holds what stays a prompt beside them: the
  commit message and PR body written as a heredoc word, with apostrophes, quotes,
  backticks and a `$(` in the body, a message whose body names a heredoc head, a
  herestring, a plain heredoc whose body holds an odd quote or is never terminated, a
  line with no git on it and an open quote after a `<<`, and a `grep` for the head's text
  (approved).
  Asserts that ordinary reads and runs are approved; that each entry point is approved by
  basename when its path resolves inside the root, and prompts outside it, through an
  escaping symlink, or in a writing form (`capture_planning.py --recapture`/`--all`,
  `manifest.py init`/`set-*`/`get init`, `python3 -c`, `bash` without `-n`,
  `feature-start.sh` and the rest of the scripts that move refs or freeze cost) — so
  basename matching never widens `python3`; that a BARE `check-plans.sh` or `gate.sh`
  prompts, since bash would resolve a word with no directory component along `$PATH`
  while the hook judged a file it found in the repo; that every ref-moving git shape is **denied**
  wherever it sits on a line in the grammar (`GIT_DENY`: after a separator, behind `-C`,
  `--git-dir=` or `-c k=v`; in a subshell or a substitution it is the outside-grammar deny
  above) with a reason naming LIFECYCLE
  rule 2, `feature-start.sh` as the way in **and** `feature-close.sh` as the way out —
  `git worktree move|lock|unlock|repair` and `git branch --delete|--move` among the
  denied, the four shapes `permissions.deny` used to miss — while `git branch --show-current`, `git worktree
  list`, `git branch --list 'feat*'` (after a listing flag a positional is a pattern),
  a plain `git push`, `git checkout -- <file>`, `git reset <file>`, a quoted
  `'git rebase'` and the commit message written as the canonical heredoc word are not
  (`GIT_NOT_DENIED`); that a push to `main` (round 2: `origin
  main` — a prompt until then — `-u`, `HEAD:main`, `+main`, `refs/heads/main`, `:main`,
  `--delete`, `--repo origin main`, `--repo=origin main`, behind `-C`, in a chain) is
  **denied** in both profiles with a reason naming LIFECYCLE rule 2 and
  `feature-close.sh`, while `main-x`, `mainline` and `main:x` still prompt; that
  both denies fire with no `CLAUDE_PROJECT_DIR` and no `cwd`; that any command chaining `cd` or
  `pushd` with another command is **denied** (`DENY`: separators `&&`, `||`, `;`, `|`,
  glued or spaced) with a reason naming the rewrite, while `cd`
  as an argument, in quotes, as a redirect target, in a heredoc body (including one
  behind a mid-word `#`), inside a `$(…)` substitution quoted or not (nested ones too,
  with a word after the `)` not read as a command) or on its own is not; that the four
  motivating shapes are approved once rewritten as a standalone `cd` and the command;
  and that a simple brace list is sent back with its expansion written out (it was
  approved until `../features/hook-allowlist-approval/`); that every
  bypass the audit found is refused (variable expansion, `--flag=value` paths, attached
  and combined short flags, sed's `w`, `git branch` mutation, exec-through flags,
  brace expansion to a path outside, a forbidden flag, `~`, or through nested, quoted
  or escaped braces, `|&`, a command hidden behind a mid-word `#` that shlex would read
  as a comment, relative paths and globs through symlinks,
  symlink-following recursion, redirects, a NUL byte); that the second audit's closures
  hold — an assignment at command position read as the program (`X=…/pytest src/a.py`
  executed `src/a.py`), an attached-value flag path (`grep -f/etc/hosts`), `ls -L`/`ls
  -RL`/`du -L` walking through a symlink out, `rg --hostname-bin`/`-z` and
  `git --textconv`/`--ext-diff` running an external program, `ruff --fix` and a bare
  `ruff format` rewriting the tree, `mypy --install-types`, and
  `capture_planning.py --force`; and the runner-write audit
  (`../features/runner-write-allows/`, `RUNNER_WRITE_PROMPT` against `RUNNER_READ_ALLOW`:
  ruff `--config 'fix = true'`/`--add-noqa`/`-o`, mypy `--python-executable`/`--*-report`/
  `--inst`/`@file`, pytest `--basetemp`/`--junitxml`/`--debug`/`-o`, `report.py` without
  `--self`, and a planted, linked or unpinned `report.py`/`gate.sh`; the fixture adds
  `x/`, `dir/analysis/`, `linked/`, `alink` and `glink`) — each beside the near-miss guard that must stay
  approved (`grep -d recurse`, `find -H`, `git log --format=%x41`, `ruff format
  --check`, `ls -la`, `du -sh`), so a closure that over-reached fails here rather than
  in a consuming repo; that every **opaque** shape is denied with a reason naming the
  rewrite — a heredoc into an interpreter, `-c`/`-e` code as a string (including behind
  `xargs` and `find -exec`), a pipe into an interpreter — with a redirect after it too
  (`ls | sh > out`, `ls | sh 2>&1`, `cat <<'EOF' | python3 > out`, `ls |` then `sh` on
  the next line), while an input redirect from a file is the script and keeps prompting
  (`ls | python3 < src/a.py`; `../features/hook-pipe-redirect/`) — a `$CMD`/`$(…)` program, a
  `$(…)` inside a path, a one-line `for`/`while`/`if`/`until`/`case` — while the
  exemptions are not: a heredoc feeding `cat`, `git commit -m "$(cat <<'EOF' … EOF)"`,
  `x=$(cd dir && pwd)`, a whole-argument `$(…)`, an interpreter named in a flag's
  VALUE rather than at a command position, and a *script's* own `-c`/`-e`
  (`python3 src/a.py -c conf.yaml`); that the `cat` exemption covers the heredoc's body
  and not the rest of its first line, so `cat <<'EOF' | python3` and
  `bash -c "$(cat <<'EOF' … EOF)"` are denies; that a line which does not tokenize at
  all — the seventh shape — is denied with a reason naming the **quote** (`UNREADABLE_DENY`: `cat 'x`,
  `cd 'x && ls`, `X='/p; cat $X`, `ls 'src`, none of which names git), while the same quote inside a heredoc body or behind a `#` still
  prompts; that single-quoted shell
  characters are literal while double-quoted ones are not — including **for the opaque
  scan**, which read a word's outer single quotes off before asking whether it held a
  substitution and so DENIED `sed -n '/```json/,/```/p' <path outside the root>` as a path
  decided at run time (it prompts now, and `grep 'a`b' README.md` is approved), while the
  unquoted forms `` cat `pwd`/README.md `` and `` `which ls` src `` are still denied and
  two new guards — ``sed -n 5p `pwd`/README.md``, `cat $(pwd)/src/a.py` — keep the
  narrowing from drifting into them; that each **rewritable shape** of the 2026-09-18
  design is denied with a reason carrying the member AS WRITTEN and the fix — a `$NAME`
  the shell expands (`grep x $FILE`, `cat "$HOME/.zshrc"`), a `~`, a brace group the
  expansion refuses (a quote or backslash mixed into an unquoted brace group, nesting,
  past the cap — while a comma-less `{a}`, `{a..c}`, find's `{}` and a brace a quote
  encloses (`jq -r ".[] | {name}" data.json`, `git show "stash@{0}"`) keep prompting,
  since bash expands none of them), a `..` **component** of a path token (`cat ../x`,
  `ls a/../b`, `--out=../x`, while `git diff main...HEAD` has none), a bare or relative
  `cd`/`pushd`, a line break outside a quote or a heredoc (`git commit -m "subject\n\nbody"`
  is one argument and keeps prompting), and a sequence mixing approved members with one to run alone
  (`grep x f && git commit -m m`, whose reason names the first as approved and the second
  to run alone) — each of which used to print nothing, and every one of which is moved
  from a prompting list rather than from ALLOW or DENY
  (`self/features/hook-rewrite-or-ask/NOTES.md` lists the moves); that a `sleep` — bare,
  by path, before or after another member (`SLEEP_REWRITE`) — is denied with a reason
  saying nobody polls and to run it in the background and wait for the notification, and
  naming the member (`ls && sleep 60` names `sleep 60`, ahead of the mixed-sequence
  rewrite), where each used to prompt (`self/DESIGN-2026-10-05-cloud-execution.md` §9); that the **ASK** class
  prints nothing at all (`git diff main...HEAD`, `x=$(cd dir && pwd)`, an all-ASK
  sequence, a pipeline, `X=1 make`, `cat README.md > f`, `cat /etc/hosts`, a CR, a NUL), with no
  `ask` decision anywhere in it; that a **file authored through
  the shell** (`../features/shell-write-rewrite/`) is denied with a reason naming the
  member as written, the Write and Edit tools and why (`AUTHORING_REWRITE`: `echo`/`printf`
  through every redirect operator and spelling, `cat`/`tee` fed a heredoc, a herestring or
  a pipe from `echo` with output to a path — the motivating `cat >> tests/test_x.py
  <<'EOF'` among them — and every `sed -i` spelling), that a literal-fed `tee` gets that
  reason and not the scratchpad one while a heredoc into an interpreter with an output file
  is still the opaque deny, that a chained `cd` on the same line
  still gets the chained-`cd` deny's reason (`AUTHORING_BEHIND_SHAPE_DENIES`), and that
  captured output, the commit-message heredoc, a quoted
  `>`, fd duplications, the non-file targets, a process substitution, `sed`
  without `-i`, `cp`/`mv`/`touch`/`mkdir`/`rm`/`ln` and a heredoc body full of redirects
  are not (`AUTHORING_NOT_DENIED`) — nine cases moved into that
  list from `PROMPT`, `OPAQUE_NOT_DENIED`, `ASK_CASES` and `MIXED_REWRITE`, whose `echo x >
  cd && ls` became `cat README.md > cd && ls` to keep its point
  (`../features/shell-write-rewrite/NOTES.md`); that `self/tests/fixtures/hook-replay-2026-09-18.json`
  replays with the verdict each record claims and each denial's reason (its `echo x > f`
  record is REWRITE now, and its `git stash list` record ALLOW, with `git stash pop` the
  git-deny record in its place); that `git stash list` and `git stash show` are approved
  (behind `-C <root>` too) while every mutating stash form — bare, a leading flag or
  pathspec, `push`/`save`/`pop`/`apply`/`drop`/`clear`/`branch`/`create`/`store`, an
  unknown subcommand, `git stash -q list` — is denied;
  that a read-only git subcommand **behind the global
  location options** is judged by the subcommand (`git -C <root> status`,
  `git --git-dir=<root>/.git log`, `git --work-tree=<root> status` approved; `git -C /tmp
  status` and `git --git-dir=/tmp/x log` prompt on the value; `git -c core.pager='sh -c
  id' log`, `git -C <root> -c core.pager=x log`, `git --exec-path=<root> log` and
  `git --namespace=x log` prompt because none of those names a location; `git --paginate
  log`, `git -p -C <root> log` and `git --no-pager -C <root> log` prompt because nothing
  else in front of the subcommand is read past; `git -C` and `git -C --git-dir status`
  prompt for want of a value; `git -C <root> -C /tmp status` prompts on the second value;
  `git -C <root> diff --ext-diff` prompts on the forbidden flag; and `git -C <root> branch
  new`, `git -C <root> worktree add x` and `git --git-dir=<root>/.git stash` are still
  **denied**) — 26 cases, since finding a subcommand must never be mistaken for approving
  it; that a worktree session
  cannot reach the main repo; and that a payload without `cwd`, with `cwd` outside the
  root, for another tool, or without `CLAUDE_PROJECT_DIR` approves nothing. `~` and
  `/etc/hosts` are symlink targets and command text only — nothing is read from
  either. Every payload here carries **no `session_id`**, so the hook writes no
  escalation state and every opaque command is a plain `deny`: the counter, the `ask`
  and the scratch entry point are `hook-escalation.sh`'s. The list of bypasses is
  `hooks/README.md` → What the audit found.
  **The approval through the one reader** (`../features/hook-allowlist-approval/`,
  `../DESIGN-2026-11-19-hook-allowlist.md` §6): `GRAMMAR_REWRITE` holds every line that was
  approved and is now sent back (the design's eleven rows among them, moved from the tables
  that approved them and never deleted), each with the words its reason must carry
  (`GRAMMAR_*_WORDS`: the shape's rewrite, and the word as written);
  `GRAMMAR_NOT_REWRITTEN` the same shapes on lines the hook would not approve anyway, which
  keep their prompt, and the comments the deny side still owns; `DEFECT_NOT_APPROVED` and
  `DEFECT_PROMPT` the design's three planted-link lines with the link planted in the
  fixture (`a >/dev/null b`, ``dir/`x``, `hid/.out`, each a link to `/etc/hosts`) and `ls
  src &`, `ls src;`, `cat =python3`, with `DEFECT_CONTROLS` the same lines made harmless,
  which are approved; `PATTERN_PROMPT` and `PATTERN_ALLOW` the pattern confinement (a
  hidden match, an absolute pattern, a `?`); `NEWLY_APPROVABLE` the three kinds of line
  that became approvable (a `<` or `>` in double quotes, a quoted operator word, a line
  the fail-closed rule refused), with `NEWLY_APPROVABLE_STILL_JUDGED` the same spellings
  around a path outside the root or a program not on the list, which still prompt; and
  `WRITTEN_PROMPT` the refusals kept from the old reader (an empty word, a quoted `~`, a
  brace in double quotes, a quoted glob character).
- `hook-grammar-differential.sh` — `simple_line` in `hooks/simple_line.py`, the reader of the
  simple-line grammar (`../DESIGN-2026-11-19-hook-allowlist.md` §1), checked against the
  shells themselves: the design's §4 checks 1 to 4. Checks 1 and 2 load the reader by path,
  never the hook; checks 3 and 4 load the hook too. **Check 4**
  (`../features/hook-allowlist-deny/`): over corpus C (`corpus_c`, `CHECK4_CASES` seeded
  lines built around a ref-moving git command, its words under every quoting, behind a
  prefix, a wrapper, a reserved word, a group, a subshell, a substitution, a heredoc, a
  comment, a line break or a redirect, in the grammar and outside it), per shell: when the
  shell itself invoked `git` with arguments the hook's `git_mutates` calls ref-moving,
  `main()` answered a deny, and the same deny each of `DENY_HOLDS_CALLS` times in one
  session, so a rewrite that decays to an `ask` does not pass. Against a vacuous pass: floors on how many lines moved a ref at all
  and on each side of the grammar (`MIN_REF_MOVING_LINES`, `MIN_REF_MOVING_EACH_SIDE`), and
  the same check run with a judge that never denies, and with
  `outside_grammar_git_reason` switched off, must each find lines. The hook's
  `orchestrator_record` is answered in the test (`ROLE_LOOKUP`): with a session id in the
  payload it is a git subprocess per call, and the role is not what the check reads.
  Three inputs. **The tables** `IN_GRAMMAR` and `OUTSIDE_GRAMMAR`: one line per condition of
  §1, each inside row with the reading the reader owes (words, pattern indexes, redirects,
  environment prefix, heredoc body) and each outside row with the name of the reader's
  condition that refuses it; read, never run, and every condition the reader defines must
  have a row. **Corpus A**: every string of up to three tokens after a fixed `p0 `, and
  40,000 longer ones from a fixed seed, over an alphabet of the stub programs, the git
  words and every character class the grammar admits or refuses (167,550 lines, about
  13,000 in the grammar). **Corpus B**: 3,000 lines built from the grammar's productions —
  quoted pieces with hostile contents, assignments, every redirect operator, heredoc words
  with hostile bodies — each with the reading the production implies. Every line of A the
  reader places in the grammar and every line of B is `eval`ed by each `bash` and `zsh`
  found under `/bin`, `/usr/bin` and `PATH` (zsh skipped with a line when not installed), in
  a subshell whose `PATH` names nothing and whose directory, also its `HOME`, is an empty
  one of its own, with `p0`, `a`, `b`, `git` and `cd` defined as functions that log their
  arguments and the value of `V`. No alphabet holds a `/`, so no line can name a path
  outside its directory; the one real program is `/bin/cat`, behind a `cat` function, which
  copies the heredoc word's body. Asserts **check 1**, per shell: each invocation the shell
  made is a command the reader returned (the same program and words, a pattern standing for
  itself or the names it matched, the same `V` prefix), each file created is a redirect
  target the reader returned, the shell's own `-n` reports no syntax error, and every command the line **owes** was
  invoked — the stubs always succeed, so each command runs unless a `||` skips its pipeline;
  a line is excused when a program is no stub, a word holds a pattern (zsh aborts on one
  that matches nothing), or a redirect reads a file or names a target no shell can open, and
  where the separators cannot be read off the text apart from the reader (a corpus A line
  holding a quote) only the first command is owed. Without it a shell-side expansion error
  that stops the command passed, which is how zsh's `V==ls` first went unseen; and
  **check 2**: the reader places every line of B in the grammar with exactly the reading
  its production implies. Against a vacuous pass: `KNOWN_DISAGREEMENTS` hands the comparison
  eight wrong readings it must flag, each shell must have invoked something on a floor of
  lines, a floor of lines must owe an invocation, and corpus A must place a floor of lines in the grammar. Prints each shell's
  elapsed time against a 60-second budget it does not assert (about 20 seconds a shell
  here, the drivers run in parallel). The driver is written for bash 3.2 as well (no
  `mapfile`), which this container cannot run. **Check 3**
  (`../features/hook-allowlist-approval/`): the hook is loaded in-process under the local
  profile with the three stub programs added to its `READ_ONLY_PROGRAMS`, and every line of
  corpus A, corpus B and the tables (about 170,000) is put to its `main()` as a Bash
  payload, in a pool of forked workers; every line `main()` answers `allow` for must pass
  the test's own statement of the design's "Approvable" tier (`approvable`, written from
  the reader's output and sharing no code with the hook: in the grammar, no environment
  prefix, no heredoc word, no `..`, line break or NUL in a word, no redirect but `2>&1` and
  an output to `/dev/null`). Against a vacuous pass: `main()` must approve a floor of
  lines (`MIN_APPROVED_LINES`, 1,000), each row of `APPROVED_BY_MAIN`, no row of
  `NEVER_APPROVED` (the shapes the old reader approved, and lines in the grammar the tier
  refuses) and no row of `REFUSED_BY_THE_RULES` (lines the tier passes and the per-command
  rules refuse). Depends on the reader's `CONDITIONS`,
  `MAX_LINE_CHARS` and the `Command`/`Word`/`Redirect`/`Assignment` fields, and for check 3
  on the hook's `main`, `READ_ONLY_PROGRAMS` and the decision JSON it prints.
- `hook-readme-contract.sh` — "The contract" in `../../hooks/README.md`, the one place the
  hook's guarantees are stated (`../DESIGN-2026-11-19-hook-allowlist.md` §5): every
  guarantee has a gate test that exists. Reads the section's table (`| # | Guarantee | Held
  by |`) and asserts that it has the rows G1 to G7, each once, and that no "Held by" cell
  names a test file that does not exist under this directory, a file `../gate.sh` does not
  record, a table none of the cell's files assigns (a family is written `ENTRY_*`), or a
  numbered check ("check 3", "H20", "10d") its file's text lacks; and that every cell names
  a test file. So that it can fail: the same reading with one cell planted (no test, a
  missing file, a table nobody assigns, a check the file lacks) reports that cell and no
  other. Reads files only; no hook is run. Depends on the README's heading `## The
  contract`, the table's three columns, and the convention that a name in backticks in a
  "Held by" cell is a test file or a table.
- `hook-editable-inputs.sh` — the inputs the hook decides on that an agent can change
  (`../features/hook-editable-inputs/`), every row the real hook fed a real payload in a
  throwaway root: a consuming repo with the hook vendored (a feature in each layout, each
  with a `rulings.md`, `analysis/` beside the hook, and an orchestration record at the old
  vendored place) and agentTooling's own shape. The hook's git reads a `HOME` the test owns
  and no system config, so each row decides every key. Three tables, each named by a row of
  `../../hooks/README.md` → "The contract". `PROTECTED_WRITES` (G8): a Bash line naming a
  feature's `rulings.md`, anything under the hook's own `hooks/`, the vendored
  `analysis/roots.py`, or a git directory's `config`, `config.worktree` or `hooks/`, that
  is not an approved read, is `ask` in an attended session and `deny` under
  `AGENTTOOLING_HEADLESS`, in both layouts and under both profiles: `cp`, `mv`, `tee`, a
  redirect, `ln`, `install`, `rsync`, `dd of=`, `sed -i`, `rm`, `git restore`, `git
  checkout --`, a relative, `./`, doubled-slash, absolute, quoted, other-case or
  pattern spelling, the directory as a `-t` target or a copy's destination, a bare name
  from a cwd inside the directory, the path inside a `bash -c` string, and the path
  written out on a line outside the grammar; five repeats in one session are each still
  answered (no decay); and a pattern matching 300 paths is asked about in the grammar and
  left alone outside it. `LOCATED_WRITES`: a relative path behind `git -C <dir>` (chained,
  behind another global option, absolute, from a subdirectory) is read from where git runs,
  so `git -C <feature dir> restore rulings.md` is the rule's answer and `git -C plans
  restore agentTooling/hooks/policy.py` is not; a `-C` pattern is the git table's deny.
  `REWRITE_SHAPES` (security audit round 1, B1): fourteen shapes the hook sends back for a
  rewrite, each checked to be a deny without a protected path, are still a `deny` on the
  first attempt with each of four protected paths on the line, attended and headless;
  three of them repeated five times in one session are the deny for the two attempts it
  holds and then the rule's `ask` (headless: `deny`), never silence; and a named line with
  no rewrite shape clears the session's rewrite count as the silence it replaces did. `PROTECTED_READS`: `cat`, `head`, `grep`, `wc`, `bash -n` and a
  read-only git of the same files are still approved; `PROTECTED_UNTOUCHED`: a sibling
  file, `git add` and `git commit` of a protected file, a test that shares the hook's
  basename, and a hook module run as a program never get the rule's answer. `CLASSIFIER`
  (G9): with the vendored `analysis/roots.py` edited to answer stranded always, stubbed to
  print the go-ahead, symlinked, missing, or beside a planted `routing.py`, sibling module
  or `__pycache__`, the orchestrator's move of agentTooling's shipped record, an ambiguous
  one, one with no feature and one whose earlier fence lists an agentTooling feature is the
  allowlist denial, and the move of a stranded own record is approved with the classifier
  untouched or edited; `CLASSIFIER_AGREES` runs `roots.py stranded` and the hook over the
  same eighteen records and holds the two equal on every row (since
  `../features/orchestration-classifier-gaps/` both read every fence and normalized repo
  names through `orchestrator_role.record_repo_keys` and `shared_rules.record_repo_key`: an
  earlier fence listing an agentTooling feature, or one that is no record, is refused by both;
  a consumer feature in an earlier fence only, ` consumer`, `consumer.git` are stranded to
  both; `agentTooling.git` or its origin url beside the consumer, a `repo` that is no string,
  are refused by both); and a classifier file
  that is a symlink or missing still refuses the move of a stranded record, restored
  approving it again. Two restated values are held: the rows name the rulings file as
  `plan-runner-roots.sh`'s `OWNER_RULINGS_NAME` does, and the shipped record's repo name
  is asked of `analysis/` (`roots.SELF_CORPUS_IDENTITY`), so the hook's
  `ORCHESTRATOR_TOOLING_REPO` parting from it fails the ambiguous rows. `CONFIG` (G10): `git log` and `git status` are approved under an
  empty config, a developer's common keys (each alone too) and the cloud container's own,
  and not approved when the repository config, the global config, an included file, an
  `includeIf` file, `config.worktree`, `GIT_CONFIG_COUNT`, a `GIT_CONFIG_GLOBAL` file or a
  `GIT_CONFIG_SYSTEM` file holds a `!` alias, `core.pager`, `diff.external`,
  `core.fsmonitor`, `core.hooksPath` or an unknown key (and six more for the first three),
  with no program any key named having run; behind `-C`, from a subdirectory and for every
  read-only git subcommand; when the config listing fails or does not parse; and with
  `--show-signature`, a `%G` format or the `signature` atom in a `git branch` `--format=`
  or `--sort=` value (other formats and sort keys still approved); the orchestrator's record move is held to the push's
  keys too (approved under an empty config, not under a key off the list). In a cloud container the container's live config is
  one more approving row. The own-branch push's rows are `hook-cloud-profile.sh` Q11.
  Because an approved git read now depends on the config, `allow-repo-commands.sh`,
  `hook-escalation.sh`, `hook-grammar-differential.sh` and `hook-orchestrator-role.sh` hand
  the hook `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1`, as
  `hook-cloud-profile.sh`'s `hook_env` already did: a developer's own `~/.gitconfig` (a
  pager, a `!` alias) must not turn an approve row red.
- `hook-escalation.sh` — the other half of the same policy, with `$TMPDIR` redirected to
  its own `mktemp -d` for the whole run, since that is where the hook keeps its state.
  One throwaway root, a scratch directory holding `x.sh`, `x.py` and a symlink out, and
  the same root's basenames repeated in an `elsewhere/` directory. Asserts that two
  opaque commands in a row are denied and the third is `ask`, with a reason saying the
  command is still unreadable after the two rewrites and is the human's call; that a
  readable command between them resets the counter whether it is approved (`ls src`),
  merely refused (`rm -rf src`) or itself denied for one of the older shapes
  (`git worktree add x`) — "readable", not "approved", is the rule; that two session ids
  count independently and a payload carrying an `agent_id` counts independently of its
  parent session, which is how a delegate is told from the session it shares a
  `session_id` with (Claude Code hooks reference: `agent_id` is present only inside a
  subagent call); that a corrupt, empty or absent state file counts as zero rather than
  crashing or denying, and a payload with no `session_id` is denied every time and never
  escalates; that every state file lands under the redirected `$TMPDIR`, one per counted
  session, and nothing is written into the project root; that `AGENTTOOLING_HEADLESS`
  turns the escalation into silence while the counter still advances, so the same
  session asks the moment it is not headless, and changes nothing below the escalation;
  and that with `AGENTTOOLING_SCRATCH` set, `bash <scratch>/x.sh` and `python3 [-B]
  <scratch>/x.py` are approved although they are outside the project root — **with
  arguments**, each of which must itself be confined (an absolute or relative path inside
  the project root, a file inside the scratch directory, or a bare flag) — while the
  same basename elsewhere, a symlink out of the scratch directory, a missing file, an
  argument outside both roots (`/etc/passwd`, a file beside the scratch directory, a link
  out of it), a flag BEFORE the script (`bash -x`), `sh`, direct execution and every one
  of them
  with the variable unset are not. Existence never decides a relative argument (round 2,
  NOTES ruling 17): `bash <scratch>/x.sh new-output.txt` is approved although the file
  does not exist yet, because it resolves inside the project root, while `… ../x` and
  `… --out=../x` prompt because `../x` resolves outside both roots — whether or not `../x`
  exists. Those three full-hook commands prompt either way, though, because
  `command_allowed`'s `UNANALYSABLE` guard refuses any command holding a literal `..`
  before the scratch logic runs — so this file also loads the hook as a module, the same
  way `policy-table.sh` does, and calls `scratch_argument_allowed` directly on all three
  values, plus a fourth check that creating the file `../x` for real does not flip its
  answer. Those same two commands are **denied** now rather than silent (§7d): a `..`
  component in a path token is a rewritable shape, answered before the scratch logic
  exactly as the `UNANALYSABLE` refusal was. Its §9 is the 2026-09-18 design's half of the
  escalation: a `$NAME`, a `~`, a `..` component, a relative `cd` and a refused brace
  group are each denied on a fresh session, two of them in a row escalate to `ask` on the
  third whatever mix of shapes got there, a command of the **ASK** class (`cat README.md >
  f`, a captured output, which prints nothing — `echo x > f` was this resetter until
  `shell-write-rewrite` made it a REWRITE) resets the counter so the next one is a deny
  again, and a headless runner prints nothing at that escalation while the counter still
  advances. §9h–9i: a file authored through the shell counts the same way — two
  (`echo x > f`, a `cat` heredoc into a file) are denied and a third (`sed -i`) is the
  `ask` with the escalation's own reason. §10: outside the grammar, a line that names git
  never decays — five lines in a row that name git and do not tokenize (10a: `git push -f
  origin y⏎echo '#`, `git rebase 'main`), five that bash parses (10c: `git commit -m
  "$(echo "it's")"`, `git status # it's`) and five that bash refuses behind an ANSI-C quote
  (10d: `git push -f origin y⏎echo $'\'' "`) are each a `deny`, never the `ask`, while the
  same shape with no git on it (`cat 'x`) still decays on the third (10b); 10e: that deny
  neither counts an attempt nor clears the count, so two rewrite denies with git lines
  between them still make the third an `ask`. Depends on
  `OPAQUE_REWRITE_ATTEMPTS` being 2 and on
  the state directory being an explicit name under `$TMPDIR`. No model, no network.
- `hook-cloud-profile.sh` — the hook's **profile** half
  (`self/features/review-base-and-cloud-hook/`): the git deny's reason chosen by profile,
  and the two cloud-only denies of `hooks/policy.py`'s table. Four fixtures under one
  `mktemp -d`: **C**, a consuming repo on its assigned branch `claude/feat-x` with the
  hook files (`allow-repo-commands.sh`, `policy.py`, `env_profile.py`) vendored under
  `agentTooling/hooks/`, a tracked manifest whose `branches[0]` is that branch (and which
  mentions another branch in prose), and a bare origin holding `main`, the branch and a
  `remote-only` branch with no local twin; **S**, agentTooling's own shape (the hook at
  `<root>/hooks/`) on `claude/other` with no feature; **D**, a detached HEAD; **N**, no repo
  at all. Each call feeds the copied hook the real payload with the profile pinned
  (`AGENTTOOLING_PROFILE` set, `CLAUDE_CODE_REMOTE` cleared) except where detection itself
  is the point. A fifth fixture, **M**, is a repo checked out on `main` itself. T: **the
  table** — each case with its local and its cloud answer, each run under both: reads
  approved in both; `git switch main`, `git checkout main` prompt locally and are denied
  in the cloud; `git checkout -b x` denied in both; round 2's **push to `main`** denied in
  both, every spelling (`origin main`, `-u`, `HEAD:main`, `x:main`, `+main`,
  `refs/heads/main`, `HEAD:refs/heads/main`, `main:main`, `--repo origin main`,
  `--repo=origin main`, `:main`, `--delete`/`-d origin main`, `--dry-run`, a quoted
  `'main'`, `upstream main`, two refspecs, `git -C <root> …`, inside a chain), while
  `mainline`, `feature/main`, `main-x` and `main:x` keep round 1's answers and `git log
  main`, `echo '…'` and a commit message carrying the text are untouched; `--repo
  <r>`/`--repo=<r>` read as naming the remote (`--repo origin x` refused in the cloud,
  `--repo origin <current>` a prompt) and a bare `--repo` a prompt; plain `git push`, `git push origin
  HEAD[:<current>]` prompt in both; `git push [-u|--set-upstream] origin <current>` — quoted, and with
  `2>&1 | tail -3`, `2>&1` or `2>/dev/null` after it, a descriptor being the redirect's and not a
  refspec — prompts locally and is **approved** in the cloud (`self/features/cloud-checkpoint-push/`:
  `own_push_allowed`; fixture C's origin is a fixed https url), while the same push behind `git -C <root>`
  or `-C <root>/agentTooling` now prompts in both (`self/features/own-push-real-gitdir/`), and
  `+<current>`, `upstream`, an extra flag (`--no-verify`, `-o`, `--repo`), `refs/heads/<current>`,
  `<current>:<current>`, a doubled branch and `--git-dir`/`-c` before `push` keep their prompt, a force
  (`--force`, `-f`, `--force-with-lease`, `-u --force`) is denied in both and another branch denied in the cloud;
  a push approved in the cloud inside a chain with `git status` is a rewrite denial locally; Q: the same push on a
  branch no tracked manifest names `branches[0]` (a manifest listing it second, one only mentioning it,
  agentTooling's own shape with no feature, a detached HEAD, no repo) is approved under neither profile, a checkout
  on `main` and a chain with a refused member are not approved; Q5 (hook-audit-gaps, B3): `branches[0]` is read from
  the manifest committed at `HEAD` — an uncommitted edit naming the current branch is not approved, a committed one
  is, and an uncommitted edit away from a committed one does not withdraw it; the T table also holds B2
  (`git push origin <b> "2">/dev/null` and `\2>/dev/null`, a quoted or escaped digit, refused in the cloud; green
  since #139) and `-fu`/`-uf` (a force bundled into short flags, refused in both), and a command after a heredoc's
  body (`cat <<EOF⏎x⏎EOF⏎git push origin main`, glued `;<<`, `&&<<`, an `EOF)` line) is denied,
  as is every line outside the grammar that names git, under both profiles: behind `!`,
  `time`, a group, a bracket pattern or a comment, and each line the audits of the earlier
  deny side found (a comment or a continuation that hides a command, a heredoc body bash
  ends early, an open quote after a git command, an ANSI-C quote;
  `../features/hook-audit-gaps/NOTES.md` has their history), while the same shapes on a
  line that names no git take the verdict layer's answer
  (`../features/hook-allowlist-deny/NOTES.md` lists the 144 cells that feature moved); in
  the grammar the table judges the words bash runs (behind an environment prefix or a
  wrapper, a pattern for a location, an abbreviated long option, a short cluster); R7: the
  `"$(git branch --show-current)"` push is outside the grammar and refused in both
  profiles, with a reason that names the substitution and the rewrite (run it first, write
  its output in as a literal) and nothing of the lifecycle's, and that literal push is
  approved in the cloud; R8: eight such lines (nested and past-the-cap braces, a shift, a
  run-on heredoc, `a=(x)#b`) get the outside-grammar git deny, with its reason, on a third
  attempt too, so it does not decay; Q6: a `refs/replace/` entry over the committed
  manifest's blob does not approve the push (the fixture proves the ref is live first);
  **Q7 is own-push-real-gitdir's**: the audit's
  evil2 and evil3 plants (plain files under `plans/`, no `.git` in any path) are prompts behind `-C` (relative and
  absolute, with `-u` and `--set-upstream`), from a cwd inside the plant, with `GIT_DIR` in the hook's environment
  and behind `--git-dir` or a `GIT_DIR=` prefix, and nothing planted runs; the approved shape has nothing before
  `push` and the cwd is the root; one row per config key that redirects or executes, per `push.default` value, per
  origin url shape (two values, ssh, scp-like, `ext::`, a local path, an applying `insteadOf` and `pushInsteadOf`),
  per hook a push runs (file and directory), a `core.worktree` elsewhere, `core.bare=true` and a bare-repo shape
  planted in a vendored root are prompts, while the plain push, `-u`, `--set-upstream`, a chain with a read,
  `push.default=simple`/`current`, the container's own non-applying `insteadOf`, an `http://` url, a linked worktree
  and a root that is a subdirectory of its checkout approve; every mutation is undone after its row and a last
  row proves the fixture approves again; **Q8 is own-push-credential-keys'**: `credential.helper` (the audit's
  `!f() { touch …; … }; f` form), a url-scoped `credential.<sub>.helper` and a mixed-case subsection, `core.askPass`
  and a helper in the global config only (`GIT_CONFIG_GLOBAL`) are prompts, as is a non-empty `GIT_ASKPASS` or
  `SSH_ASKPASS` in the hook's environment, as is an empty subsection written as raw text
  (`[credential ""]` helper in the repo config and in the global config, `[includeIf ""]`, `[hook ""]`,
  `[branch ""]`), while an empty one, `credential.interactive=false` and
  `credential.<sub>.username` approve; each mutation is undone and no helper runs, and `hook_env` hands the hook no
  inherited `GIT_ASKPASS`/`SSH_ASKPASS` and no system or global git config (a row sets its own), so a developer's
  own credential helper or IDE askpass does not turn the approve rows red; **Q10 is
  own-push-transport-keys'**: one row per transport key family, mixed case, bare and
  `http.<url>.` (`http.proxy`, `remote.<any>.proxy`, `sslVerify`, `curloptResolve`,
  `sslCAInfo`, `sslCAPath`, `sslCert`, `sslKey`, `cookieFile`, `saveCookies`, `proxySSL*`,
  `sslBackend`, `extraHeader`, `emptyAuth`, `followRedirects`, `pinnedPubkey`, an unknown
  `http.*` variable, and a url-scoped `sslVerify` in the global config only) is a prompt,
  while `http.proxyAuthMethod` (the cloud sets it) and the other kept tuning variables
  approve; **Q11 is hook-editable-inputs'**: a key the hook's config allowlist does not
  name (an unknown key, a `!` alias, `core.pager`, `diff.external`, `core.gitProxy`,
  `trace2.eventTarget`, `remote.origin.uploadpack`, `protocol.ext.allow`, a
  `filter.lfs.clean` that is not git-lfs's own, `ssh.variant`), in the repo config, the
  global config or `GIT_CONFIG_COUNT`, is a prompt, and the cloud container's own keys
  approve. In the T table a redirect after `git push origin x` is still refused in the
  cloud and after `origin main` in
  both (`self/features/ablation-harness-fixes/`) — a switch to the current branch and every file checkout (`-- f`, `f`,
  `HEAD -- f`, `main -- f`, `-p f`) prompt in both; a git command behind an environment prefix is judged as the command it
  is (`X=1 git switch main` prompts locally and is refused in the cloud;
  `AGENTTOOLING_PROFILE=local git push origin main` is denied in both); and the
  rest of the cloud-only shapes (`-`, `--detach`, `--orphan`, a sha, a remote-only
  branch, `HEAD:x`, `x`, `--all`, `--mirror`, `--tags`, `--prune`, `--delete`, `-d`, `:x`,
  `+main`, `refs/heads/main`, two refspecs, and `git -C <root> …`). R: the local reason is
  today's (`.worktrees/<slug>`, the primary checkout); the cloud reason names the branch,
  the started feature and `./agentTooling/feature-close.sh feat-x`, `LIFECYCLE` rule 2 and
  `feature-start.sh`, and never `.worktrees` or "primary"; the two differ; S's names
  `./feature-start.sh --self` and its branch. R5–R6: locally a push to `main` gets its own
  reason (agents never push `main`, `feature-close.sh`'s PR, nothing cloud-specific), not
  today's; in the cloud, on **M**, a plain `git push` is refused with the cloud reason
  naming `main`, and `git push origin main` gets the cloud reason. F: a detached HEAD and
  no repo keep today's prompt for the cloud-only shapes while `git checkout -b x` and a
  push to `main` are still denied (with the cloud reason), and an invalid
  `AGENTTOOLING_PROFILE` gives today's answers and today's reason (and the local
  push-to-main reason); F4: malformed pushes (`--repo` with no value, `-o`, `:`, `+`,
  `''`) never crash the hook in either profile. P: `CLAUDE_CODE_REMOTE=true` alone is
  cloud, neither variable is local, and `AGENTTOOLING_PROFILE=local` wins. H (the hook
  loaded as a module): the unreadable-ledger path and the bash check. `ledger_verdict` puts
  a line to the hook's `read_line`, `unreadable_ledger_refuses` and
  `invokes_build_script`, and `ledger_is` holds each row to a run, a read, or — when the
  reader itself places it outside the grammar, which is exactly the rows of
  `LEDGER_REFUSED_OUTRIGHT` — refused outright, never passed as a read. The rows, by
  check — H3: a build script after a heredoc's body;
  H4: a globbed build script beside a quoted `<<` or a `<<<`; H6: one behind a comment's
  quote, a line continuation, a reader piped into a launcher and `bash -c`, and a comment
  that holds no command; H15: one behind a comment's backslash or a `)#`, a continuation
  outside a comment that joins the name, and a comment that ends in a backslash; H7: a
  launcher the denylist lacks cannot hide a build script's glob,
  with the coarse rule's cost pinned (a bare glob to a non-exempt command is a run); H9: a
  build script FED by input redirection (`bash < run-plans.sh` is a run; `<>`, `N<`,
  `{fd}<`, glued, quoted, before the program), while `cat < run-plans.sh` and `sort <
  run-plans.sh` are reads; H10: beside a reader that names one, any command that is no plain
  filter launches it (`| unshare sh`, `| ash`, `| ./sort`, `| sort
  --compress-program=sh`), a filter does not; H11: bracket expressions, a pattern glued to
  an operator, a pattern in an assignment's value, and git's exec flags abbreviated or
  clustered. `RETIRED_READER_LINES`: 165 lines (comments in doubt, heredoc bodies and
  delimiters, line continuations, quotes left open), each put to `main()` in C under the
  local profile at the verdict pinned for it; outside the grammar none is approved, and
  each that names git is denied with the reason that says so. H20, which holds G3 (a line
  is approved only when the system bash parses it): `bash_refuses` runs `BASH_SYNTAX_ARGV`
  (`bash --norc --noprofile -n`, no `-c`, no file, the text on stdin) under
  `BASH_SYNTAX_ENV` (`PATH` alone) and `BASH_SYNTAX_TIMEOUT_SECONDS`; seventeen texts that
  would create a canary file (a command, a substitution in a word, a body or an expansion,
  a redirect, a trap, an alias, a function, `eval`, `exec`, `set +n`) create nothing, with
  `BASH_ENV`, `ENV` and `SHELLOPTS` set in the test's own environment; bash parses a quoted
  substitution whose inner quotes hold an odd quote and a well-formed ANSI-C quote, and
  refuses a quote or a head it never closes, a heredoc never terminated (exit 0 and a
  warning), a NUL and a character that does not encode; no deny asks it — a line that
  names git outside the grammar is denied whole whether bash parses it or not, and
  `BASH_REFUSALS` stays empty over lines the hook denies, sends back or leaves to the
  human; the check **fails closed** — with no bash on the `PATH`, a program that cannot be
  run, a timeout, a non-zero exit and output on a zero exit (the constants patched in the
  loaded module) a line counts as refused and the denies stand as they were;
  `command_allowed` asks it once about a line it is about to approve and never about one it
  refuses first, each fail-closed case withdraws the approval (`command_verdict` answers
  `VERDICT_ASK`), and `main()` prints nothing for an approvable line when bash refuses
  it. A `hooks/` copied without `simple_line.py` approves nothing, denies a line that
  names git, and its raw-text rewrites still answer; a git command with a brace word is
  denied whole. H14: a sixth fixture, a checkout whose `.git` names no directory (the
  ledger unreadable), where a build script piped into a shell is the role deny, a
  redirect-fed script, a launcher and a pattern get the SAME deny on a third attempt, a
  row outside the grammar (`H14_REFUSED_OUTRIGHT`) gets `UNREADABLE_LEDGER_REASON`, and a
  read is not refused; H5: with the role ledger unreadable, `build_script_denial` refuses
  any line outside the grammar and any raw command holding a substitution, a heredoc (the
  canonical heredoc word among them) or a herestring with `UNREADABLE_LEDGER_REASON`,
  which names the repair and the rewrite, and leaves a plain read alone. Table T also holds: a
  line with a git word and a substitution, backtick, `<(`/`>(`, `<<` or `case` is never
  `allow`, and a quoted `<<` or a `<<<` never switches the git deny off. X: under a
  logging `git` stub first on `PATH`, no case runs git locally (nor on **M**) but the two
  `git config --list -z` probes an approved git read is held to (hook-editable-inputs,
  G10; X1c: a local command that is no approved git read runs none at all), a local push
  to `main` is refused and runs none (X4), a cloud read or non-git command runs none but
  those probes, two per git read (X2), and
  a cloud `git switch main` does (the stub is live). O: the off-branch remedy
  (`../features/cloud-off-branch-remedy/`) — clones of the origin on `main`, **OB** with
  the manifest only on the feature's branch and **OM** with it tracked on `main` too:
  `git checkout`/`git switch` to the branch, `origin/<branch>`, `--detach origin/<branch>`
  and `checkout -b <branch> origin/<branch>` are refused with the off-branch reason (the
  branch, the slug, a fresh session, the human; never "push only `main`" or "Commit on
  `main`"), locally they still prompt, a branch no manifest names keeps the existing
  reason, the feature's own branch is unchanged, and on a detached clone **OD** the
  `-b` shape names "a detached HEAD", and so does a plain checkout of the branch, which
  would move the working tree off HEAD (O7; still a prompt locally, O7b). A: the
  cached-clone attach (`../features/detached-at-branch-tip-attach/`) — **AD**, a clone
  detached exactly at `origin/<branch>` with the local branch one commit behind:
  `checkout -B`, `switch -C`, `branch -f`, a plain checkout or switch of the branch and
  `checkout -b x` are refused naming `./agentTooling/attach-branch.sh <branch>`, the
  feature and that a fresh session will not cure it, never "push only"; `checkout
  origin/<branch>`, `switch --detach`, `checkout HEAD`, a file checkout and a read are
  not refused; locally `-B` keeps today's reason; **AE** (local branch already AT HEAD)
  lets a plain checkout through; **AN** (local branch holding a commit HEAD lacks), OD
  (HEAD not the tip) and a tip no manifest names (`remote-only`) are refused WITHOUT the
  attach remedy, and a plain checkout of `remote-only`, HEAD's own commit, is not. X5 pins the
  probe count of a refused cloud non-switch (`git push origin x`: two head reads and the
  reason's one manifest grep; `git reset --hard`: one and one), so the off-branch block
  never costs another command a git call. Depends on the
  manifest fence's `branches[0]` and on the hook finding its repo shape from its own path.
  No model, no network.
  The T table also carries the rows `../features/hook-allowlist-approval/` moved, each
  under a comment naming it (four literals the fail-closed rule refused, now approved;
  `a#b` and `{a,b}` on a git read, now sent back).
- `hook-wiring.sh` — (extended by `../features/orchestrator-role-guard/`: the hook is wired
  twice, a `Bash` and an `Agent` matcher running the same script; every complete fixture
  carries both entries, a file with the Bash entry and no Agent one — case `no-agent` —
  reports `UNWIRED` naming `Agent hook entry` and the write adds exactly it after the
  repo's own, nothing doubled; `--self --write` writes two guarded entries.) Thirty-four throwaway repos, one per starting state of
  `.claude/settings.json` (absent, unrelated content, hook only, deny rules only, a
  partial deny list with a repo's own rule in it, the hook and the `Edit` rules but no
  `Bash` rules, everything but the ask rule, everything but the sandbox block, complete,
  complete plus the retired `Bash(git stash:*)` and a repo's own rule, complete plus the
  retired `Edit(**/agentTooling/hooks/**)` deny beside the ask rule that replaced it —
  every consumer's shape before `claude-md-chain`, the deny removed and the ask kept —
  the two retired narrow vendored asks (`Edit(**/agentTooling/hooks/**)`,
  `Edit(**/agentTooling/self/orchestrations/**)`, `RETIRED_ASK`; `vendored-edit-ask`)
  beside a repo's own ask rule and the records ask, and again beside the tree-wide
  `Edit(**/agentTooling/**)` ask: `--check` names the retired asks (and the missing broad
  rule), `--write` drops exactly those two by string, appends the broad rule and keeps the
  repo's own — and `--self` writes neither spelling —
  a sandbox block
  carrying the repo's own domain, `denyRead` path and `excludedCommands`, a sandbox
  switched off by hand, the complete block with only `enabled` flipped against the
  generator's switch, a different hook, twelve malformed shapes — a non-object `sandbox`,
  a non-list `allowedDomains`, and an explicit `null` for `sandbox`, `allowedDomains` and
  `permissions.deny`, which a write used to crash on, among them), complete but for the
  `SessionStart` entry, a repo's customised spelling of it, a repo's own unrelated
  SessionStart hook, a non-list `hooks.SessionStart` — plus four more for the two modes.
  The complete fixtures carry `WIRED_HOOKS` (both entries) since execution-profiles; every
  consumer write must leave exactly one SessionStart hook naming `cloud-setup.sh` — the
  generator's own `SESSION_ENTRY` (no matcher, no guard: the script guards itself) when it
  added one, the repo's spelling when it had one, after the repo's other SessionStart
  hooks — a file missing only it reports `UNWIRED` naming it and nothing else, and
  `--self` writes none. The `Bash` deny list is **imported** from `hooks/policy.py` rather than
  retyped, so a rule added to the table reaches this file with nobody editing it.
  Asserts `hooks/wire-settings.py --check` and `--write` report the
  documented status and exit code and agree; that after a write every deny rule and the
  ask rules are
  present (in a consumer, the whole vendored tree `agentTooling/**`, the
  orchestration-record rule `plans/orchestrations/**` and the owner-rulings rule
  `plans/features/*/rulings.md`, `ASK`; under `--self`, `hooks/` and
  `self/features/*/rulings.md`, `SELF_ASK`; `../features/owner-brief-scope/`, round 2) —
  the ask rule in `permissions.ask` and not in `permissions.deny` — and exactly
  one hook entry names the script; that nothing the repo had is
  removed or changed, including a hand-customized hook path and whatever it had under
  `allow` — which stays exactly as it was in every case, absent included; that a second
  write is `kept` with the file byte-identical and `--check` then says `in-sync`; that
  malformed files (a `permissions.ask` of the wrong type among them) are `INVALID` in
  both modes and untouched; that a file carrying the
  hook and the `Edit` rules and no `Bash` rules reports `UNWIRED` naming the count of
  missing `Bash` rules and no other gap, and that the write then appends exactly those,
  in order; that a file missing only the ask rule names it and nothing else; that a
  file carrying a **retired** rule (`policy.retired_bash_deny_rules()`) reports `UNWIRED`
  naming it to remove, the write takes out exactly that rule where it stood, and no case
  leaves one behind — the one removal the merge makes; that every written file carries
  the **sandbox block** (`self/features/runner-sandbox/`) — `enabled` equal to
  `wire-settings.py`'s `SANDBOX_ENABLED` switch (`SANDBOX_ENABLED_EXPECTED`, **false**
  since `self/features/sandbox-consumer-reads/`; flip the two together),
  `failIfUnavailable` true and `allowUnsandboxedCommands` false (once the switch is on,
  Claude Code's built-in write deny of `.git/hooks` follows from them), no `autoAllowBashIfSandboxed`, the three secret `denyRead` paths and never `~`
  or `~/.claude`, every generator domain (read from a fresh write, not retyped, with the
  seven-domain minimum asserted beside it) and no duplicates — that a repo's own domain,
  `denyRead` path and unowned sandbox key are kept first and in place with the
  generator's entries appended after, and that a hand-set owned value is set back to the
  generator's in either direction — a file with only `enabled` flipped against the switch
  reports one owned setting and is written back to the generated block; that
  `--self` writes the guarded command `test ! -f
  "${CLAUDE_PROJECT_DIR}/hooks/allow-repo-commands.sh" ||
  "${CLAUDE_PROJECT_DIR}/hooks/allow-repo-commands.sh"` (`SELF_HOOK_COMMAND`) and the ask
  rules `Edit(**/hooks/**)`, `Edit(/hooks/**)` into `.claude/settings.json` alone — no
  `settings.local.json` — and differs from an ordinary run in nothing else but the absent
  SessionStart entry — the two files are compared with those swapped and that entry
  dropped — while `--self --check` on a vendored file reports `UNWIRED`
  (`self/features/self-cloud-bootstrap/`). Its last phase is the **byte-for-byte** half
  (`self/DESIGN-2026-09-17-policy-module.md` §3): a hand-added allow rule, an UNGUARDED
  hook command, and a merely REORDERED deny list each fail `--self --check` — all three
  of which the merge check read as complete — the message names the file, the line and
  the entry, `--self --write` restores the generated bytes exactly; a missing file is
  `missing` naming the regenerate command with the repo's path, and the write puts it
  back as `created`, still with no `settings.local.json`;
  `--self` writes the same sandbox block an ordinary run does with `enabled` per the
  switch, and a hand-added allowed domain (named in the message) or an `enabled` flipped by
  hand against the switch fails `--self --check`,
  and this checkout's own tracked file passes the same call `self/gate.sh` records.
- `self-settings.sh` — agentTooling's own policy, `.claude/settings.json`, is one file,
  **tracked** and generated (`self/features/self-cloud-bootstrap/`, which reverses
  `self-settings-untracked/` and replaced its own round-1 `SessionStart` bootstrap).
  Stages the real `hooks/{policy.py,wire-settings.py,allow-repo-commands.sh}`,
  `self/worktree-setup.sh`, `self/gate.sh`, `.gitignore` and the generator's file into
  throwaway git repos and asserts: **0** — the generator writes exactly that one file into
  an empty directory, with no `permissions.allow`, no `SessionStart` entry, and as its one
  `PreToolUse` command the guarded `test ! -f "${CLAUDE_PROJECT_DIR}/hooks/allow-repo-commands.sh"
  || "${CLAUDE_PROJECT_DIR}/hooks/allow-repo-commands.sh"`; **A** — in a fresh standalone
  worktree the tracked file is byte for byte the generator's, `--self --check` is
  `in-sync`, and the setup hook, run the way `feature-start.sh` runs it (from the worktree
  root, by absolute path), exits 0 and writes nothing (`git status --porcelain --ignored
  --untracked-files=all` unchanged); **B** — `self/gate.sh`'s
  `permission policy wired into .claude/settings.json` section (read from the staged
  `gate-report.txt`; every other section fails there, since no other suite is staged, and
  is not read) exits 0 on that file, 1 on a missing and on a drifted one, naming the file
  and `python3 -B <abs>/hooks/wire-settings.py --self --repo <abs worktree> --write` each
  time, and 0 again once that very command has been run, the worktree clean; **C** — in
  the **vendored** layout (`agentTooling/` inside a consuming repo whose root is wired by
  `wire-settings.py` without `--self`) the setup hook writes nothing, the root file names
  the vendored hook path, the shipped `agentTooling/.claude/settings.json` is the
  generator's and `--self --check` and the gate's section pass on it; a drifted one is
  `UNWIRED` and a missing one `missing`, each saying the fix is **upstream** and naming no
  `--repo <vendored dir>` command, and `--self --write` writes nothing over either;
  **D** — the real checkout tracks `.claude/settings.json` and nothing else under
  `.claude/` (`git ls-files`), the index holds the generator's bytes, and `.gitignore`
  covers `.claude/settings.local.json` (Claude Code's own per-user file) and not the
  policy (`git check-ignore --no-index`); **E** — the sandbox block in each layout
  (`self/features/runner-sandbox/`): the self worktree's file carries it with `enabled` at
  the `SANDBOX_ENABLED` switch (`False` today; the test's `SANDBOX_ENABLED_EXPECTED` flips
  with it), fail-closed and no unsandboxed retry, the three secret `denyRead` paths and
  the package domains; a domain hand-added there fails the gate's section and the
  regenerate restores the bytes; the vendored layout's root file carries the same owned
  settings, a consumer's own domain survives a re-run of the wiring, first, with the
  generator's domains unioned in after it, and a consumer's `enabled` flipped by hand is
  set back to the switch (E8); **F** — the tracked hook command, read out of the generated
  file and run as Claude Code runs a command hook (`sh -c` from the project dir,
  `CLAUDE_PROJECT_DIR` set, a `PreToolUse` payload for `python3 -c 'print(1)'` on stdin,
  `TMPDIR` a scratch directory): at the consuming repo's root (**Fa**, no `hooks/` there)
  it exits 0 with empty stdout and stderr and writes nothing; with the project dir the
  vendored `agentTooling/` (**Fb**) or a fresh standalone worktree (**Fc**) stdout carries
  `"permissionDecision": "deny"` — the payload reached the hook through the `test ||`
  guard — nothing is written, and standalone `--self --check` reports `in-sync`; the
  payload names no `session_id`, so the hook keeps no escalation counter and the scratch
  `TMPDIR` stays empty (**F4**); **G** — under `GATE_RESUME=1` the settings section is
  never resumed (`self/features/session-start-precision`, `record_fresh` in
  `self/gate.sh`): after two passing runs, a deleted and then a drifted working copy each
  still exit 1, and no `self/gate-state/*/permission_policy_wired_into__claude_settings_json`
  record exists. The file is tracked now, so the tree sha changes with it as well; **G4**,
  the absent record, is what pins `record_fresh` itself. The staged gate runs with
  `GATE_RESUME` **unset** everywhere but G, whose `run_gate_resumed` sets it for each of
  its own runs: the start and the runners export `GATE_RESUME=1`, and an inherited value
  let the staged gate replay its first recorded pass for every later run (B and E went red
  on `main`). Depends on the gate section's label staying that string (and, for G4, on
  `SETTINGS_STATE_NAME` mirroring the record name `gate_state_file` makes of it), on the hook reading its
  payload from stdin with `session_id` optional, and on the vendored rule being "no `.git`
  here and one above" — a scratch directory with no git anywhere above it is a standalone
  checkout, which is what `hook-wiring.sh`'s `--self` cases rely on. No model, no
  network; a few seconds.
- `policy-table.sh` — the odd one out beside `template-versions.sh`: it stands up no
  sandbox at all, reading the checked-in `hooks/` instead. It imports `hooks/policy.py`,
  the one table the hook's git deny and `wire-settings.py`'s prefix rules are both built
  from, and loads `hooks/allow-repo-commands.sh` as a module by path (it is Python with a
  `.sh` name) so the two halves can be compared directly. Asserts that
  `bash_deny_rules()` renders exactly one rule per MUTATING entry and none for a
  READ_ONLY one, in the documented order (push force ×3, `reset --hard`, the
  always-mutating verbs, stash ×9, worktree ×7, checkout, switch, branch ×6, then the
  exact `Bash(git stash)`), with nothing rendered twice; that no rule matches `git stash
  list` or `git stash show` and the retired `Bash(git stash:*)` is listed for removal
  rather than rendered; that every rule is a `Bash(git …:*)` prefix or the exact rule for
  a bare verb, and none is an allow rule;
  that the hook's own `git_mutates` **denies the command each rendered rule names** —
  the twin check, which is what a drift in either direction fails — and does not deny
  the table's read-only spellings (`git worktree list`, `git stash list`, `git stash
  show`, `git branch --list <pattern>`, a
  plain `git push`, `git reset <file>`); and that neither script keeps a copy of the
  table, by reading their source for a `BASH_DENY_RULES` tuple and a `GIT_*` frozenset
  that must no longer be there, and by checking the hook's constants are the table's own
  objects. §6: the cloud-only entries (`policy.GIT_CLOUD_ONLY` — `switch` and `checkout`
  as `CLOUD_SWITCH_AWAY`, `push` as `CLOUD_PUSH_ELSEWHERE`) are in the table and render no
  rule — none matches a cloud-only spelling (`git push --all`, `git switch --detach`, …)
  nor a plain `git push origin main`, `git switch main` or `git checkout main`, which are
  the hook's to refuse. §7: the both-profile push-to-`main` entry (`policy.GIT_HOOK_ONLY`,
  `push` as `PUSH_TO_PROTECTED`, `GIT_PROTECTED_BRANCH` exactly `main`) is in the table and
  renders no rule — none matches any of its spellings, and nothing rendered names `main` as
  a push target. RED until `hooks/policy.py` landed (§6 until `review-base-and-cloud-hook`,
  §7 until its round 2). No model, no network, no filesystem of its own.
- `plan-numbering.sh` — two throwaway checkouts under one `mktemp -d`, each a real git repo
  with a bare `origin` beside it carrying the real `feature-start.sh`,
  `plan-runner-roots.sh`, `analysis/{roots,manifest,pricing,transcript,routing}.py`,
  `analysis/rates_history.json` and the
  manifest template: a **`--self`** one (a standalone agentTooling clone, `self/features/`
  at its root) and a **consumer** one (agentTooling vendored one directory down,
  `plans/features/` at the repo's root — the layout `resolve_roots` takes without `--self`).
  `feature-start.sh … --no-gate` runs once per corpus state and the stem is read off the
  review stub it writes; the corpus a start sees is whatever `main` holds, the worktree
  being cut from `origin/<base>`, so each phase rewrites the features root on `main` and
  pushes first. All four phases assert the same number — `01-review-opus` — with an empty
  corpus (N1), with another feature holding `104-build-sonnet.md` (N2), with another
  holding `08-review-opus.md` (N3), and in the consumer layout (N4). The corpus used to
  number every feature's plans as one sequence, and it was retired because two features
  started from the same base both saw the same highest number and both took it (twice on
  2026-09-17) and because a corpus past 99 left stems of two widths that every reader had
  to sort numerically to stay consistent with itself. So this test no longer reads a
  number out of the corpus at all: N2 and N3 exist to show the corpus that would have
  driven the old sequence elsewhere moves nothing. Depends on `feature-start.sh` writing
  the stub number unconditionally in both modes (`../PROJECT_FACTS.md` → "Plan numbers are
  per feature, from 01") and on `$HOME` being redirected, since a start derives its routing
  record from the running session's transcript.
- `start-takeover.sh` — `plan-numbering.sh`'s `--self` scaffolding (one throwaway
  agentTooling checkout, a real git repo with a bare `origin`, the real `feature-start.sh`,
  `plan-runner-roots.sh`, `analysis/{roots,manifest,pricing,transcript,routing}.py`,
  `analysis/rates_history.json` and the manifest template, `$HOME` redirected and no
  session id), plus a stub gate (`GATE_STUB_VERDICT`) and a stub setup hook that, under
  `HOOK_MODE=kill`, copies the running start's lock to `HOOK_LOCK_OUT` and `SIGKILL`s the
  PID it names — an interrupt after `worktree add -b` and before `S: start`, which is what
  its `half_start` helper builds. Asserts the takeover of an abandoned half-start
  (`../features/start-takeover/`): **K1** the killed start leaves branch, worktree and a
  lock at `$(git -C <worktree> rev-parse --absolute-git-dir)/feature-start.lock` whose
  `pid=` line names the start, now gone; **K2** a re-run of the same slug succeeds —
  `S: start` on `origin/main`, a clean worktree, no lock left, a `took over` line;
  **L1** a lock forged to name a live PID (a `sleep` started outside any job) is refused
  naming it, branch, worktree and lock untouched, and **L2** the same re-run succeeds once
  that process is killed; **D1** a dirty half-start worktree is refused, its untracked file
  kept, the refusal saying `uncommitted`; **M1** a branch that moved since creation is
  refused with its commit kept; **N1** a lockless half-start made by hand with
  `git worktree add -b` — the shape every start before this feature left — is taken over;
  **G1** a red gate refuses leaving worktree and lock, the lock now carrying a `refused=`
  line and a PID that is gone, and **G2** the retry with the gate green succeeds (the
  flaky-base case); **P1** a start of another slug prunes a dead-locked half-start with its
  branch and keeps a live-locked one, a lockless one (it cannot tell that from a start
  between `worktree add` and its lock write — `feature-lifecycle.sh` S4g2 is the same rule)
  and a dirty dead-locked one, named on a `kept` line. Depends on `feature-start.sh`'s
  `START_LOCK_NAME` and its `pid=` / `refused=` lines, and on `ps -p` answering for a PID.
  No model, no network.
- `rates-history.sh` — copies `analysis/pricing.py`, `analysis/litellm_prices.py`,
  `analysis/refresh_rates.py` and `analysis/roots.py` into throwaway `analysis/`
  directories under one `mktemp -d`, beside a copy of
  `fixtures/pricing/rates-history-2026-09-22.json` as their `rates_history.json` — the
  history every expectation below was written against, **not** the committed one, which a
  refresh legitimately appends to (live-model-rates appended Mythos preview, the model
  H3d and L call new) — so every refresh writes a copy and never the committed history,
  and feeds `refresh_rates.py` `fixtures/pricing/litellm-sample.json` through `--source`
  (`self/features/litellm-pricing/README.md`, "Spec"). Exports `RATES_LIVE_LOOKUP=off`
  for every phase but L. **H0**: the committed `analysis/rates_history.json` still holds
  every entry of that seed fixture, unchanged and in order — refreshes only appended.
  **H1**, seed parity: for every
  model, three dated aliases and eleven dates (Sonnet 5's `2026-08-21`/`2026-08-22`
  boundary among them) in `fixtures/pricing/rates-main-2026-09-22.json` — generated from
  main's `pricing.py` before its table was replaced — `get_rates` returns main's five
  rates rounded to `refresh_rates.RATE_DECIMALS` (float representation error only: main
  computed 0.8 × 0.1 as `0.08000000000000002`), `compute_cost` main's dollars to a
  relative 1e-12 and a `rates_applied` equal to `get_rates`, every applied rate says
  `tier: "standard"` and `source: "manual"`, Sonnet 5's `from` is `0000-01-01` then
  `2026-08-22`, and three unknown models are `(None, None)`. **H2**: every model's entries
  sorted by `from`, the first at `0000-01-01`, all five rates numeric, `source` litellm or
  manual; `checked` is `pricing.RATES_VERIFIED`; `pricing` has no `RATES` or `*MULTIPLIER*`
  attribute. **H3**, a refresh: exit 0; Opus 5.5 keeps its manual entry and gains one
  `litellm` entry from today at the **undated** key's rates though a dated key disagrees;
  Sonnet 4.6, listed only under two dated keys, takes the **later** date's; Mythos preview,
  new, gets one entry from `0000-01-01`; every other model is byte-for-byte as it was —
  Mythos 5.1, absent from the fixture, and Claude Opus 4, whose only fixture entry is
  openrouter's, included; `claude-3-haiku-20240307`, missing its 1h rate, is named and not
  added; `checked` is today. **H4**, float noise: Sonnet 5's fixture figures × 10⁶ are not
  the history's floats (premise, asserted) and it gains no entry. **H5**: a second refresh
  is byte-identical to the first once `checked` is set back to today. **H6**: Opus 5.5 on
  `2026-09-01` still prices at 4 (`manual`) and to the parity fixture's dollars, and today
  at 5 from `litellm`. **H7**: an unknown model has no rates after the refresh. **H8**,
  `--check`: `FETCH_FAILED_EXIT` is none of 0, 1, 2; with changes it exits 1, names Opus
  5.5, Mythos preview and Sonnet 4.6 but not Sonnet 5, and leaves the file byte-identical;
  against a refreshed history it exits 0 and writes nothing, `checked` included; a missing
  `--source` exits `FETCH_FAILED_EXIT` naming the path, and so does a write-mode run, which
  writes nothing. **H9**: `--history <path>` writes that file and leaves the default alone.
  **H10**, `--only` (`self/features/rates-haiku-live-warning/`): naming Mythos preview by
  a dated alias, and Sonnet 5, exits 0, appends exactly H3d's Mythos entry, leaves every
  other model alone and prints `held` lines for Opus 5.5 and Sonnet 4.6, prints `no change
  for claude-sonnet-5`, sets `checked` to today; beside `--check` it is argparse's 2.
  **H11**: `NEW_ONLY_EXIT` is above 2 and not `FETCH_FAILED_EXIT`; H8's `--check` ends on
  "3 model(s) differ from litellm: 2 price change(s), 1 new; …"; against the refreshed
  history with Mythos preview dropped it exits `NEW_ONLY_EXIT` and ends on the
  priced-live summary; and `feature-capture.sh`'s hand-mirrored `RATES_CHANGED_RC` and
  `RATES_NEW_ONLY_RC` equal `CHANGES_EXIT` and `NEW_ONLY_EXIT`.
  **T1–T8b**, `--tiers` (`self/features/rates-tier-check/`), over a sandbox corpus at
  `<sandbox>/self/features/` — a `planning.json` naming `claude-sonnet-4-5-20250929` and
  `claude-haiku-4-5`, a `usage.json` naming `claude-sonnet-4-5`: exit 1; Sonnet 4.5's line
  is exactly its standard above-200k rates, not the fixture's `_batches` ones; Haiku 4.5 is
  `no tier` and out of the summary; the last line is the residue's summary verbatim;
  Opus 5.5, tiered in the fixture but not in the corpus, is never named; nothing is
  written. A flat-only corpus exits 0 on "no model in the corpus carries a tiered rate";
  a missing `--source` exits `FETCH_FAILED_EXIT` naming it on the last line; and
  `TIER_SUFFIXES` holds `_above_200k_tokens`. `$TMP/plans/features` is never created, so
  each sandbox's own records are its whole corpus.
  **L1–L10**, `pricing.py`'s live fallback (`self/features/live-model-rates/`), each call
  with `RATES_LIVE_LOOKUP` unset and `RATES_CHECK_SOURCE` naming a **local** file — the
  offline seam — and every "was it fetched?" question answered black-box, by making the
  source appear or vanish between calls in one process: Mythos preview, absent from the
  seed and present in the sample, prices at exactly the rates H3d's refresh appends
  (10/50/1/12.5/20, $93.5 for a million of each), `source: "litellm-live"`, `from:
  0000-01-01`, under a dated alias too (L1); `claude-not-a-real-model-9` (absent upstream)
  and `claude-3-haiku` (upstream entry incomplete) are `(None, None)` (L2); a missing
  source is `(None, None)` and stays so after the file appears — the failure is cached
  (L3); `RATES_LIVE_LOOKUP=off` is `(None, None)` with a readable source (L4); a source
  created after `import pricing` is still read — the import fetched nothing (L5); pricing
  a known model then deleting the source leaves the next miss unpriced — the known model
  fetched nothing (L6); deleting the source after the first miss leaves a second model
  (`claude-live-only-9`, added to a copy of the sample) priced — one fetch served both
  (L7); the sandbox history is byte-identical afterwards (L8). **L9**: a `--self` capture
  (`capture_planning.py`, in a sandbox with a bare `.git` and `$HOME` redirected) of one
  Mythos-preview session records `source: "litellm-live"`, a priced row, `total_is_partial:
  false` and a `warnings[]` line naming `litellm-live` and the model; `report.py` over it
  prints that warning as a `WARN:` line and writes it into `report.md`. **L10**, the other
  two visibility paths, in a second feature of L9's sandbox whose `planning.json` holds no
  live row (its one session is on a model the seed knows) and whose `review/complete/`
  sidecar is an unpriced attempt on Mythos preview, a transcript for it under the redirected
  `$HOME`: `recover_attempts.py --self --for` (lookup on, `RATES_CHECK_SOURCE` at the local
  sample) writes `rates_applied.source: "litellm-live"` on the attempt (L10b) and prints a
  `live:` line naming the model (L10c); `report.py` then prints a `WARN:` line naming it
  from the recovered attempt alone (L10d), ending "… then capture_planning.py --recapture
  this feature" (L10e). Each was seen to fail with its path broken (`is_live` dropped in
  `recover_attempts.py` fails L10c; in `report.live_priced_models` fails L10d/L10e;
  `LIVE_SOURCE` altered fails L10b).
  Depends on `pricing.HISTORY_PATH` being the history beside `pricing.py`, on
  `roots.features_root(True)` resolving beside the copied script, on
  `refresh_rates.RATE_DECIMALS` / `FETCH_FAILED_EXIT` / `TIER_SUFFIXES`, and on
  `pricing.py` reading `RATES_CHECK_SOURCE` / `RATES_LIVE_LOOKUP` at the first miss rather
  than at import. RED until litellm-pricing landed; T RED until rates-tier-check landed;
  L RED until live-model-rates landed.
  No model, no network.
- `sync-check.sh` — copies the real `sync-plans.sh`, `update.sh` and `templates/` (a
  missing `update.sh` is tolerated — RED until plan 77 lands, the `cost-recovery.sh`
  convention) into two throwaway fixtures. Fixture A is a consuming repo at
  `$TMP/consumer` holding copies of the three under `agentTooling/`; it asserts the
  `sync-plans.sh --check` contract: a fresh seed reports the six generated stubs and
  the three repo-owned scripts (`gate.sh`, `pr.sh`, `worktree-setup.sh`) in-sync with
  their `# template-version: <N>` line (4, 9, 2 in that order — `pr.sh` is at 9, the
  helper run isolated and the push's refspec written out, past the 4 whose `--merge-request` entry
  point `feature-close.sh` needs; `gate.sh` and `worktree-setup.sh` 2 source
  `plans/environment.sh`, and the gate resumes; `gate.sh` is at 4 since
  `gate-readable-failures`), `environment.sh` in-sync at 1 and
  `cloud-setup.sh` at 3 (1l–1m), the first seeded without the executable bit and the second with
  it (1n), and one SessionStart entry naming `cloud-setup.sh` that a second sync does not
  double (1o–1p) — and only
  `PROJECT_FACTS.md` unfilled, exit 1, `needs attention: 1 item(s)`; that the seeded
  `BACKLOG.md` is `in-sync` rather than a second unfilled item — an *empty* backlog is
  the correct steady state for a repo that has closed everything it found, so only its
  absence is an item — and that the generated `plans/README.md` names it, the line
  humanNetworkMap had added by hand and a sync overwrote; filling
  `PROJECT_FACTS.md` brings it to exit 0 `is in sync`; a hand-edited generated stub is
  reported `EDITED` with the line it would drop and `--check` writing nothing, and the
  plain sync repairs it as `OVERWROTE` (3a-e; the upstream half of that
  classification is `generated-hand-edit.sh`); a
  repo-owned script stripped of its `template-version` line is reported `DRIFT` by both
  `--check` and the plain sync (which still keeps the file), and so is a `pr.sh` still
  at 4 — `fixtures/pr-v4.sh`, every consuming repo's copy until it hand-merges the forge
  adapter — as `template-version 4 < 9` pointing at the hand-merge (4f–4g), and so is one
  at 5 — `fixtures/pr-v5.sh`, the template as it stood before its merge request went
  through `forge.sh` — as `5 < 9` (4h), and one at 6 — `fixtures/pr-v6.sh`, whose
  already-open path left a re-closed PR's body at round 1's — as `6 < 9` (4i); a body-only
  edit below a script's `REPO-SPECIFIC` marker is not drift; a deleted repo-owned script is reported
  `missing` and the plain sync recreates it; a `BACKLOG.md` carrying the repo's own
  entry survives a plain sync byte-identical as `kept` and is not drift, while a deleted
  one is `missing` and is re-seeded; deleted `environment.sh` and `cloud-setup.sh` are
  each reported `missing` (design §7's MISSING, the `BACKLOG.md` line), two items, and
  re-seeded (6l–6q); `cloud-setup.sh` prints nothing and exits 0 under
  `AGENTTOOLING_PROFILE=local` and with no `agentTooling/env-profile.sh` beside it (the
  fixture copies the real one in), and runs its skeleton under `cloud` (6r–6t);
  `environment.sh` run as a program refuses naming `source` (6u); the seeded gate sources
  the skeleton under its `set -u` in both profiles (6v); and a repo-owned `environment.sh`
  that leaves a mark when sourced shows `plans/gate.sh` and `plans/worktree-setup.sh` both
  source it, and both run without one (6w–6y, run through `bash`, since section 5's awk
  rewrite of `gate.sh` drops its mode bits); and an unknown flag is a usage error, exit
  2. It also reads — never writes — the real checkout, asserting `gate.sh`/`pr.sh`/
  `worktree-setup.sh` carry the same `template-version` in `templates/plans/` and in
  `self/` (8), and that the upstream URL is ONE string across the three places that
  mirror it by hand: `analysis/roots.py`'s `SELF_CORPUS_IDENTITY` (read by importing
  `roots`), `update.sh`'s `DEFAULT_REMOTE` (read by parsing the literal) and the root
  `README.md`'s `git subtree` commands (8b-8d). All three comments say they move
  together and nothing else enforces it; the failure mode is silent and is the one
  `self-corpus-identity` fixed — move the remote in one and not the others and every new
  `--self` ledger claim carries a `repo` matching none of the historical rows, so one
  feature deduplicates against nothing and is counted twice. Fixture B is a subtree cycle: a bare `$TMP/upstream.git`, a `$TMP/work` clone
  that commits the same three copies as `main`, and `$TMP/consumer2`, which
  `git subtree add`s it at `agentTooling/`, seeds `plans/` and fills
  `PROJECT_FACTS.md`, then checks out a started feature's branch `pull-agenttooling-pr9`
  with its manifest committed, since `update.sh` pulls nowhere else (its refusals off
  such a branch are `propagation-pull.sh`'s); it asserts `update.sh`: a pull with a clean tree brings across a
  new upstream file and re-runs `sync-plans.sh`, exit 0; a dirty tree refuses without
  pulling, naming the untracked file, exit 1; running it from the source checkout
  itself (no prefix to pull into) refuses naming "source checkout", exit 1; and an
  unknown flag is a usage error, exit 2. No model, no network. Depends on `git subtree`
  being available and on the three templates carrying a `template-version` line, which
  plan 77 adds. Fixture C (phases 13-14,
  `self/features/ledger-and-routing/escalations/01-review-opus.md`) asserts the routing
  migration on the write path, which nothing above exercises: `$TMP/consumer` never
  copies `analysis/{routing,pricing,roots,transcript}.py`, so `migrate_routing`
  (`sync-plans.sh:194`, called at `:284`) always returned before `routing.py --migrate`
  ever ran. Its own `$TMP/consumer-routing`, with those four modules copied in, a
  `plans/routing/<id>.json` naming slugs `a` and `b` in `features_started` (built with
  `routing.py`'s own `serialize`, so the byte-equality checks compare against the exact
  bytes the migration would produce) and `plans/features/{a,b}/` present: a plain sync
  leaves both features' `routing.json` byte-equal to the legacy record, removes
  `plans/routing/` entirely, and prints one `routing    moved  <source> -> <target>`
  line per slug (13a-f); a second plain sync over the same corpus prints no `routing`
  line and changes nothing (13g-h); and `--check` over a fresh copy of the same
  fixture (`$TMP/consumer-routing-check`) leaves `plans/routing/<id>.json` in place,
  byte-identical, and writes no `routing.json` (14a-e) — `--check`'s branch never
  calls `migrate_routing`, which sits below it, on the write path only.
- `generated-hand-edit.sh` — `sync-plans.sh` telling a hand edit of a generated stub from
  an upstream template change (`../features/generated-readme-repo-owned/`). Each fixture
  is a throwaway consuming repo holding copies of the real `sync-plans.sh`, `templates/`,
  `hooks/` and `env-profile.sh` under a prefix, committed, synced and committed again. A
  stub byte-identical to a template version the repo committed is upstream: `STALE …
  (an earlier template's copy, unedited; …)`, no dropped lines, and the write path's
  `synced … (template changed upstream)` at exit 0 — one version behind (1) or three (2).
  One matching none is a hand edit — humanNetworkMap's `taxonomy-migration/` entry,
  committed: `EDITED … would drop the 1 line(s) below — move them to
  plans/PROJECT_FACTS.md first` followed by the line behind `| `, `--check` writing
  nothing; then `OVERWROTE` with the line, exit 1, `needs attention: 1 item(s)`, the stub
  equal to the template and `git diff` still holding the line (3). A hand edit on a stale,
  uncommitted stub prints its own line and never the template's new one (4); a stub in a
  subdirectory (`features/README.md`) is classified by its own path (5); an edit that only
  deletes lines is `EDITED`, adds nothing, and the write path restores it at exit 0 (6); a
  prefix other than `agentTooling` works both ways (7). With no history to ask it says why
  and reports like an edit, never upstream: no `.git` at all (8, both paths, with the
  line) and a `--depth 1` clone missing the version the stub came from (9). Last, a real
  `git subtree add`/`pull --squash` cycle against a bare upstream: the pulled change is
  `STALE`, unedited — the squash commit's own unprefixed paths are skipped and the merge
  carries the blob — and a hand edit committed before the next pull is still `EDITED` with
  its line after it (10). Depends on `sync-plans.sh`'s `STATUS_COL_WIDTH` (11) and
  `DROPPED_LINE_PREFIX` (`| `), mirrored as constants. No model, no network.
- `propagation-pull.sh` — a propagation pull as its own feature
  (`../features/propagation-as-feature/`, `../../LIFECYCLE.md` → "Propagate"). A bare
  upstream holding the real `update.sh` and a stub `sync-plans.sh` (it prints one line, so
  the pulled copy is seen to run), a consumer that `git subtree add`s it at
  `agentTooling/`, and a linked worktree `.worktrees/pull-agenttooling-pr7` on its own
  branch with `plans/features/pull-agenttooling-pr7/README.md` committed — made by the
  fixture with `git worktree add`, since the start is `feature-lifecycle.sh`'s to test.
  Asserts that `update.sh` refuses, exit 1, pulling nothing and moving no ref, on the
  consumer's `main` (naming `feature-start.sh`, `--method hand` and
  `pull-agenttooling-pr`; P1), on a detached HEAD (P2), and on a branch with no feature
  manifest (naming the `plans/features/<branch>/README.md` it looked for; P3); that the
  worktree's copy, run from outside every checkout, pulls onto the feature's branch — the
  upstream file in the worktree's prefix, `main` unmoved, nothing in the primary, the
  `refs/heads` list unchanged, the squash commit's `git-subtree-split:` equal to the
  upstream head and printed on a `split` line, the stub sync run (P4); that the real
  `hooks/allow-repo-commands.sh` denies neither a `git subtree pull` from the worktree nor
  `update.sh` by either spelling (P5 — a prompt is fine, a deny would block the recipe);
  and that no prefix rule `hooks/policy.py`'s `bash_deny_rules()` renders matches the
  pull, `update.sh` or a `git merge` (P6). RED until `update.sh` refused off a started
  feature's branch and printed the split. Depends on `git subtree`, on a consumer's
  features living at `plans/features/`, and on `policy.BASH_RULE_TEMPLATE` being
  `Bash(%s:*)`-shaped. No model, no network.
- `audit-bar.sh` — the bar a security-audit finding has to clear to block
  (`../features/audit-bar/`; `../../LIFECYCLE.md` → "The security audit", "The bar a finding
  has to clear"). It reads the checked-in tree rather than a sandbox, because the audit is a
  model following `../../templates/SECURITY_AUDIT.md` and what can be held is its brief and
  the close's reader, not its judgment. W1–W2: the template has every finding name its
  writer, the least privileged party who can make the input exist; a writer who already gets
  the same outcome on the base makes it non-blocking (`pre-existing capability`); it fails
  closed, and never clears a command the policed session writes. P1: the superset rule
  (`stricter overall`), with the stub-`roots.py` case named. D1: one discovery round
  (`late discovery`) — a later round re-runs earlier blocking findings, attacks the fix's own
  diff and blocks a new finding only when the head is more permissive than the prior round's
  head. D2 (review round 1): a later round is told apart by the committed `audit-report.md`,
  which a clean earlier audit leaves too, never by an escalations file alone. S1–S4:
  `../../audit_superset.py` on family tables written into the temp directory — the
  stub-`roots.py` family (the stub `allow` on the head and refused by the base by accident;
  a crash, an error exit and a missing file refused by both for a reason) reports the stub
  row `non-blocking`; one reasoned refusal dropped by the head, or no reasoned refusal at
  all, makes it `blocking`; a table it cannot read exits 2 with nothing on stdout; and the
  template tells the audit to run it and take its word. R1: the four placeholders and the
  report shape survive. L1: `LIFECYCLE.md`,
  `ORCHESTRATION.md`, `templates/README.md` and `hooks/README.md` name the flags. F1–F2:
  `plan-runner-roots.sh`'s `audit_report_unclassed` prints nothing for a clean report whose
  rows are the stub-`roots.py` finding, a writer-rule finding and a late discovery, all
  `non-blocking`; the stub row classed `blocking` is a problem, and a flag standing in the
  class cell is `unclassified`. B1: `self/BACKLOG.md` dropped the entry this closes and
  carries the periodic full-surface audit. Depends on the exact phrases in those files — a
  reworded rule fails here first — and on `audit_superset.py`'s row format and exit code.
  No model, no network, no git.
- `audit-fixes.sh` — the two items from the 2026-09-16 audit with no home in another file
  (`../DESIGN-2026-09-16-lifecycle-restructure.md` §3.8), each a gap that read as correct
  output. Two sandboxes under one `mktemp -d`, no model and no network. **A.** A throwaway
  `agentTooling` checkout — a real git repo, since `capture_planning.py` resolves its
  session root by walking up to the nearest `.git` — with `analysis/*.py`, one `--self`
  feature whose manifest names the branch a synthesized transcript carries (`session_line`
  from `fixtures/transcripts/build-transcript.sh`, under a redirected `$HOME`), and a
  `planning.json` frozen by `capture_planning.py` with no `report.json` beside it: asserts
  `report.py --self --all` writes that feature's `report.json` **and** `report.md`, prints
  `1 report(s) written`, and then prints a trend table carrying its row; and that a second
  `--all` fills nothing (`0 report(s) written`), leaves the report byte-identical and still
  prints the row. **B.** An ordinary (non-`--self`) sandbox repo with the runners, a stub
  `claude` and a stub `plans/gate.sh`, holding exactly ONE feature — so the build pass
  resolves the slug with none given — whose `session_window.to` precedes its `from`:
  asserts that `run-batch.sh` with no slug argument prints the `check-plans` banner, FAILs
  that feature's window bounds naming the inferred slug, exits non-zero, and stops there,
  with neither the verify nor the review pass run. Depends on `check-plans.sh`'s check 7
  label (`window bounds carry a zone and to follows from`) and on `run-batch.sh` writing
  the inferred slug through the `FEATURE_SLUG_OUT` handshake.
- `template-versions.sh` — the odd one out: it reads the checked-in tree rather than
  standing up a sandbox, and calls no runner. `bash self/tests/template-versions.sh
  [<templates dir>]` — the directory defaults to `templates/plans`, and
  `template-version-bump.sh` hands it edited copies. For each of the six repo-owned templates
  (`templates/plans/{gate,pr,worktree-setup,open-session,environment,cloud-setup}.sh` —
  the last two the environment adapters of execution-profiles) it asserts that the
  `# template-version: N` line matches the version recorded in
  `templates/plans/TEMPLATE_VERSIONS` (rows `<file> <version> <sha256>`) and that the
  file's content hash matches the one recorded beside it — sha256 over the **whole file
  except its `# template-version:` line, comments included**, so no edit is free. (It used
  to strip comment-only and blank lines; that is how PR 85 reworded `cloud-setup.sh`'s
  header at version 1 — `../features/cloud-pull-fixes/`.) An edit without a bump FAILs,
  naming the file and saying to bump `template-version` first and then re-record the hash.
  The table alone cannot tell a bump from a re-record, so each template is also compared
  with the **base branch's copy at the branch's fork point** — `git show
  <merge-base of HEAD and origin/main>:templates/plans/<file>` — so only what THIS branch
  changed is judged: a branch that never touched templates passes however far main has
  moved, and nobody is pushed to bump a stale copy (which would roll main's newer template
  back on merge). Only when the merge base cannot be computed (a shallow clone without the
  shared history) does it fall back to the base tip, where a stale branch can still trip on
  a newer main bump; the lower-version message then says to merge the base rather than bump.
  The base is `origin/main`, the local `main` if `origin/main` is absent (as
  `run-review.sh`'s `review_diff_base` does); neither resolving FAILs with the message
  `git fetch origin main`. The base's hash is **recomputed from its file by the current
  rule**, never read from the base's table, so a change of hashing rule reads as no edit.
  The same version with different content FAILs ("re-recording the hash is not a bump"), a
  lower version FAILs ("never goes backwards"), a template with no base copy is new and
  passes, and a removed one has no row left to check. `TEMPLATE_BASE_REPO` (default: this
  checkout), `TEMPLATE_BASE_REF` (default `origin/main`) and `TEMPLATE_BRANCH_REPO` (the
  checkout whose HEAD is the branch; default this checkout) override the base for
  `template-version-bump.sh`'s fixture. Blocking in `../gate.sh` because such an edit
  reports `in-sync` in every consuming repo while their seeded copies are stale, which
  `sync-check.sh` assertion 8 cannot see (it only compares `templates/plans/X` and `self/X`
  to each other). Depends on the six templates carrying a `template-version` line, on
  `TEMPLATE_VERSIONS` being re-recorded, by the command in its own header, at every bump,
  and on `origin/main` (or a local `main`) existing in the checkout.
- `template-version-bump.sh` — the check above, seen to fail (`../features/cloud-pull-fixes/`,
  defect B). Reads the real tree for B1 (it passes) and B2 (`cloud-setup.sh` is at 3, the
  table says 3, and its header names `session-start.sh` as its runner), then runs
  `template-versions.sh` over a copy of `templates/plans` in a `mktemp -d`: a comment-only
  edit unbumped FAILs naming the file (B3, PR 85's case), a body edit unbumped FAILs (B4),
  a bump without re-recording the table FAILs (B5), and a bump re-recorded with the hash
  command **read out of `TEMPLATE_VERSIONS`' own header** passes (B6 — the documented
  recipe is the tested one). B7 seeds a consumer with the real `sync-plans.sh`,
  `templates/`, `hooks/` and `env-profile.sh`, sets its `plans/cloud-setup.sh` back to 1,
  and asserts `--check` prints `DRIFT plans/cloud-setup.sh (template-version 1 < 3; …)`,
  and that setting the line to 3 — the whole hand-merge for a copy already carrying the
  new header — makes it `in-sync`. B8–B14 tie the hash to the version against a fixture repo
  standing in for `origin/main` (one commit holding the real templates, on a branch not named
  `main`): an unchanged tree passes (B8); **a hash re-recorded at an unchanged version FAILs,
  naming the file** (B9, round 2's finding); a bump with a new hash passes (B10); a version
  below the base's FAILs (B11); a template the base lacks is new and passes (B12); an
  unavailable base FAILs naming `git fetch origin main` (B13); and B9 and the unchanged case
  hold through a depth-1 clone of the base (B14). B15 compares at the fork point: in a
  fixture where main bumps `cloud-setup.sh` after the branch forks, a branch that touched no
  template passes (B15a), one that edited a template without a bump still FAILs (B15b), one
  that lowers a version FAILs without the "merge" advice (B15c), and with no shared history
  the tip fallback FAILs a stale copy and says to merge (B15d). B1 runs against the real `origin/main`, so
  the branch itself is checked. No model, no network.
- `orchestrator-brief.sh` — reads the real tree and writes nothing
  (`../features/orchestrator-brief/`). Asserts `templates/plans/ORCHESTRATOR_BRIEF.md`
  exists (B1), carries the literal `--branch claude/<slug>` (B2) and the
  `./feature-start.sh [--self] <slug> --method <method> --branch claude/<slug>
  [--orchestration <orchestration>]` shape (B3), tells the implementer to run the start in
  the background with its output captured to a scratchpad file and to wait for its exit
  notification before touching the tree, and that the start refuses a tree that changes
  while it runs (B3b), to fill the review brief before building (B3c), carries the
  never-move-bytes-through-a-model rule (git `show`/`archive`, no base64 in a prompt) and
  that `ORCHESTRATION.md` has it too (B3d–B3e), carries the owner brief's `## Scope` section
  with its three lists and the only-owned-passages rule (B3f), tells the session to record
  an owner ruling in `rulings.md` itself and commit it alone as `<slug>: rulings` (B3g), with
  `ORCHESTRATION.md` carrying both (B3h; `../features/owner-brief-scope/`), tells the
  implementer to report its session URL (`https://claude.ai/code/<session id>`) beside its PR
  URL (B3i), that `ORCHESTRATION.md` carries the owner hand-off rule — the child's session URL,
  the exact text to type, one block per hand-off, never a relayed merge (B3j) — and that
  `ORCHESTRATOR_SESSION_BRIEF.md` mirrors it in "Watching" and "Report, terse" (B3k;
  `../features/owner-handoff-links/`), never says "assigned branch" (B4), stays
  within 80 lines (B5), that `LIFECYCLE.md` names its path in a consumer
  (`plans/ORCHESTRATOR_BRIEF.md`, B6) and in agentTooling (B7), and that `sync-plans.sh`'s
  `GENERATED` list and both READMEs name it (B8–B9). B10 holds every agentTooling-root
  path in the brief (`feature-start.sh`, `CONVENTIONS.md`, `LIFECYCLE.md`) to the
  `<tooling>/` prefix, so a bare `./feature-start.sh` cannot return (a consumer runs
  `./agentTooling/feature-start.sh`); B11–B13 parse `GENERATED` and assert each name is in
  the `templates/README.md` table and in `sync-check.sh` 1b's loop, matched as a whole word
  (a bare `README.md` is not satisfied by `interactive/README.md`). Depends on the template living in the
  folder the sync copies from.
- `update-cloud-branch.sh` — `update.sh` on a cloud-started pull feature
  (`../features/cloud-pull-fixes/`, defect A), where the branch is the session's
  `claude/…` and the manifest sits at `plans/features/<slug>/README.md`. A bare upstream
  holding the real `update.sh` **and `plan-runner-roots.sh`** beside a stub
  `sync-plans.sh`, and a consumer that `git subtree add`s it — no worktree, the container
  is the checkout. Asserts, each exit 1 and nothing pulled: a branch no manifest names
  still refuses naming `plans/features/<branch>/README.md` (U1); a branch two tracked
  manifests name as `branches[0]` refuses naming both slugs (U2); an untracked manifest
  naming the branch is the not-started refusal, not the dirty-tree one (U3); `main` is
  refused even with a tracked manifest naming `main` (U4). Then, on a `claude/…` branch
  exactly one committed manifest names (U5): exit 0, the upstream file lands, the `pull`
  line names the branch and the slug, the `split` line is the upstream head, the stub sync
  ran, the branch moved and stayed checked out, `main` unmoved, `refs/heads` unchanged.
  Then the cloud remedy (`../features/propagate-agenttooling-access/`), the upstream also
  holding the real `env-profile.sh` and `hooks/env_profile.py`, and the failing fetch a
  `git-remote-testauth` helper on `PATH` that prints the proxy's `could not read
  Username` line and exits 128: under `AGENTTOOLING_PROFILE=cloud`, exit 1, git's error
  shown and exactly one `remedy` line naming `ssdesai/agentTooling` and `add_repo`, `HEAD`
  unmoved, and no `update-pull.*` temp file left in its own `TMPDIR` (U6, U6e); under
  `local`, no `remedy` line (U7); under `cloud` with a missing remote path (not an
  authentication failure), no `remedy` line (U8). U5 runs with stdout and stderr apart
  and its own `TMPDIR`: the `pull`, `split` and sync lines on stdout and git's
  `-> FETCH_HEAD` line on stderr only (U5h), and no `update-pull.*` left (U5i). Depends on `git subtree`,
  `jq` (`manifest_branch`), `plan-runner-roots.sh`'s `started_features_on`, and git
  resolving a `<scheme>://` URL to `git-remote-<scheme>` on `PATH`. No model, no network.
- `subtree-chain.sh` — `update.sh`'s trailer-chain check and re-anchor
  (`../features/subtree-pull-keeps-base/`): a forge squash-merge of a propagation PR keeps
  the subtree trailers only as text in its body, and a body without them leaves `git
  subtree`'s base behind the vendored tree. A bare upstream holding the real `update.sh`, a
  stub `sync-plans.sh` and a one-line doc, and a consumer that `git subtree add`s it (local
  layout, a manifest per pull branch). Asserts: after a title-only squash-merge onto main, a
  plain `git subtree pull --squash` of an upstream that changed the same line again
  conflicts (C1); resolved the old way (`--theirs`, commit, squash-merged by title), the
  tree is upstream's and `--check` says `chain  broken`, exits 1 and moves nothing (C2);
  `update.sh` then says `broken`, prints an `anchor` line, pulls with exit 0, lands the line
  and prints the upstream head on `split` — the anchor a no-change merge whose second parent
  is a parentless squash commit ending in a `git-subtree-dir` trailer block, the merge's own
  message carrying no `git-subtree-` line (C3); `--check` is then `intact`, its line ending
  "the vendored tree's own commit; a pull merges from it cleanly" (C4, C4b); landed by
  merge commit, the next pull needs no anchor and adds one merge (C5); a squash-merge that
  kept the bodies is `fragile`, exit 0 (C6); a committed local file under the prefix is
  `edited`, exit 0, and nothing is re-anchored (C7); local edits against upstream changes —
  the doc's line, and a file upstream deletes (modify/delete) — exit 1 with `MERGE_HEAD`
  set, a `conflict` line naming both files and a `resolve` line naming `git read-tree
  --prefix=… -u MERGE_HEAD`, and resolved with exactly the commands it names the deleted
  file is gone, `--check` is `intact` and the next pull clean (C8); `--base` outside
  upstream's history is refused with `HEAD` unmoved, and `--check --base` is a usage error
  (C9); a PR that re-anchored, squash-merged with GitHub's body (commits oldest first), is
  `fragile` and the next pull clean with no anchor (C10). Depends on `git subtree`. No model, no
  network.
- `claimant-case.sh` — one feature named in two repo-name spellings is one claimant
  (`../features/cloud-pull-fixes/`, defect C: a cloud clone's lowercase origin named
  `musicmap/<slug>` what laptop records call `musicMap/<slug>`). `claims-ledger.sh`'s
  scaffolding — `analysis/*.py` in a throwaway `agentTooling` with a `.git` directory, a
  redirected `$HOME` — with two hand-written closed manifests and frozen records and a
  hand-written ledger whose claims spell the repo `musicmap` and whose `seen` holds only
  one of the two slugs. Asserts `--annotate-frozen` rewrites a record holding both
  spellings to the one `musicMap/feat-x` and prints its slug (C1), turns a kept unseen
  `musicMap/feat-y` plus the ledger's `musicmap/feat-y` into one `musicMap/feat-y` (C2),
  and that a second run prints nothing and leaves both records and the ledger
  byte-identical (C3); `report.compute_shared_sessions` unions `also_claimed_by` and
  `share_basis` to one mention (C4); `check_brief_headers` is quiet for
  `agenttooling/one` against `agentTooling` and warns for another repo (C5);
  `--list-subagents --unclaimed --for agenttooling/one` lists a delegate briefed
  `feature: agentTooling/one` (C6, transcript from `fixtures/transcripts/build-transcript.sh`);
  `plan-runner-roots.sh`'s `feature_repo_name` gives `musicMap` for a `musicmap/`
  directory whose origin is `git@github.com:ssdesai/musicMap.git`, the directory name
  with no origin, and `agentTooling` under `SELF_MODE=1`, equal to
  `capture_planning.repo_display_name(roots.SELF_CORPUS_IDENTITY)` (C7); and that
  `feature-start.sh` and `feature-capture.sh` set `REPO_NAME` from it (C8, read as text —
  driving a start would need a fixture whose directory differs from its origin, which
  `cloud-start.sh`'s does not). No model, no network.
- `direct-bare-pair.sh` — keeps `harness/methods/direct-bare/` honest as the control for
  `direct`'s procedure steps. Derives the expected `direct-bare/template.md` from
  `direct/template.md` by deleting the `## Procedure` section (heading up to
  `## Quality bar`) and the ``(`CHECKPOINT.md` at status `committed`)`` parenthetical, and
  fails on any other difference, so an edit to `direct/template.md` fails the gate until
  `direct-bare` follows it. Also fills both templates through `harness_fill_template` with
  one environment (no unfilled placeholder; `direct-bare` uses none `direct` lacks), and
  checks `direct-bare/run.sh` is executable and equals `direct/run.sh` once comments and the
  method name are set aside. Also pins `harness_branch_name` for a hyphenated method
  (`direct-bare` → `exportStoreDirectBare2`) and that every directory under
  `harness/methods/` yields a branch matching `^[a-z][A-Za-z0-9]*$`. Reads
  `harness/lib.sh`'s fill and naming; no model, no network.
- `vanilla-pair.sh` — keeps `harness/methods/vanilla/` and `vanilla-conv/` one layer apart
  (the tooling-ablation ladder's bottom rungs). The two templates byte-identical, filling
  through `harness_fill_template` with no placeholder left and none `direct` lacks, keeping
  the harness's own parts (the `feature:` line, isolation, gate, `forge.sh pr-open`, the
  banner) and naming none of the doctrine (`CLAUDE.md`, `CONVENTIONS`, `PROJECT_FACTS`,
  README rules, named constants, checkpoint, tests first); `vanilla-conv/run.sh` equal to
  `direct/run.sh` once comments and the name are set aside, `vanilla/run.sh` equal to
  `vanilla-conv/run.sh` once its `# vanilla-only` lines are removed, both launching from the
  tree. Then `vanilla/neutralize.sh` on throwaway repos: the import lines (root and vendored
  copy) and the settings' `hooks`/`permissions` go while the project text and other keys
  stay, `git status` is clean, a `git add -A` commit and an explicit `git add` carry none of
  it, verify passes on an honest build and fails naming the file on a leaked commit, restore
  brings HEAD's files back with no skip-worktree bit or list left, a second neutralization
  over a killed one restores first, a tree with nothing to take out is left alone; and
  `vanilla/run.sh` end to end with a fake `claude` (it saw no import and no hook, ran from the
  tree root, its commit is the feature alone, the tree is restored after a pass and after a
  failure; a build that commits a neutralized file exits 1 naming it; a run whose
  `run.sh` is sent TERM mid-build exits 143 and still restores). Branch names `exportStoreVanilla` / `exportStoreVanillaConv2`. No model, no
  network.
- `split-tests-pair.sh` — keeps `harness/methods/split-tests/` `vanilla-conv` plus an
  independent test author and nothing more. Its `template.md` carries the split marker once,
  both halves open with the `feature:` line, and the implementer half is
  `vanilla-conv/template.md` with exactly one paragraph inserted before `## Finish` — derived
  and compared byte for byte, the paragraph carrying the `%%TESTS_SHA%%` slot and the
  "Test changes" heading — so an edit to `vanilla-conv`'s brief fails the gate until
  `split-tests` follows it. The template fills through `harness_fill_template` with nothing
  left and no placeholder `vanilla-conv` lacks, and an unknown `@@NAME@@` in the author half
  still aborts the fill. `run.sh` launches both sessions from the tree with `vanilla-conv`'s
  flags. Then `run.sh` end to end against a throwaway repo with a fake `claude` behind
  `HARNESS_CLAUDE_BIN` playing both sessions: a good author then an implementer exits 0, each
  session gets its half (the implementer's with the author's sha filled in), both briefs and
  the author's result land in the log directory beside the method result, the test diff
  names the test the implementer edited and not its source, and nothing lands in the tree;
  an author who commits nothing, commits a source file, commits a `README.md` in a folder
  holding none of its tests, leaves source uncommitted, commits under another subject, or
  commits again after the tests commit — alone or before a usage limit, which is then
  refused rather than resumed — or leaves source uncommitted at a usage limit after its
  tests commit, exits 1 with no implementer (the refusals naming the file or
  the later commit); tests kept beside their source (`src/components/Foo.test.tsx` with that
  folder's `README.md`) and a root `conftest.py` pass to the implementer; an
  author on a usage limit exits 2 with its result where the harness reads the reset; the
  re-entry then runs the implementer alone; a failing implementer exits 1 with the test diff
  still written. Branch name `exportStoreSplitTests`. No model, no network.
- `direct-timing.sh` — copies `plan-runner-roots.sh`, the top-level `stamp-timing.sh` and
  `analysis/{pricing,roots,transcript,report}.py` into a throwaway checkout and
  synthesizes a `self/features/` corpus of hand-written manifests, `planning.json` files
  and `timing.jsonl` streams, asserting the direct build's milestone record
  (`../../AGENT_DIRECT.md` → "Checkpoint and resume"): `stamp-timing.sh --self <slug>
  checkpoint status=<status>` appends one line carrying that event, that key and a UTC
  `at` to the second, and appends rather than replaces; it refuses — non-zero, writing
  nothing — a missing slug or event, an unknown feature (naming it), and a detail
  argument that is not `key=value`, because a silently dropped milestone is a hole in the
  only record a direct build leaves between commits; `report.py` derives `tests_s`
  (`planned` → `tests-written`), `direct_build_s` (`tests-written` → `gating`) and
  `gate_s` (`gating` → `committed`) for a `method: direct` feature that has checkpoint
  events and renders them as `↳` sub-rows under "build: implementer" whose minutes sum to
  that row; and neither the keys nor the rows appear for a direct feature without
  checkpoint events or for a `method: plans` feature that has them. A missing
  `stamp-timing.sh` is tolerated rather than fatal, the same convention `cost-recovery.sh`
  uses, so the phases fail loudly instead of the script aborting. No model, no network.
  Depends on `stamp_timing` (`plan-runner-roots.sh`) writing through `jq`, and on
  `report.py`'s `compute_time_rollup` / `render_time_section` reading
  `event: "checkpoint"` with a `status`.
- `stale-failed-sidecars.sh` — copies `analysis/{pricing,roots,transcript,report}.py`
  into a throwaway checkout and synthesizes a `self/features/` corpus of hand-written
  manifests, `planning.json` files, plan `.md` files and `usage.json` sidecars. No
  transcripts, no model, no network: every dollar is a literal in a sidecar, which is
  what `report.py`'s no-recompute contract says it reads. The layout under test is what
  a usage-limit kill plus a manual retry leaves behind (`../../RUNNER.md` → the
  `failed/` paragraph): the runner files a plan's four sidecars as a set, so the killed
  run's `.progress.md` and `.usage.json` sit in `<queue>/failed/` while the retry's
  four sit in `complete/` — two sidecars claiming one stem, and a `failed/` pair with
  no `.md` beside it, which is exactly what crashed the close (now `feature-capture.sh`) on
  vinylCatalogue's `group-commit-all-adjudication`. Every fixture creates `failed/` (or
  `inprogress/`) **before** `complete/`, so a filesystem-ordered walk offers the wrong
  file first — that ordering is the assertion, since the defect was
  `build_usage_index` keeping whichever file `rglob` reached last. Asserts: the stale
  pair does not crash the report and the plan prices at the `complete/` sidecar's
  figure, whole rather than a lower bound; the live sidecar really is `complete/`'s,
  read off the plan-length table, which can only have found the `.md` that exists
  there; the stem is neither missing usage nor an orphan; a `recovered_cost_usd`
  planted in the `failed/` sidecar's `attempts[]` is added to the live figure exactly
  once and reported as recovered dollars, so money recovery writes into a file that
  lost the index is not dropped with it; directory rank breaks a tie when **both**
  candidates have a sibling `.md` (`complete` > `inprogress`, whichever the filesystem
  offers first — the sibling rule cannot decide there, so this is the only assertion
  that pins the rank); and a missing sibling `.md` is a warning naming the path rather
  than a crash, the plan dropped from the plan-length table but still priced. Three later phases are
  the 2026-09-06 backlog items: a prior attempt with **neither** a cost nor a recovered
  figure now marks the total a lower bound and names its `session_id` under
  `cost.unrecoverable_attempts[]`, exactly as the same shape on the live sidecar already
  did — which REVERSES what assertion 2c asserted before, since ruling 4 deliberately
  let such a prior read as free and widening it changes what `total_is_partial` means
  for every feature in both corpora; an attempt reachable through both sidecars (a
  hand-copied file: `write_usage_sidecar` merges by `session_id` into the file at the
  plan's current path) contributes its dollars once and is named once; and
  `cost.multi_sidecar_stems[]` plus one line under the Cost table report a stem with
  more than one sidecar, absent when every stem has exactly one. The recovered-twin
  phase is the contrast that keeps the first of those precise: a prior that WAS
  recovered leaves the total whole. Three further phases are that batch's review
  escalation, closed by its rework: WHICH copy of a deduplicated attempt the dollars
  come from. A live copy null on both figures beside a prior carrying
  `recovered_cost_usd` contributes that figure once, leaves the total whole and names
  the session in neither `cost.unrecoverable_attempts[]` nor `cost.unpriced_plans[]` —
  asserted both where the shared attempt is the plan's only one (the whole-plan unpriced
  path) and where the live sidecar prices an attempt of its own beside it (the
  per-attempt path the escalation described); the same fixture with the prior's figure
  removed is still unpriced, so a merge rule cannot credit a copy that carries nothing;
  and where both copies carry a figure and disagree, the LIVE one is counted, once. The
  last two are green before the rework as well as after — they are what keeps the first
  from being satisfiable by a rule that simply prefers the prior. RED until
  the deterministic index landed — the pre-fix run dies inside
  `compute_plan_length_vs_loc` with a `FileNotFoundError` for the `failed/` `.md` the
  retry moved away. A missing `analysis/` script is tolerated rather than fatal, the
  `cost-recovery.sh` convention. Depends on `report.py`'s `build_usage_index` returning
  a live path plus prior attempts, on `prior_attempt_cost` returning the merged
  `attempts` list `compute_cost_rollup` classifies and on its `ATTEMPT_FIGURE_FIELDS`
  precedence, and on the sibling-`.md`
  readers (`compute_plan_length_vs_loc`, `compute_plan_drift`) warning instead of
  raising — none of which is visible from an import line.
- `stream-capture.sh` — copies the runner scripts into a `mktemp -d` checkout with a stub
  `claude` that **ignores SIGPIPE** and emits an init event, 1500 `assistant`/`tool_use`
  pairs and a priced `result` event (ending chosen by `CLAUDE_STUB_MODE`:
  `normal` | `no-result` | `usage-limit`), and drives it through a real `run-plans.sh
  --self`. The stub's SIGPIPE disposition is the fixture: one that dies with the pipeline
  cannot tell the fix from the defect it was written against — a `tee` in the *middle* of
  the capture pipeline, whose last stage wrote to the caller's stdout, so a consumer that
  stopped reading truncated the record while `claude` ran on to a clean exit (nine merged
  reviews filed as successes with a 689-byte `.stream.jsonl`, a 0-byte `.progress.md` and
  `total_cost_usd: null`). Asserts, for a healthy consumer and again for one that exits
  after two lines — before `claude` is started — and again for one that exits mid-stream:
  the plan is filed to `complete/`, the runner exits 0, `.stream.jsonl` holds all 3002
  lines and ends with the `result` event, the sidecar is priced, and `.progress.md`
  carries one `edit: <path>` line per mutating `tool_use`. Also: a stub emitting no
  `result` event and exiting 0 is still filed by its exit code but warns, naming the plan
  and the stream file, which survives; and the usage-limit routing is unchanged — plan
  left in `inprogress/`, exit 1, reason naming the limit — with the consumer present and
  with it gone. The pre-fix run failed 14 of 31: phase 3 captured 94 of 3002 stream lines
  and 39 of 1500 progress lines, ending on an `assistant` event.
  Four later phases came from the review. **6** feeds in a stream carrying one non-JSON
  line — `claude`'s stderr is merged into it, so a runtime warning lands there — and
  pins that the sidecar and the truncation warning agree about it (priced,
  `result_event: "seen"`, no warning); they used to disagree, one `jq` tolerating bad
  lines and the other not. **7** points `$TMPDIR` at a directory that does not exist so
  `mktemp -d` fails, and asserts the plan is filed to `failed/` naming that directory
  rather than the runner hanging on a marker it can never write — the assertion is the
  watchdog, so a hang is reported instead of stalling the gate. **8** sends SIGTERM to
  the runner alone and **9** to its whole process group (`set -m` gives it one of its
  own), asserting for both that the plan stays in `inprogress/`, the runner exits 130,
  the stream holds what was captured, no `claude`/follower/`tail` is left behind, and the
  capture directory is gone — the orphan check is deliberately budgeted well under the
  `slow` stub's remaining runtime, or an unkilled `claude` finishing by itself would
  satisfy it. Verified by mutation: dropping `stop_capture`'s `kill` fails 8f, dropping
  its `rm -rf` fails 9g, and dropping `follow_stream`'s pid stop condition fails 8f
  and 9f. **10** is the executor's own environment, which nothing else can see: the stub
  records `AGENTTOOLING_HEADLESS`, `AGENTTOOLING_SCRATCH`, its last argument (the
  prompt, to a file of its own — it is many lines) and its whole argv (`.argv`, one word
  per line), and the phase asserts the runner exported both, that the scratch directory is
  under the redirected `$TMPDIR` and exists while the executor runs, that the prompt names
  it alongside the plan's own brief, that `--add-dir` carries that same directory — the
  environment says where it is, only the flag says the executor may write to it, since
  `acceptEdits` reaches the working directory alone — and that it is gone when the pass
  ends. `hooks/allow-repo-commands.sh` is the only reader
  of either variable, so without this phase the two ends of that contract are asserted
  nowhere together. **11** is `cost-capture-collisions`' scrub (design 2026-10-05 §4):
  the stub reports its session id the way the CLI does — an explicit `--session-id`,
  else an inherited `CLAUDE_CODE_SESSION_ID` — and records whether either
  `CLAUDE_CODE_SESSION_ID` or `CLAUDE_CODE_REMOTE_SESSION_ID` reached it and what
  `--session-id` it was handed. `run-review.sh` is driven with both set in the parent:
  the child sees neither (11a–11b), is handed a valid uuid that is not the parent's
  (11c–11d), and the review's `usage.json` records that uuid as its `session_id` and its
  attempt's (11e–11f), which is what the capture's exclusion reads; phase 10's
  `run-plans.sh` launch carries a minted uuid too, a different one (11g–11h). 11i–11m
  read `capture_planning.HEADLESS_PROMPT_MARKER` and assert the prompt the review runner
  really sent carries it, as do `run-plans.sh`, both of `run-verify.sh`'s prompts (verify
  and escalation) and `run-review.sh` — the constant the capture recognises a collided
  runner's conversation by, kept from drifting away from the prompts. RED on main:
  every check but 11d. No model, no network.
  Depends on `plan-runner-lib.sh`'s `run_plan` capturing the stream where nothing
  downstream can truncate it, on `finalize_plan` warning on `rc == 0` with no `result`
  event, on `run_all` leaving the runner alive when its own stdout is closed, and — for
  phases 7 to 9 — on `mktemp -d` being given an explicit template under `$TMPDIR` (a bare
  `mktemp -d` ignores it on macOS, which would make every capture-directory assertion
  here pass vacuously). Phase 10 also depends on the executor scratch directory living
  INSIDE `CAPTURE_TMPDIR`: `capture_dirs_left` counts directories at depth 1 under
  `$TMPDIR` and 8b/9b assert exactly one, so a second `mktemp -d` beside it would fail
  those instead. Phase 11 also depends on `plan-runner-lib.sh`'s `EXECUTOR_SCRUBBED_ENV_NAMES`,
  `EXECUTOR_SESSION_ID_FLAG` and `mint_session_id` at the one launch site, and on
  `analysis/capture_planning.py` importing from `analysis/` with nothing but the
  repository beside it. None of this is visible from an import line.
- `usage-limit-kill.sh` — the runner scripts in a `mktemp -d` checkout with a stub
  `claude` that `cat`s a canned `.stream.jsonl` (`CLAUDE_STUB_STREAM`) and exits with
  `CLAUDE_STUB_RC`, driven through the real `run-plans.sh --self`. The canned stream is
  the whole fixture, which is why this is not a mode of `stream-capture.sh`: that stub
  emits 3002 lines to test capture throughput and every phase here is three events.
  Asserts the hard-killed-session half of `stream_shows_usage_limit`: a stream with no
  `result` event whose last parsed event is an `error` naming HTTP 429 — or naming a
  limit in words — leaves the plan in `auto/inprogress/` and stops the runner with a
  reason naming the limit, while the boundary cases keep routing exactly as before. No
  result and no error event is still an ordinary failure to `auto/failed/`; so is an
  `error` event naming no limit; so is a 429 error followed by more events, since the
  signal is how the stream ENDED and not a scan of its body. A trailing non-JSON line —
  `claude`'s merged stderr — does not hide the error event, since both readers parse
  with `STREAM_EVENTS_JQ`. A stream that DID reach a result event is judged by that
  event alone: a success result after a 429 error is filed complete, and assistant text
  mentioning a rate limit is still not a limit. The original signal is asserted last,
  unchanged. No model, no network. Depends on `plan-runner-lib.sh`'s
  `STREAM_HARD_KILL_LIMIT_JQ` and the shared `STREAM_LIMIT_TEXT_RE`, and on
  `finalize_plan`'s `rc == 2` branch leaving the plan queued.
- `batch-sigpipe.sh` — `level-sentinel.sh`'s scaffolding (the runner scripts, a stub
  `claude` emitting one priced `result` event, a stub green `self/gate.sh`), with
  `run-batch.sh --self` driven into `head -2` so the pipe closes while the batch is
  still inside its build pass. `check-plans.sh` is deliberately NOT copied in, so that
  script's `-x` guard skips the lint and the batch's first stdout line is always its own
  `BATCH 1/3` banner — copying it in would move the "two lines" boundary. Asserts that
  the batch survives its own closed stdout: it exits with its own code rather than 141,
  the build AND verify passes both run and file their plans with sidecars (the verify
  pass is only reachable past the gate banner that used to kill it), and a failing build
  under the same closed stdout exits 1 rather than 141. A healthy-consumer control runs
  first, so a phase-2 failure can only be the closed stdout, and it also pins that the
  batch really does print more than two lines. `${PIPESTATUS[0]}` is read inside the
  subshell that ran the pipeline; the caller's `$?` is the substitution's. Depends on
  `run-batch.sh` installing `trap 'exec >/dev/null; printf "\n"' PIPE` above its first
  write — a handler, never `trap '' PIPE`, for the reason `../PROJECT_FACTS.md` records.
- `report-footnotes.sh` — `stale-failed-sidecars.sh`'s report-only scaffolding
  (`analysis/{pricing,roots,transcript,report,routing}.py` and `rates_history.json` in a
  throwaway checkout, a
  synthesized `self/features/` corpus of hand-written manifests, `planning.json` files,
  plan `.md` files and sidecars; no transcripts, every dollar a literal). Its own file
  rather than a phase of that one because the subject differs: that file is about which
  sidecar the index picks, this one about what the two tables say when a figure is
  missing. Asserts the `†` mark and its footnote on both: a review plan that RAN and
  carries no `total_cost_usd` makes the Cost table's review cell something other than a
  bare `$0.0000`, with a footnote directly under the table naming the bucket, the stem,
  the reason and what recovery made of it, and with the separate **Unpriced plans**
  paragraph gone rather than duplicated — while the build and verify rows, genuinely
  empty, stay unmarked, so the mark means "unpriced" and not "zero". A fully priced
  feature carries no mark and no footnote anywhere. A review plan with a null
  `duration_ms` gets the same treatment in the Time table, and
  `time.missing_duration_plans[]` carries the `{plan, queue, reason}` shape
  `cost.unpriced_plans[]` does — both reason branches pinned by exact text (`no result
  event` from `result_event: "missing"`, `no duration reported, cause not recorded` from
  a sidecar with no such field, the shape every sidecar committed before the field
  existed still has), so no single return value satisfies both. Depends on `report.py`'s
  `MISSING_FIGURE_MARK`, `group_by_bucket`/`bucket_mark`/`bucket_footnote_lines`,
  `missing_duration_reason`, and `compute_time_rollup` returning dicts rather than
  stems — none of which is visible from an import line.
  Two later phases pin the Time table's **second** mark
  (`self/features/recovered-duration-lower-bound/README.md`, item 1): a plan whose
  `duration_ms` is null but whose attempt carries a `recovered_duration_s` contributes
  that span to its bucket, is listed under `time.recovered_duration_plans[]` in the
  `{plan, queue, reason}` shape plus `recovered_s`, is **not** also listed under
  `missing_duration_plans[]`, and its row reads `7.5 ‡` rather than `0.0 †` — two marks
  because `†` says the bucket has no figure and `‡` says it has one and it is a lower
  bound — with a footnote naming the plan, the seconds and the transcript span, while
  `total_is_partial` and the lower-bound line both stay. The phase beside it re-reads the
  transcript-is-gone fixture and pins that nothing about it changed: still `†`, still a
  bare `0.0`, no `‡` anywhere. Both marks are asserted by glyph, so changing either is a
  visible change to the tests.
  **Phases 8–10 pin the per-attempt walk**
  (`self/DESIGN-2026-09-18-minutes-slug-and-quoting.md` §1), with a `resumed_usage_json`
  fixture whose `attempts[]` holds one entry per `claude -p` run: a plan with one measured
  attempt and one recovered one reports the SUM (930s, `15.5 ‡`), is in
  `recovered_duration_plans[]` with `measured_attempts: 1` and `recovered_attempts: 1`,
  is not in `missing_duration_plans[]`, and its footnote says `1 of 2 attempts recovered`;
  a plan with an attempt carrying neither figure is in `missing_duration_plans[]` with
  `unmeasured_attempts: [2]` and `attempt_count: 2`, marks `†`, footnotes `attempt 2 of 2
  unmeasured`, and **still contributes the attempt that was measured** (480s); and a plan
  whose only duration lives in a PRIOR sidecar — the `failed/` pair a killed attempt left
  behind — is measured from it and is in neither list, and `--rounds-md` (the PR body's
  copy of the Rounds table, built by `run_rounds_md` and not by `run_single_feature`)
  prints that plan's review minutes as `report.md`'s Rounds row does (10e–10f; it needs
  `run_rounds_md` to hand `compute_time_rollup` the same `usage_index` the report's does).
  Phases 4b, 4f and 6b assert their
  entries by exact equality, so the added fields are a deliberate change to them.
  **Phase 11 pins that a read does not rewrite** (§4): two consecutive `report.py` runs
  over an unchanged corpus leave `report.md` and `report.json` byte-identical (`cmp`),
  `--all` leaves an existing record alone, a feature with no record still gets one, and a
  run after `planning.json` changed rewrites both. Depends on `report.py`'s
  `attempt_copies`/`plan_duration` and on `write_record`/`GENERATED_AT_MASK_RE` — none of
  which is visible from an import line.
  **Phase 12 pins that a re-render with the streams gone keeps what they said**
  (`self/features/carry-stream-sections/`). Its fixture is the only one here with a
  `.stream.jsonl` beside its sidecar: one `Edit` replacing a line with three. The phase
  asserts, in order:
  - with the stream, `loc_changed` is 3 and `re_hunting`/`edit_overlap` are computed lists;
  - with the stream deleted, a re-render over an unchanged corpus writes nothing (`cmp`);
  - after `planning.json` changes, which is what the annotate step does, the report is
    rewritten and still carries 3 and both lists, and `report.md` never says `not
    computed: streams unavailable`;
  - a fresher stream (a five-line `Write`) is computed, never carried;
  - a feature with no stream and no previous report, or one whose `report.json` does not
    parse, still gets the sentence and exits 0.

  The list-index step phase 12 needs is in the `verify.py` helper's `get_path`
  (`plan_length_vs_loc.0.loc_changed`). Depends on `report.py`'s `previous_report`,
  `carried_loc`, `carried_section` and `STREAMS_UNAVAILABLE`, and on the stream sitting
  beside its `usage.json` as `<stem>.stream.jsonl`.
- `open-session.sh` — the session opener's **body**, which no test ran before: both
  `self/open-session.sh` and `templates/plans/open-session.sh`, with `osascript` and
  `claude` stubbed in a throwaway `PATH` directory, run against a worktree path holding a
  space, a `'`, a `"` and a `\`. The recorded `do script` argument is AppleScript-
  unescaped the way Terminal unescapes a string literal, then run by a shell whose
  `claude` prints `$PWD` — which must be that path intact
  (`self/DESIGN-2026-09-18-minutes-slug-and-quoting.md` §3). Also pins both copies at
  `template-version: 4` and that the two compose the same command, since they are
  hand-kept in step. O1–O5 run under `AGENTTOOLING_PROFILE=local`; **O6** runs each copy
  under `cloud`, where it must exit 0, run no `osascript`, and say the session is already
  in the checkout it was handed (`self/DESIGN-2026-10-05-cloud-execution.md` §1, §3).
  Nothing is opened and nothing is billed: no Terminal, no model, no
  network. `feature-lifecycle.sh` S5c–S5f read the same two files as **text** (the two
  escaping layers are present, the bare single-quoted path is gone, neither spells a
  chained `cd` as a command of its own); this file runs them, which is the only way a
  quoting bug in a path nobody has yet is caught before it bills a session to the wrong
  branch. Depends on `shell_single_quote` and `applescript_escape` by name — the text
  reads in `feature-lifecycle.sh` grep for exactly those call sites.
- `report-carried-streams.sh` — `report-rounds.sh`'s scaffolding (copies of
  `analysis/{pricing,litellm_prices,roots,transcript,routing,report}.py`, a synthesized
  feature of two plan sidecars, one with a `.stream.jsonl` and one without). Asserts
  `report.py`'s "re-hunting / edit overlap computed without streams" WARNs: silent when
  `planning.json` holds a row marked `carried_from` (the missing streams belong to an
  earlier container, and the one `carried` line already says so), and still naming the
  plan with no stream when no row is carried. Depends on `compute_carried`'s reading of
  `planning.json`'s `sessions[]`/`subagents[]` `carried_from`.
- `report-rounds.sh` — `report-footnotes.sh`'s scaffolding with one input added: a
  hand-written `timing.jsonl`. Same throwaway checkout
  (`analysis/{pricing,roots,transcript,routing,report}.py`), same synthesized
  `self/features/` corpus of manifests, `planning.json` files, plan `.md` files and
  sidecars where every dollar and every minute is a literal, and no transcript, model or
  network. Asserts the Rounds table
  (`../DESIGN-2026-09-17-close-and-review-rounds.md` §4, and §9's RD and no-`round`
  fallback): a feature whose stamps carry `round=1` then `round=2`, escalated then
  clean, yields two `rounds[]` rows in that order with each round's build/verify/review
  dollars and minutes partitioned by the round its plans' stamps carry, the review
  plan's stem, its verdict, and `escalations_file` set on the escalated round **only** —
  and the rows' dollars sum to `cost.build + cost.verify + cost.review`, so the Rounds
  and Cost tables cannot drift apart. Each fixture's figures are distinct powers of two,
  so no assertion can pass by reading the wrong plan and no sum is reachable two ways.
  The other phases pin the cases that are easy to get wrong: a `timing.jsonl` with no
  `round` key anywhere renders as exactly **one** round, round 1, unmarked (every record
  committed before this feature); `--rounds-md` prints the heading, the header and the
  rows and **nothing else** — no Cost, Time or Churn section — exits 0 and leaves
  `report.json` and `report.md` byte-identical (`cmp`), which is what `feature-close.sh`
  calls to compose the PR body; the same flag on a feature with **no `planning.json` at
  all**, the state every feature is in when its first PR is opened, still prints the
  table and marks the unfrozen build figure instead of printing a bare zero; and a
  review plan whose `plan_end` carries no `verdict` key leaves `verdict` null while
  still naming its plan, because "unknown" must never render as `clean`. Its last phase is
  the contrast to that `--rounds-md` case: the **plain** `report.py --self <slug>` over a
  feature with a manifest and no `planning.json` — the state before the close captures —
  exits non-zero with one line naming `planning.json` and `feature-close.sh`, no
  `Traceback` in stderr and no `report.json` written, where the PR-body flag beside it
  tolerates the same absence and still prints its table. Depends on
  `report.py`'s `compute_rounds`, `render_rounds_section`, `ROUND_KEY`/`VERDICT_KEY` and
  the `--rounds-md` flag, and on the stamp contract `plan-runner-roots.sh`'s
  `stamp_timing` and `run-review.sh` write (`round` on every pass-stamped event,
  `verdict` and `head` on the review plan's `plan_end`, every detail value a string) —
  none of which is visible from an import line. The table's heading, header row, the `†`
  mark and the `—` absent cell are asserted by value, so a change to any of them is a
  visible change here.
- `orchestration-records.sh` — the orchestration record
  (`../orchestrations/README.md`). Throwaway checkout holding `orchestration-start.sh`,
  `orchestration-capture.sh`, `analysis/{pricing,roots,transcript,routing,manifest,
  capture_planning,report,orchestration_capture}.py` and the feature template, a real
  `git init` (so `agent_tooling` names a commit), `$HOME` in a `mktemp -d` with a
  synthesized transcript filed under two project directories. Asserts: the start's fence
  and its three refusals; `manifest.py --orchestration` add, replace-in-place, set (and
  null), get, window stamping and its refusals; `init --orchestration` writing the
  optional key; the capture pricing every transcript file of the session merged, in-window
  responses only, the subagent's included — two overlapping copies once, a session split
  across two files (its subagent beside the old one) as their sum, a single file as before
  — with the warning naming each file priced (`../features/capture-split-transcripts/`),
  and refusing a session with no transcript; the group report's four feature
  rows (priced; no total; no path; path missing), overhead, total, percentage and
  unpriced count in `report.json` and `report.md`, and an uncaptured overhead. The
  consuming-repo layout is `orchestration-records-in-repo.sh` R2's.
- `coordinator-records.sh` — the coordinator record (`../features/coordinator-cost-records/`).
  Throwaway checkout holding `orchestration-{start,capture}.sh`, `plan-runner-roots.sh`,
  `hooks/{brief_header,orchestrator_role}.py`, `analysis/{pricing,roots,transcript,routing,
  manifest,capture_planning,report,orchestration_capture,coordinator_check}.py`, a real
  `git init` on a branch a committed manifest names, `$HOME` in a `mktemp -d` holding a
  coordinator transcript launched outside every checkout with four delegates (briefed for a
  feature; `feature: none` and unclaimed; `none` but in the claims ledger; `none` but pinned)
  and a claims ledger. K1: `--coordinator` writes `kind` after `slug`, `from` at the
  session's first instant and the coordinator prose, passing the reverse guard a plain start
  is refused by; `--from` sets `from`, a malformed one is refused writing nothing. K2: the
  role module and `refuse_orchestrator_session` pass the coordinator and still refuse a
  plain record's session. K3: the capture prices the transcript plus the one own delegate,
  lists the other three in `subagents_not_priced`, writes `kind`, warns about the manifest
  pinning the session; an orchestrator record on the same session prices all four. K4:
  `kind` and the coordination wording in the report, `--checkout` pricing another repo's
  feature (and the reason without it), its usage errors, a plain record's wording kept.
  K5: `coordinator_check.py`'s two lines, one line, and silence (inside the checkout,
  recorded by either kind, no transcript). K1 also holds the session-id check
  (`../features/hook-role-hardening/`, F2): an id outside `^[A-Za-z0-9_][A-Za-z0-9_-]*$` (at most 128 characters) — a quote, `*`,
  a space, a newline — from `--session` or `$CLAUDE_CODE_SESSION_ID` is refused writing
  nothing, and (round 4) a symlinked `orchestration-start.sh` beside a planted
  `plan-runner-roots.sh` sources its own library and writes its record under the real tooling
  directory. K6 (F1(b)): `manifest.py --orchestration` refuses `session=`/`branch=` on a
  coordinator record's features (null allowed; an orchestrator record still takes both), and
  a `coordinator` record whose features carry a branch is read as a role. No model, no
  network. (Every record call here passes `--self`: the fixture is agentTooling's own
  checkout.)
- `orchestration-records-in-repo.sh` — records live in the repo that ran them
  (`../features/orchestration-records-in-repo/`). Consumer-shaped throwaway tree: a git repo
  with agentTooling vendored under it (no `.git` of its own; `orchestration-{start,capture}.sh`,
  `plan-runner-roots.sh`, `hooks/{brief_header,orchestrator_role}.py`,
  `analysis/{pricing,roots,transcript,routing,manifest,capture_planning,report,
  orchestration_capture,coordinator_check}.py`) and `plans/features/<slug>/report.json`
  files carrying `cost.total`; `$HOME` in a `mktemp -d`. R1: a start with no `--self` writes
  `plans/orchestrations/<slug>/README.md` and nothing inside the vendored copy, and `--self`
  from the vendored copy is refused, writing in neither (`consumer-record-guard.sh` below holds
  every writer). R2: `manifest.py --orchestration … add-feature
  … report=plans/features/<f>/report.json` then `report.py --orchestration` prices it with
  no `--checkout` (`unpriced_count` 0, the home repo's name compared case-insensitively),
  a missing home-repo report says the path does not exist, another repo still asks for
  `--checkout`, which still wins, and an
  `agentTooling` entry in the consumer's record is priced from the vendored `agentTooling/`
  with no `--checkout` (`../features/orchestration-record-fixes/`, item 2). R3: a STRANDED
  slug (legacy `agentTooling/self/orchestrations/<slug>` some fence of which lists a feature of
  the consuming repo and none an agentTooling one, names normalized) is refused by the report, the manifest tool, the capture and
  the start, each printing `git mv agentTooling/self/orchestrations/<slug>
  plans/orchestrations/<slug>` (the text `roots.py` holds) and writing nothing;
  `--self` reads it as before; after the move it reads. R4: `orchestrator_role.py` finds an
  orchestrator record under `plans/orchestrations/` and none for a coordinator's. R5:
  `coordinator_check.py` counts a record in either root. R6: vendored shipped records (a
  feature in agentTooling; none) draw
  `roots.OWN_RECORD_NOTE` and no `git mv` from the report, manifest and capture tools, read
  under `--self`, and a start of the same slug writes `plans/orchestrations/` (a stranded one
  still blocks it). R7: a second throwaway tree, agentTooling as a standalone checkout (own
  `.git`, parent outside any repo): every record tool without `--self` refuses (1) with
  `roots.STANDALONE_REFUSAL` and the tree, parent included, is unchanged; `--self` works, its
  next steps carry `--self`, and its report prices an agentTooling feature from the checkout's
  own root (moved here from R1/R2 by `../features/consumer-record-guard/`).
  R8: `orchestrator_role.py` ignores a record in the standalone checkout's parent
  `plans/orchestrations/` and still reads it from the vendored copy. R9: `coordinator_check.py
  … --self` names `orchestration-start.sh --self <slug>` in the standalone checkout, and names
  no flag from the vendored copy (that start is refused there) or with no flag, and
  `feature-start.sh` passes `SELF_FLAG` to it. R10: `roots.py stranded` agrees with R3/R6
  (the shell's roots and refusal texts were compared with `roots.py`'s here before they had one
  definition; `shared-rules.sh` holds that now, and R3 asserts the refusal text as output). R11 (round 3, merged with
  `../features/hook-role-hardening/`): the role's history and ledger sources span both roots —
  a committed `plans/orchestrations/` record edited to a coordinator or deleted still names its
  session; a consumer ledger line names the `plans/orchestrations/` folder of its slug (the
  consumer root when none exists); the real start's ledger line holds the role for a deleted
  uncommitted record; a standalone checkout reads neither its parent's records nor their
  history. R12 (`../features/pull-round-cleanups/`): a legacy record whose last fence lists a
  consumer feature AND an agentTooling one (any case) is ambiguous — `roots.py stranded` says no,
  and `report.py`, `manifest.py` and `orchestration-start.sh` all refuse it with
  `roots.AMBIGUOUS_RECORD_REFUSAL` — while a consumer-only record still draws the `git mv` from
  the tools and the start; `roots.py start-refusal` exits 0 for an agentTooling-own record and
  for none, and the start fails closed when `roots.py` cannot run. R13: in a consumer whose name
  is agentTooling's, a record listing that name is refused at start with the ambiguous text, and
  one listing only another repo blocks nothing. R14 (`../features/orchestrator-move-length-cap/`):
  `roots.py start-refusal` goes ahead by exiting 0 printing exactly
  `shared_rules.ROOTS_CLI_GO_AHEAD`; with `roots.py` emptied, or a stub that exits 0 printing
  nothing or another line, the start past a vendored record refuses (1) and writes nothing.
  R15 (`../features/orchestration-classifier-gaps/`): every fence counts and repo names are
  normalized — ` consumer`, `consumer.git`, an origin url of it, and a consumer feature in an
  earlier fence only are stranded; the consumer beside `agentTooling.git`, `agentTooling ` or
  agentTooling's origin url, or a first fence listing agentTooling over a last listing only the
  consumer, are ambiguous; no fence, a fence that does not parse (last or earlier), `features`
  an object, or a `repo` that is no string or missing cannot be classified, and the start
  refuses (1) with `roots.UNCLASSIFIABLE_RECORD_REFUSAL`, naming the README, writing nothing;
  for each, `roots.py stranded`, the start and the hook's own G9 decision agree.
  No model, no network.
- `consumer-record-guard.sh` — no record tool writes under a vendored copy's own
  `self/orchestrations/`, `--self` included (`../features/consumer-record-guard/`). Two
  throwaway trees with the same copied files as `orchestration-records-in-repo.sh`: a consuming
  repo with agentTooling vendored under it (no `.git` of its own), and agentTooling as a
  standalone checkout; `$HOME` in a `mktemp -d` holding a transcript for each session a capture
  would price, so only the guard stands between a writer and its write. C1: in the consumer,
  `orchestration-start.sh --self <slug>`, orchestrator and `--coordinator`, refuses (1) with
  `roots.VENDORED_SELF_WRITE_REFUSAL` naming `plans/orchestrations/<slug>/`, and a checksum
  snapshot of both record roots and the ledger is unchanged. C2: against a record shipped under
  the vendored `self/orchestrations/`, `manifest.py --self --orchestration` `add-feature`,
  `set-feature` and `set-window-to`, `orchestration-capture.sh --self`,
  `orchestration_capture.py --self` and `report.py --self --orchestration` each refuse (1) with
  the same text and write nothing (no `planning.json`, no report). C3: `manifest.py --self
  --orchestration … get` still reads the shipped record, `hooks/orchestrator_role.py` still
  finds its role, and `coordinator_check.py` still counts it as naming its session (a session
  no record names still draws the advisory). C4: the no-`--self` start still writes `plans/orchestrations/`. C5: in the
  standalone checkout every one of those writers works under `--self` (both starts,
  the three manifest writes, `planning.json`, `report.json`/`report.md`). C6: `roots.py
  self-write <slug>`, what the shell start asks, refuses with the text in the vendored copy and
  allows in the standalone one; with `roots.py` moved aside the standalone `--self` start
  refuses (1) saying it cannot ask, and writes nothing — it fails closed. C7
  (`../features/orchestrator-move-length-cap/`): the standalone `self-write` go-ahead is exit 0
  printing exactly `shared_rules.ROOTS_CLI_GO_AHEAD`; with `roots.py` emptied, or a stub that
  exits 0 printing nothing or another line, the `--self` start refuses (1) and writes nothing.
  No model, no network.
- `security-audit.sh` — the security audit of a hook change (`../features/hook-role-hardening/`,
  item 4; `../../LIFECYCLE.md` → "The security audit"). Recorded by the gate, beside
  `brief-conformance.sh`, since `../features/review-runner-resume/` (before it, only
  syntax-checked). Throwaway agentTooling checkouts
  with a bare origin (the real runners, `feature-close.sh`, `analysis/`, `hooks/`,
  `templates/SECURITY_AUDIT.md`), each on `claude/feat` with a commit changing one path, and
  a stub `claude` that writes the review's report or — for the audit's prompt — the audit's,
  logging the order. R1: a `hooks/` change queues `01-audit-opus.md` from the template into
  plans[], runs it before the review in the one pass, stamps `audit_end` (clean, at the
  review's head), leaves `latest_review_plan`/`completed_review_count` on the review, and
  commits the audit report; R2: `.claude/settings.json` counts as a hook change, and a
  second queueing of the same audit stem (the review moved back to `incomplete/`) leaves it
  in `plans[]` once (`../features/conformance-carry-forward/`); R3: any
  other path queues nothing; R4: an escalated audit is stamped so, leaves its rework brief
  and the pass names the rework; R5: an audit with no review after it is refused. C1–C5,
  `feature-close.sh` (a stray file stops it at the check after the audit's): a clean audit
  at the judged head prints the audit line and goes on; a non-hook change is untouched; an
  escalated audit, no audit, and an audit at another head are each refused. From security
  audit round 1's probes: F2 (hooks/ moved behind a symlink, a module moved and linked back:
  queued), F6 (each enforcement file, `.claude/`, a non-ASCII name: queued and named), F5 (a
  hand-queued audit of another model or body: refused), F3 (a hook edit by the review after
  the audit: stamped `stale`, close refuses), F1 (a hook change under `<slug>: cost records`,
  a `<slug>: PR` commit outside the features directory: refused), F4 (a forged plan and stamp
  with no committed report: refused), F7 (a base moved after the review, a base that empties
  the diff: refused); and from round 2's: N8 (a review resumed from inprogress/ with no
  audit: the audit queued beside it there and run first, a forged report overwritten —
  refused before `../features/review-runner-resume/`), N9 (a neutered audit in inprogress/: refused), N10 (a mode change after
  the audit: stale; a symlink at an audit path: refused, F2a/b), N11 (enforcement scripts
  edited by the review: stale; a feature touching only them: audited; a base at the
  feature's own commit: audited through the default branch); and from
  `../features/review-runner-resume/` (items 6 and 2), with the stub review stopped by the
  usage limit under `REVIEW_LIMIT`: M1 (killed after the audit, re-run plain: the audit reused,
  only the review run, `audit_end` clean at the round's head, a coordinator's `set-plans` that
  dropped the audit's stem repaired — every `review/complete/` stem in `plans[]` once and
  `report.py` excluding none — and the close accepting the audit), M2 (a commit before the
  re-run: the audit runs again before the review, its sidecar kept), M3 (an uncommitted hook
  edit before the re-run: the same); and from
  `../features/audit-blocking-classes/`: B1 (a clean report whose `## Findings` holds only
  `non-blocking` rows — one with a `|` in a later cell — or `None.` passes the close's audit
  check), B2 (a `blocking` row under a clean verdict: refused, named), B3 (an unclassified
  first cell, a prose line, or no `## Findings` section: refused), B4 (the template carries
  the rule text: `REGRESSION`, `pre-existing silent allow`, both findings headings, an
  unclassifiable finding is blocking, and the old "even when the base allows it too" is absent), B5 (`audit_report_unclassed` alone: a table with no `class` header
  row has its first row read, a second `## Findings` section is read, header plus
  non-blocking rows prints nothing). The stub audit writes the new report shape; `AUDIT_FINDINGS` and
  `AUDIT_NO_FINDINGS_SECTION` steer it. From `../features/audit-stopping-rule/` (the round
  cap as an exit; its fixtures add a stub `self/pr.sh` at a chosen template-version that logs
  `AUDIT_OPEN_FINDINGS` and the file's text, and `conformance.py`; the stub `claude` logs each
  prompt under `PROMPT_OUT_DIR`; a second round is queued by hand as the runner's next-round
  line says): S1 (one escalated audit round, clean review: the close refuses, naming the count
  and the cap of 2), S2 (the second: the open-findings audit line, then the stray stop; with
  nothing stray `pr.sh` is handed `AUDIT_OPEN_FINDINGS` naming a file holding the blocking row
  and never a caller's own value — under a `TMPDIR` whose name holds a space, where the
  close leaves no file behind (`../features/conformance-carry-forward/`) — and a clean audit
  hands it nothing), S3 (a second round
  stamped `stale` with an escalated report, and a clean-then-escalated pair: refused), S4 (the
  cap reached but the committed report at the judged head clean against an escalated stamp; a
  template-version 7 `pr.sh`; no `conformance.py`: each refused, the latter two naming what is
  missing), S5 (`audit_escalated_rounds` alone: another subject, a round commit that leaves the
  report alone, a clean report, a non-numeric round and an unreadable head do not count; from
  `../features/round-integrity/`, neither does a round commit no `plan_end` names — a forged
  round 0, a reused round number, a forged round on a merged side branch — which
  `round_commit_problems` names with the doubled round, while `round_commit` takes a round
  from the commit its pass recorded), S6
  (`run-review.sh`'s last lines: round 1 names the rework and the count, round 2 the close and
  the open, marked PR; after both, every stem in `plans[]` once), S9 (a forged `review round 0`
  commit with an escalated audit report, then one real escalated round: the runner counts 1
  and the close refuses naming the forged commit, before the audit check), S7 (the review prompt carries the audit-paths paragraph when an audit
  is queued in the pass and not otherwise, and the audit prompt never does), S8
  (`templates/SECURITY_AUDIT.md`, `LIFECYCLE.md` and `ORCHESTRATION.md` name the
  pre-existing capability class, the re-run of earlier findings and the cap as an exit, and no
  longer say the coordinator stops and the owner rules which findings move to the BACKLOG).
  No model, no network.
- `close-backlog.sh` — filing a clean round's non-blocking findings after the review
  (`../features/close-after-filing/`; `../../LIFECYCLE.md` → "6. Close"). The same fixture
  shape as `security-audit.sh`, plus a `self/BACKLOG.md` in the base, each checkout reviewed
  clean once (a stub `claude`) and every case reset to the tree the review left, its own
  commits added, and the close stopped by a stray file. K1/K2: one or two `feat: backlog`
  commits touching `self/BACKLOG.md` alone pass the head check. Refused, the refusal naming
  the allowed path (the file and the subject): K3 the subject with another file beside the
  BACKLOG; K4 the BACKLOG alone under another subject; K6 the BACKLOG deleted, made a
  symlink or made executable under the subject; K7 `plans/BACKLOG.md` (the other layout's
  file) under it; K8 a merge under it whose first-parent diff is the BACKLOG alone; K5 an
  audit path under the subject, alone or beside the BACKLOG; K11 a new file named
  `self/BACKLOG.md<LF>`, or an executable `self/BACKLOG.md<LF><LF>`, alone under it (the
  security audit's B1: `$(…)` strips trailing newlines, so `commit_changes_only` compares
  past a sentinel); K12 the same trick under `feat: review stamps`; K13 a gitlink beside the
  BACKLOG or beside `timing.jsonl` under `feat: review stamps`, hidden from a porcelain diff by
  an excluded `.gitmodules` with `ignore = all`, or at `hooks/sub` hidden by
  `diff.ignoreSubmodules=all` (the audit's round-2 B2: every name list is read
  `--ignore-submodules=none`); K14 `feat: review stamps` making `timing.jsonl` executable
  (round 2, C24); K15 an unreviewed `hooks/policy.py` commit shadowed by a local
  `git replace` with a stand-in touching only the BACKLOG under `feat: backlog`, or only
  `timing.jsonl` under `feat: review stamps` (round 3, B3: the close exports
  `GIT_NO_REPLACE_OBJECTS=1`); K16 an unreviewed `docs-notes.txt` change hidden by a cyclic
  `.git/info/grafts` under either subject (round 4, B06: the close exports
  `GIT_GRAFT_FILE=/dev/null`; each case first asserts plain git, grafts on, sees only the
  allowed file). L2 calls `audit_paths_in_range` directly: a gitlink at
  `hooks/sub` under `diff.ignoreSubmodules=all` is listed. On a hook change behind
  a clean audit, K9 a BACKLOG commit after the stamps keeps the audit line and passes, and
  K10 one carrying an audit path is refused. L1: `resolve_roots`' `BACKLOG_LABEL` per layout;
  D1: `ORCHESTRATION.md`, `LIFECYCLE.md` and `templates/SECURITY_AUDIT.md` name the
  `<slug>: backlog` commit. No model, no network.
- `orchestrator-role.sh` — the orchestrator role guard's script half
  (`../features/orchestrator-role-guard/`). A throwaway agentTooling checkout with a bare
  origin (the real `feature-start.sh`, `feature-close.sh`, the four runners,
  `plan-runner-{lib,roots}.sh`, `env-profile.sh`, `stamp-timing.sh`,
  `orchestration-{start,capture}.sh`, `hooks/{env_profile,orchestrator_role,shared_rules}.py`,
  `analysis/*.py`, a stub gate, worktree hook, `claude` and `gh`), profile `cloud` (the
  caller's `AGENTTOOLING_PROFILE` is cleared first, beside `CLAUDE_CODE_REMOTE`: a cloud
  `feature-start.sh` exports it and runs the gate under it. The test exports `cloud` itself just
  before the `unset`, so every run holds it to clearing it, `../features/pull-round-cleanups/`), a
  record `self/orchestrations/wave/` written by the real `orchestration-start.sh` for
  session S and committed on `main`, the checkout on `claude/feat-x`. U1/U2: the module's
  CLI and the shell reader (`orchestrator_record_for_session`) print the record for S and
  nothing for another id, an empty id, a missing directory, a record whose fences name
  only other sessions or an unparseable fence, and the record for S when any of its fences
  names S, a later `{}` or other-session fence notwithstanding
  (`../features/hook-role-hardening/`), and G9/G10 hold the git-dir ledger (written by the
  start, read when the record is rewritten or deleted, when the records cannot be listed,
  past a line with no newline, bad bytes or a third word, from a linked worktree, after
  `--`; a `.git` naming no directory fails closed; the start refuses `--reason`, `-x`, `-`
  and a 129-character id; a `.git` with no HEAD fails closed and an enclosing checkout's
  ledger is read past a nested one); G11 holds the record as first committed (a committed
  record edited to a coordinator or deleted, no ledger, still names S; an uncommitted one
  answers from the working tree; git off PATH fails closed); G12 holds round 3's R4–R6 (a
  readable ledger wins over an unreadable history, a merge-only add, a shallow boundary never
  read as the add, 300 records in one bounded call); `--reason` names the slug, the record and
  `templates/plans/ORCHESTRATOR_BRIEF.md`; U3: a record under the consuming repo's
  `plans/orchestrations` is the role, and a legacy one in the vendored `self/orchestrations`
  keeps its role and is found first (that the roots are `analysis/roots.py`'s is
  `shared-rules.sh`'s, not compared here). G1–G6: the six scripts as S exit 1 with the
  `  refused  ` line and write nothing (clean tree, no lock, no branch, no feature
  directory, no `timing.jsonl`); G7: another id starts and `run-plans.sh --self` exits 0;
  G8: the capture and `manifest.py --orchestration get` are not guarded. V1–V3: the
  reverse guard in `orchestration-start.sh` (a tracked manifest naming the branch or
  holding the session refuses, naming the manifest; another branch and id proceeds); V4: a
  manifest directory git C-quotes still refuses (`ls-files -z`). B1–B6
  (`../features/orchestration-start-branch-v2/`): under the cloud profile the start refuses a
  detached HEAD or `main` without `--branch`, naming `--branch claude/<slug>`, and writes
  nothing; `--branch` is refused locally and with `--coordinator`; with it the branch is cut
  off `origin/main`, the record is its one commit and it is pushed; a branch on origin is
  refused in a single-branch clone, an unreachable origin refuses, a branch a manifest on
  `origin/main` names (C-quoted directory) refuses; and a vendored copy in a consuming repo
  refuses a branch its `plans/features` names and commits the record in
  `plans/orchestrations` on the cut branch; B7: `--branch` takes `claude/<slug>` only —
  `origin/main`, `origin/HEAD`, `origin/claude/x`, `+main`, `main`, `claude/Bad_Name` and the
  other ref spellings are refused before any write, naming the flag, with origin's and the
  checkout's refs unchanged. Every fixture that runs `orchestration-start.sh`
  in a git checkout copies `env-profile.sh` and `hooks/env_profile.py` beside it (the start
  decides the profile through them and refuses without them). Depends on `plan-runner-roots.sh` being the only file the scripts source for the rule
  and on `hooks/orchestrator_role.py` sitting at `<tooling>/hooks/`. No model, no network.
- `shared-rules.sh` — the single definition of every rule the PreToolUse hook shares with
  `analysis/` or a top-level script (`../features/shared-hook-rules/`), replacing the two
  equality-of-copies checks the mirrors needed. S1: `hooks/shared_rules.py`'s CLI prints the
  values asked for, one per line, and exits 2 with nothing on stdout for an unknown name or
  none; its values are the ones the rules have always had (record roots, record name, ledger
  name, fence keys, slug pattern, both refusal texts, `roots.py`'s CLI go-ahead token
  `ROOTS_CLI_GO_AHEAD`, bound by `roots.CLI_GO_AHEAD`); it imports only `re` and `sys` and
  opens nothing. S2: every name `roots.py`, `orchestrator_role.py`, `manifest.py`,
  `routing.py`, `coordinator_check.py`, `orchestration_capture.py` and the hook bind to a
  shared rule IS the `shared_rules` object (identity, not equality), `roots.py`'s `*_PARTS`
  are the roots split, and `wire-settings.py`'s `POLICY_ASK_RULES` and `RETIRED_EDIT_ASK_RULES`
  are the exact strings, the record roots in them built from `shared_rules`.
  S3: an AST scan finds no module-level assignment of a shared literal in `hooks/*.py`,
  `hooks/allow-repo-commands.sh` or `analysis/*.py`, and a line scan none in the top-level
  `*.sh`, apart from the pairs that share a value and not a meaning, listed in the test with
  why. S4: no `MIRRORS`/`MIRRORED` under `hooks/`, `analysis/` or the top-level `*.sh`. S5:
  fail-safe by caller — a `hooks/` without `shared_rules.py` still approves `ls` and answers
  exactly as one without `orchestrator_role.py` does (the role rule silent); a vendored
  `orchestration-start.sh` over a missing or broken module refuses (exit 1, naming
  `shared_rules.py`) and writes nothing, with or without `--self`. S6: the start script runs
  the CLI and evals nothing. Fixtures under `mktemp -d`; no model, no network. Depends on
  `hooks/shared_rules.py` printing the upper-case string constants `orchestration-start.sh`
  asks for, and on `analysis/roots.py` and `wire-settings.py` binding by reference. Every
  fixture that vendors `analysis/` or `orchestrator_role.py` copies `hooks/shared_rules.py`
  beside it (`roots.py` imports it; a fixture that runs `analysis/` scripts from a directory
  standing where `analysis/` does needs `hooks/` beside that directory). A fixture that runs
  `orchestration-start.sh --self` copies `analysis/roots.py` too: the start asks `roots.py
  self-write <slug>` before writing and refuses when it cannot ask
  (`../features/consumer-record-guard/`; `orchestrator-role.sh`'s G10 ledger fixture does).
- `hook-orchestrator-role.sh` — the hook half of the same guard. The allowlist reads
  through `simple_line` (`../features/hook-allowlist-deny/NOTES.md` lists the rows that
  left it: they are in `DROPPED_FROM_SANCTIONED` and the comment over `ROUND3_ADMITTED`,
  and `BASELINE_MOVED` names the three lines H20's baseline comparison expects to differ).
  H30: the record move with a quoted redirect in it is denied (`MOVE_QUOTED_REDIRECTS`)
  and with a real one approved (`MOVE_REAL_REDIRECTS`), and a push that names its branch
  by `"$(git branch --show-current)"` is the allowlist denial. H31: a harmless redirect
  with a separator glued to it (`ls 2>&1;ls`, `ls >/dev/null|ls`, `GLUED_REDIRECT_DENIED`)
  and anything after the heredoc word's `)"` (`HEREDOC_TAIL_DENIED`) are the allowlist
  denial, and the same joins with a blank after the redirect and the heredoc word ending
  the line are admitted (`SPACED_REDIRECT_ADMITTED`, `HEREDOC_LAST_ADMITTED`). Two fixtures (a consuming
  repo with the hook under `agentTooling/hooks/` and the record under
  `agentTooling/self/orchestrations/`; agentTooling's own shape), each fed the PreToolUse
  payload under both profiles. H1: a build script from S — `feature-start.sh`, `run-batch.sh`,
  `bash run-review.sh`, `feature-close.sh`, `run-plans.sh` behind a chain, `run-verify.sh`
  — is denied with the role reason; H26 (hook-audit-gaps, B1): the heredoc-terminator exploit — a commit message
  or `gh pr create` body closed by `EOF)`, then `; ./feature-start.sh zz ; echo "⏎EOF⏎)"` — is denied from S, and
  so is every spelling round 2's audit found bash 5.2 to end the body at (`EOF )`, `EOF⇥)`, `EOFS)`, `EOF x)`,
  `EOF a b c)`, `EOFxyz ; true)`, `EOF'q')`); H21's `…⏎EOF ⏎$(touch pwned)⏎…` row left the admitted set for
  the same reason (a body line that begins with the delimiter and goes on is refused, whatever follows it);
  round 3 pins three more heads bash ran the build script behind — an unquoted delimiter's terminator joined
  across a line continuation, and a `$(` and a `<<` split by one — and the audit's o4 the other way: a quoted
  delimiter's `EO\⏎F)` is body text, and the orchestrator's commit is not denied;
  H2: not from another session or with no `session_id`;
  H3: `ls`, `cat …/feature-start.sh`, `orchestration-capture.sh` and `manifest.py
  --orchestration … get` stay unjudged; H4–H6: an `Agent` whose prompt opens `feature: `
  is denied from S with the role reason, and otherwise never with it (a prompt with no
  brief header is the header rule's deny — `brief_header.py` is among the copied files —
  and one with no prompt prints nothing); H7: malformed payloads exit 0; H8: both
  shapes answer the same; H9: the role deny reads `brief_header.parse` — from S a
  `feature: none — <reason>` brief prints nothing, and a `feature: <repo>/x` brief behind a
  leading newline is denied with the role reason; H10: a coordinator record (`"kind":
  "coordinator"`) is no role — from its session, with and without a delegate's `agent_id`,
  no build command or implementer brief is the role denial; H11
  (`../features/hook-role-hardening/`, F1(b)): the orchestrator's record hand-edited to
  `kind: coordinator` while a feature entry carries `session`/`branch`, or with a later `{}`,
  coordinator or other-session fence appended, still denies a brief and `feature-start.sh`,
  while a genuine coordinator record with pr/report features does not; H12 (F4): a build
  script behind `env`, `command`, `env NAME=v`, `env env`, `/usr/bin/env`, `exec -a`,
  `nohup`, `time`, `nice`, `timeout`, `stdbuf`, `xargs`, `sudo`, quoted, split by quotes, as
  a glob or brace group, in `bash -c`, piped into `sh`, behind `find -exec` or in a heredoc is
  denied from S and never the role denial from another session, while `grep`/`head`/`wc`/
  `cat | grep` over a script are not; H13: a session only the git-dir ledger names is denied;
  H14 (round 1, F8b): ANSI-C/locale quoting, extended globs, another case, `rg --pre`, `cat … |
  bash`, `find -exec {}`, GIT_EXTERNAL_DIFF and a git alias naming a script are denied; H15
  (F10): the orchestrator's records commit (heredoc message), push, `gh pr create`, git/sed/
  `bash -n` reads of a script, `$VAR`, `find -exec grep {}`, list globs are never the role
  denial; H16 (F8a): from S the repo-code runners are never `allow`; H17 (round 2, N1/N4):
  `bash -n +n`, `bash -n +o noexec`, `sh -n +n` over a script are denied from S and never
  `allow` for anyone else, and a command spelling the heredoc placeholder is still judged;
  H18–H20 (round 3, the orchestrator allowlist): H15 now holds the shapes it admits; round 1's
  dropped items (`git grep`, `bash -n`, `find -exec`, `$HOME`, globs, a loop) and heredoc /
  branch-substitution abuse are the allowlist denial; every round-2 probe it does not admit is
  denied from S; and for a non-orchestrator round 2's 133-command regression set answers
  byte-identically to `origin/main`'s hook (but the rows of `BASELINE_MOVED`, which a feature
  moved on purpose and which are held to "not approved" until that feature is the baseline:
  `ls {a,b}`, `../features/hook-allowlist-approval/`); H21–H22 (round 3): every row of the auditor's
  a1–a4/a6 probes from S — the admitted ones not the allowlist denial, all others denied —
  and the entry-point, refspec, `git add`, report/capture/uniq/tail/diff/gh/signature edges;
  H23 (round 4): `printf -v` in any spelling is the allowlist denial, and a symlink to the real
  `orchestration-start.sh` is no entry point; H24 (lifecycle round 2's audit): `git add`
  takes only existing regular files (pathspec magic, globs, directories, nested `.git` refused),
  and `date` only `+FORMAT` operands; H25 (`../features/orchestration-records-in-repo/`, round
  3): `manifest.py`/`report.py --self --orchestration …` are admitted (`--self` first only), and
  an orchestrator recorded in the consuming repo's `plans/orchestrations/` gets the role reason
  naming that record on a build script and an implementer brief, the allowlist on anything
  else, and its record tool admitted; H28 (`../features/orchestration-start-branch-v2/`): from
  S in the consumer fixture, `git mv agentTooling/self/orchestrations/wave
  plans/orchestrations/wave` from the repo's root is approved outright under both profiles,
  and another record, destination, file, option, extra word, `-C`, cwd, the standalone
  fixture, an existing destination and a chained line are not (the move piped into `cat`,
  doubled with `&&`, or chained with `ls` either side is the allowlist denial, and the move
  alone still approves: `../features/own-push-transport-keys/`'s orchestrator addendum);
  with no `plans/` the printed
  remedy `mkdir -p plans/orchestrations && git mv …` is approved and really moves the
  committed record, and every other `mkdir` spelling or join, a symlinked `plans` or
  `plans/orchestrations` and a record README symlinked into another folder are not; with
  `analysis/` in the fixture's vendored copy (`../features/orchestrator-record-move-guard/`),
  S's record that is not stranded (O18) or is ambiguous, and, for a session only the ledger
  names, another session's stranded record (O39) and an empty folder (O40), are the allowlist
  denial; H29 (`../features/orchestrator-move-length-cap/`): the line cap
  `ORCHESTRATOR_MAX_LINE_CHARS`, read from the hook module itself, holds for the move — the
  move and the `mkdir -p` remedy, padded with spaces to exactly the cap, are approved, and one
  character past it each is the allowlist denial; H27 (`../features/python-entry-exact/`): the
  propagation audit's B1 (`manifest.py --orchestration A --orchestration get
  --orchestration=x set-window-to …`) and B2 (an abbreviated writing flag beside a decoy
  `--since '--list- x'`), with the repeat in each position, `=` forms, every abbreviation of
  each capture writing mode, decoy `--checkout` values and extra or missing operands, are the
  allowlist denial from S, while the record tool's four subcommands, repeated `--checkout`
  and the documented listings are admitted. Depends on the payload fields `tool_name`, `session_id`,
  `cwd`, `tool_input.{command,prompt}`. No model, no network.
- `hook-brief-header.sh` — the hook half of the brief-header rule
  (`../features/delegate-cost-claims/`). The same two fixtures as
  `hook-orchestrator-role.sh`, `brief_header.py` copied beside the hook, plus a third whose
  `hooks/` lacks it; every case under both profiles. G1: an `Agent` prompt with no header
  on its first non-empty line — plain text, the header further down, `feature: x` with no
  slash, a header with a trailing remark, an empty prompt — is denied from another
  session, from none, and from the orchestrator, the reason
  naming `feature: <repo>/<slug>`, `feature: none` and cost attribution and never the role;
  G2: `feature: <repo>/<slug>` (blank lines and indentation before it allowed), `feature:
  none — <reason>` and `feature: none - <reason>` print nothing; G3: from the orchestrator a
  `feature: <repo>/<slug>` brief is still the ROLE deny; G4: no prompt, or a non-string
  one, prints nothing; G5: without `brief_header.py` the rule is silent; G6: the tracked
  `.claude/settings.json` wires the hook for the `Agent` matcher. No model, no network.
- `delegate-cost-claims.sh` — `subagent-capture.sh`'s scaffolding (with `manifest.py`,
  `report.py` and `hooks/brief_header.py`), a coordinator outside any repo whose delegates
  record branch `HEAD`, for `../features/delegate-cost-claims/`. B1: the header grammar,
  case by case (`brief_header.parse`, `feature_of`, `feature_lines`). K5: a feature with
  nothing claimed and nothing met passes `--claim-check` (exit 0). A1–A4, the capture's
  auto-claim: the delegate briefed `feature: agentTooling/<slug>` is pinned into the
  fence by `manifest.py`'s writer, said so, and priced `pinned`; one whose repo half
  differs in case is too; a `<slug>-two` brief, a header with a remark, an ambiguous
  brief, one another manifest pins, one the ledger holds for another feature, a headerless
  one and one this feature excludes are not, the ambiguous and the elsewhere-pinned named
  with why; a second capture pins nothing new. A5: a delegate briefed for the feature
  whose parent is a runner session is not pinned, and no "matches no transcript" warning
  follows; A6: one whose parent the capture selects is not pinned and is priced `parent`.
  K1–K7, `--claim-check`: a claimed build
  exits 0 writing nothing; a build that claims nothing but met a manually excluded session
  on its branch and a headerless delegate in its window exits 5, naming both with their
  exact `manifest.py --self <slug> pin-session|pin-subagent <id>`, writing nothing, and not
  naming a delegate briefed for another feature or one older than the window; a delegate
  the capture would auto-claim counts as claimed with the fence untouched; an unclaimed
  `main` session in the window is named with its `pin-session` command; a feature built
  entirely by runners exits 0, and the real capture of the same fixture agrees (exit 0,
  the evidenced zero written). R1–R4:
  `manifest.py allow-unclaimed` refuses an empty reason, writes one into the fence, the
  capture copies it into `planning.json`, and `report.py` prints it in `report.md`'s
  warnings. No model, no network.
- `env-profile.sh` — the profile detector, the checkout-layout adapter, the confinement
  check and `forge.sh`'s profile-dependent verbs
  (`self/DESIGN-2026-10-05-cloud-execution.md` §1, §5; `self/features/execution-profiles/`).
  The detector is sourced in a child shell with **both** variables cleared first and then
  the case's own set, so the result never depends on the machine — a cloud container sets
  `CLAUDE_CODE_REMOTE=true`, a laptop does not. D1–D5: an explicit `AGENTTOOLING_PROFILE`
  wins either way and the description names it; `CLAUDE_CODE_REMOTE=true` alone is
  `cloud`; neither (or `CLAUDE_CODE_REMOTE=false`) is `local` by `default`; a value that is
  neither fails `profile_check` naming it; the decided value reaches a child. M1–M6
  import `hooks/env_profile.py` as the hook does, with an explicit mapping: the same three
  steps, each returning the profile AND its decider; an invalid override raises
  `InvalidProfile`, a `ValueError` carrying the value, never a silent `local`; no mapping
  reads the process environment. M7: sourcing `env-profile.sh` makes exactly one `python3`
  call (a logging `python3` first on `PATH`), to that module. M8: with no module beside a
  copy of `env-profile.sh`, the profile is empty, a warning names `env_profile.py`, and
  `profile_check` refuses. M9: the same undetected path sourced under `set -euo pipefail`
  — once with no `python3` on `PATH` (only `dirname`), once with no module — carries on
  to the warning and the refusal instead of exiting silently on the first `read`'s EOF
  (`self/features/env-profile-set-e/`). L1–L2, on a
  throwaway repo with a bare origin: the local checkout is `<primary>/.worktrees/<slug>` on
  branch `<slug>` and `create_checkout` makes exactly that worktree; the cloud checkout is
  the primary, the branch the `--branch` value or the current branch off the base, none on
  the base, and `create_checkout` cuts the named branch with no worktree, or does nothing
  when already on it. C1–C3 run `self/profile-confinement.sh`: this checkout passes; a
  planted tracked `feature-start.sh` reading `CLAUDE_CODE_REMOTE`, or `feature-close.sh`
  reading `AGENTTOOLING_PROFILE`, fails naming the file; `CLAUDE_CODE_REMOTE_SESSION_ID`,
  a `.md`, an allowlisted adapter, a file under `self/tests/` and an untracked file all
  pass; C4: the detector module `hooks/env_profile.py` spelling both passes, and a hook
  `hooks/allow-repo-commands.sh` spelling one fails naming it — the hook is not
  allowlisted. F1–F5 drive a copy of `forge.sh` (with `env-profile.sh` and
  `hooks/env_profile.py` beside it) in a checkout
  whose origin is a GitHub url, against a stub `gh` logging every argv: `auto-merge`
  locally is exactly one `pr merge <url> --auto --merge --delete-branch` and never a
  squash; under cloud exactly one `api -X PUT repos/<o>/<r>/pulls/<n>/ccr/auto_merge -f
  merge_method=merge` and no `gh pr` or `auth status`; a url with no number fails before
  any call, a failing `gh` fails it non-zero, no url is a usage error; `reachable` is
  `auth status` locally and `api repos/<o>/<r>` under cloud, non-zero when either fails;
  an explicit profile that is neither refuses every verb before any call. No model, no
  network.
- `cloud-start.sh` — `feature-start.sh` under the cloud profile, where the container is
  the worktree (`self/DESIGN-2026-10-05-cloud-execution.md` §2, §3, and the
  start-instant ruling in `self/features/execution-profiles/README.md`). Every scenario is
  a fresh "container" — a throwaway checkout with a bare origin, the real
  `feature-start.sh`, `plan-runner-roots.sh`, `env-profile.sh`, `self/open-session.sh` and
  `analysis/*.py`, a stub hook recording its cwd and failing on `HOOK_STUB_RC`, a stub
  green gate, and no `.claude/` at all (the policy is tracked, so a `--self` start
  generates nothing) — and every start runs with `AGENTTOOLING_PROFILE=cloud`,
  `CLAUDE_CODE_REMOTE` cleared and `$HOME` a scratch directory. The assigned branch is cut
  by the test itself (`git checkout -b claude/… origin/main`), as a cloud session finds
  itself on before any start. Asserts B1 (on the base with no `--branch`: refused naming
  the flag and the conventional `--branch claude/<slug>`, nothing created), B2 (the same on
  a detached HEAD, which the refusal calls that rather than "the base"), A1–A5 (on the assigned branch: no `.worktrees/`, the hook in
  the primary, `S: start` directly on `origin/main`, `branches` that branch, `profile`
  `cloud`, the session pinned in `sessions` by the start itself
  (`self/features/start-light-path`, item 1), no routing record and the word "coordinator"; `from` the coordinator's
  transcript's first instant **exactly** — the fixture's first line carries `.500`, which
  `from` keeps (A2 expected the floor to the second until issue #82;
  `self/features/session-start-precision`) — and `capture_planning.py` then selecting it
  by that pin; `report.py` printing `Profile: cloud`; with no readable transcript, the
  clock and exactly one `warn` naming `set-window-from`), A6 (that warning's remedy: the
  clock-stamped coordinator's transcript written afterwards, its `.500` first line two
  hours before `from`, `set-window-from "$(manifest.py session-start <id>)" --session <id>`
  exits 0 and moves `from` to that instant exactly, and a capture selects the session
  `by branch` — on `main`'s floored output the refusal turned it away), G1–G5 (the fence's `gate` key — `green` after the stub gate ran, shown
  by `report.py` as `Gate: green` and in `report.json`; `skipped` under `--no-gate` and in a
  checkout with no gate script; and the start ran its gate with `GATE_RESUME=1`, which
  the stub records to `$GATE_RESUME_OUT`), G6 (`self/features/start-light-path`, item 7: the
  start prints the stub gate's `run` and `ok` lines as they come, each behind `  gate` and
  `+MM:SS`, and the gate's total on its `all checks passed` line — the stub gate prints one
  check's lines the way `self/gate.sh` does), S1 (a second feature in that container refused naming the first),
  S2 (a manifest on `origin/main` naming the branch still makes a start refuse, naming the
  feature and writing nothing, and `started_features_on` names it: one session, one
  branch, one feature),
  R1–R3 (a foreign commit and a dirty tree refused with the work still there; a start
  whose hook fails leaves the branch and a lock with `refused=`, and its re-run with a hand
  fix in the tree resumes, commits `S: start` without the fix, and removes the lock), R4
  (a resumed `--method hand` start keeps the brief the earlier one left, extended by the
  coordinator, byte for byte, and says "kept from the earlier start"),
  N1–N4 (`--branch` from the base cuts the branch off `origin/main` and the session,
  launched on `main`, is still the coordinator — `features/cloud-branch-window-from`: a
  container holds one feature — with no routing record, pinned by the start and no advice
  to pin, its `from` at its first instant though that transcript line carries `gitBranch`
  `main`, and a capture selects it by that pin and bills it whole with nothing unclaimed; a refused
  `--branch` start re-run from its new branch is still the coordinator, from that instant;
  an existing branch not checked out is refused; and N4 the same start from a detached
  HEAD, its first line on `HEAD`), H1 (`self/features/start-light-path`, item 1: the same
  from a detached HEAD whose transcript carries `HEAD` on every line — the start pins the
  session, the capture selects it `pinned`, and `report.json`'s `cost.implementer` is above
  zero with no hand pin; unpinned with `manifest.py unpin-session` and captured `--force`,
  the same transcript is claimed by nothing, the control), U1 (a branch behind `origin/main`, the origin moved
  by a second clone, is fast-forwarded with exit 3 and no start; the rerun starts, and
  fast-forwards the clone's stale local `main` to `origin/main` too, so a `main...HEAD`
  diff carries no already-merged commits — the review itself diffs `origin/main`,
  `review-base.sh`), U2 (a local `main` with a commit of its own is left where it was,
  with one warning, and the start goes on), O1
  (`--open` runs the real `self/open-session.sh`, which says the session is already in the
  checkout, and no `osascript` stub is called), and P1 (under `local` the same start makes
  `.worktrees/<slug>` with `profile` `local` and `gate` `skipped` under `--no-gate`, and
  `--branch` is refused). A1i and P1e (`self/features/cloud-checkpoint-push/`): the cloud
  start pushes its branch — origin's copy is the local HEAD, the `<slug>: start` commit,
  and a `  push` line says so — while the local start pushes nothing, origin holding no
  such branch and the output no push line. A1j and W1
  (`self/features/coordinator-cost-records/`): a session working in the checkout gets no
  coordinator advisory, and a start whose session's transcript was launched in a
  directory that is no checkout — a delegate starting a feature for a wave coordinator —
  exits 0 with two `warn` lines, naming `--coordinator --session <id>` and saying that
  directory is in no git checkout — and (W1d) is not pinned, one owner per session. BL
  (`self/features/start-light-path`, item 5; the container adds the real
  `feature-close.sh` and `self/pr.sh`, a stub `forge.sh` logging its calls and printing a
  PR url, a stub `gh` on `PATH`, and a `self/BACKLOG.md` on `origin/main`): `--backlog` from
  a detached HEAD cuts `claude/cs-blog` off `origin/main` and writes no feature directory,
  commit, lock or gate report, and names `feature-close.sh --self cs-blog --backlog`; a
  record-writing flag (`--method`, `--owner-brief`) is refused naming it, and on the base
  with no `--branch` the refusal is a start's; `feature-close.sh --backlog` refuses a diff
  that also touches `other.txt`, naming it and `feature-start.sh --self <slug>`, and a dirty
  tree, each pushing nothing and calling no forge; on a BACKLOG-only diff it pushes the
  branch and calls `forge.sh pr-open <branch> main`, printing the url, with no `pr-edit`,
  no `auto-merge`, no feature directory and no capture. From that accepted state each of
  these is refused with no forge call (BL2e–BL2k, round 2 of the feature): a file named
  `self/BACKLOG.md` plus a newline, a name joining two backlog paths with a newline, an
  executable BACKLOG, a deleted one, a slug with a feature record, the close run on `main`,
  and `origin/main` moved by hand onto an unreviewed commit with `remote.origin.fetch`
  removed. H1e: `coordinator_check.py --pinnable` exits 0 for the real session id and 1 for
  a glob or a `../` path that would find the same transcript. H2
  (`self/features/cloud-claim-moved-cwd`): one session id with a copy under the checkout's
  project directory (`HEAD`, then the feature branch) and a later copy under the checkout's
  parent's — listed first by a glob — with no branch, as a restarted container leaves it:
  the start pins it (H2a); with both copies present `--pinnable` still exits 0 (H2b) and
  `manifest.py session-start` prints copy 1's first instant (H2c); `report.json`'s
  `cost.implementer` for the split equals that of one file holding every line (H2d); a
  start run after the move pins it with `from` at its first instant (H2f); and a session
  that began OUTSIDE the checkout, whose in-checkout copy sorts first but is later, is not
  pinned and draws the advisory (H2g). Depends on
  `feature-start.sh`'s lock living at `.git/feature-start.lock` with a `refused=` line,
  and on `planning.json`'s `sessions[].selected_by`.
- `cloud-checkpoint-push.sh` — the review round's checkpoint push
  (`self/features/cloud-checkpoint-push/`; the start's is `cloud-start.sh` A1i/P1e). A
  consuming repo under one `mktemp -d` with `run-review.sh`, the runner library,
  `plan-runner-roots.sh`, `stamp-timing.sh`, `env-profile.sh` and `hooks/env_profile.py`, a
  stub `claude`, a bare origin, and the checkout on `claude/feat-ckpt`, which the manifest
  names `branches[0]`; the profile is forced with `AGENTTOOLING_PROFILE`,
  `CLAUDE_CODE_REMOTE` cleared. C1 (cloud: exit 0, origin's branch equals the local HEAD
  — the round's stamps commit — the tree is clean and a `  push` line names the branch),
  C2 (local: exit 0, origin holds no such branch, no push line or warning), C3 (cloud with
  an unreachable origin: exit status unchanged, the round's commits local, exactly one
  `  warn` line), C4 (cloud, no `origin`: silent), C5 (cloud, on a branch the manifest does
  not name: nothing pushed). Depends on `run-review.sh` sourcing `env-profile.sh` when it
  sits beside it, and on `push_round`'s output lines (`PUSH_LINE_RE`, `PUSH_WARN_RE`).
- `start-tree-guard.sh` — `feature-start.sh`'s two tree guards under the cloud profile
  (`../features/start-tree-guard/`). Each scenario is a throwaway checkout with a bare
  origin, a tracked file outside the features folder, a stub hook, and a fake gate the test
  controls through `GATE_RED`, `GATE_EDIT` (a tracked path the gate edits while it runs)
  and `GATE_TOUCH_FEATURE` (a feature directory it writes into). Asserts C1 (a resumed
  start — first refused by a red gate — with one file staged and one tracked file modified
  outside the feature directory: the `<slug>: start` commit names only paths under the
  feature directory, and the staged and modified files are still staged and modified), C2
  (a gate that edits a tracked file while it runs is refused, the refusal naming the path,
  with no start commit and the lock left), C3 (the change committed, the same command
  resumes and succeeds), C4 (the controls: a gate writing only an un-ignored gate report,
  and one writing only into the feature directory, are not refused). Depends on
  `feature-start.sh`'s lock at `.git/feature-start.lock` with a `refused=` line, and on
  `plan-runner-roots.sh`'s self-mode `GATE_REPORT_LABEL` being `self/gate-report.txt` (the
  path the fake gate writes and the start excludes from its comparison). No model, no
  network.
- `cloud-setup-wait.sh` — a consuming repo's cloud `feature-start.sh` waits for the
  background setup `session-start.sh` began before its setup hook and its base gate
  (`../features/hand-start-friction/`, item 1). Stands up consumer repos with
  `agentTooling/` vendored one level down, a bare origin, a stub gate green only once a
  marker in the git dir exists, a stub `plans/worktree-setup.sh` recording whether it did,
  and a `plans/cloud-setup.sh` that is the **real** template with its skeleton line
  replaced by one `setup_in_background` step; the profile forced with
  `AGENTTOOLING_PROFILE`. Asserts the template's contract alone (W1: `--wait` with nothing
  started exits 0, a second run while the step runs starts nothing, `--wait` returns 0 once
  it is done, the tree stays clean; `--wait` exits 1 for a step that recorded no exit code
  (W1f) and for one still running at a shortened timeout (W1g); under the local profile
  neither run writes anything, W1h); a start run at once waits — one `setup` line, a
  non-zero wait — before a hook that saw the step done and a green gate, and commits
  `S: start` (W2); a failed step refuses the start naming `plans/cloud-setup.sh --wait`
  and the step's exit code, committing nothing and running no hook (W3); a copy with no
  `--wait` gets one line naming template-version 3 and the start goes on (W4); and the
  local profile prints no `setup` line and runs no setup (W5).
- `session-start.sh` — the `SessionStart` hook every repo runs (`../../session-start.sh`).
  Each scenario is a throwaway consuming repo with `session-start.sh`, `env-profile.sh`,
  `hooks/env_profile.py` and `plan-runner-roots.sh` under `agentTooling/` and a stub `plans/cloud-setup.sh` that
  prints a marker and exits `$CLOUD_SETUP_RC`; the profile is forced with
  `AGENTTOOLING_PROFILE` and `CLAUDE_CODE_REMOTE` cleared. Asserts C1–C6 (cloud: on an
  assigned branch the profile line and `feature-start.sh <slug>` run here with no other
  branch and not `main`; the stub run once, rc 0; a failing stub's code is the hook's,
  after the orientation; on `main`, `--branch <name>`, then the restart line — continuing
  a feature started on another branch, a fresh session on it, never push `main` — also on
  a detached HEAD and never on an assigned branch (C4b–C4d), and the backlog line naming
  `feature-start.sh <slug> --backlog --branch claude/<slug>` and `feature-close.sh <slug>
  --backlog` for `plans/BACKLOG.md` (C4e, `self/features/start-light-path`); a tracked manifest whose
  `branches[0]` is this branch names that feature and its close and offers no start,
  while one that only mentions the branch in prose is not it; no stub, one line naming
  `sync-plans.sh` and rc 0), C7 (detached exactly at a started feature's
  `origin/<branch>`, the local branch behind: one line naming the feature,
  `./agentTooling/attach-branch.sh <branch>` and that a fresh session will not cure it,
  instead of the start and restart lines; detached elsewhere, the restart line as before;
  `self/features/detached-at-branch-tip-attach/`), L1–L3 (local: the primary's start and worktree on `main`
  with the stub NOT run; a feature's branch; a branch no feature names), S1 (`--self`:
  `./feature-start.sh --self`, `self/features/`, `./feature-close.sh --self`, and no
  `plans/cloud-setup.sh` run even under cloud), P1 (a bogus profile: one line, rc 0,
  nothing run) and R1 (every fixture's `git status` clean afterwards). Depends on the
  manifest fence's `branches` and on `resolve_roots`' `--self` roots.
- `attach-branch.sh` — `../../attach-branch.sh`, the cloud re-attach of a detached HEAD
  (`self/features/detached-at-branch-tip-attach/`). A bare origin holding `main`, the
  feature's branch with its tracked manifest, and a branch no manifest names; each case a
  fresh clone with `attach-branch.sh`, `plan-runner-roots.sh`, `env-profile.sh` and
  `hooks/env_profile.py` under `agentTooling/`, in the observed shape (HEAD detached at
  `origin/<branch>`, the local branch one commit behind) or a variant; the profile forced
  with `AGENTTOOLING_PROFILE`. Asserts T1–T4 (attached: exit 0, on the branch at the SAME
  commit, the ref moved, upstream `origin/<branch>`, an uncommitted edit kept; no argument
  takes the only candidate; no local branch, created at the tip; already on it, nothing to
  do), R1–R6 (refused with exit 1 and HEAD, the ref and the branch unmoved: HEAD not the
  tip, the local branch holding a commit HEAD lacks, a tip no manifest names, the local
  profile, on another branch, the local branch checked out in another worktree) and U1 (two arguments, exit 2). Depends on
  `plan-runner-roots.sh`'s `attachable_branches` and `started_features_on`.
- `feature-sync.sh` — `../../feature-sync.sh`, the merge of a moved `origin/main` into a
  started feature's branch (`self/features/branch-sync-and-fanout-docs/`). A bare origin
  holding `main` and the feature's branch with its tracked manifest; a second clone lands a
  sibling's commit on `main`; each case a fresh clone with `feature-sync.sh` and
  `plan-runner-roots.sh` under `agentTooling/`, `CLAUDE_CODE_SESSION_ID` cleared. Asserts
  M1–M2 (merged: exit 0, a merge commit whose parents are the old HEAD and `origin/main`,
  subject `<slug>: merge origin/main`, clean tree, the gate and `run-review.sh` named,
  nothing pushed; again: up to date, HEAD unmoved), R1–R6 (refused with exit 1 and HEAD and
  the ref unmoved: a tracked edit, kept; an untracked file; on `main`; detached; the
  manifest untracked; no manifest), C1–C3 (a same-line change on `main`: exit 3, MERGE_HEAD
  left, the file named, `git add`/`git commit`/`git merge --abort` printed, the ref
  unmoved; a re-run refused; the abort restores the branch) and U1 (no slug, two
  arguments: exit 2). Depends on `plan-runner-roots.sh`'s `manifest_branch` and
  `started_features_on`.
- `review-base.sh` — the review's base (`self/features/review-base-and-cloud-hook/`,
  Part B): `run-review.sh` fetches `origin <base>` before each review plan, best-effort,
  and names `origin/<base>...HEAD` in the prompt, falling back to the local `<base>` only
  with no `origin/<base>`. A consuming repo per scenario under `mktemp -d`, with
  `run-review.sh`, `plan-runner-lib.sh`, `plan-runner-roots.sh` and `stamp-timing.sh` under
  `agentTooling/`, a bare origin, a stub `claude` that saves the prompt it is handed
  (`$PROMPT_OUT`), and the scenario the fix exists for: a feature cut from `main` at M0
  merges a newer `origin/main` (M1, another clone's commit) mid-way, local `main` stays at
  M0, and `origin/main` is wound back to M0 as a fresh container's would be. Under BOTH
  profiles (`AGENTTOOLING_PROFILE` pinned, `CLAUDE_CODE_REMOTE` cleared): B0 the premise —
  local `main...HEAD` carries M1's file; B1 the pass exits 0 and the fetch moved
  `origin/main` to the remote's tip; B2 the prompt names `git diff origin/main...HEAD`;
  B3 the diff from the base the prompt names holds the feature's files and NOT M1's —
  what fails if the base reverts to the local `main`; B4 both profiles name the same base
  and diff. W1: an unreachable origin with no `origin/main` warns about the fetch, exits 0,
  and the prompt falls back to `main...HEAD`, saying there is no `origin/main`. N1: no
  remote at all, the same fallback. Depends on the prompt spelling the base as
  ``git diff <ref>...HEAD`` and on the manifest fence's `base`. No model, no network.
- `pr-body-refresh.sh` — the PR body refresh (`self/features/pr-body-refresh/`): every
  round's close runs `pr.sh <slug> <body-file>`, and from template-version 7 a PR an
  earlier round opened has its body rewritten. **Part R** runs both copies
  (`self/pr.sh`, `templates/plans/pr.sh`) from a throwaway repo with a bare origin,
  `FORGE_SCRIPT` naming a stub forge that logs each verb and the bytes of each body file
  (`$FORGE_LOG`, `$FORGE_BODY_OUT`), and a stub `gh` on `PATH` only so the no-forge-CLI
  skip does not fire. R1: already open (`STUB_OPEN_URL`), exit 0, `pr-edit <url> <the
  body file given>` with the report's bytes, `already open, body refreshed: <url>`, no
  `pr-open`. R2: no report, the refresh still runs with the fallback body. R3: a refused
  `pr-edit` (`STUB_EDIT_RC`) exits 1 with a `fail` line naming `pr-edit`, no refreshed
  line, no `pr-open`, and the url on a `  pr      already open, body NOT refreshed:` line
  (R3d) — the one kind of line the close reads a url from. R4: nothing open, unchanged — `pr-open` with the body file,
  `pr-edit` never, the new url printed. **Part E** runs `forge.sh pr-edit` itself, copied
  with `env-profile.sh` and `hooks/env_profile.py` to the root of a checkout whose origin
  is `https://github.com/<o>/<r>.git`, against a stub `gh` logging its argv
  (`$GH_ARGV_LOG`), under each profile: E1 one `api -X PATCH repos/<o>/<r>/pulls/<n>`, the
  body's quotes, `$(…)` and backticks unexpanded, the url printed, and the same call under
  both profiles; E2 a url with no number and E3 a missing body file exit 1 with no `gh`
  call; E4 a failed call (`GH_RC`) exits 1 naming PATCH and the endpoint; E5 no
  `html_url` (`GH_NO_URL`) exits 1; E6 too few arguments exit 2; E7 no `gh pr`, `gh auth
  status` or GraphQL. The whole-close view of the same path is `feature-lifecycle.sh`
  X3d–X3f. No model, no network.
- `pr-sh-v9.sh` — `pr.sh` template-version 9 (`self/features/pr-sh-v9/`). Both copies run
  from a throwaway repo with a bare origin, a stub forge (`FORGE_SCRIPT`; it logs `open
  <title>` to `$FORGE_LOG` and keeps the body in `$FORGE_BODY_OUT`), a stub `gh` on `PATH`,
  and `CONFORMANCE_SCRIPT` naming a copy of `conformance.py` with a `re.py` that exits 0
  planted beside it; the branch checked out is `+x`, and origin holds an `x` the local `x`
  has diverged from. **C1** the controls: without `-I` the planted module empties the
  helper's answer, and a bare `git push -u origin +x` force-updates `x`. **I1** with the
  module planted the body sent begins `## Acceptance` and a report with no decision leaves
  the title the bare slug; **I2** a `[decide]` deviation marks it `[deviations] <slug>`
  and the `mark` line names the `Needs your decision` section. **R1** origin's `+x` is
  the local tip, its `x` is not force-updated, `+x` tracks `origin/+x`, and the `push`
  line names `+x`. **H1** `harness_push` (`harness/lib.sh`, sourced) the same three.
  **W1** both copies name the section where they say what marks the title and no longer
  say "deviations from the brief are listed"; the template's header says comments count.
  **V1** both read template-version 9, define `CONFORMANCE_PYTHON=(python3 -I -B)` and
  call the helper through it twice and never as `python3 -B "$CONFORMANCE_SCRIPT"`, and
  push `"$PUSH_HEADS_PREFIX$current_branch:$PUSH_HEADS_PREFIX$current_branch"`. **B1**
  `self/BACKLOG.md` no longer carries the bare-push and mark-wording entries and keeps the
  `-I` entry for `analysis/` and `hooks/`. Depends on `conformance.py`'s `pr-body` layout
  (`## Acceptance` first) and its `deviations` answer `none`. No model, no network.
- `brief-conformance.sh` — the brief-conformance checks (`self/features/brief-conformance-checks/`;
  `LIFECYCLE.md` → "The owner's brief and the conformance check"). A throwaway agentTooling
  checkout with a bare origin (a GitHub identity for `forge.sh` through `insteadOf`), a stub
  `claude` that tells the two launches apart (`--tools ""` is the conformance check: argv
  logged without a prompt, stdin kept, answer from `$CONF_SRC`; any other is a review: last
  argv word kept as the prompt, report from `$REVIEW_SRC`) and a stub `gh` that remembers a
  PR per branch and records the title and body of each POST and PATCH. The real
  `feature-start.sh`, `run-review.sh`, `feature-close.sh`, `self/pr.sh` and `forge.sh` run.
  **S1** `--owner-brief`: a missing path, a directory and a whitespace-only file are refused
  with no branch or worktree, and the file lands byte for byte in the `<slug>: start` commit;
  S1f (`../features/orchestration-classifier-gaps/`): `--orchestration` without `--owner-brief`
  is refused naming the flag, nothing written, and `templates/plans/ORCHESTRATOR_BRIEF.md`'s
  start line carries `--owner-brief`.
  **C1** round 1 with an owner brief: `01-conformance-opus` queued (in `plans[]`), run before
  the review, launched with `--tools ""` and none of its prompt in argv; its stdin prompt holds
  the owner brief verbatim, the item ids and the diff and none of NOTES.md, the review brief
  or the feature directory; the review keeps `--allowedTools Bash` and its prompt as the last
  argument; `conformance-report.md` is written from the stub's `result` and committed by the
  round; one round, the review's `plan_end` carrying the verdict; the review prompt holds the
  owner brief and asks for both fixed sections. **K1** the close refuses, writing nothing: a
  `partial` row (named), a conformance `not done` against a review `done` (the disagreement
  named), a missing acceptance table, and a conformance report a later non-round commit
  rewrote. **K2/D1** all agreeing: the PR body begins `## Acceptance`, then `## Needs your
  decision` (`../features/owner-decisions-section/`), then the deviations section holding the
  review's deviation — untagged, so it reads as `[decide]` — and the out-of-scope file, title
  `[deviations] <slug>`; the next round with `None` in both edits the open PR to the bare slug. **N1** no
  owner brief: the one `note`, no conformance plan, no owner section and no acceptance table
  asked for (only the deviations section), the close proceeds with its note and a bare-slug
  title. **N2** (R17) no owner brief: a report with no deviations section keeps the bare-slug
  title, one with a deviation is marked. **B1** a conformance plan the feature does not owe is
  refused with "delete it" before anything runs: beside a review with no owner brief, alone
  after a clean round, and with an owner brief a stem whose NN or model is not the review's.
  **L1e–f** the owed check an interrupted pass left queued (in `inprogress/` beside a queued
  review, or both in `inprogress/`) is resumed, never refused: check, then review.
  **L1** an owner brief written as a numbered list: both prompts list all five items by their
  bold titles, and a second queueing of the same conformance stem leaves `plans[]` with it
  once. **U1** `conformance.py` alone: `items` (headings, a top-level numbered list, headings
  winning), the table parser (an unknown result fails closed), `deviations` None and missing
  (with and without `--owner-brief-present`), `check-close`, `pr-body` (out-of-scope files
  alone leave the body unmarked; a report with no acceptance section opens with the decisions
  section and follows whole under `## Review verdict`), `summary`. **P1**
  (`../features/audit-stopping-rule/`) `pr-body` with `AUDIT_OPEN_FINDINGS` naming a file: with
  an acceptance section and a `None` or a non-empty deviations section, and with none and a
  deviations section (`None` or not) or no such section, the `## Needs your decision` section
  holds the finding as one `audit finding` line (each cell behind its header's name) and
  `deviations` reads the body non-empty, the deviations notes keeping only the review's own
  text; with the variable unset, empty, or naming an empty or missing file the output is
  the same bytes, and where nothing else is to be decided its decisions section reads `None`
  with every line of the report kept.
  Its two owner briefs end with a `## Scope` section owning every item, which the start now
  requires (`owner-brief-scope.sh`). **V1** (`../features/conformance-carry-forward/`)
  `check-close --tracked <f> --round <report> <changed> …`: an item done in an earlier round
  on evidence naming a tracked file that did not change is carried (a `carried` line on
  stderr, no problem); a changed evidence file, a downgrade citing a changed file, earlier
  evidence naming no tracked file, an earlier verdict that was not done and an item the
  review does not call done all stand; `--round` without `--tracked` is a usage error (2); no
  earlier round is the old behaviour. V1i: a changed file named by absolute or `~` path, as a
  folder, extensionless, with a digit extension, as a dotfile, with a space, non-ASCII, by a
  renamed file's old name, as `<folder>/.` or in NFD against git's NFC stands, and so does
  any glob or brace character in the evidence (before punctuation, a brace glob, one matching
  nothing); V1j: a dotted identifier (`shared_rules.ROOTS_CLI_GO_AHEAD`) is no anchor and its
  module changing stands; V1k: the anchor is the newest earlier round that said `done`, so a
  repeated flip is still carried, unless a round between cited a changed file; V1m (audit
  01): a changed file named with a Markdown backslash escape, an HTML character reference, a
  zero-width space or a soft hyphen stands, in the current evidence and the anchor's; V1n: an
  anchor naming only `docs/other.md.bak`, `docs/other.md/notes.txt` or `README.md.orig`
  anchors nothing, while a name before a full stop or a `:line` suffix still carries; V1o
  (audit 02): an HTML element, pair or comment inside the name, a code span closed mid-name,
  a combining grapheme joiner, a variation selector, a Hangul filler or a control character
  stands; V1p: an anchor followed by `~`, `,v`, `.~1~`, `+old`, `%20x`, `=`, `@`, `#`, a
  combining mark, an HTML element or text after its code span, or preceded by `old.`, a
  longer path word or an absolute prefix, anchors nothing, while anchors in brackets, quotes
  or a code span with a line range, and prose with an accented letter, a dash, curly quotes
  and an arrow, still carry; V1q (`../features/conformance-parser-hardening/`, item 4): with
  `--bookkeeping` listing the feature directory's bookkeeping, evidence naming it — the
  path, `NOTES.md` alone, `<slug>/NOTES.md`, a bare `README.md`, a file under
  `escalations/`, a `gate-report*.txt` — carries nothing, while `hooks/README.md` and
  `docs/NOTES.md` are other files and still carry, and without the list the same evidence
  carries as before; V1l: a
  non-UTF-8 name in the tracked list is read, not exit 2. **V2** the same through the real
  `feature-close.sh`, rounds 7–11 and 14: an item the earlier round's check marked `done` on
  `frob.txt`, flipped to `partial` with nothing outside the feature directory changed, is
  carried while a real disagreement on the other item still refuses; flipped again a round
  later it is still carried; once `frob.txt` changes, the same downgrade refuses the close —
  in a tree where the build planted a `re.py` that exits 0 beside the helper, which the
  close's `python3 -I` never imports; and with every other answer done the close goes on,
  the PR unmarked, its `conform` line counting the carry and the deviations notes listing
  it. **G1** the round budget through the real `run-review.sh`, in a feature whose brief
  declares `Round budget: cap 1, extra 3`: round 1 says nothing of it; a `README.md`-only
  rework and a clean merge of the moved base each run past the cap with one `round budget`
  line and no approval; a code rework, a merge carrying a change of its own, a `README.md`
  made executable and an uncommitted code change are each refused before anything runs
  (exit 1, the order log empty), naming the path or the merge and `ROUND_OWNER_APPROVAL`;
  with that variable set the round runs, the words printed and stamped as `round_past_cap`
  in `timing.jsonl`; round 5, past the extra rounds, is refused though docs-only; and the
  budget-less feature's sixteenth round is never asked. From `../features/round-integrity/`:
  a rework changing only `<feature>/prototype/x.py` is refused like code (G1l) while
  `NOTES.md` and `review-report.md` there still run (G1c), and a forged empty previous-round
  commit after a code rework is refused naming it (G1m). **E1** a pass with nothing queued and
  an old report on disk records no verdict, commits no round and stamps no `plan_end` verdict
  (E1b). **F1** a forged later
  `review round 14` commit holding a done conformance report, then a real round 15: the close
  refuses naming it, with no PR call. **Z1** the conformance diff cap
  (`../features/conformance-diff-cap/`), read from the real `run-review.sh`'s
  `CONFORMANCE_DIFF_MAX_BYTES`, never restated: it exceeds 1.2 MB; a feature whose diff is
  at least that and under the cap gets a conformance prompt holding the diff's last line and
  no `THE DIFF BELOW WAS CUT AT` line; grown past the cap, its next round's prompt carries
  that line with the cap and the whole size, not the diff's last line, at most the cap's
  bytes after it, and a `--stat` that still names the file. **Z2** (`../features/review-runner-resume/`,
  item 4) a consuming repo with the runner vendored at `agentTooling/`: a feature whose
  vendored change is past the cap has its own file first and inside the cut, the prompt says
  the vendored tree comes last, the truncation line and cap hold and the `--stat` lists both;
  a `pull-agenttooling-pr<N>` feature's diff is the path-order one, byte for byte, with no
  order note; Z2e (`../features/conformance-feature-deliverables/`) a `FINDINGS.md` in the
  consumer feature's own directory comes after its own file and before the vendored tree,
  inside the cut, listed by the `--stat`, its manifest, owner brief and review brief kept out.
  **Z3** (the same feature) a measurement-only feature whose one change is `FINDINGS.md` in its
  own directory, beside planted `NOTES.md`, `CHECKPOINT.md`, `escalations/`, `interactive/`
  and gate-report files and a review brief all carrying a marker: its conformance prompt's
  diff carries the file and the `--stat` counts it as the one file changed, with no
  bookkeeping file or marker; round 2, after round 1's reports, stamps and streams are
  committed, still names that file alone; the close does not carry item 1 past a change to
  the `FINDINGS.md` its round-1 `done` cited (refused naming it); Z3g
  (`../features/conformance-parser-hardening/`, item 4) nor past a rewrite of its own
  `NOTES.md` that round 3's `done` cited, though no change list carries that bookkeeping
  (refused naming the item, no `carried` line, no PR call); and accepts the round, PR
  opened, once both items are `done` on it; and an ordinary code feature's `--stat` and diff
  are byte for byte what the old whole-directory exclude gave. **Y1** (items 6 and 2) the stub review stopped by the usage limit
  (`REVIEW_LIMIT`) after the conformance check, then the pass re-run plain: nothing refused,
  the finished check reused and only the review run, its report the check's answer committed
  by round 1, the tree clean, every stem under `review/complete/` in `plans[]` once with
  `report.py` excluding none, and the close accepting it; **Y2** the same death then a commit:
  the check re-queued in `inprogress/` and run again before the review. Depends on
  `conformance.py` beside the scripts and on a git with `merge-tree --write-tree` (2.38). No
  model, no network.
- `owner-brief-scope.sh` — the owner brief's Scope section and the owner's rulings
  (`self/features/owner-brief-scope/`; `LIFECYCLE.md` → "The owner's brief and the conformance
  check", rules 5 and 6). `brief-conformance.sh`'s fixture — the real `feature-start.sh`,
  `run-review.sh`, `feature-close.sh`, `feature-capture.sh`, `self/pr.sh` and `forge.sh`
  against a stub `claude` and a stub `gh` — plus one session transcript under a fake `HOME`
  so the close's capture has a build to price. **U1** `conformance.py items`: a lazily
  numbered list (`1.` / `1.`) is numbered by position, from its first number, across a blank
  line and a continuation line; two lists or two headings sharing an id are refused, exit 4,
  naming it; U1f–U1h (`../features/conformance-parser-hardening/`, item 1) a fence is one
  CommonMark reads: a four-backtick fence that three backticks and `~~~` do not close hides
  the item headings in it, a backtick run four spaces in opens none, and a Scope section
  under such a pseudo-fence is read while one inside a `~~~` fence is not. **U2** `scope`: one `<id> <class> <title>` row per item, the Scope heading no
  item at any level, a number inside prose no id, `items` printing the owned ones only; no
  Scope section exits 5 with every item owned; a brief with no numbered item is one owned
  item whose lists are prose (`Process items`, a dated heading) but still needs all three;
  a ruling takes no item out of the judging, so `items` and `scope` take no `--rulings`
  (usage, exit 2). **U3** `scope`
  and `items` refuse, exit 4, naming it: an item in no list, in two, an undefined id, a
  missing list, no owned item, a list written twice — a second time by a bullet indented two
  or three spaces included (security audit 01, X1) — two Scope sections; and
  (`../features/conformance-carry-forward/`) a label the parser did not read as a list — a
  numbered `1. **Owned:**`, a plain paragraph `Owned:`, a bullet nested four spaces, one
  behind a `>` — and (`../features/conformance-parser-hardening/`, item 3) the eight
  spellings that rule once missed, each beside a well-formed Scope: a fullwidth colon,
  `<b>Owned:</b>`, a zero-width space inside the label, `- *Owned:*`, a table row, the
  heading that ends the section (`### Owned: 2`), a task item and an escaped list marker
  (D6–D12, D14) — while a wrapped bullet line that merely uses the words is no decoy. U3r–U3v,
  the optional `Round budget` bullet: `round-budget` prints `<cap><TAB><extra>`, the scope
  reading as before; nothing for a brief that declares none or has no Scope section; a
  bullet with no number, one or three, a cap of 0 or past 20, more than 3 extra rounds, the bullet
  written twice or as a numbered decoy refuses the brief (exit 4, `round-budget` too).
  **U4** `check-close`:
  a not-owed or process item needs no row and its **own** not-done row (its id alone, or its
  id and title) is no problem; an owned
  item conformance marks `partial` is the one problem, and none once `--rulings` names it
  with a reason — whatever either table says, `not done`, an unknown result and no row
  included; a row that merely opens with the number of a not-owed, process or ruled item
  (`3. plan line: gate green`, `4 — plan line`, `2. plan line …`) is refused like any row not
  done, the refusal quoting the cell and saying how the two kinds of row are spelled (audit
  finding C); `ruled` is no result and reads as unknown; a ruling with no reason, naming
  nobody, on an
  undefined id, or a file with no table is a problem. **U5** `rulings` rows; `pr-body` with
  `OWNER_RULINGS` lists each ruled item as a `ruling` line of the `## Needs your decision`
  section (`../features/owner-decisions-section/`): what the conformance
  check answered for it (`done`, `partial`, `not done`, `no row`, or that no report was
  given) and the provenance `OWNER_RULINGS_PROVENANCE` carries (or that none was given)
  before its ruling, reason and who ruled; the deviations notes below still read `None`; it
  reads non-empty,
  and is byte for byte unchanged with the variable unset, empty or naming an empty or
  missing file; `summary` counts the owned items by what the check said, a ruling on record
  or not, and says how many are not judged. **W1** the ask rule: `hooks/wire-settings.py`
  writes `Edit(**/plans/features/*/rulings.md)` for a consumer and
  `Edit(**/self/features/*/rulings.md)` under `--self`, the file name read from
  `plan-runner-roots.sh`'s `OWNER_RULINGS_NAME`, as an ask and never a deny or an allow; the
  tracked `.claude/settings.json` carries it and passes `--self --check`; `hooks/README.md`
  and `LIFECYCLE.md` state the rule and its `bypassPermissions` limit. **S1** `feature-start.sh --owner-brief` refuses a brief with no Scope, and one
  whose Scope leaves an item out, with no branch or worktree; a valid one starts. **R1** the
  round: both prompts list the two owned items and name the other two as not judged, no
  rulings block. **K1** the close refuses on the owned item conformance marks partial, says
  nothing of the not-owed and process items, and names `rulings.md`. **T1** after the judged
  head, `rulings.md` under another subject, or under `<slug>: rulings` with a second file, is
  refused as an unreviewed change, and a ruling with no reason is refused naming the row.
  **K2** with `<slug>: rulings` naming the item the **same round** closes: one PR titled
  `[deviations] <slug>`, its deviations section naming the ruled item, reason and who ruled,
  the check's own answer (`partial`) and the rulings commit (short sha, subject, author,
  `Claude-Session` trailer),
  `report.json` committed under `<slug>: cost records` and on origin's branch at the
  worktree's head. **R2** the next round hands `rulings.md` to both prompts as a record (one
  `note`) and still lists the ruled item as an item to judge in both — no prompt line ties a
  ruling to not judging; the stub check answers `not done` for it, the summary counts that,
  and the close still goes on, marked, the PR saying `not done` beside the ruling. **A1**
  the audit's finding A: a build commit writes `rulings.md` for an owned item among its
  other files, and a second row exists only in the working tree behind
  `--assume-unchanged` (B1). The round runs and judges the item; the prompts carry git's
  copy at `HEAD` and not the hidden row, with one `note` that the two differ; the close goes
  on and the PR lists the forged ruling with the check's real verdict (`partial`) and the
  build commit as its provenance (short sha, subject, author, no `Claude-Session` trailer),
  which the close also prints. **L1** a Scope-less brief committed after the start: one
  `note` from the runner and one from the close, every item judged, the PR unmarked; an
  invalid Scope is refused by the runner before anything runs. Mirrors by hand
  `conformance.py`'s exit codes 2, 4 and 5 (`USAGE_RC`, `BRIEF_REFUSED_RC`, `NO_SCOPE_RC`),
  its `OWNER_RULINGS_PROVENANCE` variable name and `feature-close.sh`'s "no `Claude-Session`
  trailer" wording. Depends on
  `conformance.py` beside the scripts, and W1 on `hooks/wire-settings.py`, `hooks/README.md`,
  `LIFECYCLE.md` and the tracked `.claude/settings.json` of the checkout it runs in. No
  model, no network.
- `held-pr-no-merge-request.sh` — the hold on a PR that waits for the owner
  (`self/features/held-pr-no-merge-request/`; `LIFECYCLE.md` → "6. Close", item 4).
  `owner-brief-scope.sh`'s fixture with two differences: its `self/pr.sh` is
  `templates/plans/pr.sh`, the copy that asks for the merge under `PR_AUTO_MERGE`
  (`self/pr.sh` never does), and its stub `gh` logs every call that is not `gh api`, so a
  merge request — `gh pr merge <url> --auto …` under the forced local profile — is a line
  it can count. The stub `claude` answers the conformance check (`--tools ""`), the security
  audit (a prompt naming a SECURITY AUDIT plan; verdict and findings from the environment)
  and the review. Every close runs under `PR_AUTO_MERGE=1`. **U1** `conformance.py hold`:
  `none` for a body `pr.sh` would not mark, else one line per reason — `the review's
  deviations` (a line of the reviewer's section not classed `[note]`; the fixture's carries
  no tag, which reads as `[decide]`; or a section
  missing beside an acceptance table or under an owner brief), `ruled items`
  (`OWNER_RULINGS`), `open audit findings` (`AUDIT_OPEN_FINDINGS`) — all that apply; the
  conformance check's out-of-scope files are notes and hold nothing (U1c, changed by
  `../features/owner-decisions-section/`); an
  unreadable report or no report exits non-zero and prints nothing. **U2** one decision:
  over ten cases `hold` prints `none` exactly when `deviations` of the composed `pr-body`
  does, called as `pr.sh` calls them. **M1** an unmarked clean close: the PR titled the
  slug, exactly one merge request, no line about waiting. **M2** a non-empty reviewer
  deviations section: the PR marked, no merge request, exactly one `skip` line saying the
  PR waits for the owner's decision and naming the review's deviations — and a re-close of
  the same round the same. **M3** an owner ruling (`<slug>: rulings`): marked, no merge
  request, the line naming ruled items. **M4** the audit round cap, two escalated audit
  rounds on a feature that changes `hooks/policy.py`: marked, no merge request, the line
  naming open audit findings. **M5** a `pr.sh` that does not mark (a template-version 7
  stub that asks for the merge on `--merge-request` and, as copies before version 4 did, on
  its open path): the PR titled the slug alone and no merge request from either path — the
  close opens a held PR without `PR_AUTO_MERGE`. **M6** fail closed: with a `python3` on `PATH` that fails only the `hold` call, the
  PR opens, the capture commits, no merge request is sent and one `skip` line says the
  close could not decide; with the real one the same unmarked close, no owner brief, sends
  exactly one. **D1** `LIFECYCLE.md`, `ORCHESTRATION.md` and `README.md` each say the close
  never asks the forge to merge a PR that waits for the owner and that a marked PR can
  still be merged by hand; `LIFECYCLE.md` says `PR_AUTO_MERGE=1` merges only unmarked PRs.
  Mirrors by hand `conformance.py`'s three reason strings and `none` (`HOLD_RULED`,
  `HOLD_AUDIT`, `HOLD_DEVIATIONS`, `HOLD_NONE`), the subcommand name `hold`, and the words
  "waits for the owner's decision" and "could not decide" of `feature-close.sh`'s two
  `skip` lines. Depends on `conformance.py` beside the scripts, on `templates/plans/pr.sh`
  marking through it, on `templates/SECURITY_AUDIT.md`, and on `run-review.sh` reading an
  audit report its pass left unchanged as no verdict (the fixture's findings carry the
  round). No model, no network.
- `owner-decisions-section.sh` — the PR's `## Needs your decision` section
  (`self/features/owner-decisions-section/`; `LIFECYCLE.md` → "The owner's brief and the
  conformance check", rule 4, and "6. Close", item 4). `held-pr-no-merge-request.sh`'s
  fixture (the template `pr.sh`, every close under `PR_AUTO_MERGE=1`, a merge request a line
  the stub `gh` logs), whose stub `gh` also keeps the body it was sent and whose stub
  `claude` keeps the review prompt and the conformance check's stdin. **U1** `pr-body`
  always writes the section, once: after the acceptance table and before the deviations
  notes, or first in a report with no table; `None` with nothing to decide, and with only
  `[note]` lines and out-of-scope files, which stay in the notes — unmarked, unheld.
  **U2** a `[decide]` line, an untagged line, an unknown tag, a `None …` sentence and a
  `[decide]` nested under a `[note]` are each a `reviewer: decide` line, marked and held, as
  is a section with nothing under its heading and a `[decide]` line straight after a
  `[note]` line with no bullets (U2h); a
  `[note]` beside them stays out of the section. **U3** a missing deviations section holds
  beside an acceptance table and under an owner brief, and not otherwise. **U4** a ruling
  alone: one `ruling` line — the conformance check's actual answer, the review's own, the
  provenance labelled self-reported, all before the ruling, reason and who ruled — marked
  and held. **U5** the audit's open findings alone: one `audit finding` line per finding,
  marked and held, with or without an acceptance table; all three kinds in one section and
  every reason from `hold`. **U6** a ruling whose Reason is `docs are enough <!--` — and the
  same in the other cells, the provenance, the conformance result, a finding, a `[decide]`
  line and the acceptance table above — leaves no raw `<!--` in or above the section and
  every later section in the body. **U7** a report's own `## Needs your decision` reading
  `None` suppresses nothing and is re-headed. **U12** (`../features/conformance-parser-hardening/`,
  item 2) the acceptance section reaches the body as its table rows alone: holding
  ` ## Needs your decision` and `None`, a setext heading, an `<h2>` block or a heading
  indented three spaces, no line above the harness's section names it but a table row and
  none holds a raw `<`; an `<h2>` in a cell is escaped while `` `a<b` `` is left as written;
  rows with no delimiter row have every `<` escaped; a deviations section ending `<!--`, and
  one in the verdict line or a later section, leaves no raw comment opener and every later
  section rendered; an ordinary report's acceptance section is byte for byte the report's.
  **U8** `CONFORMANCE_BACKLOG_PATH` drops the
  BACKLOG file from the out-of-scope notes and from `summary`'s count. **U9** one decision
  over twenty-five cases: `hold` prints `none` exactly when `deviations` of the composed body
  does. **U10** every line of every deviations section is classed on its own — the security
  audit's inputs (`escalations/01-audit-opus.md`), by its ids: a `[decide]` line under a
  `[note]` holds and stands in the section when it is indented (C8, C9, C42, C44), in a
  fenced block (C11), behind a `>` (C20), after a rule (C48), in a second deviations
  section (C50) or behind a first one reading `None`, and so does an untagged line under a
  `[note]`, the wrapped second line of a note included (C12), and a fence line carrying
  text; a section whose every line opens `[note]` — bullets, bare, nested, quoted, fenced,
  around a rule, across two sections — still reads `None`, unmarked and unheld; C4, C14–C16,
  C19 and C47 stay unheld, `None` and `**None.**` read as none, `- None` and a section of
  nothing but a rule hold. **U11** (`../features/conformance-parser-hardening/`, item 1) a
  fence is one CommonMark reads: a backtick run four spaces in around a `[decide]`
  deviations section, a `None` section after it, opens none, so the line holds; a
  well-formed fence around one is still code, as is the text after a run of the other
  character, a shorter run or a run with text after it; a backtick run on a line holding
  another backtick is inline code and opens none. **M1** a close whose only non-empty input is a `[note]` line (and out-of-scope
  files, the BACKLOG among them): unmarked, exactly one merge request, the section `None`,
  the note below it, the BACKLOG file nowhere, the pass's summary counting one file.
  **M2** a `[decide]` line and **M3** an untagged line: marked, no merge request, one `skip`
  line, the line in the section. **M4** a ruling alone with that Reason: marked and held,
  the line carrying `partial`, the review's `done` and the rulings commit, no raw `<!--` in
  the body the forge received and every later section there, the Rounds table included.
  **M5** the audit round cap alone: marked and held, the finding in the section. **P1** the
  review prompt asks each deviation line to open `[decide]` or `[note]`, says what
  `[decide]` means, that a line with neither is read as `[decide]`, and what the section is
  not for; the conformance prompt says not to list the BACKLOG file; neither says a ruling
  means an item is not judged. **D1** `LIFECYCLE.md`, `ORCHESTRATION.md` (the orchestrator
  rule: the section put to the owner verbatim, never merged without the owner's typed word
  while it is not `None`; notes-only PRs merged under the standing rule, their notes quoted
  in the orchestration record) and `README.md` name the section and that only it marks and
  holds; `self/BACKLOG.md` no longer carries the entry this closed; both `pr.sh` copies are
  at template-version 8 or past it (it needed no edit). Mirrors by hand `conformance.py`'s section heading
  (`DECISIONS_HEADING`), its three kind tags (`KIND_AUDIT`, `KIND_RULING`,
  `KIND_REVIEWER`), its three reason strings and `none`, the escaped comment opener, and
  `CONFORMANCE_BACKLOG_PATH` (`BACKLOG_PATH_ENV`; `plan-runner-roots.sh`'s
  `CONFORMANCE_BACKLOG_ENV`). Depends on `conformance.py` beside the scripts, on
  `templates/plans/pr.sh` marking through it, on `templates/SECURITY_AUDIT.md`, and on the
  close appending its `## Rounds` table to the body. No model, no network.
- `review-report-untrack.sh` — the live review report that is never tracked
  (`self/features/review-report-never-tracked/`). A consuming repo under mktemp with
  `run-review.sh`, its libs, `sync-plans.sh` and `templates/plans/` under `agentTooling/`,
  `plans/review-report.md` COMMITTED on `main` before the template's `plans/.gitignore`
  arrives, two started features, and a stub `claude` that writes `Verdict: clean` naming
  its reviewer (`$REVIEWER`). U0: the premise — two branches each committing a rewrite of
  the tracked report conflict on merge. R1: a review on feature A prints
  `untracked plans/review-report.md`, HEAD and the index no longer carry it, the file is
  still on disk. R2: `plans/features/<A>/review-report.md` is in HEAD with the verdict the
  pass wrote. R3: a later `git add -A` commit after the report is rewritten does not
  re-add it. R4: feature B, reviewed off the same `main`, merges after A with no conflict.
  R5: with the ignore line missing from `plans/.gitignore`, the report stays tracked and
  the pass says `run sync-plans.sh`. S1: `sync-plans.sh --check` prints `TRACKED
  plans/review-report.md` and leaves the index byte-identical. S2: `sync-plans.sh` prints
  `UNTRACKED plans/review-report.md`, keeps the file, and leaves both a committed
  `features/<slug>/review-report.md` and a file only the root `.gitignore` ignores
  tracked. Depends on those printed words and on `run-review.sh` resolving `plans/` from
  the directory above its own. No model, no network.
- `gate-readable-failures.sh` — a gate that fails says why, and a gate stopped partway
  changes nothing about the next run (`../features/gate-readable-failures/`). Like
  `gate-resume.sh` it runs against **both** gates, each copied into a throwaway git repo
  with its checks block replaced by three stub `record` lines (`c1`, `c2`, `c3`; an
  ENVIRONMENT UNUSABLE exit between the first two under `GATE_TEST_UNUSABLE`) calling one
  stub outside the repo, which logs its name and then sources the bash fragment the
  scenario wrote to `$GATE_TEST_BEHAVIOR_DIR/<name>`. Every gate run gets a private
  `TMPDIR`, emptied first, so "no temporary file survives" is "that directory is empty".
  F1: one `FAIL` line, 60 `ok` lines, exit 1 — the line is in the report, the tail is
  still the last 40 lines, the gate exits 0 with the FAILED verdict. F2: the same output
  exiting 0 is the pre-feature section, and the whole green report byte-for-byte the
  pre-feature one. F3: failure lines first, mid-output, repeated, holding the marker
  mid-word and last — those above the tail kept in order ahead of it, the one inside it
  printed once. F4: a failing output shorter than the tail is the pre-feature section.
  F5: `FAILURE_LINES_MAX` (read from the gate) plus 7 failure lines keeps the first
  `FAILURE_LINES_MAX` and says 7 were left out. F6–F7: CRLF output, output with no
  trailing newline, and a one-line output. F8: with `FAILURE_MARKERS` rewritten in the
  copy, the new marker's lines are kept and `FAIL`'s are not. F9: a section reused under
  `GATE_RESUME` is byte-identical. I1–I6, once for SIGINT and once for SIGTERM sent to the
  gate's pid alone while `c2` waits on a child: the gate exits as killed by that signal;
  the check and its child are dead; the report has one `# VERDICT`, its line opening
  `INTERRUPTED` and naming the signal, `c1`'s section kept, and none of the three verdict
  readers — `level_gate_green` and `gate_green`, lifted from `plan-runner-lib.sh` and
  `run-batch.sh` with `awk` and run here, and `feature-start.sh`'s `awk` — reads it, or
  the level copy, as green; the `TMPDIR` is empty and no `*.tmp` record is left; `c1` is
  recorded `rc=0` and `c2` not at all; and a resumed run, a plain run and a fresh run
  (state and reports removed) write the same report. I7: a check and child ignoring
  SIGTERM are killed anyway. I8: the whole process group signalled while a stub `git`
  hangs in `write-tree` leaves no `gate-index.*` directory. I9: a planted `*.tmp` record
  is gone after the next run. I10: a failing check, an ENVIRONMENT UNUSABLE exit and a
  green run keep their exit codes and verdict lines and never say `INTERRUPTED`. I11: a
  check still gets SIGINT with its default action, and the gate's stdin. I13: SIGKILL to
  the gate alone, which no trap sees, still leaves neither the check nor its child
  running (the gate's orphan guard), a report with no verdict that no reader takes for
  green, and a re-run that reports what a fresh run does. I12 (template
  only): a line added after the reset block runs before `c1` on every run, a resumed one
  that runs nothing else included, and the block's comment names a database. Depends on
  what `gate-resume.sh` depends on, plus: the constants' names `FAILURE_MARKERS` and
  `FAILURE_LINES_MAX` at the start of a line, the template's `# ── REPO-SPECIFIC: reset `
  header, the words `left out` in a capped section and `INTERRUPTED` opening an
  interrupted verdict, and the three readers keeping the shapes named above. `self/gate.sh`
  runs its checks `GATE_JOBS` at a time (`../features/parallel-gate/`), so the self
  scenarios run twice, as `self` at `GATE_JOBS=1` (every assertion as written) and as
  `self-jobs3` at `GATE_JOBS=3`, every stub at once: there the I1–I6 signal also waits for
  `c1` and `c3` to be recorded, so it lands with `c2` alone running, and I5b/I5c add that
  `c3` — ended while `c2` ran — is recorded and its section follows `c2`'s INTERRUPTED one,
  while I6a's resumed run runs `c2` alone. The template, sequential, runs once. Takes about
  a minute (the SIGTERM-ignoring case waits out `GATE_STOP_GRACE_TENTHS` three times). No
  model, no network.
- `gate-parallel.sh` — the parallel gate (`../features/parallel-gate/`): `self/gate.sh`
  runs its checks `GATE_JOBS` at a time and still prints, reports, resumes and stops as the
  sequential gate does. Each scenario copies `self/gate.sh` into a throwaway git repo with
  its checks block replaced by a block file of stub checks (one stub outside the repo, which
  logs its name and sources `$GATE_TEST_BEHAVIOR_DIR/<name>`); every gate run gets a private
  `TMPDIR`. P1: banners, a slow first check that ends after every other has started, a
  failing one with a `FAIL` line above its tail, an informational failure, a skip and a
  fresh check print the same stdout (durations aside) and write the same report (its
  `generated:` line aside) at `GATE_JOBS=1` and `4`, in label order, and again resumed. P2:
  at 4, four checks that each wait for all four to start pass — they ran at once. P3: at 2,
  never more than two run at once, and two do. P4: two checks running at once each write
  and read back `$TMPDIR/same-name.txt` and read their own; each had a `TMPDIR` of its own
  inside the gate's, and the gate's is empty afterwards. P5: a label added to
  `GATE_SOLO_LABELS` in the copy runs with nothing else running, and the others still run
  together. P6: `GATE_JOBS=0` and `x` are said on stderr and the default is used. P7:
  SIGTERM with `i1` and `i3` running and `i2` ended stops both checks and their children,
  exits 143, writes `i1` INTERRUPTED, `i2`'s result, `i3` INTERRUPTED and one interrupted
  verdict, names both on stdout, leaves the `TMPDIR` empty and no `*.tmp`, records `i2`
  only, and a resumed run runs `i1 i3`. P8: SIGKILL with two running leaves neither check
  nor child alive. P9: every label on `GATE_FIRST_LABELS` and `GATE_SOLO_LABELS` is a
  `record` label in `self/gate.sh`; a first label starts in the first two slots at 2, and
  at 1 the launch order is the label order. P10: no `wait -n`, associative array,
  `mapfile`/`readarray`, case-modifying expansion or `$BASHPID` outside a comment. P11:
  three rounds of SIGTERM sent the moment `p2` starts, at `GATE_JOBS=1`, while the gate
  writes the section of `p1` (100,000 failing lines) — the signal is held until the section
  is written, so the interrupt's line is on stdout and never in the report, and `p1`'s
  section is there once (a trap run mid-append wrote both wrongly every round). Depends
  on `self/gate.sh` keeping its `# ── The checks` header and closing `# ────` rule,
  `GATE_JOBS_DEFAULT=<n>`, `GATE_FIRST_LABELS=(` and `GATE_SOLO_LABELS=(` each opening a
  line with `)` alone closing it, `record`/`record_info`/`record_fresh`/`record_skip`/
  `gate_say`, the `INTERRUPTED` section and verdict words, and `during <labels> — the
  running checks and their process groups were stopped`. About 30 seconds. No model, no
  network.
- `gate-resume.sh` — the resumable gate (`self/DESIGN-2026-10-05-cloud-execution.md` §8):
  a gate killed with its container re-runs only what had not finished. Run against **both**
  gates that carry it — `templates/plans/gate.sh` and `self/gate.sh` — each copied into a
  throwaway git repo with its checks block (from its header to the closing `# ────` rule)
  replaced by four stub `record` lines (`c1`, `unit tests/fast`, `c3`, `c4`) calling one
  stub script outside the repo that appends its name to a run log and hangs or fails on
  request. The repo carries the gate's real ignore lines (`templates/plans/.gitignore`, or
  the root `.gitignore`'s `self/gate-report*`/`self/gate-state/` lines) and a STAGED change.
  K1: a gate killed (-9) while c3 runs leaves `c1` and `unit_tests_fast` (the label
  sanitised) recorded under one `<state>/<tree-sha>/`, `c3` not, the real `.git/index`
  byte-identical with the change still staged, and `git status` as it was. K2: resumed
  under `GATE_RESUME=1` it runs `c3 c4`, says it reused `c1`, and writes a complete report
  — four sections in order, `all checks passed`. K3: a third resumed run runs nothing and
  still reports four. K4: without `GATE_RESUME`, all four. K5–K6: a changed tracked file,
  and an untracked one, re-run everything and keep only the current tree's state, while the
  gate's own report and state never move the sha. K7: a recorded failure re-runs and the
  recorded passes do not. K8: a check whose command line changed (`$GATE_TEST_EXTRA_ARG`,
  standing in for a level gate's expected-red flags) re-runs alone. K9: a `git` whose
  `write-tree` fails (a stub ahead on `PATH`) runs everything. K10: in a directory with no
  git (`GIT_CEILING_DIRECTORIES` stops the search at the sandbox), every resumed run runs
  everything and no state directory appears. K11 (both gates; the sandbox carries a
  committed `<features>/lvl/timing.jsonl`): once settled, an edit, an addition and a move
  inside the features corpus (`plans/features` / `self/features`) keep the state and run
  nothing, while a file outside it resets to all four. R1–R4 (escalation 01, NOTES ruling
  42) drive the **runner entry point**: the template gate, stubbed, in a consuming-repo
  layout (`<repo>/agentTooling/` holding the real `run-plans.sh` and its libs,
  `<repo>/plans/gate.sh`, a feature directory with a queued `05-gate.md` level sentinel and
  a stub `claude`), so `run_level_gate` runs with `stamp_timing` live. R1: killed (process
  group, -9) during c3, `gate_start` is in `timing.jsonl`; R2: re-run through `run-plans.sh`
  runs only `c3 c4` and files the sentinel; R3: a corpus edit between the runs keeps that;
  R4: a file outside the corpus resets it to all four. Depends on both gates keeping their checks
  block between a recognisable header and a `# ────` rule, `record` as the check
  function, the report's `## <label>` sections and `# VERDICT` line, and
  `run-plans.sh` resolving `plans/gate.sh` and `plans/features/` from the directory above
  its own. The killed run's process group comes from bash job control (`set -m`), not
  `setsid`, which macOS does not ship. `self/gate.sh` runs its checks `GATE_JOBS` at a time
  (`../features/parallel-gate/`), so its scenarios run twice: as `self` at `GATE_JOBS=1`,
  every assertion as written, and as `self-jobs4` at `GATE_JOBS=4`, all four stubs at once.
  There a run log's order is the scheduler's, so each assertion compares the sorted set of
  checks that ran, and the kill waits for `c1`, `unit_tests_fast` and `c4` to be recorded:
  K1a then sees all four started, K1e `c4` recorded (in the sequential pass, not), and K2a's
  resumed run runs `c3` alone. K2c's report is in label order in both. No model, no network.
- `readme-index.sh` — the README-index checker's contract, black-box. Copies
  `../../check-readme-index.py` into one `mktemp -d` and runs that copy with `python3 -B`
  over `git init` fixture repos beside it, files staged and never committed. I1: a clean
  repo exits 0 with `none missing`. I2: an unlisted file is `README.md: c.sh`, exit 1,
  summary `1 missing in 1 of 2`. I3: an unlisted subfolder is reported as `newdir/`, not
  its files. I4: a file is checked against its own folder's README only. I5: untracked,
  gitignored and deleted-but-tracked files are never entries. I6: the recognition
  boundaries (`gate` vs `integrate`/`gates`, `tools/run.sh.` names `run.sh`, `tool.py.bak`
  does not name `tool.py`, case-sensitive). I7: `--report-only` exits 0 and marks the
  summary. I8: the ignore list (comments, folder-only `records/*/`, ancestors). I9: an
  unreadable ignore file, an absolute or `..` pattern and an unknown flag exit 2. I10: a
  non-checkout exits 2 under `GIT_CEILING_DIRECTORIES`. I11: a generated README is checked
  against the repo-owned file its header names (an absent one counts as empty). I12:
  `git status`, `.git/index` and `__pycache__` untouched. I13: a subfolder is named by its
  bare name. Depends on the checker's output lines and exit codes as its docstring states
  them. No model, no network.
