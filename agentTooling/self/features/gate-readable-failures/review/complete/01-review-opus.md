# 01 — review: gate-readable-failures

Review of `gate-readable-failures`, written before the build from `../../OWNER_BRIEF.md` and
the two `self/BACKLOG.md` entries it names (as they stand on `origin/main`). "No findings" is
a legitimate verdict.

## What the feature was supposed to do

A gate that fails has to say why without a second run, and a gate stopped partway must not
make the next run lie. Both gates are held to it: agentTooling's own `self/gate.sh` and the
consuming-repo template `templates/plans/gate.sh`. Three owned items (`OWNER_BRIEF.md`):

1. **A failing check's failure lines survive into the report.** A section whose check exits
   non-zero keeps every line matching the check's failure marker ahead of the tail, in
   output order; a passing section is written as today. The marker is a named constant a
   consuming repo can set; a cap, if any, is reported with the count left out. A stub
   printing one `FAIL` line then 60 `ok` lines and exiting 1 leaves that `FAIL` line in the
   report, in both gates; exiting 0, the report is today's tail. A `GATE_RESUME` reuse is
   unaffected.
2. **An interrupted gate leaves nothing that changes the next run's result.** On SIGINT or
   SIGTERM partway, the gate stops the running check and its children, removes its own
   temporary files (temporary index, half-written resume record) and leaves a report that
   says it was interrupted, never a partial report a reader could take for finished. The
   template gains a repo-owned reset step run at the start of every gate, with a comment
   saying what belongs there. A gate killed partway, then run again, reports the same result
   as a fresh run, in both gates; no process the killed check started survives.
3. **The template version, the READMEs and the backlog.** A template-version bump with its
   `TEMPLATE_VERSIONS` line; READMEs that describe either gate's report say what a failing
   section and an interrupted run look like; the two backlog entries removed or narrowed by
   name.

Excluded: the rest of the backlog queue (orchestration and classifier gaps, the conformance
fence entry, the quoted pattern character entry), editing any consuming repo's own seeded
gate copy, and the specific state the consuming repo that raised the interrupt entry left.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when there
is no `origin`: one older than this feature's branch point puts already-merged commits in
the diff.

## Contracts to hold it to

- **The assertions hold as black boxes.** Each item's assertion is a test that runs the real
  gate script (both of them, the template against a throwaway seeded repo) with a stub check,
  and would fail on `origin/main`. Check each is present and fails against the base gate (run
  it there, or read why it must).
- **Item 1 cannot hide a failure line.** Try a failure line first, last, repeated, and
  beyond any cap; a line holding the marker mid-word; output with no trailing newline; CRLF
  output; and a check whose whole output is under the tail length (no line printed twice, or
  the duplication is stated in the section). A passing section's bytes are unchanged from
  main's.
- **Item 2 is real signal handling, not a cleanup that only runs on success.** SIGINT and
  SIGTERM to the gate's pid alone (not its process group) leave no child of the running
  check alive; a check that ignores SIGTERM is not left running forever, or the limit is
  named; the trap does not turn a normal failure exit, an `ENVIRONMENT UNUSABLE` exit or
  `exit 0` into an interruption; no `gate-index.*` temporary directory or `*.tmp` resume
  record survives; a recorded pass is never written for the interrupted check, and passes
  recorded before the interrupt are still reused under `GATE_RESUME=1` only for the same
  tree. The interrupted report carries no `# VERDICT` other than the interruption, and the
  runners and `feature-start.sh`, which read that verdict, treat it as not green.
- **The gate's exit code and verdict contract are unchanged for completed runs.** The runners
  and `feature-start.sh` read the report's verdict; nothing that read a completed report on
  main reads it differently now.
- **Bash 3.2 and macOS.** Both gates run under bash 3.2 on the owner's Mac: no bash-4-only
  syntax (associative arrays, `${x,,}`, `wait -n`, `mapfile`), and no GNU-only tool flag
  (`setsid`, `timeout`, `ps --ppid`, `sed -r`, `grep -P`) on the new paths without a fallback.
- **Tests were not weakened.** No existing assertion deleted or loosened; `gate-resume.sh`
  and every gate test still pass.
- Named constants for every new literal; the template-version bump and its
  `TEMPLATE_VERSIONS` line; `self/tests/README.md` rows for new test files; the READMEs that
  describe the gates current; the feature's `README.md`, `NOTES.md` and `CHECKPOINT.md`
  current; `./self/gate.sh` is green on the head; the two backlog entries removed or narrowed
  by name, and only those.
- Deviations from the owner brief are recorded in `NOTES.md`, tagged `[decide]` or `[note]`.

## Verdict
