These gaps came up while orchestrating features in ssdesai/humanNetworkMap. The owner has put humanNetworkMap feature work on hold until these fixes land, so the lifecycle there runs cleaner.

### 1. A detached-HEAD cloud implementer is claimed by no feature

A cloud implementer that starts on a detached HEAD records `gitBranch: HEAD`, so no feature claims its session. Its cost is lost once the container is archived.

### 5. No lightweight path for a docs-only change from a cloud session

The cloud policy refuses `git checkout -b`, so the only way to cut a branch is `feature-start.sh`. That always writes a full feature record. agentTooling#190 (four backlog entries) therefore merged with a placeholder `self/features/backlog-cost-capture-gaps/`: a template README still holding `<Feature title>` and the `<One paragraph: …>` placeholder; a review plan that never ran; `gate: skipped`; no capture.

Design a proper path, for example a no-record mode or a branch exception for edits only to `self/BACKLOG.md`. Also decide what to do with that leftover folder: remove it, or fill it in.

The orchestrator proposed a `feature-start.sh --backlog` mode (the start cuts `claude/<slug>` and writes no feature record; the close opens the PR only if the diff touches nothing but the `BACKLOG.md` file, and refuses otherwise; no review round and no capture) and removing the leftover folder. The owner answered, 2026-11-29: "backlog mode seems good", and "you can remove the folder if it is recommended (double check your rec)".

### 7. The base gate hung during `feature-start.sh --self`

On #190's start the base gate hung for more than 28 minutes and had to be killed; the start was then redone with `--no-gate`. Find out whether that is a real hang or just a slow gate with no progress output.

## Scope

- **Owned:** 1, 5, 7.
- **Not owed:** none.
- **Process:** none.
