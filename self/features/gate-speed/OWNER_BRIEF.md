A follow-up to the lifecycle-gaps orchestration (agentTooling #191, #192, #193). The owner, 2026-11-29: "Seems we should have a followup to clean up the gate so it isn't so slow", and, on folding in the flaky check and #191's leftovers, "Both sound good"; on the scope below, 2026-11-30: "Ya".

### 1. The gate takes about 40 minutes

`./self/gate.sh` takes about 40 minutes in a cloud container (39 min 53 s for 260 checks, measured by #192). Most of it is roughly 6,500 hook invocations, each a fresh `python3` that recompiles the 5,721-line `hooks/allow-repo-commands.sh`: `allow-repo-commands` 686 s, `hook-orchestrator-role` 451 s, `hook-cloud-profile` 204 s. Make the gate fast without checking less.

### 2. The flaky W1e check

`self/tests/owner-brief-scope.sh` W1e fails now and then: a `grep … | grep -qF` under `pipefail`, where the second grep exits early and the first takes SIGPIPE.

### 3. #191's leftovers, if small

From #191's review: a single-copy session's transcript is parsed twice; a subagent transcript split across project directories is under-priced by a feature's capture; one unreadable transcript copy stops the capture.

## Scope

- **Owned:** 1, 2, 3.
- **Not owed:** none.
- **Process:** none.
