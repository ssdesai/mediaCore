# start-light-path — notes

Three defects at the start of a feature in a cloud container, owned items 1, 5 and 7 of
`OWNER_BRIEF.md`. Built directly by the coordinator session, which ran the start itself.

## Item 1 — the cloud start claims its own session

**Which: the start records its own session id.** Under the cloud profile, `feature-start.sh`
passes its session to `manifest.py init --session` (the writer `--pin` already used; for a
resumed start whose kept manifest predates it, `manifest.py pin-session`, idempotent). The
alternative, the capture claiming any session whose transcript ran the start for that slug,
was rejected for three reasons. It would have the capture parse tool calls out of transcripts
to decide ownership, a new and fragile reader, where a pin is the existing mechanism with its
own ledger, split and `selected_by: "pinned"`. It would be decided at capture time, long
after the fact and after the container is gone. And it could not tell the session that ran
the start from an orchestrator whose delegate ran it, both of which share one session id.

**One owner per session.** The start pins only what it can show is this feature's coordinator:
`coordinator_check.py --pinnable <id> <checkout>` exits 0 only when the session's transcript
is found, its first `cwd` lies in this checkout, and no orchestration record names it. That
is the exact complement of the existing advisory for a coordinator working from elsewhere,
so a session coordinating a wave from `/home/user` (whose delegate runs the start under its
session id) keeps the advisory and gets no pin (`cloud-start.sh` W1d). An orchestrator is
already refused by `refuse_orchestrator_session` before anything else. Locally nothing
changes: the session that runs a start there is a router, never pinned without `--pin`.

**What the brief's premise turned out to be.** This session started on a detached HEAD at
`origin/main`. Its transcript carried `gitBranch: HEAD` on the 30 lines before the cut, and
`claude/start-light-path` from 1.3 s after the cut onwards (14:04:07.345Z → 14:04:08.666Z).
Without the pin, `capture_planning.py --claim-check` already claimed it through the branch
route (any line's branch matches; the window opens at the first instant). So a session working
*inside* the checkout was not lost in this container. The case that is lost is a transcript
that never records the branch: every line `HEAD`. `research-audit-screen`'s transcript can no
longer be read (its container is archived), so which shape it had cannot be confirmed. The
plausible ones are a session launched outside the checkout and a Claude Code version that
does not refresh `gitBranch`. The pin covers the second, and the first stays the advisory's
case, deliberately. `cloud-start.sh` H1 is the brief's test, with a transcript whose every line
is `HEAD`: the start pins it, the capture selects it `pinned`, and `report.json`'s
`cost.implementer` is above zero. Unpinned, the same capture claims nothing, which is the
control. A1, A3, N1, N2 and N4 now expect the pin where they expected none.

## Item 5 — `--backlog`, and the leftover folder

**The start.** `feature-start.sh [--self] <slug> --backlog [--branch claude/<slug>]` runs the
start's own code up to the branch cut and its lock, so every refusal on the name and every
cloud refusal is the same code. It then removes the lock and exits before the setup hook,
the gate, the manifest, the review stub, the routing record and the start commit. It refuses
a slug with a feature record, and every flag that would shape a record (`--method`, `--base`,
`--pin`, `--session`, `--orchestration`, `--owner-brief`, `--open`) by name, rather than
ignoring them.

**The close.** `feature-close.sh [--self] <slug> --backlog` branches off before the
ordinary close's first refusal. It refuses: another flag; an existing `<features>/<slug>`;
the base or a detached HEAD; a dirty tree, because `pr.sh` commits the tree with `git add -A`
before pushing; a failed fetch of `origin/main`; a diff against it that is empty or names
any path but `backlog_path_from_top`, read with renames off and submodules never ignored;
and a BACKLOG left anything but a
regular `100644` file. Each refusal names the files, and the ordinary start where that is the
remedy. Otherwise it runs the repo's `pr.sh` with `FEATURE_BASE=main` and the forge adapter,
`PR_AUTO_MERGE` and the conformance variables taken out of its environment. The body is one
paragraph saying what this PR is, followed by the branch's commit subjects. No review, no
capture, no merge request.

**Round 2 (review 01 and security audit 01, both escalated on the same defect).** Round 1
read the `-z` names through `tr '\0' '\n'` into lines, as `audit_paths_in_range` does. There
that is harmless: a split name can only add a flag. Against an equality allowlist it fails
open. A committed file named `self/BACKLOG.md` plus a newline split into `self/BACKLOG.md`
and an empty piece, both passing, and the PR opened carrying it. Symlink, gitlink and
executable variants did the same. The close now writes the NUL-separated names to a file and
reads them with `read -d ''`, one name per NUL whatever it holds, each compared byte for byte.
Tests BL2e and BL2f cover the newline names, BL2g–BL2j the other refusals the contract names.
Two of the audit's non-blocking findings were cheap enough to fix here, not file:
- **c22:** the close fetches with an explicit `+refs/heads/main:refs/remotes/origin/main`
  refspec and refuses when the fetch fails. Before, a removed `remote.origin.fetch` left a
  hand-moved `origin/main` masking an unreviewed commit. Test BL2k.
- **q15/q16:** `coordinator_check.py --pinnable` refuses a session id that is not a plain
  token (`PINNABLE_SESSION_ID_RE`), since `find_transcript` globs the id. Test H1e.

**The push needs no hook change.** The cloud own-branch push approval reads the branch from a
tracked manifest, which this mode does not write. Rather than widen that approval, the close
pushes the way every close already does: `pr.sh` runs `git push -u origin <branch>` as a
subprocess of the close, which the `PreToolUse` hook never judges. The close itself is one of
the build scripts, approved the way `feature-close.sh` always is. Nothing under `hooks/` changed.

**The leftover folder is removed** (`git rm -r self/features/backlog-cost-capture-gaps`). The
recommendation was checked again before acting. Its README is the template verbatim
(`<Feature title>`, `<One paragraph: …>`). Its fence has `gate: skipped` and an open window
(`to: null`) on `claude/backlog-cost-capture-gaps`. Its one plan,
`review/incomplete/01-review-opus.md`, never ran and could only escalate on a feature with
no build. It has no `planning.json`, and its session's container is archived, so there is
nothing to capture. Nothing outside the folder names it (`grep -rn` over the tree), and
`self/features/README.md` never listed it. Filling it in would mean writing a record for a
feature that never ran the lifecycle. `#190`'s four entries are what it delivered, and the
merge commit records them.

**BACKLOG.** Item 1's entry ("A cloud implementer's own session is claimed by no feature") is
removed. The other three #190 entries waited for their fixes to reach `origin/main` (the
siblings `review-runner-resume` and `capture-split-transcripts`). Each was removed at the
sync that brought its fix in: the split-transcript entry at #191's, and the two run-review
entries (review passes missing from `plans`; the conformance diff reading a vendored tree
first) at #193's. None is left.

