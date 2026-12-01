# 01 — review: gate-speed

You are reviewing the `gate-speed` feature against what the owner asked for
(`../../OWNER_BRIEF.md`, items 1 to 3) and the contracts below. Read the diff and the files
it touches; run what you need to check a claim. "No findings" is a legitimate verdict: say so
when the diff holds every contract below, rather than reaching for a finding.

## What the feature was supposed to do

1. **A fast gate that checks no less.** `./self/gate.sh` took about 40 minutes in a cloud
   container (31 min 32 s at this feature's start), most of it roughly 6,500 hook calls in
   four self-tests (`allow-repo-commands.sh` 492 s, `hook-orchestrator-role.sh` 319 s,
   `hook-cloud-profile.sh` 145 s, `hook-editable-inputs.sh` 80 s), each a fresh `python3`
   that recompiles the 5,721-line `hooks/allow-repo-commands.sh`. The tests must run each
   case without paying for a fresh interpreter and a recompile, while checking exactly what
   they checked before. Target: the whole gate under 15 minutes in a cloud container, or a
   statement of what remains and why.
2. **W1e not flaky.** `self/tests/owner-brief-scope.sh` W1e failed now and then: a `grep … |
   grep -qF` under `pipefail`, where the second grep exits at its first match and the first
   takes SIGPIPE. Rewrite it so it cannot, keeping what it asserts, and fix every other
   `| grep -q` under `pipefail` in `self/tests/` the same way.
3. **#191's leftovers in `analysis/capture_planning.py`'s transcript loading, if small:** a
   single-copy session's transcript parsed twice; a subagent transcript split across project
   directories under-priced by a feature's capture; one unreadable transcript copy stopping
   the capture. Each fixed one gets a fixture test; any left is a `self/BACKLOG.md` entry.

Out of scope: any change to what the hook decides; `feature-start.sh`, `feature-close.sh`,
`analysis/coordinator_check.py`, `analysis/manifest.py` (a sibling feature's files); session
selection in `capture_planning.py` beyond transcript loading.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

**Item 1 — the hook tests.**
- No case removed, merged, sampled or weakened in `self/tests/allow-repo-commands.sh`,
  `hook-orchestrator-role.sh`, `hook-cloud-profile.sh` or `hook-editable-inputs.sh`: every
  check keeps its expected verdict and reason text. The diff of those four files should be
  only the call path (`subprocess.run([hook], …)` replaced by `hook_driver.run`) plus the
  new `E2E` checks.
- Each case still runs in its own process: nothing one case does (module state, environment,
  cwd, the escalation counter's file) may reach another case except through the file system,
  as with a real process.
- At least one end-to-end case per converted test file runs the hook exactly as Claude Code
  does (a fresh process, the JSON on stdin, the decision on stdout) and is compared with the
  driver's answer for the same case (`hook_driver.parity`).
- `self/tests/hook_driver.py`'s fork must stand in for `exec` faithfully: the case's whole
  environment (including `PATH`, so a stubbed `git` is found), its cwd, the exit codes the
  interpreter gives (0, `SystemExit`'s, 1 with a traceback, 120 on a failed flush), stdout
  and stderr as `text=True` would decode them. Where it cannot vouch for that (a different
  `python3` on the case's `PATH`, a non-executable hook or a different shebang, a hook that
  fails to load), it must run the real process instead. A server must not serve a stale load
  after a test edits or removes a file beside the hook. Check the claim that nothing in
  `hooks/` reads the environment, cwd or a file at import.
- `HOOK_DRIVER=process` runs every case as a real process.
- `hooks/allow-repo-commands.sh` and its siblings are unchanged.
- The gate's total and the four tests' times before and after are reported in
  `self/features/gate-speed/NOTES.md`; `LIFECYCLE.md`'s stated gate duration and
  `self/tests/README.md` match the new timings; `hook_driver.py` is in `self/tests/README.md`
  and is `py_compile`d by the gate.

**Item 2 — SIGPIPE.**
- W1e asserts what it asserted before (the rulings rule in `hooks/README.md` and
  `LIFECYCLE.md`, and that it does not fire under the bypass mode).
- Each `| grep -q…` under `pipefail` in `self/tests/` now reads to EOF with the same exit
  status (`| grep >/dev/null -<flags> …`); no flag other than `q` dropped, no pattern or
  argument changed, `!` negations kept; comment lines untouched. NOTES lists them.

**Item 3 — transcript loading.**
- `load_session` and `merge_session_copies` take lines a caller has already parsed
  (`loaded`), so the feature walk and `last_branch_instant` parse a single-copy session
  once; `self/tests/capture-guard.sh` 19r counts it.
- A subagent transcript filed under two of its session's project directories is merged as a
  session's copies are and priced as one agent (`session_subagents`), in the feature capture,
  `last_branch_instant` and `price_session_in_window` alike; 19n and 19o.
- An unreadable copy (a decode error, a permission) is skipped with a warning naming the
  file, and the capture goes on with the rest (`read_transcript_copy`); 19p and 19q. A copy
  that is read must be priced exactly as before; with every copy unreadable, `load_session`
  answers as for no copy.
- The change stays in transcript loading (`load_session` and its helpers, plus the call
  sites that pass `loaded`/`warnings` or iterate subagents); session selection is untouched.
- `analysis/README.md`'s `capture_planning.py` entry names the new helpers.

**Generally.** Named constants, no magic literals (CONVENTIONS.md → Code style); every
touched folder's README current; no model identifier in a committed file.

## Verdict
