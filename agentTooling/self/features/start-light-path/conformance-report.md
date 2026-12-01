## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | `feature-start.sh` SELF_PINNED block (`coordinator_check.py --pinnable` → `manifest.py init --session` / `pin-session` on resume); `analysis/coordinator_check.py` `pinnable()`; tests `self/tests/cloud-start.sh` H1a–H1d (detached HEAD, all-`HEAD` transcript pinned, selected `pinned`, `report.json` `cost.implementer` > 0, unpinned control claims nothing), H1e, A1g, N1c, N4, W1d | done |
| 5 | `feature-start.sh` `--backlog` path (flag-conflict refusal, existing-record refusal, exit after branch cut); `feature-close.sh` `backlog_close()` (BACKLOG-only diff check, regular-file check, pr.sh with no auto-merge, no review/capture); `self/features/backlog-cost-capture-gaps/` README and review plan deleted; `LIFECYCLE.md` "A backlog-only change"; tests `self/tests/cloud-start.sh` BL1a–BL1e, BL2a–BL2k, `self/tests/session-start.sh` C4e | done |
| 7 | `self/gate.sh` `_record()` prints `run <label>` and `ok <label> (<N>s)`; `feature-start.sh` `gate_progress()` streams the gate's lines with `+MM:SS` and the total time; `LIFECYCLE.md` "The base gate takes a while, and says so" (about 40 minutes in a cloud container, a slow gate, not a hang); test `self/tests/cloud-start.sh` G6 | done |

## Out of scope

None
