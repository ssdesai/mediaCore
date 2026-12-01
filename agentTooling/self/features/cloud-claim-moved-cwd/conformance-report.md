## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | Priced by its feature: `analysis/routing.py` `load_session_lines` merges every copy of a session, earliest first; `analysis/coordinator_check.py` `session_first_cwd`/`pinnable` and `analysis/manifest.py` `session_first_instant` read through it. Tests `self/tests/cloud-start.sh` H2a (start pins), H2b (`--pinnable` with the moved copy listed first), H2c (`session-start` first instant), H2d (split session priced equal to one whole file), H2f (start after the move pins). Close says so: `analysis/capture_planning.py` `claim_check(..., own_session=...)` exit 6/7 and `feature-close.sh` `CLAIM_CHECK_OWN_UNCLAIMED_RC` refusal naming `pin-session`. Tests `self/tests/feature-lifecycle.sh` UOa–UOh. | done |

## Out of scope

None
