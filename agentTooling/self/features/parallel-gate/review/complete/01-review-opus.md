# 01 — review: parallel-gate

Review the diff against the spec below, not against the builder's account of it. "No
findings" is a legitimate verdict: write it when the diff does what the spec says and holds
every contract below.

## What the feature was supposed to do

The owner's request (`OWNER_BRIEF.md`, item 1): the `self/BACKLOG.md` entry "The gate runs
its 263 checks one after another, so about 16 minutes is its floor", with its assertion —
`self/tests/gate-resume.sh` and `gate-readable-failures.sh` pass with the checks run N at a
time, the report in label order, and the gate's elapsed time under 10 minutes.

So `self/gate.sh` runs independent checks concurrently, N at a time:

- N is a named default, overridable by one environment variable; N=1 is today's sequential
  gate.
- The report, the `run`/`ok` lines `feature-start.sh` prints, and every failure's readable
  output come out in label order, byte for byte what a sequential run prints apart from
  timings.
- `GATE_RESUME` and the per-check guard (`gate_run_check`, the orphan guard) keep their
  meaning: a recorded pass is reused only for the same tree, and a check that fails or is
  cut off records no pass.
- Each check stays isolated (its own `mktemp -d` world; no shared temp file, port, lock or
  `HOME` write between two checks that may run at once). Any check that cannot be made
  independent runs alone, named in one list with the reason.
- An interrupted gate (signal) kills every running check and its children and leaves no
  orphan; SIGKILL, which no trap sees, too.
- bash 3.2 still runs it: no `wait -n`, no `declare -A`, no `mapfile`.
- Docs: `LIFECYCLE.md`, `self/PROJECT_FACTS.md` and `self/tests/README.md` where they
  describe the gate; the `self/BACKLOG.md` entry removed, and one line added to the next
  entry ("A start gate re-runs on a tree another session has already gated green") saying
  the gate's measured time now. NOTES states the measured cloud elapsed time with N and the
  container's core count.

Excluded: the consuming-repo template gate (`templates/plans/gate.sh`) is not owed; the
gate-pass reuse across sessions (the next backlog entry) is not this feature;
`ORCHESTRATION.md` and `templates/plans/ORCHESTRATOR_*.md` belong to a sibling feature.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- `self/gate.sh`: the default N as a named constant and one environment variable over it;
  N=1 launches in label order and prints exactly what the pre-feature gate printed. Read the
  scheduler for: a check whose `run` line can print out of label order; a report section
  written twice or skipped; a `GATE_RESUME` record written for a check that failed, was
  stopped, or ran under a different command line, or reused across trees; a running check
  that an interrupt does not stop (including one whose launch the signal interrupts); a
  per-check temporary file left behind on a normal run or an interrupt; a busy-wait or a
  `sleep` the gate cannot be interrupted out of promptly; any bash 4 construct.
- The contract at the top of `self/gate.sh` (exit non-zero only for an unusable
  environment; report format; `record_skip`; `record_fresh` never reused or recorded;
  `record_info` never counted) unchanged.
- Isolation: what makes two concurrently running checks unable to see each other's
  temporary files, and whether any check in the list writes to a shared path, port, lock or
  `HOME`; the run-alone list and its reasons.
- Tests: `self/tests/gate-resume.sh` and `self/tests/gate-readable-failures.sh` run their
  self-gate scenarios at N=1 (assertions as before) and N>1, with the report in label order;
  a test that two concurrent checks writing the same-named temp file do not see each other's;
  each new test wired into `self/gate.sh` (syntax list and a `record` line beside the related
  tests) and described in `self/tests/README.md`. In tests, a quiet grep at the end of a pipe
  is `| grep >/dev/null -<flags>`, never `| grep -q`.
- NOTES: the cloud gate's elapsed time under 10 minutes, measured, with N and the core
  count; the before figure.
- Docs: `LIFECYCLE.md`, `self/PROJECT_FACTS.md`, `self/README.md`, `self/tests/README.md`
  describe the gate as it now runs; `self/BACKLOG.md` as above. No model identifier in any
  committed file.

## Verdict
