## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | `self/tests/hook_driver.py:1` (forked server per hook, `run`/`parity`); the four hook tests call it (`self/tests/allow-repo-commands.sh:220`, `hook-orchestrator-role.sh:236`, `hook-cloud-profile.sh:317`, `hook-editable-inputs.sh:170`), each with an `E2E` parity group checking the driver against the real process (`allow-repo-commands.sh:2299`, `hook-cloud-profile.sh:2563`, `hook-editable-inputs.sh:903`, `hook-orchestrator-role.sh:2416`); `self/gate.sh:938` compiles the driver; timings in `LIFECYCLE.md:202` | done |
| 2 | `self/tests/owner-brief-scope.sh:374` W1e: `\| grep -qF` replaced by `\| grep >/dev/null -F`; the rule is written in `self/tests/README.md:80` | done |
| 3 | `self/tests/capture-guard.sh` 19n–o (split subagent, `session_subagents` at `analysis/capture_planning.py:562`), 19p–q (unreadable copy, `read_transcript_copy` at `analysis/capture_planning.py:486`), 19r (single-copy session parsed once, `loaded=` in `load_session` at `analysis/capture_planning.py:535`) | done |

## Out of scope

None