## Item 7 — the base gate during a start

**Slow, not hung.** Measured on this feature's own start, 2026-11-29, in a Claude Code cloud
container with 4 CPUs. The start ran from 14:04:00Z and its gate from 14:04:05Z. The gate
ended 14:43:58Z, **39 min 53 s for 260 checks, all passed**. Per-check durations are taken from
the `self/gate-state/<tree>/<label>` files' mtimes, each check's end minus the previous one's,
since the gate runs them one after another:

| Check | Time |
|---|---|
| `allow-repo-commands self-test` | 686 s |
| `hook orchestrator role self-test` | 451 s |
| `hook cloud profile self-test` | 204 s |
| `harness smoke test` | 141 s |
| `feature lifecycle self-test` | 125 s |
| `hook editable inputs self-test` | 118 s |
| `hook grammar differential self-test` | 73 s |
| `policy table self-test` | 69 s |
| `brief conformance self-test` | 60 s |
| every other check | under 35 s each |

So the checks over a minute are those nine, and the four hook self-tests on their own are
24 min of the 40. A read-only `ps` at 14:30:30Z, 26.5 min in, showed
`self/tests/hook-orchestrator-role.sh` running for 178 s, its hook process changing every
call. #190's start was killed at 28 min, which is in that same stretch: a slow gate with no
output, not a hang. The orchestrator's own run of the gate on `main` took 40 min too.

**Why `allow-repo-commands.sh` takes 11 minutes.** One timed run, each output line stamped,
took 623 s: the local-profile pass 306 s and the cloud pass 317 s. The pinned profile makes
no difference. The hook-replay step (`hook-replay-2026-09-18.json`, 28 cases) takes about
4 s; it was only the last step named before the silence. The time is spread over about
**6,500 hook invocations**: 6,418 counted in the `(N cases)` lines, plus the single
checks. Every case runs `hooks/allow-repo-commands.sh` as a fresh `python3` process, and one
call costs about **0.09 s**:

- 0.014 s to start the interpreter;
- **0.031 s to compile the hook's 5,721-line source**, which is the main script, and Python
  never caches bytecode for a main script, so every call recompiles it;
- the rest is importing its modules and running its module-level setup.

6,500 × 0.09 s ≈ 590 s. The steps that cost most are those with the most cases:
357-case steps take 30–66 s each, and 242- and 189-case steps take about 35–42 s. The other
hook self-tests have the same shape, one process per case. Nothing here differs in a
cloud container except CPU speed. The follow-up feature the owner asked for can move the hook's
body into an importable module behind a thin entry script, so the compile is cached, and
run several cases per process. This feature changes neither the gate's speed nor that test,
by the owner's narrowing of item 7.

**What differs when the start runs it.** Nothing that changes the time. `GATE_RESUME=1` skips
only checks recorded as passed for the same tree sha, and on a new branch's first gate there
are none. The start's stdin is whatever its caller gave it, here `/dev/null` under the Bash
tool's background run. Each check gets its stdin from the gate and reads none, and the
orchestrator's interactive run took the same 40 minutes. The one difference was the output:
the start sent the gate's stdout to `/dev/null`.

**The fix.** `self/gate.sh` prints `  run   <label>` as each check starts and adds the check's
duration to its `ok`/`FAIL`/`note` line. Its report is unchanged, and so is its contract with
the runners (exit codes, resume). `feature-start.sh` pipes the gate's output through
`gate_progress`, which prints each line behind `  gate      +MM:SS`, the time since the gate
began, and ends with `all checks passed in <m>m<s>s`. A consuming repo's `plans/gate.sh` is
shown the same way, with whatever lines it prints. The template gate is untouched, because
its seeded copies are repo-owned. `LIFECYCLE.md` step 2 says the gate takes about 40 minutes
and to allow 75. `cloud-start.sh` G6 is the test.
