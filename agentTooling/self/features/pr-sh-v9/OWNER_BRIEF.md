Item 6 of the agentTooling backlog queue the orchestrator proposed on 2026-11-30: the `pr.sh` template-version bump, with the three `self/BACKLOG.md` entries that wait for it folded in. Asked "What was item 6?", the orchestrator described the three below and recommended it; the owner answered "Do it".

### 1. pr.sh runs conformance.py without -I

"A module planted in the tree still replaces the stdlib where the harness runs Python without `-I`" (the `self/BACKLOG.md` entry of that name, with its assertion): the `pr.sh` part only.

### 2. pr.sh pushes a bare branch name

"The other `-u origin <branch>` pushes still take a bare branch name" (the `self/BACKLOG.md` entry of that name).

### 3. pr.sh's wording names the deviations section as what marks a PR

"`pr.sh`'s `mark` line and header still describe the deviations section as what marks a PR" (the `self/BACKLOG.md` entry of that name, with its assertion).

## Scope

- **Owned:** 1, 2, 3.
- **Not owed:** the rest of item 1's entry: `-I` (or its alternatives) for `analysis/*.py` and `hooks/*.py`.
- **Process:** none.
